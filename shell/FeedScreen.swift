// Renders a full-screen filtered web view for a single site.
import Core
import SwiftUI
import UIKit

public struct FeedScreen: View {
  private let site: Site

  public init(site: Site) {
    self.site = site
  }

  public var body: some View {
    ZStack {
      Color(uiColor: .systemBackground)
        .ignoresSafeArea()
      FilteredWebView(site: site)
        .ignoresSafeArea(.container, edges: .bottom)
        .ignoresSafeArea(.keyboard)
    }
  }
}
