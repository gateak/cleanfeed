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
      XCTAssertTrue(script.contains("scheduleDomPass"))
      XCTAssertTrue(script.contains("cleanfeed-style"))
      XCTAssertTrue(script.contains("font-size:16px"))
      XCTAssertTrue(script.contains(#"input[type=\"search\"]"#))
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
    XCTAssertTrue(youtube.contains("visibilityState"))
    XCTAssertTrue(youtube.contains("visibilitychange"))
    XCTAssertTrue(youtube.contains("__cleanfeedResumeBackground"))
    XCTAssertFalse(youtube.contains("cleanfeed-budget-notice"))
    XCTAssertFalse(youtube.contains("lockReelScrollers"))

    let instagram = PageScript.source(for: .instagram)
    XCTAssertTrue(instagram.contains("polarisclips"))
    XCTAssertTrue(instagram.contains("xdt_api__v1__clips__chained"))
    XCTAssertTrue(instagram.contains(#"a[href*=\"\/reels\/\"]"#))
    XCTAssertTrue(instagram.contains("aria-label=\\\"Reels\\\""))
    XCTAssertTrue(instagram.contains("cleanfeedBudget"))
    XCTAssertTrue(instagram.contains("__cleanfeedSetBudget"))
    XCTAssertTrue(instagram.contains("cleanfeed-budget-notice"))
    XCTAssertTrue(instagram.contains("lockReelScrollers"))
    XCTAssertTrue(instagram.contains("scrollSnapType"))
    XCTAssertTrue(instagram.contains("data-cleanfeed-reel-lock"))
    XCTAssertTrue(instagram.contains("input, textarea, [contenteditable]"))
    XCTAssertTrue(instagram.contains(#"/^(y|block)\b/i"#))
    XCTAssertFalse(instagram.contains(#"indexOf("y")"#))
    XCTAssertFalse(instagram.contains("visibilityState"))
    XCTAssertFalse(instagram.contains("visibilitychange"))
  }
}
