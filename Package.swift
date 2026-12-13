// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Tapwise",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "TapwiseCore"),
        .executableTarget(name: "Tapwise", dependencies: ["TapwiseCore"]),
        .testTarget(name: "TapwiseCoreTests", dependencies: ["TapwiseCore"], path: "tests/TapwiseCoreTests"),
    ]
)
