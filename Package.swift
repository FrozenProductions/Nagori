// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Nagori",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "Nagori"),
        .testTarget(name: "NagoriTests", dependencies: ["Nagori"])
    ]
)
