// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "resources",
    targets: [.target(name: "R", resources: [.process("data.txt")])]
)
