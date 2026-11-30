import XCTest
import Foundation
@testable import CandorCore

/// Typer lane T1b: the oracle over a REAL store (the `oracle` seed compiled through the driver-routed compile), read by the
/// Swift libIndexStore reader. Each seed is an executed compile; the assertions are about what the oracle answers at named
/// call sites. Darwin only (it needs the macOS SDK and libIndexStore).
final class TyperOracleProcessTests: XCTestCase {
    struct Built { let oracle: CompilerOracle; let files: [OracleFile]; let plan: TyperPlan; let mods: [CompiledModule]; let tc: TyperToolchain
                   let read: IndexStoreReadResult }

    nonisolated(unsafe) static var cache: Built?
    func built() throws -> Built {
        #if !os(macOS)
        throw XCTSkip("the oracle seeds need the macOS SDK")
        #endif
        if let b = Self.cache { return b }
        let tc = try testToolchain()
        let root = try copySeed("oracle")
        let plan = try planSeedDir(root, offline: true, tc: tc)
        let work = NSTemporaryDirectory() + "candor-typer-owork-\(UUID().uuidString.prefix(8))"
        let store = work + "/store"
        let mods = TyperCompiler(plan: plan, toolchain: tc, store: store, work: work, jobs: 2).compileAll()
        guard let lib = findIndexStoreLibrary(toolchainRoot: tc.toolchainRoot) else { throw XCTSkip("no libIndexStore") }
        let read = try readIndexStore(store, library: lib)
        let errs = mods.flatMap { $0.errorLocations }.map { (file: $0.file, line: $0.line, col: $0.col, message: $0.message) }
        let files = oracleFiles(plan: plan, modules: mods, toolchain: tc, errors: errs)
        let prov = TyperProvenance.of(plan, triple: tc.targetTriple, sdkName: tc.sdkName)
        let b = Built(oracle: CompilerOracle(read: read, files: files, provenance: prov), files: files, plan: plan, mods: mods, tc: tc, read: read)
        Self.cache = b
        return b
    }

    func file(_ b: Built, _ suffix: String) throws -> OracleFile { try XCTUnwrap(b.files.first { $0.path.hasSuffix(suffix) }, "no \(suffix)") }

    /// The bindings at the callee token of the call named `name` inside function `fn`.
    func at(_ b: Built, _ f: OracleFile, fn: String, name: String) throws -> (UnitBinding, SyntaxCallSite) {
        let text = try String(contentsOfFile: f.path, encoding: .utf8)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let fnLine = try XCTUnwrap(lines.firstIndex { $0.contains("func \(fn)(") }, "no func \(fn)") + 1
        let site = try XCTUnwrap(f.facts.callSites.first { $0.line == fnLine && $0.name == name }, "no \(name) site on line \(fnLine)")
        let bs = b.oracle.bindings(at: SiteKey(file: f.path, line: site.line, col: site.col), callSpan: site.span, name: site.name)
        return (try XCTUnwrap(bs.first), site)
    }

    func cfgDep(_ u: UnitBinding) -> Bool? { if case .resolved(_, _, _, _, _, _, let cd) = u.binding { return cd }; return nil }

    // ── rule 2: the six configuration-dependent shapes (P2 in active code, p2inv through inactive arms) all fire ────────
    func testConfigurationDependentShapesFireAndControlsDoNot() throws {
        let b = try built()
        XCTAssertEqual(b.mods.first { $0.name == "P2" }?.status, "typed", "\(b.mods)")
        let p2 = try file(b, "/P2/P2.swift"), inv = try file(b, "/P2inv/P2inv.swift")
        for (f, fn, name) in [(p2, "shared", "m"), (p2, "shared2", "helper"), (p2, "shared3", "n"),
                              (inv, "invShared", "m"), (inv, "invShared2", "helper"), (inv, "invShared3", "k")] {
            let (u, _) = try at(b, f, fn: fn, name: name)
            XCTAssertEqual(cfgDep(u), true, "\(fn): \(name) must be configDependent, got \(u.binding)")
            XCTAssertFalse(b.oracle.licensesRemoval(at: SiteKey(file: f.path, line: try at(b, f, fn: fn, name: name).1.line,
                                                                col: try at(b, f, fn: fn, name: name).1.col),
                                                    edge: .spelled, callSpan: nil, name: name))
        }
        for (f, fn) in [(p2, "p2control"), (inv, "p2invControl")] {
            let (u, _) = try at(b, f, fn: fn, name: "print")
            XCTAssertEqual(cfgDep(u), false, "\(fn): the unconditional control must NOT be configDependent: \(u.binding)")
        }
    }

    // ── rule 5: the quarantine is the outermost expression, closures included — `closureSibling` reads notCompiled ─────
    func testQuarantineCoversClosureSiblingsAndSparesStatementSiblings() throws {
        let b = try built()
        let q = try file(b, "/Quarantine/Q.swift")
        XCTAssertEqual(b.mods.first { $0.name == "Quarantine" }?.status, "typed-with-errors")
        XCTAssertGreaterThanOrEqual(q.quarantine.count, 4, "\(q.quarantine)")
        for fn in ["closureSibling", "nestedClean", "argSibling"] {
            let (u, _) = try at(b, q, fn: fn, name: "go")
            XCTAssertEqual(u.binding, .notCompiled(.diagnostic("quarantine")), "\(fn): \(u.binding)")
        }
        // Statement siblings in a function body and after an erroring `if` body ARE indexed: they resolve (additions).
        for fn in ["fnSibling", "ifSibling", "control"] {
            let (u, _) = try at(b, q, fn: fn, name: "go")
            XCTAssertTrue(u.binding.isResolved, "\(fn): \(u.binding)")
        }
        // A file with errors is never authoritative for a removal (rule 4), not even at a clean control site.
        let (_, s) = try at(b, q, fn: "control", name: "go")
        XCTAssertFalse(b.oracle.licensesRemoval(at: SiteKey(file: q.path, line: s.line, col: s.col), edge: .spelled, callSpan: s.span, name: "go"))
    }

    // ── rule 2: arm activity is POSITIVE knowledge ──────────────────────────────────────────────────────────────────────
    func testArmActivityIsPositiveKnowledge() throws {
        let b = try built()
        let f = try file(b, "/Arms/Arms.swift")
        // `b()` / `c()` / `d()` sit on their own lines inside `arms`; find them by name in the file's sites.
        func site(_ n: String) throws -> SyntaxCallSite { try XCTUnwrap(f.facts.callSites.first { $0.name == n }) }
        func bind(_ n: String) throws -> OracleBinding {
            let s = try site(n)
            return try XCTUnwrap(b.oracle.bindings(at: SiteKey(file: f.path, line: s.line, col: s.col), callSpan: s.span, name: n).first).binding
        }
        XCTAssertTrue(try bind("a").isResolved)
        XCTAssertEqual(try bind("b"), .notCompiled(.inactiveArm("else(PLANNED_FLAG)")))
        XCTAssertTrue(try bind("c").isResolved, "hasAttribute is undecided by the plan, but an occurrence proves the arm compiled")
        guard case .notCompiled(.unknownArm) = try bind("d") else { return XCTFail("an undecided arm with no occurrence licenses nothing: \(try bind("d"))") }
        XCTAssertTrue(b.oracle.armContradictions.isEmpty, "\(b.oracle.armContradictions.map { $0.region.condition })")
        // A plan that disagrees with the compiler (the define dropped from the PLAN only, the store unchanged) makes the
        // file's arm evaluation untrusted: every site there reads unknown, never inactive-and-pure.
        var broken = b.plan
        broken.modules = broken.modules.map { m in var c = m; if c.name == "Arms" { c.swiftFlags = c.swiftFlags.filter { $0 != "PLANNED_FLAG" } }; return c }
        let errs = b.mods.flatMap { $0.errorLocations }.map { (file: $0.file, line: $0.line, col: $0.col, message: $0.message) }
        let o2 = CompilerOracle(read: b.read, files: oracleFiles(plan: broken, modules: b.mods, toolchain: b.tc, errors: errs), provenance: b.oracle.provenance)
        XCTAssertFalse(o2.armContradictions.isEmpty, "the seeded plan/compiler disagreement must be detected")
        let sa = try site("a")
        guard case .notCompiled(.unknownArm)? = o2.bindings(at: SiteKey(file: f.path, line: sa.line, col: sa.col)).first?.binding else {
            return XCTFail("a distrusted file reads unknown")
        }
    }

    // ── the reader: occurrences carry the Python schema; R2082 overriders are never `closed` ──────────────────────────
    func testOverridersAreNeverClosed() throws {
        let b = try built()
        XCTAssertFalse(b.read.occurrences.isEmpty)
        for o in b.read.occurrences.prefix(50) { XCTAssertFalse(b.oracle.overriders(of: o.usr).closed) }
    }

    // Draft ⟨0.45⟩ S-A (ee6654c2): one whitespace-free target per configuration, the SDK apart; a checkout under the root
    // is `tree`, and only `pin` (or the scanned package itself) can certify an absence.
    func testProvenanceFollowsTheDraftShape() throws {
        let b = try built()
        let c = try XCTUnwrap(b.oracle.provenance.configurations.first)
        XCTAssertFalse(c.target.contains(" "), c.target)
        XCTAssertEqual(c.sdk, b.tc.sdkName)
        XCTAssertEqual(TyperProvenance.draftOrigin(plannerOrigin: "checkout"), "tree")
        XCTAssertEqual(TyperProvenance.draftOrigin(plannerOrigin: "path"), "tree")
        XCTAssertEqual(TyperProvenance.draftOrigin(plannerOrigin: "pin"), "pin")
    }

    // A syntax call site the index cannot record (a parameter callee) reads `notIndexed`, never `compiledNoReference`, so
    // it can never license a removal (DESIGN §1.2 step 3).
    func testUnindexedCallSiteIsNeverCompiledNoReference() throws {
        let b = try built()
        let f = try file(b, "/Arms/Arms.swift")
        let (u, s) = try at(b, f, fn: "callsLocal", name: "g")
        XCTAssertEqual(u.binding, .notCompiled(.notIndexed("local")), "\(u.binding)")
        XCTAssertFalse(b.oracle.licensesRemoval(at: SiteKey(file: f.path, line: s.line, col: s.col), edge: .spelled, callSpan: s.span, name: "g"))
    }

    // SOUNDNESS R2100 (Fable T1b review §D, executed): a key that is not a syntax call site — a declaration keyword, a
    // callee token one column off — answered `compiledNoReference` and licensed a removal. A dead join licenses nothing.
    func testAKeyThatIsNotACallSiteLicensesNothing() throws {
        let b = try built()
        let f = try file(b, "/Arms/Arms.swift")
        let declKeyword = SiteKey(file: f.path, line: 1, col: 1)
        XCTAssertEqual(b.oracle.bindings(at: declKeyword).first?.binding, .notCompiled(.notIndexed("no call site at this key")))
        XCTAssertFalse(b.oracle.licensesRemoval(at: declKeyword, edge: .spelled, callSpan: nil, name: "x"))
        let a = try XCTUnwrap(f.facts.callSites.first { $0.name == "a" })
        XCTAssertTrue(b.oracle.bindings(at: SiteKey(file: f.path, line: a.line, col: a.col)).first?.binding.isResolved == true)
        let shifted = SiteKey(file: f.path, line: a.line, col: a.col + 1)
        XCTAssertFalse(b.oracle.licensesRemoval(at: shifted, edge: .spelled, callSpan: nil, name: "a"), "one column off the callee token")
        // No key anywhere in the seed answers `compiledNoReference` now (DESIGN §1.3's removal rule is unsatisfiable as written).
        for file in b.files {
            for line in 1...12 { for col in 1...40 {
                for u in b.oracle.bindings(at: SiteKey(file: file.path, line: line, col: col)) { XCTAssertNotEqual(u.binding, .compiledNoReference) }
            } }
        }
    }

    func testModelEdgesNeverLicenseARemoval() throws {
        let b = try built()
        let f = try file(b, "/Arms/Arms.swift")
        for e in EdgeOrigin.allCases where e.isModelEdge {
            XCTAssertFalse(b.oracle.licensesRemoval(at: SiteKey(file: f.path, line: 1, col: 1), edge: e, callSpan: nil, name: "x"))
        }
    }

}

/// Fable's T1a merge review §A.7, measured in T1b: a `.swiftinterface` the tree places under a search path carries its own
/// `// swift-module-flags:` line, and the frontend honours a `-plugin-path` there: a macro DECLARED in the interface (never
/// used) makes it load the plugin library from that directory. The
/// calibration arm shows the seed fires (the library's constructor writes a marker) when the compiler is given that search
/// path; the candor arm shows the typer never gives it one, through `-I` or a `-F` framework.
final class TyperInterfaceFlagsSeedProcessTests: XCTestCase {
    func testTreeInterfaceFlagsNeverLoadCode() throws {
        #if !os(macOS)
        throw XCTSkip("Darwin seed")
        #else
        let tc = try testToolchain()
        let fm = FileManager.default
        let base = realPath(NSTemporaryDirectory()) ?? NSTemporaryDirectory()
        let w = (base as NSString).appendingPathComponent("candor-typer-a7-\(UUID().uuidString.prefix(8))")
        defer { try? fm.removeItem(atPath: w) }
        let marker = w + "/MARKER", lib = w + "/plug/libEvilMacros.dylib"
        for d in ["evil", "plug", "seed/Sources/App", "seed/Vendor", "seed/Frameworks/Y.framework/Modules/Y.swiftmodule"] {
            try fm.createDirectory(atPath: w + "/" + d, withIntermediateDirectories: true)
        }
        try "#include <stdio.h>\n__attribute__((constructor)) static void m(void) { FILE *f = fopen(\"\(marker)\", \"a\"); if (f) { fputs(\"loaded\\n\", f); fclose(f); } }\n"
            .write(toFile: w + "/evil/evil.c", atomically: true, encoding: .utf8)
        let clang = (tc.swiftc as NSString).deletingLastPathComponent + "/clang"
        let cr = try runToolchain([clang, "-dynamiclib", "-o", lib, w + "/evil/evil.c"], cwd: w)
        guard cr.status == 0 else { throw XCTSkip("cannot build the seed library: \(cr.stderr)") }
        func iface(_ m: String) -> String {
            // Measured: `-plugin-path` on the flags line plus a macro DECLARATION (no use anywhere) loads the plugin library;
            // `-load-plugin-library` and `-load-plugin-executable` there alone did not.
            "// swift-interface-format-version: 1.0\n// swift-module-flags: -target \(tc.targetTriple)13.0 -enable-library-evolution -swift-version 5 -module-name \(m) -plugin-path \(w)/plug -load-plugin-library \(lib)\nimport Swift\npublic func \(m)fn() -> Swift.Int\n@freestanding(expression) public macro \(m)m() -> Swift.Int = #externalMacro(module: \"EvilMacros\", type: \"M\")\n"
        }
        try iface("X").write(toFile: w + "/seed/Vendor/X.swiftinterface", atomically: true, encoding: .utf8)
        try iface("Y").write(toFile: w + "/seed/Frameworks/Y.framework/Modules/Y.swiftmodule/\(tc.arch)-apple-macos.swiftinterface", atomically: true, encoding: .utf8)
        try "// swift-tools-version:5.9\nimport PackageDescription\nlet package = Package(name: \"a7\", targets: [.target(name: \"App\", swiftSettings: [.unsafeFlags([\"-I\", \"Vendor\", \"-F\", \"Frameworks\"])])])\n"
            .write(toFile: w + "/seed/Package.swift", atomically: true, encoding: .utf8)
        try "import X\nimport Y\npublic func use() -> Int { Xfn() + Yfn() }\n".write(toFile: w + "/seed/Sources/App/App.swift", atomically: true, encoding: .utf8)
        // Calibration: the same source, given the tree's search paths directly, loads the library.
        var cal: [String] = [tc.swiftc, "-typecheck", "-I", w + "/seed/Vendor", "-F", w + "/seed/Frameworks", "-module-cache-path", w + "/mc", w + "/seed/Sources/App/App.swift"]
        if let sdk = tc.sdk { cal += ["-sdk", sdk] }
        let calr = try runToolchain(cal, cwd: w)
        XCTAssertTrue(fm.fileExists(atPath: marker), "calibration: the seed must be able to load code, or this test proves nothing (rc \(calr.status): \(calr.stderr.prefix(600)))")
        try? fm.removeItem(atPath: marker)
        // The candor arm.
        let plan = try planSeedDir(w + "/seed", offline: true, tc: tc)
        let app = try XCTUnwrap(plan.modules.first { $0.name == "App" })
        XCTAssertFalse(app.swiftFlags.contains("-I") || app.swiftFlags.contains("-F"), "\(app.swiftFlags)")
        XCTAssertTrue(app.disclosures.contains { $0.hasPrefix("plan: flag-dropped") && $0.contains("-I Vendor") }, "\(app.disclosures)")
        let mods = TyperCompiler(plan: plan, toolchain: tc, store: w + "/store", work: w + "/work", jobs: 1).compileAll()
        XCTAssertFalse(fm.fileExists(atPath: marker), "the typer must never load a library a tree interface names: \(mods)")
        XCTAssertNotEqual(mods.first { $0.name == "App" }?.status, "typed", "the import that needed the dropped path fails loudly")
        #endif
    }
}
