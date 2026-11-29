// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "sdk-shadow",
    targets: [
        .target(name: "Network"),
        .target(name: "App", dependencies: ["Network"]),
    ]
)
