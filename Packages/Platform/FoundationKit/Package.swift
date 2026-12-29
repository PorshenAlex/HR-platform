// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_FoundationKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "FoundationKitTestKit", targets: ["FoundationKitTestKit"]),
        .library(name: "FoundationKitAPI", targets: ["FoundationKitAPI"])
    ],
    targets: [
        .target(name: "FoundationKitAPI"),
        .target(name: "FoundationKitTestKit", dependencies: ["FoundationKitAPI"]),
        .testTarget(name: "FoundationKitTests", dependencies: ["FoundationKitTestKit", "FoundationKitAPI"])
    ]
)
