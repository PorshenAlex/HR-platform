// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_EntityStore",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "EntityStoreAPI", targets: ["EntityStoreAPI"]),
        .library(name: "EntityStoreImpl", targets: ["EntityStoreImpl"])
    ],
    targets: [
        .target(name: "EntityStoreAPI"),
        .target(name: "EntityStoreImpl", dependencies: ["EntityStoreAPI"]),
        .testTarget(name: "EntityStoreTests", dependencies: ["EntityStoreAPI", "EntityStoreImpl"])
    ]
)
