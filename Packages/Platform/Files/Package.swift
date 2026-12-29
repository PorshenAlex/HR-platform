// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_Files",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "FilesAPI", targets: ["FilesAPI"]),
        .library(name: "FilesImpl", targets: ["FilesImpl"])
    ],
    targets: [
        .target(name: "FilesAPI"),
        .target(name: "FilesImpl", dependencies: [
            "FilesAPI"
        ]),
        .testTarget(name: "FilesTests", dependencies: ["FilesAPI", "FilesImpl"])
    ]
)
