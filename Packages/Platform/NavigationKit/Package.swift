// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_NavigationKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "NavigationKitAPI", targets: ["NavigationKitAPI"]),
        .library(name: "NavigationKitImpl", targets: ["NavigationKitImpl"])
    ],
    targets: [
        .target(name: "NavigationKitAPI"),
        .target(name: "NavigationKitImpl", dependencies: ["NavigationKitAPI"]),
        .testTarget(name: "NavigationKitTests", dependencies: ["NavigationKitAPI", "NavigationKitImpl"])
    ]
)
