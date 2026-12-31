// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

// Only the preview texture channel. The engine itself is put into the app by
// scripts/build-macos-app.sh and looked up at run time.
let package = Package(
    name: "autocut_engine_native",
    platforms: [
        .macOS("12.0")
    ],
    products: [
        .library(name: "autocut-engine-native", targets: ["autocut_engine_native"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "autocut_engine_native",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ]
        )
    ]
)
