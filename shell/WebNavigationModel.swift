// Holds observable navigation state and actions for the filtered web view.
import Foundation
import Observation
import WebKit

@MainActor
@Observable
public final class WebNavigationModel {
  public var canGoBack = false
  public var canGoForward = false
  public var isLoading = false
  public var blockedCount = 0

  private weak var webView: WKWebView?
  private let homeURL: URL

  public init(homeURL: URL) {
    self.homeURL = homeURL
  }

  public func attach(_ webView: WKWebView) {
    self.webView = webView
    syncState(from: webView)
  }

  public func syncState(from webView: WKWebView) {
    if canGoBack != webView.canGoBack {
      canGoBack = webView.canGoBack
    }
    if canGoForward != webView.canGoForward {
      canGoForward = webView.canGoForward
    }
    if isLoading != webView.isLoading {
      isLoading = webView.isLoading
    }
  }

  public func goBack() {
    webView?.goBack()
  }

  public func goForward() {
    webView?.goForward()
  }

  public func goHome() {
    webView?.load(URLRequest(url: homeURL))
  }

  public func reload() {
    if webView?.url == nil {
      goHome()
    } else {
      webView?.reload()
    }
  }

  public func recordBlock() {
    blockedCount += 1
  }
}
