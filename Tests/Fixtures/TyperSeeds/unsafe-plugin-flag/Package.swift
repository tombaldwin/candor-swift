// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "unsafe-plugin-flag",
    targets: [
        .target(name: "U", swiftSettings: [
            .unsafeFlags(["-Xfrontend", "-load-plugin-library", "-Xfrontend", "/tmp/candor-typer-seed-evil.dylib",
                          "-load-plugin-executable", "/tmp/candor-typer-seed-evil#Evil", "-DADMITTED"]),
        ]),
    ]
)
