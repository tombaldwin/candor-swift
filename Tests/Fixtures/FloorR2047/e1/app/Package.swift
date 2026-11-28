// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "App", products: [.library(name: "A", targets: ["A"]), .library(name: "B", targets: ["B"]), .executable(name: "Run", targets: ["Run"])],
    dependencies: [.package(path: "../DepKit")],
    targets: [.target(name: "A"), .target(name: "B", dependencies: [.product(name: "DepKit", package: "DepKit")]),
              .executableTarget(name: "Run", dependencies: ["B"])])
