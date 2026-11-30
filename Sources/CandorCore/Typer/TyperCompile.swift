import Foundation

// THE DRIVER-ROUTED PER-MODULE COMPILE (DESIGN §2.1 step 5). For each planned Swift module, in dependency order:
//
//   1. ask the DRIVER for its frontend jobs (`swiftc … -driver-print-jobs`): the driver adds the toolchain's and the
//      SDK's own macro-plugin flags, which a bare `swift-frontend` lacks (it fails on `@Observable`);
//   2. VERIFY every job before running it: the executable is the toolchain's `swift-frontend`, and every loadable on
//      the line (`-plugin-path`, `-external-plugin-path`, `-in-process-plugin-server-path`, `-load-plugin-*`,
//      `-Xcc -fplugin`, `-load-pass-plugin`) resolves inside the toolchain or SDK (S-G). Any other refuses the module;
//   3. run exactly the verified lines. The emit-module job (with `-experimental-allow-module-with-compiler-errors`, so
//      dependents still type-check) writes `<mods>/<M>.swiftmodule`; each per-file job (`-emit-silgen`, see below) has ONE primary file and is
//      given its OWN `-index-unit-output-path`, so every file gets its own unit. The literal one-command form
//      (`swiftc -typecheck -index-store-path S a.swift b.swift`) keeps only the unit of the job that wrote last —
//      measured in both orders (DESIGN P1) — and `-output-file-map` does not reach `-typecheck` jobs (measured);
//   4. the IMPORT-PATH SELF-CHECK: every job writes a loaded-module trace; an import whose name is a module some read
//      manifest declares must have resolved to the module candor emitted. One that bound the SDK's same-named module
//      (or anything else) refuses the importing module — the silent "SDK shadowing" planner error (DESIGN §2.5).

public struct CompiledModule: Codable, Equatable, Sendable {
    public var name: String
    public var status: String               // typed | typed-with-errors | untyped:<cause>
    public var reason: String?
    public var files: Int
    public var errorCount: Int
    public var diagnostics: [String]        // first few error lines (human channel)
    public var seconds: Double
    public var selfCheck: String            // ok | failed: … | not-run
    /// Files with NO typed region in this run (S-F `untyped:typer-failed`): the module's one-job index pass crashed the
    /// frontend and the per-file fallback crashed on these too. Every other file of the module is typed.
    public var untypedFiles: [String] = []
    /// Every compiler error position of this module's own jobs (T1b: the oracle's quarantine, DESIGN §1.4 rule 5).
    public var errorLocations: [TyperErrorLocation] = []
}

public struct TyperErrorLocation: Codable, Equatable, Sendable {
    public var file: String, line: Int, col: Int, message: String
}

public struct TyperIndexResult: Codable, Sendable {
    public var store: String
    public var plan: TyperPlan
    public var modules: [CompiledModule]
    public init(store: String, plan: TyperPlan, modules: [CompiledModule]) { self.store = store; self.plan = plan; self.modules = modules }
}

/// POSIX-shell word splitting of the driver's `-driver-print-jobs` lines (it single-quotes and backslash-escapes).
public func shellSplit(_ line: String) -> [String] {
    var out: [String] = [], cur = "", inS = false, inD = false, esc = false, have = false
    for ch in line {
        if esc { cur.append(ch); esc = false; have = true; continue }
        if inS { if ch == "'" { inS = false } else { cur.append(ch) }; continue }
        if inD {
            if ch == "\"" { inD = false } else if ch == "\\" { esc = true } else { cur.append(ch) }
            continue
        }
        switch ch {
        case "'": inS = true; have = true
        case "\"": inD = true; have = true
        case "\\": esc = true
        case " ", "\t":
            if have || !cur.isEmpty { out.append(cur); cur = ""; have = false }
        default: cur.append(ch); have = true
        }
    }
    if have || !cur.isEmpty { out.append(cur) }
    return out
}

public enum JobVerification: Equatable { case ok, refused(String) }

/// S-G: every loadable on a line the engine runs resolves inside the toolchain or SDK.
public func verifyFrontendJob(_ argv: [String], toolchain: TyperToolchain) -> JobVerification {
    guard let exe = argv.first else { return .refused("empty job") }
    let roots = toolchain.loadableRoots
    func inRoots(_ p: String) -> Bool { p.hasPrefix("/") && roots.contains { isInside(p, $0) } }
    if !inRoots(exe) || !(exe.hasSuffix("/swift-frontend") || exe.hasSuffix("/swiftc") || exe.hasSuffix("/swift")) {
        return .refused("job executable \(exe) is not the toolchain's frontend")
    }
    let pathFlags: Set<String> = ["-plugin-path", "-in-process-plugin-server-path", "-load-plugin-library", "-load-pass-plugin",
                                  "-load-plugin"]
    var i = 1
    while i < argv.count {
        let a = argv[i]
        let next = i + 1 < argv.count ? argv[i + 1] : ""
        if pathFlags.contains(a) {
            if !inRoots(next) { return .refused("\(a) \(next) resolves outside the toolchain and SDK") }
            i += 2; continue
        }
        if a == "-external-plugin-path" || a == "-load-plugin-executable" || a == "-load-resolved-plugin" {
            // `<lib>#<server>[#<module>]`: every path part must be the toolchain's or SDK's.
            for part in next.split(separator: "#") where part.hasPrefix("/") && !inRoots(String(part)) {
                return .refused("\(a) \(next) resolves outside the toolchain and SDK")
            }
            i += 2; continue
        }
        if a.hasPrefix("-fplugin") || a.hasPrefix("-load-pass-plugin=") || (a == "-Xcc" && next.hasPrefix("-fplugin")) ||
            (a == "-Xllvm" && next.hasPrefix("-load")) || (a == "-Xcc" && next == "-load") {
            return .refused("job carries a loadable flag \(a) \(next)")
        }
        i += 1
    }
    return .ok
}

final class Collector: @unchecked Sendable {
    private let lock = NSLock()
    var results: [Int: ToolResult] = [:]
    var failures: [Int: String] = [:]
    func put(_ i: Int, _ r: ToolResult) { lock.lock(); results[i] = r; lock.unlock() }
    func fail(_ i: Int, _ s: String) { lock.lock(); failures[i] = s; lock.unlock() }
}

public final class TyperCompiler {
    let tc: TyperToolchain
    let plan: TyperPlan
    let store: String
    let work: String
    let jobs: Int
    public var forbiddenRoots: [String]

    public init(plan: TyperPlan, toolchain: TyperToolchain, store: String, work: String, jobs: Int) {
        self.plan = plan; self.tc = toolchain; self.store = store; self.work = work; self.jobs = max(1, jobs)
        self.forbiddenRoots = [plan.root]
    }

    var modsDir: String { (work as NSString).appendingPathComponent("mods") }

    /// Every module name a read manifest declares, plus product names referenced toward packages that were not
    /// compiled: an import of any of these must bind the module candor emitted.
    func planUniverse() -> Set<String> { Set(plan.modules.map { $0.name }) }

    func commonArgs(_ m: PlannedModule) -> [String] {
        var a: [String] = [tc.swiftc, "-module-name", m.name, "-Onone", "-enable-testing", "-g",
                           "-swift-version", m.languageMode == "4.2" ? "4.2" : m.languageMode,
                           "-package-name", c99name(m.package),
                           "-module-cache-path", (work as NSString).appendingPathComponent("module-cache")]
        if let sdk = tc.sdk { a += ["-sdk", sdk] }
        if tc.os == "macOS" { a += ["-target", "\(tc.targetTriple)\(m.deploymentTarget)"] }
        // The toolchain's swift-testing macro plugin lives in a subdirectory the driver does not search; `swift build`
        // adds it (measured, `swift build -v`). A TOOLCHAIN path candor constructs, never one from the plan.
        let testingPlugins = tc.toolchainRoot + "/usr/lib/swift/host/plugins/testing"
        if FileManager.default.fileExists(atPath: testingPlugins) { a += ["-plugin-path", testingPlugins] }
        if let pd = tc.platformDir {
            a += ["-F", pd + "/Developer/Library/Frameworks", "-I", pd + "/Developer/usr/lib"]
        }
        // SwiftPM compiles a target with a `main.swift` as an executable whatever factory declared it (dump-package
        // says `regular`, `swift build -v` passes no `-parse-as-library`: measured on PackageConfig's ExampleMain).
        if m.targetType == "test" || !m.sources.contains(where: { ($0 as NSString).lastPathComponent == "main.swift" }) {
            a.append("-parse-as-library")
        }
        // Clang and system-library modules this module reaches (transitively): their module maps and headers.
        var seen = Set<String>(), work = m.dependencies
        let byName = Dictionary(plan.modules.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        while let d = work.popLast() {
            guard seen.insert(d).inserted, let dm = byName[d] else { continue }
            // Only the modules this one DEPENDS ON (transitively) are visible to it: one directory per module, so an
            // undeclared module can never satisfy an `import` or a `canImport` by having been emitted earlier.
            if dm.language == "swift" { a += ["-I", "\(modsDir)/\(dm.name)"] }
            if let mm = dm.moduleMap { a += ["-Xcc", "-fmodule-map-file=\(mm)"] }
            if let inc = dm.includeDir { a += ["-Xcc", "-I\(inc)"] }
            work += dm.dependencies
        }
        a += ["-Xcc", "-DSWIFT_PACKAGE", "-Xcc", "-DDEBUG=1"]
        a += m.swiftFlags
        return a
    }

    func driverJobs(_ args: [String]) throws -> [[String]] {
        let r = try runToolchain(args + ["-driver-print-jobs"], cwd: work, forbiddenRoots: forbiddenRoots, timeout: 120)
        guard r.status == 0 else { throw ToolchainProcessError.launchFailed("swiftc -driver-print-jobs", r.stderr) }
        return r.stdout.split(separator: "\n").map { shellSplit(String($0)) }.filter { !$0.isEmpty }
    }

    func runJobs(_ jobsList: [[String]], timeout: TimeInterval) -> Collector {
        let col = Collector()
        let q = OperationQueue(); q.maxConcurrentOperationCount = jobs
        for (i, j) in jobsList.enumerated() {
            let wd = work, fr = forbiddenRoots
            q.addOperation {
                do { col.put(i, try runToolchain(j, cwd: wd, forbiddenRoots: fr, timeout: timeout, memoryLimitBytes: typerJobMemoryLimitBytes())) }
                catch { col.fail(i, "\(error)") }
            }
        }
        q.waitUntilAllOperationsAreFinished()
        return col
    }

    public func compileAll() -> [CompiledModule] {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: modsDir, withIntermediateDirectories: true)
        for m in plan.modules { try? fm.createDirectory(atPath: "\(modsDir)/\(m.name)", withIntermediateDirectories: true) }
        try? fm.createDirectory(atPath: store, withIntermediateDirectories: true)
        var out: [CompiledModule] = []
        var refused: [String: String] = [:]
        let universe = planUniverse()
        for m in plan.modules {
            guard m.status == "planned", m.language == "swift" else {
                if m.language == "clang" || m.language == "system" {
                    out.append(CompiledModule(name: m.name, status: m.status == "planned" ? "clang-module-map" : m.status,
                                              reason: m.reason, files: 0, errorCount: 0, diagnostics: [], seconds: 0, selfCheck: "not-run"))
                } else {
                    out.append(CompiledModule(name: m.name, status: m.status, reason: m.reason, files: m.sources.count,
                                              errorCount: 0, diagnostics: [], seconds: 0, selfCheck: "not-run"))
                }
                if m.status != "planned" { refused[m.name] = m.status }
                continue
            }
            if let bad = m.dependencies.first(where: { refused[$0] != nil }) {
                out.append(CompiledModule(name: m.name, status: refused[bad]!, reason: "depends on \(bad), which was refused",
                                          files: m.sources.count, errorCount: 0, diagnostics: [], seconds: 0, selfCheck: "not-run"))
                refused[m.name] = refused[bad]!
                continue
            }
            let t0 = Date()
            let files = m.sources + m.generatedSources
            var common = commonArgs(m)
            common += files
            var status = "typed", reason: String? = nil, errors = 0, diags: [String] = []
            var selfCheck = "ok"
            var untypedFiles: [String] = []
            var errLocs: [TyperErrorLocation] = []
            func noteErrors(_ stderr: String) {
                for e in parseCompilerErrorLocations(stderr) {
                    let loc = TyperErrorLocation(file: e.file, line: e.line, col: e.col, message: String(e.message.prefix(200)))
                    if !errLocs.contains(loc) { errLocs.append(loc) }
                }
            }
            do {
                // emit-module
                let emitArgs = Array(common.prefix(1)) + ["-emit-module", "-emit-module-path", "\(modsDir)/\(m.name)/\(m.name).swiftmodule",
                                                            "-Xfrontend", "-experimental-allow-module-with-compiler-errors"] + Array(common.dropFirst())
                var ejobs = try driverJobs(emitArgs)
                let traceDir = (work as NSString).appendingPathComponent("traces/\(m.name)")
                try? fm.removeItem(atPath: traceDir)
                try? fm.createDirectory(atPath: traceDir, withIntermediateDirectories: true)
                // The emit-module job loads every import of every file and, with allow-errors, writes its loaded-module
                // trace even when the module has errors (a failing `-typecheck` job writes none: measured).
                // One trace per job: the driver plans several emit-module jobs, and a shared path is written concurrently.
                var emitTraces: [String] = []
                for (i, j) in ejobs.enumerated() {
                    if case .refused(let why) = verifyFrontendJob(j, toolchain: tc) { throw TyperCompileRefusal(why) }
                    if j.contains("-emit-module") {
                        let tp = "\(traceDir)/emit-\(i).json"
                        emitTraces.append(tp); ejobs[i] += ["-emit-loaded-module-trace-path", tp]
                    }
                }
                let ecol = runJobs(ejobs, timeout: 900)
                for (_, r) in ecol.results.sorted(by: { $0.key < $1.key }) {
                    noteErrors(r.stderr)
                    errors += r.stderr.components(separatedBy: "error:").count - 1
                    diags += r.stderr.split(separator: "\n").filter { $0.contains("error:") }.prefix(5).map(String.init)
                    if r.timedOut { throw TyperCompileRefusal("typer-failed: emit-module timed out") }
                    if r.memoryExceeded { throw TyperCompileRefusal("typer-failed: emit-module passed the job memory limit") }
                }
                if !ecol.failures.isEmpty { throw TyperCompileRefusal("typer-failed: \(ecol.failures.values.first!)") }
                // typecheck + index, one unit per primary file
                // Index into a per-module STAGING store; only a module that passes the self-check is merged into the
                // final store, so a refused module leaves no typed answer behind.
                let staging = (work as NSString).appendingPathComponent("staging/\(m.name)")
                try? fm.removeItem(atPath: staging)
                // `-emit-silgen`, not `-typecheck`: the bodies the compiler SYNTHESISES (a raw-value enum's
                // `init?(rawValue:)`, derived conformances) are type-checked only when SILGen asks for them, and their
                // implicit references (`~=`, a derived member's callees) reach the index only then — measured: a raw-value
                // enum gives 13 occurrences under `-typecheck` and 15 under `-c` / `-emit-silgen`, and `swift build`
                // (which runs `-c`) records the 15. SILGen without LLVM keeps the cost below a codegen build.
                let tArgs = Array(common.prefix(1)) + ["-emit-silgen", "-index-store-path", staging, "-index-ignore-system-modules"] + Array(common.dropFirst())
                let djobs = try driverJobs(tArgs)
                for j in djobs { if case .refused(let why) = verifyFrontendJob(j, toolchain: tc) { throw TyperCompileRefusal(why) } }
                // ONE frontend job with EVERY file as a primary, each given its own `-o /dev/null` and its own
                // `-index-unit-output-path` (so each file still gets its own unit). Not the driver's one-job-per-file
                // shape: the index content of a file depends on which other files share its frontend job — measured,
                // an inherited conformance's implicit witness (`overrideOf` at a subclass declaration) is recorded
                // only when the file that converts the subclass to the protocol is in the same job. `swift build`'s
                // batch mode therefore makes its store depend on the batch partition (on the CPU count); all files in
                // one job is the maximal, partition-independent answer.
                let tjobs: [[String]]
                do {
                    let fileSet = Set(files)
                    guard let template = djobs.first(where: { $0.contains("-primary-file") }) else {
                        throw TyperCompileRefusal("typer-failed: the driver planned no per-file job")
                    }
                    var base: [String] = []
                    var k = 0
                    while k < template.count {
                        let a = template[k]
                        if a == "-primary-file" || a == "-o" { k += 2; continue }
                        if fileSet.contains(a) { k += 1; continue }
                        base.append(a); k += 1
                    }
                    if djobs.filter({ $0.contains("-primary-file") }).count != files.count {
                        throw TyperCompileRefusal("typer-failed: the driver planned \(djobs.count) job(s) for \(files.count) file(s)")
                    }
                    var job = base
                    // INSTRUMENT ONLY (SOUNDNESS R2082 control): `CANDOR_TYPER_PRIMARY_ORDER=reverse`, set by the operator,
                    // reverses the primary order inside the one job, to measure whether an implicit witness's recorded
                    // conformance follows request order. Unset, the order is the plan's (sorted).
                    let ordered = Env.operatorValue("CANDOR_TYPER_PRIMARY_ORDER") == "reverse" ? Array(files.reversed()) : files
                    for f in ordered { job += ["-primary-file", f] }
                    for _ in ordered { job += ["-o", "/dev/null"] }
                    // SHORT and unique: a unit's file name is derived from this path, and a long one fails to write
                    // ("writing index unit file: failed to create temporary file", measured on deep cache paths).
                    for f in ordered {
                        let i = files.firstIndex(of: f)!
                        job += ["-index-unit-output-path", "/candor-typer/\(c99name(m.package))/\(m.name)/\(i)-\((f as NSString).lastPathComponent).o"]
                    }
                    job += ["-emit-loaded-module-trace-path", "\(traceDir)/index.json"]
                    if case .refused(let why) = verifyFrontendJob(job, toolchain: tc) { throw TyperCompileRefusal(why) }
                    tjobs = [job]
                }
                let traces: [String] = emitTraces + ["\(traceDir)/index.json"]
                func crashed(_ r: ToolResult) -> Bool {
                    r.status > 1 || r.stderr.contains("Stack dump") || r.stderr.contains("PLEASE submit a bug report")
                }
                var tcol = runJobs(tjobs, timeout: 900)
                var fellBack = false
                if let bad = tcol.results.values.first(where: crashed) {
                    // The one-job pass crashed the frontend (measured: SwiftLintBuiltInRules, ~8.6k errors from an
                    // unavailable third-party macro, abort). Fall back to the driver's one-job-per-file shape so every
                    // file that does not itself crash is still typed; the ones that do are listed untyped below.
                    fellBack = true
                    diags.append("frontend crashed on the one-job pass (exit \(bad.status)); per-file fallback")
                    try? fm.removeItem(atPath: staging)
                    var pjobs: [[String]] = []
                    for (i, j0) in djobs.enumerated() where j0.contains("-primary-file") {
                        var j = j0
                        if let oi = j.firstIndex(of: "-o"), oi + 1 < j.count, j[oi + 1] == "-" { j[oi + 1] = "/dev/null" }
                        guard let pi = j.firstIndex(of: "-primary-file"), pi + 1 < j.count else { continue }
                        j += ["-index-unit-output-path", "/candor-typer/\(c99name(m.package))/\(m.name)/f\(i)-\((j[pi + 1] as NSString).lastPathComponent).o"]
                        pjobs.append(j)
                    }
                    tcol = runJobs(pjobs, timeout: 900)
                }
                var typeErrors = 0
                for (_, r) in tcol.results.sorted(by: { $0.key < $1.key }) {
                    if crashed(r) && !fellBack {
                        throw TyperCompileRefusal("typer-failed: the frontend crashed (exit \(r.status))")
                    }
                    if crashed(r), let sig = r.stderr.split(separator: "\n").first(where: {
                        $0.contains("Assertion") || $0.contains("UNREACHABLE") || $0.contains("Fatal") || $0.contains("fatal error") || $0.contains("Stack dump")
                    }) ?? r.stderr.split(separator: "\n").last {
                        if !diags.contains(where: { $0.hasPrefix("crash:") }) {
                            diags.insert("crash: \(sig.prefix(300))", at: 0)
                            try? r.stderr.write(toFile: (work as NSString).appendingPathComponent("crash-\(m.name).txt"), atomically: true, encoding: .utf8)
                        }
                    }
                    noteErrors(r.stderr)
                    let e = r.stderr.components(separatedBy: "error:").count - 1
                    typeErrors += e
                    if e > 0 { diags += r.stderr.split(separator: "\n").filter { $0.contains("error:") }.prefix(3).map(String.init) }
                    if r.timedOut { throw TyperCompileRefusal("typer-failed: a type-check job timed out") }
                    if r.memoryExceeded { throw TyperCompileRefusal("typer-failed: a type-check job passed the job memory limit") }
                }
                if !tcol.failures.isEmpty { throw TyperCompileRefusal("typer-failed: \(tcol.failures.values.first!)") }
                if tcol.results.values.contains(where: { $0.stderr.contains("writing index unit file") || $0.stderr.contains("writing index record") }) {
                    throw TyperCompileRefusal("typer-failed: the compiler could not write the index")
                }
                errors = max(errors, typeErrors)
                if errors > 0 { status = "typed-with-errors" }
                // the import-path self-check
                let expectedPrefix = (realPath(modsDir) ?? modsDir)
                let readable = emitTraces.filter { fm.contents(atPath: $0).flatMap { try? JSONSerialization.jsonObject(with: $0) } != nil }
                if readable.isEmpty { selfCheck = "failed: the module's loaded-module trace is missing or unreadable" }
                for tr in traces where selfCheck == "ok" {
                    guard let d = fm.contents(atPath: tr), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                          let infos = j["swiftmodulesDetailedInfo"] as? [[String: Any]] else {
                        // At least one emit-module trace is required (above); a per-file trace is absent exactly when that
                        // file has errors.
                        continue
                    }
                    for info in infos {
                        guard let n = info["name"] as? String, let p = info["path"] as? String, universe.contains(n) else { continue }
                        let rp = (realPath(p) ?? p)
                        if !(rp == "\(expectedPrefix)/\(n)/\(n).swiftmodule" || rp.hasPrefix("\(expectedPrefix)/\(n)/\(n).swiftmodule/")) {
                            selfCheck = "failed: `import \(n)` resolved to \(p), not the module candor planned"
                        }
                    }
                    if selfCheck != "ok" { break }
                }
                // Per-file coverage: every file must have its own unit referencing its own record. A total-count
                // check passes the vacuous one-unit form on a one-file module, so the check is per file (DESIGN P1).
                let uncovered = filesWithoutUnit(store: staging, files: files)
                if selfCheck != "ok" {
                    status = "untyped:module-refused"; reason = "import-path self-check \(selfCheck)"
                } else if !uncovered.isEmpty && (!fellBack || uncovered.count == files.count) {
                    status = "untyped:typer-failed"; reason = "per-file coverage: no index unit for \(uncovered.map { ($0 as NSString).lastPathComponent }.joined(separator: ", "))"
                } else {
                    // After a crash fallback, a file without a unit is disclosed as untyped, never read as indexed-empty.
                    untypedFiles = uncovered
                    if !uncovered.isEmpty { status = "typed-with-errors"; reason = "\(uncovered.count) file(s) crashed the frontend and are untyped" }
                    mergeStore(from: staging, into: store)
                }
            } catch let r as TyperCompileRefusal {
                status = r.why.hasPrefix("typer-failed") ? "untyped:typer-failed" : "untyped:module-refused"
                reason = r.why; selfCheck = "not-run"
            } catch {
                status = "untyped:typer-failed"; reason = "\(error)"; selfCheck = "not-run"
            }
            if status.hasPrefix("untyped") { refused[m.name] = status }
            out.append(CompiledModule(name: m.name, status: status, reason: reason, files: files.count, errorCount: errors,
                                      diagnostics: Array(diags.prefix(8)), seconds: Date().timeIntervalSince(t0), selfCheck: selfCheck,
                                      untypedFiles: untypedFiles, errorLocations: errLocs))
        }
        return out
    }
}

/// The files of `files` that no unit in `store` references as its primary record. A unit names its main file's record
/// as `<basename>-<hash>` beside the file's directory; both must appear in one unit.
public func filesWithoutUnit(store: String, files: [String]) -> [String] {
    let fm = FileManager.default
    let udir = (store as NSString).appendingPathComponent("v5/units")
    let units = ((try? fm.contentsOfDirectory(atPath: udir)) ?? []).compactMap { fm.contents(atPath: (udir as NSString).appendingPathComponent($0)) }
    // Basename only: a module's files have unique basenames (the compiler rejects a duplicate), and a unit may record
    // its main file relative to the job's working directory, so a directory test is not reliable.
    return files.filter { f in
        let base = Data(((f as NSString).lastPathComponent + "-").utf8)
        return !units.contains { u in u.range(of: base) != nil }
    }
}

/// Merge an index store directory into another: records are content-addressed and units are uniquely named per
/// primary file, so a file-level union is the store union.
func mergeStore(from src: String, into dst: String) {
    let fm = FileManager.default
    guard let en = fm.enumerator(atPath: src) else { return }
    while let rel = en.nextObject() as? String {
        let s = (src as NSString).appendingPathComponent(rel), d = (dst as NSString).appendingPathComponent(rel)
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: s, isDirectory: &isDir) else { continue }
        if isDir.boolValue { try? fm.createDirectory(atPath: d, withIntermediateDirectories: true); continue }
        if !fm.fileExists(atPath: d) { try? fm.copyItem(atPath: s, toPath: d) }
    }
}

struct TyperCompileRefusal: Error { let why: String; init(_ w: String) { why = w } }
