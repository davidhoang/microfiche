// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MicroficheCore",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
    ],
    products: [
        .library(name: "MicroficheCore", targets: ["MicroficheCore"]),
    ],
    targets: [
        .target(name: "MicroficheCore"),
        .testTarget(
            name: "MicroficheCoreTests",
            dependencies: ["MicroficheCore"]
        ),
    ]
)