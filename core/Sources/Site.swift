// Defines supported sites and their browser defaults.
import Foundation

public enum Site: String, CaseIterable, Sendable {
  case youtube
  case instagram

  public var title: String {
    switch self {
    case .youtube:
      return "YouTube"
    case .instagram:
      return "Instagram"
    }
  }

  public var blockedItemLabel: String {
    switch self {
    case .youtube:
      return "Shorts"
    case .instagram:
      return "Reels"
    }
  }

  public var homeURL: URL {
    switch self {
    case .youtube:
      return makeStaticURL("https://m.youtube.com/")
    case .instagram:
      return makeStaticURL("https://www.instagram.com/")
    }
  }

  public var userAgent: String {
    let prefix = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) "
    let suffix = "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
    return prefix + suffix
  }
}

private func makeStaticURL(_ raw: String) -> URL {
  guard let url = URL(string: raw) else {
    preconditionFailure("Invalid static URL")
  }
  return url
}
