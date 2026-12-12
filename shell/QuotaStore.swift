// Persists Instagram post view timestamps across app launches in UserDefaults.
import Core
import Foundation

@MainActor
public final class QuotaStore {
  private static let storageKey = "cleanfeed.instagram.quota.v1"
  private let defaults: UserDefaults
  private var quota: PostQuota

  public init(
    limit: Int = PostQuota.instagramHourlyLimit,
    defaults: UserDefaults = .standard
  ) {
    self.defaults = defaults
    let savedEvents = Self.loadEvents(from: defaults)
    self.quota = PostQuota(limit: limit, events: savedEvents)
  }

  @discardableResult
  public func record(postID: String) -> QuotaSnapshot {
    let now = Date().timeIntervalSince1970
    let result = quota.record(postID: postID, now: now)
    saveEvents()
    return result
  }

  public func snapshot() -> QuotaSnapshot {
    let now = Date().timeIntervalSince1970
    quota.prune(now: now)
    saveEvents()
    return quota.snapshot(now: now)
  }

  private func saveEvents() {
    if let data = try? JSONEncoder().encode(quota.events) {
      defaults.set(data, forKey: Self.storageKey)
    }
  }

  private static func loadEvents(from defaults: UserDefaults) -> [PostViewEvent] {
    guard let data = defaults.data(forKey: storageKey),
      let events = try? JSONDecoder().decode([PostViewEvent].self, from: data)
    else {
      return []
    }
    return events
  }
}
