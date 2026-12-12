// Evaluates navigation URLs and API requests against per-site block rules.
import Foundation

public enum BlockReason: String, Equatable, Sendable {
  case youtubeShortsPage
  case youtubeReelAPI
  case youtubeShortsBrowse
  case instagramReelsPage
  case instagramClipsAPI
  case instagramReelsGraphQL
  case instagramQuotaExceeded
  case externalAppRedirect
}

public enum Verdict: Equatable, Sendable {
  case allow
  case block(BlockReason)
}

public enum RoutePolicy {
  private static let allowedSchemes: Set<String> = ["http", "https", "about", "blob", "data"]
  private static let appStoreHosts: Set<String> = ["apps.apple.com", "itunes.apple.com"]
  private static let instagramExemptPrefixes: Set<String> = [
    "direct",
    "stories",
    "accounts",
    "challenge",
    "oauth",
  ]

  public static let youtubeBrowsePath = "/youtubei/v1/browse"
  public static let youtubeShortsMarker = "feshorts"
  public static let instagramGraphQLPaths = ["/graphql/query", "/api/graphql"]
  public static let instagramGraphQLMarkers = [
    "polarisclips",
    "clipstab",
    "reelstab",
    "clips_home",
    "xdt_api__v1__clips__home_connection",
    "clips_tab_desktop",
    "usepolarisclips",
    "xdt_api__v1__clips",
    "clips_chain",
    "chained_clips",
    "clipsviewer",
    "clips_connected",
    "clips_discover",
    "clips_feed",
    "clips_audio",
    "polaris_clips",
  ]

  public static func isInstagramQuotaExempt(url: URL) -> Bool {
    guard let host = url.host?.lowercased(), isInstagramHost(host) else {
      return true
    }
    let segments = normalizedSegments(from: url)
    guard let first = segments.first else {
      return false
    }
    return instagramExemptPrefixes.contains(first)
  }

  public static func evaluateNavigation(
    site: Site,
    url: URL,
    isQuotaLocked: Bool = false
  ) -> Verdict {
    if let scheme = url.scheme?.lowercased(), !allowedSchemes.contains(scheme) {
      return .block(.externalAppRedirect)
    }

    guard let host = url.host?.lowercased() else {
      return .allow
    }
    if appStoreHosts.contains(host) {
      return .block(.externalAppRedirect)
    }

    let segments = normalizedSegments(from: url)

    switch site {
    case .youtube:
      return evaluateYouTubeNavigation(host: host, segments: segments)
    case .instagram:
      return evaluateInstagramNavigation(
        host: host,
        segments: segments,
        isQuotaLocked: isQuotaLocked
      )
    }
  }

  public static func evaluateRequest(site: Site, url: URL, body: String?) -> Verdict {
    let navigationVerdict = evaluateNavigation(site: site, url: url)
    if navigationVerdict != .allow {
      return navigationVerdict
    }

    guard let host = url.host?.lowercased(), let body else {
      return .allow
    }
    let path = normalizedPath(from: url)
    let lowerBody = body.lowercased()

    switch site {
    case .youtube:
      if isYouTubeHost(host), path == youtubeBrowsePath,
        lowerBody.contains(youtubeShortsMarker)
      {
        return .block(.youtubeShortsBrowse)
      }
      return .allow
    case .instagram:
      if isInstagramHost(host), instagramGraphQLPaths.contains(path),
        instagramGraphQLMarkers.contains(where: { lowerBody.contains($0) })
      {
        return .block(.instagramReelsGraphQL)
      }
      return .allow
    }
  }

  private static func evaluateYouTubeNavigation(host: String, segments: [String]) -> Verdict {
    guard isYouTubeHost(host) else {
      return .allow
    }
    if segments.first == "shorts" {
      return .block(.youtubeShortsPage)
    }
    if segments.starts(with: ["youtubei", "v1", "reel"]) {
      return .block(.youtubeReelAPI)
    }
    return .allow
  }

  private static func evaluateInstagramNavigation(
    host: String,
    segments: [String],
    isQuotaLocked: Bool
  ) -> Verdict {
    guard isInstagramHost(host) else {
      return .allow
    }
    if segments.first == "reel" || segments.first == "reels" {
      return .block(.instagramReelsPage)
    }
    if segments.count >= 2, segments[1] == "reel" || segments[1] == "reels" {
      return .block(.instagramReelsPage)
    }
    if segments.starts(with: ["api", "v1", "clips"]) {
      return .block(.instagramClipsAPI)
    }
    if isQuotaLocked, segments.first == "explore" {
      return .block(.instagramQuotaExceeded)
    }
    return .allow
  }

  private static func normalizedSegments(from url: URL) -> [String] {
    url.path.split(separator: "/").map { $0.lowercased() }
  }

  private static func normalizedPath(from url: URL) -> String {
    let joined = normalizedSegments(from: url).joined(separator: "/")
    return "/\(joined)"
  }

  private static func isYouTubeHost(_ host: String) -> Bool {
    host == "youtube.com" || host.hasSuffix(".youtube.com")
  }

  private static func isInstagramHost(_ host: String) -> Bool {
    host == "instagram.com" || host.hasSuffix(".instagram.com")
  }
}
