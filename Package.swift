// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Blemmi",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "BlemmiCore",
            targets: ["BlemmiCore"]
        ),
        .executable(
            name: "Blemmi",
            targets: ["BlemmiApp"]
        )
    ],
    targets: [
        .target(
            name: "BlemmiCore",
            path: "Sources/BlemmiCore"
        ),
        .executableTarget(
            name: "BlemmiApp",
            dependencies: ["BlemmiCore"],
            path: "Sources/BlemmiApp",
            resources: [
                .copy("Resources/Sprites")
            ]
        ),
        .testTarget(
            name: "BlemmiCoreTests",
            dependencies: ["BlemmiCore"],
            path: "Tests/BlemmiCoreTests"
        )
    ]
)
