// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MacKeyThock",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "MacKeyThockCore",
            targets: ["MacKeyThockCore"]
        ),
        .executable(
            name: "MacKeyThock",
            targets: ["MacKeyThock"]
        )
    ],
    targets: [
        .target(
            name: "MacKeyThockCore",
            path: "Sources/MacKeyThockCore"
        ),
        .executableTarget(
            name: "MacKeyThock",
            dependencies: ["MacKeyThockCore"],
            path: "Sources/MacKeyThock",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "MacKeyThockCoreTests",
            dependencies: ["MacKeyThockCore"],
            path: "Tests/MacKeyThockCoreTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
