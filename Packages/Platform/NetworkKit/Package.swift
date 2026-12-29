// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_NetworkKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "NetworkKitAPI", targets: ["NetworkKitAPI"]),
        .library(name: "NetworkKitImpl", targets: ["NetworkKitImpl"])
    ],
    dependencies: [
        .package(path: "../FoundationKit")
    ],
    targets: [
        .target(name: "NetworkKitAPI"),
        .target(name: "NetworkKitImpl", dependencies: [
            "NetworkKitAPI",
            .product(name: "FoundationKitAPI", package: "FoundationKit")
        ]),
        .testTarget(name: "NetworkKitTests", dependencies: ["NetworkKitAPI", "NetworkKitImpl",
            .product(name: "FoundationKitAPI", package: "FoundationKit")])
    ]
)
