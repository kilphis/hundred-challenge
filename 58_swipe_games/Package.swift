// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Slide",
    platforms: [.macOS(.v15)],
    targets: [.executableTarget(name: "Slide", path: "Sources/Slide")],
    swiftLanguageModes: [.v5]
)
