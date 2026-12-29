// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_Observation",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "ObservationAPI", targets: ["ObservationAPI"]),
        .library(name: "ObservationImpl", targets: ["ObservationImpl"])
    ],
    targets: [
        .target(name: "ObservationAPI"),
        .target(name: "ObservationImpl", dependencies: [
            "ObservationAPI"
        ]),
        .testTarget(name: "ObservationTests", dependencies: ["ObservationAPI", "ObservationImpl"])
    ]
)
