// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Platform_Diagnostics",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "DiagnosticsAPI", targets: ["DiagnosticsAPI"]),
        .library(name: "DiagnosticsImpl", targets: ["DiagnosticsImpl"])
    ],
    dependencies: [
        .package(path: "../Authorization"),
        .package(path: "../MetricsKit"),
        .package(path: "../Observation"),
        .package(path: "../StorageKit")
    ],
    targets: [
        .target(name: "DiagnosticsAPI"),
        .target(
            name: "DiagnosticsImpl",
            dependencies: [
                "DiagnosticsAPI",
                .product(name: "AuthorizationAPI", package: "Authorization"),
                .product(name: "MetricsKitAPI", package: "MetricsKit"),
                .product(name: "ObservationAPI", package: "Observation"),
                .product(name: "StorageKitAPI", package: "StorageKit")
            ]
        ),
        .testTarget(name: "DiagnosticsTests", dependencies: [
            "DiagnosticsAPI", "DiagnosticsImpl",
            .product(name: "ObservationAPI", package: "Observation"),
            .product(name: "MetricsKitAPI", package: "MetricsKit")
        ])
    ]
)
