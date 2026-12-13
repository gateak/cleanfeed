// Tests the 10-minute Instagram feed scroll budget per 2-hour window.
import Core
import XCTest

final class FeedBudgetTests: XCTestCase {
  func testDefaultBudgetIsTenMinutesPerTwoHours() {
    let budget = FeedBudget()
    XCTAssertEqual(budget.allowSeconds, 600)
    XCTAssertEqual(budget.windowSeconds, 7_200)
    XCTAssertEqual(FeedBudget.instagramAllowSeconds, 600)
    XCTAssertEqual(FeedBudget.instagramWindowSeconds, 7_200)
  }

  func testTracksIncrementalUsageAndLocksAtTenMinutes() {
    var budget = FeedBudget()

    let s1 = budget.recordUsage(seconds: 300, now: 1000)
    XCTAssertEqual(s1.usedSeconds, 300)
    XCTAssertEqual(s1.remainingSeconds, 300)
    XCTAssertFalse(s1.isLocked)
    XCTAssertEqual(s1.unlockInSeconds, 0)

    let s2 = budget.recordUsage(seconds: 300, now: 1300)
    XCTAssertEqual(s2.usedSeconds, 600)
    XCTAssertEqual(s2.remainingSeconds, 0)
    XCTAssertTrue(s2.isLocked)
    XCTAssertEqual(s2.unlockInSeconds, 6_900)

    let s3 = budget.recordUsage(seconds: 60, now: 1400)
    XCTAssertEqual(s3.usedSeconds, 600)
    XCTAssertTrue(s3.isLocked)
    XCTAssertEqual(s3.unlockInSeconds, 6_800)
  }

  func testResetsAfterTwoHourWindowExpires() {
    var budget = FeedBudget()
    budget.recordUsage(seconds: 600, now: 1000)
    XCTAssertTrue(budget.snapshot(now: 5000).isLocked)

    let resetSnap = budget.snapshot(now: 8_200)
    XCTAssertEqual(resetSnap.usedSeconds, 0)
    XCTAssertEqual(resetSnap.remainingSeconds, 600)
    XCTAssertFalse(resetSnap.isLocked)
    XCTAssertEqual(resetSnap.unlockInSeconds, 0)

    let nextTick = budget.recordUsage(seconds: 5, now: 8_200)
    XCTAssertEqual(nextTick.usedSeconds, 5)
    XCTAssertFalse(nextTick.isLocked)
  }

  func testFeedBudgetStateCodableRoundTrip() throws {
    let state = FeedBudgetState(windowStart: 12_345, usedSeconds: 425)
    let data = try JSONEncoder().encode(state)
    let decoded = try JSONDecoder().decode(FeedBudgetState.self, from: data)
    XCTAssertEqual(decoded, state)
  }
}
