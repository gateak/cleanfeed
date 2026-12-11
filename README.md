# CleanFeed

CleanFeed builds two separate iOS apps from one shared codebase. `CleanTube` opens YouTube and blocks Shorts. `CleanGram` opens Instagram and blocks Reels. Both apps use `WKWebView` with four filter layers: WebKit content rules, navigation checks, fetch/XHR/history hooks, and CSS display rules.

## App Store limit

Apple App Review rejects standalone `WKWebView` wrappers of third-party websites under Guidelines 4.2 and 5.2.2. Build these apps for your own iPhone with Xcode or SideStore.

## Requirements

- macOS with Xcode and Swift 6
- `xcodegen` (`brew install xcodegen`)

## Prepare and install on iPhone

1. Copy `Local.xcconfig.example` to `Local.xcconfig`.
2. Open `Local.xcconfig`. Set your `DEVELOPMENT_TEAM` and a unique `BUNDLE_ID_PREFIX`.
3. Run `xcodegen generate` to create `CleanFeed.xcodeproj`.
4. Open `CleanFeed.xcodeproj` in Xcode.
5. Select the `CleanTube` scheme and your iPhone, then run the app.
6. Select the `CleanGram` scheme and your iPhone, then run the app.

## Checks

Run `./check` before every commit. It runs four gates: `format`, `lint`, `test`, and `build`.
