// swift-tools-version: 5.7
import PackageDescription

let package = Package(
    name: "AoiClip",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(name: "AoiClip", path: "Sources/AoiClip")
    ]
)
