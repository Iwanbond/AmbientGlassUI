// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AmbientGlassUI",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "AmbientGlassUI",
            targets: ["AmbientGlassUI"]
        ),
    ],
    targets: [
        .target(
            name: "AmbientGlassUI",
            path: "Sources/AmbientGlassUI",
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "AmbientGlassUITests",
            dependencies: ["AmbientGlassUI"],
            path: "Tests/AmbientGlassUITests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
