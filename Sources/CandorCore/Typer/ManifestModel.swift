import Foundation

// The evaluated manifest as DATA: ManifestEvaluator's PackageDescription values turned into a typed model, with every
// argument label checked against the API's own parameter list. A label this file does not know refuses (S-G property
// 4): a new PackageDescription parameter that could change the plan must not be read as absent.

public struct EvCondition: Codable, Equatable, Sendable {
    public var platforms: [String]?     // lowercased PackageDescription platform names
    public var configuration: String?   // "debug" | "release"
    public var traits: [String]?
    public init(platforms: [String]? = nil, configuration: String? = nil, traits: [String]? = nil) {
        self.platforms = platforms; self.configuration = configuration; self.traits = traits
    }
}

public struct EvTargetDependency: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case byName, target, product }
    public var kind: Kind
    public var name: String
    public var package: String?
    public var condition: EvCondition?
}

public struct EvSetting: Codable, Equatable, Sendable {
    public var tool: String              // swift | c | cxx | linker
    public var kind: String              // define | unsafeFlags | enableUpcomingFeature | … | headerSearchPath | linkedLibrary
    public var values: [String]
    public var condition: EvCondition?
}

public struct EvResource: Codable, Equatable, Sendable {
    public var rule: String              // process | copy | embedInCode
    public var path: String
    public var localization: String?
}

public struct EvPluginUsage: Codable, Equatable, Sendable {
    public var name: String
    public var package: String?
}

public struct EvTarget: Codable, Equatable, Sendable {
    public var name: String
    public var type: String              // regular | executable | test | plugin | macro | system | binary
    public var dependencies: [EvTargetDependency]
    public var path: String?
    public var exclude: [String]
    public var sources: [String]?
    public var resources: [EvResource]?
    public var publicHeadersPath: String?
    public var settings: [EvSetting]
    public var plugins: [EvPluginUsage]?
    public var packageAccess: Bool
    public var url: String?
    public var checksum: String?
    public var pkgConfig: String?
}

public struct EvProduct: Codable, Equatable, Sendable {
    public var name: String
    public var type: String              // library-automatic | library-static | library-dynamic | executable | plugin
    public var targets: [String]
}

public struct EvPackageDependency: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case sourceControl, fileSystem }
    public var kind: Kind
    /// SwiftPM's identity: the last path component of the location, lowercased, without `.git`.
    public var identity: String
    public var location: String
    public var requirement: String?      // human form, recorded only
    public var nameForTargetDependencyResolutionOnly: String?
    public var traits: [String]?
}

public struct EvPlatform: Codable, Equatable, Sendable {
    public var name: String
    public var version: String
}

public struct EvTrait: Codable, Equatable, Sendable {
    public var name: String
    public var enabledTraits: [String]
}

public struct EvaluatedPackage: Codable, Equatable, Sendable {
    public var name: String
    public var toolsVersion: String
    public var manifestFile: String
    public var platforms: [EvPlatform]
    public var products: [EvProduct]
    public var dependencies: [EvPackageDependency]
    public var targets: [EvTarget]
    public var swiftLanguageModes: [String]?
    public var traits: [EvTrait]
    public var defaultTraits: [String]
    public var cLanguageStandard: String?
    public var cxxLanguageStandard: String?
    public var environmentReads: [String]
}

public func swiftPMIdentity(_ location: String) -> String {
    var s = location
    while s.hasSuffix("/") { s.removeLast() }
    var last = (s as NSString).lastPathComponent
    if last.hasSuffix(".git") { last.removeLast(4) }
    return last.lowercased()
}

struct ModelBuilder {
    func str(_ v: MValue?, _ what: String) throws -> String {
        guard case .str(let s)? = v else { throw ManifestRefusal("\(what): expected a string, got \(v?.typeName ?? "nothing")") }
        return s
    }
    func optStr(_ v: MValue?, _ what: String) throws -> String? {
        guard let v else { return nil }
        if case .none = v { return nil }
        return try str(v, what)
    }
    func arr(_ v: MValue?, _ what: String) throws -> [MValue] {
        guard let v else { return [] }
        switch v {
        case .none: return []
        case .arr(let a): return a
        default: throw ManifestRefusal("\(what): expected an array, got \(v.typeName)")
        }
    }
    func optArr(_ v: MValue?, _ what: String) throws -> [MValue]? {
        guard let v else { return nil }
        if case .none = v { return nil }
        return try arr(v, what)
    }
    func strs(_ v: MValue?, _ what: String) throws -> [String] { try arr(v, what).map { try str($0, what) } }
    func obj(_ v: MValue, _ what: String) throws -> PDObject {
        guard case .obj(let o) = v else { throw ManifestRefusal("\(what): expected a PackageDescription value, got \(v.typeName)") }
        return o
    }
    func checkLabels(_ o: PDObject, _ allowed: Set<String>, positional: Int = 0, _ what: String) throws {
        var pos = 0
        for a in o.args {
            if let l = a.label {
                if !allowed.contains(l) { throw ManifestRefusal("\(what) parameter `\(l):` is not modelled") }
            } else {
                pos += 1
                if pos > positional { throw ManifestRefusal("\(what): unexpected positional argument") }
            }
        }
        for k in o.fields.keys where !allowed.contains(k) && k != "type" {
            throw ManifestRefusal("\(what) property `\(k)` is not modelled")
        }
    }
    /// Field (mutated) wins over argument.
    func field(_ o: PDObject, _ name: String) -> MValue? { o.fields[name] ?? o.arg(name) }

    func condition(_ v: MValue?) throws -> EvCondition? {
        guard let v else { return nil }
        if case .none = v { return nil }
        let o = try obj(v, "condition")
        guard o.kind == "when" else { throw ManifestRefusal("condition .\(o.kind)") }
        try checkLabels(o, ["platforms", "configuration", "traits"], "condition .when")
        var c = EvCondition()
        if let p = o.arg("platforms") { c.platforms = try arr(p, "platforms").map { try platformName($0) } }
        if let cf = o.arg("configuration") {
            let co = try obj(cf, "configuration")
            guard ["debug", "release"].contains(co.kind) else { throw ManifestRefusal("configuration .\(co.kind)") }
            c.configuration = co.kind
        }
        if let t = o.arg("traits") { c.traits = try strs(t, "traits").sorted() }
        return c
    }

    func platformName(_ v: MValue) throws -> String {
        let o = try obj(v, "platform")
        if o.kind == "custom" {
            guard o.args.count == 1, case .str(let n) = o.args[0].value else { throw ManifestRefusal("custom platform form") }
            return n.lowercased()
        }
        guard o.args.isEmpty else { throw ManifestRefusal("platform .\(o.kind) with arguments") }
        let known = ["macOS", "iOS", "tvOS", "watchOS", "visionOS", "macCatalyst", "driverKit", "linux", "windows",
                     "android", "wasi", "openbsd", "freebsd"]
        guard known.contains(o.kind) else { throw ManifestRefusal("platform .\(o.kind)") }
        return o.kind.lowercased()
    }

    func targetDependency(_ v: MValue) throws -> EvTargetDependency {
        if case .str(let s) = v { return EvTargetDependency(kind: .byName, name: s, package: nil, condition: nil) }
        let o = try obj(v, "target dependency")
        switch o.kind {
        case "target", "byName":
            try checkLabels(o, ["name", "condition"], "dependency .\(o.kind)")
            return EvTargetDependency(kind: o.kind == "target" ? .target : .byName, name: try str(o.arg("name"), "dependency name"),
                                      package: nil, condition: try condition(o.arg("condition")))
        case "product":
            try checkLabels(o, ["name", "package", "condition"], "dependency .product")
            return EvTargetDependency(kind: .product, name: try str(o.arg("name"), "product name"),
                                      package: try optStr(o.arg("package"), "product package"), condition: try condition(o.arg("condition")))
        default: throw ManifestRefusal("target dependency .\(o.kind)")
        }
    }

    func setting(_ v: MValue, tool: String) throws -> EvSetting {
        let o = try obj(v, "\(tool) setting")
        let pos = o.positional
        func cond(at i: Int) throws -> EvCondition? { pos.count > i ? try condition(pos[i]) : nil }
        switch o.kind {
        case "define":
            try checkLabels(o, ["to"], positional: 2, "\(tool) .define")
            guard let n = pos.first else { throw ManifestRefusal("define without a name") }
            // SwiftPM records `.define("N", to: "V")` as the single string "N=V" (dump-package), and passes it so.
            var name = try str(n, "define name")
            if let to = o.arg("to") {
                if case .none = to {} else { name += "=" + (try str(to, "define value")) }
            }
            let vals = [name]
            return EvSetting(tool: tool, kind: "define", values: vals, condition: try cond(at: 1))
        case "unsafeFlags":
            try checkLabels(o, [], positional: 2, "\(tool) .unsafeFlags")
            return EvSetting(tool: tool, kind: "unsafeFlags", values: try strs(pos.first, "unsafeFlags"), condition: try cond(at: 1))
        case "enableUpcomingFeature", "enableExperimentalFeature", "headerSearchPath", "linkedLibrary", "linkedFramework",
             "disableWarning", "enableWarning":
            try checkLabels(o, [], positional: 2, "\(tool) .\(o.kind)")
            return EvSetting(tool: tool, kind: o.kind, values: [try str(pos.first, o.kind)], condition: try cond(at: 1))
        case "interoperabilityMode":
            try checkLabels(o, ["version"], positional: 2, "\(tool) .interoperabilityMode")
            let m = try obj(pos.first ?? .none, "interoperability mode")
            guard ["C", "Cxx"].contains(m.kind) else { throw ManifestRefusal("interoperability mode .\(m.kind)") }
            return EvSetting(tool: tool, kind: "interoperabilityMode", values: [m.kind], condition: try cond(at: 1))
        case "swiftLanguageMode", "swiftLanguageVersion":
            try checkLabels(o, [], positional: 2, "\(tool) .\(o.kind)")
            return EvSetting(tool: tool, kind: "swiftLanguageMode", values: [try languageMode(pos.first ?? .none)], condition: try cond(at: 1))
        case "strictMemorySafety":
            try checkLabels(o, [], positional: 1, "\(tool) .strictMemorySafety")
            return EvSetting(tool: tool, kind: "strictMemorySafety", values: [], condition: try cond(at: 0))
        case "treatAllWarnings", "treatWarning":
            try checkLabels(o, ["as"], positional: 2, "\(tool) .\(o.kind)")
            var vals: [String] = []
            if o.kind == "treatWarning" { vals.append(try str(pos.first, "warning name")) }
            vals.append(try obj(o.arg("as") ?? .none, "warning level").kind)
            return EvSetting(tool: tool, kind: o.kind, values: vals, condition: try cond(at: o.kind == "treatWarning" ? 1 : 0))
        default:
            throw ManifestRefusal("\(tool) setting .\(o.kind)")
        }
    }

    func languageMode(_ v: MValue) throws -> String {
        // The tools-4 API spelled these as integers (`swiftLanguageVersions: [3, 4]`).
        if case .int(let n) = v { return String(n) }
        let o = try obj(v, "language mode")
        switch o.kind {
        case "v4": return "4"
        case "v4_2": return "4.2"
        case "v5": return "5"
        case "v6": return "6"
        case "version": return try str(o.positional.first, "language mode version")
        default: throw ManifestRefusal("language mode .\(o.kind)")
        }
    }

    func resource(_ v: MValue) throws -> EvResource {
        let o = try obj(v, "resource")
        guard ["process", "copy", "embedInCode"].contains(o.kind) else { throw ManifestRefusal("resource .\(o.kind)") }
        try checkLabels(o, ["localization"], positional: 1, "resource .\(o.kind)")
        var loc: String?
        if let l = o.arg("localization") { loc = try obj(l, "localization").kind }
        var path = try str(o.positional.first, "resource path")
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }   // SwiftPM normalises a trailing slash
        return EvResource(rule: o.kind, path: path, localization: loc)
    }

    /// `packageAccess` defaults to true from tools version 5.9 (when the parameter was introduced), except for the
    /// target kinds whose factories take no such parameter (system library, binary) — measured with dump-package.
    var toolsVersion: [Int] = [6, 0, 0]

    func target(_ v: MValue) throws -> EvTarget {
        let o = try obj(v, "target")
        guard let type = targetKinds[o.kind] else { throw ManifestRefusal("target kind .\(o.kind)") }
        let common: Set<String> = ["name", "dependencies", "path", "exclude", "sources", "packageAccess"]
        var allowed: Set<String>
        switch type {
        case "regular", "executable": allowed = common.union(["resources", "publicHeadersPath", "cSettings", "cxxSettings", "swiftSettings", "linkerSettings", "plugins"])
        case "test": allowed = common.union(["resources", "cSettings", "cxxSettings", "swiftSettings", "linkerSettings", "plugins"])
        case "macro": allowed = common.union(["swiftSettings", "linkerSettings"])
        case "plugin": allowed = common.union(["capability"])
        case "system": allowed = ["name", "path", "pkgConfig", "providers"]
        case "binary": allowed = ["name", "path", "url", "checksum"]
        default: allowed = common
        }
        try checkLabels(o, allowed, "target .\(o.kind)")
        var settings: [EvSetting] = []
        for (key, tool) in [("cSettings", "c"), ("cxxSettings", "cxx"), ("swiftSettings", "swift"), ("linkerSettings", "linker")] {
            for s in try arr(field(o, key), key) { settings.append(try setting(s, tool: tool)) }
        }
        var plugins: [EvPluginUsage]?
        if let ps = try optArr(field(o, "plugins"), "plugins") {
            plugins = try ps.map { p in
                let po = try obj(p, "plugin usage")
                guard po.kind == "plugin" else { throw ManifestRefusal("plugin usage .\(po.kind)") }
                try checkLabels(po, ["name", "package"], "plugin usage")
                return EvPluginUsage(name: try str(po.arg("name"), "plugin name"), package: try optStr(po.arg("package"), "plugin package"))
            }
        }
        var packageAccess = compareVersions(toolsVersion, [5, 9, 0]) >= 0 && type != "system" && type != "binary"
        if let pa = field(o, "packageAccess") {
            guard case .bool(let b) = pa else { throw ManifestRefusal("packageAccess not Bool") }
            packageAccess = b
        }
        if type == "system", field(o, "providers") != nil, case .arr(let a)? = field(o, "providers"), !a.isEmpty {
            // Providers are install hints (brew/apt); they never select a file. Recorded as present only.
        }
        return EvTarget(
            name: try str(field(o, "name"), "target name"),
            type: type,
            dependencies: try arr(field(o, "dependencies"), "dependencies").map { try targetDependency($0) },
            path: try optStr(field(o, "path"), "path"),
            exclude: try strs(field(o, "exclude"), "exclude"),
            sources: try optArr(field(o, "sources"), "sources").map { try $0.map { try str($0, "sources") } },
            resources: try optArr(field(o, "resources"), "resources").map { try $0.map { try resource($0) } },
            publicHeadersPath: try optStr(field(o, "publicHeadersPath"), "publicHeadersPath"),
            settings: settings,
            plugins: plugins,
            packageAccess: packageAccess,
            url: try optStr(field(o, "url"), "url"),
            checksum: try optStr(field(o, "checksum"), "checksum"),
            pkgConfig: try optStr(field(o, "pkgConfig"), "pkgConfig"))
    }

    func product(_ v: MValue) throws -> EvProduct {
        let o = try obj(v, "product")
        switch o.kind {
        case "library":
            try checkLabels(o, ["name", "type", "targets"], "product .library")
            var t = "library-automatic"
            if let ty = field(o, "type") {
                if case .none = ty {} else {
                    let k = try obj(ty, "library type").kind
                    guard ["static", "dynamic"].contains(k) else { throw ManifestRefusal("library type .\(k)") }
                    t = "library-\(k)"
                }
            }
            return EvProduct(name: try str(field(o, "name"), "product name"), type: t, targets: try strs(field(o, "targets"), "product targets"))
        case "executable", "plugin":
            try checkLabels(o, ["name", "targets"], "product .\(o.kind)")
            return EvProduct(name: try str(field(o, "name"), "product name"), type: o.kind, targets: try strs(field(o, "targets"), "product targets"))
        default: throw ManifestRefusal("product .\(o.kind)")
        }
    }

    func requirementText(_ o: PDObject) throws -> String? {
        if let f = o.arg("from") { return "from \(try str(f, "from"))" }
        if let e = o.arg("exact") { return "exact \(try str(e, "exact"))" }
        if let b = o.arg("branch") { return "branch \(try str(b, "branch"))" }
        if let r = o.arg("revision") { return "revision \(try str(r, "revision"))" }
        for p in o.positional {
            switch p {
            case .versionRange(let a, let b, let closed): return "\(a)\(closed ? "..." : "..<")\(b)"
            case .obj(let r):
                switch r.kind {
                case "upToNextMajor", "upToNextMinor": return "\(r.kind) \(try str(r.arg("from"), r.kind))"
                case "exact", "revision", "branch": return "\(r.kind) \(try str(r.positional.first, r.kind))"
                default: throw ManifestRefusal("dependency requirement .\(r.kind)")
                }
            default: throw ManifestRefusal("dependency requirement \(p.typeName)")
            }
        }
        return nil
    }

    func packageDependency(_ v: MValue) throws -> EvPackageDependency {
        let o = try obj(v, "package dependency")
        guard o.kind == "package" else { throw ManifestRefusal("package dependency .\(o.kind)") }
        try checkLabels(o, ["url", "path", "name", "from", "exact", "branch", "revision", "traits"], positional: 1, "package dependency")
        if o.arg("id") != nil { throw ManifestRefusal("registry dependency") }
        var traits: [String]?
        if let t = o.arg("traits") {
            traits = try arr(t, "dependency traits").map { tv -> String in
                if case .str(let s) = tv { return s }
                let to = try obj(tv, "dependency trait")
                if (to.kind == "default" || to.kind == "defaults") && to.args.isEmpty { return "default" }
                if to.kind == "trait" || to.kind == "init" {
                    let n = try str(to.arg("name"), "trait name")
                    try checkLabels(to, ["name", "condition"], "dependency trait")
                    if let c = to.arg("condition") {
                        let co = try obj(c, "trait condition")
                        guard co.kind == "when" else { throw ManifestRefusal("trait condition .\(co.kind)") }
                        try checkLabels(co, ["traits"], "trait condition")
                        // "<trait>?when=<a>,<b>": enabled on the dependency only when the dependent enables one of these.
                        return n + "?when=" + (try strs(co.arg("traits"), "condition traits")).sorted().joined(separator: ",")
                    }
                    return n
                }
                throw ManifestRefusal("dependency trait .\(to.kind)")
            }
        }
        let name = try optStr(o.arg("name"), "dependency name")
        if let url = o.arg("url") {
            let u = try str(url, "url")
            return EvPackageDependency(kind: .sourceControl, identity: swiftPMIdentity(u), location: u,
                                       requirement: try requirementText(o), nameForTargetDependencyResolutionOnly: name, traits: traits)
        }
        if let p = o.arg("path") {
            let ps = try str(p, "path")
            return EvPackageDependency(kind: .fileSystem, identity: swiftPMIdentity(ps), location: ps, requirement: nil,
                                       nameForTargetDependencyResolutionOnly: name, traits: traits)
        }
        throw ManifestRefusal("package dependency without url or path")
    }

    func platform(_ v: MValue) throws -> EvPlatform {
        let o = try obj(v, "platform")
        let names = ["macOS", "iOS", "tvOS", "watchOS", "visionOS", "macCatalyst", "driverKit"]
        guard names.contains(o.kind), o.args.count == 1, o.args[0].label == nil else { throw ManifestRefusal("supported platform .\(o.kind)") }
        let ver: String
        switch o.args[0].value {
        case .str(let s): ver = s
        case .obj(let vo) where isPlatformVersionMember(vo.kind) && vo.args.isEmpty:
            ver = vo.kind.dropFirst().replacingOccurrences(of: "_", with: ".")
        default: throw ManifestRefusal("platform version form")
        }
        var comps = ver.split(separator: ".").map(String.init)
        while comps.count < 2 { comps.append("0") }
        return EvPlatform(name: o.kind.lowercased(), version: comps.joined(separator: "."))
    }

    func traits(_ v: MValue?) throws -> (traits: [EvTrait], defaults: [String]) {
        var out: [EvTrait] = []
        var defaults: [String] = []
        for t in try arr(v, "traits") {
            if case .str(let s) = t { out.append(EvTrait(name: s, enabledTraits: [])); continue }
            let o = try obj(t, "trait")
            switch o.kind {
            case "trait", "init":
                try checkLabels(o, ["name", "description", "enabledTraits"], "trait")
                out.append(EvTrait(name: try str(o.arg("name"), "trait name"), enabledTraits: try strs(o.arg("enabledTraits"), "enabledTraits").sorted()))
            case "default":
                try checkLabels(o, ["enabledTraits"], "default trait")
                defaults = try strs(o.arg("enabledTraits"), "default enabledTraits").sorted()
                out.append(EvTrait(name: "default", enabledTraits: defaults))
            default: throw ManifestRefusal("trait .\(o.kind)")
            }
        }
        return (out.sorted { $0.name < $1.name }, defaults)
    }

    func package(_ ev: ManifestEvaluation, toolsVersion: String, manifestFile: String) throws -> EvaluatedPackage {
        let p = ev.package
        try checkLabels(p, ["name", "defaultLocalization", "platforms", "pkgConfig", "providers", "products", "dependencies",
                            "targets", "traits", "swiftLanguageModes", "swiftLanguageVersions", "cLanguageStandard",
                            "cxxLanguageStandard"], "Package")
        let tr = try traits(field(p, "traits"))
        var modes: [String]?
        if let m = try optArr(field(p, "swiftLanguageModes") ?? field(p, "swiftLanguageVersions"), "swiftLanguageModes") {
            modes = try m.map { try languageMode($0) }
        }
        func std(_ k: String) throws -> String? {
            guard let v = field(p, k) else { return nil }
            if case .none = v { return nil }
            return try obj(v, k).kind
        }
        return EvaluatedPackage(
            name: try str(field(p, "name"), "package name"),
            toolsVersion: toolsVersion,
            manifestFile: manifestFile,
            platforms: try arr(field(p, "platforms"), "platforms").map { try platform($0) },
            products: try arr(field(p, "products"), "products").map { try product($0) },
            dependencies: try arr(field(p, "dependencies"), "dependencies").map { try packageDependency($0) },
            targets: try arr(field(p, "targets"), "targets").map { try target($0) },
            swiftLanguageModes: modes,
            traits: tr.traits,
            defaultTraits: tr.defaults,
            cLanguageStandard: try std("cLanguageStandard"),
            cxxLanguageStandard: try std("cxxLanguageStandard"),
            environmentReads: Array(Set(ev.environmentReads)).sorted())
    }
}

// MARK: - tools-version and manifest selection (as data)

/// Parse the `// swift-tools-version:` specification as SwiftPM 6 does (measured with `dump-package` on Swift 6.4.2):
/// on the first line, or — only for a tools version of 6.0 or later — on a later line (the first such line wins).
/// No specification refuses (SwiftPM reads that as 3.1, which it no longer supports).
public func parseToolsVersion(_ source: String) throws -> [Int] {
    let lines = source.split(separator: "\n", omittingEmptySubsequences: false)
    for (i, raw) in lines.enumerated() {
        let l = raw.trimmingCharacters(in: .whitespaces)
        guard l.hasPrefix("//") else { continue }
        var rest = l.dropFirst(2).trimmingCharacters(in: .whitespaces)
        guard rest.lowercased().hasPrefix("swift-tools-version:") else { continue }
        rest = String(rest.dropFirst("swift-tools-version:".count)).trimmingCharacters(in: .whitespaces)
        let verText = rest.split(whereSeparator: { $0 == ";" || $0 == " " }).first.map(String.init) ?? ""
        let parts = verText.split(separator: ".").map { Int($0) }
        guard !parts.isEmpty, parts.count <= 3, parts.allSatisfy({ $0 != nil }) else {
            throw ManifestRefusal("malformed swift-tools-version \(verText)")
        }
        var v = parts.map { $0! }
        while v.count < 3 { v.append(0) }
        if i > 0 && compareVersions(v, [6, 0, 0]) < 0 {
            throw ManifestRefusal("swift-tools-version below 6.0 on a line other than the first")
        }
        return v
    }
    throw ManifestRefusal("no swift-tools-version specification")
}

/// Choose `Package.swift` or a `Package@swift-X[.Y[.Z]].swift` the way SwiftPM does for the running toolchain: the
/// newest version-specific manifest whose version is ≤ the toolchain's, unless the regular manifest's own tools version
/// is newer than that candidate and still ≤ the toolchain's.
public func selectManifest(packageDir: String, toolchain: [Int], fileNames: [String]) throws -> String {
    var variants: [([Int], String)] = []
    for f in fileNames {
        guard f.hasPrefix("Package@swift-"), f.hasSuffix(".swift") else { continue }
        let mid = f.dropFirst("Package@swift-".count).dropLast(".swift".count)
        let comps = mid.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard !comps.isEmpty, comps.count <= 3, comps.allSatisfy({ $0 != nil }) else { continue }
        var v = comps.map { $0! }
        while v.count < 3 { v.append(0) }
        variants.append((v, f))
    }
    guard let cand = variants.filter({ compareVersions($0.0, toolchain) <= 0 }).max(by: { compareVersions($0.0, $1.0) < 0 }) else {
        return "Package.swift"
    }
    if fileNames.contains("Package.swift") {
        let regular = (try? String(contentsOfFile: (packageDir as NSString).appendingPathComponent("Package.swift"), encoding: .utf8))
            .flatMap { try? parseToolsVersion($0) } ?? [3, 1, 0]
        if compareVersions(regular, cand.0) > 0 && compareVersions(regular, toolchain) <= 0 { return "Package.swift" }
    }
    return cand.1
}

/// Read a package's manifest as data: select it, parse its tools version, evaluate it, and build the model.
public func evaluatePackageManifest(packageDir: String, config: ManifestTargetConfig) throws -> EvaluatedPackage {
    let fm = FileManager.default
    let names = (try? fm.contentsOfDirectory(atPath: packageDir)) ?? []
    guard names.contains("Package.swift") || names.contains(where: { $0.hasPrefix("Package@swift-") }) else {
        throw ManifestRefusal("no Package.swift")
    }
    let file = try selectManifest(packageDir: packageDir, toolchain: config.compilerVersion, fileNames: names)
    let path = (packageDir as NSString).appendingPathComponent(file)
    // The manifest itself must be a regular file inside the package (not a symlink out of it).
    let real = (realPath(path) ?? path)
    let root = (realPath(packageDir) ?? packageDir)
    guard real.hasPrefix(root + "/") else { throw ManifestRefusal("manifest resolves outside the package") }
    guard let src = try? String(contentsOfFile: path, encoding: .utf8) else { throw ManifestRefusal("manifest is not readable UTF-8") }
    let tv = try parseToolsVersion(src)
    if compareVersions(tv, config.compilerVersion) > 0 {
        throw ManifestRefusal("tools version \(tv.map(String.init).joined(separator: ".")) is newer than the toolchain")
    }
    if compareVersions(tv, [4, 0, 0]) < 0 { throw ManifestRefusal("tools version below 4.0") }
    let ev = try ManifestEvaluator.evaluate(source: src, toolsVersion: tv, config: config)
    var mb = ModelBuilder(); mb.toolsVersion = tv
    return try mb.package(ev, toolsVersion: tv.map(String.init).joined(separator: "."), manifestFile: file)
}
