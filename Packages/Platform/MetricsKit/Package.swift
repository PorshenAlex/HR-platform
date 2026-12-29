// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_MetricsKit",
    platforms: [.iOS(.v17)],
    products: [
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
        .testTarget(name: "MetricsKitTests", dependencies: ["MetricsKitAPI", "MetricsKitImpl",
            .product(name: "FoundationKitAPI", package: "FoundationKit")])
    ]
)
