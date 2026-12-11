// Wraps WKWebView with content rules, route checks, and page script injection.
import Core
import SwiftUI
import UIKit
import WebKit

public struct FilteredWebView: UIViewRepresentable {
  private let site: Site
  private let model: WebNavigationModel

  public init(site: Site, model: WebNavigationModel) {
    self.site = site
    self.model = model
  }

  public func makeCoordinator() -> Coordinator {
    Coordinator(site: site, model: model)
  }

  public func makeUIView(context: Context) -> WKWebView {
    let userContent = WKUserContentController()
    let script = WKUserScript(
      source: PageScript.source(for: site),
      injectionTime: .atDocumentStart,
      forMainFrameOnly: true
    )
    userContent.addUserScript(script)
    userContent.add(WeakScriptMessageHandler(target: context.coordinator), name: "cleanfeed")

    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .default()
    configuration.allowsInlineMediaPlayback = true
    configuration.allowsPictureInPictureMediaPlayback = true
    configuration.mediaTypesRequiringUserActionForPlayback = []
    configuration.userContentController = userContent

    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.customUserAgent = site.userAgent
    webView.allowsBackForwardNavigationGestures = true
    webView.navigationDelegate = context.coordinator
    webView.uiDelegate = context.coordinator

    let refreshControl = UIRefreshControl()
    refreshControl.addTarget(
      context.coordinator,
      action: #selector(Coordinator.handleRefresh(_:)),
      for: .valueChanged
    )
    webView.scrollView.refreshControl = refreshControl

    model.attach(webView)
    context.coordinator.attach(webView)
    loadWithContentRules(into: webView, userContent: userContent)
    return webView
  }

  public func updateUIView(_ uiView: WKWebView, context: Context) {}

  private func loadWithContentRules(into webView: WKWebView, userContent: WKUserContentController) {
    let site = self.site
    Task { @MainActor in
      if let json = try? ContentRules.json(for: site),
        let ruleList = try? await WKContentRuleListStore.default().compileContentRuleList(
          forIdentifier: "cleanfeed.\(site.rawValue)",
          encodedContentRuleList: json
        )
      {
        userContent.add(ruleList)
      }
      webView.load(URLRequest(url: site.homeURL))
    }
  }

  @MainActor
  public final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate,
    WKScriptMessageHandler
  {
    private let site: Site
    private let model: WebNavigationModel
    private weak var webView: WKWebView?
    private var observations: [NSKeyValueObservation] = []

    init(site: Site, model: WebNavigationModel) {
      self.site = site
      self.model = model
    }

    func attach(_ webView: WKWebView) {
      self.webView = webView
      let sync: @Sendable (WKWebView, NSKeyValueObservedChange<Bool>) -> Void = {
        [weak self] _, _ in
        Task { @MainActor [weak self] in
          guard let self, let webView = self.webView else { return }
          self.model.syncState(from: webView)
        }
      }
      observations = [
        webView.observe(\.canGoBack, options: [.initial, .new], changeHandler: sync),
        webView.observe(\.canGoForward, options: [.initial, .new], changeHandler: sync),
        webView.observe(\.isLoading, options: [.initial, .new], changeHandler: sync),
      ]
    }

    @objc func handleRefresh(_ sender: UIRefreshControl) {
      guard let webView else {
        sender.endRefreshing()
        return
      }
      if webView.url == nil {
        webView.load(URLRequest(url: site.homeURL))
      } else {
        webView.reload()
      }
    }

    public func webView(
      _ webView: WKWebView,
      decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
      guard let url = navigationAction.request.url else {
        return .allow
      }
      if RoutePolicy.evaluateNavigation(site: site, url: url) != .allow {
        model.recordBlock()
        return .cancel
      }
      return .allow
    }

    public func webView(
      _ webView: WKWebView,
      createWebViewWith configuration: WKWebViewConfiguration,
      for navigationAction: WKNavigationAction,
      windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
      if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
        if RoutePolicy.evaluateNavigation(site: site, url: url) != .allow {
          model.recordBlock()
        } else {
          webView.load(navigationAction.request)
        }
      }
      return nil
    }

    public func webView(
      _ webView: WKWebView,
      didStartProvisionalNavigation navigation: WKNavigation?
    ) {
      model.syncState(from: webView)
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
      webView.scrollView.refreshControl?.endRefreshing()
      model.syncState(from: webView)
    }

    public func webView(
      _ webView: WKWebView,
      didFail navigation: WKNavigation?,
      withError error: any Error
    ) {
      webView.scrollView.refreshControl?.endRefreshing()
      model.syncState(from: webView)
    }

    public func webView(
      _ webView: WKWebView,
      didFailProvisionalNavigation navigation: WKNavigation?,
      withError error: any Error
    ) {
      webView.scrollView.refreshControl?.endRefreshing()
      model.syncState(from: webView)
    }

    public func userContentController(
      _ userContentController: WKUserContentController,
      didReceive message: WKScriptMessage
    ) {
      model.recordBlock()
    }
  }
}

@MainActor
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
  private weak var target: (any WKScriptMessageHandler)?

  init(target: any WKScriptMessageHandler) {
    self.target = target
  }

  func userContentController(
    _ userContentController: WKUserContentController,
    didReceive message: WKScriptMessage
  ) {
    target?.userContentController(userContentController, didReceive: message)
  }
}
