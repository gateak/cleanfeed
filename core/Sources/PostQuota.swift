// Tracks unique Instagram post views within a rolling 60-minute quota window.
import Foundation

public struct PostViewEvent: Codable, Equatable, Sendable {
  public let id: String
  public let timestamp: TimeInterval

  public init(id: String, timestamp: TimeInterval) {
    self.id = id
    self.timestamp = timestamp
  }
}

public struct QuotaSnapshot: Equatable, Sendable {
  public let viewedCount: Int
  public let limit: Int
  public let isLocked: Bool
  public let unlockInSeconds: Int

  public init(viewedCount: Int, limit: Int, isLocked: Bool, unlockInSeconds: Int) {
    self.viewedCount = viewedCount
    self.limit = limit
    self.isLocked = isLocked
    self.unlockInSeconds = unlockInSeconds
  }
}

public struct PostQuota: Equatable, Sendable {
  public static let instagramHourlyLimit = 50
  public static let windowSeconds: TimeInterval = 3600

  public let limit: Int
  public let windowSeconds: TimeInterval
  public private(set) var events: [PostViewEvent]

  public init(
    limit: Int = PostQuota.instagramHourlyLimit,
    windowSeconds: TimeInterval = PostQuota.windowSeconds,
    events: [PostViewEvent] = []
  ) {
    self.limit = max(1, limit)
    self.windowSeconds = max(1, windowSeconds)
    self.events = events
  }

  public mutating func prune(now: TimeInterval) {
    let cutoff = now - windowSeconds
    events.removeAll { $0.timestamp <= cutoff }
  }

  @discardableResult
  public mutating func record(postID: String, now: TimeInterval) -> QuotaSnapshot {
    prune(now: now)
    let trimmed = postID.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty, !events.contains(where: { $0.id == trimmed }), events.count < limit {
      events.append(PostViewEvent(id: trimmed, timestamp: now))
    }
    return snapshot(now: now)
  }

  public func snapshot(now: TimeInterval) -> QuotaSnapshot {
    let cutoff = now - windowSeconds
    let active = events.filter { $0.timestamp > cutoff }
    let count = active.count
    let isLocked = count >= limit
    let unlockInSeconds: Int
    if isLocked, let oldest = active.map(\.timestamp).min() {
      unlockInSeconds = max(1, Int(ceil((oldest + windowSeconds) - now)))
    } else {
      unlockInSeconds = 0
    }
    return QuotaSnapshot(
      viewedCount: count,
      limit: limit,
      isLocked: isLocked,
      unlockInSeconds: unlockInSeconds
    )
  }
}
