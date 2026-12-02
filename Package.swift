// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "VidEngine",
    platforms: [
        .macOS(.v12),
        .iOS(.v13)
    ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "VidEngine",
            targets: ["VidEngine"]),
    ],
    dependencies: [
        .package(url: "https://github.com/schwa/MetalCompilerPlugin", branch: "main"),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "VidEngine",
            // Prevent SwiftPM from compiling Metal files itself.
            exclude: [
                "Metal"
            ],
            resources: [
                .process("Resources/"),
            ],
            cSettings: [
                .define("METAL_COMPILER_PLUGIN_DEBUG", .when(configuration: .debug))
            ],
            plugins: [
                .plugin(name: "MetalCompilerPlugin", package: "MetalCompilerPlugin")
            ]
        ),
        .testTarget(
            name: "VidEngineTests",
            dependencies: ["VidEngine"],
            resources: [
                .copy("Resources/dummy.json"),
                .copy("Resources/outdoor02b.jpg"),
                .copy("Resources/houseSantorini.json"),
                .copy("Resources/houseSantorini.png")
            ]
        ),
    ]
)
