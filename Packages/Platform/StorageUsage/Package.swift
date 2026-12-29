// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_StorageUsage",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "StorageUsageAPI", targets: ["StorageUsageAPI"]),
        .library(name: "StorageUsageImpl", targets: ["StorageUsageImpl"])
    ],
    targets: [
        .target(name: "StorageUsageAPI"),
        .target(name: "StorageUsageImpl", dependencies: ["StorageUsageAPI"]),
        .testTarget(name: "StorageUsageTests", dependencies: ["StorageUsageAPI", "StorageUsageImpl"])
    ]
)
