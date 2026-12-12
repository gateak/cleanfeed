// Validates generated JavaScript page scripts for both sites.
import Core
import XCTest

final class PageScriptTests: XCTestCase {
  func testScriptsContainHooksAndNoComments() {
    for site in Site.allCases {
      let script = PageScript.source(for: site)
      XCTAssertTrue(script.contains("history.pushState"))
      XCTAssertTrue(script.contains("history.replaceState"))
      XCTAssertTrue(script.contains("window.fetch"))
      XCTAssertTrue(script.contains("XMLHttpRequest"))
      XCTAssertTrue(script.contains("URLSearchParams"))
      XCTAssertTrue(script.contains("hideOpenAppPrompts"))
      XCTAssertTrue(script.contains("open instagram"))
      XCTAssertTrue(script.contains("apps.apple.com"))
      XCTAssertTrue(script.contains("visibilityState"))
      XCTAssertTrue(script.contains("visibilitychange"))
      XCTAssertTrue(script.contains("__cleanfeedResumeBackground"))
      XCTAssertTrue(script.contains("cleanfeed-style"))
      XCTAssertFalse(script.contains("/" + "*"))

      for line in script.split(separator: "\n") {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        XCTAssertFalse(trimmed.hasPrefix("//"))
      }
    }
  }

  func testSiteSpecificMarkersArePresent() {
    let youtube = PageScript.source(for: .youtube)
    XCTAssertTrue(youtube.contains("ytm-reel-shelf-renderer"))
    XCTAssertTrue(youtube.contains(RoutePolicy.youtubeShortsMarker))
    XCTAssertFalse(youtube.contains("cleanfeed-quota-lock"))
    XCTAssertFalse(youtube.contains("lockReelScrollers"))

    let instagram = PageScript.source(for: .instagram)
    XCTAssertTrue(instagram.contains("polarisclips"))
    XCTAssertTrue(instagram.contains("xdt_api__v1__clips"))
    XCTAssertTrue(instagram.contains(#"a[href*=\"\/reels\/\"]"#))
    XCTAssertTrue(instagram.contains("aria-label=\\\"Reels\\\""))
    XCTAssertTrue(instagram.contains("IntersectionObserver"))
    XCTAssertTrue(instagram.contains("cleanfeedQuota"))
    XCTAssertTrue(instagram.contains("__cleanfeedSetQuota"))
    XCTAssertTrue(instagram.contains("cleanfeed-quota-lock"))
    XCTAssertTrue(instagram.contains("lockReelScrollers"))
    XCTAssertTrue(instagram.contains("scrollSnapType"))
    XCTAssertTrue(instagram.contains("data-cleanfeed-reel-lock"))
  }
}
