// Launches the CleanTube iOS app for YouTube without Shorts.
import Core
import SwiftUI

@main
struct CleanTubeApp: App {
  var body: some Scene {
    WindowGroup {
      FeedScreen(site: .youtube)
    }
  }
}
