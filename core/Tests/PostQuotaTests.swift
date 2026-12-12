// Tests rolling daily Instagram post quota tracking, locking, and pruning.
import Core
import XCTest

final class PostQuotaTests: XCTestCase {
  func testDefaultQuotaIsOneHundredPostsInTwentyFourHours() {
    let quota = PostQuota()
    XCTAssertEqual(quota.limit, 100)
    XCTAssertEqual(quota.windowSeconds, 86_400)
    XCTAssertEqual(PostQuota.instagramDailyLimit, 100)
    XCTAssertEqual(PostQuota.windowSeconds, 86_400)
  }

  func testCountsUniquePostsAndIgnoresDuplicatesOrEmptyIDs() {
    var quota = PostQuota(limit: 3, windowSeconds: 86_400)

    let s1 = quota.record(postID: "/p/abc", now: 100)
    XCTAssertEqual(s1.viewedCount, 1)
    XCTAssertFalse(s1.isLocked)

    let sDup = quota.record(postID: "/p/abc", now: 110)
    XCTAssertEqual(sDup.viewedCount, 1)

    let sEmpty = quota.record(postID: "   ", now: 120)
    XCTAssertEqual(sEmpty.viewedCount, 1)

    let s2 = quota.record(postID: "/p/def", now: 130)
    XCTAssertEqual(s2.viewedCount, 2)
    XCTAssertFalse(s2.isLocked)
  }

  func testLocksAtLimitAndComputesUnlockCountdown() {
    var quota = PostQuota()
    for index in 0..<99 {
      let snap = quota.record(postID: "/p/\(index)", now: Double(1000 + index))
      XCTAssertFalse(snap.isLocked)
    }

    let locked = quota.record(postID: "/p/99", now: 1100)
    XCTAssertEqual(locked.viewedCount, 100)
    XCTAssertTrue(locked.isLocked)
    XCTAssertEqual(locked.unlockInSeconds, 86_300)

    let extra = quota.record(postID: "/p/100", now: 1120)
    XCTAssertEqual(extra.viewedCount, 100)
    XCTAssertEqual(extra.unlockInSeconds, 86_280)
  }

  func testPrunesExpiredEventsAfterRollingWindow() {
    var quota = PostQuota(limit: 2, windowSeconds: 86_400)
    quota.record(postID: "/p/one", now: 1000)
    let locked = quota.record(postID: "/p/two", now: 2000)
    XCTAssertTrue(locked.isLocked)

    let unlocked = quota.snapshot(now: 87_400)
    XCTAssertEqual(unlocked.viewedCount, 1)
    XCTAssertFalse(unlocked.isLocked)
    XCTAssertEqual(unlocked.unlockInSeconds, 0)
  }

  func testPostViewEventCodableRoundTrip() throws {
    let events = [
      PostViewEvent(id: "/p/one", timestamp: 1000),
      PostViewEvent(id: "/p/two", timestamp: 2000),
    ]
    let data = try JSONEncoder().encode(events)
    let decoded = try JSONDecoder().decode([PostViewEvent].self, from: data)
    XCTAssertEqual(decoded, events)
  }
}
