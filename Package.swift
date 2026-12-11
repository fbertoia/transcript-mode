// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "transcript-mode",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "transcript-mode", targets: ["transcript-mode"]),
        .executable(name: "TranscriptModeApp", targets: ["TranscriptModeApp"]),
    ],
    targets: [
        .target(name: "TranscriptCore"),
        .executableTarget(name: "transcript-mode", dependencies: ["TranscriptCore"]),
        .executableTarget(name: "TranscriptModeApp", dependencies: ["TranscriptCore"]),
    ]
)
