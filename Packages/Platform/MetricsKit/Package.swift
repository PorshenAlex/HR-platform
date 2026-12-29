// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_MetricsKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "MetricsKitTestKit", targets: ["MetricsKitTestKit"]),
        .library(name: "MetricsKitAPI", targets: ["MetricsKitAPI"]),
        .library(name: "MetricsKitImpl", targets: ["MetricsKitImpl"])
    ],
    dependencies: [
        .package(path: "../FoundationKit")
    ],
    targets: [
        .target(name: "MetricsKitAPI"),
        .target(name: "MetricsKitImpl", dependencies: [
            "MetricsKitAPI",
            .product(name: "FoundationKitAPI", package: "FoundationKit")
        ]),
        .target(name: "MetricsKitTestKit", dependencies: ["MetricsKitAPI"]),
        .testTarget(name: "MetricsKitTests", dependencies: ["MetricsKitTestKit", "MetricsKitAPI", "MetricsKitImpl",
            .product(name: "FoundationKitAPI", package: "FoundationKit")])
    ]
)
