// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ScreenTranslator",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "ScreenTranslator",
            path: "Sources/ScreenTranslator"
        )
    ]
)
