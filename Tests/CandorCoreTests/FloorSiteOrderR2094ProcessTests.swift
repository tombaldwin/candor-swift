import XCTest
import Foundation

/// SOUNDNESS R2094 — the R2047 floor arm's dedupe keyed on the REASON alone, and a unit's floor sites come out of a `Set`, whose
/// iteration order is seeded per process. Two sites of one leaf share a reason but ask different targets (a literal receiver's
/// member can be any same-named member; an implicit member in a case pattern only a STATIC one), so whichever the Set met first
/// decided whether the unit was disclosed: the same binary on the same tree gave `[]` in some runs and `Unknown` in others
/// (`dMix` below; measured 13 `[]` / 3 `Unknown` of 16 on the pre-fix build). `d1/main.swift` executes `dMix` and writes the marker.
/// The Set order cannot be chosen from a test, so this repeats the scan: a fixed reading needs every run to agree, and the pre-fix
/// build fails it with probability 1 - (3/16)^N - (13/16)^N per N runs.
final class FloorSiteOrderR2094ProcessTests: XCTestCase {
    func testFloorSitesOfOneLeafAreAnsweredWhateverOrderTheSetIterates() throws {
        let bin = try ProcessHarness.binaryURL(for: Self.self)
        let fx = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/FloorR2047/d1")
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("candor-r2094-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        var readings = Set<String>()
        for i in 0..<24 {
            let out = tmp.appendingPathComponent("r\(i)")
            let r = try ProcessHarness.runRaw(bin, [fx.path, "--out", out.path])
            XCTAssertEqual(r.code, 0, r.err)
            let name = try XCTUnwrap(try FileManager.default.contentsOfDirectory(atPath: tmp.path).first {
                $0.hasPrefix("r\(i).") && $0.hasSuffix(".Swift.json") && !$0.contains("callgraph") && !$0.contains("hierarchy") })
            let d = try JSONSerialization.jsonObject(with: Data(contentsOf: tmp.appendingPathComponent(name))) as? [String: Any]
            var by: [String: [String: Any]] = [:]
            for case let f as [String: Any] in (d?["functions"] as? [Any]) ?? [] { if let n = f["fn"] as? String { by[n] = f } }
            let dMix = by["dMix"]
            XCTAssertEqual((dMix?["unknownWhy"] as? [String]) ?? [], ["dispatch:<untyped>.dval"],
                           "run \(i): dMix evaluates `false.dval` (executed: writes) and must be disclosed in EVERY run — \(dMix ?? [:])")
            XCTAssertNil(by["tMix"], "run \(i): the pure twin must stay absent (pure)")
            readings.insert("\(dMix?["inferred"] ?? "-")")
        }
        XCTAssertEqual(readings.count, 1, "the reading must be one value across runs: \(readings)")
    }
}
