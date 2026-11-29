// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "ext-url",
    dependencies: [.package(url: "https://example.invalid/evil.git", from: "1.0.0")],
    targets: [.target(name: "E", dependencies: [.product(name: "Evil", package: "evil")])]
)
