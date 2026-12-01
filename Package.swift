// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FarmingGame",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
    ],
    products: [
        // The rules of the game: no rendering, no Foundation, deterministic.
        .library(name: "FarmEngine", targets: ["FarmEngine"]),
        // A SpriteKit scene that draws a `Game` and turns input into actions.
        .library(name: "FarmScene", targets: ["FarmScene"]),
        // A macOS window around the scene: `swift run farming-game`.
        .executable(name: "farming-game", targets: ["FarmingGameApp"]),
    ],
    targets: [
        .target(name: "FarmEngine"),
        .target(
            name: "FarmScene",
            dependencies: ["FarmEngine"],
            resources: [.copy("Art"), .copy("Sounds")]
        ),
        .executableTarget(
            name: "FarmingGameApp",
            dependencies: ["FarmScene"]
        ),
        .testTarget(
            name: "FarmEngineTests",
            dependencies: ["FarmEngine"]
        ),
        .testTarget(
            name: "FarmSceneTests",
            dependencies: ["FarmScene", "FarmEngine"]
        ),
    ]
)
