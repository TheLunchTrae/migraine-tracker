// swift-tools-version: 6.4
import PackageDescription

let package = Package(
  name: "MigraineTrackerCore",
  platforms: [.iOS("27.1")],
  products: [.library(name: "MigraineTrackerCore", targets: ["MigraineTrackerCore"])],
  targets: [
    .target(name: "MigraineTrackerCore", swiftSettings: [.treatAllWarnings(as: .error)]),
    .testTarget(
      name: "MigraineTrackerCoreTests", dependencies: ["MigraineTrackerCore"],
      swiftSettings: [.treatAllWarnings(as: .error)]),
  ]
)
