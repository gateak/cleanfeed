// Tests rolling hourly Instagram post quota tracking, locking, and pruning.
import Core
import XCTest

final class PostQuotaTests: XCTestCase {
  func testCountsUniquePostsAndIgnoresDuplicatesOrEmptyIDs() {
    var quota = PostQuota(limit: 3, windowSeconds: 3600)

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
    var quota = PostQuota(limit: 50, windowSeconds: 3600)
    for index in 0..<49 {
      let snap = quota.record(postID: "/p/\(index)", now: Double(1000 + index))
      XCTAssertFalse(snap.isLocked)
    }

    let locked = quota.record(postID: "/p/49", now: 1050)
    XCTAssertEqual(locked.viewedCount, 50)
    XCTAssertTrue(locked.isLocked)
    XCTAssertEqual(locked.unlockInSeconds, 3550)

    let extra = quota.record(postID: "/p/50", now: 1060)
    XCTAssertEqual(extra.viewedCount, 50)
    XCTAssertEqual(extra.unlockInSeconds, 3540)
  }

  func testPrunesExpiredEventsAfterRollingWindow() {
    var quota = PostQuota(limit: 2, windowSeconds: 3600)
    quota.record(postID: "/p/one", now: 1000)
    let locked = quota.record(postID: "/p/two", now: 2000)
    XCTAssertTrue(locked.isLocked)

    let unlocked = quota.snapshot(now: 4600)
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
