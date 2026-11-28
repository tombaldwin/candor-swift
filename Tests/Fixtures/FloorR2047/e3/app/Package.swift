// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "App3", products: [.library(name: "A", targets: ["A"]), .library(name: "B", targets: ["B"]), .executable(name: "Run", targets: ["Run"])],
    targets: [.target(name: "A"), .target(name: "B"), .executableTarget(name: "Run", dependencies: ["A", "B"])])
