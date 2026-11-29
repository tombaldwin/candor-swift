import XCTest
import Foundation

/// SOUNDNESS R2065 — **candor never executes the scanned tree's code** (Tom, 2026-11-28; DRAFT ⟨0.45⟩
/// S-G, PART 114 cell `g_sw_target`).
///
/// candor-swift used to run `swift package dump-package` over the scanned tree, which compiles and RUNS
/// its manifest, from two entry points: `--target` when a `Package@swift-*.swift` exists, and the Xcode
/// resolver's fallback for a local package whose manifest builds its products in code. A third route
/// reached the same place through the engine's own spawn: `--workspace` launched `argv[0]`, and a bare
/// `candor-swift` (every PATH-invoked run) resolved against the current directory, so a file of that
/// name in the scanned tree ran once per local dependency.
///
/// Every fixture below plants TWO tripwires, each of which writes a sentinel file when reached:
///   · the manifest itself writes one (effective where SwiftPM does not sandbox manifests — Linux; on
///     macOS the sandbox blocks the write, measured, which is why the second tripwire exists);
///   · a `swift` shim first on PATH records its argv — the engine spawned `/usr/bin/env swift …`, so any
///     attempt to hand the tree to the toolchain lands here on either host.
/// Red against 0.44.0 / main `49db31c` on the first three tests; see the lane report.
final class NoExecutionGuardTests: XCTestCase {

    private var root: URL!
    private var shimDir: URL!
    private var sentinelDir: URL!

    override func setUpWithError() throws {
        let fm = FileManager.default
        let base = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("candor-r2065-\(UUID().uuidString)")
        root = base.appendingPathComponent("tree")
        shimDir = base.appendingPathComponent("shim")
        sentinelDir = base.appendingPathComponent("sentinels")
        for d in [root!, shimDir!, sentinelDir!] { try fm.createDirectory(at: d, withIntermediateDirectories: true) }
        let shim = shimDir.appendingPathComponent("swift")
        try "#!/bin/sh\necho \"$@\" > '\(sentinelDir.path)/swift-shim-ran'\nexit 1\n"
            .write(to: shim, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shim.path)
    }

    override func tearDownWithError() throws {
        if let root { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
    }

    /// A manifest that writes `<sentinelDir>/<tag>` when it is evaluated, then declares `body`.
    private func trapManifest(_ tag: String, _ body: String, prelude: String = "") -> String {
        """
        // swift-tools-version:5.9
        import PackageDescription
        import Foundation
        FileManager.default.createFile(atPath: "\(sentinelDir.path)/manifest-ran-\(tag)", contents: Data("ran".utf8))
        \(prelude)
        let package = \(body)
        """
    }

    private func write(_ rel: String, _ text: String) throws {
        let u = root.appendingPathComponent(rel)
        try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: u, atomically: true, encoding: .utf8)
    }

    private var pathWithShim: String {
        shimDir.path + ":" + (ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin")
    }

    private func sentinels() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: sentinelDir.path)) ?? []).sorted()
    }

    /// ENTRY POINT 1 — `--target` over a package with a version-specific manifest (main.swift's platform
    /// read). The answer must still resolve, from the manifests read as data.
    func testTargetWithAVersionSpecificManifestExecutesNothing() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        let decl = #"Package(name: "Lib", platforms: [.macOS(.v13)], targets: [.target(name: "Lib")])"#
        try write("Package.swift", trapManifest("base", decl))
        try write("Package@swift-5.9.swift", trapManifest("overlay", decl))
        try write("Sources/Lib/Lib.swift", "import Foundation\npublic func libThing() {}\n")
        let r = try ProcessHarness.run(bin, [root.path, "--target", "Lib", "--json"],
                                       env: ["PATH": pathWithShim], cwd: root)
        XCTAssertEqual(sentinels(), [], "the scan executed code from the scanned tree: \(sentinels()) — \(r.err)")
        XCTAssertEqual(r.code, 0, r.err)
        XCTAssertTrue(r.err.contains("--target Lib — resolved via Package.swift"), r.err)
    }

    /// ENTRY POINT 2 — the Xcode resolver's fallback for a local package whose manifest builds its
    /// products in code. With no execution there is no reader for that shape yet (swift design T1a), so it
    /// must REFUSE — exit 2, saying why — never scope to the subset the structural parse saw.
    func testXcodeFallbackOverAProgrammaticManifestExecutesNothingAndRefuses() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        try write("P.xcodeproj/project.pbxproj", Self.twoTargetProject)
        try write("Fork/Package.swift", trapManifest("fork",
            #"Package(name: "Fork", products: makeProducts(), targets: [.target(name: "Shared")])"#,
            prelude: #"func makeProducts() -> [Product] { [.library(name: "Shared", targets: ["Shared"])] }"#))
        try write("Fork/Sources/Shared/S.swift", "public func sharedThing() {}\n")
        try write("AppMain.swift", "func appDoes() {}\n")
        try write("ExtMain.swift", "import Shared\nfunc extDoes() { sharedThing() }\n")
        let r = try ProcessHarness.run(bin, [root.path, "--target", "Ext", "--json"],
                                       env: ["PATH": pathWithShim], cwd: root)
        XCTAssertEqual(sentinels(), [], "the scan executed code from the scanned tree: \(sentinels()) — \(r.err)")
        XCTAssertEqual(r.code, 2, "a manifest this engine cannot read without running it must refuse: \(r.err)")
        XCTAssertTrue(r.err.contains("candor does not execute manifests"), r.err)
    }

    /// ENTRY POINT 2b — the SAME resolver from a WHOLE-REPO scan (no `--target`): the module-identity pass
    /// resolves every Xcode target through `makeXcodeScopeFS`, so it reached `dump-package` too. Measured
    /// on main `49db31c`: two shim hits, one per target. Now each target refuses and the run says so.
    func testWholeRepoXcodeIdentityPassExecutesNothing() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        try write("P.xcodeproj/project.pbxproj", Self.twoTargetProject)
        try write("Fork/Package.swift", trapManifest("fork",
            #"Package(name: "Fork", products: makeProducts(), targets: [.target(name: "Shared")])"#,
            prelude: #"func makeProducts() -> [Product] { [.library(name: "Shared", targets: ["Shared"])] }"#))
        try write("Fork/Sources/Shared/S.swift", "public func sharedThing() {}\n")
        try write("AppMain.swift", "func appDoes() {}\n")
        try write("ExtMain.swift", "import Shared\nfunc extDoes() { sharedThing() }\n")
        let r = try ProcessHarness.run(bin, [root.path, "--json"], env: ["PATH": pathWithShim], cwd: root)
        XCTAssertEqual(sentinels(), [], "the scan executed code from the scanned tree: \(sentinels()) — \(r.err)")
        XCTAssertEqual(r.code, 0, r.err)
        XCTAssertTrue(r.err.contains("Xcode target(s) could not be resolved for module identity"), r.err)
    }

    /// ENTRY POINT 3 — `--workspace`, invoked the way an installed tool is: by bare name through PATH,
    /// from inside the scanned tree. A `candor-swift` file planted at the tree's root must not run.
    func testWorkspaceInvokedByBareNameDoesNotRunAFileFromTheTree() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        try write("App/Package.swift", """
        // swift-tools-version:5.9
        import PackageDescription
        let package = Package(name: "App", dependencies: [.package(path: "../Dep")],
                              targets: [.target(name: "App", dependencies: ["Dep"])])
        """)
        try write("Dep/Package.swift", """
        // swift-tools-version:5.9
        import PackageDescription
        let package = Package(name: "Dep", products: [.library(name: "Dep", targets: ["Dep"])],
                              targets: [.target(name: "Dep")])
        """)
        try write("App/Sources/App/a.swift", "import Dep\npublic func a() { d() }\n")
        try write("Dep/Sources/Dep/d.swift", "public func d() {}\n")
        let planted = root.appendingPathComponent("App/candor-swift")
        try "#!/bin/sh\necho \"$@\" > '\(sentinelDir.path)/planted-candor-swift-ran'\nexit 1\n"
            .write(to: planted, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: planted.path)
        let app = root.appendingPathComponent("App")
        let path = bin.deletingLastPathComponent().path + ":" + pathWithShim
        let r = try ProcessHarness.runRaw(URL(fileURLWithPath: "/usr/bin/env"),
                                          ["candor-swift", ".", "--workspace", "--json"],
                                          env: ["PATH": path], cwd: app)
        XCTAssertEqual(sentinels(), [], "the scan executed code from the scanned tree: \(sentinels()) — \(r.err)")
        XCTAssertEqual(r.code, 0, r.err)
        XCTAssertTrue(r.err.contains("--workspace chained 1 workspace dep report"), r.err)
    }

    /// THE GUARD AGAINST A FOURTH ROUTE. Every `Process` this engine constructs must launch candor-swift
    /// itself through `candorSelfExecutableURL`, and nothing may name the toolchain's package/build
    /// commands. A new spawn has to change this test, which is the point: it is where the invariant is
    /// reviewed.
    func testEveryProcessSpawnLaunchesOnlyThisEngine() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
        let en = try XCTUnwrap(FileManager.default.enumerator(atPath: sources.path))
        var spawns: [String] = []
        var forbidden: [String] = []
        for case let rel as String in en where rel.hasSuffix(".swift") {
            let text = try String(contentsOf: sources.appendingPathComponent(rel), encoding: .utf8)
            for (i, raw) in text.components(separatedBy: "\n").enumerated() {
                let line = raw.trimmingCharacters(in: .whitespaces)
                if line.hasPrefix("//") { continue }
                if line.contains("= Process()") { spawns.append("\(rel):\(i + 1)") }
                // The ONE reviewed exception (typer lane T1a, SPEC §2.3 ⟨0.45⟩ DRAFT S-G): `runToolchain` launches the
                // OPERATOR's toolchain (`xcrun`, `swiftc`, verified `swift-frontend` jobs) and `git` for the anonymous
                // pinned fetch. It refuses a relative executable, an executable inside the scanned tree and a working
                // directory inside it (`TyperPlannerUnitTests.testRunToolchainRefusesTheScannedTree` pins that).
                if rel == "CandorCore/Typer/ToolchainProcess.swift" && line == "p.executableURL = URL(fileURLWithPath: exe)" { continue }
                if line.contains(".executableURL =") && !line.contains("= selfURL") {
                    forbidden.append("\(rel):\(i + 1): \(line)")
                }
                for bad in ["\"dump-package\"", "\"/usr/bin/env\"", "\"swift\", \"package\"",
                            "\"swift\", \"build\"", "\"xcodebuild\"", "launchPath ="] where line.contains(bad) {
                    forbidden.append("\(rel):\(i + 1): \(line)")
                }
            }
        }
        XCTAssertEqual(spawns.count, 3, "the two child scans (`--workspace`, the peek) and the typer's toolchain runner: \(spawns)")
        XCTAssertEqual(spawns.filter { $0.hasPrefix("CandorCore/") }, spawns.filter { $0.hasPrefix("CandorCore/Typer/ToolchainProcess.swift:") },
                       "the only spawn outside the engine executable is the typer's toolchain runner")
        XCTAssertEqual(forbidden, [], "a spawn that is not candor-swift itself")
    }

    /// The Xcode fixture of `XcodeTargetScopeTests.twoTargetProject`: `Ext` links product `Shared` of the
    /// local package `Fork`.
    private static let twoTargetProject = """
    {
        objects = {
            ROOT = { isa = PBXProject; mainGroup = G0; targets = ( TAPP, TEXT ); };
            G0 = { isa = PBXGroup; children = ( FAPP, FEXT, FFORK ); sourceTree = "<group>"; };
            FAPP = { isa = PBXFileReference; path = AppMain.swift; sourceTree = "<group>"; };
            FEXT = { isa = PBXFileReference; path = ExtMain.swift; sourceTree = "<group>"; };
            FFORK = { isa = PBXFileReference; lastKnownFileType = wrapper; path = Fork; sourceTree = "<group>"; };
            BAPP = { isa = PBXBuildFile; fileRef = FAPP; };
            BEXT = { isa = PBXBuildFile; fileRef = FEXT; };
            PSAPP = { isa = PBXSourcesBuildPhase; files = ( BAPP ); };
            PSEXT = { isa = PBXSourcesBuildPhase; files = ( BEXT ); };
            PDSHARED = { isa = XCSwiftPackageProductDependency; productName = Shared; };
            DEPEXT = { isa = PBXTargetDependency; target = TEXT; };
            TAPP = {
                isa = PBXNativeTarget;
                buildPhases = ( PSAPP );
                dependencies = ( DEPEXT );
                name = App;
                productType = "com.apple.product-type.application";
            };
            TEXT = {
                isa = PBXNativeTarget;
                buildPhases = ( PSEXT );
                name = Ext;
                packageProductDependencies = ( PDSHARED );
                productType = "com.apple.product-type.framework";
            };
        };
        rootObject = ROOT;
    }
    """
}
