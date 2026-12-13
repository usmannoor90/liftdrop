// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Tapwise",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "TapwiseCore"),
        .executableTarget(name: "Tapwise", dependencies: ["TapwiseCore"]),
        // Explicit path: with the Command Line Tools, the default path loses the Testing macro plugin.
        .testTarget(name: "TapwiseCoreTests", dependencies: ["TapwiseCore"], path: "Tests/TapwiseCoreTests"),
    ]
)
