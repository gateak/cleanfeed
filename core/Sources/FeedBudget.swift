// Tracks Instagram feed scroll time within a 10-minute budget per 2-hour window.
import Foundation

public struct FeedBudgetState: Codable, Equatable, Sendable {
  public var windowStart: TimeInterval?
  public var usedSeconds: TimeInterval

  public init(windowStart: TimeInterval? = nil, usedSeconds: TimeInterval = 0) {
    self.windowStart = windowStart
    self.usedSeconds = usedSeconds
  }
}

public struct BudgetSnapshot: Equatable, Sendable {
  public let usedSeconds: Int
  public let allowSeconds: Int
  public let remainingSeconds: Int
  public let isLocked: Bool
  public let unlockInSeconds: Int

  public init(
    usedSeconds: Int,
    allowSeconds: Int,
    remainingSeconds: Int,
    isLocked: Bool,
    unlockInSeconds: Int
  ) {
    self.usedSeconds = usedSeconds
    self.allowSeconds = allowSeconds
    self.remainingSeconds = remainingSeconds
    self.isLocked = isLocked
    self.unlockInSeconds = unlockInSeconds
  }
}

public struct FeedBudget: Equatable, Sendable {
  public static let instagramAllowSeconds: TimeInterval = 600
  public static let instagramWindowSeconds: TimeInterval = 7_200

  public let allowSeconds: TimeInterval
  public let windowSeconds: TimeInterval
  public private(set) var state: FeedBudgetState

  public init(
    allowSeconds: TimeInterval = FeedBudget.instagramAllowSeconds,
    windowSeconds: TimeInterval = FeedBudget.instagramWindowSeconds,
    state: FeedBudgetState = FeedBudgetState()
  ) {
    self.allowSeconds = max(1, allowSeconds)
    self.windowSeconds = max(1, windowSeconds)
    self.state = state
  }

  public mutating func resetIfExpired(now: TimeInterval) {
    guard let start = state.windowStart else {
      return
    }
    if now >= start + windowSeconds || now < start {
      state = FeedBudgetState()
    }
  }

  @discardableResult
  public mutating func recordUsage(seconds: TimeInterval, now: TimeInterval) -> BudgetSnapshot {
    resetIfExpired(now: now)
    let delta = max(0, seconds)
    if delta > 0 {
      if state.windowStart == nil {
        state.windowStart = now
      }
      state.usedSeconds = min(allowSeconds, state.usedSeconds + delta)
    }
    return snapshot(now: now)
  }

  public func snapshot(now: TimeInterval) -> BudgetSnapshot {
    let activeUsed: TimeInterval
    let activeStart: TimeInterval?
    if let start = state.windowStart, now < start + windowSeconds, now >= start {
      activeUsed = min(allowSeconds, max(0, state.usedSeconds))
      activeStart = start
    } else {
      activeUsed = 0
      activeStart = nil
    }

    let usedInt = Int(activeUsed.rounded(.down))
    let allowInt = Int(allowSeconds.rounded(.down))
    let remainingInt = max(0, allowInt - usedInt)
    let isLocked = activeUsed >= allowSeconds
    let unlockInSeconds: Int
    if isLocked, let start = activeStart {
      unlockInSeconds = max(1, Int(ceil((start + windowSeconds) - now)))
    } else {
      unlockInSeconds = 0
    }
    return BudgetSnapshot(
      usedSeconds: usedInt,
      allowSeconds: allowInt,
      remainingSeconds: remainingInt,
      isLocked: isLocked,
      unlockInSeconds: unlockInSeconds
    )
  }
}
