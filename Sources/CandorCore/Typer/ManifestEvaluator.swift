import Foundation
import SwiftOperators
import SwiftParser
import SwiftSyntax

// THE Package.swift EVALUATOR — a READING of the manifest's text, never an execution of it (SPEC §2.3 ⟨0.45⟩ S-G,
// DRAFT). candor never executes the scanned tree's code: SwiftPM's own manifest loader compiles Package.swift and RUNS
// it, which is exactly what R2065 removed. This evaluator walks the SwiftSyntax tree of the manifest over a fixed
// PackageDescription vocabulary, and it holds the four properties S-G names, each enforced in code here:
//
//   1. NO OBSERVATION PRIMITIVE. The only names in scope are the manifest's own declarations and the fixed
//      PackageDescription vocabulary below. There is no filesystem, process, clock, randomness, network or location
//      read: `FileManager`, `Process`, `Date`, `#filePath`, `Context.packageDirectory`, `Context.gitInformation` and
//      every other identifier refuse. An `import` beyond PackageDescription brings NO name into scope (an unused
//      `import Foundation` therefore changes nothing; any USE of one of its names refuses as an unknown identifier).
//      The environment — `Context.environment[...]` and `ProcessInfo.processInfo.environment[...]` — is answered as
//      EMPTY (S-A `environment: {}`), and every key the manifest asked for is recorded. A condition over the TARGET
//      (`#if os(...)`, `arch`, `canImport`, `targetEnvironment`) is answered from the PLAN's target, never the host.
//   2. TERMINATION BY CONSTRUCTION. There is no `while`/`repeat`; `for` iterates only over a finite array value (every
//      array here is built from literals, the manifest's own declarations and its targets) or a bounded range; a
//      function, method, initialiser or closure already on the call stack refuses (no recursion); and a step budget
//      backs all of it — exhausting it refuses.
//   3. OUTPUT CONFINEMENT is enforced where the result is turned into a plan (ManifestModel / TyperPlanner), which
//      has the package root: every path the manifest chooses must resolve inside it, symlinks followed.
//   4. REFUSE, NEVER APPROXIMATE. Every construct this file does not model throws `ManifestRefusal` with the
//      construct as the reason. There is no partial result: a manifest either evaluates completely or not at all.

public struct ManifestRefusal: Error, CustomStringConvertible, Equatable, Sendable {
    public let reason: String
    public let line: Int?
    public init(_ reason: String, line: Int? = nil) { self.reason = reason; self.line = line }
    public var description: String { line.map { "\(reason) (line \($0))" } ?? reason }
}

/// A PackageDescription value: `Package`, `Target`, `Product`, `Package.Dependency` and every enum-like value the
/// API constructs (`.define("X")`, `.when(platforms:)`, `.macOS(.v13)`, `.product(name:package:)`, …). A reference
/// type because PackageDescription's `Package`, `Target`, `Product` and `Package.Dependency` are classes: the
/// standard `for target in package.targets { target.swiftSettings = … }` idiom mutates the package through them.
public final class PDObject {
    /// The factory or case name (`target`, `library`, `define`, `when`, `macOS`, `Package`, …).
    public let kind: String
    /// Arguments in source order, label nil when positional.
    public var args: [(label: String?, value: MValue)]
    /// Mutable properties (only `Package` / `Target` / `Product` / `Package.Dependency` have any).
    public var fields: [String: MValue] = [:]
    init(kind: String, args: [(label: String?, value: MValue)]) { self.kind = kind; self.args = args }
    public func arg(_ label: String) -> MValue? { args.first { $0.label == label }?.value }
    public var positional: [MValue] { args.filter { $0.label == nil }.map { $0.value } }
}

public final class MClosure {
    let params: [String]
    let body: CodeBlockItemListSyntax?
    let singleExpr: ExprSyntax?
    let scope: Scope
    let id: ObjectIdentifier? = nil
    init(params: [String], body: CodeBlockItemListSyntax?, singleExpr: ExprSyntax?, scope: Scope) {
        self.params = params; self.body = body; self.singleExpr = singleExpr; self.scope = scope
    }
}

public indirect enum MValue {
    case str(String)
    case int(Int)
    case dbl(Double)
    case bool(Bool)
    case none
    case arr([MValue])
    case dict([(MValue, MValue)])
    case obj(PDObject)
    /// A value of a struct the manifest declares (value semantics).
    case strct(String, [String: MValue])
    /// A type name: a PackageDescription type (`Target`, `SwiftSetting`, `Target.Dependency`) or a manifest struct.
    case typeRef(String)
    case closure(MClosure)
    case keyPath([String])
    /// The environment, answered as empty.
    case env
    /// `ProcessInfo.processInfo` — only `.environment` is readable through it.
    case processInfo
    case range(Int, Int)   // half-open
    /// A version requirement range `"1.0.0"..<"2.0.0"`.
    case versionRange(String, String, closed: Bool)

    var typeName: String {
        switch self {
        case .str: return "String"
        case .int: return "Int"
        case .dbl: return "Double"
        case .bool: return "Bool"
        case .none: return "nil"
        case .arr: return "Array"
        case .dict: return "Dictionary"
        case .obj(let o): return "PackageDescription.\(o.kind)"
        case .strct(let n, _): return n
        case .typeRef(let n): return "type \(n)"
        case .closure: return "closure"
        case .keyPath: return "key path"
        case .env: return "environment"
        case .processInfo: return "ProcessInfo"
        case .range: return "Range"
        case .versionRange: return "version range"
        }
    }
}

func mvEqual(_ a: MValue, _ b: MValue) -> Bool {
    switch (a, b) {
    case (.str(let x), .str(let y)): return x == y
    case (.int(let x), .int(let y)): return x == y
    case (.dbl(let x), .dbl(let y)): return x == y
    case (.bool(let x), .bool(let y)): return x == y
    case (.none, .none): return true
    case (.arr(let x), .arr(let y)): return x.count == y.count && zip(x, y).allSatisfy { mvEqual($0, $1) }
    case (.obj(let x), .obj(let y)):
        if x === y { return true }
        guard x.kind == y.kind, x.args.count == y.args.count, x.fields.isEmpty, y.fields.isEmpty else { return false }
        return zip(x.args, y.args).allSatisfy { $0.label == $1.label && mvEqual($0.value, $1.value) }
    case (.strct(let n1, let f1), .strct(let n2, let f2)):
        return n1 == n2 && f1.count == f2.count && f1.allSatisfy { k, v in f2[k].map { mvEqual(v, $0) } ?? false }
    default: return false
    }
}

final class Box { var value: MValue; let mutable: Bool; init(_ v: MValue, mutable: Bool) { value = v; self.mutable = mutable } }

public final class Scope {
    let parent: Scope?
    var vars: [String: Box] = [:]
    init(parent: Scope?) { self.parent = parent }
    func lookup(_ n: String) -> Box? { vars[n] ?? parent?.lookup(n) }
}

/// A struct the manifest declares: stored properties (with defaults), initialisers, computed properties, methods and
/// static members. Extensions of PackageDescription types or of `String`/`Array` land here too, keyed by the
/// extended type's spelling.
final class StructDecl {
    let name: String
    var stored: [(name: String, mutable: Bool, initial: ExprSyntax?)] = []
    var inits: [InitializerDeclSyntax] = []
    var computed: [String: AccessorBlockSyntax] = [:]
    var methods: [String: [FunctionDeclSyntax]] = [:]
    var staticValues: [String: (expr: ExprSyntax?, accessor: AccessorBlockSyntax?)] = [:]
    var staticMethods: [String: [FunctionDeclSyntax]] = [:]
    init(name: String) { self.name = name }
}

/// What the evaluation of a manifest yielded: the `package` value plus the facts the plan records about how it was read.
public struct ManifestEvaluation {
    public let package: PDObject
    /// Environment keys the manifest read; each was answered as absent (S-A `environment: {}`).
    public let environmentReads: [String]
    /// `#if` conditions evaluated in the manifest, with the answer given (from the plan's target).
    public let conditionsAnswered: [String]
    public let steps: Int
}

/// The plan's target, from which every manifest `#if` is answered (S-G property 1: never the host).
public struct ManifestTargetConfig: Sendable {
    public var os: String            // "macOS", "Linux", "iOS", …
    public var arch: String          // "arm64", "x86_64"
    public var compilerVersion: [Int] // the toolchain's compiler version, e.g. [6, 4, 2]
    /// Module names `canImport` answers true for: the TARGET SDK's modules. Nil means "unknown", and then any
    /// manifest `canImport` refuses (rather than guessing).
    public var canImportModules: Set<String>?
    public var operatorEnv: [String: String] = [:]   // operator-supplied variables; empty by default (S-A)
    public init(os: String, arch: String, compilerVersion: [Int], canImportModules: Set<String>?) {
        self.os = os; self.arch = arch; self.compilerVersion = compilerVersion; self.canImportModules = canImportModules
    }
}

/// PackageDescription type names that may be spelled in a manifest. A name here evaluates to a type reference;
/// member access on it is read like an implicit member (`SwiftSetting.define("X")` == `.define("X")`).
let pdTypeNames: Set<String> = [
    "Package", "Target", "Product", "SwiftSetting", "CSetting", "CXXSetting", "LinkerSetting", "Platform",
    "SupportedPlatform", "Resource", "TargetDependencyCondition", "BuildSettingCondition", "Trait", "PluginUsage",
    "SwiftVersion", "SwiftLanguageMode", "LanguageTag", "CLanguageStandard", "CXXLanguageStandard", "Version",
    "SystemPackageProvider", "PackageDescription", "BuildConfiguration", "Context", "ProductType",
]
let pdNestedTypeNames: Set<String> = [
    "Dependency", "TargetType", "PluginCapability", "PluginUsage", "TargetDependencyCondition", "Library",
    "LibraryType", "MacOSVersion", "IOSVersion", "TVOSVersion", "WatchOSVersion", "VisionOSVersion",
    "MacCatalystVersion", "DriverKitVersion", "Requirement", "Trait", "SourceControlRequirement",
    "RegistryRequirement", "PluginPermission", "PluginNetworkPermissionScope", "InteroperabilityMode", "Executable",
]

/// Implicit members / static factories of PackageDescription the evaluator knows. Anything else refuses.
let pdMembers: Set<String> = [
    // targets, products, dependencies
    "target", "executableTarget", "testTarget", "plugin", "macro", "systemLibrary", "binaryTarget",
    "library", "executable", "product", "byName", "package",
    // target types (Target.type)
    "regular", "test", "system", "binary",
    // requirements
    "upToNextMajor", "upToNextMinor", "exact", "revision", "branch",
    // settings
    "define", "unsafeFlags", "enableUpcomingFeature", "enableExperimentalFeature", "interoperabilityMode",
    "swiftLanguageMode", "swiftLanguageVersion", "headerSearchPath", "linkedLibrary", "linkedFramework",
    "strictMemorySafety", "defaultIsolation", "treatAllWarnings", "treatWarning", "disableWarning", "enableWarning",
    // plugin capabilities, intents and permissions
    "sourceCodeFormatting", "documentationGeneration", "writeToPackageDirectory", "allowNetworkConnections",
    "docker", "unixDomainSocket", "all", "none", "local", "inbound", "outbound",
    // conditions
    "when", "debug", "release",
    // resources
    "process", "copy", "embedInCode",
    // platforms
    "macOS", "iOS", "tvOS", "watchOS", "visionOS", "macCatalyst", "driverKit", "linux", "windows", "android",
    "wasi", "openbsd", "freebsd", "custom",
    // language modes / versions
    "v3", "v4", "v4_2", "v5", "v6", "version",
    // product types
    "static", "dynamic", "automatic",
    // plugin capabilities / usage
    "buildTool", "command", "plugin",
    // system library providers
    "brew", "apt", "yum", "nuget",
    // traits
    "trait", "default", "defaults", "init",
    // interop / isolation / misc enum cases
    "C", "Cxx", "MainActor", "nonisolated", "error", "warning",
    // C / C++ language standards
    "c89", "c90", "c99", "c11", "c17", "c18", "c2x", "gnu89", "gnu90", "gnu99", "gnu11", "gnu17", "gnu18", "gnu2x",
    "iso9899_1990", "iso9899_199409", "iso9899_1999", "iso9899_2011", "iso9899_2017", "iso9899_2018",
    "cxx98", "cxx03", "cxx11", "cxx14", "cxx17", "cxx1z", "cxx20", "cxx2b", "gnucxx98", "gnucxx03", "gnucxx11",
    "gnucxx14", "gnucxx17", "gnucxx1z", "gnucxx20", "gnucxx2b",
]

func isPlatformVersionMember(_ n: String) -> Bool {
    // `.v13`, `.v10_15`, `.v17_4` … (SupportedPlatform.*Version cases)
    guard n.hasPrefix("v"), n.count > 1 else { return false }
    return n.dropFirst().allSatisfy { $0.isNumber || $0 == "_" }
}

/// PackageDescription property names readable/writable on its reference types.
let pdMutableFields: [String: Set<String>] = [
    "Package": ["name", "platforms", "products", "dependencies", "targets", "swiftLanguageModes",
                "swiftLanguageVersions", "cLanguageStandard", "cxxLanguageStandard", "pkgConfig", "providers",
                "traits", "defaultLocalization"],
    "Target": ["name", "dependencies", "path", "exclude", "sources", "resources", "publicHeadersPath",
               "swiftSettings", "cSettings", "cxxSettings", "linkerSettings", "plugins", "packageAccess", "type",
               "url", "checksum", "pkgConfig", "providers"],
    "Product": ["name", "targets", "type"],
]
let targetKinds: [String: String] = [
    "target": "regular", "executableTarget": "executable", "testTarget": "test", "plugin": "plugin",
    "macro": "macro", "systemLibrary": "system", "binaryTarget": "binary",
]
/// Fields a Target reads as `nil` when unset (optional in PackageDescription) vs `[]` (non-optional arrays).
let targetArrayDefaults: Set<String> = ["dependencies", "exclude"]

enum Flow { case normal, ret(MValue), brk, cont }

public final class ManifestEvaluator {
    public static let stepBudget = 2_000_000
    public static let maxCallDepth = 64

    let config: ManifestTargetConfig
    let manifestLanguageMode: Int
    var steps = 0
    var envReads: [String] = []
    var conds: [String] = []
    var structs: [String: StructDecl] = [:]
    var functions: [String: [FunctionDeclSyntax]] = [:]
    var globalComputed: [String: AccessorBlockSyntax] = [:]
    var localComputed: [String: AccessorBlockSyntax] = [:]
    var enumCases: [String: Set<String>] = [:]
    var callStack: [String] = []
    let converter: SourceLocationConverter
    let globals = Scope(parent: nil)

    init(config: ManifestTargetConfig, languageMode: Int, converter: SourceLocationConverter) {
        self.config = config; self.manifestLanguageMode = languageMode; self.converter = converter
    }

    /// Evaluate manifest text. `toolsVersion` decides the manifest's language mode (for `#if swift(>=…)`).
    public static func evaluate(source: String, toolsVersion: [Int], config: ManifestTargetConfig) throws -> ManifestEvaluation {
        let parsed = Parser.parse(source: source)
        if parsed.hasError { throw ManifestRefusal("the manifest does not parse") }
        let folded: Syntax
        do {
            folded = try OperatorTable.standardOperators.foldAll(parsed)
        } catch {
            throw ManifestRefusal("operator folding failed: \(error)")
        }
        guard let file = folded.as(SourceFileSyntax.self) else { throw ManifestRefusal("operator folding lost the file") }
        let conv = SourceLocationConverter(fileName: "Package.swift", tree: file)
        let mode = (toolsVersion.first ?? 5) >= 6 ? 6 : ((toolsVersion.first ?? 5) >= 5 ? 5 : 4)
        let ev = ManifestEvaluator(config: config, languageMode: mode, converter: conv)
        try ev.run(file.statements)
        guard let pkgBox = ev.globals.vars["package"], case .obj(let pkg) = pkgBox.value, pkg.kind == "Package" else {
            throw ManifestRefusal("no top-level `package` bound to a Package(...)")
        }
        return ManifestEvaluation(package: pkg, environmentReads: ev.envReads, conditionsAnswered: ev.conds, steps: ev.steps)
    }

    func line(_ n: some SyntaxProtocol) -> Int { n.startLocation(converter: converter).line }
    func refuse(_ r: String, _ n: some SyntaxProtocol) -> ManifestRefusal { ManifestRefusal(r, line: line(n)) }
    func step(_ n: some SyntaxProtocol) throws {
        steps += 1
        if steps > Self.stepBudget { throw refuse("step budget exhausted", n) }
    }

    // MARK: top level

    func run(_ items: CodeBlockItemListSyntax) throws {
        // Declarations first (Swift top-level functions and types are visible before their textual position).
        try hoist(items)
        for item in items {
            let f = try exec(item, scope: globals, topLevel: true)
            if case .normal = f { continue }
            throw refuse("control transfer at top level", item)
        }
    }

    func hoist(_ items: CodeBlockItemListSyntax) throws {
        for item in items {
            guard case .decl(let d) = item.item else { continue }
            if let fd = d.as(FunctionDeclSyntax.self) {
                functions[fd.name.text, default: []].append(fd)
            } else if let vd = d.as(VariableDeclSyntax.self) {
                for b in vd.bindings where b.accessorBlock != nil {
                    guard let id = b.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { throw refuse("pattern", b) }
                    globalComputed[id] = b.accessorBlock!
                }
            } else if let en = d.as(EnumDeclSyntax.self) {
                try registerEnum(en)
            } else if let sd = d.as(StructDeclSyntax.self) {
                try registerStruct(name: sd.name.text, members: sd.memberBlock.members, node: sd)
            } else if let ed = d.as(ExtensionDeclSyntax.self) {
                try registerStruct(name: ed.extendedType.trimmedDescription, members: ed.memberBlock.members, node: ed)
            } else if let ic = d.as(IfConfigDeclSyntax.self) {
                if let items = try activeClause(ic) { try hoist(items) }
            } else if d.is(ClassDeclSyntax.self) || d.is(ProtocolDeclSyntax.self) || d.is(ActorDeclSyntax.self) {
                throw refuse("declaration kind \(d.kind) in a manifest", d)
            }
        }
    }

    func registerStruct(name: String, members: MemberBlockItemListSyntax, node: some SyntaxProtocol) throws {
        let s = structs[name] ?? StructDecl(name: name)
        for m in members {
            let d = m.decl
            if let v = d.as(VariableDeclSyntax.self) {
                let isStatic = v.modifiers.contains { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) }
                let mutable = v.bindingSpecifier.tokenKind == .keyword(.var)
                for b in v.bindings {
                    guard let id = b.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
                        throw refuse("non-identifier property pattern", b)
                    }
                    if isStatic { s.staticValues[id] = (b.initializer?.value, b.accessorBlock); continue }
                    if let acc = b.accessorBlock { s.computed[id] = acc; continue }
                    s.stored.append((id, mutable, b.initializer?.value))
                }
            } else if let f = d.as(FunctionDeclSyntax.self) {
                let isStatic = f.modifiers.contains { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) }
                if f.modifiers.contains(where: { $0.name.tokenKind == .keyword(.mutating) }) {
                    throw refuse("mutating method in a manifest", f)
                }
                if isStatic { s.staticMethods[f.name.text, default: []].append(f) } else { s.methods[f.name.text, default: []].append(f) }
            } else if let i = d.as(InitializerDeclSyntax.self) {
                s.inits.append(i)
            } else if d.is(TypeAliasDeclSyntax.self) {
                continue
            } else if let en = d.as(EnumDeclSyntax.self) {
                try registerEnum(en, owner: name)
            } else if let ic = d.as(IfConfigDeclSyntax.self) {
                guard let clause = try activeClauseElements(ic) else { continue }
                guard case .decls(let ms) = clause else { throw refuse("#if in a type body that is not declarations", ic) }
                try registerStruct(name: name, members: ms, node: ic)
            } else {
                throw refuse("member kind \(d.kind) in \(name)", d)
            }
        }
        structs[name] = s
    }

    /// A manifest enum: plain cases only (no associated or raw values, no members). Its cases are implicit members.
    func registerEnum(_ en: EnumDeclSyntax, owner: String? = nil) throws {
        let qualified = owner.map { "\($0).\(en.name.text)" } ?? en.name.text
        if en.inheritanceClause != nil { throw refuse("enum with raw type or conformances", en) }
        for m in en.memberBlock.members {
            guard let c = m.decl.as(EnumCaseDeclSyntax.self) else { throw refuse("enum member \(m.decl.kind)", m) }
            for el in c.elements {
                if el.parameterClause != nil || el.rawValue != nil { throw refuse("enum case with payload", el) }
                enumCases[el.name.text, default: []].insert(qualified)
            }
        }
        structs[qualified] = structs[qualified] ?? StructDecl(name: qualified)
    }

    // MARK: #if

    func activeClause(_ ic: IfConfigDeclSyntax) throws -> CodeBlockItemListSyntax? {
        guard let el = try activeClauseElements(ic) else { return nil }
        guard case .statements(let items) = el else { throw refuse("#if clause that is not statements", ic) }
        return items
    }

    func activeClauseElements(_ ic: IfConfigDeclSyntax) throws -> IfConfigClauseSyntax.Elements? {
        for clause in ic.clauses {
            if let c = clause.condition {
                let v = try evalCondition(c)
                conds.append("\(c.trimmedDescription)=\(v)")
                if v { return clause.elements }
            } else {
                return clause.elements   // #else
            }
        }
        return nil
    }

    func evalCondition(_ e: ExprSyntax) throws -> Bool {
        try step(e)
        if let p = e.as(PrefixOperatorExprSyntax.self), p.operator.text == "!" { return try !evalCondition(p.expression) }
        if let t = e.as(TupleExprSyntax.self), t.elements.count == 1, let x = t.elements.first { return try evalCondition(x.expression) }
        if let inf = e.as(InfixOperatorExprSyntax.self), let op = inf.operator.as(BinaryOperatorExprSyntax.self) {
            switch op.operator.text {
            case "&&": return try evalCondition(inf.leftOperand) && evalCondition(inf.rightOperand)
            case "||": return try evalCondition(inf.leftOperand) || evalCondition(inf.rightOperand)
            default: throw refuse("#if operator \(op.operator.text)", e)
            }
        }
        if let b = e.as(BooleanLiteralExprSyntax.self) { return b.literal.tokenKind == .keyword(.true) }
        if let d = e.as(DeclReferenceExprSyntax.self) {
            // A custom compilation condition: manifests are compiled with none set.
            _ = d; return false
        }
        if let call = e.as(FunctionCallExprSyntax.self), let callee = call.calledExpression.as(DeclReferenceExprSyntax.self) {
            let name = callee.baseName.text
            guard call.arguments.count == 1, let arg = call.arguments.first?.expression else { throw refuse("#if \(name) arity", e) }
            switch name {
            case "os":
                return arg.trimmedDescription == config.os
            case "arch":
                return arg.trimmedDescription == config.arch
            case "targetEnvironment":
                return false   // the plan targets a device/host platform, not a simulator or macCatalyst
            case "canImport":
                let mod = arg.trimmedDescription
                guard let mods = config.canImportModules else {
                    throw refuse("canImport(\(mod)) in a manifest, and the plan's target SDK module set is unknown", e)
                }
                return mods.contains(mod)
            case "compiler", "swift":
                guard let p = arg.as(PrefixOperatorExprSyntax.self) else { throw refuse("#if \(name) form", e) }
                let op = p.operator.text
                let want = p.expression.trimmedDescription.split(separator: ".").compactMap { Int($0) }
                let have: [Int] = name == "compiler" ? config.compilerVersion
                    : (manifestLanguageMode >= 6 ? config.compilerVersion : (manifestLanguageMode == 5 ? [5, 10] : [4, 2]))
                let cmp = compareVersions(have, want)
                switch op {
                case ">=": return cmp >= 0
                case "<": return cmp < 0
                default: throw refuse("#if \(name)(\(op)…)", e)
                }
            case "hasFeature", "hasAttribute":
                throw refuse("#if \(name)(…) in a manifest", e)
            default:
                throw refuse("#if \(name)(…) in a manifest", e)
            }
        }
        throw refuse("#if condition \(e.trimmedDescription)", e)
    }

    // MARK: statements

    func exec(_ item: CodeBlockItemSyntax, scope: Scope, topLevel: Bool = false) throws -> Flow {
        try step(item)
        switch item.item {
        case .decl(let d): return try execDecl(d, scope: scope, topLevel: topLevel)
        case .stmt(let s): return try execStmt(s, scope: scope)
        case .expr(let e):
            if let ife = e.as(IfExprSyntax.self) { return try execIf(ife, scope: scope) }
            if let sw = e.as(SwitchExprSyntax.self) { return try execSwitch(sw, scope: scope) }
            _ = try eval(e, scope: scope, discarding: true)
            return .normal
        }
    }

    func execBlock(_ items: CodeBlockItemListSyntax, scope: Scope) throws -> Flow {
        let inner = Scope(parent: scope)
        for it in items {
            let f = try exec(it, scope: inner)
            if case .normal = f { continue }
            return f
        }
        return .normal
    }

    func execDecl(_ d: DeclSyntax, scope: Scope, topLevel: Bool) throws -> Flow {
        if let v = d.as(VariableDeclSyntax.self) {
            let mutable = v.bindingSpecifier.tokenKind == .keyword(.var)
            for b in v.bindings {
                if b.accessorBlock != nil {
                    // A computed variable: evaluated at each read (hoisted for top level).
                    guard let id = b.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { throw refuse("pattern", b) }
                    if !topLevel { localComputed[id] = b.accessorBlock! }
                    continue
                }
                if let tup = b.pattern.as(TuplePatternSyntax.self) {
                    guard let ini = b.initializer?.value else { throw refuse("tuple binding without initializer", b) }
                    _ = tup; _ = ini
                    throw refuse("tuple destructuring", b)
                }
                guard let id = b.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
                    throw refuse("binding pattern \(b.pattern.trimmedDescription)", b)
                }
                if let ini = b.initializer?.value {
                    scope.vars[id] = Box(try eval(ini, scope: scope), mutable: mutable)
                } else if let ta = b.typeAnnotation, ta.type.trimmedDescription.hasSuffix("?") {
                    scope.vars[id] = Box(.none, mutable: mutable)
                } else {
                    // Declared, assigned later (`let x: [T]` then `if … { x = … } else { x = … }`).
                    scope.vars[id] = Box(.none, mutable: true)
                }
            }
            return .normal
        }
        if d.is(ImportDeclSyntax.self) {
            // An import brings NO name into scope (property 1). PackageDescription's names are the fixed vocabulary;
            // any other module's names are unknown identifiers and refuse at their first use.
            return .normal
        }
        if let fd = d.as(FunctionDeclSyntax.self) {
            if !topLevel { functions[fd.name.text, default: []].append(fd) }
            return .normal
        }
        if let en = d.as(EnumDeclSyntax.self) { if !topLevel { try registerEnum(en) }; return .normal }
        if d.is(StructDeclSyntax.self) || d.is(ExtensionDeclSyntax.self) {
            if !topLevel {
                if let sd = d.as(StructDeclSyntax.self) { try registerStruct(name: sd.name.text, members: sd.memberBlock.members, node: sd) }
            }
            return .normal
        }
        if let ic = d.as(IfConfigDeclSyntax.self) {
            guard let items = try activeClause(ic) else { return .normal }
            for it in items {
                let f = try exec(it, scope: scope, topLevel: topLevel)
                if case .normal = f { continue }
                return f
            }
            return .normal
        }
        if d.is(TypeAliasDeclSyntax.self) { return .normal }
        throw refuse("declaration \(d.kind)", d)
    }

    func execStmt(_ s: StmtSyntax, scope: Scope) throws -> Flow {
        if let es = s.as(ExpressionStmtSyntax.self) {
            if let ife = es.expression.as(IfExprSyntax.self) { return try execIf(ife, scope: scope) }
            if let sw = es.expression.as(SwitchExprSyntax.self) { return try execSwitch(sw, scope: scope) }
            _ = try eval(es.expression, scope: scope, discarding: true)
            return .normal
        }
        if let r = s.as(ReturnStmtSyntax.self) {
            return .ret(try r.expression.map { try eval($0, scope: scope) } ?? .none)
        }
        if let f = s.as(ForStmtSyntax.self) { return try execFor(f, scope: scope) }
        if let g = s.as(GuardStmtSyntax.self) {
            let inner = scope
            if try evalConditions(g.conditions, scope: inner) { return .normal }
            let fl = try execBlock(g.body.statements, scope: scope)
            if case .normal = fl { throw refuse("guard body falls through", g) }
            return fl
        }
        if s.is(BreakStmtSyntax.self) { return .brk }
        if s.is(ContinueStmtSyntax.self) { return .cont }
        if s.is(WhileStmtSyntax.self) || s.is(RepeatStmtSyntax.self) {
            throw refuse("while/repeat loop (termination is by construction only)", s)
        }
        throw refuse("statement \(s.kind)", s)
    }

    func evalConditions(_ conds: ConditionElementListSyntax, scope: Scope) throws -> Bool {
        for c in conds {
            switch c.condition {
            case .expression(let e):
                guard case .bool(let b) = try eval(e, scope: scope) else { throw refuse("non-Bool condition", e) }
                if !b { return false }
            case .optionalBinding(let ob):
                guard let id = ob.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { throw refuse("binding pattern", ob) }
                let v: MValue
                if let ini = ob.initializer?.value { v = try eval(ini, scope: scope) } else {
                    guard let b = scope.lookup(id) else { throw refuse("unknown name \(id)", ob) }
                    v = b.value
                }
                if case .none = v { return false }
                scope.vars[id] = Box(v, mutable: ob.bindingSpecifier.tokenKind == .keyword(.var))
            case .availability, .matchingPattern:
                throw refuse("condition kind \(c.condition.kind)", c)
            @unknown default:
                throw refuse("condition kind", c)
            }
        }
        return true
    }

    func execIf(_ ife: IfExprSyntax, scope: Scope) throws -> Flow {
        let inner = Scope(parent: scope)
        if try evalConditions(ife.conditions, scope: inner) { return try execBlock(ife.body.statements, scope: inner) }
        switch ife.elseBody {
        case .none: return .normal
        case .ifExpr(let e): return try execIf(e, scope: scope)
        case .codeBlock(let b): return try execBlock(b.statements, scope: scope)
        }
    }

    func execSwitch(_ sw: SwitchExprSyntax, scope: Scope) throws -> Flow {
        let subject = try eval(sw.subject, scope: scope)
        for c in sw.cases {
            guard case .switchCase(let sc) = c else { throw refuse("#if inside switch", c) }
            var matched = false
            switch sc.label {
            case .default: matched = true
            case .case(let lbl):
                for item in lbl.caseItems {
                    if item.whereClause != nil { throw refuse("case … where", item) }
                    guard let ep = item.pattern.as(ExpressionPatternSyntax.self) else { throw refuse("case pattern \(item.pattern.kind)", item) }
                    if mvEqual(subject, try eval(ep.expression, scope: scope)) { matched = true; break }
                }
            }
            if matched {
                let f = try execBlock(sc.statements, scope: scope)
                if case .brk = f { return .normal }
                return f
            }
        }
        return .normal
    }

    func execFor(_ f: ForStmtSyntax, scope: Scope) throws -> Flow {
        if f.tryKeyword != nil || f.awaitKeyword != nil || f.caseKeyword != nil { throw refuse("for-in form", f) }
        let seq = try eval(f.sequence, scope: scope)
        let elems: [MValue]
        switch seq {
        case .arr(let a): elems = a
        case .range(let lo, let hi): elems = lo < hi ? (lo..<hi).map { .int($0) } : []
        default: throw refuse("for-in over \(seq.typeName) (only a finite array or range)", f)
        }
        for el in elems {
            try step(f)
            let inner = Scope(parent: scope)
            if let id = f.pattern.as(IdentifierPatternSyntax.self)?.identifier.text {
                inner.vars[id] = Box(el, mutable: false)
            } else if f.pattern.is(WildcardPatternSyntax.self) {
            } else { throw refuse("for-in pattern \(f.pattern.trimmedDescription)", f) }
            if let w = f.whereClause {
                guard case .bool(let ok) = try eval(w.condition, scope: inner) else { throw refuse("where clause not Bool", w) }
                if !ok { continue }
            }
            let fl = try execBlock(f.body.statements, scope: inner)
            switch fl {
            case .normal, .cont: continue
            case .brk: return .normal
            case .ret: return fl
            }
        }
        return .normal
    }

    // MARK: if / switch EXPRESSIONS (Swift 5.9): a value, each branch a single expression

    func singleValueExpr(_ items: CodeBlockItemListSyntax) -> ExprSyntax? {
        guard items.count == 1 else { return nil }
        switch items.first!.item {
        case .expr(let e): return e
        case .stmt(let st): return st.as(ExpressionStmtSyntax.self)?.expression   // an `if`/`switch` in statement position
        default: return nil
        }
    }

    /// True when `e` is an if/switch whose every branch is one bare expression (so Swift reads it as a value).
    func isValueBranching(_ e: ExprSyntax) -> Bool {
        if let ife = e.as(IfExprSyntax.self) {
            guard let b = singleValueExpr(ife.body.statements), !b.is(IfExprSyntax.self) || isValueBranching(b) else { return false }
            switch ife.elseBody {
            case .none: return false
            case .ifExpr(let x): return isValueBranching(ExprSyntax(x))
            case .codeBlock(let cb):
                guard let x = singleValueExpr(cb.statements) else { return false }
                return !(x.is(IfExprSyntax.self) || x.is(SwitchExprSyntax.self)) || isValueBranching(x)
            }
        }
        if let sw = e.as(SwitchExprSyntax.self) {
            return sw.cases.allSatisfy { c in
                guard case .switchCase(let sc) = c, let x = singleValueExpr(sc.statements) else { return false }
                return !(x.is(IfExprSyntax.self) || x.is(SwitchExprSyntax.self)) || isValueBranching(x)
            }
        }
        return false
    }

    func evalBranching(_ e: ExprSyntax, scope: Scope) throws -> MValue {
        if let ife = e.as(IfExprSyntax.self) {
            let inner = Scope(parent: scope)
            if try evalConditions(ife.conditions, scope: inner) { return try eval(singleValueExpr(ife.body.statements)!, scope: inner) }
            switch ife.elseBody {
            case .ifExpr(let x): return try evalBranching(ExprSyntax(x), scope: scope)
            case .codeBlock(let cb): return try eval(singleValueExpr(cb.statements)!, scope: scope)
            case .none: throw refuse("if-expression without else", e)
            }
        }
        if let sw = e.as(SwitchExprSyntax.self) {
            let subject = try eval(sw.subject, scope: scope)
            for c in sw.cases {
                guard case .switchCase(let sc) = c else { throw refuse("#if inside switch", c) }
                var matched = false
                switch sc.label {
                case .default: matched = true
                case .case(let lbl):
                    for item in lbl.caseItems {
                        guard item.whereClause == nil, let ep = item.pattern.as(ExpressionPatternSyntax.self) else { throw refuse("case pattern", item) }
                        if mvEqual(subject, try eval(ep.expression, scope: scope)) { matched = true; break }
                    }
                }
                if matched { return try eval(singleValueExpr(sc.statements)!, scope: scope) }
            }
            throw refuse("switch-expression matched no case", e)
        }
        throw refuse("branching expression", e)
    }

    /// Run a body that must produce a value (function with a return type, accessor). A single expression — including
    /// a value if/switch — is the value; otherwise statements run and must `return`. Falling off the end REFUSES: a
    /// value-returning body that yields nothing would otherwise read as nil, which is an approximation.
    func runValueBody(_ items: CodeBlockItemListSyntax, scope: Scope, what: String, node: some SyntaxProtocol, needsValue: Bool) throws -> MValue {
        if let e = singleValueExpr(items) {
            if e.is(IfExprSyntax.self) || e.is(SwitchExprSyntax.self) {
                if isValueBranching(e) { return try evalBranching(e, scope: scope) }
            } else if needsValue {
                return try eval(e, scope: scope)
            }
        }
        switch try execBlock(items, scope: scope) {
        case .ret(let v): return v
        case .normal:
            if needsValue { throw refuse("\(what) ends without returning a value", node) }
            return .none
        default: throw refuse("break/continue out of \(what)", node)
        }
    }

    // MARK: expressions

    func eval(_ e: ExprSyntax, scope: Scope, discarding: Bool = false) throws -> MValue {
        try step(e)
        if let s = e.as(StringLiteralExprSyntax.self) { return try evalString(s, scope: scope) }
        if let i = e.as(IntegerLiteralExprSyntax.self) {
            guard let v = Int(i.literal.text.replacingOccurrences(of: "_", with: "")) else { throw refuse("integer literal", e) }
            return .int(v)
        }
        if let d = e.as(FloatLiteralExprSyntax.self) {
            guard let v = Double(d.literal.text.replacingOccurrences(of: "_", with: "")) else { throw refuse("float literal", e) }
            return .dbl(v)
        }
        if let b = e.as(BooleanLiteralExprSyntax.self) { return .bool(b.literal.tokenKind == .keyword(.true)) }
        if e.is(NilLiteralExprSyntax.self) { return .none }
        if let a = e.as(ArrayExprSyntax.self) { return .arr(try a.elements.map { try eval($0.expression, scope: scope) }) }
        if let d = e.as(DictionaryExprSyntax.self) {
            switch d.content {
            case .colon: return .dict([])
            case .elements(let els): return .dict(try els.map { (try eval($0.key, scope: scope), try eval($0.value, scope: scope)) })
            }
        }
        if let t = e.as(TupleExprSyntax.self) {
            if t.elements.isEmpty { return .none }
            guard t.elements.count == 1, let x = t.elements.first, x.label == nil else { throw refuse("tuple expression", e) }
            return try eval(x.expression, scope: scope)
        }
        if let r = e.as(DeclReferenceExprSyntax.self) { return try evalName(r, scope: scope) }
        if let m = e.as(MemberAccessExprSyntax.self) { return try evalMember(m, scope: scope, args: nil, call: nil) }
        if let c = e.as(FunctionCallExprSyntax.self) { return try evalCall(c, scope: scope) }
        if let inf = e.as(InfixOperatorExprSyntax.self) { return try evalInfix(inf, scope: scope) }
        if let p = e.as(PrefixOperatorExprSyntax.self) {
            let v = try eval(p.expression, scope: scope)
            switch (p.operator.text, v) {
            case ("!", .bool(let b)): return .bool(!b)
            case ("-", .int(let i)): return .int(-i)
            case ("-", .dbl(let d)): return .dbl(-d)
            default: throw refuse("prefix \(p.operator.text) on \(v.typeName)", e)
            }
        }
        if let t = e.as(TernaryExprSyntax.self) {
            guard case .bool(let b) = try eval(t.condition, scope: scope) else { throw refuse("ternary condition not Bool", e) }
            return try eval(b ? t.thenExpression : t.elseExpression, scope: scope)
        }
        if let oc = e.as(OptionalChainingExprSyntax.self) { return try eval(oc.expression, scope: scope) }
        if let fu = e.as(ForceUnwrapExprSyntax.self) {
            let v = try eval(fu.expression, scope: scope)
            if case .none = v { throw refuse("force-unwrap of nil", e) }
            return v
        }
        if let a = e.as(AsExprSyntax.self) {
            if a.questionOrExclamationMark != nil { throw refuse("conditional cast", e) }
            return try eval(a.expression, scope: scope)
        }
        if let kp = e.as(KeyPathExprSyntax.self) {
            if kp.root != nil { throw refuse("rooted key path", e) }
            var names: [String] = []
            for c in kp.components {
                guard case .property(let p) = c.component else { throw refuse("key-path component", c) }
                names.append(p.declName.baseName.text)
            }
            return .keyPath(names)
        }
        if let sc = e.as(SubscriptCallExprSyntax.self) {
            let base = try eval(sc.calledExpression, scope: scope)
            guard sc.arguments.count == 1, let a = sc.arguments.first, a.label == nil else { throw refuse("subscript form", e) }
            let key = try eval(a.expression, scope: scope)
            return try subscriptValue(base, key, node: e)
        }
        if let cl = e.as(ClosureExprSyntax.self) { return .closure(try makeClosure(cl, scope: scope)) }
        if e.is(MacroExpansionExprSyntax.self) {
            throw refuse("macro expansion \(e.trimmedDescription) (an observation primitive or unknown)", e)
        }
        if e.is(TryExprSyntax.self) || e.is(AwaitExprSyntax.self) { throw refuse("\(e.kind) in a manifest", e) }
        if (e.is(IfExprSyntax.self) || e.is(SwitchExprSyntax.self)) && !discarding {
            guard isValueBranching(e) else { throw refuse("if/switch used as a value with statement branches", e) }
            return try evalBranching(e, scope: scope)
        }
        throw refuse("expression \(e.kind)", e)
    }

    func evalString(_ s: StringLiteralExprSyntax, scope: Scope) throws -> MValue {
        if s.openingPounds != nil { throw refuse("raw string literal", s) }
        if let lit = s.representedLiteralValue { return .str(lit) }
        var out = ""
        for seg in s.segments {
            switch seg {
            case .stringSegment(let ss):
                // Interpolated literal: re-derive each plain segment through a literal parse to unescape.
                let probe = StringLiteralExprSyntax(openingQuote: .stringQuoteToken(), segments: [.stringSegment(ss)], closingQuote: .stringQuoteToken())
                guard let v = probe.representedLiteralValue else { throw refuse("string segment", ss) }
                out += v
            case .expressionSegment(let es):
                guard es.expressions.count == 1, let x = es.expressions.first, x.label == nil else { throw refuse("interpolation form", es) }
                switch try eval(x.expression, scope: scope) {
                case .str(let v): out += v
                case .int(let v): out += String(v)
                case .bool(let v): out += String(v)
                case let other: throw refuse("interpolation of \(other.typeName)", es)
                }
            }
        }
        return .str(out)
    }

    func evalName(_ r: DeclReferenceExprSyntax, scope: Scope) throws -> MValue {
        let n = r.baseName.text
        if r.argumentNames != nil { throw refuse("compound name \(r.trimmedDescription)", r) }
        if let b = scope.lookup(n) { return b.value }
        if let acc = localComputed[n] ?? globalComputed[n] { return try evalAccessor(acc, selfValue: nil, scope: globals) }
        if case .strct(let tn, let f)? = scope.lookup("self")?.value {
            if let v = f[n] { return v }
            if let acc = structs[tn]?.computed[n] { return try evalAccessor(acc, selfValue: scope.lookup("self")!.value, scope: globals) }
        }
        if pdTypeNames.contains(n) || structs[n] != nil { return .typeRef(n) }
        if n == "ProcessInfo" { return .typeRef("ProcessInfo") }
        if functions[n] != nil { throw refuse("function \(n) used as a value", r) }
        throw refuse("identifier \(n) (not a manifest binding or PackageDescription name)", r)
    }

    func subscriptValue(_ base: MValue, _ key: MValue, node: some SyntaxProtocol) throws -> MValue {
        switch (base, key) {
        case (.env, .str(let k)):
            envReads.append(k)
            if let v = config.operatorEnv[k] { return .str(v) }
            return .none
        case (.arr(let a), .int(let i)):
            guard i >= 0, i < a.count else { throw refuse("array index out of range", node) }
            return a[i]
        case (.dict(let d), _):
            return d.first { mvEqual($0.0, key) }?.1 ?? .none
        default: throw refuse("subscript on \(base.typeName)", node)
        }
    }

    func evalInfix(_ inf: InfixOperatorExprSyntax, scope: Scope) throws -> MValue {
        if inf.operator.is(AssignmentExprSyntax.self) {
            let v = try eval(inf.rightOperand, scope: scope)
            try assign(inf.leftOperand, v, scope: scope)
            return .none
        }
        guard let opx = inf.operator.as(BinaryOperatorExprSyntax.self) else { throw refuse("operator \(inf.operator.kind)", inf) }
        let op = opx.operator.text
        if op == "+=" {
            let cur = try eval(inf.leftOperand, scope: scope)
            let r = try eval(inf.rightOperand, scope: scope)
            try assign(inf.leftOperand, try plus(cur, r, node: inf), scope: scope)
            return .none
        }
        if op == "&&" {
            guard case .bool(let l) = try eval(inf.leftOperand, scope: scope) else { throw refuse("&& on non-Bool", inf) }
            if !l { return .bool(false) }
            guard case .bool(let r) = try eval(inf.rightOperand, scope: scope) else { throw refuse("&& on non-Bool", inf) }
            return .bool(r)
        }
        if op == "||" {
            guard case .bool(let l) = try eval(inf.leftOperand, scope: scope) else { throw refuse("|| on non-Bool", inf) }
            if l { return .bool(true) }
            guard case .bool(let r) = try eval(inf.rightOperand, scope: scope) else { throw refuse("|| on non-Bool", inf) }
            return .bool(r)
        }
        if op == "??" {
            let l = try eval(inf.leftOperand, scope: scope)
            if case .none = l { return try eval(inf.rightOperand, scope: scope) }
            return l
        }
        let l = try eval(inf.leftOperand, scope: scope)
        let r = try eval(inf.rightOperand, scope: scope)
        switch op {
        case "+": return try plus(l, r, node: inf)
        case "==": return .bool(mvEqual(l, r))
        case "!=": return .bool(!mvEqual(l, r))
        case "..<", "...":
            switch (l, r) {
            case (.int(let a), .int(let b)): return .range(a, op == "..<" ? b : b + 1)
            case (.str(let a), .str(let b)): return .versionRange(a, b, closed: op == "...")
            case (.obj(let a), .obj(let b)) where a.kind == "Version" && b.kind == "Version":
                guard case .str(let x)? = a.positional.first, case .str(let y)? = b.positional.first else { throw refuse("Version range", inf) }
                return .versionRange(x, y, closed: op == "...")
            default: throw refuse("range over \(l.typeName)", inf)
            }
        case "-", "*", "<", ">", "<=", ">=":
            guard case .int(let a) = l, case .int(let b) = r else { throw refuse("\(op) on \(l.typeName)", inf) }
            switch op {
            case "-": return .int(a - b)
            case "*": return .int(a * b)
            case "<": return .bool(a < b)
            case ">": return .bool(a > b)
            case "<=": return .bool(a <= b)
            default: return .bool(a >= b)
            }
        default: throw refuse("operator \(op)", inf)
        }
    }

    func plus(_ l: MValue, _ r: MValue, node: some SyntaxProtocol) throws -> MValue {
        switch (l, r) {
        case (.str(let a), .str(let b)): return .str(a + b)
        case (.int(let a), .int(let b)): return .int(a + b)
        case (.arr(let a), .arr(let b)): return .arr(a + b)
        case (.none, .arr(let b)): return .arr(b)   // `optionalArray += […]` after `?? []` folding is not Swift; kept narrow
        default: throw refuse("+ on \(l.typeName) and \(r.typeName)", node)
        }
    }

    // MARK: assignment

    /// Assign through an lvalue: `x`, `x.a`, `x.a.b`, `self.a`, `x?.a`. Objects mutate in place (reference
    /// semantics); struct values are rebuilt and written back (value semantics).
    func assign(_ lhs: ExprSyntax, _ v: MValue, scope: Scope) throws {
        var e = lhs
        if let oc = e.as(OptionalChainingExprSyntax.self) { e = oc.expression }
        if let fu = e.as(ForceUnwrapExprSyntax.self) { e = fu.expression }
        if let r = e.as(DeclReferenceExprSyntax.self) {
            guard let b = scope.lookup(r.baseName.text) else { throw refuse("assignment to unknown \(r.baseName.text)", lhs) }
            guard b.mutable else { throw refuse("assignment to let \(r.baseName.text)", lhs) }
            b.value = v; return
        }
        if e.is(DiscardAssignmentExprSyntax.self) { return }
        if let m = e.as(MemberAccessExprSyntax.self), let base = m.base {
            let name = m.declName.baseName.text
            var bexpr = base
            if let oc = bexpr.as(OptionalChainingExprSyntax.self) { bexpr = oc.expression }
            let bv = try eval(bexpr, scope: scope)
            switch bv {
            case .none: return  // `x?.a = v` with x nil: no effect, as in Swift
            case .obj(let o):
                try setField(o, name, v, node: m); return
            case .strct(let tn, var fields):
                guard fields[name] != nil || structs[tn]?.stored.contains(where: { $0.name == name }) == true else {
                    throw refuse("assignment to \(tn).\(name)", m)
                }
                fields[name] = v
                try assign(bexpr, .strct(tn, fields), scope: scope); return
            default: throw refuse("assignment to a member of \(bv.typeName)", m)
            }
        }
        if let sc = e.as(SubscriptCallExprSyntax.self) {
            let base = try eval(sc.calledExpression, scope: scope)
            guard sc.arguments.count == 1, let a = sc.arguments.first else { throw refuse("subscript assignment", lhs) }
            let key = try eval(a.expression, scope: scope)
            switch base {
            case .arr(var arr):
                guard case .int(let i) = key, i >= 0, i < arr.count else { throw refuse("array index assignment", lhs) }
                arr[i] = v; try assign(sc.calledExpression, .arr(arr), scope: scope)
            case .dict(var d):
                if let idx = d.firstIndex(where: { mvEqual($0.0, key) }) { d[idx].1 = v } else { d.append((key, v)) }
                try assign(sc.calledExpression, .dict(d), scope: scope)
            default: throw refuse("subscript assignment on \(base.typeName)", lhs)
            }
            return
        }
        throw refuse("assignment target \(lhs.trimmedDescription)", lhs)
    }

    func objectType(_ o: PDObject) -> String? {
        if o.kind == "Package" { return "Package" }
        if targetKinds[o.kind] != nil { return "Target" }
        if o.kind == "library" || o.kind == "executable" || (o.kind == "plugin" && o.fields["__product"] != nil) { return "Product" }
        return nil
    }

    func setField(_ o: PDObject, _ name: String, _ v: MValue, node: some SyntaxProtocol) throws {
        guard let t = objectType(o), pdMutableFields[t]?.contains(name) == true else {
            throw refuse("assignment to \(o.kind).\(name)", node)
        }
        if name == "type" && t == "Target" { throw refuse("assignment to Target.type", node) }
        o.fields[name] = v
    }

    func getField(_ o: PDObject, _ name: String, node: some SyntaxProtocol) throws -> MValue {
        if let t = objectType(o), pdMutableFields[t]?.contains(name) == true {
            if t == "Target" && name == "type" { return .obj(PDObject(kind: targetKinds[o.kind]!, args: [])) }
            if let v = o.fields[name] { return v }
            if t == "Target" && targetArrayDefaults.contains(name) { return .arr([]) }
            if t == "Package" && ["products", "dependencies", "targets", "traits"].contains(name) { return .arr([]) }
            if t == "Package" && name == "swiftLanguageModes", let v = o.fields["swiftLanguageVersions"] { return v }
            return .none
        }
        throw refuse("member \(name) of PackageDescription.\(o.kind)", node)
    }

    // MARK: member access and calls

    func evalMember(_ m: MemberAccessExprSyntax, scope: Scope, args: [(String?, MValue)]?, call: FunctionCallExprSyntax?) throws -> MValue {
        let name = m.declName.baseName.text
        guard let baseExpr = m.base else {
            return try implicitMember(name, args: args, node: m, typeHint: nil)
        }
        var bx = baseExpr
        var optionalChain = false
        if let oc = bx.as(OptionalChainingExprSyntax.self) { bx = oc.expression; optionalChain = true }
        let base = try eval(bx, scope: scope)
        if optionalChain, case .none = base { return .none }
        return try member(of: base, name, args: args, node: m, baseExpr: bx, scope: scope, call: call)
    }

    func implicitMember(_ name: String, args: [(String?, MValue)]?, node: some SyntaxProtocol, typeHint: String?) throws -> MValue {
        // A static member a manifest extension declares (`extension Target.Dependency { static var x … }`). The
        // evaluator does not infer an implicit member's contextual type, so a name that both an extension and the
        // PackageDescription vocabulary could supply is chosen by the call's labels, and refused when both fit.
        func extFits(_ s: StructDecl) -> Bool {
            if s.staticValues[name] != nil { return true }
            guard let fs = s.staticMethods[name] else { return false }
            guard let args else { return false }
            return fs.contains { labelsFit($0.signature.parameterClause.parameters, args) }
        }
        var owners = structs.values.filter(extFits)
        if let th = typeHint { owners = owners.filter { $0.name == th } }
        if !owners.isEmpty {
            let pdFits = (pdMembers.contains(name) || isPlatformVersionMember(name))
                && (typeHint == nil || pdTypeNames.contains(typeHint!) || typeHint!.contains("."))
                && !(structs[typeHint ?? ""] != nil)
                && (targetKinds[name] == nil || args?.first?.0 == "name")
            if owners.count > 1 || (pdFits && typeHint == nil) {
                throw refuse("implicit member .\(name) could be several declarations (the evaluator does not infer the contextual type)", node)
            }
            return try staticMember(owners[0], name, args: args, node: node)
        }
        if args == nil, let owners = enumCases[name] {
            let owner: String
            if let th = typeHint, owners.contains(th) { owner = th }
            else if owners.count == 1 { owner = owners.first! }
            else { throw refuse("enum case .\(name) is ambiguous", node) }
            return .strct(owner, ["__case": .str(name)])
        }
        guard pdMembers.contains(name) || isPlatformVersionMember(name) else {
            throw refuse("implicit member .\(name) (not in the PackageDescription vocabulary)", node)
        }
        let o = PDObject(kind: name, args: (args ?? []).map { (label: $0.0, value: $0.1) })
        if let _ = targetKinds[name] {
            for (l, v) in o.args { if let l { o.fields[l] = v } }
        }
        if name == "library" || name == "executable" { for (l, v) in o.args { if let l { o.fields[l] = v } } }
        return .obj(o)
    }

    func staticMember(_ s: StructDecl, _ name: String, args: [(String?, MValue)]?, node: some SyntaxProtocol) throws -> MValue {
        if let sv = s.staticValues[name] {
            let v: MValue
            if let acc = sv.accessor { v = try evalAccessor(acc, selfValue: nil, scope: globals) }
            else if let ex = sv.expr { v = try withCall("\(s.name).\(name)", node) { try eval(ex, scope: globals) } }
            else { throw refuse("static \(name) without value", node) }
            if let args { return try callValue(v, args: args, node: node) }
            return v
        }
        if let fs = s.staticMethods[name] {
            guard let args else { throw refuse("static method \(name) used as a value", node) }
            return try callFunction(fs, name: "\(s.name).\(name)", args: args, selfValue: nil, node: node)
        }
        throw refuse("static member \(name)", node)
    }

    func member(of base: MValue, _ name: String, args: [(String?, MValue)]?, node: some SyntaxProtocol,
                baseExpr: ExprSyntax?, scope: Scope, call: FunctionCallExprSyntax?) throws -> MValue {
        switch base {
        case .typeRef(let tn):
            if tn == "Context" {
                if name == "environment" && args == nil { return .env }
                throw refuse("Context.\(name) (an observation primitive)", node)
            }
            if tn == "ProcessInfo" {
                if name == "processInfo" && args == nil { return .processInfo }
                throw refuse("ProcessInfo.\(name)", node)
            }
            if pdTypeNames.contains(tn) || pdNestedTypeNames.contains(tn) || tn.contains(".") {
                if pdNestedTypeNames.contains(name) && args == nil { return .typeRef("\(tn).\(name)") }
                if tn == "Package" && (name == "init" || args != nil && name == "init") { return try construct("Package", args: args ?? [], node: node) }
                if name == "init" { return try construct(tn, args: args ?? [], node: node) }
                return try implicitMember(name, args: args, node: node, typeHint: tn)
            }
            if let s = structs[tn] {
                if name == "init", let args { return try instantiate(s, args: args, node: node) }
                return try staticMember(s, name, args: args, node: node)
            }
            throw refuse("member \(name) of type \(tn)", node)
        case .processInfo:
            if name == "environment" && args == nil { return .env }
            throw refuse("ProcessInfo.processInfo.\(name) (an observation primitive)", node)
        case .env:
            switch name {
            case "keys", "values": if args == nil { return .arr([]) }
            case "isEmpty": if args == nil { return .bool(config.operatorEnv.isEmpty) }
            default: break
            }
            throw refuse("environment.\(name)", node)
        case .obj(let o):
            if let args {
                // Method calls on PackageDescription values are not modelled (none is needed by the subset).
                _ = args; throw refuse("method \(name) on PackageDescription.\(o.kind)", node)
            }
            return try getField(o, name, node: node)
        case .strct(let tn, let fields):
            if let args {
                if let ms = structs[tn]?.methods[name] { return try callFunction(ms, name: "\(tn).\(name)", args: args, selfValue: base, node: node) }
                throw refuse("method \(tn).\(name)", node)
            }
            if let v = fields[name] { return v }
            if let acc = structs[tn]?.computed[name] { return try evalAccessor(acc, selfValue: base, scope: globals) }
            throw refuse("member \(tn).\(name)", node)
        case .arr(let a):
            return try arrayMember(a, name, args: args, node: node, baseExpr: baseExpr, scope: scope)
        case .dict(let d):
            switch name {
            case "keys" where args == nil: return .arr(d.map { $0.0 })
            case "values" where args == nil: return .arr(d.map { $0.1 })
            case "isEmpty" where args == nil: return .bool(d.isEmpty)
            case "count" where args == nil: return .int(d.count)
            case "map", "flatMap", "compactMap", "forEach", "filter":
                guard let args, args.count == 1 else { throw refuse("Dictionary.\(name) form", node) }
                var out: [MValue] = []
                for (k, v) in d {
                    try step(node)
                    let r = try callValue(args[0].1, args: [(nil, k), (nil, v)], node: node)
                    switch name {
                    case "map": out.append(r)
                    case "flatMap": if case .arr(let x) = r { out += x } else { throw refuse("Dictionary.flatMap result", node) }
                    case "compactMap": if case .none = r {} else { out.append(r) }
                    case "filter": throw refuse("Dictionary.filter", node)
                    default: break
                    }
                }
                return name == "forEach" ? .none : .arr(out)
            default: throw refuse("Dictionary.\(name)", node)
            }
        case .str(let s):
            return try stringMember(s, name, args: args, node: node, baseExpr: baseExpr, scope: scope)
        case .none:
            throw refuse("member \(name) of nil", node)
        default:
            throw refuse("member \(name) of \(base.typeName)", node)
        }
    }

    func stringMember(_ s: String, _ name: String, args: [(String?, MValue)]?, node: some SyntaxProtocol,
                      baseExpr: ExprSyntax?, scope: Scope) throws -> MValue {
        if let ext = structs["String"], args != nil, let ms = ext.methods[name] {
            return try callFunction(ms, name: "String.\(name)", args: args!, selfValue: .str(s), node: node)
        }
        if args == nil, let acc = structs["String"]?.computed[name] { return try evalAccessor(acc, selfValue: .str(s), scope: globals) }
        func oneStr() throws -> String {
            guard let a = args, a.count == 1, case .str(let x) = a[0].1 else { throw refuse("String.\(name) argument", node) }
            return x
        }
        switch name {
        case "isEmpty" where args == nil: return .bool(s.isEmpty)
        case "count" where args == nil: return .int(s.count)
        case "hasPrefix": return .bool(s.hasPrefix(try oneStr()))
        case "hasSuffix": return .bool(s.hasSuffix(try oneStr()))
        case "lowercased" where args?.isEmpty == true: return .str(s.lowercased())
        case "uppercased" where args?.isEmpty == true: return .str(s.uppercased())
        default: throw refuse("String.\(name)", node)
        }
    }

    func arrayMember(_ a: [MValue], _ name: String, args: [(String?, MValue)]?, node: some SyntaxProtocol,
                     baseExpr: ExprSyntax?, scope: Scope) throws -> MValue {
        func closureArg() throws -> MValue {
            guard let args, args.count == 1 else { throw refuse("Array.\(name) argument", node) }
            return args[0].1
        }
        switch name {
        case "isEmpty" where args == nil: return .bool(a.isEmpty)
        case "count" where args == nil: return .int(a.count)
        case "first" where args == nil: return a.first ?? .none
        case "last" where args == nil: return a.last ?? .none
        case "formUnion":
            guard let args, args.count == 1, args[0].0 == nil, case .arr(let more) = args[0].1, let bx = baseExpr else { throw refuse("formUnion form", node) }
            var arr = a
            for v in more where !arr.contains(where: { mvEqual($0, v) }) { arr.append(v) }
            try assign(bx, .arr(arr), scope: scope)
            return .none
        case "append", "insert", "removeAll", "removeLast", "removeFirst", "remove":
            guard let args, let bx = baseExpr else { throw refuse("Array.\(name)", node) }
            var arr = a
            switch (name, args.count) {
            case ("append", 1):
                if args[0].0 == "contentsOf" {
                    guard case .arr(let more) = args[0].1 else { throw refuse("append(contentsOf:) of \(args[0].1.typeName)", node) }
                    arr += more
                } else if args[0].0 == nil { arr.append(args[0].1) } else { throw refuse("append label", node) }
            case ("insert", 1):
                // `Set.insert(_:)`: a Set is modelled as an array without duplicates.
                guard args[0].0 == nil else { throw refuse("insert form", node) }
                if !arr.contains(where: { mvEqual($0, args[0].1) }) { arr.append(args[0].1) }
            case ("insert", 2):
                guard args[1].0 == "at", case .int(let i) = args[1].1, i >= 0, i <= arr.count else { throw refuse("insert(_:at:)", node) }
                if args[0].0 == "contentsOf", case .arr(let more) = args[0].1 { arr.insert(contentsOf: more, at: i) }
                else if args[0].0 == nil { arr.insert(args[0].1, at: i) } else { throw refuse("insert form", node) }
            case ("removeAll", 0): arr = []
            case ("removeAll", 1):
                guard args[0].0 == "where" || args[0].0 == nil else { throw refuse("removeAll form", node) }
                arr = try arr.filter { v in
                    guard case .bool(let b) = try callValue(args[0].1, args: [(nil, v)], node: node) else { throw refuse("removeAll predicate", node) }
                    return !b
                }
            default: throw refuse("Array.\(name) form", node)
            }
            try assign(bx, .arr(arr), scope: scope)
            return .none
        case "contains":
            guard let args, args.count == 1 else { throw refuse("contains form", node) }
            if args[0].0 == "where" {
                for v in a {
                    guard case .bool(let b) = try callValue(args[0].1, args: [(nil, v)], node: node) else { throw refuse("contains(where:) predicate", node) }
                    if b { return .bool(true) }
                }
                return .bool(false)
            }
            return .bool(a.contains { mvEqual($0, args[0].1) })
        case "map", "flatMap", "compactMap", "filter", "forEach", "first":
            let f = try closureArg()
            if name == "first" && args?.first?.0 != "where" { throw refuse("first(…) form", node) }
            var out: [MValue] = []
            for v in a {
                try step(node)
                let r = try callValue(f, args: [(nil, v)], node: node)
                switch name {
                case "map": out.append(r)
                case "flatMap":
                    // `flatMap` with an Optional-returning closure is the deprecated spelling of `compactMap`.
                    switch r {
                    case .arr(let x): out += x
                    case .none: break
                    default: out.append(r)
                    }
                case "compactMap": if case .none = r {} else { out.append(r) }
                case "filter":
                    guard case .bool(let b) = r else { throw refuse("filter predicate", node) }
                    if b { out.append(v) }
                case "first":
                    guard case .bool(let b) = r else { throw refuse("first(where:) predicate", node) }
                    if b { return v }
                default: break
                }
            }
            if name == "forEach" { return .none }
            if name == "first" { return .none }
            return .arr(out)
        case "joined":
            guard a.allSatisfy({ if case .arr = $0 { return true }; return false }) || a.allSatisfy({ if case .str = $0 { return true }; return false }) else {
                throw refuse("joined over \(a.first?.typeName ?? "")", node)
            }
            if case .str? = a.first {
                var sep = ""
                if let args, let s = args.first, s.0 == "separator", case .str(let x) = s.1 { sep = x } else if args?.isEmpty == false { throw refuse("joined form", node) }
                return .str(a.compactMap { if case .str(let s) = $0 { return s }; return nil }.joined(separator: sep))
            }
            return .arr(a.flatMap { if case .arr(let x) = $0 { return x }; return [] })
        default:
            if let ext = structs["Array"], let ms = ext.methods[name], let args {
                return try callFunction(ms, name: "Array.\(name)", args: args, selfValue: .arr(a), node: node)
            }
            throw refuse("Array.\(name)", node)
        }
    }

    func evalCall(_ c: FunctionCallExprSyntax, scope: Scope) throws -> MValue {
        var args: [(String?, MValue)] = try c.arguments.map { ($0.label?.text, try eval($0.expression, scope: scope)) }
        if let tc = c.trailingClosure { args.append((nil, .closure(try makeClosure(tc, scope: scope)))) }
        if !c.additionalTrailingClosures.isEmpty { throw refuse("multiple trailing closures", c) }
        let callee = c.calledExpression
        if let m = callee.as(MemberAccessExprSyntax.self) {
            return try evalMember(m, scope: scope, args: args, call: c)
        }
        if let r = callee.as(DeclReferenceExprSyntax.self) {
            let n = r.baseName.text
            if let b = scope.lookup(n) { return try callValue(b.value, args: args, node: c) }
            if let sv = scope.lookup("self")?.value, case .strct(let tn, _) = sv, let ms = structs[tn]?.methods[n] {
                return try callFunction(ms, name: "\(tn).\(n)", args: args, selfValue: sv, node: c)
            }
            if n == "Package" { return try construct("Package", args: args, node: c) }
            if let fs = functions[n] { return try callFunction(fs, name: n, args: args, selfValue: nil, node: c) }
            if let s = structs[n] { return try instantiate(s, args: args, node: c) }
            if n == "Version" {
                guard args.count == 1, args[0].0 == nil, case .str = args[0].1 else { throw refuse("Version(…) form", c) }
                return .obj(PDObject(kind: "Version", args: args.map { (label: $0.0, value: $0.1) }))
            }
            if n == "Trait" || n == "SwiftSetting" || n == "Target" || n == "Product" {
                // `Trait(name:…)` and friends: the type's initialiser, read like its implicit-member factory.
                return try implicitMember(n == "Trait" ? "trait" : "init", args: args, node: c, typeHint: n)
            }
            if n == "Set" || n == "Array" {
                guard args.count == 1, case .arr = args[0].1 else { throw refuse("\(n)(…) form", c) }
                return args[0].1
            }
            throw refuse("call to \(n) (not a manifest function or PackageDescription constructor)", c)
        }
        let v = try eval(callee, scope: scope)
        return try callValue(v, args: args, node: c)
    }

    func construct(_ type: String, args: [(String?, MValue)], node: some SyntaxProtocol) throws -> MValue {
        guard type == "Package" else { throw refuse("\(type).init", node) }
        let o = PDObject(kind: "Package", args: args.map { (label: $0.0, value: $0.1) })
        for (l, v) in args {
            guard let l else { throw refuse("positional Package argument", node) }
            o.fields[l] = v
        }
        return .obj(o)
    }

    func callValue(_ v: MValue, args: [(String?, MValue)], node: some SyntaxProtocol) throws -> MValue {
        switch v {
        case .closure(let cl): return try callClosure(cl, args: args, node: node)
        case .keyPath(let names):
            guard args.count == 1 else { throw refuse("key path call arity", node) }
            var cur = args[0].1
            for n in names { cur = try member(of: cur, n, args: nil, node: node, baseExpr: nil, scope: globals, call: nil) }
            return cur
        case .typeRef(let tn):
            if let s = structs[tn] { return try instantiate(s, args: args, node: node) }
            throw refuse("call of type \(tn)", node)
        default: throw refuse("call of \(v.typeName)", node)
        }
    }

    func withCall<T>(_ name: String, _ node: some SyntaxProtocol, _ body: () throws -> T) throws -> T {
        if callStack.contains(name) { throw refuse("recursion through \(name) (termination is by construction only)", node) }
        if callStack.count >= Self.maxCallDepth { throw refuse("call depth", node) }
        callStack.append(name); defer { callStack.removeLast() }
        return try body()
    }

    func makeClosure(_ cl: ClosureExprSyntax, scope: Scope) throws -> MClosure {
        var params: [String] = []
        if let sig = cl.signature {
            if sig.capture != nil || sig.effectSpecifiers != nil { throw refuse("closure signature form", cl) }
            switch sig.parameterClause {
            case .simpleInput(let ps): params = ps.map { $0.name.text }
            case .parameterClause(let pc): params = pc.parameters.map { ($0.secondName ?? $0.firstName).text }
            case .none: break
            }
        }
        if let e = singleValueExpr(cl.statements),
           (!e.is(IfExprSyntax.self) && !e.is(SwitchExprSyntax.self)) || isValueBranching(e) {
            return MClosure(params: params, body: nil, singleExpr: e, scope: scope)
        }
        return MClosure(params: params, body: cl.statements, singleExpr: nil, scope: scope)
    }

    func callClosure(_ cl: MClosure, args: [(String?, MValue)], node: some SyntaxProtocol) throws -> MValue {
        let key = "closure@\(ObjectIdentifier(cl).hashValue)"
        return try withCall(key, node) {
            let inner = Scope(parent: cl.scope)
            if cl.params.isEmpty {
                // `$0`, `$1` shorthand.
                for (i, a) in args.enumerated() { inner.vars["$\(i)"] = Box(a.1, mutable: false) }
            } else {
                guard cl.params.count == args.count else { throw refuse("closure arity", node) }
                for (p, a) in zip(cl.params, args) where p != "_" { inner.vars[p] = Box(a.1, mutable: false) }
            }
            if let e = cl.singleExpr { return try eval(e, scope: inner) }
            guard let body = cl.body else { return .none }
            switch try execBlock(body, scope: inner) {
            case .ret(let v): return v
            case .normal: return .none
            default: throw refuse("break/continue out of a closure", node)
            }
        }
    }

    func bindParams(_ params: FunctionParameterListSyntax, args: [(String?, MValue)], into scope: Scope, node: some SyntaxProtocol) throws {
        var ai = 0
        for p in params {
            if p.ellipsis != nil { throw refuse("variadic parameter", p) }
            let label: String? = p.firstName.tokenKind == .wildcard ? nil : p.firstName.text
            let internalName = (p.secondName ?? p.firstName).text
            if ai < args.count && args[ai].0 == label {
                scope.vars[internalName] = Box(args[ai].1, mutable: false); ai += 1
            } else if let dv = p.defaultValue?.value {
                scope.vars[internalName] = Box(try eval(dv, scope: globals), mutable: false)
            } else {
                throw refuse("argument for parameter \(label ?? "_") missing", node)
            }
        }
        if ai != args.count { throw refuse("extra arguments", node) }
    }

    func labelsFit(_ ps: FunctionParameterListSyntax, _ args: [(String?, MValue)]) -> Bool {
        var ai = 0
        for p in ps {
            let label: String? = p.firstName.tokenKind == .wildcard ? nil : p.firstName.text
            if ai < args.count && args[ai].0 == label { ai += 1 } else if p.defaultValue == nil { return false }
        }
        return ai == args.count
    }

    func callFunction(_ fs: [FunctionDeclSyntax], name: String, args: [(String?, MValue)], selfValue: MValue?, node: some SyntaxProtocol) throws -> MValue {
        let matches = fs.filter { labelsFit($0.signature.parameterClause.parameters, args) }
        guard matches.count == 1, let f = matches.first else {
            throw refuse(matches.isEmpty ? "no overload of \(name) matches" : "overloads of \(name) are ambiguous by label", node)
        }
        if f.signature.effectSpecifiers != nil { throw refuse("async/throws function \(name)", f) }
        guard let body = f.body else { throw refuse("function \(name) has no body", f) }
        return try withCall(name, node) {
            let inner = Scope(parent: globals)
            if let s = selfValue { inner.vars["self"] = Box(s, mutable: false) }
            if case .strct(_, let fields)? = selfValue { for (k, v) in fields where k != "__case" { inner.vars[k] = Box(v, mutable: false) } }
            try bindParams(f.signature.parameterClause.parameters, args: args, into: inner, node: node)
            return try runValueBody(body.statements, scope: inner, what: "function \(name)", node: node,
                                    needsValue: f.signature.returnClause != nil)
        }
    }

    func evalAccessor(_ acc: AccessorBlockSyntax, selfValue: MValue?, scope: Scope) throws -> MValue {
        let items: CodeBlockItemListSyntax
        switch acc.accessors {
        case .getter(let g): items = g
        case .accessors(let list):
            guard list.count == 1, let a = list.first, a.accessorSpecifier.tokenKind == .keyword(.get), let b = a.body else {
                throw refuse("accessor form", acc)
            }
            items = b.statements
        }
        return try withCall("accessor@\(line(acc))", acc) {
            let inner = Scope(parent: globals)
            if let s = selfValue { inner.vars["self"] = Box(s, mutable: false) }
            if case .strct(_, let fields)? = selfValue { for (k, v) in fields where k != "__case" { inner.vars[k] = Box(v, mutable: false) } }
            return try runValueBody(items, scope: inner, what: "an accessor", node: acc, needsValue: true)
        }
    }

    func instantiate(_ s: StructDecl, args: [(String?, MValue)], node: some SyntaxProtocol) throws -> MValue {
        return try withCall("\(s.name).init", node) {
            var fields: [String: MValue] = [:]
            for st in s.stored { if let ini = st.initial { fields[st.name] = try eval(ini, scope: globals) } }
            if s.inits.isEmpty {
                // Memberwise initialiser: stored properties in order; ones with a default may be omitted.
                var ai = 0
                for st in s.stored {
                    if ai < args.count && args[ai].0 == st.name { fields[st.name] = args[ai].1; ai += 1 }
                    else if st.initial == nil { throw refuse("memberwise init of \(s.name) missing \(st.name)", node) }
                }
                if ai != args.count { throw refuse("memberwise init of \(s.name): extra arguments", node) }
                return .strct(s.name, fields)
            }
            let matches = s.inits.filter { i in
                var ai = 0
                for p in i.signature.parameterClause.parameters {
                    let label: String? = p.firstName.tokenKind == .wildcard ? nil : p.firstName.text
                    if ai < args.count && args[ai].0 == label { ai += 1 } else if p.defaultValue == nil { return false }
                }
                return ai == args.count
            }
            guard matches.count == 1, let i = matches.first, let body = i.body else { throw refuse("init of \(s.name) by these labels", node) }
            let inner = Scope(parent: globals)
            try bindParams(i.signature.parameterClause.parameters, args: args, into: inner, node: node)
            let selfBox = Box(.strct(s.name, fields), mutable: true)
            inner.vars["self"] = selfBox
            for it in body.statements {
                // Inside an initialiser, a bare stored-property name assigns `self.<name>`.
                if case .expr(let e) = it.item, let inf = e.as(InfixOperatorExprSyntax.self), inf.operator.is(AssignmentExprSyntax.self),
                   let r = inf.leftOperand.as(DeclReferenceExprSyntax.self), s.stored.contains(where: { $0.name == r.baseName.text }),
                   inner.vars[r.baseName.text] == nil {
                    let v = try eval(inf.rightOperand, scope: inner)
                    guard case .strct(let tn, var f) = selfBox.value else { throw refuse("self", node) }
                    f[r.baseName.text] = v; selfBox.value = .strct(tn, f)
                    continue
                }
                let fl = try exec(it, scope: inner)
                if case .normal = fl { continue }
                if case .ret = fl { break }
                throw refuse("control flow in init", node)
            }
            guard case .strct(_, let f) = selfBox.value else { throw refuse("self", node) }
            for st in s.stored where f[st.name] == nil { throw refuse("init of \(s.name) leaves \(st.name) unset", node) }
            return selfBox.value
        }
    }
}

func compareVersions(_ a: [Int], _ b: [Int]) -> Int {
    for i in 0..<max(a.count, b.count) {
        let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
        if x != y { return x < y ? -1 : 1 }
    }
    return 0
}
