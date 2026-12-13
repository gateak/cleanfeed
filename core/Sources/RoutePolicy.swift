// Evaluates navigation URLs and API requests against per-site block rules.
import Foundation

public enum BlockReason: String, Equatable, Sendable {
  case youtubeShortsPage
  case youtubeReelAPI
  case youtubeShortsBrowse
  case instagramReelsPage
  case instagramClipsAPI
  case instagramReelsGraphQL
  case externalAppRedirect
}

public enum Verdict: Equatable, Sendable {
  case allow
  case block(BlockReason)
}

public enum RoutePolicy {
  private static let allowedSchemes: Set<String> = ["http", "https", "about", "blob", "data"]
  private static let appStoreHosts: Set<String> = ["apps.apple.com", "itunes.apple.com"]

  public static let youtubeBrowsePath = "/youtubei/v1/browse"
  public static let youtubeShortsMarker = "feshorts"
  public static let instagramGraphQLPaths = ["/graphql/query", "/api/graphql"]
  public static let instagramGraphQLMarkers = [
    "polarisclips",
    "clipstab",
    "reelstab",
    "clips_home",
    "xdt_api__v1__clips__home_connection",
    "xdt_api__v1__clips__chained",
    "clips_tab_desktop",
    "usepolarisclips",
    "clips_chain",
    "chained_clips",
    "clipsviewer",
  ]

  public static func isInstagramFeedPath(url: URL) -> Bool {
    guard let host = url.host?.lowercased(), isInstagramHost(host) else {
      return false
    }
    let segments = normalizedSegments(from: url)
    return segments.isEmpty || segments.first == "explore"
  }

  public static func evaluateNavigation(site: Site, url: URL) -> Verdict {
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
      return evaluateInstagramNavigation(host: host, segments: segments)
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

    switch site {
    case .youtube:
      if isYouTubeHost(host), path == youtubeBrowsePath,
        body.lowercased().contains(youtubeShortsMarker)
      {
        return .block(.youtubeShortsBrowse)
      }
      return .allow
    case .instagram:
      let target = extractOperationTarget(from: body)
      if isInstagramHost(host), instagramGraphQLPaths.contains(path),
        instagramGraphQLMarkers.contains(where: { target.contains($0) })
      {
        return .block(.instagramReelsGraphQL)
      }
      return .allow
    }
  }

  private static func extractOperationTarget(from body: String) -> String {
    if let range = body.range(of: "fb_api_req_friendly_name=") {
      let after = body[range.upperBound...]
      let value = after.split(separator: "&", maxSplits: 1).first ?? ""
      let decoded = String(value).removingPercentEncoding ?? String(value)
      return decoded.lowercased()
    }
    if let data = body.data(using: .utf8),
      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let opName = json["operationName"] as? String
    {
      return opName.lowercased()
    }
    return body.lowercased()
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

  private static func evaluateInstagramNavigation(host: String, segments: [String]) -> Verdict {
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
