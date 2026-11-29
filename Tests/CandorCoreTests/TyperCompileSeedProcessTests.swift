import XCTest
import Foundation
@testable import CandorCore

/// The compile half of the T1a seeds: the zero-execution plan driven through the toolchain's DRIVER, per module, with
/// the import-path self-check and the per-file unit check. Darwin only (the seeds use the macOS SDK: `Network`,
/// `@Observable`, `zlib`); on Linux they skip and say so.
final class TyperCompileSeedProcessTests: XCTestCase {
    func darwin() throws {
        #if !os(macOS)
        throw XCTSkip("the compile seeds need the macOS SDK")
        #endif
    }

    func compile(_ plan: TyperPlan, tc: TyperToolchain) -> (mods: [CompiledModule], store: String) {
        let work = NSTemporaryDirectory() + "candor-typer-cwork-\(UUID().uuidString.prefix(8))"
        let store = work + "/store"
        let c = TyperCompiler(plan: plan, toolchain: tc, store: store, work: work, jobs: 2)
        return (c.compileAll(), store)
    }

    func mod(_ ms: [CompiledModule], _ n: String) throws -> CompiledModule { try XCTUnwrap(ms.first { $0.name == n }, "no module \(n)") }

    // ── seed: a package target named like an SDK module — the self-check catches a plan that loses it ──────
    func testSDKShadowIsCaughtByTheImportPathSelfCheck() throws {
        try darwin()
        let tc = try testToolchain()
        let root = try copySeed("sdk-shadow")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true, tc: tc)
        let good = compile(plan, tc: tc).mods
        XCTAssertEqual(try mod(good, "App").status, "typed", "\(good)")
        XCTAssertEqual(try mod(good, "App").selfCheck, "ok")
        // Inject the silent planner error: the package's `Network` module is dropped from the compile. `import Network`
        // then binds the SDK's module at exit 0 (DESIGN §2.5); the self-check must refuse App.
        var broken = plan
        broken.modules = broken.modules.map { m in var c = m; if c.name == "Network" { c.language = "none" }; return c }
        let bad = compile(broken, tc: tc).mods
        let app = try mod(bad, "App")
        XCTAssertEqual(app.status, "untyped:module-refused", "\(app)")
        XCTAssertTrue(app.selfCheck.contains("import Network") && app.selfCheck.contains(".sdk/"), app.selfCheck)
    }

    // ── seed: a conditional dependency gating a canImport — the undeclared module stays invisible ───────────
    func testConditionalDependencyDoesNotLeakIntoCanImport() throws {
        try darwin()
        let tc = try testToolchain()
        let root = try copySeed("cond-canimport")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true, tc: tc)
        let r = compile(plan, tc: tc)
        XCTAssertEqual(try mod(r.mods, "A").status, "typed", "\(r.mods)")
        // Opt is planned and emitted (it is a root target) but A does not depend on it on macOS: one module directory
        // per module means `canImport(Opt)` cannot be satisfied by Opt having been emitted earlier.
        let a = try XCTUnwrap(plan.modules.first { $0.name == "A" })
        XCTAssertFalse(TyperCompiler(plan: plan, toolchain: tc, store: r.store, work: NSTemporaryDirectory(), jobs: 1)
            .commonArgs(a).contains { $0.hasSuffix("/Opt") }, "Opt's module directory must not be on A's search path")
    }

    func testTraitArmAndSystemLibraryAndResourcesType() throws {
        try darwin()
        let tc = try testToolchain()
        for (seed, module) in [("traits", "T"), ("system-library", "App"), ("resources", "R")] {
            let root = try copySeed(seed)
            defer { try? FileManager.default.removeItem(atPath: root) }
            let plan = try planSeedDir(root, offline: true, tc: tc)
            let m = try mod(compile(plan, tc: tc).mods, module)
            XCTAssertEqual(m.status, "typed", "\(seed): \(m)")
            XCTAssertEqual(m.errorCount, 0, "\(seed): \(m.diagnostics)")
        }
    }

    // ── seed P1: a two-file module with a toolchain macro, BOTH orders, per-file unit check ────────────────
    func testP1BothOrdersCoverEveryFileAndTheLiteralFormFails() throws {
        try darwin()
        let tc = try testToolchain()
        let root = try copySeed("p1-macro")
        defer { try? FileManager.default.removeItem(atPath: root) }
        let plan = try planSeedDir(root, offline: true, tc: tc)
        let files = try XCTUnwrap(plan.modules.first { $0.name == "M" }).sources
        XCTAssertEqual(files.count, 2)
        for order in [files, files.reversed()] {
            var p = plan
            p.modules = p.modules.map { m in var c = m; if c.name == "M" { c.sources = Array(order) }; return c }
            let r = compile(p, tc: tc)
            let m = try mod(r.mods, "M")
            XCTAssertEqual(m.status, "typed", "order \(order.map { ($0 as NSString).lastPathComponent }): \(m)")
            XCTAssertEqual(filesWithoutUnit(store: r.store, files: files), [], "the driver route indexes every file")
            // The literal form must FAIL the same per-file check, in this order too.
            let lit = NSTemporaryDirectory() + "candor-typer-literal-\(UUID().uuidString.prefix(8))"
            var argv = [tc.swiftc, "-typecheck", "-index-store-path", lit, "-module-name", "M", "-parse-as-library"]
            if let sdk = tc.sdk { argv += ["-sdk", sdk, "-target", "\(tc.targetTriple)14.0"] }
            argv += order
            let res = try runToolchain(argv, cwd: NSTemporaryDirectory())
            XCTAssertEqual(res.status, 0, res.stderr)
            let missing = filesWithoutUnit(store: lit, files: files)
            XCTAssertEqual(missing.count, 1, "the literal form keeps only the last writer's unit: \(missing)")
            XCTAssertEqual(missing.first, order.first, "the FIRST file of the order is the one lost")
        }
    }
}
