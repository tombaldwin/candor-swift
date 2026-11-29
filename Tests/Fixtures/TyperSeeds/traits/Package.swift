// swift-tools-version:6.1
import PackageDescription
let package = Package(
    name: "traits",
    traits: [.trait(name: "Loud"), .trait(name: "Quiet"), .default(enabledTraits: ["Loud"])],
    targets: [.target(name: "T")]
)
