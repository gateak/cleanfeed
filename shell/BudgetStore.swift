// Persists Instagram feed scroll budget across app launches in UserDefaults.
import Core
import Foundation

@MainActor
public final class BudgetStore {
  private static let storageKey = "cleanfeed.instagram.budget.v1"
  private let defaults: UserDefaults
  private var budget: FeedBudget

  public init(
    allowSeconds: TimeInterval = FeedBudget.instagramAllowSeconds,
    windowSeconds: TimeInterval = FeedBudget.instagramWindowSeconds,
    defaults: UserDefaults = .standard
  ) {
    self.defaults = defaults
    let savedState = Self.loadState(from: defaults)
    self.budget = FeedBudget(
      allowSeconds: allowSeconds,
      windowSeconds: windowSeconds,
      state: savedState
    )
  }

  @discardableResult
  public func recordUsage(seconds: TimeInterval) -> BudgetSnapshot {
    let now = Date().timeIntervalSince1970
    let result = budget.recordUsage(seconds: seconds, now: now)
    saveState()
    return result
  }

  public func snapshot() -> BudgetSnapshot {
    let now = Date().timeIntervalSince1970
    budget.resetIfExpired(now: now)
    saveState()
    return budget.snapshot(now: now)
  }

  private func saveState() {
    if let data = try? JSONEncoder().encode(budget.state) {
      defaults.set(data, forKey: Self.storageKey)
    }
  }

  private static func loadState(from defaults: UserDefaults) -> FeedBudgetState {
    guard let data = defaults.data(forKey: storageKey),
      let state = try? JSONDecoder().decode(FeedBudgetState.self, from: data)
    else {
      return FeedBudgetState()
    }
    return state
  }
}
