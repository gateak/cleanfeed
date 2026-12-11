// Renders the top navigation bar and filtered web view for a single site.
import Core
import SwiftUI

public struct FeedScreen: View {
  private let site: Site
  @State private var model: WebNavigationModel

  public init(site: Site) {
    self.site = site
    _model = State(initialValue: WebNavigationModel(homeURL: site.homeURL))
  }

  public var body: some View {
    VStack(spacing: 0) {
      toolbar
      Divider()
      FilteredWebView(site: site, model: model)
        .ignoresSafeArea(.container, edges: .bottom)
    }
  }

  private var toolbar: some View {
    HStack(spacing: 14) {
      Button(action: model.goBack) {
        Image(systemName: "chevron.backward")
      }
      .disabled(!model.canGoBack)
      .accessibilityLabel("Back")

      Button(action: model.goForward) {
        Image(systemName: "chevron.forward")
      }
      .disabled(!model.canGoForward)
      .accessibilityLabel("Forward")

      Button(action: model.goHome) {
        Image(systemName: "house")
      }
      .accessibilityLabel("Home")

      Spacer()

      if model.blockedCount > 0 {
        Text("\(model.blockedCount) \(site.blockedItemLabel) blocked")
          .font(.caption)
          .foregroundStyle(.secondary)
          .monospacedDigit()
      }

      if model.isLoading {
        ProgressView()
          .controlSize(.small)
      }

      Button(action: model.reload) {
        Image(systemName: "arrow.clockwise")
      }
      .accessibilityLabel("Reload")
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 8)
    .background(.bar)
  }
}
