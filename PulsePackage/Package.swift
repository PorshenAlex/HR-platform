// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PulsePackage",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "PulsePackage", targets: ["PulseAPI", "PulseImpl"])
    ],
    dependencies: [
        .package(path: "../Packages/Platform/Authorization"),
        .package(path: "../Packages/Platform/DesignSystem"),
        .package(path: "../Packages/Platform/DevSupport"),
        .package(path: "../Packages/Platform/Diagnostics"),
        .package(path: "../Packages/Platform/MetricsKit"),
        .package(path: "../Packages/Platform/Observation"),
        .package(path: "../Packages/Platform/RemoteConfig"),
        .package(path: "../Packages/Platform/StorageUsage"),
        .package(path: "../Packages/Platform/Files"),
        .package(path: "../Packages/Platform/NavigationKit"),
        .package(path: "../Packages/Platform/StorageKit")
    ],
    targets: [
        .target(name: "PulseAPI"),
        .target(
            name: "PulseImpl",
            dependencies: [
                "PulseAPI",
                .product(name: "AuthorizationAPI", package: "Authorization"),
                .product(name: "AuthorizationUI", package: "Authorization"),
                .product(name: "DemoAuthorization", package: "Authorization"),
                .product(name: "DesignSystemAPI", package: "DesignSystem"),
                .product(name: "DesignSystemImpl", package: "DesignSystem"),
                .product(name: "DevSupportAPI", package: "DevSupport"),
                .product(name: "DevSupportImpl", package: "DevSupport"),
                .product(name: "DiagnosticsAPI", package: "Diagnostics"),
                .product(name: "DiagnosticsImpl", package: "Diagnostics"),
                .product(name: "MetricsKitImpl", package: "MetricsKit"),
                .product(name: "ObservationImpl", package: "Observation"),
                .product(name: "RemoteConfigAPI", package: "RemoteConfig"),
                .product(name: "RemoteConfigImpl", package: "RemoteConfig"),
                .product(name: "StorageUsageAPI", package: "StorageUsage"),
                .product(name: "StorageUsageImpl", package: "StorageUsage"),
                .product(name: "FilesImpl", package: "Files"),
                .product(name: "NavigationKitAPI", package: "NavigationKit"),
                .product(name: "NavigationKitImpl", package: "NavigationKit"),
                .product(name: "StorageKitAPI", package: "StorageKit"),
                .product(name: "StorageKitImpl", package: "StorageKit")
            ]
        ),
        .testTarget(
            name: "PulsePackageTests",
            dependencies: [
                "PulseAPI", "PulseImpl",
                .product(name: "AuthorizationAPI", package: "Authorization"),
                .product(name: "DevSupportAPI", package: "DevSupport"),
                .product(name: "DiagnosticsImpl", package: "Diagnostics")
            ]
        )
    ]
)
