// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "binary",
    targets: [
        .binaryTarget(name: "Bin", path: "Bin.xcframework"),
        .target(name: "App", dependencies: ["Bin"]),
    ]
)
