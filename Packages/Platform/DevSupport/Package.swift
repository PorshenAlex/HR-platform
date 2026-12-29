// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_DevSupport",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "DevSupportAPI", targets: ["DevSupportAPI"]),
        .library(name: "DevSupportImpl", targets: ["DevSupportImpl"])
    ],
    dependencies: [
        .package(path: "../Authorization"),
        .package(path: "../DesignSystem"),
        .package(path: "../Diagnostics"),
        .package(path: "../RemoteConfig"),
        .package(path: "../StorageUsage"),
        .package(path: "../StorageKit")
    ],
    targets: [
        .target(name: "DevSupportAPI"),
        .target(
            name: "DevSupportImpl",
            dependencies: [
                "DevSupportAPI",
                .product(name: "AuthorizationAPI", package: "Authorization"),
                .product(name: "DesignSystemAPI", package: "DesignSystem"),
                .product(name: "DesignSystemImpl", package: "DesignSystem"),
                .product(name: "DiagnosticsAPI", package: "Diagnostics"),
                .product(name: "RemoteConfigAPI", package: "RemoteConfig"),
                .product(name: "StorageUsageAPI", package: "StorageUsage"),
                .product(name: "StorageKitAPI", package: "StorageKit")
            ]
        ),
        .testTarget(
            name: "DevSupportTests",
            dependencies: [
                "DevSupportAPI", "DevSupportImpl",
                .product(name: "RemoteConfigAPI", package: "RemoteConfig"),
                .product(name: "StorageKitImpl", package: "StorageKit")
            ]
        )
    ]
)
