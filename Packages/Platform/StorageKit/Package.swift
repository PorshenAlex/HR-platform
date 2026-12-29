// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_StorageKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "StorageKitAPI", targets: ["StorageKitAPI"]),
        .library(name: "StorageKitImpl", targets: ["StorageKitImpl"])
    ],
    targets: [
        .target(name: "StorageKitAPI"),
        .target(name: "StorageKitImpl", dependencies: ["StorageKitAPI"]),
        .testTarget(name: "StorageKitTests", dependencies: ["StorageKitAPI", "StorageKitImpl"])
    ]
)
