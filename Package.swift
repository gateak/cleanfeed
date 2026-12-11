// swift-tools-version: 6.0
// Declares the Core Swift package and its unit tests.
import PackageDescription

let package = Package(
  name: "CleanFeed",
  platforms: [
    .iOS(.v17),
    .macOS(.v14),
  ],
  products: [
    .library(
      name: "Core",
      targets: ["Core"]
    )
  ],
  targets: [
    .target(
      name: "Core",
      path: "core/Sources"
    ),
    .testTarget(
      name: "CoreTests",
      dependencies: ["Core"],
      path: "core/Tests"
    ),
  ]
)
