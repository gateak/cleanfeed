// Encodes WebKit content blocker JSON rules for each supported site.
import Foundation

public enum ContentRules {
  private struct Rule: Encodable {
    let trigger: Trigger
    let action: Action
  }

  private struct Trigger: Encodable {
    let urlFilter: String
    let ifDomain: [String]

    enum CodingKeys: String, CodingKey {
      case urlFilter = "url-filter"
      case ifDomain = "if-domain"
    }
  }

  private struct Action: Encodable {
    let type: String
  }

  public static func json(for site: Site) throws -> String {
    let rules = rules(for: site)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let data = try encoder.encode(rules)
    guard let string = String(data: data, encoding: .utf8) else {
      throw CocoaError(.fileWriteInapplicableStringEncoding)
    }
    return string
  }

  private static func rules(for site: Site) -> [Rule] {
    let domain: String
    let patterns: [String]

    switch site {
    case .youtube:
      domain = "*youtube.com"
      patterns = [
        "^https?://[^/]+/shorts$",
        "^https?://[^/]+/shorts/",
        "^https?://[^/]+/shorts\\?",
        "^https?://[^/]+/youtubei/v1/reel$",
        "^https?://[^/]+/youtubei/v1/reel/",
        "^https?://[^/]+/youtubei/v1/reel\\?",
      ]
    case .instagram:
      domain = "*instagram.com"
      patterns = [
        "^https?://[^/]+/reels?$",
        "^https?://[^/]+/reels?/",
        "^https?://[^/]+/reels?\\?",
        "^https?://[^/]+/[^/]+/reels?$",
        "^https?://[^/]+/[^/]+/reels?/",
        "^https?://[^/]+/[^/]+/reels?\\?",
        "^https?://[^/]+/api/v1/clips$",
        "^https?://[^/]+/api/v1/clips/",
        "^https?://[^/]+/api/v1/clips\\?",
      ]
    }

    return patterns.map { pattern in
      Rule(
        trigger: Trigger(urlFilter: pattern, ifDomain: [domain]),
        action: Action(type: "block")
      )
    }
  }
}
