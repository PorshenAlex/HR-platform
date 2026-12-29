// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_AppUpdate",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AppUpdateAPI", targets: ["AppUpdateAPI"]),
        .library(name: "AppUpdateImpl", targets: ["AppUpdateImpl"])
    ],
    dependencies: [
        .package(path: "../RemoteConfig")
    ],
    targets: [
        .target(name: "AppUpdateAPI"),
        .target(name: "AppUpdateImpl", dependencies: [
            "AppUpdateAPI",
            .product(name: "RemoteConfigAPI", package: "RemoteConfig")
        ]),
        .testTarget(name: "AppUpdateTests", dependencies: ["AppUpdateAPI", "AppUpdateImpl",
            .product(name: "RemoteConfigAPI", package: "RemoteConfig")])
    ]
)
