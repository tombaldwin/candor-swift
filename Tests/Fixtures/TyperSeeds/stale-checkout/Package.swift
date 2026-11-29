// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "stale-checkout",
    dependencies: [.package(url: "https://example.invalid/dep.git", from: "1.0.0")],
    targets: [.target(name: "S", dependencies: [.product(name: "Dep", package: "dep")])]
)
