// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "EdgeSwipe",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "EdgeSwipe",
            path: "Sources/EdgeSwipe",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
