// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "PulsePlatform", targets: [
            "AuthorizationAPI", "AuthorizationImpl", "AuthorizationUI",
            "NetworkKit", "SecurityKit", "Diagnostics", "StorageKit", "DesignSystem"
        ])
    ],
    targets: [
        .target(name: "AuthorizationAPI"),
        .target(name: "AuthorizationImpl", dependencies: ["AuthorizationAPI", "NetworkKit"]),
        .target(name: "AuthorizationUI", dependencies: ["AuthorizationAPI", "DesignSystem"]),
        .target(name: "DesignSystem"),
        .target(name: "NetworkKit"),
        .target(name: "StorageKit"),
        .target(name: "Diagnostics", dependencies: ["AuthorizationAPI", "StorageKit"]),
        .target(name: "SecurityKit", dependencies: [
            "AuthorizationAPI", "CerberSDK", "NetworkKit", "StorageKit"
        ]),
        .binaryTarget(name: "CerberSDK", path: "Vendor/CerberSDK.xcframework")
    ]
)
