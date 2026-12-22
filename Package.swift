// swift-tools-version: 5.7
import PackageDescription

let package = Package(
    name: "TinyClip",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(name: "TinyClip", path: "Sources/TinyClip")
    ]
)
