import Foundation
import SwiftParser
import SwiftSyntax

// THE RESOLUTION ORACLE (typer lane T1b, DESIGN §1.3). Three-valued and multi-unit: a site is answered once per FRESH
// unit covering its file, and the two licensing rules read those answers:
//   * ADDITION takes the union of the `resolved` answers;
//   * REMOVAL needs every fresh unit to answer `compiledNoReference` (none `resolved`), the site not `configDependent`,
//     the edge not a MODEL edge (rule 3), and the module clean (rule 4).
// T1b builds and measures it; nothing in the scan calls it (ci/self-gate.sh pins that). Who launches the typer is
// decided with rust's at T2a.

public enum NotCompiled: Codable, Equatable, Hashable, Sendable {
    case inactiveArm(String)          // the `#if` condition that is false under the plan
    case unknownArm(String)           // the plan does not decide the condition, and no occurrence proves it active
    case moduleFailed(String)         // the module (or this file) is untyped, with the S-B cause
    case diagnostic(String)           // inside the quarantine of a compiler error
    case stale                        // the source is newer than the unit that indexed it
    case noStore                      // no unit covers the file
    case inExpansion(String)          // only a macro expansion buffer holds the reference
    case generatedSource(String)
    case macroUnavailable(String)
    case noSDK(String)
    case manifestOutsideSubset
    /// A syntax CALL SITE in a positively compiled region where the compiler recorded no occurrence at all: a local or
    /// parameter callee, a compiler special form, or an unexplained miss (DESIGN §1.2 step 3: an engine defect, counted,
    /// never pure). Never `compiledNoReference`: the index's silence there is not a "no reference" answer.
    case notIndexed(String)
}

public enum BodyAvailability: String, Codable, Sendable {
    case walked          // a `def` of the USR sits in a compiled (typed) file of this plan
    case bodiless        // no `def` in the plan: SDK, binary, unchained, synthesized (DESIGN §1.4 rule 1)
}

public enum OracleBinding: Codable, Equatable, Sendable {
    case resolved(usr: String, kind: Int, dynamic: Bool, receiver: String?, implicit: Bool, hasBody: BodyAvailability,
                  configDependent: Bool)
    case compiledNoReference
    case notCompiled(NotCompiled)

    public var isResolved: Bool { if case .resolved = self { return true }; return false }
}

public struct SiteKey: Codable, Hashable, Sendable {
    public var file: String     // absolute, symlink-resolved
    public var line: Int
    public var col: Int
    public init(file: String, line: Int, col: Int) { self.file = file; self.line = line; self.col = col }
}

public struct UnitBinding: Codable, Equatable, Sendable {
    public var unit: String
    public var configuration: String
    public var binding: OracleBinding
}

/// How an EDGE came to exist (DESIGN §1.4 rule 3). Only a `spelled` edge is a binding the compiler can confirm or deny;
/// the others are candor's model and are outside every removal population (T5), whatever the store says.
public enum EdgeOrigin: String, Codable, Sendable, CaseIterable {
    case spelled
    case hookDescription        // `description` through interpolation, `print`, `String(describing:)`
    case hookEquatable          // derived `!=` to `==`
    case hookComparable         // `sort` to `<`
    case hookCodable            // `encode(to:)` / `init(from:)`
    case synthesizedWitness     // the synthesized-witness walk
    case closureFlow            // `callback:` function-value flow
    case kappaHop               // a κ hop
    public var isModelEdge: Bool { self != .spelled }
}

/// The oracle's provenance, shaped as draft ⟨0.45⟩ S-A (candor-spec `draft/0.45-typer-b` @ ee6654c2, under review): one
/// configuration element per compiled configuration with ONE whitespace-free `target` triple and an optional `sdk`, and per
/// dependency an `origin` of `pin` (fetched and verified by candor), `checkout` (outside the scanned root, not obtained by
/// candor — the T1a planner never reads one), `tree` (inside the root: a path dependency, or a checkout under the
/// package's own `.build/checkouts`, whose `.git/HEAD` is the tree's own claim — SOUNDNESS R2092) or `operator`. No report
/// carries it yet.
public struct TyperConfigurationRecord: Codable, Equatable, Sendable {
    public var id: String
    public var target: String
    public var sdk: String?
    public var conditions: [String]
}

public struct TyperDependencyRecord: Codable, Equatable, Sendable {
    public var identity: String
    public var revision: String?
    public var origin: String
}

public struct TyperProvenance: Codable, Sendable {
    public var toolchain: String
    public var configurations: [TyperConfigurationRecord]
    public var planLevel: String
    public var environmentAssumed: String
    public var dependencies: [TyperDependencyRecord]
    public init(toolchain: String, configurations: [TyperConfigurationRecord], planLevel: String, environmentAssumed: String,
                dependencies: [TyperDependencyRecord]) {
        self.toolchain = toolchain; self.configurations = configurations; self.planLevel = planLevel
        self.environmentAssumed = environmentAssumed; self.dependencies = dependencies
    }

    /// Draft S-A origin for a T1a planner origin: `pin` stays `pin`; a checkout the planner read is under the root's
    /// `.build/checkouts` and a path dependency is confined to the root, so both are `tree`.
    public static func draftOrigin(plannerOrigin o: String) -> String {
        switch o {
        case "pin": return "pin"
        case "checkout", "path": return "tree"
        default: return o
        }
    }

    public static func of(_ plan: TyperPlan, triple: String, sdkName: String?) -> TyperProvenance {
        TyperProvenance(toolchain: plan.typer,
                        configurations: [TyperConfigurationRecord(id: "c0", target: triple, sdk: sdkName, conditions: plan.configuration)],
                        planLevel: plan.planLevel, environmentAssumed: plan.environmentAssumed.isEmpty ? "empty" : "\(plan.environmentAssumed)",
                        dependencies: plan.packages.dropFirst().map {
                            TyperDependencyRecord(identity: $0.identity, revision: $0.revision, origin: draftOrigin(plannerOrigin: $0.origin))
                        })
    }
}

public protocol ResolutionOracle {
    func bindings(at site: SiteKey) -> [UnitBinding]
    func occurrences(inUnitOf usr: String) -> [IndexOccurrence]
    func overriders(of usr: String) -> (set: Set<String>, closed: Bool)
    func declaration(_ usr: String) -> IndexOccurrence?
    var provenance: TyperProvenance { get }
}

/// The SYNTACTIC oracle: what candor knows with no compiler. It answers every site `notCompiled(.noStore)`, so it licenses
/// no addition and no removal; the frozen hand resolver's answers stay what they are (ruling 1, arm C). It exists so a
/// caller is written once against the protocol and a missing store degrades to a disclosed answer, never to "pure".
public struct SyntacticOracle: ResolutionOracle {
    public init(provenance: TyperProvenance) { self.provenance = provenance }
    public func bindings(at site: SiteKey) -> [UnitBinding] { [UnitBinding(unit: "-", configuration: "-", binding: .notCompiled(.noStore))] }
    public func occurrences(inUnitOf usr: String) -> [IndexOccurrence] { [] }
    public func overriders(of usr: String) -> (set: Set<String>, closed: Bool) { ([], false) }
    public func declaration(_ usr: String) -> IndexOccurrence? { nil }
    public let provenance: TyperProvenance
}

/// The facts the compiler oracle needs about one compiled file.
public struct OracleFile: Sendable {
    public var path: String
    public var module: String
    public var moduleStatus: String          // typed | typed-with-errors | untyped:<cause>
    public var untyped: Bool                 // listed in the module's `untypedFiles`
    public var facts: TyperFileFacts
    public var quarantine: [SourceSpan]
    public var hasErrors: Bool
    /// Draft S-A origin of the package this file belongs to (`root` for the scanned package itself).
    public var packageOrigin: String = "root"
}

public final class CompilerOracle: ResolutionOracle {
    public let provenance: TyperProvenance
    let files: [String: OracleFile]
    /// file -> unit name -> that unit's occurrences in the file
    var byFileUnit: [String: [String: [IndexOccurrence]]] = [:]
    var unitsByFile: [String: [IndexStoreUnit]] = [:]
    var defsByUSR: [String: IndexOccurrence] = [:]
    var overriders: [String: Set<String>] = [:]
    var bodyFiles: Set<String> = []
    /// Regions SwiftIfConfig called inactive that hold an occurrence of their own: the plan's configuration and the
    /// compiler disagree there, so the file's arm evaluation is not trusted (every site reads `unknownArm`).
    public private(set) var armContradictions: [(file: String, region: ArmRegion)] = []
    var distrustedFiles: Set<String> = []
    /// Regions the plan could not decide that an occurrence proves active (positive knowledge, rule 2).
    var provenActive: [String: [SourceSpan]] = [:]

    public init(read: IndexStoreReadResult, files: [OracleFile], provenance: TyperProvenance) {
        self.provenance = provenance
        var fm: [String: OracleFile] = [:]
        for f in files { fm[f.path] = f }
        self.files = fm
        // record -> units listing it (a record is content-addressed; several units may list the same one)
        var unitsOfRecord: [String: [String]] = [:]
        for u in read.units {
            for r in u.records { unitsOfRecord[r.record, default: []].append(u.name) }
            for r in u.records { unitsByFile[canonical(r.file), default: []].append(u) }
        }
        for o in read.occurrences {
            let f = canonical(o.file)
            for un in unitsOfRecord[o.record] ?? ["-"] { byFileUnit[f, default: [:]][un, default: []].append(o) }
            if o.has("def") {
                if defsByUSR[o.usr] == nil { defsByUSR[o.usr] = o }
                if let of = fm[f], !of.untyped, !of.moduleStatus.hasPrefix("untyped") { bodyFiles.insert(o.usr) }
            }
            for r in o.relations("overrideOf") { overriders[r.usr, default: []].insert(o.usr) }
        }
        // Arm evidence: an occurrence inside a region is proof the compiler compiled it.
        for (path, f) in fm {
            let occ = byFileUnit[path]?.values.flatMap { $0 } ?? []
            for r in f.facts.regions where r.state != .active {
                let hit = occ.contains { r.span.contains(line: $0.line, col: $0.col) && !$0.has("implicit") }
                if hit && r.state == .inactive { armContradictions.append((path, r)); distrustedFiles.insert(path) }
                if hit && r.state == .unknown { provenActive[path, default: []].append(r.span) }
            }
        }
    }

    func canonical(_ p: String) -> String { realPath(p) ?? p }

    /// The arm a position is in, with positive evidence applied: an unknown region an occurrence proves compiled is
    /// active; a file whose plan configuration contradicts the compiler is unknown throughout.
    public func armState(file: String, line: Int, col: Int) -> (ArmState, String) {
        guard let f = files[file] else { return (.unknown, "file not in the plan") }
        if distrustedFiles.contains(file) { return (.unknown, "the plan's #if evaluation disagrees with the compiler in this file") }
        guard let r = f.facts.arm(line: line, col: col) else { return (.active, "") }
        if r.state == .unknown, provenActive[file]?.contains(where: { $0 == r.span }) == true { return (.active, r.condition) }
        return (r.state, r.condition)
    }

    /// DESIGN §1.4 rule 2: (a) the bound declaration, or any declaration referenced inside the same call expression (a
    /// typealias, an extension, an import on the resolution path), lies in a conditional region, or the bound module is
    /// imported only under `#if`; (b) an inactive or unknown region of ANY planned file declares the same base name. (b) is
    /// keyed by name only, wider than the design's receiver-type families: the over-approximation keeps the union.
    public func configDependent(site: SiteKey, usr: String, name: String, callSpan: SourceSpan?) -> Bool {
        if let d = defsByUSR[usr], let df = files[canonical(d.file)], df.facts.isConditional(line: d.line, col: d.col) { return true }
        if let cs = callSpan, let occ = byFileUnit[site.file]?.values.flatMap({ $0 }) {
            for o in occ where cs.contains(line: o.line, col: o.col) {
                if let d = defsByUSR[o.usr], let df = files[canonical(d.file)], df.facts.isConditional(line: d.line, col: d.col) { return true }
            }
        }
        if let f = files[site.file], !f.facts.conditionalImports.isEmpty {
            if let d = defsByUSR[usr], f.facts.conditionalImports.contains(d.module) { return true }
            if defsByUSR[usr] == nil { return true }     // bound outside the plan (SDK): any conditional import may supply it
        }
        let base = name.split(separator: "(").first.map(String.init) ?? name
        return inactiveNames.contains(base)
    }
    lazy var callSiteAt: [SiteKey: SyntaxCallSite] = {
        var m: [SiteKey: SyntaxCallSite] = [:]
        for f in files.values { for c in f.facts.callSites { m[SiteKey(file: f.path, line: c.line, col: c.col)] = c } }
        return m
    }()
    lazy var inactiveNames: Set<String> = files.values.reduce(into: Set<String>()) { $0.formUnion($1.facts.inactiveNames) }

    public func bindings(at site: SiteKey) -> [UnitBinding] { bindings(at: site, callSpan: nil, name: nil) }

    public func bindings(at site: SiteKey, callSpan: SourceSpan?, name: String?) -> [UnitBinding] {
        guard let f = files[site.file] else { return [UnitBinding(unit: "-", configuration: "-", binding: .notCompiled(.noStore))] }
        let cfg = provenance.configurations.first?.id ?? "-"
        if f.moduleStatus.hasPrefix("untyped") { return [UnitBinding(unit: "-", configuration: cfg, binding: .notCompiled(.moduleFailed(f.moduleStatus)))] }
        if f.untyped { return [UnitBinding(unit: "-", configuration: cfg, binding: .notCompiled(.moduleFailed("untyped:typer-failed")))] }
        let (arm, cond) = armState(file: site.file, line: site.line, col: site.col)
        if arm == .inactive { return [UnitBinding(unit: "-", configuration: cfg, binding: .notCompiled(.inactiveArm(cond)))] }
        if arm == .unknown { return [UnitBinding(unit: "-", configuration: cfg, binding: .notCompiled(.unknownArm(cond)))] }
        let quarantined = f.quarantine.contains { $0.contains(line: site.line, col: site.col) }
        let units = byFileUnit[site.file] ?? [:]
        if units.isEmpty { return [UnitBinding(unit: "-", configuration: cfg, binding: .notCompiled(.noStore))] }
        var out: [UnitBinding] = []
        let mtime = (try? FileManager.default.attributesOfItem(atPath: site.file)[.modificationDate] as? Date)??.timeIntervalSince1970
        for un in units.keys.sorted() {
            let unit = unitsByFile[site.file]?.first { $0.name == un }
            if let m = mtime, let u = unit, m > u.modificationTime + 1e-3 {
                out.append(UnitBinding(unit: un, configuration: cfg, binding: .notCompiled(.stale))); continue
            }
            let here = units[un]!.filter { $0.line == site.line && $0.col == site.col && ($0.has("ref") || $0.has("call")) }
            if here.isEmpty {
                // A file with errors is never authoritative for `compiledNoReference` (rule 4), and a quarantined site is
                // disclosed as such (rule 5).
                if let cs = callSiteAt[site] {
                    let why = cs.localCallee ? "local" : cs.baseIsBuiltin ? "builtin" : cs.baseIsLocal ? "member-of-local" : "unexplained"
                    out.append(UnitBinding(unit: un, configuration: cfg, binding: quarantined ? .notCompiled(.diagnostic("quarantine"))
                                           : f.hasErrors ? .notCompiled(.diagnostic("file has errors")) : .notCompiled(.notIndexed(why))))
                    continue
                }
                // SOUNDNESS R2100 (Fable T1b review §D): a key that is NOT a syntax call site answered `compiledNoReference`,
                // so a dead join (a column convention, a realpath, a line ending) made a hand edge's site read "compiled, no
                // reference" and licensed its removal. A key the syntax pass does not know is not evidence of anything.
                if quarantined { out.append(UnitBinding(unit: un, configuration: cfg, binding: .notCompiled(.diagnostic("quarantine")))) }
                else if f.hasErrors { out.append(UnitBinding(unit: un, configuration: cfg, binding: .notCompiled(.diagnostic("file has errors")))) }
                else { out.append(UnitBinding(unit: un, configuration: cfg, binding: .notCompiled(.notIndexed("no call site at this key")))) }
                continue
            }
            for o in here {
                let recv = o.relations("receivedBy").first?.usr
                out.append(UnitBinding(unit: un, configuration: cfg, binding: .resolved(
                    usr: o.usr, kind: o.kind, dynamic: o.has("dynamic"), receiver: recv, implicit: o.has("implicit"),
                    hasBody: bodyFiles.contains(o.usr) ? .walked : .bodiless,
                    configDependent: configDependent(site: site, usr: o.usr, name: name ?? o.name, callSpan: callSpan))))
            }
        }
        return out
    }

    public func occurrences(inUnitOf usr: String) -> [IndexOccurrence] {
        byFileUnit.values.flatMap { $0.values.flatMap { $0 } }.filter { o in o.rel.contains { $0.usr == usr && ($0.roles.contains("calledBy") || $0.roles.contains("containedBy")) } }
    }

    /// Overriders by the store's `overrideOf` relations. NEVER `closed`: an implicit witness is recorded only by the
    /// request order of the job that indexed it (SOUNDNESS R2082 — measured, a different conformance in another job), so
    /// an absent overrider is not "no implementor".
    public func overriders(of usr: String) -> (set: Set<String>, closed: Bool) { (overriders[usr] ?? [], false) }
    public func declaration(_ usr: String) -> IndexOccurrence? { defsByUSR[usr] }

    /// The REMOVAL licence as DESIGN §1.3 states it: every fresh unit `compiledNoReference`, none resolved; not
    /// configuration-dependent; not a model edge; the module clean. Since R2100 no site answers `compiledNoReference` (a
    /// call site the compiler compiled carries a reference or is `notIndexed`; any other key is `notIndexed`), so this
    /// returns false everywhere. That is deliberate until T2b: the licence the design needs is "every fresh unit BOUND the
    /// site to a declaration outside the hand edge's candidate set", a DESIGN §1.3 amendment owed before T2b.
    public func licensesRemoval(at site: SiteKey, edge: EdgeOrigin, callSpan: SourceSpan?, name: String) -> Bool {
        // Only the scanned package's own code or `pin` content (verified by candor) can certify an absence: a `tree` or
        // `checkout` dependency's content is the tree's claim (draft S-A; SOUNDNESS R2092).
        guard !edge.isModelEdge, let f = files[site.file], f.moduleStatus == "typed", !f.hasErrors,
              f.packageOrigin == "root" || f.packageOrigin == "pin" else { return false }
        let bs = bindings(at: site, callSpan: callSpan, name: name)
        guard !bs.isEmpty, bs.allSatisfy({ $0.binding == .compiledNoReference }) else { return false }
        return !inactiveNames.contains(name)
    }
}

/// Build the oracle's file table for a compiled plan: parse each planned Swift source, evaluate its `#if` regions with the
/// module's configuration, and turn each compiler error into its quarantine.
public func oracleFiles(plan: TyperPlan, modules: [CompiledModule], toolchain: TyperToolchain,
                        errors: [(file: String, line: Int, col: Int, message: String)]) -> [OracleFile] {
    let status = Dictionary(modules.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
    let origin = Dictionary(plan.packages.enumerated().map { ($1.identity, $0 == 0 ? "root" : TyperProvenance.draftOrigin(plannerOrigin: $1.origin)) },
                            uniquingKeysWith: { a, _ in a })
    var errsByFile: [String: [(Int, Int)]] = [:]
    for e in errors { errsByFile[realPath(e.file) ?? e.file, default: []].append((e.line, e.col)) }
    var out: [OracleFile] = []
    for m in plan.modules where m.language == "swift" {
        let cfg = PlanBuildConfiguration.forModule(m, plan: plan, toolchain: toolchain)
        let st = status[m.name]
        let untypedFiles = Set((st?.untypedFiles ?? []).map { realPath($0) ?? $0 })
        for src in m.sources {
            let p = realPath(src) ?? src
            guard let text = try? String(contentsOfFile: p, encoding: .utf8) else { continue }
            let facts = typerFileFacts(path: p, source: text, configuration: cfg)
            var q: [SourceSpan] = []
            let es = errsByFile[p] ?? []
            if !es.isEmpty {
                let tree = Parser.parse(source: text)
                let conv = SourceLocationConverter(fileName: p, tree: tree)
                for (l, c) in es { if let s = quarantineSpan(tree: tree, converter: conv, line: l, col: c) { q.append(s) } }
            }
            out.append(OracleFile(path: p, module: m.name, moduleStatus: st?.status ?? m.status, untyped: untypedFiles.contains(p),
                                  facts: facts, quarantine: q, hasErrors: !es.isEmpty, packageOrigin: origin[m.package] ?? "tree"))
        }
    }
    return out
}
