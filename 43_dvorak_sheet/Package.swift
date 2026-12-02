// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "DvorakSheet",
    platforms: [.macOS(.v15)],   // MeshGradient が macOS 15 から
    targets: [
        .executableTarget(name: "DvorakSheet", path: "Sources/DvorakSheet")
    ],
    swiftLanguageModes: [.v5]
)
