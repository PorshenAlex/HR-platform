// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_RemoteConfig",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "RemoteConfigTestKit", targets: ["RemoteConfigTestKit"]),
        .library(name: "RemoteConfigAPI", targets: ["RemoteConfigAPI"]),
        .library(name: "RemoteConfigImpl", targets: ["RemoteConfigImpl"])
    ],
    dependencies: [
        .package(path: "../StorageKit")
    ],
    targets: [
        .target(name: "RemoteConfigAPI"),
        .target(name: "RemoteConfigImpl", dependencies: [
            "RemoteConfigAPI",
            .product(name: "StorageKitAPI", package: "StorageKit")
        ]),
        .target(name: "RemoteConfigTestKit", dependencies: ["RemoteConfigAPI"]),
        .testTarget(name: "RemoteConfigTests", dependencies: ["RemoteConfigTestKit", "RemoteConfigAPI", "RemoteConfigImpl",
            .product(name: "StorageKitImpl", package: "StorageKit")])
    ]
)
