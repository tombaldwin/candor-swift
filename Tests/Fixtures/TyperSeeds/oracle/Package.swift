// swift-tools-version:5.9
import PackageDescription
// Typer lane T1b oracle seeds: the three P2 and three p2inv configuration-dependent shapes (DESIGN §1.4 rule 2), the
// quarantine probe (rule 5), and positive arm activity (rule 2). Executed as a compile by TyperOracleProcessTests.
let package = Package(name: "oracle", targets: [
    .target(name: "P2"),
    .target(name: "P2inv"),
    .target(name: "Quarantine"),
    .target(name: "Arms", swiftSettings: [.define("PLANNED_FLAG")]),
])
