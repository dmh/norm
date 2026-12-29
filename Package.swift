// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Norm",
    platforms: [.macOS("14.0")],
    targets: [
        .target(name: "NormCore"),
        .executableTarget(name: "Norm", dependencies: ["NormCore"]),
        .testTarget(name: "NormCoreTests", dependencies: ["NormCore"]),
        .testTarget(name: "NormTests", dependencies: ["Norm", "NormCore"]),
    ]
)
