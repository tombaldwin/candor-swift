import CandorCore
import Foundation
import SwiftParser
import SwiftSyntax

// EXPERIMENTAL typer subcommands of lane T1b (the reader and the oracle). Like T1a's, none of them writes a candor report
// and the scan never calls them; they MEASURE the oracle before any lane lets it change an answer.
//
//   typer-read <store>                the Swift libIndexStore reader, in the Python reader's JSON-line format
//   typer-oracle <typer-index.json>   join coverage, arm activity, quarantine and configuration dependence over a store
//   typer-usrmap <typer-index.json>   the USR -> wire-key map: misses and collisions, against a scan's unit-key probe
//   typer-tier0 <dir|file>...         tier 0 (a flat directory or one file, no manifest) through the driver-routed compile

func typerFail(_ s: String) -> Never { FileHandle.standardError.write(Data("candor-swift: \(s)\n".utf8)); exit(2) }

func typerLibrary(toolchainRoot: String?) -> String {
    guard let l = findIndexStoreLibrary(toolchainRoot: toolchainRoot) else { typerFail("typer: libIndexStore not found (set SWIFT_INDEXSTORE_LIB)") }
    return l
}

func writeOut(_ text: String, _ path: String?) {
    if let path { do { try text.write(toFile: path, atomically: true, encoding: .utf8) } catch { typerFail("cannot write \(path): \(error)") } }
    else { FileHandle.standardOutput.write(Data(text.utf8)) }
}

func runTyperReadCLI(store: String, opts: [String: String]) -> Never {
    // No toolchain discovery: the library is found next to the operator's default toolchain or from SWIFT_INDEXSTORE_LIB.
    let lib = typerLibrary(toolchainRoot: nil)
    do {
        let r = try readIndexStore(store, srcPrefix: opts["--src-prefix"], library: lib)
        var text = ""
        text.reserveCapacity(r.occurrences.count * 200)
        for o in r.occurrences { text += pythonJSONLine(o); text += "\n" }
        writeOut(text, opts["--out"])
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        FileHandle.standardError.write(try enc.encode(r.stats) + Data("\n".utf8))
        exit(0)
    } catch { typerFail("typer-read: \(error)") }
}

func loadIndexResult(_ path: String) -> TyperIndexResult {
    guard let d = FileManager.default.contents(atPath: path) else { typerFail("cannot read \(path)") }
    do { return try JSONDecoder().decode(TyperIndexResult.self, from: d) } catch { typerFail("\(path) is not a typer-index result: \(error)") }
}

struct OracleBuild { let oracle: CompilerOracle; let files: [OracleFile]; let read: IndexStoreReadResult }

func buildOracle(_ res: TyperIndexResult, toolchain tc: TyperToolchain) -> OracleBuild {
    let lib = typerLibrary(toolchainRoot: tc.toolchainRoot)
    let read: IndexStoreReadResult
    do { read = try readIndexStore(res.store, library: lib) } catch { typerFail("typer-oracle: \(error)") }
    let errs = res.modules.flatMap { $0.errorLocations }.map { (file: $0.file, line: $0.line, col: $0.col, message: $0.message) }
    let files = oracleFiles(plan: res.plan, modules: res.modules, toolchain: tc, errors: errs)
    return OracleBuild(oracle: CompilerOracle(read: read, files: files, provenance: TyperProvenance.of(res.plan, triple: tc.targetTriple, sdkName: tc.sdkName)), files: files, read: read)
}

func runTyperOracleCLI(indexJSON: String, opts: [String: String], toolchain tc: TyperToolchain) -> Never {
    let res = loadIndexResult(indexJSON)
    let b = buildOracle(res, toolchain: tc)
    var counts: [String: Int] = [:]
    var tsv = "file\tline\tcol\tname\tform\tclass\n"
    var resolvedSites = 0, configDep = 0, bodiless = 0, dynamic = 0, multiUSR = 0
    var unknownRegions = 0, inactiveRegions = 0, regions = 0
    for f in b.files {
        regions += f.facts.regions.count
        unknownRegions += f.facts.regions.filter { $0.state == .unknown }.count
        inactiveRegions += f.facts.regions.filter { $0.state == .inactive }.count
        for s in f.facts.callSites {
            let key = SiteKey(file: f.path, line: s.line, col: s.col)
            let bs = b.oracle.bindings(at: key, callSpan: s.span, name: s.name)
            var cls: String
            if bs.contains(where: { $0.binding.isResolved }) {
                cls = "joined"
                resolvedSites += 1
                var usrs = Set<String>()
                for u in bs {
                    if case .resolved(let usr, _, let dyn, _, _, let body, let cd) = u.binding {
                        usrs.insert(usr)
                        if cd { configDep += 1 }; if body == .bodiless { bodiless += 1 }; if dyn { dynamic += 1 }
                    }
                }
                if usrs.count > 1 { multiUSR += 1 }
            } else {
                switch bs.first?.binding {
                case .compiledNoReference?:
                    cls = s.localCallee ? "noref:local-callee" : s.baseIsBuiltin ? "noref:builtin" : s.baseIsLocal ? "noref:member-of-local" : "noref:UNEXPLAINED"
                case .notCompiled(let n)?:
                    switch n {
                    case .inactiveArm: cls = "notCompiled:inactiveArm"
                    case .unknownArm: cls = "notCompiled:unknownArm"
                    case .moduleFailed: cls = f.untyped ? "notCompiled:untypedFile" : "notCompiled:moduleFailed"
                    case .diagnostic(let w): cls = w == "quarantine" ? "notCompiled:quarantine" : (s.localCallee ? "notCompiled:errorFile:local-callee" : "notCompiled:errorFile")
                    case .notIndexed(let w):
                        cls = w == "local" ? "noref:local-callee" : w == "builtin" ? "noref:builtin" : w == "member-of-local" ? "noref:member-of-local" : "noref:UNEXPLAINED"
                    case .stale: cls = "notCompiled:stale"
                    case .noStore: cls = "notCompiled:noStore"
                    default: cls = "notCompiled:other"
                    }
                case nil, .resolved?: cls = "none"
                }
            }
            counts[cls, default: 0] += 1
            if cls != "joined" { tsv += "\(f.path)\t\(s.line)\t\(s.col)\t\(s.name)\t\(s.form)\t\(cls)\n" }
        }
    }
    // Explained: a callee that is a local or parameter (the index records no locals) and the compiler's `Builtin`. A member
    // called on a local base (a tuple element, a closure-typed field) is a HYPOTHESIS class and counts against coverage.
    let joined = counts["joined"] ?? 0, unexplained = (counts["noref:UNEXPLAINED"] ?? 0) + (counts["noref:member-of-local"] ?? 0)
    let local = (counts["noref:local-callee"] ?? 0) + (counts["noref:builtin"] ?? 0)
    let positive = joined + local + unexplained
    let summary: [String: Any] = [
        "store": res.store, "files": b.files.count, "units": b.read.stats.units, "occurrences": b.read.stats.occurrences,
        "sites": counts, "regions": regions, "inactiveRegions": inactiveRegions, "unknownRegions": unknownRegions,
        "armContradictions": b.oracle.armContradictions.map { "\($0.file):\($0.region.span.startLine) \($0.region.condition)" },
        "positivelyCompiledSites": positive,
        "joinCoverage": positive == 0 ? 0 : Double(joined) / Double(positive),
        "joinCoverageExcludingLocals": joined + unexplained == 0 ? 0 : Double(joined) / Double(joined + unexplained),
        "resolvedSites": resolvedSites, "resolvedConfigDependent": configDep, "resolvedBodiless": bodiless,
        "resolvedDynamic": dynamic, "sitesWithSeveralUSRs": multiUSR,
        "modules": res.modules.map { "\($0.name)=\($0.status)" },
    ]
    let d = try! JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys])
    writeOut(String(data: d, encoding: .utf8)! + "\n", opts["--out"])
    if let sp = opts["--sites"] { writeOut(tsv, sp) }
    exit(0)
}

// MARK: - the USR -> wire-key map (DESIGN §1.5)

func runTyperUSRMapCLI(indexJSON: String, opts: [String: String], toolchain tc: TyperToolchain) -> Never {
    guard let keysPath = opts["--keys"], let root = opts["--root"] else { typerUsage() }
    let res = loadIndexResult(indexJSON)
    let b = buildOracle(res, toolchain: tc)
    let rootReal = realPathCLI(root)
    guard let keysText = try? String(contentsOfFile: keysPath, encoding: .utf8) else { typerFail("cannot read \(keysPath)") }
    // IDK <key> <rel-file:line:col>. De-duplicated: the ⟨0.29⟩ peek re-runs the binary over the excluded files and its
    // child prints its own IDK lines to the same stream.
    var units: [(key: String, file: String, line: Int, col: Int)] = []
    var seenIDK = Set<Substring>()
    for l in keysText.split(separator: "\n") where l.hasPrefix("IDK\t") && seenIDK.insert(l).inserted {
        let p = l.split(separator: "\t", omittingEmptySubsequences: false)
        guard p.count >= 3 else { continue }
        let loc = p[2].split(separator: ":")
        guard loc.count >= 3, let ln = Int(loc[loc.count - 2]), let c = Int(loc[loc.count - 1]) else { continue }
        let rel = loc[..<(loc.count - 2)].joined(separator: ":")
        let abs = rel.hasPrefix("/") ? rel : realPathCLI((rootReal as NSString).appendingPathComponent(rel))
        units.append((String(p[1]), abs, ln, c))
    }
    // def occurrences per file, by line
    var defs: [String: [IndexOccurrence]] = [:]
    for o in b.read.occurrences where o.has("def") && !o.has("implicit") { defs[realPathCLI(o.file), default: []].append(o) }
    // parse each file once; map a unit's start position to its declaration's NAME token
    var trees: [String: (SourceFileSyntax, SourceLocationConverter)] = [:]
    func nameToken(_ file: String, _ line: Int, _ col: Int) -> (line: Int, col: Int, name: String, kind: String)? {
        if trees[file] == nil {
            guard let t = try? String(contentsOfFile: file, encoding: .utf8) else { return nil }
            let tree = Parser.parse(source: t); trees[file] = (tree, SourceLocationConverter(fileName: file, tree: tree))
        }
        let (tree, conv) = trees[file]!
        guard let tok = tree.token(at: conv.position(ofLine: line, column: col)) else { return nil }
        var cur: Syntax? = Syntax(tok)
        while let c = cur {
            func at(_ t: TokenSyntax, _ k: String) -> (Int, Int, String, String) { let l = t.startLocation(converter: conv); return (l.line, l.column, t.text, k) }
            if let f = c.as(FunctionDeclSyntax.self) { return at(f.name, "func") }
            if let i = c.as(InitializerDeclSyntax.self) { return at(i.initKeyword, "init") }
            if let d = c.as(DeinitializerDeclSyntax.self) { return at(d.deinitKeyword, "deinit") }
            if let s = c.as(SubscriptDeclSyntax.self) { return at(s.subscriptKeyword, "subscript") }
            if let p = c.as(PatternBindingSyntax.self), let id = p.pattern.as(IdentifierPatternSyntax.self) { return at(id.identifier, "var") }
            if let v = c.as(VariableDeclSyntax.self), let id = v.bindings.first?.pattern.as(IdentifierPatternSyntax.self) { return at(id.identifier, "var") }
            if let e = c.as(EnumCaseElementSyntax.self) { return at(e.name, "case") }
            if c.is(CodeBlockItemSyntax.self) || c.is(SourceFileSyntax.self) { return nil }
            cur = c.parent
        }
        return nil
    }
    func declaredInABody(_ file: String, _ line: Int, _ col: Int) -> Bool {
        guard let (tree, conv) = trees[file], let tok = tree.token(at: conv.position(ofLine: line, column: col)) else { return false }
        var cur: Syntax? = Syntax(tok), sawDecl = false
        while let c = cur {
            if c.is(SourceFileSyntax.self) { return false }
            if c.is(FunctionDeclSyntax.self) || c.is(InitializerDeclSyntax.self) || c.is(VariableDeclSyntax.self) || c.is(SubscriptDeclSyntax.self) {
                sawDecl = true
            }
            if sawDecl, c.is(CodeBlockSyntax.self) || c.is(ClosureExprSyntax.self) || c.is(AccessorBlockSyntax.self) { return true }
            cur = c.parent
        }
        return false
    }
    var usrToKeys: [String: Set<String>] = [:], keyToUSRs: [String: Set<String>] = [:]
    var misses: [String: [String]] = [:]
    let planFiles = Set(b.files.map { $0.path })
    let typedFiles = Set(b.files.filter { !$0.moduleStatus.hasPrefix("untyped") && !$0.untyped }.map { $0.path })
    for u in units {
        if u.key == "<main>" || u.key.hasPrefix("<main") { misses["synthetic:<main>", default: []].append(u.key); continue }
        guard planFiles.contains(u.file) else { misses["file-not-in-plan", default: []].append("\(u.key) \(u.file)"); continue }
        guard typedFiles.contains(u.file) else { misses["file-untyped", default: []].append(u.key); continue }
        guard let nt = nameToken(u.file, u.line, u.col) else { misses["no-declaration-at-loc", default: []].append("\(u.key) \(u.file):\(u.line):\(u.col)"); continue }
        let hits = (defs[u.file] ?? []).filter { $0.line == nt.line && $0.col == nt.col }
        if hits.isEmpty && declaredInABody(u.file, nt.line, nt.col) {
            // A declaration inside a function, closure or accessor body (a local type's member, a nested func): the index
            // records no locals, so there is no `def` to key — the unit keeps today's answer.
            misses["local-declaration (index excludes locals)", default: []].append("\(u.key) \(u.file):\(nt.line):\(nt.col)")
            continue
        }
        if hits.isEmpty {
            let (arm, _) = b.oracle.armState(file: u.file, line: nt.line, col: nt.col)
            let cls = arm == .active ? "no-def-occurrence:\(nt.kind)" : "no-def-occurrence:\(arm.rawValue)-arm"
            misses[cls, default: []].append("\(u.key) \(u.file):\(nt.line):\(nt.col)")
            continue
        }
        for h in hits { usrToKeys[h.usr, default: []].insert(u.key); keyToUSRs[u.key, default: []].insert(h.usr) }
    }
    // DESIGN §1.2.1: same-signature conditional definitions share ONE USR, and the store records only the active arm's
    // `def`. A unit with no `def` because it sits in an inactive or unknown arm joins the USR of its twin — the mapped unit
    // whose key differs only by the positional `#n` disambiguator — so the USR maps to the UNION of the arm units.
    func baseKey(_ k: String) -> String { k.range(of: #"#\d+$"#, options: .regularExpression).map { String(k[..<$0.lowerBound]) } ?? k }
    // Twins are looked for in the SAME FILE only: two modules' same-named units (`A.m()` in P2 and in P2inv) are not arms.
    var fileOfKey: [String: String] = [:]
    for u in units { fileOfKey[u.key] = u.file }
    var byBase: [String: [String]] = [:]
    for k in keyToUSRs.keys { byBase["\(fileOfKey[k] ?? "")|\(baseKey(k))", default: []].append(k) }
    for cls in misses.keys.sorted() where cls.hasSuffix("-arm") {
        var still: [String] = []
        for entry in misses[cls]! {
            let k = String(entry.split(separator: " ").first ?? "")
            if let twins = byBase["\(fileOfKey[k] ?? "")|\(baseKey(k))"], !twins.isEmpty {
                for t in twins { for u in keyToUSRs[t] ?? [] { usrToKeys[u, default: []].insert(k); keyToUSRs[k, default: []].insert(u) } }
                misses["union:conditional-twin", default: []].append(entry)
            } else { still.append(entry) }
        }
        misses[cls] = still.isEmpty ? nil : still
    }
    let oneUSRManyKeys = usrToKeys.filter { $0.value.count > 1 }
    let oneKeyManyUSRs = keyToUSRs.filter { $0.value.count > 1 }
    // Store `def`s of callable kinds no unit claims (declarations candor does not unit-ize).
    var unclaimed: [String: Int] = [:]
    for (f, os) in defs where typedFiles.contains(f) {
        for o in os where usrToKeys[o.usr] == nil { unclaimed["kind\(o.kind).sub\(o.sub)", default: 0] += 1 }
    }
    let summary: [String: Any] = [
        "units": units.count, "mappedKeys": keyToUSRs.count, "mappedUSRs": usrToKeys.count,
        "misses": misses.mapValues { $0.count }, "missSamples": misses.mapValues { Array($0.prefix(8)) },
        "oneUSRManyKeys": oneUSRManyKeys.count, "oneUSRManyKeysSamples": oneUSRManyKeys.prefix(12).map { "\($0.key) -> \($0.value.sorted())" },
        "oneKeyManyUSRs": oneKeyManyUSRs.count, "oneKeyManyUSRsSamples": oneKeyManyUSRs.prefix(12).map { "\($0.key) <- \($0.value.sorted())" },
        "storeDefsWithNoUnit": unclaimed,
    ]
    let d = try! JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys])
    writeOut(String(data: d, encoding: .utf8)! + "\n", opts["--out"])
    exit(0)
}

func realPathCLI(_ p: String) -> String { realPath(p) ?? p }

// MARK: - tier 0

/// A flat directory (its own .swift files, not recursive) or one file, planned as ONE module with no manifest and compiled
/// through the same driver-routed, per-file-unit compile as a planned module (DESIGN §4.1 "tier 0 in its working form").
func runTyperTier0CLI(paths: [String], opts: [String: String], toolchain tc: TyperToolchain, scratch: String) -> Never {
    let work = opts["--work"] ?? (scratch as NSString).appendingPathComponent("tier0")
    var lines: [String] = []
    var typed = 0
    for (i, p) in paths.enumerated() {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: p, isDirectory: &isDir) else { lines.append("\(p)\tMISSING"); continue }
        let root = realPathCLI(isDir.boolValue ? p : (p as NSString).deletingLastPathComponent)
        let files = isDir.boolValue
            ? ((try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []).filter { $0.hasSuffix(".swift") }.sorted().map { (root as NSString).appendingPathComponent($0) }
            : [realPathCLI(p)]
        guard !files.isEmpty else { lines.append("\(p)\tNO-SWIFT-FILES"); continue }
        let m = PlannedModule(name: "Tier0", target: "Tier0", package: "tier0", targetType: "regular", language: "swift", sources: files,
                              generatedSources: [], dependencies: [], swiftFlags: ["-D", "SWIFT_PACKAGE", "-D", "DEBUG"], languageMode: "5",
                              deploymentTarget: "13.0", includeDir: nil, moduleMap: nil, hasResources: false, droppedFlags: [], disclosures: [],
                              status: "planned", reason: nil)
        let plan = TyperPlan(root: root, typer: tc.compilerVersionText, target: tc.targetTriple, sdk: tc.sdk, planLevel: "tier0",
                             environmentAssumed: [:], configuration: ["debug", tc.os], packages: [], modules: [m], ignoredTreeSettings: [], disclosures: [])
        let w = (work as NSString).appendingPathComponent("\(i)")
        let c = TyperCompiler(plan: plan, toolchain: tc, store: (w as NSString).appendingPathComponent("store"), work: w, jobs: Int(opts["--jobs"] ?? "2") ?? 2)
        let r = c.compileAll().first!
        if r.status == "typed" { typed += 1 }
        lines.append("\(p)\t\(r.status)\terrors=\(r.errorCount)\tfiles=\(r.files)\t\(r.diagnostics.first ?? r.reason ?? "")")
        try? FileManager.default.removeItem(atPath: w)
    }
    lines.append("TIER0\ttyped=\(typed)\tof=\(paths.count)")
    writeOut(lines.joined(separator: "\n") + "\n", opts["--out"])
    exit(0)
}
