// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FolderStudio",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "FolderStudio", targets: ["FolderStudio"])
    ],
    dependencies: [
        // Uncomment to link Sparkle 2 directly in Xcode / SwiftPM Developer ID release builds:
        // .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.4")
    ],
    targets: [
        .executableTarget(
            name: "FolderStudio",
            dependencies: [
                // .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "FolderStudio",
            resources: [
                .copy("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
