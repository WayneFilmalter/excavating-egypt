// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ExcavatingEgypt",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GameCore", targets: ["GameCore"]),
        .executable(name: "ExcavatingEgypt", targets: ["ExcavatingEgypt"]),
    ],
    targets: [
        // Pure Swift game logic and content. No AppKit/SwiftUI/SceneKit imports allowed here.
        .target(
            name: "GameCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "ExcavatingEgypt",
            dependencies: ["GameCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "GameCoreTests",
            dependencies: ["GameCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
