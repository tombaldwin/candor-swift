import XCTest
import Foundation

/// SOUNDNESS R2031–R2039, R2043–R2046 (the floor lane) — the executed fixtures the swift index-store differential exposed, checked in
/// as a matrix. Every LOUD cell below runs a body that creates a marker file (`exec-ground-truth.txt` in each fixture lists the
/// markers a run of `main.swift` / `Nfx <cell>` wrote), and every one read ABSENT (or `Unknown` only where noted) on 0.43.0 and
/// 0.44.0, so `deny Fs <cell>` exited 0 over a real write.
///
/// Each cell pins what THIS engine must read now:
///   * `.fs`   — a RESOLUTION: the write is charged, so `deny Fs <cell>` exits 1 (R2034/R2043 the subscript the labels select,
///               the R2037/R2046 cells are `.queued`: that typing was withdrawn, see the cells);
///   * `.hedge` — a SITE HEDGE: `Unknown` whose reason names the member, so `deny Unknown <cell>` exits 1 and the row is no longer
///               a purity claim (the R2047 floor arm: a member site no edge answered whose leaf an effectful unit of the package bears);
///   * `.pure` — a PURE TWIN (unique member names): nothing may be charged or hedged;
///   * `.keep` — a cell 0.44.0 already charged: it must still be charged.
/// The `main044` column is the 0.44.0 reading, for the record; it is what the compiler-backed resolver (DESIGN.md §5) must
/// also beat, so this is that migration's acceptance matrix too.
final class FloorSiteHedgeR2047ProcessTests: XCTestCase {
    /// `.queued`: an executed write this lane does NOT close (R2037/R2046, the `T!` field typing withdrawn after two merge-review
    /// rounds); pinned at 0.44.0's reading or a disclosure, so the queued lane's change shows up here as a cell to flip to `.fs`.
    enum Want { case fs, hedge(String), pure, keep, queued }
    struct Cell { let fx: String; let qual: String; let want: Want; let main044: String }

    static let cells: [Cell] = [
        // R2031 — literal-typed receiver
        Cell(fx: "fx", qual: "Bool.litCallerLoud", want: .hedge("dispatch:<untyped>.litLoud"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Lit1", want: .hedge("dispatch:<untyped>.vLit"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Lit2", want: .hedge("dispatch:<untyped>.vLit"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Lit3", want: .hedge("dispatch:<untyped>.vLit"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Lit4", want: .hedge("dispatch:<untyped>.vLit"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Lit5", want: .hedge("dispatch:<untyped>.vLitS"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Lit6", want: .hedge("dispatch:<untyped>.vLitS"), main044: "ABSENT"),
        Cell(fx: "fx", qual: "Bool.litCallerTwin", want: .pure, main044: "ABSENT"),
        // R2032 — key path used as a function over an existential element
        Cell(fx: "fx", qual: "kpCallerDyn", want: .hedge("dispatch:<untyped>.kpExpr"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2ExMapKP", want: .hedge("dispatch:<untyped>.exProp"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2ExMapKPQ", want: .pure, main044: "ABSENT"),
        Cell(fx: "fx", qual: "kpTwinConc", want: .pure, main044: "ABSENT"),
        Cell(fx: "fx", qual: "kpCallerConc", want: .keep, main044: "Fs"),
        Cell(fx: "fx2", qual: "v2ExMapClosure", want: .keep, main044: "Fs"),
        Cell(fx: "fx2", qual: "V2CfgsQ.cfgDescOther", want: .hedge("dispatch:<untyped>.cfgDesc"), main044: "ABSENT"),
        // R2033 — hoisted-let enum binder
        Cell(fx: "fx", qual: "PBEv.evDesc", want: .hedge("dispatch:<untyped>.desc"), main044: "ABSENT"),
        Cell(fx: "fx", qual: "PBEv.evExpanded", want: .hedge("dispatch:<untyped>.expandedSQL"), main044: "ABSENT"),
        Cell(fx: "fx", qual: "PBEv.evIfCase", want: .hedge("dispatch:<untyped>.desc"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Switch", want: .hedge("dispatch:<untyped>.vtag"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2IfCase", want: .hedge("dispatch:<untyped>.vtag"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2GuardCase", want: .hedge("dispatch:<untyped>.vtag"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "e2", want: .hedge("dispatch:<untyped>.w3"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "e4", want: .hedge("dispatch:<untyped>.w3"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "e1", want: .keep, main044: "Fs"),
        Cell(fx: "fx", qual: "PBEvQ.evQDesc", want: .pure, main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2TwinSwitch", want: .pure, main044: "ABSENT"),
        // R2034 — a subscript body calling the sibling subscript the labels select (resolution)
        Cell(fx: "fx", qual: "SubAlias.subscript", want: .fs, main044: "ABSENT"),
        Cell(fx: "fx4", qual: "X4Alias.subscript", want: .fs, main044: "ABSENT"),
        Cell(fx: "fx4", qual: "X4Alias4.subscript", want: .fs, main044: "ABSENT"),
        Cell(fx: "fx4", qual: "X4Alias2.viaMethod", want: .keep, main044: "Fs"),
        Cell(fx: "fx", qual: "SubQAlias.subscript", want: .pure, main044: "ABSENT"),
        // R2035 — payload member declared in `extension Outer.Nested`
        Cell(fx: "fx6", qual: "Z1Err.z1outer", want: .hedge("dispatch:R.z1desc"), main044: "ABSENT"),
        Cell(fx: "fx6", qual: "Z2Err.z2outer", want: .hedge("dispatch:R.z2desc"), main044: "ABSENT"),
        Cell(fx: "fx6", qual: "Z4Err.z4outer", want: .hedge("dispatch:R.z4desc"), main044: "ABSENT"),
        Cell(fx: "fx6", qual: "zDirect5", want: .hedge("dispatch:R.z2desc"), main044: "ABSENT"),
        Cell(fx: "fx6", qual: "Z3Err.z3outer", want: .keep, main044: "Fs"),
        Cell(fx: "fx6", qual: "Z5Err.z5outer", want: .pure, main044: "ABSENT"),
        // R2036 — element of a `typealias`'d tuple
        Cell(fx: "fx3", qual: "c1", want: .hedge("dispatch:<untyped>.wf"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "c4", want: .hedge("dispatch:<untyped>.wf"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "c3", want: .hedge("dispatch:<untyped>.wf"), main044: "Unknown"),
        Cell(fx: "fx", qual: "NMgr.fulfill", want: .hedge("dispatch:<untyped>.fail"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Fulfill", want: .hedge("dispatch:<untyped>.vfail"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Fulfill2", want: .hedge("dispatch:<untyped>.vfail"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "v2Fulfill3", want: .hedge("dispatch:<untyped>.vfail"), main044: "ABSENT"),
        Cell(fx: "fx", qual: "NMgr2.fulfill2", want: .pure, main044: "ABSENT"),
        // R2037 — IUO existential stored property. The typing is withdrawn (queued lane); the floor arm and R1896 disclose it.
        Cell(fx: "fx4", qual: "X4Parser.x4body", want: .hedge("dispatch:<untyped>.x4recv"), main044: "ABSENT"),
        Cell(fx: "fx4", qual: "X4Parser4.x4body4", want: .hedge("dispatch:<untyped>.x4recv"), main044: "Unknown"),
        Cell(fx: "fx4", qual: "X4ParserQ.x4bodyQ", want: .pure, main044: "ABSENT"),
        // R2038 — `var items = [T]()`
        Cell(fx: "fx3", qual: "A1.a1", want: .hedge("dispatch:<untyped>.w3"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "A3.a3", want: .hedge("dispatch:<untyped>.w3"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "A4.a4", want: .hedge("dispatch:<untyped>.w3"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "A5.a5", want: .hedge("dispatch:<untyped>.w3p"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "A2.a2", want: .keep, main044: "Fs"),
        // R2039 — `self` in `extension Optional where Wrapped == T`
        Cell(fx: "fx3", qual: "Optional.d1", want: .hedge("dispatch:<untyped>.wc"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "Optional.d2", want: .hedge("dispatch:<untyped>.wc"), main044: "ABSENT"),
        Cell(fx: "fx3", qual: "Optional.d3", want: .hedge("dispatch:<untyped>.wc"), main044: "ABSENT"),
        Cell(fx: "fx", qual: "Optional.setOrCascade", want: .hedge("dispatch:<untyped>.cascade"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "Optional.v2Set", want: .hedge("dispatch:<untyped>.vcasc"), main044: "ABSENT"),
        Cell(fx: "fx2", qual: "Optional.v2Set2", want: .hedge("dispatch:<untyped>.vcasc"), main044: "ABSENT"),
        Cell(fx: "fx", qual: "Optional.setOrCascade2", want: .pure, main044: "ABSENT"),
        // R2043 — subclass subscript: the INHERITED subscript the argument selects (resolution)
        Cell(fx: "nfx", qual: "nSubDirect", want: .fs, main044: "ABSENT"),
        Cell(fx: "nfx", qual: "nSubMap", want: .fs, main044: "ABSENT"),
        Cell(fx: "nfx", qual: "nSub2Direct", want: .fs, main044: "ABSENT"),
        Cell(fx: "nfx", qual: "nSub3Direct", want: .keep, main044: "Fs"),
        Cell(fx: "nfx", qual: "nSubQDirect", want: .pure, main044: "ABSENT"),
        // R2044 — Self-returning protocol-extension property on a platform static
        Cell(fx: "nfx", qual: "nBundleBody", want: .hedge("dispatch:<untyped>.nBundleLoud"), main044: "ABSENT"),
        Cell(fx: "nfx", qual: "nPlatWrapParam", want: .keep, main044: "Fs"),
        Cell(fx: "nfx", qual: "nWrapBody", want: .keep, main044: "Fs"),
        Cell(fx: "nfx", qual: "nWrapQuiet", want: .pure, main044: "ABSENT"),
        // R2045 — implicit member inside an enum case pattern
        Cell(fx: "nfx", qual: "nPatSwitch", want: .hedge("dispatch:<untyped>.nLoudStatic"), main044: "ABSENT"),
        Cell(fx: "nfx", qual: "nPatIf", want: .hedge("dispatch:<untyped>.nLoudStatic"), main044: "ABSENT"),
        Cell(fx: "nfx", qual: "nPatExplicit", want: .keep, main044: "Fs"),
        Cell(fx: "nfx", qual: "nPatQ", want: .pure, main044: "ABSENT"),
        // R2046 — IUO concrete stored property binds the enclosing method. QUEUED: the self-binding is a typed edge to a declared
        // unit, which neither R1896 nor the floor arm treats as unanswered, so `run`/`topRun` stay as 0.44.0 read them (ABSENT).
        Cell(fx: "nfx", qual: "NBench.run", want: .queued, main044: "ABSENT"),
        Cell(fx: "nfx", qual: "NBench.bareRun", want: .hedge("dispatch:<untyped>.run"), main044: "Unknown"),
        Cell(fx: "nfx", qual: "NBench.topRun", want: .queued, main044: "ABSENT"),
        Cell(fx: "nfx", qual: "NBench.optRun", want: .keep, main044: "Fs"),
        Cell(fx: "nfx", qual: "NBench.plainRun", want: .keep, main044: "Fs"),
        Cell(fx: "nfx", qual: "NBenchQ.run", want: .pure, main044: "ABSENT"),
    ]

    static var fixtures: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Fixtures/FloorR2047")
    }

    /// Scan a fixture standalone into a temp dir and return its rows by `fn`.
    func scan(_ bin: URL, _ fx: String, env: [String: String] = [:], tmp: URL) throws -> [String: [String: Any]] {
        let out = tmp.appendingPathComponent("\(fx.replacingOccurrences(of: "/", with: "_"))-\(UUID().uuidString)")
        let r = try ProcessHarness.runRaw(bin, [Self.fixtures.appendingPathComponent(fx).path, "--out", out.path], env: env)
        XCTAssertEqual(r.code, 0, "\(fx) scan: \(r.err)")
        let hit = try FileManager.default.contentsOfDirectory(atPath: tmp.path).first {
            $0.hasPrefix(out.lastPathComponent) && $0.hasSuffix(".Swift.json") && !$0.hasSuffix(".callgraph.json") && !$0.hasSuffix(".hierarchy.json") }
        let data = try Data(contentsOf: tmp.appendingPathComponent(try XCTUnwrap(hit, "\(fx): no report")))
        let d = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        var by: [String: [String: Any]] = [:]
        for case let f as [String: Any] in (d?["functions"] as? [Any]) ?? [] { if let n = f["fn"] as? String { by[n] = f } }
        return by
    }

    private func withTmp<T>(_ body: (URL) throws -> T) throws -> T {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("candor-floor-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        return try body(tmp)
    }

    func testMatrix() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        try withTmp { tmp in
            var reports: [String: [String: [String: Any]]] = [:]
            for fx in Set(Self.cells.map(\.fx)).sorted() { reports[fx] = try scan(bin, fx, tmp: tmp) }
            for c in Self.cells {
                let row = reports[c.fx]?[c.qual]
                let inf = Set((row?["inferred"] as? [String]) ?? [])
                let why = (row?["unknownWhy"] as? [String]) ?? []
                let label = "\(c.fx) \(c.qual) (0.44.0: \(c.main044)) read \(inf.sorted()) \(why)"
                switch c.want {
                case .fs, .keep: XCTAssertTrue(inf.contains("Fs"), "must charge Fs: " + label)
                case .hedge(let w):
                    XCTAssertTrue(inf.contains("Unknown"), "must disclose: " + label)
                    XCTAssertTrue(why.contains(w), "reason must name the member (\(w)): " + label)
                case .pure: XCTAssertTrue(inf.isEmpty, "pure twin must read pure: " + label)
                case .queued:
                    let read = inf.contains("Fs") ? "Fs" : inf.contains("Unknown") ? "Unknown" : "ABSENT"
                    XCTAssertTrue(read == c.main044 || read == "Unknown", "queued cell must read as 0.44.0 or a disclosure: " + label)
                }
            }
        }
    }

    /// The gate itself, on one cell of each kind: a resolution flips `deny Fs` 0 → 1; a hedge leaves `deny Fs` at 0 and flips
    /// `deny Unknown` to 1; a pure twin passes both.
    func testGateFlips() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        try withTmp { tmp in
            func gate(_ fx: String, _ rule: String) throws -> Int32 {
                let pol = tmp.appendingPathComponent("p-\(UUID().uuidString)")
                try rule.write(to: pol, atomically: true, encoding: .utf8)
                return try ProcessHarness.runRaw(bin, [Self.fixtures.appendingPathComponent(fx).path, "--out",
                                                       tmp.appendingPathComponent("g-\(UUID().uuidString)").path, "--policy", pol.path]).code
            }
            XCTAssertEqual(try gate("nfx", "deny Fs nSubDirect"), 1)
            XCTAssertEqual(try gate("fx4", "deny Unknown X4Parser.x4body"), 1)
            XCTAssertEqual(try gate("fx3", "deny Fs e2"), 0)
            XCTAssertEqual(try gate("fx3", "deny Unknown e2"), 1)
            XCTAssertEqual(try gate("nfx", "deny Unknown nPatIf"), 1)
            XCTAssertEqual(try gate("nfx", "deny Fs NBenchQ.run"), 0)
            XCTAssertEqual(try gate("nfx", "deny Unknown nPatQ"), 0)
        }
    }

    /// Fable merge review rounds 1–2 — the ACCEPTANCE CELLS for the queued R2037/R2046 `T!` typing lane, pinned at 0.44.0's reading
    /// (this lane withdrew that typing). A future typing must not type a `T!` field to the SCAN's `T` when the field's module cannot
    /// see it. `e1`: target B imports `DepKit` (whose `Kit.m` WRITES, `Kit2.m2` is pure) and not target A (whose `Kit.m` is pure and
    /// `Kit2.m2` WRITES). `e1x`: the same two files in a layout with no `Sources/<Target>/` segment, where no module is known.
    /// Executed: `e1bare*`, `e2*` write; `e1rev*` are pure. Each cell must read as 0.44.0 or better on BOTH arms (standalone, and
    /// chained to `DepKit`'s own report): a write is never ABSENT where 0.44.0 disclosed it, and a pure body never charged `Fs`.
    func testIUOTypingKeysOnTheFieldsModuleBlock1() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        try withTmp { tmp in
            let depOut = tmp.appendingPathComponent("dep")
            let d = try ProcessHarness.runRaw(bin, [Self.fixtures.appendingPathComponent("e1/DepKit").path, "--out", depOut.path])
            XCTAssertEqual(d.code, 0, d.err)
            let depRep = try XCTUnwrap(try FileManager.default.contentsOfDirectory(atPath: tmp.path).first {
                $0.hasPrefix("dep.") && $0.hasSuffix(".Swift.json") && !$0.contains("callgraph") && !$0.contains("hierarchy") })
            for fx in ["e1/app", "e1x"] {
                for env in [[:], ["CANDOR_DEPS": tmp.appendingPathComponent(depRep).path]] {
                    let rows = try scan(bin, fx, env: env, tmp: tmp)
                    let arm = env.isEmpty ? "standalone" : "chained"
                    func inf(_ q: String) -> Set<String>? { (rows[q]?["inferred"] as? [String]).map(Set.init) }
                    // 0.44.0 disclosed these (R1896's own-field hedge): never absent, never a purity claim
                    for q in ["H.e1bare", "H.e1bareQ", "H.e2bare", "H.e2bareQ"] {
                        let i = inf(q) ?? []
                        XCTAssertTrue(i.contains("Unknown") || i.contains("Fs") || !(((rows[q]?["invisible"] as? [String]) ?? []).isEmpty),
                                      "\(fx) \(arm) \(q) writes (executed) and must stay disclosed — \(rows[q] ?? [:])")
                    }
                    // pure bodies: never charged the scan's own effect
                    for q in ["H.e1rev", "H.e1revSelf"] {
                        XCTAssertFalse(inf(q)?.contains("Fs") ?? false, "\(fx) \(arm) \(q) is pure (executed) — \(rows[q] ?? [:])")
                    }
                }
            }
        }
    }

    /// Fable merge review round 2 — `e3`: two targets of ONE package each declare `final class H` with an IUO field `k` (A's `Kit!`,
    /// pure; B's `Kit2!`, which writes), neither importing the other. Executed: `goB`, `goBSelf`, `goBn`, `goBc` write; A's are pure.
    /// A `fields[]` keyed by the owner's simple name published A's typing under B (`deny Unknown H.goBn` 1 -> 0). Pinned at 0.44.0.
    func testIUOFieldsOfSameNamedOwnersInTwoModulesRound2() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        try withTmp { tmp in
            let rows = try scan(bin, "e3/app", tmp: tmp)
            for q in ["H.goB", "H.goBn", "H.goBc"] {
                let i = Set((rows[q]?["inferred"] as? [String]) ?? [])
                XCTAssertTrue(i.contains("Unknown") || i.contains("Fs"), "e3 \(q) writes (executed) and 0.44.0 disclosed it — \(rows[q] ?? [:])")
            }
            for q in ["H.goA", "H.goASelf", "H.goAc"] {
                XCTAssertFalse(((rows[q]?["inferred"] as? [String]) ?? []).contains("Fs"), "e3 \(q) is pure (executed) — \(rows[q] ?? [:])")
            }
            let pol = tmp.appendingPathComponent("p-e3"); try "deny Unknown H.goBn\n".write(to: pol, atomically: true, encoding: .utf8)
            XCTAssertEqual(try ProcessHarness.runRaw(bin, [Self.fixtures.appendingPathComponent("e3/app").path, "--out",
                                                         tmp.appendingPathComponent("g-e3").path, "--policy", pol.path]).code, 1)
        }
    }
}
