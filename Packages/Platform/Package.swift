// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "DesignSystemCore", targets: ["DesignSystemCore"]),
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "AuthorizationAPI", targets: ["AuthorizationAPI"]),
        .library(name: "AuthorizationImpl", targets: ["AuthorizationImpl"]),
        .library(name: "DemoAuthorization", targets: ["DemoAuthorization"]),
        .library(name: "PulsePlatform", targets: [
            "AuthorizationAPI", "AuthorizationImpl", "AuthorizationUI",
            "Diagnostics", "StorageKit", "DesignSystem"
        ])
    ],
    targets: [
        .target(name: "AuthorizationAPI"),
        .target(name: "AuthorizationImpl", dependencies: ["AuthorizationAPI"]),
        .target(name: "DemoAuthorization", dependencies: ["AuthorizationAPI", "AuthorizationImpl"]),
        .target(name: "AuthorizationUI", dependencies: ["AuthorizationAPI", "DesignSystem"]),
        .target(name: "DesignSystemCore"),
        .target(name: "DesignSystem", dependencies: ["DesignSystemCore"]),
        .target(name: "StorageKit"),
        .target(name: "Diagnostics", dependencies: ["AuthorizationAPI", "StorageKit"])
    ]
)
