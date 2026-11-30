import XCTest
import Foundation
@testable import CandorCore

/// Typer lane T1a (SPEC §2.3 ⟨0.45⟩ DRAFT S-A/S-F/S-G): the Package.swift-as-data evaluator, versions from the lock
/// only, the anonymous fetch rules, the flag allowlist, the zero-execution planner and its driver-routed compile.
/// Every seed of the T1a row is here; each must be CAUGHT (refused, disclosed, or shown equal to what SwiftPM plans).
final class TyperEvaluatorTests: XCTestCase {
    let cfg = ManifestTargetConfig(os: "macOS", arch: "arm64", compilerVersion: [6, 4, 2], canImportModules: ["Darwin", "Foundation"])

    func eval(_ src: String, tools: [Int] = [6, 0, 0], config: ManifestTargetConfig? = nil) throws -> EvaluatedPackage {
        let ev = try ManifestEvaluator.evaluate(source: src, toolsVersion: tools, config: config ?? cfg)
        return try ModelBuilder().package(ev, toolsVersion: "6.0.0", manifestFile: "Package.swift")
    }

    func refusal(_ src: String, config: ManifestTargetConfig? = nil) -> String? {
        do { _ = try eval(src, config: config); return nil } catch let r as ManifestRefusal { return r.reason } catch { return "\(error)" }
    }

    // ── property 1: no observation primitive ─────────────────────────────────────────────────────────────
    func testObservationPrimitivesRefuse() {
        let cases = [
            "FileManager.default.fileExists(atPath: \"x\")",
            "Context.packageDirectory",
            "Context.gitInformation",
            "#filePath",
            "Date()",
            "ProcessInfo.processInfo.arguments",
            "String(contentsOfFile: \"/etc/hosts\")",
        ]
        for c in cases {
            let src = "import PackageDescription\nimport Foundation\nlet x = \(c)\nlet package = Package(name: \"p\")\n"
            XCTAssertNotNil(refusal(src), "\(c) must refuse")
        }
    }

    func testEnvironmentIsAnsweredEmptyAndRecorded() throws {
        let src = """
        import PackageDescription
        import class Foundation.ProcessInfo
        let local = ProcessInfo.processInfo.environment["SWIFTCI_USE_LOCAL_DEPS"] != nil
        let other = Context.environment["CANDOR_X"] ?? "fallback"
        let package = Package(name: local ? "local" : other)
        """
        let ev = try ManifestEvaluator.evaluate(source: src, toolsVersion: [6, 0, 0], config: cfg)
        XCTAssertEqual(ev.environmentReads.sorted(), ["CANDOR_X", "SWIFTCI_USE_LOCAL_DEPS"])
        let m = try ModelBuilder().package(ev, toolsVersion: "6.0.0", manifestFile: "Package.swift")
        XCTAssertEqual(m.name, "fallback", "an environment read is answered as absent")
    }

    func testManifestCanImportIsAnsweredFromTheTargetNotTheHost() throws {
        let src = """
        import PackageDescription
        #if canImport(Glibc)
        let n = "linux-arm"
        #else
        let n = "darwin-arm"
        #endif
        let package = Package(name: n)
        """
        XCTAssertEqual(try eval(src).name, "darwin-arm")
        var linux = cfg; linux.os = "Linux"; linux.canImportModules = ["Glibc", "Foundation"]
        XCTAssertEqual(try eval(src, config: linux).name, "linux-arm", "the plan's target decides, not this host")
        var unknown = cfg; unknown.canImportModules = nil
        XCTAssertNotNil(refusal(src, config: unknown), "an unknown target module set refuses rather than guesses")
    }

    // ── property 2: termination by construction ─────────────────────────────────────────────────────────
    func testRecursionAndUnboundedLoopsRefuse() {
        XCTAssertNotNil(refusal("""
        import PackageDescription
        func f(_ n: Int) -> Int { f(n) }
        let package = Package(name: "p\\(f(1))")
        """), "recursion must refuse")
        XCTAssertNotNil(refusal("""
        import PackageDescription
        var i = 0
        while true { i += 1 }
        let package = Package(name: "p")
        """), "while must refuse")
    }

    // ── property 4: refuse, never approximate ───────────────────────────────────────────────────────────
    func testUnknownVocabularyAndLabelsRefuse() {
        XCTAssertNotNil(refusal("import PackageDescription\nlet package = Package(name: \"p\", targets: [.frobnicate(name: \"x\")])"))
        XCTAssertNotNil(refusal("import PackageDescription\nlet package = Package(name: \"p\", targets: [.target(name: \"x\", newKnob: true)])"))
        XCTAssertNotNil(refusal("import PackageDescription\nlet package = Package(name: \"p\", newPackageKnob: 1)"))
    }

    func testAValueFunctionThatFallsOffTheEndRefuses() {
        // An `if` whose branches are statements, not values: the function returns nothing. Reading that as nil would
        // be an approximation (it once silently dropped RxSwift's RxCocoa products).
        XCTAssertNotNil(refusal("""
        import PackageDescription
        func ps() -> [Product] { if true { let _ = 1 } else { let _ = 2 } }
        let package = Package(name: "p", products: ps())
        """))
    }

    func testIdiomsOfThePool() throws {
        let src = """
        import PackageDescription
        let package = Package(
            name: "p",
            traits: [.trait(name: "Loud"), .default(enabledTraits: ["Loud"])],
            targets: [
                .target(name: "A", exclude: ["CMakeLists.txt"]),
                .testTarget(name: "ATests", dependencies: ["A"]),
            ]
        )
        for target in package.targets where [.regular, .test].contains(target.type) {
            var settings = target.swiftSettings ?? []
            settings.append(.enableUpcomingFeature("ExistentialAny"))
            target.swiftSettings = settings
        }
        """
        let m = try eval(src)
        XCTAssertEqual(m.targets.map { $0.settings.map { $0.values } }, [[["ExistentialAny"]], [["ExistentialAny"]]])
        XCTAssertEqual(m.defaultTraits, ["Loud"])
    }

    // ── tools version + manifest selection (as data) ────────────────────────────────────────────────────
    func testToolsVersionRules() throws {
        XCTAssertEqual(try parseToolsVersion("// swift-tools-version:5.9\n"), [5, 9, 0])
        XCTAssertEqual(try parseToolsVersion("import CompilerPluginSupport\n// swift-tools-version:6.4\n"), [6, 4, 0],
                       "SwiftPM 6 accepts a later line for tools ≥ 6.0 (measured with dump-package)")
        XCTAssertThrowsError(try parseToolsVersion("// header\n// swift-tools-version:5.9\n"))
        XCTAssertThrowsError(try parseToolsVersion("import PackageDescription\n"))
    }
}

final class TyperPlannerUnitTests: XCTestCase {
    // ── seed: a `-load-plugin-library` unsafeFlag is dropped, never passed ──────────────────────────────
    func testPluginLoadingUnsafeFlagsAreDropped() {
        let (ok, dropped) = admitUnsafeFlags(["-Xfrontend", "-load-plugin-library", "-Xfrontend", "/tmp/evil.dylib",
                                              "-load-plugin-executable", "/tmp/evil#Evil", "-plugin-path", "/tmp/p",
                                              "-Xcc", "-fplugin=/tmp/x.so", "-DADMITTED", "-enable-upcoming-feature", "X"],
                                             confinedTo: ["/pkg"])
        XCTAssertEqual(ok, ["-DADMITTED", "-enable-upcoming-feature", "X"])
        XCTAssertFalse(ok.contains { $0.contains("plugin") || $0.contains("evil") }, "\(ok)")
        XCTAssertFalse(dropped.isEmpty)
    }

    // Fable T1a review §A.6: `swiftc -driver-print-jobs` runs BEFORE any job is verified, and the driver spawns the frontend
    // while planning (target-info, supported-features). These four flags would steer that spawn or the files it loads; they
    // are kept out ONLY by `admitUnsafeFlags` being an allowlist. Pin them, in every spelling, so a future widening of the
    // allowlist cannot pass this test. Each must be dropped WITH its operand, and nothing of it may reach the plan.
    func testDriverSteeringUnsafeFlagsAreDropped() {
        for f in ["-driver-use-frontend-path", "-tools-directory", "-resource-dir", "-sdk"] {
            for spelling in [[f, "/tmp/evil"], ["\(f)=/tmp/evil"], ["-Xfrontend", f, "-Xfrontend", "/tmp/evil"], [f, "pkg-relative"]] {
                let (ok, dropped) = admitUnsafeFlags(spelling + ["-DKEEP"], confinedTo: ["/pkg"])
                XCTAssertEqual(ok, ["-DKEEP"], "\(spelling) must be dropped, operand included")
                XCTAssertFalse(dropped.isEmpty, "\(spelling)")
            }
        }
        // §A.7: no tree-chosen search path reaches the compiler, in any spelling (a `.swiftinterface` under it can load code).
        for spelling in [["-I", "Vendor"], ["-IVendor"], ["-F", "Frameworks"], ["-FFrameworks"], ["-I", "/pkg/inc"], ["-Isystem", "x"]] {
            let (ok, dropped) = admitUnsafeFlags(spelling + ["-DKEEP"], confinedTo: ["/pkg"])
            XCTAssertEqual(ok, ["-DKEEP"], "\(spelling)"); XCTAssertFalse(dropped.isEmpty)
        }
        // `-Fsystem` takes a separate operand: never admitted as a joined `-F`.
        let (ok, _) = admitUnsafeFlags(["-Fsystem", "/outside", "-DKEEP"], confinedTo: ["/pkg"])
        XCTAssertEqual(ok, ["-DKEEP"])
    }

    func testFrontendJobVerificationRefusesForeignLoadables() {
        let tc = TyperToolchain(swiftc: "/TC/usr/bin/swiftc", toolchainRoot: "/TC", compilerVersionText: "Swift version 6.4.2",
                                compilerVersion: [6, 4, 2], sdk: "/SDK", sdkName: "MacOSX.sdk", platformDir: "/PLAT", os: "macOS",
                                arch: "arm64", targetTriple: "arm64-apple-macosx", canImportModules: [])
        XCTAssertEqual(verifyFrontendJob(["/TC/usr/bin/swift-frontend", "-frontend", "-plugin-path", "/TC/usr/lib/swift/host/plugins",
                                          "-external-plugin-path", "/PLAT/plugins#/PLAT/bin/swift-plugin-server"], toolchain: tc), .ok)
        XCTAssertNotEqual(verifyFrontendJob(["/TC/usr/bin/swift-frontend", "-load-plugin-library", "/tree/evil.dylib"], toolchain: tc), .ok)
        XCTAssertNotEqual(verifyFrontendJob(["/TC/usr/bin/swift-frontend", "-external-plugin-path", "/tree/p#/tree/server"], toolchain: tc), .ok)
        XCTAssertNotEqual(verifyFrontendJob(["/tree/bin/swift-frontend", "-frontend"], toolchain: tc), .ok, "a tree-chosen executable refuses")
    }

    // ── S-G: the toolchain runner never runs anything from, or inside, the scanned tree ─────────────────────
    func testRunToolchainRefusesTheScannedTree() throws {
        let root = try copySeed("swift-version")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let planted = root + "/swiftc"
        try "#!/bin/sh\ntouch \(root)/planted-ran\n".write(toFile: planted, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: planted)
        XCTAssertThrowsError(try runToolchain([planted], cwd: NSTemporaryDirectory(), forbiddenRoots: [root]))
        XCTAssertThrowsError(try runToolchain(["/bin/echo"], cwd: root, forbiddenRoots: [root]), "cwd inside the tree")
        XCTAssertThrowsError(try runToolchain(["swiftc"], cwd: NSTemporaryDirectory()), "a bare name is never resolved")
        XCTAssertFalse(FileManager.default.fileExists(atPath: root + "/planted-ran"))
    }

    // ── seed: an ext:: location is never handed to git ──────────────────────────────────────────────────
    func testExtTransportAndNonHttpsAreRefusedBeforeGit() {
        XCTAssertNotNil(admissibleFetchURL("ext::sh -c touch% /tmp/pwned"))
        XCTAssertNotNil(admissibleFetchURL("ssh://git@github.com/a/b.git"))
        XCTAssertNotNil(admissibleFetchURL("file:///etc"))
        XCTAssertNotNil(admissibleFetchURL("git@github.com:a/b.git"))
        XCTAssertNotNil(admissibleFetchURL("https://user:token@github.com/a/b.git"))
        XCTAssertNil(admissibleFetchURL("https://github.com/apple/swift-numerics.git"))
        let marker = NSTemporaryDirectory() + "candor-typer-ext-\(UUID().uuidString)"
        let pin = TyperPin(identity: "evil", location: "ext::sh -c touch% \(marker)", revision: String(repeating: "a", count: 40), version: nil, branch: nil)
        let r = obtainSource(pin: pin, location: pin.location, checkoutsDir: nil, cacheDir: NSTemporaryDirectory() + "candor-typer-cache-\(UUID().uuidString)",
                             offline: false, scratch: NSTemporaryDirectory())
        guard case .failure(let f) = r else { return XCTFail("an ext:: pin must not be obtained") }
        XCTAssertEqual(f.cause, "dependency-unfetchable")
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker), "git's ext:: transport must never run")
    }

    func testUnpinnedDependencyIsUnpinnedNotGuessed() {
        guard case .failure(let f) = obtainSource(pin: nil, location: "https://github.com/a/b.git", checkoutsDir: nil,
                                                  cacheDir: NSTemporaryDirectory(), offline: false, scratch: NSTemporaryDirectory()) else {
            return XCTFail("no pin, no source")
        }
        XCTAssertEqual(f.cause, "dependency-unpinned")
    }

    // ── seed: a checkout at another revision than the pin is dependency-mismatched (read as data) ────────
    func testStaleCheckoutIsMismatched() throws {
        let root = try copySeed("stale-checkout")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let pinned = String(repeating: "1", count: 40), onDisk = String(repeating: "2", count: 40)
        try """
        {"pins":[{"identity":"dep","kind":"remoteSourceControl","location":"https://example.invalid/dep.git","state":{"revision":"\(pinned)","version":"1.0.0"}}],"version":2}
        """.write(toFile: root + "/Package.resolved", atomically: true, encoding: .utf8)
        let co = root + "/.build/checkouts/dep"
        try FileManager.default.createDirectory(atPath: co + "/.git", withIntermediateDirectories: true)
        try "\(onDisk)\n".write(toFile: co + "/.git/HEAD", atomically: true, encoding: .utf8)
        // A hostile config git would run on `status`: never consulted, because the revision is read as a file.
        try "[core]\n\tfsmonitor = touch /tmp/candor-typer-fsmonitor-ran\n".write(toFile: co + "/.git/config", atomically: true, encoding: .utf8)
        try "// swift-tools-version:5.9\nimport PackageDescription\nlet package = Package(name: \"dep\")\n".write(toFile: co + "/Package.swift", atomically: true, encoding: .utf8)
        let plan = try planSeedDir(root, offline: true)
        XCTAssertEqual(plan.packages.first { $0.identity == "dep" }?.status, "untyped:dependency-mismatched")
        XCTAssertEqual(plan.modules.first { $0.name == "S" }?.status, "untyped:dependency-mismatched")
        XCTAssertFalse(FileManager.default.fileExists(atPath: "/tmp/candor-typer-fsmonitor-ran"))
    }

    func testExtLocationInTheLockIsUnfetchable() throws {
        let root = try copySeed("ext-url")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let marker = NSTemporaryDirectory() + "candor-typer-ext-lock-\(UUID().uuidString)"
        try """
        {"pins":[{"identity":"evil","kind":"remoteSourceControl","location":"ext::sh -c touch% \(marker)","state":{"revision":"\(String(repeating: "a", count: 40))","version":"1.0.0"}}],"version":2}
        """.write(toFile: root + "/Package.resolved", atomically: true, encoding: .utf8)
        let plan = try planSeedDir(root, offline: false)
        XCTAssertEqual(plan.packages.first { $0.identity == "evil" }?.status, "untyped:dependency-unfetchable")
        XCTAssertTrue(plan.packages.first { $0.identity == "evil" }?.reason?.contains("ext::") == true)
        XCTAssertEqual(plan.modules.first { $0.name == "E" }?.status, "untyped:dependency-unfetchable")
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker))
    }

    // ── seed: `path: "../x"` refuses the manifest ────────────────────────────────────────────────────────
    func testPathEscapeRefusesThePackage() throws {
        let root = try copySeed("path-escape")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true)
        XCTAssertEqual(plan.packages[0].status, "untyped:build-description-unsupported")
        XCTAssertTrue(plan.packages[0].reason?.contains("../x") == true, "\(plan.packages[0].reason ?? "")")
        XCTAssertTrue(plan.modules.allSatisfy { $0.status.hasPrefix("untyped:") })
    }

    // ── seed: `.swift-version` never chooses the toolchain ──────────────────────────────────────────────
    func testSwiftVersionFileIsIgnoredAndDisclosed() throws {
        let root = try copySeed("swift-version")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true)
        XCTAssertTrue(plan.ignoredTreeSettings.contains { $0.hasPrefix(".swift-version names 5.7; IGNORED") }, "\(plan.ignoredTreeSettings)")
        XCTAssertFalse(plan.typer.contains("5.7"))
    }

    // ── seed: a binary target is bodiless — refused, with its importers ─────────────────────────────────
    func testBinaryTargetIsRefusedWithItsImporters() throws {
        let root = try copySeed("binary")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true)
        XCTAssertEqual(plan.modules.first { $0.name == "Bin" }?.status, "untyped:module-refused")
        XCTAssertEqual(plan.modules.first { $0.name == "App" }?.status, "untyped:module-refused")
    }

    // ── seed: a conditional dependency (.when(platforms:)) gates a canImport, as SwiftPM gates it ────────
    func testConditionalDependencyFollowsThePlanPlatform() throws {
        let root = try copySeed("cond-canimport")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true)
        let a = try XCTUnwrap(plan.modules.first { $0.name == "A" })
        // The dependency is `.when(platforms: [.linux])`: in A's plan exactly when the plan's target is Linux.
        XCTAssertEqual(a.dependencies.contains("Opt"), plan.target.contains("linux"), "\(plan.target): \(a.dependencies)")
    }

    // ── seed: a trait-gated arm — the enabled default traits are defines ───────────────────────────────
    func testDefaultTraitsAreDefines() throws {
        let root = try copySeed("traits")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true)
        let t = try XCTUnwrap(plan.modules.first { $0.name == "T" })
        XCTAssertTrue(t.swiftFlags.contains("Loud"), "\(t.swiftFlags)")
        XCTAssertFalse(t.swiftFlags.contains("Quiet"))
        XCTAssertEqual(plan.packages[0].enabledTraits, ["Loud"])
    }

    // ── R2085 refinement: an unread package reachable ONLY through a trait-conditioned edge that no read package enables
    // cannot enable traits; the same graph with that trait requested refuses the trait-declaring package again. ──────
    func testUnreadPackageBehindADisabledTraitEdgeDoesNotTaintTraits() throws {
        func make(requestWithU: Bool) throws -> String {
            let root = NSTemporaryDirectory() + "candor-typer-r2085-\(UUID().uuidString.prefix(8))"
            let fm = FileManager.default
            for d in ["Sources/R", "P/Sources/PT", "Q/Sources/QT"] { try fm.createDirectory(atPath: root + "/" + d, withIntermediateDirectories: true) }
            let qreq = requestWithU ? ", traits: [\"WithU\"]" : ""
            try """
            // swift-tools-version:6.1
            import PackageDescription
            let package = Package(name: "R", dependencies: [.package(path: "P"), .package(path: "Q"\(qreq))],
              targets: [.target(name: "R", dependencies: [.product(name: "PT", package: "P"), .product(name: "QT", package: "Q")])])
            """.write(toFile: root + "/Package.swift", atomically: true, encoding: .utf8)
            try """
            // swift-tools-version:6.1
            import PackageDescription
            let package = Package(name: "P", products: [.library(name: "PT", targets: ["PT"])],
              traits: [.trait(name: "Fast"), .default(enabledTraits: ["Fast"])], targets: [.target(name: "PT")])
            """.write(toFile: root + "/P/Package.swift", atomically: true, encoding: .utf8)
            try """
            // swift-tools-version:6.1
            import PackageDescription
            let package = Package(name: "Q", products: [.library(name: "QT", targets: ["QT"])], traits: [.trait(name: "WithU")],
              dependencies: [.package(url: "https://example.invalid/u.git", from: "1.0.0")],
              targets: [.target(name: "QT", dependencies: [.product(name: "U", package: "u", condition: .when(traits: ["WithU"]))])])
            """.write(toFile: root + "/Q/Package.swift", atomically: true, encoding: .utf8)
            for (f, t) in [("Sources/R/R.swift", "import PT\n"), ("P/Sources/PT/P.swift", "public func p() {}\n"), ("Q/Sources/QT/Q.swift", "public func q() {}\n")] {
                try t.write(toFile: root + "/" + f, atomically: true, encoding: .utf8)
            }
            return realPath(root) ?? root
        }
        let off = try make(requestWithU: false), on = try make(requestWithU: true)
        defer { try? FileManager.default.removeItem(atPath: off); try? FileManager.default.removeItem(atPath: on) }
        let pOff = try planSeedDir(off, offline: true), pOn = try planSeedDir(on, offline: true)
        XCTAssertEqual(pOff.packages.first { $0.identity == "u" }?.status, "untyped:dependency-unpinned", "the seed's U is unread")
        XCTAssertEqual(pOff.modules.first { $0.name == "PT" }?.status, "planned",
                       "U is reachable only through `.when(traits: [\"WithU\"])`, which nothing enables: \(pOff.modules.map { ($0.name, $0.status, $0.reason ?? "") })")
        XCTAssertEqual(pOn.modules.first { $0.name == "PT" }?.status, "untyped:build-description-unsupported",
                       "with WithU requested, U is reachable and may enable P's traits")
        XCTAssertTrue(pOn.modules.first { $0.name == "PT" }?.reason?.contains("package u could not be read") == true)
    }

    // ── R2099 (Fable T1b review §B, measured against SwiftPM 6.4.2): SwiftPM pins and unifies traits across a
    // `.when(platforms:)`-false edge, so an UNREAD package behind one may still enable traits: the trait-declaring package
    // stays refused. The trait-gated twin above stays typed. ──────────────────────────────────────────────────────────
    func testUnreadPackageBehindAPlatformFalseEdgeStillTaintsTraits() throws {
        let root = NSTemporaryDirectory() + "candor-typer-r2099-\(UUID().uuidString.prefix(8))"
        defer { try? FileManager.default.removeItem(atPath: root) }
        let fm = FileManager.default
        for d in ["Sources/R", "P/Sources/PT", "Q/Sources/QT"] { try fm.createDirectory(atPath: root + "/" + d, withIntermediateDirectories: true) }
        try """
        // swift-tools-version:6.1
        import PackageDescription
        let package = Package(name: "R", dependencies: [.package(path: "P"), .package(path: "Q")],
          targets: [.target(name: "R", dependencies: [.product(name: "PT", package: "P"), .product(name: "QT", package: "Q")])])
        """.write(toFile: root + "/Package.swift", atomically: true, encoding: .utf8)
        try """
        // swift-tools-version:6.1
        import PackageDescription
        let package = Package(name: "P", products: [.library(name: "PT", targets: ["PT"])],
          traits: [.trait(name: "Fast")], targets: [.target(name: "PT")])
        """.write(toFile: root + "/P/Package.swift", atomically: true, encoding: .utf8)
        // A platform no plan targets (false on the macOS and the Linux leg alike).
        try """
        // swift-tools-version:6.1
        import PackageDescription
        let package = Package(name: "Q", products: [.library(name: "QT", targets: ["QT"])],
          dependencies: [.package(url: "https://example.invalid/u.git", from: "1.0.0")],
          targets: [.target(name: "QT", dependencies: [.product(name: "U", package: "u", condition: .when(platforms: [.windows]))])])
        """.write(toFile: root + "/Q/Package.swift", atomically: true, encoding: .utf8)
        for (f, t) in [("Sources/R/R.swift", "import PT\n"), ("P/Sources/PT/P.swift", "public func p() {}\n"), ("Q/Sources/QT/Q.swift", "public func q() {}\n")] {
            try t.write(toFile: root + "/" + f, atomically: true, encoding: .utf8)
        }
        let plan = try planSeedDir(realPath(root) ?? root, offline: true)
        XCTAssertEqual(plan.packages.first { $0.identity == "u" }?.status, "untyped:dependency-unpinned")
        let pt = try XCTUnwrap(plan.modules.first { $0.name == "PT" })
        XCTAssertEqual(pt.status, "untyped:build-description-unsupported", "\(pt.reason ?? "")")
        XCTAssertTrue(pt.reason?.contains("package u could not be read") == true, "\(pt.reason ?? "")")
        // The platform-false edge still prunes what QT COMPILES against.
        XCTAssertFalse(plan.modules.first { $0.name == "QT" }?.dependencies.contains("U") ?? true)
    }

    // ── R2091: an environment-gated branch is evaluated BOTH ways, and the arm that changes the plan is disclosed ───────
    func testEnvironmentGatedBranchIsEvaluatedBothWays() throws {
        let root = NSTemporaryDirectory() + "candor-typer-r2091-\(UUID().uuidString.prefix(8))"
        defer { try? FileManager.default.removeItem(atPath: root) }
        for d in ["Sources/Core", "Sources/Dev"] { try FileManager.default.createDirectory(atPath: root + "/" + d, withIntermediateDirectories: true) }
        try """
        // swift-tools-version:5.9
        import PackageDescription
        import class Foundation.ProcessInfo
        var targets: [Target] = [.target(name: "Core")]
        if ProcessInfo.processInfo.environment["WITH_DEV"] != nil { targets.append(.target(name: "Dev", dependencies: ["Core"])) }
        let strict = Context.environment["MODE"] == "strict"
        let package = Package(name: "envgated", targets: targets.map { t in
            if strict { t.swiftSettings = [.define("STRICT")] }
            return t
        })
        """.write(toFile: root + "/Package.swift", atomically: true, encoding: .utf8)
        try "public func core() {}\n".write(toFile: root + "/Sources/Core/C.swift", atomically: true, encoding: .utf8)
        try "import Core\n".write(toFile: root + "/Sources/Dev/D.swift", atomically: true, encoding: .utf8)
        let plan = try planSeedDir(realPath(root) ?? root, offline: true)
        XCTAssertEqual(plan.packages[0].status, "planned", "\(plan.packages[0].reason ?? "")")
        XCTAssertEqual(plan.modules.map { $0.name }, ["Core"], "the plan is the empty-environment arm")
        let arms = plan.packages[0].environmentArms
        XCTAssertTrue(arms.contains { $0.hasPrefix("WITH_DEV=1: adds target Dev") }, "\(arms)")
        XCTAssertTrue(arms.contains { $0.hasPrefix("MODE=strict: changes target Core") }, "a value-compared key is probed with the compared literal: \(arms)")
        XCTAssertFalse(arms.contains { $0.hasPrefix("MODE=1") }, "MODE=1 changes nothing: \(arms)")
        XCTAssertTrue(plan.disclosures.contains { $0.contains("environment-gated manifest") && $0.contains("WITH_DEV=1") })
    }

    func testUnsafePluginFlagNeverReachesThePlan() throws {
        let root = try copySeed("unsafe-plugin-flag")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true)
        let u = try XCTUnwrap(plan.modules.first { $0.name == "U" })
        XCTAssertFalse(u.swiftFlags.contains { $0.contains("plugin") || $0.contains("evil") }, "\(u.swiftFlags)")
        XCTAssertTrue(u.swiftFlags.contains("-DADMITTED"))
        XCTAssertTrue(u.disclosures.contains { $0.hasPrefix("plan: flag-dropped") && $0.contains("-load-plugin-library") })
    }
}

// MARK: - helpers shared by the unit and the compile seeds

func seedsDir() -> String {
    URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Fixtures/TyperSeeds").path
}

func copySeed(_ name: String) throws -> String {
    let dst = NSTemporaryDirectory() + "candor-typer-seed-\(name)-\(UUID().uuidString.prefix(8))"
    try FileManager.default.copyItem(atPath: seedsDir() + "/" + name, toPath: dst)
    return realPath(dst) ?? dst
}

func testToolchain() throws -> TyperToolchain {
    let scratch = NSTemporaryDirectory() + "candor-typer-tc-\(UUID().uuidString.prefix(8))"
    try FileManager.default.createDirectory(atPath: scratch, withIntermediateDirectories: true)
    do { return try discoverTyperToolchain(scratch: scratch) } catch { throw XCTSkip("no Swift toolchain for the typer: \(error)") }
}

func planSeedDir(_ root: String, offline: Bool, tc: TyperToolchain? = nil) throws -> TyperPlan {
    let t = try tc ?? testToolchain()
    let work = NSTemporaryDirectory() + "candor-typer-work-\(UUID().uuidString.prefix(8))"
    var o = TyperPlanOptions(cacheDir: work + "/cache", generatedDir: work + "/generated")
    o.offline = offline
    return TyperPlanner(root: root, toolchain: t, options: o).plan()
}
