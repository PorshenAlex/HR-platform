// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_AppUpdate",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AppUpdateTestKit", targets: ["AppUpdateTestKit"]),
        .library(name: "AppUpdateAPI", targets: ["AppUpdateAPI"]),
        .library(name: "AppUpdateImpl", targets: ["AppUpdateImpl"])
    ],
    dependencies: [
        .package(path: "../StorageKit"),
        .package(path: "../RemoteConfig")
    ],
    targets: [
        .target(name: "AppUpdateAPI"),
        .target(name: "AppUpdateImpl", dependencies: [
            "AppUpdateAPI",
            .product(name: "StorageKitAPI", package: "StorageKit"),
            .product(name: "RemoteConfigAPI", package: "RemoteConfig")
        ]),
        .target(name: "AppUpdateTestKit", dependencies: ["AppUpdateAPI"]),
        .testTarget(name: "AppUpdateTests", dependencies: ["AppUpdateTestKit", "AppUpdateAPI", "AppUpdateImpl",
            .product(name: "StorageKitImpl", package: "StorageKit"),
            .product(name: "RemoteConfigTestKit", package: "RemoteConfig"),
            .product(name: "RemoteConfigAPI", package: "RemoteConfig")])
    ]
)
