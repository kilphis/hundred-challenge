// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReceiptFridge",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ReceiptCore", targets: ["ReceiptCore"]),
        .executable(name: "receipt-cli", targets: ["receipt-cli"]),
    ],
    targets: [
        .target(name: "ReceiptCore"),
        .executableTarget(name: "receipt-cli", dependencies: ["ReceiptCore"]),
        .testTarget(
            name: "ReceiptCoreTests",
            dependencies: ["ReceiptCore"],
            resources: [.copy("fixtures")]
        ),
    ]
)
