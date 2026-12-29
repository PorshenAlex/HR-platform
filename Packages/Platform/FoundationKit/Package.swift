// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_FoundationKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "FoundationKitAPI", targets: ["FoundationKitAPI"])
    ],
    targets: [
        .target(name: "FoundationKitAPI"),
        .testTarget(name: "FoundationKitTests", dependencies: ["FoundationKitAPI"])
    ]
)
