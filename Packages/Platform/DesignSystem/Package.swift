// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_DesignSystem",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "DesignSystemAPI", targets: ["DesignSystemAPI"]),
        .library(name: "DesignSystemImpl", targets: ["DesignSystemImpl"])
    ],
    targets: [
        .target(name: "DesignSystemAPI"),
        .target(name: "DesignSystemImpl", dependencies: ["DesignSystemAPI"]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystemAPI"])
    ]
)
