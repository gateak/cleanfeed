// Launches the CleanGram iOS app for Instagram without Reels.
import Core
import SwiftUI

@main
struct CleanGramApp: App {
  var body: some Scene {
    WindowGroup {
      FeedScreen(site: .instagram)
    }
  }
}
