// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "cond-canimport",
    targets: [
        .target(name: "Opt"),
        .target(name: "A", dependencies: [.target(name: "Opt", condition: .when(platforms: [.linux]))]),
    ]
)
