// swift-tools-version: 5.10
import PackageDescription

var products: [Product] = [
    .library(
        name: "BlemmiCore",
        targets: ["BlemmiCore"]
    )
]

var targets: [Target] = [
    .target(
        name: "BlemmiCore",
        path: "Sources/BlemmiCore"
    ),
    .testTarget(
        name: "BlemmiCoreTests",
        dependencies: ["BlemmiCore"],
        path: "Tests/BlemmiCoreTests"
    )
]

#if os(macOS)
products.append(
    .executable(
        name: "Blemmi",
        targets: ["BlemmiApp"]
    )
)
targets.append(
    .executableTarget(
        name: "BlemmiApp",
        dependencies: ["BlemmiCore"],
        path: "Sources/BlemmiApp",
        resources: [
            .copy("Resources/Sprites")
        ]
    )
)
#endif

let package = Package(
    name: "Blemmi",
    platforms: [
        .macOS(.v14)
    ],
    products: products,
    targets: targets
)
