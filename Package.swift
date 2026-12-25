// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AXOFrame",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "AXOFrame", targets: ["AXOFrame"])],
    targets: [
        .target(name: "FrameCore"),
        .executableTarget(name: "AXOFrame", dependencies: ["FrameCore"]),
        .testTarget(name: "FrameCoreTests", dependencies: ["FrameCore"]),
        .testTarget(name: "FrameAppTests", dependencies: ["AXOFrame"])
    ]
)
