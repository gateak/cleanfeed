// Tests URL navigation and API request blocking policies for YouTube and Instagram.
import Core
import XCTest

final class RoutePolicyTests: XCTestCase {
  func testYouTubeBlocksShortsPages() throws {
    let urls = [
      "https://m.youtube.com/shorts",
      "https://m.youtube.com/shorts/",
      "https://www.youtube.com/shorts/abc123?feature=share",
      "https://youtube.com/SHORTS/XYZ",
    ]
    for raw in urls {
      let url = try XCTUnwrap(URL(string: raw))
      XCTAssertEqual(
        RoutePolicy.evaluateNavigation(site: .youtube, url: url), .block(.youtubeShortsPage))
    }
  }

  func testYouTubeBlocksReelAPI() throws {
    let url = try XCTUnwrap(URL(string: "https://m.youtube.com/youtubei/v1/reel/reel_item_watch"))
    XCTAssertEqual(
      RoutePolicy.evaluateNavigation(site: .youtube, url: url), .block(.youtubeReelAPI))
  }

  func testYouTubeBlocksShortsBrowseRequestAndAllowsNormalBrowse() throws {
    let url = try XCTUnwrap(URL(string: "https://m.youtube.com/youtubei/v1/browse?key=test"))
    let shortsBody = #"{"browseId":"FEshorts","context":{}}"#
    let homeBody = #"{"browseId":"FEwhat_to_watch","context":{}}"#

    XCTAssertEqual(
      RoutePolicy.evaluateRequest(site: .youtube, url: url, body: shortsBody),
      .block(.youtubeShortsBrowse)
    )
    XCTAssertEqual(RoutePolicy.evaluateRequest(site: .youtube, url: url, body: homeBody), .allow)
    XCTAssertEqual(RoutePolicy.evaluateRequest(site: .youtube, url: url, body: nil), .allow)
  }

  func testYouTubeAllowsWatchSearchAndGoogleLogin() throws {
    let urls = [
      "https://m.youtube.com/",
      "https://m.youtube.com/watch?v=dQw4w9WgXcQ",
      "https://m.youtube.com/results?search_query=shorts+tutorial",
      "https://m.youtube.com/@creator/videos",
      "https://accounts.google.com/v3/signin/identifier",
    ]
    for raw in urls {
      let url = try XCTUnwrap(URL(string: raw))
      XCTAssertEqual(RoutePolicy.evaluateNavigation(site: .youtube, url: url), .allow)
    }
  }

  func testInstagramBlocksReelsPagesAndUserReels() throws {
    let urls = [
      "https://www.instagram.com/reels/",
      "https://www.instagram.com/reel/Cx12345/",
      "https://instagram.com/reels?utm_source=ig_web",
      "https://www.instagram.com/nasa/reels/",
      "https://www.instagram.com/nasa/reel/Cx12345/",
    ]
    for raw in urls {
      let url = try XCTUnwrap(URL(string: raw))
      XCTAssertEqual(
        RoutePolicy.evaluateNavigation(site: .instagram, url: url),
        .block(.instagramReelsPage)
      )
    }
  }

  func testInstagramBlocksClipsAPIAndReelsGraphQL() throws {
    let clipsURL = try XCTUnwrap(URL(string: "https://www.instagram.com/api/v1/clips/user/"))
    XCTAssertEqual(
      RoutePolicy.evaluateNavigation(site: .instagram, url: clipsURL),
      .block(.instagramClipsAPI)
    )

    let graphURL = try XCTUnwrap(URL(string: "https://www.instagram.com/graphql/query"))
    let reelsQuery = "fb_api_req_friendly_name=PolarisClipsTabRootQuery&variables=%7B%7D"
    let chainedQuery =
      "fb_api_req_friendly_name=PolarisClipsViewerQuery&doc=xdt_api__v1__clips__chained_clips"
    let dmWithClipsTextQuery =
      "fb_api_req_friendly_name=PolarisDirectSendMessage&variables=%7B%22text%22%3A"
      + "%22polarisclips+clips_chain%22%7D"
    let feedQuery = "fb_api_req_friendly_name=PolarisHomeFeedPaginationQuery&variables=%7B%7D"
    let storiesQuery =
      "fb_api_req_friendly_name=PolarisStoriesV3ReelPageGalleryQuery&variables=%7B%7D"
    let dmQuery = "fb_api_req_friendly_name=PolarisDirectInboxQuery&variables=%7B%7D"

    XCTAssertEqual(
      RoutePolicy.evaluateRequest(site: .instagram, url: graphURL, body: reelsQuery),
      .block(.instagramReelsGraphQL)
    )
    XCTAssertEqual(
      RoutePolicy.evaluateRequest(site: .instagram, url: graphURL, body: chainedQuery),
      .block(.instagramReelsGraphQL)
    )
    XCTAssertEqual(
      RoutePolicy.evaluateRequest(site: .instagram, url: graphURL, body: dmWithClipsTextQuery),
      .allow
    )
    XCTAssertEqual(
      RoutePolicy.evaluateRequest(site: .instagram, url: graphURL, body: feedQuery),
      .allow
    )
    XCTAssertEqual(
      RoutePolicy.evaluateRequest(site: .instagram, url: graphURL, body: storiesQuery),
      .allow
    )
    XCTAssertEqual(
      RoutePolicy.evaluateRequest(site: .instagram, url: graphURL, body: dmQuery),
      .allow
    )
  }

  func testInstagramAllowsFeedPostsStoriesDirectAndLogin() throws {
    let urls = [
      "https://www.instagram.com/",
      "https://www.instagram.com/p/Cx12345/",
      "https://www.instagram.com/stories/nasa/12345/",
      "https://www.instagram.com/direct/inbox/",
      "https://www.instagram.com/reels_archive_user/",
      "https://www.instagram.com/accounts/login/?next=%2Freels%2F",
    ]
    for raw in urls {
      let url = try XCTUnwrap(URL(string: raw))
      XCTAssertEqual(RoutePolicy.evaluateNavigation(site: .instagram, url: url), .allow)
    }
  }

  func testInstagramFeedPathDetectionAllowsProfilesStoriesDMsAndPosts() throws {
    let feedURLs = [
      "https://www.instagram.com/",
      "https://www.instagram.com/explore/",
      "https://www.instagram.com/explore/tags/swift/",
    ]
    for raw in feedURLs {
      let url = try XCTUnwrap(URL(string: raw))
      XCTAssertTrue(RoutePolicy.isInstagramFeedPath(url: url))
    }

    let lookupAndExempt = [
      "https://www.instagram.com/direct/inbox/",
      "https://www.instagram.com/stories/nasa/123/",
      "https://www.instagram.com/nasa/",
      "https://www.instagram.com/p/Cx12345/",
      "https://www.instagram.com/accounts/login/",
    ]
    for raw in lookupAndExempt {
      let url = try XCTUnwrap(URL(string: raw))
      XCTAssertFalse(RoutePolicy.isInstagramFeedPath(url: url))
    }
  }

  func testBothSitesBlockExternalAppRedirectsAndAllowAboutBlank() throws {
    let blocked = [
      "instagram://app",
      "youtube://watch?v=123",
      "vnd.youtube://shorts/abc",
      "itms-apps://itunes.apple.com/app/id389801252",
      "https://apps.apple.com/us/app/instagram/id389801252",
      "https://itunes.apple.com/app/id544007664",
    ]
    for site in Site.allCases {
      for raw in blocked {
        let url = try XCTUnwrap(URL(string: raw))
        XCTAssertEqual(
          RoutePolicy.evaluateNavigation(site: site, url: url),
          .block(.externalAppRedirect)
        )
      }
      let aboutBlank = try XCTUnwrap(URL(string: "about:blank"))
      XCTAssertEqual(RoutePolicy.evaluateNavigation(site: site, url: aboutBlank), .allow)
    }
  }
}
