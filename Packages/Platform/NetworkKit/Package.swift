// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_NetworkKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "NetworkKitTestKit", targets: ["NetworkKitTestKit"]),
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
        .target(name: "NetworkKitTestKit", dependencies: ["NetworkKitAPI"]),
        .testTarget(name: "NetworkKitTests", dependencies: ["NetworkKitTestKit", "NetworkKitAPI",
            .product(name: "FoundationKitTestKit", package: "FoundationKit"), "NetworkKitImpl",
            .product(name: "FoundationKitAPI", package: "FoundationKit")])
    ]
)
