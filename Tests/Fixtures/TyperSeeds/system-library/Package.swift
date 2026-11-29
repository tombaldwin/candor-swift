// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "system-library",
    targets: [
        .systemLibrary(name: "CZ", path: "Sources/CZ"),
        .target(name: "App", dependencies: ["CZ"]),
    ]
)
