import Foundation

// THE ZERO-EXECUTION SwiftPM PLANNER (typer lane T1a; SPEC §2.3 ⟨0.45⟩ DRAFT S-A/S-F/S-G).
//
// From DATA only — the manifests (ManifestEvaluator), the root's Package.resolved (TyperPins), the sources on disk —
// it decides, per SwiftPM target, what SwiftPM would hand the compiler: the module name, the source set, the define
// set, features and language mode, deployment target, dependency order and search paths. It replicates the plan of
// the `swift build` it is measured against (Swift 6.4.2's swift-build backend, measured with `swift build -v`), and
// every place it cannot is a REFUSAL with an S-B cause, never an approximation:
//
//   build-description-unsupported  the manifest is outside the evaluator's subset, or chooses a path outside the package
//   dependency-unpinned            the lock pins no revision for a dependency a module imports
//   dependency-mismatched          a checkout on disk is at another revision than the pin
//   dependency-unfetchable         pinned, but no anonymous https fetch at the pin was possible
//   module-refused                 this module (or one it imports) cannot be typed here: a binary target, a plugin
//                                  target, a target directory SwiftPM would not find, …
//
// A refused module's status propagates to every module that depends on it: a file importing a module candor did not
// compile is typed against nothing, and the compiler would bind the import elsewhere or fail.

/// Kill switches for non-additive typer changes (operator-set only, through `Env`).
public enum CandorTyperKill {
    /// `CANDOR_TYPER_R2085_REFINE_OFF=1` restores T1a's "every condition taken as true" reachability.
    public static var r2085Refinement: Bool { Env.operatorValue("CANDOR_TYPER_R2085_REFINE_OFF") == "1" }
}

public struct PlannedModule: Codable, Equatable, Sendable {
    public var name: String                 // the c99 module name
    public var target: String
    public var package: String              // package identity
    public var targetType: String
    public var language: String             // swift | clang | system | binary | none
    public var sources: [String]            // absolute paths, sorted
    public var generatedSources: [String]   // files candor writes (the fixed resource accessor template), absolute
    public var dependencies: [String]       // direct module dependencies, by module name
    public var swiftFlags: [String]         // everything but the source files and the per-run paths
    public var languageMode: String
    public var deploymentTarget: String
    public var includeDir: String?          // clang: the public headers directory
    public var moduleMap: String?           // clang/system: the module map importers load
    public var hasResources: Bool
    public var droppedFlags: [String]
    public var disclosures: [String]
    public var status: String               // "planned" or "untyped:<cause>"
    public var reason: String?              // the human-channel detail of a refusal
    public init(name: String, target: String, package: String, targetType: String, language: String, sources: [String], generatedSources: [String], dependencies: [String], swiftFlags: [String], languageMode: String, deploymentTarget: String, includeDir: String?, moduleMap: String?, hasResources: Bool, droppedFlags: [String], disclosures: [String], status: String, reason: String?) {
        self.name = name; self.target = target; self.package = package; self.targetType = targetType; self.language = language; self.sources = sources; self.generatedSources = generatedSources; self.dependencies = dependencies; self.swiftFlags = swiftFlags; self.languageMode = languageMode; self.deploymentTarget = deploymentTarget; self.includeDir = includeDir; self.moduleMap = moduleMap; self.hasResources = hasResources; self.droppedFlags = droppedFlags; self.disclosures = disclosures; self.status = status; self.reason = reason
    }
}

public struct PlannedPackage: Codable, Equatable, Sendable {
    public var identity: String
    public var dir: String
    public var manifestFile: String?
    public var toolsVersion: String?
    public var origin: String               // root | pin | checkout | path
    public var revision: String?
    public var enabledTraits: [String]
    public var status: String
    public var reason: String?
    public var environmentReads: [String]
    /// SOUNDNESS R2091 — each environment probe that changes this package's evaluated targets, products, dependencies,
    /// settings or traits, as `KEY=value: what changed`. The plan is the EMPTY-environment arm (S-A); a non-empty list says
    /// the other arm would plan differently, and the plan's `disclosures` carries it.
    public var environmentArms: [String] = []
}

public struct TyperPlan: Codable, Equatable, Sendable {
    public var root: String
    public var typer: String
    public var target: String
    public var sdk: String?
    public var planLevel: String             // "evaluated"
    public var environmentAssumed: [String: String]   // S-A `environment`: what the plan was evaluated under
    public var configuration: [String]       // the build-system define set common to every module
    public var packages: [PlannedPackage]
    public var modules: [PlannedModule]      // in dependency order
    public var ignoredTreeSettings: [String]
    public var disclosures: [String]
    public init(root: String, typer: String, target: String, sdk: String?, planLevel: String, environmentAssumed: [String: String], configuration: [String], packages: [PlannedPackage], modules: [PlannedModule], ignoredTreeSettings: [String], disclosures: [String]) {
        self.root = root; self.typer = typer; self.target = target; self.sdk = sdk; self.planLevel = planLevel; self.environmentAssumed = environmentAssumed; self.configuration = configuration; self.packages = packages; self.modules = modules; self.ignoredTreeSettings = ignoredTreeSettings; self.disclosures = disclosures
    }
}

public struct TyperPlanOptions: Sendable {
    public var offline = false
    public var cacheDir: String
    public var includeTests = true
    public var generatedDir: String          // where the resource accessor template is written
    public var gitPath = "/usr/bin/git"
    public init(cacheDir: String, generatedDir: String) { self.cacheDir = cacheDir; self.generatedDir = generatedDir }
}

/// SwiftPM's c99name: every character outside [A-Za-z0-9_] becomes `_`, and a leading digit gets a `_` prefix.
public func c99name(_ s: String) -> String {
    var out = String(s.map { ($0.isASCII && ($0.isLetter || $0.isNumber)) || $0 == "_" ? $0 : "_" })
    if let f = out.first, f.isNumber { out = "_" + out }
    return out
}

let swiftExtensions: Set<String> = ["swift"]
let clangExtensions: Set<String> = ["c", "m", "mm", "cc", "cpp", "cxx", "c++", "s", "S"]
/// Files SwiftPM processes as resources with no declaration (FileRuleDescription's implicit "process" rules).
let implicitResourceExtensions: Set<String> = ["xib", "storyboard", "xcassets", "xcstrings", "xcdatamodel", "xcdatamodeld",
                                               "xcmappingmodel", "metal", "rkassets", "strings", "stringsdict", "lproj"]
/// Directory extensions SwiftPM treats as opaque (a bundle or documentation catalogue), never descended for sources.
let opaqueDirExtensions: Set<String> = ["xcassets", "xcdatamodeld", "xcdatamodel", "docc", "bundle", "lproj", "rkassets",
                                         "xcframework", "framework", "xcmappingmodel"]

/// realpath(3): every symlink resolved, nil when the path does not exist. (NSString's `resolvingSymlinksInPath` and
/// `standardizingPath` also strip a leading `/private` on Darwin, which makes prefix tests disagree.)
public func realPath(_ p: String) -> String? {
    guard let r = realpath(p, nil) else { return nil }
    defer { free(r) }
    return String(cString: r)
}

/// Inside `root`, with symlinks followed where the path exists and `..` handled lexically where it does not.
func isInside(_ path: String, _ root: String) -> Bool {
    guard let r = realPath(root) ?? Optional(root) else { return false }
    if let p = realPath(path) { return p == r || p.hasPrefix(r + "/") }
    // Not on disk: resolve its longest existing ancestor, then the rest lexically.
    var comps = (path as NSString).pathComponents
    var tail: [String] = []
    while !comps.isEmpty, realPath(NSString.path(withComponents: comps)) == nil { tail.insert(comps.removeLast(), at: 0) }
    guard var base = realPath(NSString.path(withComponents: comps)) else { return false }
    for c in tail {
        if c == "." || c.isEmpty { continue }
        if c == ".." { base = (base as NSString).deletingLastPathComponent } else { base = (base as NSString).appendingPathComponent(c) }
    }
    return base == r || base.hasPrefix(r + "/")
}

/// A manifest-relative path that stays inside the package lexically (no `..` climbing above the root, not absolute).
func lexicallyConfined(_ rel: String) -> Bool {
    if rel.hasPrefix("/") { return false }
    var depth = 0
    for c in rel.split(separator: "/") {
        if c == "." { continue }
        if c == ".." { depth -= 1; if depth < 0 { return false } } else { depth += 1 }
    }
    return true
}

/// The fixed `Bundle.module` accessor template SwiftPM synthesises for a target with resources (Darwin form).
func resourceAccessorSource(packageName: String, targetName: String) -> String {
    """
    import Foundation

    extension Foundation.Bundle {
        static let module: Bundle = {
            let mainPath = Bundle.main.bundleURL.appendingPathComponent("\(packageName)_\(targetName).bundle").path
            let buildPath = "/candor-typer/never-run/\(packageName)_\(targetName).bundle"
            let preferredBundle = Bundle(path: mainPath)
            guard let bundle = preferredBundle ?? Bundle(path: buildPath) else {
                fatalError("could not load resource bundle")
            }
            return bundle
        }()
    }

    """
}

/// The flag allowlist (DESIGN §2.3). Every `unsafeFlags` entry is admitted only if it is one of these; anything else
/// is DROPPED and disclosed (`plan: flag-dropped`). No admitted flag can name a loadable.
public func admitUnsafeFlags(_ flags: [String], confinedTo roots: [String]) -> (admitted: [String], dropped: [String]) {
    var admitted: [String] = [], dropped: [String] = []
    let harmlessFrontend: Set<String> = ["-require-explicit-sendable", "-warn-concurrency", "-enable-actor-data-race-checks",
                                         "-enable-bare-slash-regex", "-require-explicit-availability"]
    let plain: Set<String> = ["-warnings-as-errors", "-suppress-warnings", "-w", "-enable-bare-slash-regex",
                              "-enable-library-evolution", "-enable-testing", "-require-explicit-availability"]
    var i = 0
    _ = roots
    while i < flags.count {
        let f = flags[i]
        let next = i + 1 < flags.count ? flags[i + 1] : nil
        if f.hasPrefix("-D") && f.count > 2 { admitted.append(f); i += 1; continue }
        if f == "-D", let n = next { admitted += [f, n]; i += 2; continue }
        if (f == "-enable-upcoming-feature" || f == "-enable-experimental-feature" || f == "-swift-version"), let n = next,
           !n.hasPrefix("-") { admitted += [f, n]; i += 2; continue }
        if plain.contains(f) || f.hasPrefix("-strict-concurrency=") || f.hasPrefix("-Werror") || f.hasPrefix("-Wwarning")
            || f.hasPrefix("-require-explicit-availability=") { admitted.append(f); i += 1; continue }
        if f == "-Xfrontend", let n = next, harmlessFrontend.contains(n) || n.hasPrefix("-warn-long-") {
            admitted += [f, n]; i += 2; continue
        }
        // `-I`/`-F` are NOT admitted (Fable T1a review §A.7, measured in T1b; SOUNDNESS R2095): a `.swiftinterface` the tree
        // places under such a path carries its own `// swift-module-flags:` line, and the frontend honours a `-plugin-path`
        // there: a macro the interface merely DECLARES makes it load the plugin library from that directory — the seed's
        // library constructor RAN, through `-I` and through a `-F` framework, with no macro use anywhere. `verifyFrontendJob`
        // sees only the outer command line, so the compiler gets no SWIFT module search path the tree chose. (Clang include
        // paths and module maps for C and system-library targets remain tree-chosen: the Swift module loader does not search
        // them for `.swiftmodule`/`.swiftinterface`, and a header or module map is parsed as data with no load directive; the
        // clang `-fplugin`/`-load` forms are refused by `verifyFrontendJob`.) An import that needed a dropped path fails
        // loudly at the site (disclosed), never silently.
        // A dropped flag's operand goes with it when it is not itself a flag.
        if let n = next, !n.hasPrefix("-"), ["-Xfrontend", "-Xcc", "-Xllvm", "-Xlinker", "-I", "-F", "-Fsystem", "-Isystem", "-load-plugin-library",
                                             "-load-plugin-executable", "-plugin-path", "-external-plugin-path"].contains(f) {
            dropped.append("\(f) \(n)"); i += 2; continue
        }
        dropped.append(f); i += 1
    }
    return (admitted, dropped)
}

struct PkgNode {
    var identity: String
    var dir: String
    var model: EvaluatedPackage?
    var origin: String
    var revision: String?
    var failure: (cause: String, reason: String)?
    var traits: Set<String> = []
    var environmentArms: [String] = []
}

public final class TyperPlanner {
    let tc: TyperToolchain
    let opts: TyperPlanOptions
    let cfg: ManifestTargetConfig
    var pkgs: [String: PkgNode] = [:]
    var order: [String] = []
    var pins: [String: TyperPin] = [:]
    var disclosures: [String] = []
    let rootDir: String

    public init(root: String, toolchain: TyperToolchain, options: TyperPlanOptions) {
        self.rootDir = realPath(root) ?? root
        self.tc = toolchain; self.opts = options
        self.cfg = ManifestTargetConfig(os: toolchain.os, arch: toolchain.arch, compilerVersion: toolchain.compilerVersion,
                                        canImportModules: toolchain.canImportModules)
    }

    var platformName: String { tc.os.lowercased() }

    /// The build system's own define set, measured on Swift 6.4.2's `swift build -v` (debug).
    func baseDefines(hasResources: Bool) -> [String] {
        var d = ["SWIFT_PACKAGE", "DEBUG"]
        if !hasResources { d.append("SWIFT_MODULE_RESOURCE_BUNDLE_UNAVAILABLE") }
        #if os(macOS)
        d.append("Xcode")
        #endif
        return d
    }

    // MARK: packages

    func evaluate(_ dir: String) -> (EvaluatedPackage?, (String, String)?) {
        do {
            let m = try evaluatePackageManifest(packageDir: dir, config: cfg)
            if let why = confinementViolation(m, dir: dir) { return (nil, ("build-description-unsupported", why)) }
            return (m, nil)
        } catch let r as ManifestRefusal {
            return (nil, ("build-description-unsupported", "Package.swift outside the evaluator's subset: \(r)"))
        } catch {
            return (nil, ("build-description-unsupported", "\(error)"))
        }
    }

    /// SOUNDNESS R2091 — evaluate an environment-gated manifest BOTH ways. The plan is the empty-environment arm (S-A);
    /// here each key the manifest read is set, one at a time, to "1" and to each string literal the manifest compares
    /// against (`== "x"`, `!= "x"`, `case "x"`), and every probe whose evaluated package differs (targets, products,
    /// dependencies, settings, traits) is returned with what changed. Still data only: the probe values are candor's, the
    /// operator's environment is never consulted, and a probe that leaves the subset is reported as such.
    func environmentArms(dir: String, model m: EvaluatedPackage) -> [String] {
        let keys = Array(Set(m.environmentReads)).sorted().prefix(16)
        guard !keys.isEmpty else { return [] }
        var literals: [String] = []
        if let src = try? String(contentsOfFile: (dir as NSString).appendingPathComponent(m.manifestFile), encoding: .utf8) {
            for pat in [#"[!=]=\s*"([^"\\]{0,64})""#, #""([^"\\]{0,64})"\s*[!=]="#, #"case\s+"([^"\\]{0,64})""#] {
                guard let re = try? NSRegularExpression(pattern: pat) else { continue }
                for mm in re.matches(in: src, range: NSRange(src.startIndex..., in: src)) {
                    if let r = Range(mm.range(at: 1), in: src), !literals.contains(String(src[r])) { literals.append(String(src[r])) }
                }
            }
        }
        let values = Array((["1"] + literals.filter { $0 != "1" }).prefix(5))
        func fingerprint(_ p: EvaluatedPackage) -> [String: String] {
            var q = p; q.environmentReads = []
            let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
            var out: [String: String] = [:]
            for t in q.targets { out["target \(t.name)"] = String(data: (try? e.encode(t)) ?? Data(), encoding: .utf8) }
            for pr in q.products { out["product \(pr.name)"] = String(data: (try? e.encode(pr)) ?? Data(), encoding: .utf8) }
            for d in q.dependencies { out["dependency \(d.identity)"] = String(data: (try? e.encode(d)) ?? Data(), encoding: .utf8) }
            out["traits"] = String(data: (try? e.encode(q.traits)) ?? Data(), encoding: .utf8)
            out["defaultTraits"] = q.defaultTraits.joined(separator: ",")
            out["platforms"] = String(data: (try? e.encode(q.platforms)) ?? Data(), encoding: .utf8)
            out["languageModes"] = (q.swiftLanguageModes ?? []).joined(separator: ",")
            return out
        }
        let base = fingerprint(m)
        var arms: [String] = []
        for k in keys {
            for v in values {
                var c2 = cfg; c2.operatorEnv[k] = v
                do {
                    let p2 = try evaluatePackageManifest(packageDir: dir, config: c2)
                    let f2 = fingerprint(p2)
                    let added = f2.keys.filter { base[$0] == nil }.sorted(), removed = base.keys.filter { f2[$0] == nil }.sorted()
                    let changed = base.keys.filter { f2[$0] != nil && f2[$0] != base[$0] }.sorted()
                    if added.isEmpty && removed.isEmpty && changed.isEmpty { continue }
                    var what: [String] = []
                    if !added.isEmpty { what.append("adds " + added.joined(separator: ", ")) }
                    if !removed.isEmpty { what.append("drops " + removed.joined(separator: ", ")) }
                    if !changed.isEmpty { what.append("changes " + changed.joined(separator: ", ")) }
                    arms.append("\(k)=\(v): " + what.joined(separator: "; "))
                } catch let r as ManifestRefusal {
                    arms.append("\(k)=\(v): the manifest leaves the evaluator's subset in that arm (\(r.reason))")
                } catch {
                    arms.append("\(k)=\(v): \(error)")
                }
            }
        }
        return arms
    }

    /// S-G property 3: every path the manifest chooses stays inside the package, symlinks followed.
    func confinementViolation(_ m: EvaluatedPackage, dir: String) -> String? {
        for t in m.targets {
            var paths: [String] = []
            if let p = t.path { paths.append(p) }
            let tdir = (dir as NSString).appendingPathComponent(t.path ?? "Sources/\(t.name)")
            for x in t.exclude + (t.sources ?? []) { paths.append(((t.path ?? "Sources/\(t.name)") as NSString).appendingPathComponent(x)) }
            if let ph = t.publicHeadersPath { paths.append(((t.path ?? "Sources/\(t.name)") as NSString).appendingPathComponent(ph)) }
            for r in t.resources ?? [] { paths.append(((t.path ?? "Sources/\(t.name)") as NSString).appendingPathComponent(r.path)) }
            for s in t.settings where s.kind == "headerSearchPath" { paths.append(((t.path ?? "Sources/\(t.name)") as NSString).appendingPathComponent(s.values[0])) }
            _ = tdir
            for p in paths {
                if p.hasPrefix("/") { return "target \(t.name) names an absolute path \(p)" }
                if !lexicallyConfined(p) { return "target \(t.name) chooses a path outside the package: \(p)" }
                // Symlinks followed: the path must resolve inside too.
                if !isInside((dir as NSString).appendingPathComponent(p), dir) {
                    return "target \(t.name) path \(p) resolves (through a symlink) outside the package"
                }
            }
        }
        for d in m.dependencies where d.kind == .fileSystem {
            let full = (dir as NSString).appendingPathComponent(d.location)
            if !lexicallyConfined(d.location) || !isInside(full, dir) {
                return "the package dependency path \(d.location) lies outside the package"
            }
        }
        return nil
    }

    func loadGraph() {
        let (rm, rfail) = evaluate(rootDir)
        let rootId = swiftPMIdentity(rootDir)
        pkgs[rootId] = PkgNode(identity: rootId, dir: rootDir, model: rm, origin: "root", revision: nil,
                               failure: rfail.map { (cause: $0.0, reason: $0.1) })
        if let rm { pkgs[rootId]!.environmentArms = environmentArms(dir: rootDir, model: rm) }
        order = [rootId]
        guard let rm else { return }
        let resolvedPath = (rootDir as NSString).appendingPathComponent("Package.resolved")
        do { pins = try readPackageResolved(resolvedPath) } catch {
            disclosures.append("Package.resolved could not be read as data (\(error)); every dependency is unpinned")
        }
        let checkouts = (rootDir as NSString).appendingPathComponent(".build/checkouts")
        let coDir = FileManager.default.fileExists(atPath: checkouts) ? checkouts : nil
        var queue: [(EvPackageDependency, String)] = rm.dependencies.map { ($0, rootDir) }
        while !queue.isEmpty {
            let (dep, fromDir) = queue.removeFirst()
            if pkgs[dep.identity] != nil { continue }
            var node: PkgNode
            switch dep.kind {
            case .fileSystem:
                let d = realPath((fromDir as NSString).appendingPathComponent(dep.location)) ?? (fromDir as NSString).appendingPathComponent(dep.location)
                if !lexicallyConfined(dep.location) || !isInside(d, rootDir) {
                    node = PkgNode(identity: dep.identity, dir: d, model: nil, origin: "path", revision: nil,
                                   failure: ("build-description-unsupported", "the dependency path \(dep.location) lies outside the package"))
                } else {
                    node = PkgNode(identity: dep.identity, dir: d, model: nil, origin: "path", revision: nil, failure: nil)
                }
            case .sourceControl:
                switch obtainSource(pin: pins[dep.identity], location: dep.location, checkoutsDir: coDir, cacheDir: opts.cacheDir,
                                    offline: opts.offline, gitPath: opts.gitPath, scratch: opts.generatedDir, forbiddenRoots: [rootDir]) {
                case .success(let src):
                    node = PkgNode(identity: dep.identity, dir: src.dir, model: nil, origin: src.origin, revision: src.revision, failure: nil)
                case .failure(let f):
                    node = PkgNode(identity: dep.identity, dir: "", model: nil, origin: "none", revision: pins[dep.identity]?.revision,
                                   failure: (f.cause, "\(dep.location): \(f.detail)"))
                }
            }
            if node.failure == nil {
                let (m, fail) = evaluate(node.dir)
                node.model = m
                if let m { node.environmentArms = environmentArms(dir: node.dir, model: m) }
                if let fail { node.failure = (fail.0, fail.1) }
                if let m { queue += m.dependencies.map { ($0, node.dir) } }
            }
            pkgs[dep.identity] = node
            order.append(dep.identity)
        }
        computeTraits()
    }

    /// Enabled traits per package: the root's defaults; each dependency the union of what its dependents ask for
    /// (its defaults when they name none), with `?when=` entries gated on the dependent's own enabled traits.
    func computeTraits() {
        func expand(_ names: Set<String>, _ m: EvaluatedPackage) -> Set<String> {
            var out = Set<String>(), work = Array(names)
            while let n = work.popLast() {
                if n == "default" { work += m.defaultTraits; continue }
                if out.insert(n).inserted { work += m.traits.first { $0.name == n }?.enabledTraits ?? [] }
            }
            return out
        }
        guard let rootId = order.first, let rm = pkgs[rootId]?.model else { return }
        pkgs[rootId]!.traits = expand(["default"], rm)
        var changed = true, rounds = 0
        while changed && rounds < 64 {
            changed = false; rounds += 1
            for id in order {
                guard let n = pkgs[id], let m = n.model else { continue }
                for d in m.dependencies {
                    guard let dn = pkgs[d.identity], let dm = dn.model else { continue }
                    var want = Set<String>()
                    for t in d.traits ?? ["default"] {
                        if let r = t.range(of: "?when=") {
                            let conds = t[r.upperBound...].split(separator: ",").map(String.init)
                            if conds.contains(where: { n.traits.contains($0) }) { want.insert(String(t[..<r.lowerBound])) }
                        } else { want.insert(t) }
                    }
                    let next = dn.traits.union(expand(want, dm))
                    if next != dn.traits { pkgs[d.identity]!.traits = next; changed = true }
                }
            }
        }
    }

    // MARK: targets

    func conditionHolds(_ c: EvCondition?, traits: Set<String>) -> Bool {
        guard let c else { return true }
        if let ps = c.platforms, !ps.contains(platformName) { return false }
        if let cf = c.configuration, cf != "debug" { return false }
        if let ts = c.traits, !ts.contains(where: { traits.contains($0) }) { return false }
        return true
    }

    /// The TRAIT part of a condition only: SwiftPM's resolution keeps a platform-false edge (pins it, unifies its trait
    /// requests) and prunes only a disabled trait edge. Used for R2085 reachability, never for what a module compiles.
    func traitConditionHolds(_ c: EvCondition?, traits: Set<String>) -> Bool {
        guard let ts = c?.traits else { return true }
        return ts.contains(where: { traits.contains($0) })
    }

    func targetDir(_ t: EvTarget, pkgDir: String) -> String? {
        let fm = FileManager.default
        if let p = t.path { return (pkgDir as NSString).appendingPathComponent(p) }
        let roots: [String]
        switch t.type {
        case "test": roots = ["Tests", "Sources", "Source", "src", "srcs"]
        case "plugin": roots = ["Plugins"]
        default: roots = ["Sources", "Source", "src", "srcs"]
        }
        for r in roots {
            let d = (pkgDir as NSString).appendingPathComponent("\(r)/\(t.name)")
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: d, isDirectory: &isDir), isDir.boolValue { return d }
        }
        return nil
    }

    /// SwiftPM's source discovery: everything under the target directory (or the `sources:` subset), recursively,
    /// minus `exclude`, hidden entries and opaque bundle directories.
    func discover(_ t: EvTarget, dir: String) -> (swift: [String], clang: [String], resources: [String]) {
        let fm = FileManager.default
        let excl = Set(t.exclude.map { ((dir as NSString).appendingPathComponent($0) as NSString).standardizingPath })
        var swift: [String] = [], clang: [String] = [], res: [String] = []
        func walk(_ p: String, explicitResource: Bool) {
            let sp = (p as NSString).standardizingPath
            if excl.contains(sp) { return }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: sp, isDirectory: &isDir) else { return }
            let ext = (sp as NSString).pathExtension
            if isDir.boolValue {
                if opaqueDirExtensions.contains(ext) { if implicitResourceExtensions.contains(ext) { res.append(sp) }; return }
                for n in ((try? fm.contentsOfDirectory(atPath: sp)) ?? []).sorted() where !n.hasPrefix(".") {
                    walk((sp as NSString).appendingPathComponent(n), explicitResource: explicitResource)
                }
                return
            }
            if swiftExtensions.contains(ext) { swift.append(sp) }
            else if clangExtensions.contains(ext) { clang.append(sp) }
            else if implicitResourceExtensions.contains(ext) { res.append(sp) }
        }
        let declaredRes = Set((t.resources ?? []).map { ((dir as NSString).appendingPathComponent($0.path) as NSString).standardizingPath })
        if let srcs = t.sources {
            for s in srcs { walk((dir as NSString).appendingPathComponent(s), explicitResource: false) }
        } else {
            walk(dir, explicitResource: false)
        }
        // A declared resource is never a source.
        swift.removeAll { p in declaredRes.contains { p == $0 || p.hasPrefix($0 + "/") } }
        clang.removeAll { p in declaredRes.contains { p == $0 || p.hasPrefix($0 + "/") } }
        res += declaredRes
        return (swift.sorted(), clang.sorted(), Array(Set(res)).sorted())
    }

    func languageMode(_ t: EvTarget, _ m: EvaluatedPackage) -> String {
        if let s = t.settings.last(where: { $0.tool == "swift" && $0.kind == "swiftLanguageMode" && conditionHolds($0.condition, traits: []) }) {
            return s.values[0]
        }
        let tv = m.toolsVersion.split(separator: ".").compactMap { Int($0) }
        if let modes = m.swiftLanguageModes, !modes.isEmpty {
            // The newest declared mode the compiler supports.
            let supported = ["4", "4.2", "5", "6"]
            if let best = modes.filter({ supported.contains($0) }).max(by: { compareVersions($0.split(separator: ".").compactMap { Int($0) }, $1.split(separator: ".").compactMap { Int($0) }) < 0 }) {
                return best
            }
        }
        if compareVersions(tv, [6, 0, 0]) >= 0 { return "6" }
        if compareVersions(tv, [5, 0, 0]) >= 0 { return "5" }
        if compareVersions(tv, [4, 2, 0]) >= 0 { return "4.2" }
        return "4"
    }

    func deploymentTarget(_ m: EvaluatedPackage) -> String {
        var minimum = "12.0"
        if let sdk = tc.sdk, let d = FileManager.default.contents(atPath: sdk + "/SDKSettings.json"),
           let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let st = (j["SupportedTargets"] as? [String: Any])?["macosx"] as? [String: Any],
           let mn = st["MinimumDeploymentTarget"] as? String { minimum = mn }
        guard tc.os == "macOS" else { return "" }
        let declared = m.platforms.first { $0.name == "macos" }?.version ?? "0.0"
        let a = declared.split(separator: ".").compactMap { Int($0) }, b = minimum.split(separator: ".").compactMap { Int($0) }
        let v = compareVersions(a, b) >= 0 ? declared : minimum
        var parts = v.split(separator: ".").map(String.init)
        while parts.count < 2 { parts.append("0") }
        return parts.prefix(2).joined(separator: ".")
    }

    // MARK: the plan

    public func plan() -> TyperPlan {
        loadGraph()
        var modules: [String: PlannedModule] = [:]
        var targetKeys: [String: (pkg: String, target: EvTarget)] = [:]   // module name -> where
        var moduleOrder: [String] = []
        var treeSettings: [String] = []
        for f in [".swift-version", ".xcode-version"] {
            let p = (rootDir as NSString).appendingPathComponent(f)
            if let t = try? String(contentsOfFile: p, encoding: .utf8) {
                treeSettings.append("\(f) names \(t.trimmingCharacters(in: .whitespacesAndNewlines)); IGNORED: the toolchain is the operator's (\(tc.compilerVersionText))")
            }
        }
        // Which targets are wanted: every target of the root (tests included when asked), and the closure through
        // products of dependencies.
        guard let rootId = order.first else { fatalError("no root") }
        var wanted: [(String, String)] = []   // (package identity, target name)
        if let rm = pkgs[rootId]!.model {
            for t in rm.targets where opts.includeTests || t.type != "test" { wanted.append((rootId, t.name)) }
        }
        // Packages the wanted targets can reach through product dependencies: an UNREAD one among them may enable traits;
        // one nothing reaches (a declared dependency no used product needs, which SwiftPM does not even pin) cannot.
        //
        // R2085 refinement (T1b): an edge is followed only when its TRAIT condition holds under the trait sets computed
        // from the packages candor DID read (`computeTraits`, the least fixpoint without any unread package's requests).
        // Only the trait part prunes, because only a disabled TRAIT edge is pruned by SwiftPM's resolution: measured
        // (Fable T1b review §B, Swift 6.4.2), SwiftPM pins and unifies traits across a `.when(platforms:)`-false edge,
        // so a platform condition is taken as holding here (SOUNDNESS R2099). Trait conditions are positive-only, so
        // reachability is monotone in the trait assignment: an unread package can raise a trait only once it is in the
        // graph, and it enters only through an edge whose trait condition holds on traits the read packages derive. If no
        // unread package is reachable under that fixpoint, none can change the traits; if one is, every trait-declaring
        // package stays refused as before. This is sound for unread packages, not exact for read ones: `computeTraits`
        // applies requests from every READ package, including one SwiftPM would prune behind a disabled trait edge (an
        // over-approximation of the enabled set, the other sign; near zero reach because SwiftPM does not pin a pruned
        // package). (Measured: vapor reaches its unpinned Yams only through swift-configuration's
        // `.when(traits: ["YAML"])`, which no read package enables.)
        var reachableUnread: [String] = []
        do {
            var seenPkgs = Set<String>([rootId]), work: [(String, String)] = wanted, seenT = Set<String>()
            while let (pid, tn) = work.popLast() {
                guard seenT.insert("\(pid)/\(tn)").inserted, let pm = pkgs[pid]?.model, let t = pm.targets.first(where: { $0.name == tn }) else { continue }
                let ptraits = pkgs[pid]?.traits ?? []
                for d in t.dependencies where traitConditionHolds(d.condition, traits: ptraits) || CandorTyperKill.r2085Refinement {
                    switch d.kind {
                    case .target: work.append((pid, d.name))
                    case .byName, .product:
                        if d.kind == .byName, pm.targets.contains(where: { $0.name == d.name }) { work.append((pid, d.name)); continue }
                        let qid = d.kind == .product ? depPackageId(d.package ?? d.name, from: pid) : productTargets(d.name, in: nil)?.0
                        guard let q = qid else { continue }
                        if seenPkgs.insert(q).inserted, pkgs[q]?.failure != nil { reachableUnread.append(q) }
                        if let (_, ts) = productTargets(d.name, in: q) { work += ts.map { (q, $0) } }
                    }
                }
            }
        }
        var planned: [String: String] = [:]   // "pkg/target" -> module name
        var visiting: Set<String> = []

        func productTargets(_ name: String, in pkgId: String?) -> (String, [String])? {
            for id in order where pkgId == nil || id == pkgId {
                if let m = pkgs[id]?.model, let p = m.products.first(where: { $0.name == name }) { return (id, p.targets) }
            }
            return nil
        }
        func depPackageId(_ name: String, from pkgId: String) -> String? {
            guard let m = pkgs[pkgId]?.model else { return nil }
            let lower = name.lowercased()
            if let d = m.dependencies.first(where: { $0.identity == lower || $0.nameForTargetDependencyResolutionOnly == name }) { return d.identity }
            // A package referenced by its manifest `name:` (SwiftPM's legacy spelling).
            for d in m.dependencies { if pkgs[d.identity]?.model?.name == name { return d.identity } }
            return nil
        }

        @discardableResult
        func visit(_ pkgId: String, _ tname: String) -> String {
            let key = "\(pkgId)/\(tname)"
            if let m = planned[key] { return m }
            let node = pkgs[pkgId]!
            let modName = c99name(tname)
            var mod = PlannedModule(name: modName, target: tname, package: pkgId, targetType: "unknown", language: "none",
                                    sources: [], generatedSources: [], dependencies: [], swiftFlags: [], languageMode: "",
                                    deploymentTarget: "", includeDir: nil, moduleMap: nil, hasResources: false,
                                    droppedFlags: [], disclosures: [], status: "planned", reason: nil)
            func finish(_ m: PlannedModule) -> String {
                if modules[m.name] != nil && planned[key] == nil && modules[m.name]!.package != m.package {
                    var c = m; c.status = "untyped:module-refused"; c.reason = "two packages define module \(m.name)"
                    modules[m.name] = c
                } else { modules[m.name] = m }
                planned[key] = m.name
                if !moduleOrder.contains(m.name) { moduleOrder.append(m.name) }
                return m.name
            }
            if let f = node.failure {
                mod.status = "untyped:\(f.cause)"; mod.reason = f.reason
                return finish(mod)
            }
            // A package that declares traits has an UNKNOWABLE enabled set when some package in the graph could not be
            // read: that package may enable this one's traits (measured on vapor: an unread dependency's trait request
            // turns on `UnstableContainersPreview` in swift-collections, and every `#if` over it flips at exit 0).
            // (The root's set is known: nothing depends on the root, so only its defaults or the operator enable traits.)
            if pkgId != order.first, let pm = node.model, !pm.traits.filter({ $0.name != "default" }).isEmpty,
               let unread = reachableUnread.first(where: { $0 != pkgId }) {
                mod.status = "untyped:build-description-unsupported"
                mod.reason = "the enabled traits of \(pkgId) are unknown: package \(unread) could not be read, and a dependent may enable them"
                return finish(mod)
            }
            guard let pm = node.model, let t = pm.targets.first(where: { $0.name == tname }) else {
                mod.status = "untyped:module-refused"; mod.reason = "package \(pkgId) declares no target \(tname)"
                return finish(mod)
            }
            if visiting.contains(key) { mod.status = "untyped:module-refused"; mod.reason = "target dependency cycle"; return finish(mod) }
            visiting.insert(key); defer { visiting.remove(key) }
            mod.targetType = t.type
            targetKeys[modName] = (pkgId, t)
            // Dependencies first (dependency order).
            var depStatus: (String, String)?
            for d in t.dependencies where conditionHolds(d.condition, traits: node.traits) {
                var depMods: [String] = []
                switch d.kind {
                case .target:
                    depMods.append(visit(pkgId, d.name))
                case .byName:
                    if pm.targets.contains(where: { $0.name == d.name }) { depMods.append(visit(pkgId, d.name)) }
                    else if let (pid, ts) = productTargets(d.name, in: nil), pid != pkgId { depMods += ts.map { visit(pid, $0) } }
                    else {
                        depStatus = depStatus ?? ("module-refused", "dependency \(d.name) names no target or product SwiftPM would find")
                    }
                case .product:
                    let pkgName = d.package ?? d.name
                    if let pid = depPackageId(pkgName, from: pkgId) {
                        if let f = pkgs[pid]?.failure {
                            depStatus = depStatus ?? (f.cause, "it imports product \(d.name) of \(pid), which was not compiled: \(f.reason)")
                        } else if let (_, ts) = productTargets(d.name, in: pid) {
                            depMods += ts.map { visit(pid, $0) }
                        } else {
                            depStatus = depStatus ?? ("module-refused", "package \(pid) has no product \(d.name)")
                        }
                    } else {
                        depStatus = depStatus ?? ("module-refused", "product \(d.name) names a package \(pkgName) the manifest does not depend on")
                    }
                }
                for dm in depMods {
                    if !mod.dependencies.contains(dm) { mod.dependencies.append(dm) }
                    if let s = modules[dm], s.status != "planned", depStatus == nil {
                        let cause = String(s.status.dropFirst("untyped:".count))
                        depStatus = (cause, "it depends on module \(dm), which is not typed: \(s.reason ?? s.status)")
                    }
                }
            }
            // The target itself.
            switch t.type {
            case "plugin":
                mod.status = "untyped:module-refused"; mod.reason = "a package plugin is build tooling; it is not typed (and never run)"
                return finish(mod)
            case "binary":
                mod.language = "binary"
                mod.status = "untyped:module-refused"; mod.reason = "a binary target has no source to type; importers are refused (DESIGN §1.4 rule 1: bodiless)"
                return finish(mod)
            default: break
            }
            guard let dir = targetDir(t, pkgDir: node.dir) else {
                mod.status = "untyped:module-refused"; mod.reason = "target \(tname): no source directory SwiftPM would find"
                return finish(mod)
            }
            if !isInside(dir, node.dir) {
                mod.status = "untyped:build-description-unsupported"; mod.reason = "the target directory resolves outside the package"
                return finish(mod)
            }
            mod.deploymentTarget = deploymentTarget(pm)
            if t.type == "system" {
                mod.language = "system"
                let mm = (dir as NSString).appendingPathComponent("module.modulemap")
                if FileManager.default.fileExists(atPath: mm) { mod.moduleMap = mm } else {
                    mod.status = "untyped:module-refused"; mod.reason = "system library target without module.modulemap"
                }
                if t.pkgConfig != nil { mod.disclosures.append("pkg-config \(t.pkgConfig!) not consulted (it would run a host tool); header search paths it adds are absent") }
                return finish(mod)
            }
            let found = discover(t, dir: dir)
            mod.hasResources = !found.resources.isEmpty
            if !found.swift.isEmpty && !found.clang.isEmpty {
                mod.disclosures.append("mixed-language target: the \(found.clang.count) C-family file(s) are not compiled")
            }
            if let ps = t.plugins, !ps.isEmpty {
                mod.disclosures.append("build-tool plugin(s) \(ps.map { $0.name }.joined(separator: ", ")) are never run; their generated sources are absent and their uses are disclosed at each site")
            }
            if found.swift.isEmpty {
                guard !found.clang.isEmpty else {
                    mod.status = "untyped:module-refused"; mod.reason = "target \(tname) has no sources"
                    return finish(mod)
                }
                mod.language = "clang"
                let inc = (dir as NSString).appendingPathComponent(t.publicHeadersPath ?? "include")
                mod.includeDir = inc
                mod.moduleMap = clangModuleMap(module: modName, includeDir: inc)
                if mod.moduleMap == nil { mod.disclosures.append("no public headers: importers see an empty module") }
                if let ds = depStatus { mod.status = "untyped:\(ds.0)"; mod.reason = ds.1 }
                return finish(mod)
            }
            mod.language = "swift"
            mod.sources = found.swift
            if mod.hasResources {
                let gdir = (opts.generatedDir as NSString).appendingPathComponent("\(pkgId)/\(modName)")
                try? FileManager.default.createDirectory(atPath: gdir, withIntermediateDirectories: true)
                let acc = (gdir as NSString).appendingPathComponent("resource_bundle_accessor.swift")
                try? resourceAccessorSource(packageName: pm.name, targetName: tname).write(toFile: acc, atomically: true, encoding: .utf8)
                mod.generatedSources = [acc]
            }
            mod.languageMode = languageMode(t, pm)
            var flags: [String] = []
            for d in baseDefines(hasResources: mod.hasResources) { flags += ["-D", d] }
            for tr in node.traits.sorted() { flags += ["-D", tr] }
            for s in t.settings where s.tool == "swift" && conditionHolds(s.condition, traits: node.traits) {
                switch s.kind {
                case "define": flags += ["-D", s.values[0]]
                case "enableUpcomingFeature": flags += ["-enable-upcoming-feature", s.values[0]]
                case "enableExperimentalFeature": flags += ["-enable-experimental-feature", s.values[0]]
                case "interoperabilityMode": if s.values[0] == "Cxx" { flags.append("-cxx-interoperability-mode=default") }
                case "unsafeFlags":
                    let (ok, drop) = admitUnsafeFlags(s.values, confinedTo: [node.dir])
                    flags += ok; mod.droppedFlags += drop
                case "swiftLanguageMode", "treatAllWarnings", "treatWarning", "strictMemorySafety":
                    if s.kind == "strictMemorySafety" { flags.append("-strict-memory-safety") }
                default:
                    mod.disclosures.append("swift setting .\(s.kind) is not passed")
                }
            }
            // The swift-build backend adds this experimental feature to every Swift target (measured, `swift build -v`).
            flags += ["-enable-experimental-feature", "DebugDescriptionMacro"]
            mod.swiftFlags = flags
            if !mod.droppedFlags.isEmpty { mod.disclosures.append("plan: flag-dropped \(mod.droppedFlags.joined(separator: " "))") }
            if let ds = depStatus { mod.status = "untyped:\(ds.0)"; mod.reason = ds.1 }
            return finish(mod)
        }
        for (p, t) in wanted { visit(p, t) }
        for id in order {
            for arm in pkgs[id]?.environmentArms ?? [] {
                disclosures.append("environment-gated manifest (\(id)): the plan is the empty-environment arm; with \(arm)")
            }
        }
        let packages = order.map { id -> PlannedPackage in
            let n = pkgs[id]!
            return PlannedPackage(identity: id, dir: n.dir, manifestFile: n.model?.manifestFile, toolsVersion: n.model?.toolsVersion,
                                  origin: n.origin, revision: n.revision, enabledTraits: n.traits.sorted(),
                                  status: n.failure.map { "untyped:\($0.cause)" } ?? "planned", reason: n.failure?.reason,
                                  environmentReads: n.model?.environmentReads ?? [], environmentArms: n.environmentArms)
        }
        return TyperPlan(root: rootDir, typer: tc.compilerVersionText, target: "\(tc.targetTriple) \(tc.sdkName ?? "")",
                         sdk: tc.sdk, planLevel: "evaluated", environmentAssumed: cfg.operatorEnv,
                         configuration: ["debug", tc.os], packages: packages,
                         modules: moduleOrder.compactMap { modules[$0] }, ignoredTreeSettings: treeSettings, disclosures: disclosures)
    }

    /// SwiftPM's module-map rules for a C target: a `module.modulemap` in the include dir is used as is; otherwise an
    /// umbrella header `include/<Module>.h` or `include/<Module>/<Module>.h`, else an umbrella directory.
    func clangModuleMap(module: String, includeDir: String) -> String? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: includeDir, isDirectory: &isDir), isDir.boolValue else { return nil }
        let given = (includeDir as NSString).appendingPathComponent("module.modulemap")
        if fm.fileExists(atPath: given) { return given }
        let gdir = (opts.generatedDir as NSString).appendingPathComponent("modulemaps/\(module)")
        try? fm.createDirectory(atPath: gdir, withIntermediateDirectories: true)
        let out = (gdir as NSString).appendingPathComponent("module.modulemap")
        let h1 = (includeDir as NSString).appendingPathComponent("\(module).h")
        let h2 = (includeDir as NSString).appendingPathComponent("\(module)/\(module).h")
        let text: String
        if fm.fileExists(atPath: h1) { text = "module \(module) {\n    umbrella header \"\(h1)\"\n    export *\n}\n" }
        else if fm.fileExists(atPath: h2) { text = "module \(module) {\n    umbrella header \"\(h2)\"\n    export *\n}\n" }
        else { text = "module \(module) {\n    umbrella \"\(includeDir)\"\n    export *\n}\n" }
        try? text.write(toFile: out, atomically: true, encoding: .utf8)
        return out
    }
}
