// Verifies generated WebKit content blocker JSON rules for all supported sites.
import Core
import XCTest

#if canImport(WebKit)
  import WebKit
#endif

final class ContentRulesTests: XCTestCase {
  func testContentRulesJSONIsValidAndHasValidRegexes() throws {
    for site in Site.allCases {
      let json = try ContentRules.json(for: site)
      let data = try XCTUnwrap(json.data(using: .utf8))
      let parsed = try JSONSerialization.jsonObject(with: data)
      let rules = try XCTUnwrap(parsed as? [[String: Any]])
      XCTAssertFalse(rules.isEmpty)

      for rule in rules {
        let trigger = try XCTUnwrap(rule["trigger"] as? [String: Any])
        let pattern = try XCTUnwrap(trigger["url-filter"] as? String)
        let ifDomain = try XCTUnwrap(trigger["if-domain"] as? [String])
        let action = try XCTUnwrap(rule["action"] as? [String: String])

        XCTAssertFalse(ifDomain.isEmpty)
        XCTAssertEqual(action["type"], "block")
        XCTAssertFalse(pattern.contains("|"))
        _ = try NSRegularExpression(pattern: pattern)
      }
    }
  }

  #if canImport(WebKit)
    @MainActor
    func testContentRulesCompileWithWebKitStore() async throws {
      let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("cleanfeed-rules-\(UUID().uuidString)")
      let store = try XCTUnwrap(WKContentRuleListStore(url: tempDir))
      defer { try? FileManager.default.removeItem(at: tempDir) }

      for site in Site.allCases {
        let json = try ContentRules.json(for: site)
        let compiled = try await store.compileContentRuleList(
          forIdentifier: "test-\(site.rawValue)",
          encodedContentRuleList: json
        )
        XCTAssertNotNil(compiled)
      }
    }
  #endif
}
