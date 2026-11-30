import Foundation
import SwiftIfConfig
import SwiftParser
import SwiftSyntax

// WHAT CANDOR KNOWS ABOUT A FILE WITHOUT THE COMPILER (typer lane T1b, DESIGN §1.4 rules 2 and 5): its `#if` regions
// evaluated with the PLAN's own configuration, the names its inactive regions declare, its conditional declarations and
// imports, its syntax call sites, and the quarantine around each compiler diagnostic. Read by `CompilerOracle`; nothing
// here runs a tool.

// MARK: - the plan's build configuration

/// A `BuildConfiguration` answering from the PLAN (defines, target, language mode, the modules it can import). Anything
/// the plan does not decide THROWS, and `armRegions` reads a throwing condition as `unknown`, never as false: an
/// unknown arm licenses nothing (DESIGN §1.4 rule 2, "arm activity is positive knowledge").
public final class PlanBuildConfiguration: BuildConfiguration {
    public struct Undecided: Error, CustomStringConvertible { public let what: String; public var description: String { what } }
    let defines: Set<String>
    let features: Set<String>
    let importable: Set<String>
    let os: String
    let arch: String
    let language: VersionTuple
    let compiler: VersionTuple
    /// Set when a condition asked something the plan does not decide (reset per clause by `armRegions`).
    public var undecided: [String] = []

    public init(defines: Set<String>, features: Set<String>, importable: Set<String>, os: String, arch: String,
                languageMode: String, compilerVersion: [Int]) {
        self.defines = defines; self.features = features; self.importable = importable
        self.os = os; self.arch = arch
        // `swift(>=…)` compares the EFFECTIVE language version, not the mode's spelling: a Swift 6 compiler in mode 5 is
        // 5.10, in mode 4.2 is 4.2, in mode 4 is 4.1.50, in mode 6 is the compiler's own version (measured: `swift(>=5.7)`
        // regions compiled in mode 5 were read inactive until this mapping, and the arm-contradiction check caught it).
        switch languageMode {
        case "4": self.language = VersionTuple(4, 1, 50)
        case "4.2": self.language = VersionTuple(4, 2)
        case "5": self.language = VersionTuple(5, 10)
        default: self.language = (Int(languageMode.split(separator: ".").first ?? "") ?? 0) >= 6
            ? VersionTuple(components: compilerVersion) : (VersionTuple(parsing: languageMode) ?? VersionTuple(5, 10))
        }
        self.compiler = VersionTuple(components: compilerVersion)
    }

    /// The configuration of one planned module: its `-D` flags (base defines, traits, settings), its enabled features,
    /// and every module it can import (its own dependencies, transitively, plus the SDK's and toolchain's).
    public static func forModule(_ m: PlannedModule, plan: TyperPlan, toolchain tc: TyperToolchain) -> PlanBuildConfiguration {
        var defs = Set<String>(), feats = Set<String>()
        var i = 0
        let f = m.swiftFlags
        while i < f.count {
            if f[i] == "-D", i + 1 < f.count { defs.insert(f[i + 1]); i += 2; continue }
            if f[i].hasPrefix("-D"), f[i].count > 2 { defs.insert(String(f[i].dropFirst(2))); i += 1; continue }
            if f[i] == "-enable-upcoming-feature" || f[i] == "-enable-experimental-feature", i + 1 < f.count {
                feats.insert(f[i + 1]); i += 2; continue
            }
            i += 1
        }
        let byName = Dictionary(plan.modules.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        var imp = tc.canImportModules, work = m.dependencies, seen = Set<String>()
        while let d = work.popLast() {
            guard seen.insert(d).inserted else { continue }
            imp.insert(d)
            work += byName[d]?.dependencies ?? []
        }
        imp.insert(m.name)
        return PlanBuildConfiguration(defines: defs, features: feats, importable: imp, os: tc.os, arch: tc.arch,
                                      languageMode: m.languageMode, compilerVersion: tc.compilerVersion)
    }

    func unknown(_ s: String) -> Undecided { undecided.append(s); return Undecided(what: s) }
    public func isCustomConditionSet(name: String) throws -> Bool {
        // `#if $Feature` asks the COMPILER whether it has a language feature (measured: `$RetroactiveAttribute` regions
        // were read inactive, and the arm-contradiction check caught it). The plan does not decide it.
        if name.hasPrefix("$") { throw unknown("compiler feature \(name)") }
        return defines.contains(name)
    }
    public func hasFeature(name: String) throws -> Bool {
        // An explicitly enabled feature is known; one the language mode might imply is not (the compiler's table).
        if features.contains(name) { return true }
        throw unknown("hasFeature(\(name))")
    }
    public func hasAttribute(name: String) throws -> Bool { throw unknown("hasAttribute(\(name))") }
    public func canImport(importPath: [(TokenSyntax, String)], version: CanImportVersion) throws -> Bool {
        guard case .unversioned = version else { throw unknown("canImport(\(importPath.map { $0.1 }.joined(separator: ".")), version)") }
        guard let top = importPath.first?.1 else { throw unknown("canImport()") }
        if importPath.count == 1, importable.contains(top) { return true }
        // Not in the planned or SDK set is NOT proof of absence (a clang submodule, a module map the list misses).
        throw unknown("canImport(\(importPath.map { $0.1 }.joined(separator: ".")))")
    }
    public func isActiveTargetOS(name: String) throws -> Bool {
        switch os {
        case "macOS": return name == "macOS" || name == "OSX"
        case "linux": return name == "Linux"
        default: throw unknown("os(\(name))")
        }
    }
    public func isActiveTargetArchitecture(name: String) throws -> Bool { name == arch }
    public func isActiveTargetEnvironment(name: String) throws -> Bool {
        if os == "macOS" || os == "linux" { return false }
        throw unknown("targetEnvironment(\(name))")
    }
    public func isActiveTargetRuntime(name: String) throws -> Bool {
        if name == "_ObjC" { return os == "macOS" }
        if name == "_Native" { return os != "macOS" }
        throw unknown("_runtime(\(name))")
    }
    public func isActiveTargetPointerAuthentication(name: String) throws -> Bool {
        if arch == "arm64e" { throw unknown("_ptrauth(\(name))") }
        return false
    }
    public func isActiveTargetObjectFileFormat(name: String) throws -> Bool {
        if os == "macOS" { return name == "MachO" }
        if os == "linux" { return name == "ELF" }
        throw unknown("objectFormat(\(name))")
    }
    public var targetPointerBitWidth: Int { 64 }
    public var targetAtomicBitWidths: [Int] { [8, 16, 32, 64, 128] }
    public var endianness: Endianness { .little }
    public var languageVersion: VersionTuple { language }
    public var compilerVersion: VersionTuple { compiler }
}

// MARK: - regions

public enum ArmState: String, Codable, Sendable { case active, inactive, unknown }

public struct SourceSpan: Codable, Hashable, Sendable {
    public var startLine: Int, startCol: Int, endLine: Int, endCol: Int
    public func contains(line: Int, col: Int) -> Bool {
        (line, col) >= (startLine, startCol) && (line, col) <= (endLine, endCol)
    }
}

public struct ArmRegion: Codable, Sendable {
    public var span: SourceSpan
    public var state: ArmState
    public var condition: String
    /// Why the plan could not decide it (empty unless `unknown`).
    public var undecided: [String]
}

/// A call site as candor's syntax sees it: the token the compiler's occurrence must sit on.
public struct SyntaxCallSite: Codable, Hashable, Sendable {
    public var line: Int, col: Int
    public var name: String
    /// `call` (a named callee), `init` (a type-named construction), `member` (a `.name` callee)
    public var form: String
    /// The base name is a parameter or local binding of an enclosing function or closure: the index records no locals.
    public var localCallee: Bool
    /// `member` form: the base is a bare local or parameter (`t.handler(…)`), or the compiler's `Builtin`; `call` form:
    /// `baseIsBuiltin` also marks the `type(of:)` special form.
    public var baseIsLocal: Bool = false
    public var baseIsBuiltin: Bool = false
    /// The whole call expression (rule 2(a) looks at every occurrence inside it).
    public var span: SourceSpan
}

public struct TyperFileFacts: Sendable {
    public var file: String
    public var regions: [ArmRegion]
    /// Every base name an INACTIVE or UNKNOWN region declares (functions, members, types, cases, accessors).
    public var inactiveNames: Set<String>
    /// Every `#if` clause's span, any state: rule 2(a)'s "lies in a conditional region".
    public var conditionalSpans: [SourceSpan]
    /// Modules imported only under a `#if`.
    public var conditionalImports: Set<String>
    public var callSites: [SyntaxCallSite]
    public var parseErrors: Bool

    public func arm(line: Int, col: Int) -> ArmRegion? {
        // The innermost region containing the position decides: inactive or unknown anywhere above wins over active.
        var worst: ArmRegion? = nil
        for r in regions where r.span.contains(line: line, col: col) {
            if worst == nil || rank(r.state) > rank(worst!.state) { worst = r }
        }
        return worst
    }
    private func rank(_ s: ArmState) -> Int { s == .active ? 0 : (s == .unknown ? 1 : 2) }
    public func isConditional(line: Int, col: Int) -> Bool { conditionalSpans.contains { $0.contains(line: line, col: col) } }
}

func typerSpan(_ n: some SyntaxProtocol, _ conv: SourceLocationConverter) -> SourceSpan {
    let s = n.startLocation(converter: conv), e = n.endLocation(converter: conv)
    return SourceSpan(startLine: s.line, startCol: s.column, endLine: e.line, endCol: e.column)
}

/// Base names a subtree declares (the inactive-arm half of rule 2(b)).
final class DeclaredNames: SyntaxVisitor {
    var names = Set<String>()
    override func visit(_ n: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: InitializerDeclSyntax) -> SyntaxVisitorContinueKind { names.insert("init"); return .visitChildren }
    override func visit(_ n: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind { names.insert("subscript"); return .visitChildren }
    override func visit(_ n: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        for b in n.bindings { if let p = b.pattern.as(IdentifierPatternSyntax.self) { names.insert(p.identifier.text) } }
        return .visitChildren
    }
    override func visit(_ n: EnumCaseElementSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: StructDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: ClassDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: EnumDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: ActorDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: AssociatedTypeDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    override func visit(_ n: MacroDeclSyntax) -> SyntaxVisitorContinueKind { names.insert(n.name.text); return .visitChildren }
    // A `callAsFunction`/`dynamicMember` subscript is found by name above; operators by their spelling.
}

final class RegionWalker: SyntaxVisitor {
    let conv: SourceLocationConverter
    let cfg: PlanBuildConfiguration
    var regions: [ArmRegion] = []
    var inactiveNames = Set<String>()
    var conditional: [SourceSpan] = []
    var conditionalImports = Set<String>()
    init(_ conv: SourceLocationConverter, _ cfg: PlanBuildConfiguration) { self.conv = conv; self.cfg = cfg; super.init(viewMode: .sourceAccurate) }

    override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
        var decided = false          // an earlier clause is known active: every later clause is inactive
        var unknownSoFar = false     // an earlier clause is unknown: every later one is unknown too
        var prior: [String] = []
        for clause in node.clauses {
            defer { if let c = clause.condition { prior.append(c.trimmedDescription) } }
            var state: ArmState
            var why: [String] = []
            if decided { state = .inactive }
            else if unknownSoFar { state = .unknown; why = ["an earlier clause is undecided"] }
            else if let cond = clause.condition {
                cfg.undecided = []
                let (s, _, diags) = IfConfigRegionState.evaluating(cond, in: cfg)
                if !cfg.undecided.isEmpty || diags.contains(where: { $0.diagMessage.severity == .error }) {
                    state = .unknown; why = cfg.undecided.isEmpty ? diags.map { $0.message } : cfg.undecided
                    unknownSoFar = true
                } else if s == .active { state = .active; decided = true } else { state = .inactive }
            } else { state = .active; decided = true }   // `#else` with no earlier clause active or unknown
            let sp = typerSpan(clause, conv)
            regions.append(ArmRegion(span: sp, state: state, condition: clause.condition?.trimmedDescription ?? "else(\(prior.joined(separator: " | ")))", undecided: why))
            conditional.append(sp)
            if let el = clause.elements {
                if state != .active {
                    let dn = DeclaredNames(viewMode: .sourceAccurate); dn.walk(el); inactiveNames.formUnion(dn.names)
                }
                let iv = ImportCollector(viewMode: .sourceAccurate); iv.walk(el); conditionalImports.formUnion(iv.modules)
            }
        }
        return .visitChildren
    }
}

final class ImportCollector: SyntaxVisitor {
    var modules = Set<String>()
    override func visit(_ n: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if let f = n.path.first { modules.insert(f.name.text) }
        return .skipChildren
    }
}

final class PatternNames: SyntaxVisitor {
    var names = Set<String>()
    override func visit(_ n: IdentifierPatternSyntax) -> SyntaxVisitorContinueKind { names.insert(n.identifier.text); return .skipChildren }
}

/// Every named callee: `f(…)`, `T(…)`, `x.m(…)`, `.m(…)`, trailing-closure calls included.
final class CallSiteWalker: SyntaxVisitor {
    let conv: SourceLocationConverter
    var sites: [SyntaxCallSite] = []
    var macroUses = 0
    init(_ conv: SourceLocationConverter) { self.conv = conv; super.init(viewMode: .sourceAccurate) }

    func locals(around node: some SyntaxProtocol) -> Set<String> {
        var out = Set<String>()
        var cur: Syntax? = Syntax(node)
        while let c = cur {
            if let f = c.as(FunctionDeclSyntax.self) {
                for p in f.signature.parameterClause.parameters { out.insert((p.secondName ?? p.firstName).text) }
            } else if let i = c.as(InitializerDeclSyntax.self) {
                for p in i.signature.parameterClause.parameters { out.insert((p.secondName ?? p.firstName).text) }
            } else if let cl = c.as(ClosureExprSyntax.self), let sig = cl.signature {
                if let ps = sig.parameterClause?.as(ClosureShorthandParameterListSyntax.self) { for p in ps { out.insert(p.name.text) } }
                if let pc = sig.parameterClause?.as(ClosureParameterClauseSyntax.self) {
                    for p in pc.parameters { out.insert((p.secondName ?? p.firstName).text) }
                }
            } else if let cb = c.as(CodeBlockItemListSyntax.self) {
                for item in cb {
                    if let v = item.item.as(VariableDeclSyntax.self) {
                        // Tuple patterns too: `let (reader, release) = …`.
                        for b in v.bindings { let pv = PatternNames(viewMode: .sourceAccurate); pv.walk(b.pattern); out.formUnion(pv.names) }
                    }
                    // A LOCAL type: constructing it is a reference to a local the index does not record.
                    if let d = item.item.as(StructDeclSyntax.self) { out.insert(d.name.text) }
                    if let d = item.item.as(ClassDeclSyntax.self) { out.insert(d.name.text) }
                    if let d = item.item.as(EnumDeclSyntax.self) { out.insert(d.name.text) }
                    if let d = item.item.as(ActorDeclSyntax.self) { out.insert(d.name.text) }
                    if let g = item.item.as(GuardStmtSyntax.self) { out.formUnion(boundNames(g.conditions)) }
                    // A LOCAL function (declared in a body, not a type): the index records no locals, its calls included.
                    if let lf = item.item.as(FunctionDeclSyntax.self) { out.insert(lf.name.text) }
                }
            } else if let i = c.as(IfExprSyntax.self) {
                out.formUnion(boundNames(i.conditions))
            } else if let w = c.as(WhileStmtSyntax.self) {
                out.formUnion(boundNames(w.conditions))
            } else if let f = c.as(ForStmtSyntax.self) {
                let pv = PatternNames(viewMode: .sourceAccurate); pv.walk(f.pattern); out.formUnion(pv.names)
            } else if let cc = c.as(CatchClauseSyntax.self) {
                out.insert("error")
                let pv = PatternNames(viewMode: .sourceAccurate); pv.walk(cc); out.formUnion(pv.names)
            } else if let sc = c.as(SwitchCaseSyntax.self) {
                let pv = PatternNames(viewMode: .sourceAccurate); pv.walk(sc.label); out.formUnion(pv.names)
            }
            cur = c.parent
        }
        return out
    }

    func boundNames(_ cs: ConditionElementListSyntax) -> Set<String> {
        var out = Set<String>()
        for c in cs {
            if let ob = c.condition.as(OptionalBindingConditionSyntax.self) {
                let pv = PatternNames(viewMode: .sourceAccurate); pv.walk(ob.pattern); out.formUnion(pv.names)
            } else if let mc = c.condition.as(MatchingPatternConditionSyntax.self) {
                let pv = PatternNames(viewMode: .sourceAccurate); pv.walk(mc.pattern); out.formUnion(pv.names)
            }
        }
        return out
    }

    // An attribute's arguments (`@attached(member, names: named(X))`) are not calls.
    override func visit(_ n: AttributeSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    // An `#if` condition (`canImport(X)`, `os(…)`, `swift(>=…)`) is not a call.
    override func visit(_ n: IfConfigClauseSyntax) -> SyntaxVisitorContinueKind {
        if let el = n.elements { walk(el) }
        return .skipChildren
    }

    override func visit(_ n: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let callee = n.calledExpression
        var tok: TokenSyntax? = nil, form = "call"
        if let d = callee.as(DeclReferenceExprSyntax.self) {
            tok = d.baseName; form = d.baseName.text.first?.isUppercase == true ? "init" : "call"
        } else if let m = callee.as(MemberAccessExprSyntax.self) {
            tok = m.declName.baseName; form = "member"
        } else if let g = callee.as(GenericSpecializationExprSyntax.self), let d = g.expression.as(DeclReferenceExprSyntax.self) {
            tok = d.baseName; form = "init"
        }
        if let t = tok {
            let l = t.startLocation(converter: conv)
            let isLocal = (form == "call" || form == "init") && (t.text.hasPrefix("$") || locals(around: n).contains(t.text))
            // `type(of:)` is a compiler special form, not a declaration.
            let isSpecialForm = form == "call" && t.text == "type" && n.arguments.first?.label?.text == "of"
            var site = SyntaxCallSite(line: l.line, col: l.column, name: t.text, form: form, localCallee: isLocal, span: typerSpan(n, conv))
            site.baseIsBuiltin = isSpecialForm
            if form == "member", let base = callee.as(MemberAccessExprSyntax.self)?.base?.as(DeclReferenceExprSyntax.self) {
                site.baseIsBuiltin = base.baseName.text == "Builtin"
                site.baseIsLocal = base.baseName.text.hasPrefix("$") || locals(around: n).contains(base.baseName.text)
            }
            sites.append(site)
        }
        return .visitChildren
    }
    override func visit(_ n: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind { macroUses += 1; return .visitChildren }
}

public func typerFileFacts(path: String, source: String, configuration: PlanBuildConfiguration) -> TyperFileFacts {
    let tree = Parser.parse(source: source)
    let conv = SourceLocationConverter(fileName: path, tree: tree)
    let rw = RegionWalker(conv, configuration); rw.walk(tree)
    let cw = CallSiteWalker(conv); cw.walk(tree)
    return TyperFileFacts(file: path, regions: rw.regions, inactiveNames: rw.inactiveNames, conditionalSpans: rw.conditional,
                          conditionalImports: rw.conditionalImports, callSites: cw.sites, parseErrors: tree.hasError)
}

// MARK: - quarantine (DESIGN §1.4 rule 5)

/// The quarantine around a diagnostic at (line, col): the OUTERMOST expression containing it, closures included — the
/// nearest enclosing statement of a function, accessor, initializer, `if`/`guard`/loop/`do` body that is NOT a closure's
/// own body. A diagnostic outside any body quarantines its whole top-level declaration or member.
public func quarantineSpan(tree: SourceFileSyntax, converter conv: SourceLocationConverter, line: Int, col: Int) -> SourceSpan? {
    let pos = conv.position(ofLine: line, column: col)
    guard let tok = tree.token(at: pos) else { return nil }
    // Measured (`quarantine-probe.swift`): one error inside a closure drops the WHOLE closure from the index, nested
    // closures and siblings included. So start above the OUTERMOST closure containing the diagnostic.
    var start = Syntax(tok)
    var cur: Syntax? = start
    while let c = cur {
        if c.is(ClosureExprSyntax.self) { start = c }
        cur = c.parent
    }
    cur = start
    var last: Syntax = start
    while let c = cur {
        if c.is(CodeBlockItemSyntax.self) || c.is(MemberBlockItemSyntax.self) { return typerSpan(c, conv) }
        last = c
        cur = c.parent
    }
    return typerSpan(last, conv)
}

/// `path:line:col: error:` lines from a compiler's stderr.
public func parseCompilerErrorLocations(_ stderr: String) -> [(file: String, line: Int, col: Int, message: String)] {
    var out: [(String, Int, Int, String)] = []
    for raw in stderr.split(separator: "\n") {
        guard let r = raw.range(of: ": error: ") else { continue }
        let head = raw[..<r.lowerBound]
        let parts = head.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count >= 3, let c = Int(parts[parts.count - 1]), let l = Int(parts[parts.count - 2]) else { continue }
        let file = parts[..<(parts.count - 2)].joined(separator: ":")
        out.append((file, l, c, String(raw[r.upperBound...])))
    }
    return out
}
