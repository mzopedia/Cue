// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Cue",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "CueCore",
            targets: ["CueCore"]
        ),
        .executable(
            name: "Cue",
            targets: ["Cue"]
        )
    ],
    targets: [
        .target(
            name: "CueCore",
            path: "Sources/CueCore",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .executableTarget(
            name: "Cue",
            dependencies: ["CueCore"],
            path: "Sources/Cue",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "CueCoreTests",
            dependencies: ["CueCore"],
            path: "Tests/CueCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
