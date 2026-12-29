// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_Authorization",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AuthorizationAPI", targets: ["AuthorizationAPI"]),
        .library(name: "AuthorizationImpl", targets: ["AuthorizationImpl"]),
        .library(name: "AuthorizationUI", targets: ["AuthorizationUI"]),
        .library(name: "DemoAuthorization", targets: ["DemoAuthorization"])
    ],
    dependencies: [
        .package(path: "../DesignSystem")
    ],
    targets: [
        .target(name: "AuthorizationAPI"),
        .target(name: "AuthorizationImpl", dependencies: ["AuthorizationAPI"]),
        .target(name: "DemoAuthorization", dependencies: ["AuthorizationAPI", "AuthorizationImpl"]),
        .target(
            name: "AuthorizationUI",
            dependencies: [
                "AuthorizationAPI",
                .product(name: "DesignSystemAPI", package: "DesignSystem"),
                .product(name: "DesignSystemImpl", package: "DesignSystem")
            ]
        ),
        .testTarget(
            name: "AuthorizationTests",
            dependencies: ["AuthorizationAPI", "AuthorizationImpl", "DemoAuthorization"]
        )
    ]
)
