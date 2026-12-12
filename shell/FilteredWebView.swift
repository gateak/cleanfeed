// Wraps WKWebView with content rules, route checks, and page script injection.
import Core
import SwiftUI
import UIKit
import WebKit

public struct FilteredWebView: UIViewRepresentable {
  private let site: Site

  public init(site: Site) {
    self.site = site
  }

  public func makeCoordinator() -> Coordinator {
    Coordinator(site: site)
  }

  public func makeUIView(context: Context) -> WKWebView {
    AudioSession.enableBackgroundPlayback()

    let userContent = WKUserContentController()
    let script = WKUserScript(
      source: PageScript.source(for: site),
      injectionTime: .atDocumentStart,
      forMainFrameOnly: true
    )
    userContent.addUserScript(script)
    if site == .instagram {
      userContent.add(
        WeakQuotaMessageHandler(target: context.coordinator),
        name: "cleanfeedQuota"
      )
    }

    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .default()
    configuration.allowsInlineMediaPlayback = true
    configuration.allowsPictureInPictureMediaPlayback = true
    configuration.mediaTypesRequiringUserActionForPlayback = []
    configuration.userContentController = userContent

    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.isOpaque = false
    webView.backgroundColor = .systemBackground
    webView.scrollView.backgroundColor = .systemBackground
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
    private let quotaStore: QuotaStore?
    private weak var webView: WKWebView?

    init(site: Site) {
      self.site = site
      self.quotaStore = site == .instagram ? QuotaStore() : nil
    }

    func attach(_ webView: WKWebView) {
      self.webView = webView
      NotificationCenter.default.addObserver(
        self,
        selector: #selector(handleEnterBackground),
        name: UIApplication.didEnterBackgroundNotification,
        object: nil
      )
      if site == .instagram {
        NotificationCenter.default.addObserver(
          self,
          selector: #selector(handleEnterForeground),
          name: UIApplication.willEnterForegroundNotification,
          object: nil
        )
      }
    }

    @objc func handleEnterBackground() {
      AudioSession.enableBackgroundPlayback()
      let script = "window.__cleanfeedResumeBackground && window.__cleanfeedResumeBackground()"
      webView?.evaluateJavaScript(script, completionHandler: nil)
      Task { @MainActor [weak self] in
        try? await Task.sleep(for: .milliseconds(300))
        _ = try? await self?.webView?.evaluateJavaScript(script)
      }
    }

    @objc func handleEnterForeground() {
      guard let quotaStore else { return }
      pushQuotaState(quotaStore.snapshot())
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
      let isLocked = quotaStore?.snapshot().isLocked ?? false
      if RoutePolicy.evaluateNavigation(site: site, url: url, isQuotaLocked: isLocked) != .allow {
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
        let isLocked = quotaStore?.snapshot().isLocked ?? false
        if RoutePolicy.evaluateNavigation(site: site, url: url, isQuotaLocked: isLocked) == .allow {
          webView.load(navigationAction.request)
        }
      }
      return nil
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
      webView.scrollView.refreshControl?.endRefreshing()
      if let quotaStore {
        pushQuotaState(quotaStore.snapshot())
      }
    }

    public func webView(
      _ webView: WKWebView,
      didFail navigation: WKNavigation?,
      withError error: any Error
    ) {
      webView.scrollView.refreshControl?.endRefreshing()
    }

    public func webView(
      _ webView: WKWebView,
      didFailProvisionalNavigation navigation: WKNavigation?,
      withError error: any Error
    ) {
      webView.scrollView.refreshControl?.endRefreshing()
    }

    public func userContentController(
      _ userContentController: WKUserContentController,
      didReceive message: WKScriptMessage
    ) {
      guard let quotaStore,
        let payload = message.body as? [String: Any],
        let postID = payload["id"] as? String
      else {
        return
      }
      let snapshot = quotaStore.record(postID: postID)
      pushQuotaState(snapshot)
    }

    private func pushQuotaState(_ snapshot: QuotaSnapshot) {
      let payload: [String: Any] = [
        "viewedCount": snapshot.viewedCount,
        "limit": snapshot.limit,
        "locked": snapshot.isLocked,
        "unlockInSeconds": snapshot.unlockInSeconds,
      ]
      guard let data = try? JSONSerialization.data(withJSONObject: payload),
        let json = String(data: data, encoding: .utf8)
      else {
        return
      }
      let call = "window.__cleanfeedSetQuota && window.__cleanfeedSetQuota(\(json))"
      webView?.evaluateJavaScript(call, completionHandler: nil)
    }
  }
}

@MainActor
private final class WeakQuotaMessageHandler: NSObject, WKScriptMessageHandler {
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
