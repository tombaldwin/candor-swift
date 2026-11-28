// candor-swift — Pass A (declaration collection: units, field types, protocols, imports).
// Split out of main.swift (structural refactor, byte-identical output); see main.swift's header
// for the engine architecture overview.

import Foundation
import SwiftSyntax
import CandorCore

// ════════════════════════════════════════════════════════════════════════════════════════════════
// Pass A — declarations: units, field types, protocols, conformers, imports
// ════════════════════════════════════════════════════════════════════════════════════════════════

struct FnInfo {
    var qual: String          // FULLY-QUALIFIED nested path: "Outer.Inner.name" / "Type.name" / "name".
                              // Full path (not just the immediate enclosing type) so two same-named
                              // NESTED types — `A.Backend.store` and `B.Backend.store` — are DISTINCT
                              // symbols instead of collapsing to one `Backend.store` whose effect set is
                              // the UNION of both bodies (which fabricates the effectful sibling's effect
                              // onto the pure one — a fabrication, the precision failure; the Kingfisher MemoryStorage/
                              // DiskStorage sweep). Top-level types have a single-element type stack, so
                              // qual == simpleQual there — non-nested code is byte-identical.
    var simpleQual: String = ""   // the immediate "Type.name" form — receivers resolve to SIMPLE type
                                  // names, so call edges are matched simple→full through `qualBySimple`.
    var enclosingTypePath: String?    // FULL nested path of the enclosing type (for precise sibling edges)
    /// SOUNDNESS R951 — the GENERIC ARGUMENTS spelled in each parameter's type, flattened (`Tiny<Noisy>`,
    /// `Tiny<Noisy>.Storage`, `[Noisy]`, `Noisy?`, `[K: Noisy]` all give `Noisy`): the instantiation a
    /// comparison operator on that parameter runs the witnesses of. See `genericArgumentNames`.
    var paramTypeArgs: [String: [String]] = [:]
    /// ⟨0.23⟩ `typeSurface.returns` — the PLAIN NOMINAL return type AS SPELLED (`Client`, `Sync.Client`),
    /// or nil for a wrapper/tuple/function/opaque return, which must not publish its payload. Left
    /// UNRESOLVED here: turning the spelling into a fully-qualified type is a module-wide question
    /// (`Client` inside `enum Sync` means `Sync.Client`), so the Driver resolves it against the declared
    /// type paths with `enclosingTypePath` as the lookup scope.
    var retBoundTypeSpelling: String? = nil
    /// ⟨0.40⟩ `typeSurface.returnsProtocol`: the ONE protocol a declared `-> any P` / `-> some P` (`& Sendable`
    /// allowed) result names, as spelled. A bare `-> P` arrives through `retBoundTypeSpelling` and is moved
    /// here by the Driver once it is known to resolve to a protocol.
    var retProtocolSpelling: String? = nil
    /// SOUNDNESS R1270 — for a two-parameter function whose BOTH operands are the type it answers for, that type:
    /// a member's enclosing type (written `Self` or its own name), or a free function's one operand type. nil for
    /// anything that cannot answer `T op T` for EVERY `T` value — a different right-hand type, an own generic
    /// parameter, a `where` clause on the function or its extension, a written instantiation. See `selfOperandType`.
    var opOperandR1270: String? = nil
    /// SOUNDNESS R1270 (witness side) — a member whose two operands are BOTH written as its own type (`Self` or its
    /// name, any generic arguments, any `where` clause): the only shape that can be a `==`/`<` WITNESS. A declared
    /// `static func == (lhs: S, rhs: Int)` is not, and must not stand in for `S`'s synthesized one.
    var opSelfOperandsLooseR1270 = false
    var isOverride = false   // R1105 audit — declared `override` (the implicit-`self` dispatch arm edges only these)
    /// SOUNDNESS R1499 — reachable by Objective-C dynamic dispatch (`@objc`, `@IBAction`, `dynamic`, or a member of an
    /// `@objcMembers` type): an `AnyObject`-typed receiver can call it with no `override` in sight.
    var isObjcR1499 = false
    /// SOUNDNESS R1526 — a SUBSCRIPT's parameter types as written (`Index`, `Range<Index>`), so the collection witness
    /// set can tell `subscript(position: Index)` from `subscript(column: String)`. nil for every other unit.
    var subscriptParamsR1526: [String]? = nil
    /// SOUNDNESS R2034 / R2043 — a SUBSCRIPT's argument labels (nil = unlabelled) and whether each parameter has a default.
    var subscriptLabelsR2043: [(label: String?, hasDefault: Bool)]? = nil
    var paramSig: [(type: String?, hasDefault: Bool, variadic: Bool)] = []  // ordered param signature for
                                      // PARAM-TYPE overload resolution: distinguishes same-name overloads
                                      // (`compare(_:Date)` vs `compare(_:DateComparisonType)`), including the
                                      // same-arity ones arity/labels can't tell apart. `variadic` (a trailing
                                      // `T...`) lifts the arg-count upper bound (`run(_:String,_:Binding?...)`).
    var loc: String
    var params: [String: String] = [:]       // param name -> type name (concrete)
    var paramDeclTypes: [String: TypeSyntax] = [:]   // SOUNDNESS R992 — each parameter's written type
    var paramLabels: [String] = []                   // SOUNDNESS R999 — external label per position (`_` = none)
    var genericParamNames: Set<String> = []          // SOUNDNESS R999 — the function's OWN generic parameters
    var paramNames: Set<String> = []         // EVERY parameter name, whatever its type resolved to. `params`
                                             // and its five siblings each hold the subset they could type, so
                                             // none of them — nor their union — is the signature. A body
                                             // binder that shadows a parameter is a shadow, so the locator
                                             // pre-pass needs the WHOLE list (see prescanLocatorMoves).
    var fnTypedParams: Set<String> = []      // params of function type
    var fnTypedParamIndex: [String: Int] = [:] // fn-typed param name -> position
    /// SOUNDNESS R1009 — the `@autoclosure` subset of `fnTypedParams`. Its argument is an EXPRESSION written at
    /// the call site, so the caller's own walk already charges it lexically; invoking the parameter is not an
    /// opaque callback (see CallCollector's fn-typed invocation arm).
    var autoclosureParams: Set<String> = []
    /// R178 — EVERY parameter's position, not just the fn-typed ones. `fnTypedParamIndex` is what
    /// callback-flow resolves a deferred invocation with, and the Driver has to be able to move an
    /// ALIAS-typed param (`_ c: Cb`) into `fnTypedParams` after the cross-file alias closure is known.
    /// Moving it without its position would downgrade the answer from "resolved from the call sites" to
    /// a bare `Unknown` — sound, but a precision loss the DeclCollector would not have taken had it
    /// known, and the whole point of the completion is that the two spellings end up identical.
    var paramIndex: [String: Int] = [:]
    /// Params declared `some P` — opaque, so the CALLER monomorphizes and the local conformers are NOT
    /// this receiver's candidate witnesses. Recorded so the Driver's CHA arm can skip them while every
    /// other use of the type (classifier, §2 dep join) proceeds normally.
    var opaqueParams: Set<String> = []
    /// Params whose ELEMENT type is monomorphized: `[some P]`, and `[T]` under a `<T: P>` bound. Unlike a
    /// bare `T` param (whose type name resolves to nothing) the element IS resolved to the bound below, so
    /// a `for x in p` / `p.forEach { $0 … }` binder inherits a protocol name for which the CALLER picked a
    /// single conformer — the same monomorphized receiver `opaqueParams` covers, one container out.
    var opaqueArrayParams: Set<String> = []
    /// SOUNDNESS R532 — THIS FUNCTION'S OWN GENERIC PARAMETERS, EACH MAPPED TO ITS BOUND: `<T: Handler>`
    /// and `where T: Handler` alike (both forms are unioned at the one site that builds this, so the two
    /// spellings cannot drift). It exists because ⟨0.39⟩ turned a receiver's SPELLED type name into a
    /// WIRE KEY, and a generic parameter is a name that is NOT a type. `params` records the spelling
    /// (`T`) — until the rung nothing published it, which is why `opaqueArrayParams`' doc four lines up
    /// could say a bare `T` param "resolves to nothing" and be right. It no longer is: the published key
    /// `<dep pkg>#T.<member>` names a type the owning package does not have (the
    /// `DepLib#String.lowercased` class the rung's own commit message names) AND it costs the charge,
    /// because no producer can publish under a key spelled from the CONSUMER's type-parameter name.
    var genericBounds: [String: String] = [:]
    var protoParams: [String: String] = [:]  // param name -> local protocol name
    /// SOUNDNESS R1677 — A BOUND IS A SET. `genericBounds` is single-valued (one protocol per generic parameter: the first member of a
    /// composition, the LAST `where` requirement), so a call to any OTHER required protocol's member was dropped. These carry the REST:
    /// `genericBoundExtras[D]` is every non-marker protocol `D` requires except the one `genericBounds[D]` names (the enclosing type's
    /// declaration/extension requirements included), and `paramExtraProtos[p]` is the same set for a PARAMETER's own declared type
    /// (`d: D`, `repeat each D`, `d: some P & Q`, `d: any P & Q`). CallCollector asks each one as an ADDITIONAL dispatch owner beside the
    /// primary: the Driver's `protoOrSuperDeclares` guard skips a protocol that does not declare the member.
    var genericBoundExtras: [String: [String]] = [:]
    var paramExtraProtos: [String: [String]] = [:]
    /// SOUNDNESS R1706 — `extension P where Self: Q` (or a method's own `where Self: Q`): inside it `self` / `Self` IS a `Q` too, so a
    /// member only `Q` declares (`Self.nameMap`, `self.q()`) is a requirement dispatch on `Q`. `Self`'s only name is the enclosing type
    /// `P`, so the Driver's dispatch gate (`protoOrSuperDeclares(P, member)`) dropped it with no edge and no `Unknown`.
    var selfExtrasR1706: [String] = []
    /// SOUNDNESS R866 — a parameter spelled as a protocol COMPOSITION (`_ t: any PSub & Sendable`) -> EVERY
    /// member the composition names, local or not. `typeName` answers nil for a composition, and
    /// `protoParams` keeps only the LOCALLY-declared members, so a composition whose callee lives on a
    /// DEPENDENCY's protocol bound nothing and `t.go()` was dropped with no key and no `Unknown`. Read only
    /// by CallCollector's additive composition arm (see `compositionParams` there).
    var compositionParams: [String: [String]] = [:]
    /// SOUNDNESS R563 — a METATYPE parameter (`_ t: P.Type`) -> the type it is a metatype OF (`P`).
    ///
    /// `typeName`/`parameterTypeName` have no `MetatypeTypeSyntax` case, so `t` reaches `params` as
    /// NOTHING at all — and that is the right answer for every other consumer, which asks what a
    /// receiver's INSTANCE type is. `t.make(v)` is a call on the METATYPE, so it needs the base name
    /// and must not be confused with an instance of it. Recorded in its own map for that reason rather
    /// than by widening `typeName`, which would make `t` look like a `P`-typed value to seven other
    /// consumers and could union conformer instance methods onto a metatype receiver.
    var metatypeParams: [String: String] = [:]
    /// SOUNDNESS R585 (b6) — a parameter typed `[X.Type]`, so a `for t in ts` binder over it can be
    /// typed. The metatype twin of `arrayParams`.
    var metatypeArrayParams: [String: String] = [:]
    /// SOUNDNESS R615 — a parameter typed `[K: X.Type]`, so `if let t = d[k] { t.m() }` can be typed. The
    /// metatype twin of `dictParams`.
    var metatypeDictParams: [String: String] = [:]
    var arrayParams: [String: String] = [:]  // param name -> ELEMENT type (a `[T]` param, for `for x in p`)
    var arrayParamsNested: [String: String] = [:]  // R278 — `[[T]]` param -> INNER element `T`
    var dictParams: [String: String] = [:]   // param name -> VALUE type (a `[K: V]` param, for `for (k,v)`)
    var tupleParams: [String: [String: String]] = [:]  // param -> tuple element types (`p.0`/`p.c`)
    var body: Syntax?
    var enclosingType: String?
    /// SOUNDNESS R265 — THE EFFECTIVE ACCESS LEVEL of this declaration, one of
    /// `private`/`fileprivate`/`internal`/`package`/`public`/`open`. Swift's unqualified lookup stops at
    /// the type scope only when the member is VISIBLE at the call site; the three member arms in
    /// `Driver.swift` had no visibility information at all and claimed the call regardless, so a `private`
    /// member shadowed an effectful module-scope function that Swift really binds and really runs.
    ///
    /// EFFECTIVE, not "as written": a member's own modifier is capped by every enclosing type/extension it
    /// is nested in (`public func` inside an `internal class` is internal), and a member with NO modifier
    /// inside an `internal extension`/`public extension` takes the extension's level, which is the one
    /// place Swift does propagate. `accessStack` (parallel to `typeStack`) carries the enclosing chain.
    var access: String = "internal"
    var isMain: Bool = false
    var isAccessor: Bool = false   // a computed-property/observer/lazy-init body (spec 0.5 unitKind)
    // the synthetic `<main>` unit for a file's TOP-LEVEL executable statements (Swift allows executable
    // statements directly at file scope in main.swift / script files). Emits `unitKind: "initializer"`
    // (spec §2 recommended value; the JVM engine's `<clinit>` uses the same kind) — the top level runs
    // once, like a static initializer. Distinct from `isAccessor` so it is NOT relabelled "accessor".
    var isTopLevel: Bool = false
    var uppercaseAttrs: [String] = []   // capitalized @-attributes (a `@SomeBuilder` result-builder candidate)
    // self's ELEMENT type when this method lives in a COLLECTION extension with an element bound
    // (`extension Array where Element: Saveable` → "Saveable") — so a bare `forEach { $0.method() }`
    // over `self` types `$0` and dispatches (the conditional-conformance vein, R28).
    var selfElementType: String? = nil
    // ⟨0.33.1⟩ Declared inside a `#if` CONDITIONAL-COMPILATION block (any condition — `os(Windows)`,
    // `DEBUG`, `canImport(…)`, with or without an `#else`). The syntactic scan has no build
    // configuration and reads BOTH/ALL clauses of every `#if` unconditionally (SwiftSyntax's default
    // visitor descends into an `IfConfigDeclSyntax` whichever way the condition would actually
    // resolve), so a declaration living in one clause is exactly as visible here as an unconditional
    // one — but it may not exist AT ALL in the build this scan's caller ships. See the SHADOW note at
    // Driver.swift's `localFreeFnBaseNamesByModule`/`conditionalOnlyFreeFnNamesByModule`: a bare-name
    // κ heuristic (`getenv`) must not be permanently shadowed by a same-named declaration that only
    // exists on a platform this scan cannot pin.
    var isConditionallyCompiled: Bool = false
    /// R61 — a bodyless func declared via DIRECT C-SYMBOL LINKAGE (`@_silgen_name("system")`,
    /// `@_extern(c, "name")`): the compiler wires the call straight to a native symbol, so there is no
    /// Swift body for this scan to see. `body` is nil for one other reason too (a protocol requirement),
    /// which must NOT be treated the same way — a requirement's call sites already get an honest
    /// `dispatch:` from the bounded-CHA machinery, and flagging every bodyless unit here would double that
    /// disclosure (or worse, fire on requirements no fixture ever exercises). Gating on this specific,
    /// rare, deliberately-written attribute keeps the blast radius to exactly the FFI shape it names: the
    /// symbol string from the attribute when present, else the Swift-side function name as a fallback so
    /// `native:<x>` is never empty. See `Driver.swift`'s `guard let body = f.body else { continue }`.
    var ffiNative: String? = nil
}

// Collects the expression of every explicit `return <expr>` inside a body (Finding 1: pinning a function's
// concrete returned iterable type). Does NOT descend into nested closures/functions — a `return` there
// belongs to that inner scope, not the function whose concrete result type we're resolving.
/// True when a `let`/`var` sits at FILE SCOPE, i.e. is a real module global rather than a local.
///
/// Swift allows executable statements at file scope, so a binding inside a top-level `if`/`for`/`while`
/// block is lexically outside any type while being an ordinary LOCAL of that block. Registering those as
/// globals minted a unit named after a local — candor-swift's own `main.swift` has `let pipe = Pipe()`
/// three blocks deep inside `if wantWorkspace { for … { … } }`, and the report carried a global `pipe`
/// with `Ipc` that no module-level `pipe` exists to justify. Global units are keyed by bare name, so such
/// a phantom is also a magnet: any bare read of that name anywhere in the module resolves to it.
///
/// At true file scope the parent chain is VariableDecl -> CodeBlockItem -> CodeBlockItemList -> SourceFile.
/// Any `CodeBlockSyntax` or closure on the way up means a nested block, so: a local.
func isFileScopeBinding(_ node: VariableDeclSyntax) -> Bool {
    var p: Syntax? = node.parent
    while let cur = p {
        if cur.is(SourceFileSyntax.self) { return true }
        if cur.is(CodeBlockSyntax.self) || cur.is(ClosureExprSyntax.self) { return false }
        p = cur.parent
    }
    return false
}

final class ReturnExprWalker: SyntaxVisitor {
    var exprs: [ExprSyntax] = []
    override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
        if let e = node.expression { exprs.append(e) }
        return .visitChildren
    }
    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}

/// A control character — cannot occur in a Swift identifier, so it round-trips a JOINED list of protocol
/// names through the single-`String`-valued `protoParams`/`protoTyped` maps without a false split/merge.
/// Used for a protocol COMPOSITION parameter (`_ x: A & B`), which needs to try EACH composed protocol at
/// a member-dispatch call site rather than pick one. Reusing the existing single-name map (instead of
/// adding a parallel `[String: [String]]`) means the composition case gets `protoTyped`'s entire
/// shadow-save/clear discipline for FREE — every rebind/scope site that already invalidates a stale
/// `protoTyped[name]` invalidates this exactly the same way, because as far as those sites are concerned
/// it is still just a `String`. The five OTHER consumers of `protoTyped` (the closure-iterator, if-let
/// unwrap, property-read, operator-dispatch and stringification paths) do not split on this separator, so
/// a composition-typed name flowing through them resolves to nothing (this joined string matches no real
/// protocol) — an inert no-op, not a fabrication, and a named residual rather than a silent gap.
let protoCompositionSep: Character = "\u{1}"

/// SOUNDNESS R1044 — see `DeclCollector.genericReturnArg`.
struct GenericReturnArg: Equatable {
    let positions: [Int]
    let labels: [String?]
}

/// SOUNDNESS R1009 — is a parameter's written type `@autoclosure …` (through any other attribute or specifier)?
func isAutoclosureType(_ t: TypeSyntax) -> Bool {
    guard let att = t.as(AttributedTypeSyntax.self) else { return false }
    if att.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "autoclosure" }) {
        return true
    }
    return isAutoclosureType(att.baseType)
}

/// The composed protocol names of a param typed `A & B` / `any A & B` / `(A & B)?` (peeling the same
/// Optional/attribute/`some`/`any` wrappers `typeName` peels), or nil for anything else — including a
/// composition where SOME element doesn't resolve to a plain name, which is left alone rather than
/// guessed at (the safe direction: the caller falls through to the existing, unchanged silent-pure path
/// for a type this cannot parse the way it can already parse `A & B`).
func compositionTypeNames(_ t: TypeSyntax) -> [String]? {
    let t = desugaredType(t)   // R976
    if let opt = t.as(OptionalTypeSyntax.self) { return compositionTypeNames(opt.wrappedType) }
    if let att = t.as(AttributedTypeSyntax.self) { return compositionTypeNames(att.baseType) }
    if let some = t.as(SomeOrAnyTypeSyntax.self) { return compositionTypeNames(some.constraint) }
    guard let comp = t.as(CompositionTypeSyntax.self) else { return nil }
    let names = comp.elements.compactMap { typeName($0.type).name }
    return names.count == comp.elements.count ? names : nil
}

/// SOUNDNESS R859 — the names a file spells after `any` (each element of an `any A & B` composition too).
/// Swift admits only a protocol there, so membership is the source's own word that the name is an
/// abstraction. Function BODIES are walked as well as signatures (`let xs: [any P] = …`), which is why
/// this is its own full-tree visitor rather than a DeclCollector hook — that one skips bodies.
final class ExistentialSpellingCollector: SyntaxVisitor {
    private(set) var found: Set<String> = []
    var specifier = "any"
    static func names(in tree: some SyntaxProtocol, specifier: String = "any") -> Set<String> {
        let v = ExistentialSpellingCollector(viewMode: .sourceAccurate)
        v.specifier = specifier   // SOUNDNESS R706 (residual) — `some P` is the same explicit protocol spelling
        v.walk(tree)
        return v.found
    }
    override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
        guard node.someOrAnySpecifier.text == specifier else { return .visitChildren }
        let elems: [TypeSyntax] = node.constraint.as(CompositionTypeSyntax.self)
            .map { $0.elements.map { $0.type } } ?? [node.constraint]
        for t in elems {
            guard let n = typeName(t).name else { continue }
            found.insert(n)
            if let last = n.split(separator: ".").last { found.insert(String(last)) }
        }
        return .visitChildren
    }
}

/// SOUNDNESS R915 (B) — follow a DOTTED member-alias spelling to what it names: `typealias Observers =
/// AnyObserver<Element>.s` gives `AnyObserver.s`, and `s` is itself `AnyObserver`'s member alias for `Bag`.
/// Stops at the first spelling that is not an `Owner.alias` pair; bounded.
func resolveMemberAliasChain(_ u: String, _ aliases: [String: [String: String]]) -> String {
    var cur = u, hops = 0
    while hops < 8, let dot = cur.lastIndex(of: ".") {
        let owner = String(cur[..<dot]), leaf = String(cur[cur.index(after: dot)...])
        let ownerLeaf = owner.split(separator: ".").last.map(String.init) ?? owner
        guard let next = aliases[ownerLeaf]?[leaf], next != cur else { break }
        cur = next; hops += 1
    }
    return cur
}

/// SOUNDNESS R915 (B) — the spelling a resolved member alias is RECORDED under, in this engine's convention:
/// a type declared nested is keyed by its SIMPLE name (`Source`, whose units are `Source.yield`), so a dotted
/// result whose leaf is a local type is recorded as the leaf — the spelling the release reached it by. A
/// dotted spelling only an `extension A.B` declares stays dotted; anything else is not an answer (nil).
func memberAliasRecordable(_ u: String, _ localTypes: Set<String>) -> String? {
    guard u.contains(".") else { return u }
    let leaf = u.split(separator: ".").last.map(String.init) ?? u
    if localTypes.contains(leaf) { return leaf }
    return localTypes.contains(u) ? u : nil
}

final class DeclCollector: SyntaxVisitor {
    /// SOUNDNESS R1416 — accessor units (computed property / subscript) declared `open`. Their `FnInfo.access` stays
    /// the R265 default, which the visibility arms read, so openness is recorded beside it rather than through it.
    var openMemberQuals: Set<String> = []
    var file: String
    var converter: SourceLocationConverter
    var fns: [FnInfo] = []
    var fields: [String: [String: (name: String?, isFunction: Bool)]] = [:] // Type -> field -> info
    /// SOUNDNESS R1492 — the same facts keyed by the declaring type's FULL PATH (`_RSA.Signing.PrivateKey`), written
    /// beside every `fields` write. `fields` keys a declaration by its SIMPLE name (`PrivateKey`) and an `extension
    /// _RSA.Signing.PrivateKey { … }` by the DOTTED spelling, so a method in the extension read `self.backing` against
    /// a key that held none of the declaration's stored properties: the hop kept the outer type and the call was
    /// dropped (swift-crypto's RSA `self.backing.signature(…)`). The Driver unions the dotted paths into `fields`.
    var fieldsByPath: [String: [String: (name: String?, isFunction: Bool)]] = [:]
    /// SOUNDNESS R1498 — a stored property of TUPLE type: `Type -> field -> slot ("0", "1", label) -> element type`
    /// (`tupleElements`). `fields` records no name for a tuple, so `l.tup.0.eff()` resolved against nothing. Keyed by
    /// the simple name and, as `fieldsByPath`, by the full path.
    var fieldTupleElemR1498: [String: [String: [String: String]]] = [:]
    /// SOUNDNESS R1498 — fn leaf -> its declared TUPLE return's slots; `nil` = two declarations disagree (never guess).
    var returnTupleTmpR1498: [String: [String: String]?] = [:]
    /// SOUNDNESS R1499 — every inherited type a declaration SPELLS, with its position: `first` is the first entry of a
    /// type DEFINITION's clause (the only place Swift admits a superclass), `generic` when it carries `<…>`. An
    /// extension's entries are never `first`. Read by the Driver's `platformRootedClassesR1499`.
    var inheritSpellingsR1499: [String: [(name: String, first: Bool, generic: Bool)]] = [:]
    var objcMembersTypesR1499: Set<String> = []
    /// SOUNDNESS R1499 — every property NAME a type context here declares (annotated or not, stored or computed).
    var memberVarNamesR1499: Set<String> = []
    /// SOUNDNESS R1492 — `protocol -> associatedtype -> its single nominal bound` (`associatedtype K: KP`).
    var assocTypeBounds: [String: [String: String]] = [:]
    /// SOUNDNESS R1492 — a stored property spelled `Param.Assoc` where `Param` is a generic parameter of the
    /// declaring type (`private var backing: Parameters.BackingPrivateKey`). Resolved in the Driver once every
    /// file's generic bounds and associated-type bounds are merged.
    var assocMemberFields: [(ty: String, path: String, field: String, param: String, assoc: String)] = []
    /// SOUNDNESS R1515 — a stored property spelled `G.Assoc`, `G.Assoc?` or `[G.Assoc]` (`var iterator: Base.Iterator`),
    /// G a single identifier: which generic parameter (of this type or an ENCLOSING one) it is resolved against is
    /// decided by the CallCollector, which knows the lexical path. `wrap` is "", "?" or "[]".
    var assocFieldsR1515: [(ty: String, path: String, field: String, param: String, assoc: String, wrap: String)] = []
    /// R1492 — also key a field fact by the full path (a nested declaration), so `extension A.B.T` finds it.
    /// SOUNDNESS R1505 — the one type every element of an array literal constructs (`[A(), A(x: 1)]` -> `A`), or nil.
    static func uniformCtorElementR1505(_ arr: ArrayExprSyntax) -> String? {
        var t: String? = nil
        for el in arr.elements {
            guard let call = el.expression.as(FunctionCallExprSyntax.self),
                  let ctor = call.calledExpression.as(DeclReferenceExprSyntax.self),
                  ctor.baseName.text.first?.isUppercase == true else { return nil }
            if let t0 = t, t0 != ctor.baseName.text { return nil }
            t = ctor.baseName.text
        }
        return t
    }
    private func r1492Path(_ ty: String, _ path: String) -> Bool { !CallCollector.r1492POff && path != ty && path.contains(".") }
    /// R1513 — the same predicate for the tables R1492 left keyed by the simple name only (closure fields, member returns).
    private func r1513Path(_ ty: String, _ path: String) -> Bool { !CallCollector.r1513ROff && path != ty && path.contains(".") }
    /// SOUNDNESS R1513 — the owner (as `typeGenericParamNamesAI` keys it: the declaration's SIMPLE name) of a
    /// `returnDecls` key written under a nested declaration's FULL path. `returnDeclKeyOwner` splits at the
    /// first dot, which names the outermost type for a path key.
    var returnDeclPathOwnerR1513: [String: (owner: String, path: String, member: String)] = [:]
    private func setFieldR1492(_ ty: String, _ path: String, _ name: String, _ v: (name: String?, isFunction: Bool)) {
        fields[ty, default: [:]][name] = v
        if r1492Path(ty, path) { fieldsByPath[path, default: [:]][name] = v }
        if let n = v.name, !v.isFunction {
            let gens = typeStack.flatMap { typeGenericParamNames[$0] ?? [] }.sorted().joined(separator: ",")
            identProbe("IDF\t\(file)\t\(path)\t\(name)\t\(n)\t\(gens)")
        }
    }
    /// SOUNDNESS R585 (b4) — `type -> field -> the type whose METATYPE the field holds`.
    var fieldMetatypes: [String: [String: String]] = [:]
    /// SOUNDNESS R585 (b6) — `type -> field -> the ELEMENT type of a `[X.Type]`-typed field.`
    var fieldMetatypeArrayElem: [String: [String: String]] = [:]
    var typeGenericBounds: [String: [String: String]] = [:]  // Type -> its generic param -> protocol bound
    /// SOUNDNESS R1463 — the bounds the type DECLARATION states (`<T: P>` and its own `where T: P`), never an
    /// extension's: `typeGenericBounds` merges every extension's `where T == X` type-wide, last writer winning, so two
    /// constrained extensions (`where Inner == AnyDisposable` / `where Inner == CompositeDisposable`) would type each
    /// other's members. Read for a stored element type and, with the method's OWN extension clause, for a parameter.
    var typeDeclGenericBounds: [String: [String: String]] = [:]
    /// SOUNDNESS R1677 — `typeDeclGenericBounds`' ALL-protocols twin: every non-marker protocol the DECLARATION requires of a parameter, in order.
    var typeDeclGenericBoundsAllR1677: [String: [String: [String]]] = [:]
    // Type -> the RAW generic parameter names its own declaration introduces (`struct Box<T>` -> {"Box":
    // {"T"}}), recorded regardless of whether a bound is known yet. A conditional-conformance extension
    // (`extension Box: Greeter2 where T: Greeter2`) supplies the BOUND for a param the type declaration
    // already named, and — because DeclCollector is a single top-to-bottom pass per file — the extension
    // is frequently visited AFTER a field of that same param type has already been resolved (as here: the
    // struct's `let value: T` field sits above the extension in the fixture that found this), or lives in
    // a DIFFERENT file entirely. This set is what lets the field-resolution branch below tell "an
    // as-yet-unbound generic param of THIS type" (defer, see `unresolvedGenericFields`) from "a genuine
    // forward/unresolvable type reference" (leave alone, unchanged behavior).
    var typeGenericParamNames: [String: Set<String>] = [:]
    /// R243 — Type -> the generic params a SAME-TYPE requirement binds to a FUNCTION TYPE
    /// (`extension Gen where F == (Int) -> Bool`, or that requirement written on a member). A field typed
    /// by such a param HOLDS A CALLABLE, so invoking it must disclose exactly as a directly-typed closure
    /// property does. `typeGenericBounds` cannot carry it: a function type has NO NAME — the same hole
    /// R178 found one level down for `typealias` — which is why the whole shape read silent. Driver
    /// retypes the deferred field to `(nil, true)` once every file's clauses are merged.
    var typeGenericFnParams: [String: Set<String>] = [:]
    // A stored field whose type is its enclosing type's OWN generic parameter, recorded with NO bound
    // resolved at declaration time — deferred here so Driver can retry once every file's extensions
    // (same file, later; or a different file, any order) have contributed their `where` clauses to the
    // merged `typeGenericBounds`. Mirrors `staticFactoryFields`'s exact two-phase shape one level down.
    var unresolvedGenericFields: [(ty: String, field: String, param: String)] = []
    /// SOUNDNESS R2037 / R2046 — a stored property spelled `T!` (implicitly unwrapped). `typeName` names nothing for the IUO node
    /// (R534 kept the peel to parameters on purpose: typing a `UIImageView!` field turned four disclosed Kingfisher rows into
    /// absences), so the field is recorded untyped and `self.f.m()` keeps the OUTER base's type: a local `m` of the enclosing type
    /// answers it (`NBench.run` binding itself) or nothing does. Recorded here with the WRAPPED name; the Driver types the field
    /// only when that name is a type or protocol THIS scan declares, so the platform population R534 measured is untouched.
    var iuoFieldsR2046: [(ty: String, path: String, field: String, wrapped: String)] = []
    /// SOUNDNESS R2047 floor — `Type.name` of every STORED property this file declares, typed or not (`fields` records only typed ones).
    var storedNamesR2047: Set<String> = []
    /// SOUNDNESS R2045 — `Type.name` of every STATIC member: an implicit `.x` in a case pattern can only be one of these (or a case).
    var staticMembersR2045: Set<String> = []
    /// SOUNDNESS R1896 — an unannotated stored property initialised by a path-qualified constructor spelling, undecided until the merge.
    var ctorPathFieldsR1896: [(ty: String, path: String, field: String, spelled: String, file: String)] = []
    /// SOUNDNESS R1044 residual — THE INSTANTIATION OF A LOCAL GENERIC TYPE (see `LocalGenericFacts`). Per file;
    /// merged, and poisoned where two declarations disagree, by the Driver.
    var lgOrder: [String: [String]?] = [:]                                  // Type -> its generic params, in order
    var lgMemberReturns: [(ty: String, leaf: String, param: String?)] = []  // every member's bare-generic return
    var lgFieldParams: [(ty: String, field: String, param: String)] = []    // `let v: V` / `var v: V?`
    var lgInits: [(ty: String, shape: LocalGenericInit)] = []               // explicit and memberwise inits
    var lgReturnArgs: [String: [String]?] = [:]                             // leaf -> `-> Box<E>`'s direct args
    var lgAssocNames: Set<String> = []                                      // every protocol's associated types
    var assocTypesByProtocolR1938: [String: Set<String>] = [:]             // SOUNDNESS R1938 LS — protocol path -> its associated types
    /// Fields whose recorded type is MONOMORPHIZED rather than erased: a field typed as the enclosing
    /// type's generic param (`struct Pipe<T: Saver> { var item: T }` — resolved to `Saver` below), or one
    /// spelled `some P`. Whoever instantiates `Pipe` picks the single conforming type, so the conformers
    /// visible here are not this field's candidate witnesses. Consumed only by the Driver's CHA arm.
    var opaqueFields: [String: Set<String>] = [:]         // Type -> field names
    /// SOUNDNESS R1677 — Type -> field -> (the generic parameter the field is typed by, the rest of a COMPOSITION-typed field's protocols).
    var fieldBoundSpecR1677: [String: [String: (generic: String?, extras: [String])]] = [:]
    /// SOUNDNESS R1473 — Type -> stored properties whose ANNOTATION spells a platform protocol as an existential
    /// (`let c: any Collection`, `var d: CustomStringConvertible?`). Not a generic parameter resolved to its bound, not
    /// `some P`, and not a type INFERRED from an initializer — only the spelling is evidence of an existential.
    var existentialFieldsR1473: [String: Set<String>] = [:]
    /// SOUNDNESS R1490 residual (2) — Type (simple AND full path) -> its STORED INSTANCE properties in declaration order (no
    /// `static`/`class`, no getter: a body with only `willSet`/`didSet` is stored) — the members a SYNTHESIZED `Codable`
    /// conformance encodes and decodes. And Type -> the case names of a nested `enum CodingKeys`, which narrows that set.
    var storedFieldsR1490: [String: [String]] = [:]
    var codingKeysR1490: [String: Set<String>] = [:]
    var fieldArrayElem: [String: [String: String]] = [:]  // Type -> field -> ELEMENT type (`[T]` field)
    var fieldArrayElemNested: [String: [String: String]] = [:]  // R278 — `[[T]]` field -> INNER element `T`
    var fieldDictValue: [String: [String: String]] = [:]  // Type -> field -> VALUE type (`[K: V]` field)
    /// SOUNDNESS R905 (the platform-element half) — Type -> field -> the field type's DIRECT generic arguments
    /// (`NSCache<NSString, StorageObject<T>>` -> `["NSString", "StorageObject"]`), annotated or constructed.
    var fieldTypeArgs: [String: [String: [String]]] = [:]
    /// SOUNDNESS R1176 — Type -> stored field -> the stdlib container it is WRITTEN as (`[T]`, `Set<T>`, `[K: V]`) and
    /// every generic argument that spelling names (`genericArgumentNames`, transitive). Read by CallCollector's
    /// container-witness model for a field read through implicit or explicit `self` (`items.contains(x)` inside
    /// `GBox<T>`), which `containerKind` answered only for parameters and annotated locals.
    var fieldContainersR1176: [String: [String: (kind: String, args: [String])]] = [:]
    /// SOUNDNESS R1463 — stored properties whose written type is an OPTIONAL (or `!`) of a stdlib container. Their
    /// `fieldContainersR1176` entry peels the optional, which is right for a witness question and wrong for "what does
    /// `xs.m()` call": on `var xs: [T]?` that is `Optional.m`, and only `xs?.m()` reaches `Array.m`.
    var optionalContainerFieldsR1463: [String: Set<String>] = [:]
    /// SOUNDNESS R1272 — enum -> every type its cases' associated values name (`case one(Cmp)`, `case many([Cmp])`
    /// give `Cmp`), in declaration order. A SYNTHESIZED `Equatable`/`Comparable`/`Hashable` conformance of an enum
    /// compares or hashes these payloads, and `fields` never held them, so R951's walk read such an enum pure.
    /// Each entry is (enum simple name, payload type name, every enclosing type's simple name): the Driver drops a
    /// payload that is a GENERIC PARAMETER of one of them (`case one(Element)` in `Tiny<Element>`), which `dealias`
    /// would otherwise turn into any unrelated `typealias Element` in the module (vein A(i)'s N-d coincidence).
    var enumPayloadsR1272: [(enumName: String, payload: String, scopes: [String])] = []
    /// SOUNDNESS R534 — A PARAMETER'S DECLARED TYPE, SEEING THROUGH `T!`.
    ///
    /// `ImplicitlyUnwrappedOptionalTypeSyntax` is its own node kind, NOT an `OptionalTypeSyntax`, and the
    /// string `ImplicitlyUnwrapped` appeared NOWHERE in this engine's sources: `typeName` fell off its end
    /// and returned `nil`, so every `T!`-spelled parameter was untyped for every consumer. Measured:
    /// `func f(_ h: P!) { h.emit() }` was ABSENT from `functions[]` in all three protocol-declaration
    /// orders while the `P?` spelling one character away charged.
    ///
    /// **SCOPED TO PARAMETERS ON PURPOSE, and the boundary was drawn by a measurement rather than by
    /// caution.** The first cut put this peel inside `typeName` itself, where it also reaches fields and
    /// bindings — and on Kingfisher that converted FOUR disclosed rows into ABSENCES: an `@IBOutlet weak
    /// var cellImageView: UIImageView!` became typed, `(cell as! ImageCollectionViewCell).cellImageView
    /// .kf.cancelDownloadTask()` stopped resolving to `dispatch:UICollectionViewCell.cancelDownloadTask`,
    /// and the row that had published `Unknown` published nothing at all. One variable — same tree, same
    /// binary, only this peel's location — so the attribution is not a guess. The FIELD/BINDING half of
    /// `T!` is therefore still open and deliberately unfixed here; it needs its own resolution work, not a
    /// wider `typeName`.
    static func parameterTypeName(_ t: TypeSyntax) -> (name: String?, isFunction: Bool) {
    let t = desugaredType(t)   // R976
        if let iuo = t.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { return typeName(iuo.wrappedType) }
        return typeName(t)
    }

    var protocolMethods: [String: Set<String>] = [:]
    /// SOUNDNESS R563 — `"<Proto>.<member>"` for every protocol requirement whose declared type is a
    /// FUNCTION type. See the fill site for why an invocation of one must hedge rather than dispatch.
    var protocolFnTypedMembers: Set<String> = []
    /// SOUNDNESS R578 — a protocol's PROPERTY requirement -> its declared NOMINAL type (`var body: Body { get }`
    /// -> `Body`). Not a `fields` entry: a requirement has no storage and no body, and `fields` is read by
    /// readers that assume both. An associated type, `Self` and a function type are not recorded — none of
    /// them names a type a receiver can be resolved against.
    var protocolPropTypes: [String: [String: String]] = [:]
    /// SOUNDNESS R904 — a protocol's PROPERTY requirement names, whatever their type.
    var protocolPropNames: [String: Set<String>] = [:]
    /// ⟨0.39⟩ Every locally-declared protocol's FULLY QUALIFIED path (`Backend`, `Term.Backend`) — the
    /// ⟨0.23⟩ `typeSurface` spelling, which SPEC §4 ⟨0.39⟩ makes the ONE wire spelling for a dispatched
    /// abstraction (obligation 2's key and `dispatchesOn`'s value take the same rule, and the clause
    /// forbids a second one). `protocolMethods` is keyed on the BARE name — it has to be, because a
    /// dispatch site spells a nested protocol's leaf as often as its path — so it cannot answer "what do
    /// I put on the wire". Swift 5.10 (SE-0404) allows `enum Term { protocol Backend {…} }`, so
    /// `Term.Backend` and `Ui.Backend` really can share a leaf: that is why the wire pass REFUSES an
    /// ambiguous leaf rather than guessing, exactly as candor-rust's R503 does.
    var protocolPaths: Set<String> = []
    var protocolSupers: [String: Set<String>] = [:]    // protocol -> its DIRECT super-protocols (`Sub: Sup`)
    var returnsTmp: [String: String?] = [:]            // fn leaf -> return type (nil = ambiguous)
    /// SOUNDNESS R585 (b9) — fn leaf -> the type whose METATYPE it returns (nil = ambiguous).
    var metatypeReturnsTmp: [String: String?] = [:]
    /// SOUNDNESS R1010 — `(leaf, owner, written return name)` for every MEMBER whose return is a bare name, so the
    /// Driver can poison `returnsTmp[leaf]` when that name is a generic parameter of the OWNER (declared in a file
    /// this collector may not see — an extension does not repeat them).
    var memberReturnNames: [(leaf: String, owner: String, name: String)] = []
    /// SOUNDNESS R1044 — leaf -> how a call's return type is BOUND BY ONE OF ITS ARGUMENTS: `func pick<T>(_ x: T)
    /// -> T` returns the type of its argument 0. Every declaration of the leaf records an entry (`nil` = "this
    /// declaration is not of that shape"), so a sibling declaration with any other return poisons it, exactly as
    /// `returnsTmp` poisons a leaf two declarations disagree on.
    var genericReturnArgTmp: [String: GenericReturnArg?] = [:]
    var conformers: [String: [String]] = [:]           // protocol -> conforming local types
    /// SOUNDNESS R1938 (lane L3) — every conformance an EXTENSION head declares (`extension Lib: Wiper {}`), as spelled at
    /// file scope: which type the head names is decided in this file's scope by the Driver (a dependency's `Lib`, here).
    var extensionConformancesR1938: [(type: String, proto: String)] = []
    var caseAssoc: [String: Set<String>] = [:]         // enum case -> single-associated-value type(s) seen
    /// SOUNDNESS R1938 lane L4 — the same, per ENUM PATH (`typeStack` joined): enum path -> case -> payload type(s).
    var caseAssocByEnumR1938: [String: [String: Set<String>]] = [:]
    /// SOUNDNESS R585 (b10) — the METATYPE twin of `caseAssoc`: `case c(CBase.Type)`. Same
    /// single-value, unambiguous-name discipline; separate map for `globalMetatypes`' reason.
    var caseAssocMetatype: [String: Set<String>] = [:]
    /// SOUNDNESS R990–R998 §1b KILL SWITCHES — each restores the release's reading of one binder, so the
    /// value-typing fixtures can be SHOWN to fail without a revert. `CANDOR_VT_OFF` turns every one off.
    static let vtOff = Env.on("CANDOR_VT_OFF")
    /// SOUNDNESS R1176 / R1175 kill switches (R1176: the five in-package witness shapes; R1175: the deterministic,
    /// untruncated witness walk; R1175C: a CLASS operand's witnesses instead of a walk into its stored properties).
    static let r1176Off = vtOff || Env.on("CANDOR_R1176_OFF")
    static let r1175Off = Env.on("CANDOR_R1175_OFF")
    static let r1175cOff = r1175Off || Env.on("CANDOR_R1175C_OFF")
    static let r990Off = vtOff || Env.on("CANDOR_R990_OFF")
    static let r905HOff = Env.on("CANDOR_R905H_OFF")   // SOUNDNESS R905 residual
    static let r1010Off = Env.on("CANDOR_R1010_OFF")   // SOUNDNESS R1010
    static let r1044Off = Env.on("CANDOR_R1044_OFF")   // SOUNDNESS R1044
    static let r1044bOff = Env.on("CANDOR_R1044B_OFF") // SOUNDNESS R1044 residual
    static let r1044nOff = Env.on("CANDOR_R1044N_OFF") // SOUNDNESS R1044 nested
    static let r1072Off = Env.on("CANDOR_R1072_OFF")   // SOUNDNESS R1072
    static let r1073Off = Env.on("CANDOR_R1073_OFF")   // SOUNDNESS R1073
    static let r1081Off = Env.on("CANDOR_R1081_OFF")   // SOUNDNESS R1081
    static let r991Off = vtOff || Env.on("CANDOR_R991_OFF")
    static let r992Off = vtOff || Env.on("CANDOR_R992_OFF")
    static let r993Off = vtOff || Env.on("CANDOR_R993_OFF")
    static let r994Off = vtOff || Env.on("CANDOR_R994_OFF")
    static let r995Off = vtOff || Env.on("CANDOR_R995_OFF")
    static let r996Off = vtOff || Env.on("CANDOR_R996_OFF")
    static let r997Off = vtOff || Env.on("CANDOR_R997_OFF")
    static let r998Off = vtOff || Env.on("CANDOR_R998_OFF")
    /// SOUNDNESS R585 §1b KILL SWITCH, the DECLARATION-side half. `CallCollector`'s switch degrades the
    /// resolvers; this one degrades the one index change that is visible THROUGH an older resolver —
    /// `metatypeParams` peeling an Optional (b8), which reaches R584's `typeBoundParams` arm and would
    /// otherwise keep answering with R585 switched off. A kill switch that restores only part of a
    /// change is a comment, not a switch.
    static let r585Off = Env.on("CANDOR_R585_OFF")
    /// SOUNDNESS R915 §1b KILL SWITCH — restores 519f62d's receiver typing (member aliases, the specialised-ctor
    /// field, inherited fields, nested type paths). Read by DeclCollector, the Driver and CallCollector alike.
    static let r915Off = Env.on("CANDOR_R915_OFF")
    /// Per-arm switches (attribution only): A nested type path, B member alias, C inherited field, D specialised ctor.
    static let r915AOff = r915Off || Env.on("CANDOR_R915A_OFF")
    static let r915BOff = r915Off || Env.on("CANDOR_R915B_OFF")
    static let r915COff = r915Off || Env.on("CANDOR_R915C_OFF")
    static let r915DOff = r915Off || Env.on("CANDOR_R915D_OFF")
    // `static let shared = factory()` — Type.field -> factory leaf, resolved to the vended type AFTER
    // the returns index is built (a free factory's return type isn't known during this first pass).
    var staticFactoryFields: [(type: String, field: String, leaf: String)] = []
    var localTypes: Set<String> = []
    /// Every declared/extended type's FULL nested path (`Client`, `Sync.Client`) — `localTypes` keeps only
    /// the simple name, which is exactly the collision `typeSurface` must not publish through: two
    /// `Client`s under `enum Sync` and `enum Mock` are ONE string there and two strings here.
    var localTypePaths: Set<String> = []
    /// VEIN A(i) — the FULL paths of REAL definitions (the full-path twin of `declaredTypes`), and the
    /// FILE-LEVEL aliases alone (N-d: `typeAliases` flattens type-nested ones into the same table).
    var declaredTypePaths: Set<String> = []
    var fileTypeAliases: [String: String] = [:]
    /// SOUNDNESS R1497 — the FILE-SCOPED subset of `fileTypeAliases`: a top-level `fileprivate`/`private typealias`,
    /// visible only in this file. Two files may each declare one under the same name (legal Swift); the
    /// module-wide table above is merged last-writer-wins, so every other file read the last file's target.
    var filePrivateTypeAliases: Set<String> = []
    /// SOUNDNESS R266 — declared supertypes keyed on the SUBTYPE'S FULL NESTED PATH, the precise twin of
    /// `conformers` (which is keyed on SHORT names on both sides). Two same-short-named types —
    /// `enum Outer { class S: Base }` beside an unrelated top-level `class S: Other` — merge in
    /// `conformers`, so an inherited-member climb keyed on the short name reaches the WRONG hierarchy's
    /// members. Used only to disambiguate that case; the short index still answers everywhere else.
    var pathSupers: [String: [String]] = [:]

    /// SOUNDNESS R532 — type declarations found INSIDE a func / init / subscript / deinit body, queued
    /// here and walked after the file pass by `finishBodyLocalTypes()`.
    ///
    /// The four visitors below return `.skipChildren`, and their comment — *nested decls attribute
    /// lexically via the body walk* — is TRUE about effect ATTRIBUTION (CallCollector walks the whole
    /// body, so a body-local conformer's `Net` is charged to the enclosing function by containment) and
    /// SILENT about the CONFORMANCE, which is the half that crosses the package boundary. With no
    /// `conformers` edge and no unit, `struct L: Handler` written inside `func register()` left the
    /// ⟨0.39⟩ obligation-2 union with no entry to publish and the in-package CHA with no witness, so a
    /// SCOPED `deny Net fire` went from exit 1 (same code, conformer at file scope) to exit 0.
    ///
    /// ONLY A TYPE THAT DECLARES A SUPERTYPE IS QUEUED, and the boundary is the LANGUAGE's, not this
    /// defect's: a body-local type's NAME is unspellable outside its own body, `extension` and `protocol`
    /// are file-scope-only in Swift, so a conformance (to a protocol or a class) is the ONLY route by
    /// which such a type can be reached from another unit — as `some P`, `any P`, a protocol-typed field,
    /// or a superclass-typed one. A body-local type with no supertype can be called only from the body
    /// that declares it, which the lexical walk already charges; minting a unit for it would add rows
    /// that carry no information.
    private var pendingBodyLocalTypes: [(node: Syntax, conditional: Bool)] = []
    // Types with a REAL local definition (class/struct/enum/actor/protocol) — a SUBSET of localTypes,
    // which also carries types that only ever appear in an `extension`. An `extension Process { … }` adds
    // "Process" to localTypes (so its members resolve to any sibling helpers) but NOT to declaredTypes —
    // it does not redefine the platform type. The shadow discipline (a project's own `class Channel` must
    // not fabricate NIO Net) keys on `declaredTypes`: a member call on an extension-ONLY κ-platform type
    // (`self.launch()` inside `extension Process`) that resolves to no local unit falls through to the κ
    // table instead of reading silent-pure (the ShellOut cardinal-sin: `Process.launch` was lost).
    var declaredTypes: Set<String> = []
    // ⟨0.33.1⟩ The SUBSET of `declaredTypes` declared OUTSIDE any `#if` — the TYPE analogue of
    // `FnInfo.isConditionallyCompiled`. `declaredTypes` itself stays exactly as before (every real
    // definition, conditional or not — it also seeds the §2.2 type-hierarchy sidecar, which must still
    // answer for a `#if`-gated type since the engine cannot rule out that branch either); this narrower
    // set is what the Driver uses to build the shadow guard CallCollector's κ-ctor arms fence on, so a
    // name whose ONLY declaration(s) sit inside a `#if` (no `#else` needed — the engine reads every
    // branch) does not permanently shadow the heuristic the way an unconditional declaration must. See
    // `pushType`'s use of `ifConfigDepth`, and the getenv/free-function fix this mirrors (098a035).
    var declaredTypesUnconditional: Set<String> = []
    /// SOUNDNESS R1714 — the bare names of PROTOCOLS declared inside a `#if` / outside any `#if`. A protocol
    /// is not in `declaredTypes` (it does not go through `pushType`), so it could not be an arm of a mixed
    /// `#if typealias X = T #else protocol X {…} #endif` set. The Driver keeps only names declared
    /// CONDITIONALLY AND NEVER UNCONDITIONALLY, the same rule `conditionallyShadowedTypeNames` applies.
    /// SOUNDNESS R1714 — SCOPE-QUALIFIED PATHS (`Owner.Name`, or bare `Name` at file level) of every `#if`-gated
    /// typealias, and of every type/protocol DECLARATION split by whether it sits in a `#if`. A mixed arm set is
    /// a binding and a declaration of the SAME path, never of the same bare name: the first cut keyed on the bare
    /// name and the corpus A/B read `extension KFAnimatedImage { typealias Context = KFImage.Context }` beside
    /// `KFImage.Context` (a different type, the alias's own target) as one arm set and fabricated `Unknown`.
    var aliasCondPathsR1714: Set<String> = []
    var declCondPathsR1714: Set<String> = []
    var declUncondPathsR1714: Set<String> = []
    // Types declared `@propertyWrapper`, and the wrapped stored properties per type
    // (`wrappedProps["S"]["count"] = "Logged"`). A `@Logged var count` desugars `s.count` to
    // `s._count.wrappedValue`; CallCollector edges the access to `Logged.wrappedValue` so an effectful
    // wrapper accessor isn't silently pure. The attribute NAME is recorded raw (any uppercase-first
    // property attribute); CallCollector confirms it against `propertyWrapperTypes` (unioned across all
    // files) before edging, so a non-wrapper attribute / a wrapper declared in another file never
    // fabricates and ordering can't matter.
    var propertyWrapperTypes: Set<String> = []
    var wrappedProps: [String: [String: String]] = [:]
    /// SOUNDNESS R1905 — the QUALIFIED twin of `wrappedProps`: the declaring type's FULL nested path (`Q.Own`), not its simple
    /// name, so two types that share a simple name cannot be merged into one. `wrappedProps` stays as it was for its other
    /// readers; only the `$n` projected-value resolution reads this one.
    var wrappedPropsQ: [String: [String: String]] = [:]
    /// SOUNDNESS R1904 — a wrapper type (simple name) -> the type its `projectedValue` is DECLARED to be. "?" when the
    /// declaration states no usable type (no annotation, `Self`, a generic parameter, a function or tuple type) or two
    /// declarations disagree: those are never typed from here, only hedged.
    var projectedValueTypes: [String: String] = [:]
    let moduleScopeOwner = "<module>"
    var dynamicMemberTypes: Set<String> = []   // `@dynamicMemberLookup`-annotated local types
    var resultBuilderTypes: Set<String> = []   // `@resultBuilder`-annotated local types
    var globalActorTypes: Set<String> = []     // `@globalActor`-annotated local types (e.g. a custom `@DBActor`)
    // R73 — module-scope `let`/`var` global NAME -> its resolved concrete type, so a method call on the
    // global as a RECEIVER (`worker.doWork()`) can type the same way a local/param/field already does.
    // Before this table existed, `CallCollector.rootOf`'s bare-identifier branch had nothing to consult for
    // a name absent from `vars`/`fields`, fell through to the untyped-name fallback, and the call edge
    // silently pointed at the GLOBAL's own bare identifier (which has no members) instead of the method —
    // the caller's effects collapsed to empty and it vanished from `functions[]` entirely (SOUNDNESS.md
    // R73). Populated from the SAME three initializer shapes `fields` already recognises just above: an
    // explicit type annotation, a constructor-call initializer, and the `Type.shared` singleton-accessor
    // idiom — kept UNDEALIASED, matching how `fields[ty][name]` stores a raw ctor name (rootOf's fallback
    // path is what dealiases). Only a SINGLE-identifier binding is typed (`let x = …`, not a tuple
    // destructure) — a destructured global stays exactly as under-resolved as before this fix, an existing,
    // narrower gap this change does not claim to close. A bare free-FACTORY initializer's return type isn't
    // known on this first per-file pass, so it is deferred via `globalFactories`, mirroring
    // `staticFactoryFields` one scope up.
    var globalTypes: [String: String] = [:]
    /// SOUNDNESS R1938 (lane L3) — a module global initialised by a qualified constructor (`let g = Guess.Lib()`), as spelled.
    var globalQualCtorsR1938: [String: String] = [:]
    /// SOUNDNESS R585 (b7) — a module-scope global whose type is a METATYPE: `let gC: CBase.Type =
    /// CSub.self`. A SEPARATE map from `globalTypes` rather than an entry in it, because everything
    /// downstream of `globalTypes` reads it as "the type of the VALUE this name holds" — putting a
    /// metatype there would make `gC.validate()` an INSTANCE call on `CBase`, which is a different
    /// (and wrong) dispatch. This map answers the TYPE-POSITION question instead, and only
    /// `CallCollector`'s type-receiver resolvers read it.
    var globalMetatypes: [String: String] = [:]
    var globalFactories: [(name: String, leaf: String)] = []
    /// R79 — the SUBSET of `globalTypes`'/`globalFactories`' names declared `public`/`open`. Swift access
    /// control means a non-public global is genuinely invisible outside its own module; the Driver
    /// consults this (module-sliced, like `globalTypesByModule`) to decide whether a CROSS-module lookup
    /// may resolve a name at all — an internal/private global must keep missing there exactly as it did
    /// before this table existed. Within the DECLARING module nothing changes: `globalTypes` itself still
    /// answers every global regardless of level, matching real same-module visibility.
    var globalPublic: Set<String> = []
    /// R73, the loop sibling — a module-scope `[T]` global (`let workers: [Worker] = […]`), iterated
    /// (`for w in workers { w.doWork() }`). `globalTypes` alone does not cover this: `w` binds to the
    /// ARRAY's ELEMENT type, not the array's own type, exactly the distinction `arrayElem` (locals) and
    /// `fieldArrayElem` (fields) already draw for their two receiver kinds. Only the explicit-annotation
    /// shape is recognised (mirrors the plain-type table above); an array-literal initializer with no
    /// annotation is left unresolved, same as before this fix.
    var globalArrayElem: [String: String] = [:]
    /// SOUNDNESS R585 (b6) — a global array OF METATYPES: `let all: [CBase.Type] = […]`. The
    /// `globalArrayElem` twin for the type-position question, for `globalMetatypes`' reason.
    var globalMetatypeArrayElem: [String: String] = [:]
    /// SOUNDNESS R994 — a module-scope DICTIONARY global (`var g: [String: Ctx]`), its VALUE type: the
    /// `fieldDictValue`/`dictParams` twin this binder never had, so `g["k"]?.invoke()` reached nothing.
    var globalDictValue: [String: String] = [:]
    /// SOUNDNESS R992 — a `typealias` whose right-hand side is a CONTAINER (`typealias A = [Ctx]`), kept as
    /// SYNTAX because `typeAliases` holds a NAME and a container has none. Keyed `Owner.Name` for a member
    /// alias and bare for a file-scope one; resolved after every file is read (`DeclaredFacts`' `expand`).
    var containerAliasDecls: [String: [TypeSyntax]] = [:]
    /// SOUNDNESS R990/R991 — every declared RETURN CLAUSE, as syntax, keyed by the leaf AND by
    /// `Owner.leaf`. `returnsTmp` keeps only a NAMED return under the bare leaf, so a collection return had
    /// no entry and a method name shared by two types with different returns had a POISONED one — the
    /// census's `M_*.use` (`let x = mk(); …`) read nothing for every type, `Ctx?` included.
    var returnDecls: [String: [(type: TypeSyntax, generics: Set<String>, scope: String?)]] = [:]
    // Capitalized @-attributes applied to a class/struct/enum/actor DECLARATION itself (`@Observable
    // class Store`), raw and unfiltered — the type-level companion to `FnInfo.uppercaseAttrs`. Swift
    // admits exactly two explanations for a capitalized custom attribute here: a global actor (excluded
    // via `globalActorTypes` once the driver has unioned every file) or an attached macro — there is no
    // third category a type declaration can carry, unlike a var/param site where a property wrapper is
    // also possible. Driver filters this against the unioned `globalActorTypes` and a small denylist of
    // compiler builtins (`@MainActor`, `@IBDesignable`, …) before disclosing the residue as Unknown.
    var typeMacroAttrs: [String: [String]] = [:]
    // LOCAL `typealias Name = Underlying` declarations (name -> the underlying type's SIMPLE name). The
    // κ classifier keys on the LITERAL type spelling, so an alias (`typealias Proc = Process`) evaded it
    // and a `Proc()`/`FM.default` reach read silent-pure. Resolved through in CallCollector before the κ
    // table and type resolution so `Proc`→`Process`→Exec, `FM`→`FileManager`→Fs. Only a simple-identifier
    // underlying type is recorded (a function-type/generic/tuple alias has no κ-relevant single name).
    var typeAliases: [String: String] = [:]
    /// SOUNDNESS R915 (B) — a `typealias` declared INSIDE a type, keyed by that type's simple name (the key
    /// every type index here uses). `typeAliases` is keyed by the bare alias name and merged
    /// last-writer-wins, so RxSwift's seventy-five `typealias Parent = <Op>` collapsed to ONE operator
    /// (`Zip8`) and every sink's `parent.scheduler` was typed as that operator. Swift's lookup finds the
    /// member alias of the enclosing type first; this is that scope.
    var memberTypeAliases: [String: [String: Set<String>]] = [:]
    /// SOUNDNESS R1492 — the same, keyed by the owner's FULL path (`P384._VOPRF.PrivateKey`), for a SHARED owner name.
    var memberTypeAliasesByPath: [String: [String: Set<String>]] = [:]
    /// SOUNDNESS R429 — EVERY underlying type recorded for an alias NAME, not just the last one written.
    /// `typeAliases` is a plain map and the Driver merges it last-writer-wins, so a `#if`/`#else` pair
    /// declaring one alias over two different types kept only the arm written LAST — and the losing
    /// arm's effects were GONE, not hedged: measured on 0.37.0, two programs identical but for arm
    /// ORDER reported `["Env"]` and `["Fs"]`, and a scoped `deny Fs` passed on one of them over a real
    /// file write. That is resolution by SOURCE ORDER, which SPEC ⟨0.36⟩ names the cardinal sin under
    /// ⟨0.21⟩, and it is R105's rust defect in a second engine.
    var typeAliasArms: [String: Set<String>] = [:]
    /// R178 — ALIASES WHOSE UNDERLYING TYPE IS A **FUNCTION** TYPE (`typealias Cb = () -> Void`).
    ///
    /// `typeAliases` above deliberately drops these: `typeName` answers `(name: nil, isFunction: true)`
    /// for a function type, so the `guard let underlying` skips the record. That is right for the κ
    /// table — a function type names no κ-relevant type — and it is exactly wrong for the OTHER question
    /// every consumer of `typeName` asks: *is this thing CALLED?* `fields[T][n].isFunction`,
    /// `FnInfo.fnTypedParams` and CallCollector's annotated-local branch all read that flag, so a field,
    /// a parameter and a local spelled through an alias were each invisible as callables while the
    /// plainly-spelled twin one line away disclosed `Unknown`. MEASURED on the true v0.34.0 build and on
    /// HEAD, ground truth EXECUTED: `Box.fireA` (alias field) ABSENT vs `Box.fireP` (plain field)
    /// `['Unknown'] dispatch:Box.cbP`; `directAliasParam` ABSENT vs `directPlainParam` `callback:c`;
    /// `localAlias` ABSENT vs `localPlain` `callback:l`.
    ///
    /// Recorded RAW (the direct spelling only). An alias CHAIN (`typealias Cb2 = Cb`) is closed
    /// transitively in the Driver, after every file's aliases are merged — the chain may cross files, so
    /// no single-file pass can see it.
    var fnTypeAliases: Set<String> = []
    var imports: [String] = []
    // FINDING 1 — opaque/erased effectful Sequence builders. A function whose DECLARED return type is an
    // opaque (`some Sequence`) or erased (`AnySequence`) iterable hides its concrete iterator from callers:
    // a `for x in builder()` runs a `next()` candor can't pin to a unit. Two indexes drive the precise-or-
    // honest fix at the iteration site:
    //   opaqueSeqLeaves      — leaf names whose return type is such an opaque/erased iterable
    //   seqConcreteRetTmp    — leaf -> the CONCRETE LOCAL type its body returns (`return FileEater()`, or
    //                          `AnySequence(FileEater())` peeled through the eraser), nil = ambiguous/none.
    // When the concrete type resolves, the iteration site edges to its `next` (precise); otherwise it reads
    // Unknown (honest). Keyed by leaf (the call site sees `b.build(…)` — the member name).
    var opaqueSeqLeaves: Set<String> = []
    var seqConcreteRetTmp: [String: String?] = [:]
    // FINDING 2 — stored effectful closure PROPERTIES. `let f: (Int)->Void = { … }` charges its closure
    // body to `<Type>.init`; invoking `f(0)` / `map(f)` reached NOTHING. Collect the closure initializer as
    // its OWN property-scoped accessor unit `<Type>.f` (so a pure closure property contributes nothing — no
    // flood), and record the property name so CallCollector can edge an invocation to it.
    var closureFields: [String: Set<String>] = [:]   // Type -> stored closure-property names (with a `<Type>.<prop>` unit)
    // R96 — the subset of `closureFields` declared `var`, i.e. REASSIGNABLE. The visible default is what
    // this scan saw; it is NOT what the field holds at the invocation, because anything holding the object
    // may store a different closure into it. `let` is genuinely closed (Swift forbids assigning a `let`
    // that already has an initializer, in `init` or anywhere else), so it stays fully resolved — that is
    // the precision R79/R85 depends on. See `closurePropertyInvocation` in CallCollector for the rule.
    var mutableClosureFields: [String: Set<String>] = [:]
    /// SOUNDNESS R1105/R1106 — the full quals of accessor units that hold a SETTER-SIDE body (`set`, `willSet`,
    /// `didSet`, `_modify`). A READ of such a property runs only its getter-side bodies, which are also collected
    /// under `<qual>.<get>` (see `GETTER_VIEW_SUFFIX`); the Driver edges a read there instead of to the union.
    var setterSideAccessorQuals: Set<String> = []
    /// SOUNDNESS R1105 audit (swiftagent-audit1105) — the `<qual>.<get>` copies of every accessor body of a binding
    /// with NO setter side (all of its bodies are getter-side: a getter, a lazy or static initializer). They are
    /// not units on their own; the Driver adds them only when SOME binding under the same qual has a setter side
    /// (`setterSideAccessorQuals`, unioned across files), because the getter view is a property of the QUAL, not
    /// of one binding: `static var flag { … }` beside `var flag { get set }` share `T.flag`, and a read of the
    /// static runs the static getter, which the per-binding copy above never collected.
    var pendingGetterViews: [FnInfo] = []
    /// R1105 audit — the simple names of the CLASSES this file declares (not structs, enums, protocols, extensions).
    var classNames: Set<String> = []
    /// SOUNDNESS R1105 — every method name this scan declares `mutating` (any type, protocol or extension). A call
    /// of one through a property chain may write the property back.
    var mutatingMethodNames: Set<String> = []
    /// SOUNDNESS R1105 (c) — Type -> the properties declared with a GETTER (computed), which a synthesized
    /// `Equatable`/`Hashable` conformance never compares or hashes (it walks STORED properties only).
    var computedFieldNames: [String: Set<String>] = [:]
    // CONST-STRING PROPAGATION — module/global and `static let` string CONSTANTS whose initializer is a
    // PLAIN string literal (`let apiBase = "https://api.openai.com/v1"`). Keyed by the SIMPLE bound name —
    // a bare reference / interpolation-prefix / concat-left uses the name only. VALUE is the literal, or
    // nil when the SAME name is bound to ≥2 DIFFERENT literals (ambiguous → never resolve). ONLY plain
    // string literals of a `let` enter: a `var`, an interpolation, a function/computed result do NOT (they
    // could be reassigned or are runtime — resolving them would FABRICATE a host). Fed to CallCollector so
    // a const-anchored Net/Db/Llm host is resolved through the EXISTING host-refinement path.
    var constStrings: [String: String?] = [:]
    private var typeStack: [String] = []
    /// SOUNDNESS R265 — parallel to `typeStack`: each pushed type/extension's OWN access modifier as
    /// written (empty when it has none). A member's effective access is capped by every entry here.
    private var accessStack: [String] = []
    // parallel to typeStack: self's ELEMENT bound when the current scope is a COLLECTION extension with a
    // `where Element: P` clause (`extension Array where Element: Saveable` → "Saveable"); nil otherwise.
    private var selfElementStack: [String?] = []
    // ⟨0.33.1⟩ Depth of `#if` CONDITIONAL-COMPILATION nesting the walker currently sits inside. >0 for
    // every clause of every `#if`/`#elseif`/`#else` — SwiftSyntax carries no build configuration, so
    // this walker (like the rest of the engine) reads every branch, and cannot tell which one, if any,
    // the actual build will keep. See `FnInfo.isConditionallyCompiled`.
    private var ifConfigDepth = 0
    override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
        ifConfigDepth += 1
        return .visitChildren
    }
    override func visitPost(_ node: IfConfigDeclSyntax) { ifConfigDepth -= 1 }

    init(file: String, tree: SourceFileSyntax) {
        self.file = file
        self.converter = SourceLocationConverter(fileName: file, tree: tree)
        super.init(viewMode: .sourceAccurate)
    }

    /// R532 — a sub-collector over ONE body-local type declaration, sharing the file's converter so its
    /// `loc`s are the real ones. Its tables are THROWN AWAY except the two `finishBodyLocalTypes()`
    /// copies out; see that method for why the contribution is enumerated rather than merged.
    private init(file: String, converter: SourceLocationConverter) {
        self.file = file
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    private func loc(_ node: some SyntaxProtocol) -> String {
        let l = node.startLocation(converter: converter)
        return "\(file):\(l.line):\(l.column)"
    }

    // TOP-LEVEL EXECUTABLE STATEMENTS — Swift allows bare executable statements directly at file scope in
    // `main.swift` / script files (`URLSession.shared.dataTask(…)`, `work()`, `if …`). They run once when
    // the file's module entry point executes — like a static initializer. Without this they were collected
    // by NOTHING (they belong to no declaration), so a file whose only effect lives at the top level scanned
    // as an EMPTY report — a false "pure" verdict (the cardinal sin, top-level edition).
    //
    // Synthesize ONE `<main>` unit per file whose body is JUST the executable items — expression statements,
    // control-flow statements, and WILDCARD/`_` variable decls (`let _ = …`, which bind no name so no lazy
    // global-var unit was ever minted for them). Named global `let x = …` / `var x` decls are EXCLUDED — they
    // are already collected as first-touch lazy units (the else-branch of visit(VariableDeclSyntax)); folding
    // their initializers in here would double-attribute. Func / type / import / typealias declarations are
    // also EXCLUDED — each is (or contributes) its own unit; inlining a `func work(){…}` body would charge
    // work's effects to `<main>` as DIRECT instead of transitively through the `work()` call edge.
    //
    // Minted only when the filtered list is non-empty (a plain library file — imports + declarations, no
    // executable statements — gets no `<main>` at all). A `<main>` that turns out pure carries no effect and
    // is omitted from the report's `functions` (pure units are dropped downstream), exactly like a pure
    // global-var / func unit — so this never floods the effect report.
    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        var executable: [CodeBlockItemSyntax] = []
        for item in node.statements {
            switch item.item {
            case .stmt, .expr:
                executable.append(item)
            case .decl(let decl):
                // Only a variable decl whose bindings bind NO name (`let _ = …`, or a `_`-only tuple) —
                // a wildcard binding runs its initializer for effect but was never a named lazy unit.
                if let v = decl.as(VariableDeclSyntax.self),
                   v.bindings.allSatisfy({ !bindsAnyName($0.pattern) }) {
                    executable.append(item)
                }
            }
        }
        if let first = executable.first {
            let block = CodeBlockItemListSyntax(executable)
            var info = FnInfo(qual: "<main>", loc: loc(first))
            info.simpleQual = "<main>"
            info.body = Syntax(block)
            info.isTopLevel = true
            fns.append(info)
        }
        return .visitChildren
    }

    // Does this pattern bind at least one name (vs a pure-wildcard `_` / `(_, _)`)?
    private func bindsAnyName(_ pattern: PatternSyntax) -> Bool {
        if pattern.is(IdentifierPatternSyntax.self) { return true }
        if let tuple = pattern.as(TuplePatternSyntax.self) {
            return tuple.elements.contains { bindsAnyName($0.pattern) }
        }
        // WildcardPattern (`_`), and any other non-identifier pattern, binds no name.
        return false
    }

    // Every identifier bound by a pattern, recursing into tuples: `x` → [x]; `(a, b)` → [a, b];
    // `(_, x)` → [x]. A TUPLE-destructured binding (`let (a, b) = effectfulInit()`) shares ONE
    // initializer, so charging that init to each name's first-touch read is a sound over-approximation
    // (either read could force the lazy global). Without this, a tuple-pattern binding fell through the
    // IdentifierPattern-only guard and its initializer effect was SILENTLY DROPPED (a `let (a,b) =
    // readConfig()` global read pure — the cardinal sin, the top-level sibling the <main> collector
    // excludes because it binds names).
    // The PLAIN string-literal value of an initializer, or nil if it is not a pure string literal (an
    // interpolated/computed value). Mirrors CallCollector.firstStringLiteral's pure-segment discipline:
    // ANY non-plain (interpolation) segment ⇒ nil (no const claim). Escape decoding is deferred to the
    // use-site (CallCollector), which runs the value through the same host path as an inline literal.
    private func plainStringLiteralValue(_ expr: ExprSyntax) -> String? {
        guard let lit = expr.as(StringLiteralExprSyntax.self) else { return nil }
        var out = ""
        for seg in lit.segments {
            if let plain = seg.as(StringSegmentSyntax.self) { out += plain.content.text } else { return nil }
        }
        return out
    }

    /// R61 — the LAST plain string-literal argument of an attribute (`@_silgen_name("system")`'s only
    /// argument; `@_extern(c, "name")`'s second — the linked symbol name, not the `c`/`wasm` ABI tag which
    /// is a bare identifier and never matches `StringLiteralExprSyntax`). `@_extern(c)` alone has no string
    /// argument at all and returns nil here, on purpose — the caller falls back to the Swift-side name.
    private func lastStringLiteralArgument(_ attr: AttributeSyntax) -> String? {
        guard case .argumentList(let args) = attr.arguments else { return nil }
        var last: String? = nil
        for arg in args { if let s = plainStringLiteralValue(arg.expression) { last = s } }
        return last
    }

    // Record a `let NAME = "literal"` STRING CONSTANT into the const-string index. ONLY a `let` (not `var`
    // — a var could be reassigned) whose initializer is a PLAIN string literal enters. A second, DIFFERENT
    // literal for the same name marks it ambiguous (nil) so it is never resolved (never guess).
    private func recordConstString(name: String, isLet: Bool, initializer: ExprSyntax?) {
        guard isLet, let initializer, let value = plainStringLiteralValue(initializer) else { return }
        if let existing = constStrings[name] {
            if existing != value { constStrings[name] = String?.none }   // same name, ≠ literal → ambiguous
        } else {
            constStrings[name] = value
        }
    }

    private func boundNames(_ pattern: PatternSyntax) -> [String] {
        if let id = pattern.as(IdentifierPatternSyntax.self) { return [id.identifier.text] }
        if let tuple = pattern.as(TuplePatternSyntax.self) {
            return tuple.elements.flatMap { boundNames($0.pattern) }
        }
        return []   // wildcard / other — binds no name (the <main> collector handles wildcard-only)
    }

    // R85 — the SHARED type-inference authority for a single bound global NAME + its own initializer
    // expression: explicit annotation, an uppercase constructor call, a lowercase free-FACTORY call
    // (deferred — see `globalFactories`), or the `Type.shared` singleton-accessor idiom. Used for BOTH
    // a plain-identifier global binding (`let x = …`, the whole binding's initializer) AND, new in R85,
    // EACH element of a tuple-destructured one (`let (x, y) = (…, …)`, that element's own sub-expression)
    // — one function so the two binder shapes cannot answer a DIFFERENT question about the same
    // initializer, which is exactly the drift that produced R85: a tuple-destructure binder used to run
    // NONE of this logic for any of its names, so a destructured global was untyped (and un-public-marked)
    // regardless of module, not merely invisible cross-module.
    //
    // `isPublicGlobal` is recorded into `globalPublic` on EVERY branch, including the deferred factory
    // one — R79 left the factory branch out of `globalPublic` entirely ("`globalFactories` carries no
    // access level"), which is the other half of R85: the name was typed, eventually, by Driver's later
    // pass, but never entered the public-visibility set at all, so it could never reach
    // `publicGlobalTypesByModule` no matter when its type resolved. The FACT of being public is known
    // right here, at parse time, independent of whether the type resolves now or later.
    private func inferGlobalType(name: String, annotation: TypeSyntax?, initExpr: ExprSyntax?, isPublicGlobal: Bool) {
        if let ann = annotation {
            let info = typeName(ann)
            // SOUNDNESS R994 — THE CONTAINER FACTS ARE NOT AN ALTERNATIVE TO THE NAME. `Set<Ctx>` has the
            // name `Set`, so the `else` below never asked for its element, and no arm here asked for a
            // dictionary's value at all — `for y in g` / `g["k"]?.invoke()` over a global reached nothing
            // while the identical parameter charged. The stored-property binder records both; so does this.
            if !Self.r994Off {
                let f = declaredFacts(ann)
                if info.name != nil, !info.isFunction, let e = f.arrayElem { globalArrayElem[name] = e }
                if let v = f.dictValue { globalDictValue[name] = v }
            }
            if let tn = info.name, !info.isFunction {
                globalTypes[name] = tn
                identProbe("IDG\t\(file)\t\(name)\tann\t\(tn)")
                if isPublicGlobal { globalPublic.insert(name) }
            } else if let elem = arrayElementName(ann) {
                globalArrayElem[name] = elem
            } else if let mb = metatypeBaseName(ann) {
                // R585 (b7). NOT entered into `globalPublic`: cross-module visibility is derived from
                // `globalTypesByModule`, which this map deliberately is not part of, so a public
                // metatype global is answered within its own module only. Stated as the residual it is.
                globalMetatypes[name] = mb
            } else if let me = metatypeArrayElementName(ann) {
                globalMetatypeArrayElem[name] = me  // R585 (b6), same residual
            }
            return
        }
        guard let initVal = initExpr else { return }
        if let call = initVal.as(FunctionCallExprSyntax.self),
           let ctor = call.calledExpression.as(DeclReferenceExprSyntax.self) {
            if ctor.baseName.text.first?.isUppercase == true {
                globalTypes[name] = ctor.baseName.text
                identProbe("IDG\t\(file)\t\(name)\tctor\t\(ctor.baseName.text)")
                if isPublicGlobal { globalPublic.insert(name) }
            } else {
                // a lowercase callee — a free-FACTORY call (`let x = makeX()`); its return type isn't
                // known until the returns index is built (see `staticFactoryFields`/`globalFactories`).
                globalFactories.append((name, ctor.baseName.text))
                if isPublicGlobal { globalPublic.insert(name) }
            }
        } else if let call = initVal.as(FunctionCallExprSyntax.self), let ma = call.calledExpression.as(MemberAccessExprSyntax.self),
                  let base = ma.base?.as(DeclReferenceExprSyntax.self), base.argumentNames == nil, ma.declName.argumentNames == nil,
                  ma.declName.baseName.text.first?.isUppercase == true {
            // SOUNDNESS R1938 (lane L3) — `let g = Guess.Lib()`: recorded AS SPELLED for the Driver's declaration-scoped decision
            // (`M.N` is M's type only when M is a module this file imports and M's sources declare a TYPE N). Not typed here.
            globalQualCtorsR1938[name] = "\(base.baseName.text).\(ma.declName.baseName.text)"
        } else if let ma = initVal.as(MemberAccessExprSyntax.self),
                  let base = ma.base?.as(DeclReferenceExprSyntax.self),
                  base.baseName.text.first?.isUppercase == true,
                  SINGLETON_ACCESSORS.contains(ma.declName.baseName.text) {
            // `let session = URLSession.shared` — the same singleton-field idiom `fields` recognises
            // for a type member, applied to a module-scope (or tuple-element) global.
            globalTypes[name] = base.baseName.text
            identProbe("IDG\t\(file)\t\(name)\tsingleton\t\(base.baseName.text)")
            if isPublicGlobal { globalPublic.insert(name) }
        } else if let mb = Self.metatypeLiteralR1506(initVal) {
            // SOUNDNESS R1506 — `let gMeta = Loud.self`: the UNANNOTATED spelling of R585's b7 global (same residual).
            globalMetatypes[name] = mb
        }
    }
    /// SOUNDNESS R1506 — the type a metatype LITERAL initializer names (`Loud.self`, `A.B.self`), or nil. Type-spelled
    /// components only: `x.self` on a VALUE is legal Swift and names no metatype. Read sites still pass the base through
    /// `metatypeBaseResolvable` / `metatypeBaseAnswerable`, exactly as an annotated `Loud.Type` does.
    static func metatypeLiteralR1506(_ e: ExprSyntax) -> String? {
        guard !CallCollector.r1506Off, let ma = e.as(MemberAccessExprSyntax.self), ma.declName.baseName.text == "self",
              var cur = ma.base else { return nil }
        var parts: [String] = []
        while true {
            if let dr = cur.as(DeclReferenceExprSyntax.self) { parts.insert(dr.baseName.text, at: 0); break }
            guard let m = cur.as(MemberAccessExprSyntax.self), let b = m.base else { return nil }
            parts.insert(m.declName.baseName.text, at: 0); cur = b
        }
        guard parts.allSatisfy({ CallCollector.typeLikeName($0) }) else { return nil }
        return parts.joined(separator: ".")
    }

    /// The access modifier written on a declaration, or "" when it has none. `open` and `package` are
    /// kept as themselves — collapsing either into `public` would be a guess in the direction that
    /// silently widens visibility.
    private func accessModifier(_ mods: DeclModifierListSyntax?) -> String {
        for m in mods ?? [] {
            let t = m.name.text
            if ["private", "fileprivate", "internal", "package", "public", "open"].contains(t) { return t }
        }
        return ""
    }

    /// SOUNDNESS R265 — the EFFECTIVE access of a member declared at the current `typeStack` depth.
    /// `own` is its own modifier (""` when absent). Two Swift rules, both load-bearing:
    ///   * a member with no modifier defaults to `internal`, EXCEPT directly inside an `extension` that
    ///     carries one, where the extension's level becomes the default;
    ///   * the result is capped by every enclosing declaration — `public func` inside an `internal class`
    ///     is internal, and a member of a file-scoped (`private`/`fileprivate`) type is file-scoped.
    /// A type-level `private` is file-scoped rather than declaration-scoped (Swift treats a `private`
    /// top-level or nested TYPE as visible within its file), so it caps at `fileprivate`, never at
    /// `private` — capping harder would under-report visibility and reintroduce R255's silence.
    private func effectiveAccess(own: String) -> String {
        let order = ["private": 0, "fileprivate": 1, "internal": 2, "package": 3, "public": 4, "open": 5]
        var level = own.isEmpty ? (accessStack.last.flatMap { $0.isEmpty ? nil : $0 } ?? "internal") : own
        // the extension-default rule above may hand back `private`; a `private extension`'s members are
        // fileprivate in Swift, not declaration-private.
        if own.isEmpty, level == "private" { level = "fileprivate" }
        for enclosing in accessStack where !enclosing.isEmpty {
            let capped = enclosing == "private" ? "fileprivate" : enclosing
            if (order[capped] ?? 2) < (order[level] ?? 2) { level = capped }
        }
        return level
    }

    private func pushType(_ name: String, inheritance: InheritanceClauseSyntax?, attributes: AttributeListSyntax? = nil,
                          isExtension: Bool = false, modifiers: DeclModifierListSyntax? = nil) {
        typeStack.append(name)
        accessStack.append(accessModifier(modifiers))
        selfElementStack.append(nil)   // extensions with a `where Element: P` overwrite this below
        if !CallCollector.r1499Off {   // SOUNDNESS R1499
            if attributes?.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "objcMembers" }) == true {
                objcMembersTypesR1499.insert(name)
            }
            for (i, it) in (inheritance?.inheritedTypes ?? []).enumerated() {
                let spelled = it.type.trimmedDescription
                let nm = typeName(it.type).name ?? spelled
                inheritSpellingsR1499[name, default: []].append((nm, i == 0 && !isExtension, spelled.contains("<")))
            }
        }
        localTypes.insert(name)
        localTypePaths.insert(typeStack.joined(separator: "."))
        // An `extension` does not DECLARE the type — it adds to whatever (possibly platform) type already
        // exists. Only a real definition shadows the κ table (see declaredTypes' note).
        if !isExtension {
            declaredTypes.insert(name)
            declaredTypePaths.insert(typeStack.joined(separator: "."))
            // ⟨0.33.1⟩ `ifConfigDepth == 0` means THIS declaration is not `#if`-gated — see
            // `declaredTypesUnconditional`'s doc. A name declared BOTH unconditionally (here or
            // elsewhere) and conditionally still ends up in this set (Driver unions per-file), which is
            // right: a real, in-tree declaration exists, so winner-take-all still applies.
            if ifConfigDepth == 0 { declaredTypesUnconditional.insert(name) }
            if ifConfigDepth == 0 { declUncondPathsR1714.insert(typeStack.joined(separator: ".")) }
            else { declCondPathsR1714.insert(typeStack.joined(separator: ".")) }
        }
        let selfPath = typeStack.joined(separator: ".")
        for inh in inheritance?.inheritedTypes ?? [] {
            if let pname = typeName(inh.type).name {
                conformers[pname, default: []].append(name)
                if isExtension, typeStack.count == 1 { extensionConformancesR1938.append((name, pname)) }
                // R266 — the same edge, recorded against the subtype's FULL PATH. An `extension S: P`
                // conformance counts exactly as a declaration-site one does, so this is not gated on
                // `isExtension`.
                pathSupers[selfPath, default: []].append(pname)
            }
        }
        // `@dynamicMemberLookup` — a member access `p.x` on this type desugars to the dynamic
        // subscript, whose effect cannot be statically pinned to the runtime member name. A read of
        // an UNDECLARED member on such a type is honest Unknown (modeled in CallCollector).
        for attr in attributes ?? [] {
            if let a = attr.as(AttributeSyntax.self) {
                let an = a.attributeName.trimmedDescription
                if an == "dynamicMemberLookup" { dynamicMemberTypes.insert(name) }
                // A `@propertyWrapper` type: `@Wrapper var p` desugars `p` to `_p.wrappedValue`, so a
                // read/write of the wrapped property runs the wrapper's wrappedValue accessor. Record
                // the wrapper TYPE so CallCollector can edge a wrapped-property access to it.
                if an == "propertyWrapper" { propertyWrapperTypes.insert(name) }
                // A `@resultBuilder` type: a func annotated `@ThisBuilder` has its body transformed into
                // `ThisBuilder.buildBlock(...)` etc — so the builder's build methods RUN when the func is
                // called. Record the type so Driver can edge such a func to its build* units (R29).
                if an == "resultBuilder" { resultBuilderTypes.insert(name) }
                // A `@globalActor` type (`@globalActor actor DBActor { … }`): a decl annotated `@DBActor`
                // is isolation-checked at compile time only — no member is synthesized, no body supplied —
                // so it is the one capitalized decl-attribute explanation that is NOT an attached macro.
                // See `typeMacroAttrs`'s note; only a LOCALLY-declared global actor is exempted this way.
                if an == "globalActor" { globalActorTypes.insert(name) }
            }
        }
        // capitalized @-attributes on the TYPE decl itself (`@Observable class Store`) — raw and
        // unfiltered, same discipline as `FnInfo.uppercaseAttrs`: this pass records candidates, Driver
        // (after every file's tables are unioned) decides what they mean.
        for attr in attributes ?? [] {
            if let a = attr.as(AttributeSyntax.self) {
                let an = a.attributeName.trimmedDescription
                if an.first?.isUppercase == true { typeMacroAttrs[name, default: []].append(an) }
            }
        }
    }

    // Enum case associated-value types: `case active(Client)` → caseAssoc["active"] = {"Client"}.
    // Used to type a `case .active(let c)` binding (switch/if-case) so `c.method()` resolves. Only the
    // SINGLE-associated-value form is recorded; an unambiguous case name (one assoc type project-wide)
    // is bindable, an ambiguous one (`.success(A)` vs `.success(B)`) is left unbound — never guess.
    override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind {
        if !Self.r1272Off, let ty = typeStack.last {   // SOUNDNESS R1272 — every payload, any arity
            let scopes = typeStack.flatMap { $0.split(separator: ".").map(String.init) }
            let leaf = ty.split(separator: ".").last.map(String.init) ?? ty
            for el in node.elements {
                for p in el.parameterClause?.parameters ?? [] {
                    for n in [typeName(p.type).name].compactMap({ $0 }) + genericArgumentNames(p.type) {
                        enumPayloadsR1272.append((leaf, n, scopes))
                    }
                }
            }
        }
        for el in node.elements {
            guard let params = el.parameterClause?.parameters, params.count == 1 else { continue }
            // SOUNDNESS R585 (b10) — `case c(CBase.Type)`. `typeName` answers nil for a metatype, so the
            // `guard` below dropped the case entirely and `if case .c(let t) = h { t.validate() }` bound
            // an untyped name.
            if let mb = metatypeBaseName(params.first!.type) {
                caseAssocMetatype[el.name.text, default: []].insert(mb)
                continue
            }
            guard let t = typeName(params.first!.type).name else { continue }
            caseAssoc[el.name.text, default: []].insert(t)
            if !typeStack.isEmpty { caseAssocByEnumR1938[typeStack.joined(separator: "."), default: [:]][el.name.text, default: []].insert(t) }
        }
        return .visitChildren
    }

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if let first = node.path.first { imports.append(first.name.text) }
        return .skipChildren
    }
    // `typealias Proc = Process` — record name -> underlying SIMPLE type name. Only a resolvable simple
    // name (peeling Optional/some/any/single-tuple) is recorded; a function/generic/tuple alias is left
    // out (no single κ-relevant type). The CallCollector resolves a receiver/type spelling through these.
    override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
        let t = typeName(node.initializer.value)
        // SOUNDNESS R992 — a CONTAINER alias, recorded beside (never instead of) the name table below.
        if !Self.r992Off, declaredFacts(node.initializer.value).hasContainerFact {
            let key = typeStack.last.map { "\($0).\(node.name.text)" } ?? node.name.text
            containerAliasDecls[key, default: []].append(node.initializer.value)
        }
        if let underlying = t.name {
            typeAliases[node.name.text] = underlying
            if typeStack.isEmpty { fileTypeAliases[node.name.text] = underlying }   // VEIN A(i) N-d
            if typeStack.isEmpty, ["private", "fileprivate"].contains(accessModifier(node.modifiers)) {   // R1497
                filePrivateTypeAliases.insert(node.name.text)
            }
            if let owner = typeStack.last { memberTypeAliases[owner, default: [:]][node.name.text, default: []].insert(underlying) }
            if !CallCollector.r1492MOff, !typeStack.isEmpty {
                memberTypeAliasesByPath[typeStack.joined(separator: "."), default: [:]][node.name.text, default: []].insert(underlying)
            }
            // ONLY INSIDE A `#if`, and the corpus is why. The first cut recorded every declaration, and
            // `typeAliasArms` is keyed by the BARE name and unioned across files — so two UNRELATED
            // aliases sharing a name in different scopes (`extension A { typealias Value = … }` beside
            // `extension B { typealias Value = … }`) became an "arm set" and the call-edge site charged
            // both. Measured over 14 real Swift projects: 117 rows moved, and the sample read was
            // SwiftUI view bodies gaining a fabricated `Unknown` from `dispatch:` edges to types their
            // code never names. That is the bare-name merge hazard this engine already carries,
            // AMPLIFIED by the fix rather than caused by it — which is exactly how a union over-charges.
            //
            // A conditional-compilation arm is the only thing R429 is about: `ifConfigDepth > 0` means
            // this declaration sits in a `#if`/`#else` clause, so a second declaration of the same name
            // is the alternative build's, not an unrelated scope's.
            if ifConfigDepth > 0 {
                typeAliasArms[node.name.text, default: []].insert(underlying)
                aliasCondPathsR1714.insert((typeStack + [node.name.text]).joined(separator: "."))
            }
        }
        // R178 — …and the branch the `if` above cannot take: a FUNCTION-typed alias has no name at all.
        // See `fnTypeAliases` for what read the dropped flag and what it cost.
        if t.isFunction { fnTypeAliases.insert(node.name.text) }
        return .skipChildren
    }
    // TYPE-LEVEL generic bounds (`struct Pipe<T: Saver>` / `… where T: Saver`) — recorded so a stored field
    // typed `T` resolves to its bound `Saver`, letting `item.save()` dispatch (else it read silent-pure, R27).
    /// `memberLevel` — this clause is a MEMBER's own `where`, not the type's or an extension's. Such a
    /// clause is read for ONE thing: a same-type requirement binding one of the enclosing type's params to
    /// a FUNCTION TYPE (`func run() where F == (Int) -> Bool`), which is a fact about the type's field and
    /// nothing else. Every other requirement there is scoped to the MEMBER and constrains the member's own
    /// generics as often as the type's, so recording it type-wide is simply wrong.
    ///
    /// MEASURED, twice, on swift-nio, and both were defects in this change before they were guards:
    /// `func unwrap<NewValue>(orError:) -> EventLoopFuture<NewValue> where Value == NewValue?`
    /// (EventLoopFuture.swift:1875) recorded `EventLoopFuture.Value -> NewValue`, a name nothing declares;
    /// and reading member-level CONFORMANCE requirements type-wide moved four real rows in the corpus A/B
    /// (`EventLoopFuture._reduceSuccesses0`/`_reduceCompletions0` each lost a call edge). With this gate
    /// the whole 16-package A/B is byte-identical.
    private func recordTypeGenerics(_ name: String, _ clause: GenericParameterClauseSyntax?, _ whereClause: GenericWhereClauseSyntax?,
                                    memberLevel: Bool = false) {
        for gp in clause?.parameters ?? [] {
            typeGenericParamNames[name, default: []].insert(gp.name.text)
            if let it = gp.inheritedType, let b = typeName(it).name {
                typeGenericBounds[name, default: [:]][gp.name.text] = b
                typeDeclGenericBounds[name, default: [:]][gp.name.text] = b   // R1463
                typeDeclGenericBoundsAllR1677[name, default: [:]][gp.name.text, default: []] += requiredProtocolNames(it)   // R1677
            }
        }
        if clause != nil, !memberLevel {   // R1463 — the declaration's own `where T: P`
            for req in whereClause?.requirements ?? [] {
                if case .conformanceRequirement(let c) = req.requirement,
                   let l = typeName(c.leftType).name, let r = typeName(c.rightType).name,
                   typeGenericParamNames[name]?.contains(l) == true {
                    typeDeclGenericBounds[name, default: [:]][l] = r
                    typeDeclGenericBoundsAllR1677[name, default: [:]][l, default: []] += requiredProtocolNames(c.rightType)   // R1677
                }
            }
        }
        for req in whereClause?.requirements ?? [] {
            switch req.requirement {
            case .conformanceRequirement(let c):
                guard !memberLevel,
                      let l = typeName(c.leftType).name, let r = typeName(c.rightType).name else { continue }
                typeGenericBounds[name, default: [:]][l] = r
            case .sameTypeRequirement(let s):
                // R243 — `extension Gen where F == (Int) -> Bool`. Only the CONFORMANCE kind was read, so
                // a same-type requirement was dropped whole and a field typed `F` stayed the bare,
                // forever-unresolved param name: `Gen.run`, which does `v.filter(op)`, was ABSENT from
                // `functions[]` while the same engine disclosed a directly-typed closure property
                // (`dispatch:Direct.cb`) and a protocol-typed one. Ground truth EXECUTED — the file is
                // really deleted.
                //
                // AND THE ROW'S OWN FRAMING IS WRONG FOR THIS ENGINE, measured: `extension Gen where
                // F: RunnerC` — the constraint on the EXTENSION, exactly where the row says the defect
                // lives — is disclosed correctly, identically to the declaration-bound `struct
                // Gen<F: RunnerC>` form. WHERE the constraint sits is not the discriminator here; WHAT
                // KIND OF REQUIREMENT it is, is. `==` was never read. (Swift also forbids a same-type
                // requirement to a concrete type on the declaring type's own clause — "same-type
                // requirement makes generic parameter non-generic" — so this requirement can ONLY ever
                // appear on an extension or a member, which is what makes the two axes look identical.)
                guard let lt = typeSyntax(s.leftType), let rt = typeSyntax(s.rightType) else { continue }
                let l = typeName(lt), r = typeName(rt)
                // WHICH SIDE NAMES THE PARAM is decided by a fact about the grammar, not by the author's
                // order: a generic parameter is always a bare identifier, so a FUNCTION TYPE is never the
                // param. `F == (Int) -> Bool` and `(Int) -> Bool == F` are the same requirement and both
                // land here.
                if l.isFunction != r.isFunction {
                    if let p = (l.isFunction ? r.name : l.name) { typeGenericFnParams[name, default: []].insert(p) }
                } else if !memberLevel, !l.isFunction, let p = l.name, let o = r.name, o != p,
                          desugaredType(rt).is(IdentifierTypeSyntax.self),   // R976: `Optional<X>` is `X?`
                          typeGenericParamNames[name]?.contains(p) == true,
                          typeGenericParamNames[name]?.contains(o) != true {
                    // `F == SomeConcreteType` — an EXACT type, strictly more precise than a protocol
                    // bound, so it feeds the same index the conformance kind does. Gated on `p` being a
                    // KNOWN generic param of this type, because with both sides bare identifiers nothing
                    // in the syntax says which is which: `where F.Element == String` would otherwise
                    // record a bound for whatever `typeName` makes of the left member type. `rt` must be a
                    // plain `IdentifierTypeSyntax` — `NewValue?` and `T.Element` are not bounds — and `o`
                    // must not be another of THIS type's own params. Conservative in the direction that
                    // loses precision, never disclosure: an unrecorded bound is exactly the pre-R243
                    // behaviour. See `memberLevel` for the member-level case and what it measured.
                    typeGenericBounds[name, default: [:]][p] = o
                }
            default:
                continue
            }
        }
    }

    /// The `TypeSyntax` inside a same-type requirement's side. swift-syntax models each side as a
    /// `.type`/`.expr` choice (the expr case is the value-generics spelling, `let N == 4`), and only the
    /// type case can name a generic parameter or a function type.
    private func typeSyntax(_ side: SameTypeRequirementSyntax.LeftType) -> TypeSyntax? {
        if case .type(let t) = side { return t }
        return nil
    }
    private func typeSyntax(_ side: SameTypeRequirementSyntax.RightType) -> TypeSyntax? {
        if case .type(let t) = side { return t }
        return nil
    }
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        classNames.insert(node.name.text)   // R1105 audit — the implicit-`self` dispatch arm (Driver) asks only of a CLASS
        recordTypeGenerics(node.name.text, node.genericParameterClause, node.genericWhereClause)
        recordLocalGenericOrder(node.name.text, node.genericParameterClause)   // R1044 residual
        pushType(node.name.text, inheritance: node.inheritanceClause, attributes: node.attributes,
                 modifiers: node.modifiers); return .visitChildren
    }
    override func visitPost(_ node: ClassDeclSyntax) { typeStack.removeLast(); accessStack.removeLast(); selfElementStack.removeLast() }
    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        recordTypeGenerics(node.name.text, node.genericParameterClause, node.genericWhereClause)
        recordLocalGenericOrder(node.name.text, node.genericParameterClause)   // R1044 residual
        recordMemberwiseInit(node)                                              // R1044 residual
        pushType(node.name.text, inheritance: node.inheritanceClause, attributes: node.attributes,
                 modifiers: node.modifiers); return .visitChildren
    }
    override func visitPost(_ node: StructDeclSyntax) { typeStack.removeLast(); accessStack.removeLast(); selfElementStack.removeLast() }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        if !CallCollector.r1490r2Off, node.name.text == "CodingKeys", let owner = typeStack.last {   // SOUNDNESS R1490 residual (2)
            var cases = Set<String>()
            for m in node.memberBlock.members {
                if let c = m.decl.as(EnumCaseDeclSyntax.self) { for el in c.elements { cases.insert(el.name.text) } }
            }
            codingKeysR1490[typeStack.joined(separator: "."), default: []].formUnion(cases)
            codingKeysR1490[owner, default: []].formUnion(cases)
        }
        recordTypeGenerics(node.name.text, node.genericParameterClause, node.genericWhereClause)
        recordLocalGenericOrder(node.name.text, node.genericParameterClause)   // R1044 residual
        pushType(node.name.text, inheritance: node.inheritanceClause, attributes: node.attributes,
                 modifiers: node.modifiers); return .visitChildren
    }
    override func visitPost(_ node: EnumDeclSyntax) { typeStack.removeLast(); accessStack.removeLast(); selfElementStack.removeLast() }
    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        recordTypeGenerics(node.name.text, node.genericParameterClause, node.genericWhereClause)
        recordLocalGenericOrder(node.name.text, node.genericParameterClause)   // R1044 residual
        pushType(node.name.text, inheritance: node.inheritanceClause, attributes: node.attributes,
                 modifiers: node.modifiers); return .visitChildren
    }
    override func visitPost(_ node: ActorDeclSyntax) { typeStack.removeLast(); accessStack.removeLast(); selfElementStack.removeLast() }
    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        // A non-identifier extended type (`extension [Foo]`, `extension Optional<X>`) needs a
        // STABLE name — the old "?" fallback merged every such extension into one phantom unit
        // ("?.name" showed up as a caller in the swift-argument-parser probe), cross-wiring their
        // methods. The trimmed source text is unique per type; spaces drop for qual hygiene.
        let name = typeName(node.extendedType).name
            ?? node.extendedType.trimmedDescription.replacingOccurrences(of: " ", with: "")
        pushType(name, inheritance: node.inheritanceClause, isExtension: true, modifiers: node.modifiers)
        // A conditional-conformance extension of a COLLECTION (`extension Array where Element: Saveable`):
        // record self's element bound so a bare `forEach { $0.persist() }` over self dispatches (R28). The
        // element param is Swift's collection convention `Element`; a `where Element: P` requirement gives P.
        for req in node.genericWhereClause?.requirements ?? [] {
            guard case .conformanceRequirement(let c) = req.requirement,
                  typeName(c.leftType).name == "Element", let bound = typeName(c.rightType).name else { continue }
            selfElementStack[selfElementStack.count - 1] = bound
        }
        // GENERAL conditional conformance of a USER type (`extension Box: Greeter2 where T: Greeter2`):
        // `Element` above is Swift's own collection convention, one name out of however many a type
        // actually declares — a plain `struct Box<T>` extension needs the SAME requirement recorded under
        // its own param name, not just under the literal string "Element". `recordTypeGenerics` (used for
        // a type's OWN generic clause everywhere else) is exactly that general form, so run it here too;
        // it is additive with the `Element`/`selfElementStack` special case above, not a replacement for
        // it (that one feeds a DIFFERENT consumer — `elementTypeOf`'s `self` case in CallCollector — which
        // still needs its own bound). See `unresolvedGenericFields`'s doc for why a field typed by this
        // bound cannot always be resolved here, in this same pass.
        recordTypeGenerics(name, nil, node.genericWhereClause)
        return .visitChildren
    }
    override func visitPost(_ node: ExtensionDeclSyntax) { typeStack.removeLast(); accessStack.removeLast(); selfElementStack.removeLast() }

    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        // ⟨0.23⟩ A protocol is a TYPE PATH for `typeSurface.returns`, and `func make() -> SomeProtocol`
        // is the most idiomatic Swift factory there is. It deliberately does NOT go through `pushType`
        // (a protocol name in `conformers` would pollute the concrete-dispatch CHA), so it is recorded
        // here alone. What the consumer then keys — `<pkg>#Proto.method` — names a REQUIREMENT with no
        // body, and is answered only by an `interfaceUnion` entry the producer emits under
        // CANDOR_WORKSPACE_CHAIN. Without one the lookup misses and falls to half 1's disclosure, so the
        // two mechanisms are LAYERED, never redundant, and the unanswerable key is never silence.
        let protoPath = typeStack.isEmpty ? node.name.text
                                          : typeStack.joined(separator: ".") + "." + node.name.text
        if ifConfigDepth > 0 { declCondPathsR1714.insert(protoPath) } else { declUncondPathsR1714.insert(protoPath) }
        localTypePaths.insert(protoPath)
        protocolPaths.insert(protoPath)       // ⟨0.39⟩ the wire spelling — see `protocolPaths`
        var methods = Set<String>()
        // R578 — the protocol's ASSOCIATED TYPES and primary associated types: names that are not types.
        var assocTypes = Set<String>()
        for member in node.memberBlock.members {
            if let a = member.decl.as(AssociatedTypeDeclSyntax.self) {
                assocTypes.insert(a.name.text)
                // SOUNDNESS R1492 — ONE nominal bound only; a composition or no bound leaves it unrecorded.
                if !CallCollector.r1492AOff, let inh = a.inheritanceClause?.inheritedTypes, inh.count == 1,
                   let b = typeName(inh.first!.type).name, !typeName(inh.first!.type).isFunction {
                    assocTypeBounds[node.name.text, default: [:]][a.name.text] = b
                }
            }
        }
        for p in node.primaryAssociatedTypeClause?.primaryAssociatedTypes ?? [] { assocTypes.insert(p.name.text) }
        lgAssocNames.formUnion(assocTypes)   // SOUNDNESS R1044 residual — see `LocalGenericFacts.nonTypeNames`
        assocTypesByProtocolR1938[protoPath, default: []].formUnion(assocTypes)   // SOUNDNESS R1938 LS
        for member in node.memberBlock.members {
            if let f = member.decl.as(FunctionDeclSyntax.self) { methods.insert(f.name.text) }
            // PROPERTY requirements (`var payload: Int { get }`) and SUBSCRIPT requirements — recorded
            // so a protocol-typed property/subscript READ can dispatch CHA to conformers' accessor units
            // (the property-requirement dispatch hole: only function requirements were known).
            else if let v = member.decl.as(VariableDeclSyntax.self) {
                for b in v.bindings {
                    if let n = b.pattern.as(IdentifierPatternSyntax.self)?.identifier.text {
                        protocolMethods[node.name.text, default: []].insert(n)
                        protocolPropNames[node.name.text, default: []].insert(n)   // R904
                        // SOUNDNESS R563 — …and whether that requirement is FUNCTION-TYPED. `static var
                        // maker: (Int) -> Int { get }` is INVOKED (`P.maker(v)`), not dispatched: what
                        // runs is whatever closure the conformer stored, and a conformer satisfying it
                        // with `static let maker = sink` has a real but PURE accessor unit — so routing
                        // the call through the CHA resolves to that unit and certifies purity over a
                        // closure that reaches the network. The CONCRETE spelling of the identical call,
                        // `EffPrim.maker(v)` with no generics and no protocol, answers `Unknown` (measured
                        // on a three-control fixture), so this set exists to make the generic spelling
                        // give the SAME answer rather than a second, more confident one (§F1.3).
                        if let ann = b.typeAnnotation, typeName(ann.type).isFunction {
                            protocolFnTypedMembers.insert("\(node.name.text).\(n)")
                        }
                        // SOUNDNESS R578 — the requirement's declared type, for the receiver resolver.
                        if let ann = b.typeAnnotation, let tn = typeName(ann.type).name, !typeName(ann.type).isFunction,
                           tn != "Self", !assocTypes.contains(tn), !tn.hasPrefix("Self.") {
                            protocolPropTypes[node.name.text, default: [:]][n] = tn
                        }
                    }
                }
            } else if member.decl.is(SubscriptDeclSyntax.self) {
                protocolMethods[node.name.text, default: []].insert("subscript")
            }
            // SOUNDNESS R563 — AN `init` REQUIREMENT IS A REQUIREMENT. `InitializerDeclSyntax` is not a
            // `FunctionDecl`, so `protocol Prim { init(sink: Int) }` recorded NOTHING here and
            // `protoOrSuperDeclares(Prim, "init")` answered false — which is the guard every protocol-CHA
            // site passes through. So `P(sink: v)` inside `func f<P: Prim>(…)` could not resolve to the
            // conformers' initializers even once the call site named the dispatch: the member space said
            // the protocol has no such member. Same shape as the property/subscript lines above, which
            // exist because function requirements were once the only kind this loop knew.
            else if member.decl.is(InitializerDeclSyntax.self) {
                protocolMethods[node.name.text, default: []].insert("init")
            }
        }
        protocolMethods[node.name.text, default: []].formUnion(methods)
        // SUPER-PROTOCOLS (`protocol Sub: Sup`): a Sup method is callable on a `Sub`-bound / `any Sub`
        // receiver, and Sub's conformers provide the inherited witness. Record the inheritance in a
        // DEDICATED map (NOT `conformers` — a protocol name there would pollute a concrete-dispatch CHA
        // and its `impls.count == conf.count` guard, forcing spurious Unknown). Driver walks this map
        // transitively so the dispatch gate accepts an INHERITED member while still CHA-ing over the
        // sub's own concrete conformers. Without it the super-protocol clause was dropped (this visit
        // does NOT go through `pushType`) and `s.base()` (base ∈ Sup) read silent-pure.
        for inh in node.inheritanceClause?.inheritedTypes ?? [] {
            if let pname = typeName(inh.type).name {
                protocolSupers[node.name.text, default: []].insert(pname)
            }
            // SOUNDNESS R1677 — `protocol Y: P & Q` inherits EVERY member of the composition, not just the first R1676 named.
            if !r1677Off { for n in requiredProtocolNames(inh.type) { protocolSupers[node.name.text, default: []].insert(n) } }
        }
        return .skipChildren
    }

    // Field types (for `self.f()` / `d.f()` resolution and fn-typed-field Unknown) — and ACCESSOR
    // UNITS: a computed getter, get/set block, didSet/willSet observer, or lazy initializer has a
    // BODY that runs (the fuzz probe found all four silently pure — the TS engine's property-arrow
    // hole, Swift edition). Each body collects under `Type.property`; duplicate quals union.
    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        if !typeStack.isEmpty, !CallCollector.r1499Off {   // SOUNDNESS R1499
            for b in node.bindings { for n in CallCollector.patternNames(b.pattern) { memberVarNamesR1499.insert(n) } }
        }
        // SOUNDNESS R1895 — a MODULE-SCOPE `@TaskLocal var n` (the only other place the macro may sit): recorded in
        // `wrappedProps` under the sentinel owner `moduleScopeOwner`, which no type name can equal, so every
        // type-keyed reader of the map is unaffected.
        if typeStack.isEmpty,
           node.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "TaskLocal" }) {
            for b in node.bindings { for n in CallCollector.patternNames(b.pattern) { wrappedProps[moduleScopeOwner, default: [:]][n] = "TaskLocal"; wrappedPropsQ[moduleScopeOwner, default: [:]][n] = "TaskLocal" } }
        }
        if let ty = typeStack.last {
            let tyPath = typeStack.joined(separator: ".")
            let isStatic = node.modifiers.contains { $0.name.text == "static" || $0.name.text == "class" }
            for binding in node.bindings {
                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
                    // a TUPLE-destructured type member (`static let (a, b) = effectfulInit()`): the
                    // IdentifierPattern-only guard would drop its initializer effect (the member-branch
                    // sibling of the global tuple hole). A STATIC/lazy tuple property is a first-touch
                    // init, exactly like the global — mint a per-name unit for the shared initializer.
                    // (The field/wrapper/type machinery below needs a single name; a tuple member has no
                    // field type to record. An INSTANCE tuple stored property runs in the ctor and is a
                    // rarer residual, noted in the log.)
                    let tnames = boundNames(binding.pattern)
                    if !tnames.isEmpty, let init0 = binding.initializer,
                       (isStatic || node.modifiers.contains(where: { $0.name.text == "lazy" })) {
                        for nm in tnames {
                            var info = FnInfo(qual: "\(tyPath).\(nm)", loc: loc(binding))
                            info.simpleQual = "\(ty).\(nm)"
                            info.body = Syntax(init0.value)
                            info.isAccessor = true
                            fns.append(info)
                        }
                    }
                    continue
                }
                let qual = "\(tyPath).\(name)"          // fully-qualified nested path
                let simpleQual = "\(ty).\(name)"
                if name == "projectedValue" {   // SOUNDNESS R1904
                    var pv = "?"
                    if let ann = binding.typeAnnotation {
                        let i = typeName(ann.type)
                        if let tn = i.name, !i.isFunction, tn != "Self", typeGenericParamNames[ty]?.contains(tn) != true,
                           !isOpaqueParam(ann.type) { pv = tn }
                    }
                    if let old = projectedValueTypes[ty], old != pv { projectedValueTypes[ty] = "?" } else { projectedValueTypes[ty] = pv }
                }
                if !CallCollector.r1490r2Off, !isStatic, binding.accessorBlock.map({ ab -> Bool in
                    guard case .accessors(let list) = ab.accessors else { return false }   // a getter body
                    return list.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
                }) ?? true {
                    storedFieldsR1490[tyPath, default: []].append(name)                 // SOUNDNESS R1490 residual (2)
                    if tyPath != ty { storedFieldsR1490[ty, default: []].append(name) }
                }
                // CONST-STRING PROPAGATION — a `static let NAME = "literal"` type member. Keyed by SIMPLE
                // name (a bare/interpolation/concat reference names it without the type path). Only static
                // (a global-equivalent, fixed once); an instance stored `let` is per-object and reached via
                // `self.x`, not a bare name, so it stays out of the bare-name index.
                if isStatic, node.bindingSpecifier.text == "let", binding.accessorBlock == nil {
                    recordConstString(name: name, isLet: true, initializer: binding.initializer?.value)
                }
                // the property's declared type — used to TYPE a setter's implicit param so an effect
                // reached THROUGH it (`set { newValue.write(toFile:) }`) resolves (else newValue is an
                // untyped bare identifier and the member call reads silent-pure). nil ⇒ inferred type, skip.
                let propType = binding.typeAnnotation.flatMap { typeName($0.type).name }
                // (body, the setter param to type as `propType`) — nil for a getter/lazy/static-init body.
                var accessorBodies: [(body: Syntax, setterParam: String?)] = []
                var setterSideBodies: Set<SyntaxIdentifier> = []   // R1105/R1106
                if let ab = binding.accessorBlock {
                    let computed: Bool
                    if case .accessors(let l) = ab.accessors {
                        computed = l.contains { ["get", "_read", "unsafeAddress"].contains($0.accessorSpecifier.text) }
                    } else { computed = true }
                    if computed { computedFieldNames[ty, default: []].insert(name) }
                    switch ab.accessors {
                    case .getter(let items): accessorBodies.append((Syntax(items), nil))
                    case .accessors(let list):
                        for acc in list {
                            guard let b = acc.body else { continue }
                            if ["set", "willSet", "didSet", "_modify", "modify"].contains(acc.accessorSpecifier.text) {
                                setterSideBodies.insert(Syntax(b).id)
                            }
                            // set/willSet ⇒ `newValue`; didSet ⇒ `oldValue`; each renamable via `set(x)`.
                            let sp: String?
                            switch acc.accessorSpecifier.text {
                            case "set", "willSet": sp = acc.parameters?.name.text ?? "newValue"
                            case "didSet":         sp = acc.parameters?.name.text ?? "oldValue"
                            default:               sp = nil   // get — no implicit value param
                            }
                            accessorBodies.append((Syntax(b), sp))
                        }
                    }
                }
                if binding.accessorBlock == nil { storedNamesR2047.insert("\(ty).\(name)"); storedNamesR2047.insert("\(tyPath).\(name)") }   // R2047
                if isStatic { staticMembersR2045.insert("\(ty).\(name)"); staticMembersR2045.insert("\(tyPath).\(name)") }   // R2045
                if node.modifiers.contains(where: { $0.name.text == "lazy" }), let init0 = binding.initializer {
                    accessorBodies.append((Syntax(init0.value), nil)) // lazy init runs at first ACCESS
                }
                // `static let/var x = <expr>` — the initializer runs at FIRST ACCESS (Swift statics are
                // lazy, like a JVM <clinit>), so its body is a unit charged to the first-touch read site
                // (CallCollector edges a `Type.x` read to it). An INSTANCE stored property's init runs in
                // the synthesized `init` (a different, already-collected unit) and is NOT first-touch —
                // so only statics are collected here; lazy vars are already handled above.
                if isStatic, binding.accessorBlock == nil,
                   !node.modifiers.contains(where: { $0.name.text == "lazy" }),
                   let init0 = binding.initializer {
                    accessorBodies.append((Syntax(init0.value), nil))
                }
                // An INSTANCE STORED property's initializer (`let session = makeSession()`) runs during
                // CONSTRUCTION — in every init, before its body. With an EXPLICIT init the field init
                // merges into that collected `<Type>.init` unit (duplicate quals union); but with a
                // SYNTHESIZED init (no explicit init) there is no such unit and the initializer's effects
                // were ORPHANED (a `let db = Connection(...)` dependency-wiring read pure at the
                // construction site). Collect the initializer under `<Type>.init` so `Type()` edges to it
                // either way. (Static/lazy are handled above as first-touch reads, not construction.)
                // GATE on the binding being a DIRECT type member (parent is a MemberBlockItem). The
                // visitor descends into accessor bodies (returns .visitChildren), so a `let p = Process()`
                // NESTED in a computed getter is re-visited here with `typeStack.last` still the enclosing
                // type — and (no accessorBlock + an initializer) it satisfied this S-init shape, fabricating
                // the getter's effect onto `<Type>.init`/construction even when the property is never read.
                if node.parent?.is(MemberBlockItemSyntax.self) == true,
                   !isStatic, binding.accessorBlock == nil,
                   !node.modifiers.contains(where: { $0.name.text == "lazy" }),
                   let init0 = binding.initializer {
                    var info = FnInfo(qual: "\(tyPath).init", loc: loc(binding))
                    info.simpleQual = "\(ty).init"
                    info.enclosingType = ty
                    info.enclosingTypePath = tyPath
                    info.body = Syntax(init0.value)
                    fns.append(info)
                }
                // FINDING 2 — a stored CLOSURE-valued property (`let f: (Int)->Void = { … }`): the closure
                // body runs when the property is INVOKED (`f(0)` / `map(f)`), not at construction. Collect it
                // as its OWN property-scoped accessor unit `<Type>.f` so an invocation can edge to JUST this
                // closure's effects (property-scoped — a pure closure property's unit is pure, contributing
                // nothing; no flood, no fabrication). Record the name so CallCollector recognises the
                // invocation. GATE on a DIRECT type member (not a closure nested in a getter, like the
                // S-init guard above) and an initializer that is genuinely a CLOSURE literal.
                if node.parent?.is(MemberBlockItemSyntax.self) == true,
                   binding.accessorBlock == nil,
                   !node.modifiers.contains(where: { $0.name.text == "lazy" }),
                   let init0 = binding.initializer,
                   init0.value.as(ClosureExprSyntax.self) != nil {
                    var info = FnInfo(qual: qual, loc: loc(binding))
                    info.simpleQual = simpleQual
                    info.enclosingType = ty
                    info.enclosingTypePath = tyPath
                    info.body = Syntax(init0.value)
                    info.isAccessor = true
                    fns.append(info)
                    closureFields[ty, default: []].insert(name)
                    // SOUNDNESS R1513 — also under the FULL path of a nested declaration, beside R1492's field facts: a
                    // unit that reads its own type by path (`extension A.T`, or an in-body unit of a SHARED name)
                    // asked `closureFields["A.T"]`, found nothing, and hedged a call the default closure performs.
                    if r1513Path(ty, tyPath) {
                        closureFields[tyPath, default: []].insert(name)
                        if node.bindingSpecifier.text == "var" { mutableClosureFields[tyPath, default: []].insert(name) }
                    }
                    // R96 — record REASSIGNABILITY from the declaration, not from whether this scan
                    // happened to see a write. A `var` permits an external store, so the default this
                    // scan read is one possible value, not the value.
                    if node.bindingSpecifier.text == "var" { mutableClosureFields[ty, default: []].insert(name) }
                }
                // SOUNDNESS R1105/R1106 — ONE UNIT FOR EVERY ACCESSOR, AND A READ EDGED TO ALL OF THEM. A plain read
                // of `settings` ran no `didSet`, and a read of a get/set property ran no `set`, yet both were charged
                // whatever the observer or setter does (Whisky `Bottle.<` Fs from `didSet { saveSettings() }`, Ice
                // `Hotkey.==`/`hash` Clock, TCA `PresentationState.hash` Rand from its setter — executed pure). The
                // union unit `<qual>` is KEPT unchanged — it is the wire key a writer and every dependent consumer
                // join on — and the getter-side bodies are collected a second time under `<qual>.<get>`, the unit a
                // READ runs. A property with NO getter-side body (a stored property with observers) has no such
                // unit, so a read of it edges nothing, which is what executing it does.
                let hasSetterSide = !CallCollector.r1105Off && !setterSideBodies.isEmpty
                if hasSetterSide { setterSideAccessorQuals.insert(qual) }
                if node.modifiers.contains(where: { $0.name.text == "open" }) { openMemberQuals.insert(qual) }   // R1416
                for (b, setterParam) in accessorBodies {
                    var info = FnInfo(qual: qual, loc: loc(binding))
                    info.selfExtrasR1706 = selfBoundsR1706(of: Syntax(node))   // SOUNDNESS R1706
                    info.simpleQual = simpleQual
                    info.enclosingType = ty
                    info.enclosingTypePath = tyPath
                    info.body = b
                    info.isAccessor = true
                    // type the setter's implicit value param so `newValue.effectfulMethod()` resolves
                    if let sp = setterParam {
                        info.paramNames.insert(sp)           // a binder even when its type didn't resolve
                        if let pt = propType { info.params[sp] = pt }
                    }
                    fns.append(info)
                    if hasSetterSide, !setterSideBodies.contains(b.id) {
                        var g = info
                        g.qual = qual + GETTER_VIEW_SUFFIX
                        g.simpleQual = simpleQual + GETTER_VIEW_SUFFIX
                        fns.append(g)
                    } else if !hasSetterSide, !CallCollector.r1105Off, !CallCollector.r1105qOff {
                        var g = info   // R1105 audit — see `pendingGetterViews`
                        g.qual = qual + GETTER_VIEW_SUFFIX
                        g.simpleQual = simpleQual + GETTER_VIEW_SUFFIX
                        pendingGetterViews.append(g)
                    }
                }
                // A property-wrapper attribute (`@Logged var count`): record the wrapper TYPE so a read/
                // write of `count` edges to `<Wrapper>.wrappedValue`. Any uppercase-first @-attribute is a
                // candidate; CallCollector gates on `propertyWrapperTypes` so non-wrappers (@MainActor,
                // @objc) and library wrappers (@Published — no local unit) never fabricate.
                for attr in node.attributes {
                    if let a = attr.as(AttributeSyntax.self) {
                        let an = a.attributeName.trimmedDescription
                        if an.first?.isUppercase == true {
                            wrappedProps[ty, default: [:]][name] = an
                            // an extension adds to the type it extends, so the key is the path as the extension spells it; a
                            // redeclaration with a DIFFERENT wrapper makes the pair ambiguous ("?"), never first-wins
                            if let old = wrappedPropsQ[tyPath]?[name], old != an { wrappedPropsQ[tyPath, default: [:]][name] = "?" }
                            else { wrappedPropsQ[tyPath, default: [:]][name] = an }
                            break
                        }
                    }
                }
                if let ann = binding.typeAnnotation {
                    var info = typeName(ann.type)
                    if !Self.r1044bOff, let g = bareGenericName(ann.type), typeGenericParamNames[ty]?.contains(g) == true {
                        lgFieldParams.append((ty, name, g))   // SOUNDNESS R1044 residual
                    }
                    // a field typed as the enclosing type's GENERIC PARAM resolves to its bound, so a
                    // protocol-typed field dispatches (`Pipe<T: Saver>.item` → Saver → `item.save()` fires).
                    // …and that resolution is MONOMORPHIZED — the instantiator of `Pipe` picks one
                    // conformer — so it is recorded as opaque, exactly like a `some P` parameter. `any P`
                    // was written as a type here and stays erased (a real existential field).
                    if let tn = info.name, typeGenericBounds[ty]?[tn] == nil, !info.isFunction, !isOpaqueParam(ann.type),
                       STDLIB_PROTOCOLS.contains(tn), typeGenericParamNames[ty]?.contains(tn) != true {
                        existentialFieldsR1473[ty, default: []].insert(name)   // SOUNDNESS R1473
                    }
                    // SOUNDNESS R1492 — `var backing: Parameters.BackingPrivateKey`: a generic parameter's ASSOCIATED
                    // type. Resolved after the merge (the parameter's bound and the protocol's associated-type bound
                    // are routinely declared in other files); see `assocMemberFields`.
                    if !CallCollector.r1492AOff, let mt = ann.type.as(MemberTypeSyntax.self),
                       let g = mt.baseType.as(IdentifierTypeSyntax.self)?.name.text, mt.genericArgumentClause == nil,
                       typeGenericParamNames[ty]?.contains(g) == true {
                        assocMemberFields.append((ty, tyPath, name, g, mt.name.text))
                    }
                    if !CallCollector.r1515BOff {   // SOUNDNESS R1515 — see `assocFieldsR1515`
                        var x = desugaredType(ann.type), wrap = ""
                        if let o = x.as(OptionalTypeSyntax.self) { x = o.wrappedType; wrap = "?" }
                        else if let o = x.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { x = o.wrappedType; wrap = "?" }
                        else if let a = x.as(ArrayTypeSyntax.self) { x = a.element; wrap = "[]" }
                        if let mt = x.as(MemberTypeSyntax.self), mt.genericArgumentClause == nil,
                           let gid = mt.baseType.as(IdentifierTypeSyntax.self), gid.genericArgumentClause == nil {
                            assocFieldsR1515.append((ty, tyPath, name, gid.name.text, mt.name.text, wrap))
                        }
                    }
                    if !r1677Off, !isStatic {   // SOUNDNESS R1677 — the rest of this field's bound SET (see `FnInfo.genericBoundExtras`)
                        let all = requiredProtocolNames(ann.type)
                        if all.count > 1, let first = typeName(ann.type).name {
                            fieldBoundSpecR1677[ty, default: [:]][name] = (nil, all.filter { $0 != first })
                        } else if all.count == 1, typeGenericParamNames[ty]?.contains(all[0]) == true {
                            fieldBoundSpecR1677[ty, default: [:]][name] = (all[0], [])
                        }
                    }
                    if let tn = info.name, let bound = typeGenericBounds[ty]?[tn] {
                        info = (bound, info.isFunction)
                        opaqueFields[ty, default: []].insert(name)
                    } else if isOpaqueParam(ann.type) {
                        opaqueFields[ty, default: []].insert(name)
                    } else if let tn = info.name, typeGenericParamNames[ty]?.contains(tn) == true {
                        // `tn` IS a generic parameter of `ty` (so this is exactly the case the branch
                        // above resolves), but no bound is known YET — the constraining extension's
                        // `where` clause sits later in this same file or in a different one. Defer to
                        // Driver's post-merge pass rather than leave it a bare, forever-unresolved param
                        // name (`fields["Box"]["value"] = ("T", false)`, which is what shipped before this
                        // fix and is why `Box(value: NetThing2()).greet2()` under a conditional-conformance
                        // extension read silent-pure: the field never resolved to `Greeter2` at all).
                        unresolvedGenericFields.append((ty, name, tn))
                    }
                    setFieldR1492(ty, tyPath, name, info)
                    if info.name == nil, !info.isFunction, let iuo = desugaredType(ann.type).as(ImplicitlyUnwrappedOptionalTypeSyntax.self),
                       let w = typeName(iuo.wrappedType).name {
                        iuoFieldsR2046.append((ty, tyPath, name, w))   // SOUNDNESS R2037 / R2046
                    }
                    if !CallCollector.r1498Off {   // SOUNDNESS R1498 — a tuple-typed stored property's slots
                        let te = tupleElements(ann.type).filter { typeGenericParamNames[ty]?.contains($0.value) != true }
                        if !te.isEmpty {
                            fieldTupleElemR1498[ty, default: [:]][name] = te
                            if r1492Path(ty, tyPath) { fieldTupleElemR1498[tyPath, default: [:]][name] = te }
                        }
                    }
                    // SOUNDNESS R585 (b4/b6) — a stored property of METATYPE type, and of ARRAY-of-
                    // metatype type. `fields` records "the type of the value", which for a metatype is
                    // no answer at all (`typeName` returns nil), so `struct Box { let t: CBase.Type;
                    // func go() { t.validate() } }` read silent-pure. Recorded beside `fields` rather
                    // than inside it for `globalMetatypes`' reason: the two answer different questions.
                    if let mb = metatypeBaseName(ann.type) {
                        fieldMetatypes[ty, default: [:]][name] = mb
                        // SOUNDNESS R1506 — and by the FULL PATH, as R1492 keys `fields`: `extension A.B.T { … meta… }`
                        // reads `fieldMetatypes["A.B.T"]`, which held nothing (executed: `cMeta` ABSENT).
                        if !CallCollector.r1506Off, r1492Path(ty, tyPath) { fieldMetatypes[tyPath, default: [:]][name] = mb }
                    } else if let me = metatypeArrayElementName(ann.type) {
                        fieldMetatypeArrayElem[ty, default: [:]][name] = me
                        if !CallCollector.r1506Off, r1492Path(ty, tyPath) { fieldMetatypeArrayElem[tyPath, default: [:]][name] = me }
                    }
                    if let inner = nestedArrayElementName(ann.type) {   // R278 — `[[T]]`, asked first
                        fieldArrayElemNested[ty, default: [:]][name] = inner
                        if r1492Path(ty, tyPath) { fieldArrayElemNested[tyPath, default: [:]][name] = inner }
                    } else if let elem = arrayElementName(ann.type) {
                        // SOUNDNESS R1463 (exposed) — an ELEMENT typed as the enclosing type's generic parameter
                        // resolves to its bound, as the scalar field above does: `struct Many<E: R> { var rs: [E] }`
                        // left `rs.forEach { $0.run() }` ABSENT (executed: `run` deletes a file) while `var x: E` with
                        // `x.run()` charged. Kill switch `CANDOR_R1463_OFF`.
                        fieldArrayElem[ty, default: [:]][name] = CallCollector.r1463Off ? elem : (typeDeclGenericBounds[ty]?[elem] ?? elem)
                        if r1492Path(ty, tyPath) { fieldArrayElem[tyPath, default: [:]][name] = fieldArrayElem[ty]![name]! }
                        // SOUNDNESS R1490 residual (5) — a stored ARRAY OF A PLATFORM-PROTOCOL EXISTENTIAL (`var xs: [any P]`,
                        // `[P]`): its loop/closure binders hold an existential exactly as a parameter's do (R1490 (f)). Not
                        // `[T]` with `T` the type's generic parameter (resolved to its bound above, but monomorphized), not
                        // `[some P]`. Recorded in the R1473 set under `[]<field>\u{1}<P>` so no plumbing changes.
                        if !CallCollector.r1490r5Off, typeDeclGenericBounds[ty]?[elem] == nil,
                           typeGenericParamNames[ty]?.contains(elem) != true, STDLIB_PROTOCOLS.contains(elem),
                           !ann.type.trimmedDescription.contains("some ") {
                            existentialFieldsR1473[ty, default: []].insert("[]\(name)\u{1}\(elem)")
                            if r1492Path(ty, tyPath) { existentialFieldsR1473[tyPath, default: []].insert("[]\(name)\u{1}\(elem)") }
                        }
                    }
                    if let val = dictValueName(ann.type) {
                        fieldDictValue[ty, default: [:]][name] = val
                        if r1492Path(ty, tyPath) { fieldDictValue[tyPath, default: [:]][name] = val }
                    }
                    let targs = directGenericArgumentNames(ann.type)
                    if !targs.isEmpty { fieldTypeArgs[ty, default: [:]][name] = targs }   // R905
                    if !targs.isEmpty, !CallCollector.r1492fOff, r1492Path(ty, tyPath) { fieldTypeArgs[tyPath, default: [:]][name] = targs }   // R1492 residual
                    // SOUNDNESS R1523 — the field's WRITTEN instantiation (`G<L, [Int]>`, `G<L>.Iterator`), head first, under a
                    // key no field name can spell, so it rides `fieldTypeArgs` (and R1513's overlay) with no new plumbing.
                    if !CallCollector.r1523TOff, let tp = typePositionArgsR1523(ann.type) {
                        fieldTypeArgs[ty, default: [:]]["\u{1}R1523" + name] = [tp.head] + tp.args
                        if !CallCollector.r1492fOff, r1492Path(ty, tyPath) { fieldTypeArgs[tyPath, default: [:]]["\u{1}R1523" + name] = [tp.head] + tp.args }
                    }
                    if !Self.r1176Off, let k = stdlibContainerKindR1176(ann.type) {   // SOUNDNESS R1176
                        fieldContainersR1176[ty, default: [:]][name] = (k, genericArgumentNames(ann.type))
                        let d = desugaredType(ann.type)
                        if d.is(OptionalTypeSyntax.self) || d.is(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
                            optionalContainerFieldsR1463[ty, default: []].insert(name)
                        }
                    }
                } else if !CallCollector.r1505Off, let arr = binding.initializer?.value.as(ArrayExprSyntax.self),
                          let elem = Self.uniformCtorElementR1505(arr) {
                    // SOUNDNESS R1505 — `var handlers = [Loud()]`: an UNANNOTATED stored property initialised by an array
                    // literal of one constructor recorded no element type, so `for x in handlers { x.eff() }` and
                    // `handlers.first?.eff()` read ABSENT (executed) while the annotated `[Loud]` spelling charged. The
                    // literal names its element type; only a literal whose EVERY element constructs the same type counts.
                    fieldArrayElem[ty, default: [:]][name] = elem
                    if r1492Path(ty, tyPath) { fieldArrayElem[tyPath, default: [:]][name] = elem }
                } else if let initVal = binding.initializer?.value, let mb = Self.metatypeLiteralR1506(initVal) {
                    // SOUNDNESS R1506 — `var meta = Loud.self`: the UNANNOTATED spelling of R585's b4 field, which
                    // recorded nothing, so `meta.init().eff()` and `meta.make()` read ABSENT (executed).
                    fieldMetatypes[ty, default: [:]][name] = mb
                    if r1492Path(ty, tyPath) { fieldMetatypes[tyPath, default: [:]][name] = mb }
                } else if let initVal = binding.initializer?.value,
                          let call = initVal.as(FunctionCallExprSyntax.self),
                          let ctor = call.calledExpression.as(DeclReferenceExprSyntax.self) {
                    if ctor.baseName.text.first?.isUppercase == true {
                        setFieldR1492(ty, tyPath, name, (ctor.baseName.text, false))
                    } else {
                        // `static let shared = build()` — a free FACTORY (lowercase leaf), not a ctor.
                        // Record the leaf; resolve to the vended type once the returns index exists so
                        // `Type.shared`'s real type (not the static's own type) backs the binding (the
                        // review's free-factory singleton find).
                        staticFactoryFields.append((ty, name, ctor.baseName.text))
                    }
                } else if !Self.r915DOff, let initVal = binding.initializer?.value,
                          let call = initVal.as(FunctionCallExprSyntax.self),
                          let g = call.calledExpression.as(GenericSpecializationExprSyntax.self),
                          let ctor = g.expression.as(DeclReferenceExprSyntax.self),
                          ctor.baseName.text.first?.isUppercase == true {
                    // SOUNDNESS R915 (D) — `private var stateMachine = Machine<Void>()`: the constructor arm
                    // above reads a `DeclReference` callee, and a SPECIALISED one is a
                    // `GenericSpecializationExpr`, so the field was never recorded and every
                    // `self.stateMachine.x()` kept the OUTER type (swift-nio's negotiation handlers joined
                    // their own `channelRead` instead of the state machine's). The value IS a `Machine` —
                    // R905's rule for a local binder, applied to the stored property.
                    setFieldR1492(ty, tyPath, name, (ctor.baseName.text, false))
                    let targs = g.genericArgumentClause.arguments.compactMap {
                        $0.argument.as(TypeSyntax.self).flatMap { typeName($0).name } }
                    if targs.count == g.genericArgumentClause.arguments.count {
                        fieldTypeArgs[ty, default: [:]][name] = targs   // R905
                        if !CallCollector.r1492fOff, r1492Path(ty, tyPath) { fieldTypeArgs[tyPath, default: [:]][name] = targs }   // R1492 residual
                    }
                } else if !Self.r905HOff, let initVal = binding.initializer?.value,
                          let call = initVal.as(FunctionCallExprSyntax.self),
                          let fm = call.calledExpression.as(MemberAccessExprSyntax.self),
                          let g = fm.base?.as(GenericSpecializationExprSyntax.self),
                          let owner = g.expression.as(DeclReferenceExprSyntax.self)?.baseName.text,
                          PLATFORM_GENERIC_SELF_FACTORIES[owner]?.contains(fm.declName.baseName.text) == true {
                    // SOUNDNESS R905 (residual) — `let table = NSHashTable<G>.weakObjects()`: a platform class
                    // FACTORY that vends its receiver's own specialisation (the SDK's declaration, pinned by
                    // `swiftc -typecheck`). The R915 (D) arm above reads only the constructor spelling, so the
                    // field stayed untyped and `table.anyObject?.go()` / `map.object(forKey:)?.go()` read nothing.
                    setFieldR1492(ty, tyPath, name, (owner, false))
                    let targs = g.genericArgumentClause.arguments.compactMap {
                        $0.argument.as(TypeSyntax.self).flatMap { typeName($0).name } }
                    if targs.count == g.genericArgumentClause.arguments.count {
                        fieldTypeArgs[ty, default: [:]][name] = targs
                        if !CallCollector.r1492fOff, r1492Path(ty, tyPath) { fieldTypeArgs[tyPath, default: [:]][name] = targs }   // R1492 residual
                    }
                } else if let initVal = binding.initializer?.value,
                          let call = initVal.as(FunctionCallExprSyntax.self),
                          let ctorPath = Self.qualifiedCtorPathR1896(call.calledExpression) {
                    // SOUNDNESS R1896 — `public var unknownFields = SwiftProtobuf.UnknownStorage()` / `var n = Outer.Inner()`: an
                    // UNANNOTATED stored property initialised by a PATH-QUALIFIED constructor (a module-qualified or nested type).
                    // The arm above reads a bare `DeclReference` callee, so the field recorded nothing, every implicit-self
                    // `unknownFields.traverse(…)` was R1455's `droppedMember` (no edge, no `Unknown`), and the C12 hedge cannot
                    // fire where only THIS package declares the member — silent over an executed effect. Recorded as a CANDIDATE
                    // and decided once every file is merged (`Driver`, `ctorPathFieldsR1896`): a path spelling is also an enum
                    // case (`Kind.Node(1)`) or a static factory (`Dep.Make()`), and typing the field from one of those would
                    // replace the C12 hedge on its calls with a receiver that binds nothing.
                    ctorPathFieldsR1896.append((ty, tyPath, name, ctorPath, file))
                } else if let initVal = binding.initializer?.value,
                          let ma = initVal.as(MemberAccessExprSyntax.self),
                          let base = ma.base?.as(DeclReferenceExprSyntax.self),
                          base.baseName.text.first?.isUppercase == true,
                          SINGLETON_ACCESSORS.contains(ma.declName.baseName.text) {
                    // THE SINGLETON FIELD. `private let session = URLSession.shared` — the dominant way an
                    // Apple-platform type holds a system service. There is no type ANNOTATION and the
                    // initializer is a member access rather than a ctor CALL, so neither branch above fired:
                    // the field stayed untyped, every `session.dataTask(…)` on it missed κ entirely, and the
                    // function read SILENT-PURE. Measured on a realistic target: three Net-performing methods
                    // absent from the report altogether, which no amount of host extraction can reach.
                    //
                    // The inference is `Type.member : Type`, and it is guarded by an ALLOWLIST of the five
                    // canonical singleton spellings rather than applied to every static member — the
                    // direction is expanding, and a `static let logger: Logger` on a local type would
                    // otherwise be typed as its OWNER and resolve calls to the owner's methods, fabricating
                    // effects. A simple `Type.member` only: a nested `Type.Inner.value` would give the wrong
                    // root, so `base` must be a bare identifier.
                    setFieldR1492(ty, tyPath, name, (base.baseName.text, false))
                }
            }
        } else if isFileScopeBinding(node) {
            // TOP-LEVEL GLOBAL `let/var x = <expr>` — a global's initializer runs at first ACCESS
            // (lazy, like a static), so it's a unit charged to the first bare-name read (`_ = x`).
            // Only a stored global with an initializer; a computed global var is collected via the
            // accessor branch above (which requires a type stack, so handle it here too).
            // R79 — the modifier list is on `node` (shared by every binding in this declaration), so
            // it's read once here rather than per-binding.
            let isPublicGlobal = node.modifiers.contains { $0.name.text == "public" || $0.name.text == "open" }
            for binding in node.bindings {
                // A tuple-destructured global (`let (a, b) = effectfulInit()`) binds several names sharing
                // one initializer; mint a unit for EACH so any name's first-touch read carries the effect
                // (a computed global is always a single identifier, so accessor bodies only ever pair with
                // one name). An empty list = a wildcard-only binding — the <main> collector owns that.
                let names = boundNames(binding.pattern)
                if names.isEmpty { continue }
                // CONST-STRING PROPAGATION — a module/global `let NAME = "literal"`. Only a plain-string
                // `let` with no accessor block (a computed global is runtime, not a constant).
                if node.bindingSpecifier.text == "let", binding.accessorBlock == nil,
                   let only = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text {
                    recordConstString(name: only, isLet: true, initializer: binding.initializer?.value)
                }
                // R73 — type this global exactly like a field would be typed (see `globalTypes` above),
                // so a later method call on it as a RECEIVER resolves to the method, not the bare global
                // name. `let`/`var` both qualify (a `var` global can still receive a dispatched call).
                // R85 — TWO binder shapes now feed the SAME `inferGlobalType` authority: a plain
                // identifier (the whole binding's initializer), and a tuple-destructure pattern (each
                // element paired POSITIONALLY with its own sub-expression in a matching tuple-expr
                // initializer). Before this fix the tuple branch did not exist at all, so a destructured
                // global's names never entered `globalTypes`/`globalPublic` regardless of module —
                // SOUNDNESS.md R85's second binder shape.
                if let only = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text {
                    inferGlobalType(name: only, annotation: binding.typeAnnotation?.type,
                                     initExpr: binding.initializer?.value, isPublicGlobal: isPublicGlobal)
                } else if let tuplePattern = binding.pattern.as(TuplePatternSyntax.self),
                          let tupleExpr = binding.initializer?.value.as(TupleExprSyntax.self) {
                    // Positional pairing only: `let (a, b) = (X(), Y())`. A NESTED tuple-pattern element
                    // (`let ((a, b), c) = …`) or a mismatched element count falls through untouched —
                    // never guess a pairing the syntax doesn't hand us directly.
                    let patternElements = Array(tuplePattern.elements)
                    let exprElements = Array(tupleExpr.elements)
                    if patternElements.count == exprElements.count {
                        for (pe, ee) in zip(patternElements, exprElements) {
                            if let id = pe.pattern.as(IdentifierPatternSyntax.self)?.identifier.text {
                                inferGlobalType(name: id, annotation: nil, initExpr: ee.expression,
                                                 isPublicGlobal: isPublicGlobal)
                            }
                        }
                    }
                }
                var bodies: [Syntax] = []
                if let ab = binding.accessorBlock {
                    switch ab.accessors {
                    case .getter(let items): bodies.append(Syntax(items))
                    case .accessors(let list):
                        for acc in list { if let b = acc.body { bodies.append(Syntax(b)) } }
                    }
                } else if let init0 = binding.initializer {
                    bodies.append(Syntax(init0.value))
                }
                for name in names {
                    for b in bodies {
                        var info = FnInfo(qual: name, loc: loc(binding))
                        info.simpleQual = name
                        info.body = b
                        info.isAccessor = true
                        fns.append(info)
                    }
                }
            }
        }
        return .visitChildren
    }

    /// SOUNDNESS R1896 — `A.B.C` -> "A.B.C" when `e` is a PATH of uppercase-first identifiers (`Lib.Store`, `Outer.Inner`),
    /// optionally ending in `.init`; nil for anything else (a value path, a lowercase member, a call, a generic).
    static func qualifiedCtorPathR1896(_ e: ExprSyntax) -> String? {
        var comps: [String] = []
        var cur = e
        while true {
            if let ma = cur.as(MemberAccessExprSyntax.self), let b = ma.base {
                comps.append(ma.declName.baseName.text); cur = b; continue
            }
            if let d = cur.as(DeclReferenceExprSyntax.self), d.argumentNames == nil { comps.append(d.baseName.text); break }
            return nil
        }
        comps.reverse()
        if comps.count >= 3, comps.last == "init" { comps.removeLast() }
        guard comps.count >= 2, comps.allSatisfy({ $0.first?.isUppercase == true }) else { return nil }
        return comps.joined(separator: ".")
    }
    /// SOUNDNESS R1044 residual — a type's own generic parameters, IN ORDER; a second declaration of the same
    /// simple name with a different list poisons it.
    private func recordLocalGenericOrder(_ name: String, _ clause: GenericParameterClauseSyntax?) {
        guard !Self.r1044bOff, let c = clause else { return }
        let o = c.parameters.map { $0.name.text }
        if let e = lgOrder[name] { if e != o { lgOrder[name] = [String]?.none } } else { lgOrder[name] = o }
    }
    /// SOUNDNESS R1044 residual — a generic STRUCT's synthesized memberwise initializer: every stored property in
    /// order (a `var` with an initial value is a defaulted parameter, a `let` with one is not a parameter). Not
    /// synthesized when the primary declaration writes an `init`; refused outright when a member sits under
    /// `#if` or a stored property's shape cannot be read, since a wrong parameter list would misalign labels.
    private func recordMemberwiseInit(_ node: StructDeclSyntax) {
        guard !Self.r1044bOff, node.genericParameterClause != nil else { return }
        let gens = Set(node.genericParameterClause?.parameters.map { $0.name.text } ?? [])
        var shape = LocalGenericInit(labels: [], sig: [], bind: [:])
        for m in node.memberBlock.members {
            let d = m.decl
            if d.is(InitializerDeclSyntax.self) || d.is(IfConfigDeclSyntax.self) || d.is(MacroExpansionDeclSyntax.self) { return }
            guard let v = d.as(VariableDeclSyntax.self) else { continue }
            if v.modifiers.contains(where: { ["static", "class", "lazy"].contains($0.name.text) }) { continue }
            if !v.attributes.isEmpty { return }   // a property wrapper changes the parameter's type and label
            let isLet = v.bindingSpecifier.text == "let"
            for b in v.bindings {
                if let ab = b.accessorBlock {
                    if case .getter = ab.accessors { continue }
                    if case .accessors(let l) = ab.accessors,
                       l.contains(where: { ["get", "set", "_read", "_modify"].contains($0.accessorSpecifier.text) }) { continue }
                }
                guard let n = b.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return }
                if isLet, b.initializer != nil { continue }
                let i = shape.labels.count
                shape.labels.append(n)
                shape.sig.append((nil, b.initializer != nil, false))
                if let t = b.typeAnnotation?.type, let g = bareGenericName(t), gens.contains(g) { shape.bind[i] = g }
                else if b.typeAnnotation == nil, b.initializer == nil { return }   // `let a, b: V` — not read here
            }
        }
        lgInits.append((node.name.text, shape))
    }

    private func recordReturn(_ name: String, _ sig: FunctionSignatureSyntax, generics: Set<String> = []) {
        // SOUNDNESS R1044 — the return's binding argument, recorded (or recorded as ABSENT) for every declaration.
        let gra: GenericReturnArg? = Self.r1044Off ? nil : genericReturnArg(sig, generics: generics)
        if let existing = genericReturnArgTmp[name] {
            if existing != gra { genericReturnArgTmp[name] = GenericReturnArg?.none }
        } else {
            genericReturnArgTmp[name] = gra
        }
        // SOUNDNESS R585 (b9) — a function whose RETURN TYPE is a metatype (`func mkC() -> CBase.Type`).
        // `typeName` answers nil, so `returnsTmp` had no entry and `let t = mkC(); t.validate()` — and
        // the direct `mkC().validate()` — resolved against nothing. Same ambiguity rule as the ordinary
        // returns index: a second declaration of the leaf with a DIFFERENT answer poisons the entry
        // rather than guessing.
        //
        // WHERE THE TWO MAPS COULD DISAGREE ABOUT ONE LEAF, and it takes TWO guards rather than one,
        // because this collector sees one FILE. Within the file, the line below poisons the metatype
        // entry the moment an ordinary-typed declaration of the same leaf is seen. ACROSS files that
        // line cannot fire at all, so the Driver carries the other half: `metatypeReturnsIdx` is built
        // only where `returnsIdx[leaf] == nil`. Neither guard alone is enough, and saying so is the
        // point — the single-file one is what a reader of this function would otherwise believe covers
        // it.
        if let rc = sig.returnClause, let mb = metatypeBaseName(rc.type) {
            if let existing = metatypeReturnsTmp[name] {
                if existing != mb { metatypeReturnsTmp[name] = String?.none }
            } else {
                metatypeReturnsTmp[name] = mb
            }
            return
        }
        // A leaf declared to return an ORDINARY type somewhere poisons the metatype answer for it — the
        // metatype map may only ADD where nothing answered (see the Driver's build of
        // `metatypeReturnsIdx`), so this is the conservative half of that rule, not a second authority.
        if metatypeReturnsTmp[name] != nil { metatypeReturnsTmp[name] = String?.none }
        // SOUNDNESS R1498 — a TUPLE return's slots, under the same never-guess rule (a leaf declared twice with
        // different slots answers nothing; the Driver also drops a leaf any ordinary return answers). A slot spelled
        // by a generic parameter of the function or its owner is not a type and is left out.
        if !CallCollector.r1498Off, let rc = sig.returnClause {
            let te = tupleElements(rc.type).filter { !generics.contains($0.value)
                && (typeStack.last.flatMap { typeGenericParamNames[$0] }?.contains($0.value) != true) }
            if !te.isEmpty {
                if let existing = returnTupleTmpR1498[name] {
                    if existing != te { returnTupleTmpR1498[name] = .some(nil) }
                } else {
                    returnTupleTmpR1498[name] = te
                }
            }
        }
        guard let rt = sig.returnClause.map({ typeName($0.type) }), let tn = rt.name else { return }
        // SOUNDNESS R1010 — `-> T` where `T` is the function's OWN generic parameter names no type: the leaf is
        // POISONED (never typed), not typed as whatever local declaration happens to be spelled `T`. The owner's
        // generic parameters are applied by the Driver (`memberReturnNames`), once every file's are known —
        // the same split `returnDecls` makes for R990.
        if !Self.r1010Off, generics.contains(tn) || typeStack.last.map({ typeGenericParamNames[$0]?.contains(tn) == true }) == true {
            returnsTmp[name] = String?.none
            return
        }
        if !Self.r1010Off, let owner = typeStack.last { memberReturnNames.append((name, owner, tn)) }
        if let existing = returnsTmp[name] {
            if existing != tn { returnsTmp[name] = String?.none } // ambiguous leaf — never guess
        } else {
            returnsTmp[name] = tn
        }
    }

    /// SOUNDNESS R1044 — `func pick<T>(_ x: T) -> T` (or `-> T?`, or `_ x: T?`): the return is the type of the
    /// argument at the ONE parameter whose written type is exactly that generic parameter. Two such parameters
    /// (`func max<T>(_ a: T, _ b: T) -> T`) answer only when the CALL SITE agrees (see CallCollector), so both
    /// positions are kept. A variadic or defaulted parameter list is recorded with its shape so the call site can
    /// refuse an argument list it cannot align.
    private func genericReturnArg(_ sig: FunctionSignatureSyntax, generics: Set<String>) -> GenericReturnArg? {
        guard !generics.isEmpty, let rc = sig.returnClause else { return nil }
        func bare(_ t: TypeSyntax) -> String? {
            var t = desugaredType(t)
            if let att = t.as(AttributedTypeSyntax.self) { t = att.baseType }
            if let o = t.as(OptionalTypeSyntax.self) { t = o.wrappedType }
            else if let o = t.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { t = o.wrappedType }
            guard let id = t.as(IdentifierTypeSyntax.self), id.genericArgumentClause == nil else { return nil }
            return id.name.text
        }
        guard let g = bare(rc.type), generics.contains(g) else { return nil }
        let ps = Array(sig.parameterClause.parameters)
        guard !ps.contains(where: { $0.defaultValue != nil || $0.ellipsis != nil }) else { return nil }
        let at = ps.indices.filter { bare(ps[$0].type) == g }
        guard !at.isEmpty else { return nil }
        return GenericReturnArg(positions: at, labels: ps.map { $0.firstName.text == "_" ? nil : $0.firstName.text })
    }

    // FINDING 1 — a function returning an OPAQUE/ERASED iterable (`some Sequence` / `AnySequence`). Record
    // the leaf as opaque-seq, and try to pin the CONCRETE LOCAL type its body returns so the iteration site
    // can edge precisely to that type's `next`. The concrete type is the body's single returned expression:
    // a local ctor `FileEater()` (direct), or `AnySequence(FileEater())` (peeled through the eraser ctor).
    // Ambiguity across multiple `return`s → nil (never guess); the site then reads honest Unknown.
    private func recordOpaqueSeqReturn(_ name: String, _ sig: FunctionSignatureSyntax, body: CodeBlockSyntax?) {
        guard let rc = sig.returnClause, opaqueIterableName(rc.type) != nil else { return }
        // Key by the SIMPLE qual `Type.method` (top-level free fn: bare name) — the iteration site
        // resolves the receiver type, so a same-named `build` on a different type can't collide (the leaf-
        // keyed version cross-contaminated `Builder.build` with `PureBuilder.build`/`MethodRef.build`).
        let key = typeStack.last.map { "\($0).\(name)" } ?? name
        opaqueSeqLeaves.insert(key)
        guard let body else { return }
        // collect every returned expression: an explicit `return <expr>` and an implicit single-expr body.
        var returns: [ExprSyntax] = []
        if body.statements.count == 1, let only = body.statements.first?.item.as(ExprSyntax.self) {
            returns.append(only)   // implicit single-expression return (`{ FileEater() }`)
        }
        let walker = ReturnExprWalker(viewMode: .sourceAccurate)
        walker.walk(body)
        returns.append(contentsOf: walker.exprs)
        var concrete: String? = nil
        for r in returns {
            guard let t = concreteIterableType(r) else { seqConcreteRetTmp[key] = String?.none; return }
            if let c = concrete, c != t { seqConcreteRetTmp[key] = String?.none; return }
            concrete = t
        }
        if let c = concrete {
            if let existing = seqConcreteRetTmp[key] {
                if existing != c { seqConcreteRetTmp[key] = String?.none }   // ambiguous (overloads on same type)
            } else { seqConcreteRetTmp[key] = c }
        } else if seqConcreteRetTmp[key] == nil {
            seqConcreteRetTmp[key] = String?.none   // opaque return, no resolvable concrete body → Unknown site
        }
    }

    /// The CONCRETE LOCAL type produced by a returned expression: a ctor `FileEater()` → "FileEater", or an
    /// eraser ctor `AnySequence(FileEater())` / `AnyIterator(it)` → the single arg's local ctor type. Returns
    /// nil when the concrete type can't be pinned (a variable, a factory, a non-local type) — caller treats
    /// nil as "iteration site reads Unknown". Only a LOCAL constructed type is returned (never a guess).
    private func concreteIterableType(_ raw: ExprSyntax) -> String? {
        let e = CallCollector.peel(raw)
        guard let call = e.as(FunctionCallExprSyntax.self),
              let ctor = call.calledExpression.as(DeclReferenceExprSyntax.self),
              ctor.baseName.text.first?.isUppercase == true else { return nil }
        let n = ctor.baseName.text
        // an eraser ctor `AnySequence(<concrete>)` — peel to the single concrete-ctor argument (the local
        // type check happens in the driver where the global localTypes set is complete).
        if ERASED_ITERABLES.contains(n), call.arguments.count == 1,
           let arg = call.arguments.first?.expression {
            return concreteIterableType(arg)
        }
        return n   // a constructed type name; the driver gates it on being a known LOCAL type
    }

    // ── SOUNDNESS R1270 — AN OPERATOR ANSWERS `T op T` ONLY IF BOTH OPERANDS ARE `T` ─────────────────────────────
    //
    // R1251 records a type as OWNING a derived spelling (`!=`, `>`, …) so a comparison over it is not charged the
    // stdlib default's witness. It recorded the owner from the operator's NAME, so `static func != (lhs: S, rhs:
    // Int)`, a free `func != (S, String)`, a generic `!= <T: BinaryInteger>(S, T)`, or a superclass's `!= (Base, Int)`
    // made `S` an owner — and none of them can answer `S != S`, where the default runs `S.==` (executed: the field
    // `==` writes a file; v0.40.13 charged it, 3cc78e7 read it pure). Owning is the REMOVAL direction, so this is
    // strict: two parameters, no generic parameter or `where` clause of the function's own, no `where` clause on its
    // extension (a protocol extension's operator applies only where that clause holds), and each operand written
    // as the type itself — `Self`, its own name (optionally `?`), or that name over the TYPE's own generic
    // parameters. A free function's two operands must be the same plain name. Anything else answers nil, which
    // only ever keeps the witness edge (an over-charge at worst, never a silence).
    static let r1270Off = Env.on("CANDOR_R1270_OFF")
    static let r1272Off = Env.on("CANDOR_R1272_OFF")
    /// SOUNDNESS R1706 — `Self: Q` in the enclosing extension's (or this member's own) `where` clause, as `FnInfo.selfExtrasR1706`.
    func selfBoundsR1706(of node: Syntax, ownWhere: GenericWhereClauseSyntax? = nil) -> [String] {
        guard !r1706Off else { return [] }
        var out: [String] = []
        func take(_ clause: GenericWhereClauseSyntax?) {
            for req in clause?.requirements ?? [] {
                guard case .conformanceRequirement(let c) = req.requirement, c.leftType.trimmedDescription == "Self" else { continue }
                for n in requiredProtocolNames(c.rightType) where !out.contains(n) { out.append(n) }
            }
        }
        var anc: Syntax? = node.parent
        while let a = anc, !a.is(ExtensionDeclSyntax.self), !a.is(StructDeclSyntax.self), !a.is(ClassDeclSyntax.self),
              !a.is(EnumDeclSyntax.self), !a.is(ActorDeclSyntax.self), !a.is(ProtocolDeclSyntax.self) { anc = a.parent }
        take(anc?.as(ExtensionDeclSyntax.self)?.genericWhereClause)
        take(ownWhere)
        return out
    }

    private func selfOperandType(_ sig: FunctionSignatureSyntax, ownGenerics: Bool, ownWhere: Bool, node: Syntax) -> String? {
        let ps = Array(sig.parameterClause.parameters)
        guard ps.count == 2, !ownGenerics, !ownWhere, ps.allSatisfy({ $0.ellipsis == nil && $0.defaultValue == nil }) else { return nil }
        // the nearest enclosing declaration group, and the generic parameters it declares
        var group: Syntax? = node.parent
        while let g = group, !(g.is(StructDeclSyntax.self) || g.is(ClassDeclSyntax.self) || g.is(EnumDeclSyntax.self)
                                || g.is(ActorDeclSyntax.self) || g.is(ProtocolDeclSyntax.self) || g.is(ExtensionDeclSyntax.self)) {
            group = g.parent
        }
        if let ext = group?.as(ExtensionDeclSyntax.self), ext.genericWhereClause != nil { return nil }
        let typeParams: Set<String> = Set(
            (group?.as(StructDeclSyntax.self)?.genericParameterClause ?? group?.as(ClassDeclSyntax.self)?.genericParameterClause
             ?? group?.as(EnumDeclSyntax.self)?.genericParameterClause ?? group?.as(ActorDeclSyntax.self)?.genericParameterClause)?
                .parameters.map { $0.name.text } ?? [])
        func peel(_ t: TypeSyntax) -> TypeSyntax {
            if let o = t.as(OptionalTypeSyntax.self) { return peel(o.wrappedType) }
            if let a = t.as(AttributedTypeSyntax.self), a.specifiers.isEmpty || a.specifiers.allSatisfy({
                $0.as(SimpleTypeSpecifierSyntax.self).map { ["borrowing", "consuming"].contains($0.specifier.text) } ?? false }) {
                return peel(a.baseType)
            }
            return t
        }
        let a = peel(ps[0].type), b = peel(ps[1].type)
        if let owner = typeStack.last {
            let leaf = owner.split(separator: ".").last.map(String.init) ?? owner
            func isSelf(_ t: TypeSyntax) -> Bool {
                let (name, args): (String, GenericArgumentClauseSyntax?)
                if let id = t.as(IdentifierTypeSyntax.self) { (name, args) = (id.name.text, id.genericArgumentClause) }
                else if let m = t.as(MemberTypeSyntax.self), t.trimmedDescription.replacingOccurrences(of: " ", with: "").hasSuffix(owner) {
                    (name, args) = (m.name.text, m.genericArgumentClause)
                } else { return false }
                if name == "Self" { return args == nil }
                guard name == leaf else { return false }
                guard let args else { return true }
                return args.arguments.allSatisfy {
                    guard let at = $0.argument.as(TypeSyntax.self)?.as(IdentifierTypeSyntax.self) else { return false }
                    return at.genericArgumentClause == nil && typeParams.contains(at.name.text)
                }
            }
            return isSelf(a) && isSelf(b) ? owner : nil
        }
        guard let ia = a.as(IdentifierTypeSyntax.self), let ib = b.as(IdentifierTypeSyntax.self),
              ia.genericArgumentClause == nil, ib.genericArgumentClause == nil, ia.name.text == ib.name.text else { return nil }
        return ia.name.text
    }
    private func collect(_ name: String, sig: FunctionSignatureSyntax, body: CodeBlockSyntax?, node: some SyntaxProtocol) {
        let tyPath = typeStack.isEmpty ? nil : typeStack.joined(separator: ".")
        var info = FnInfo(qual: tyPath.map { "\($0).\(name)" } ?? name, loc: loc(node))
        info.simpleQual = typeStack.last.map { "\($0).\(name)" } ?? name
        if let fd = Syntax(node).as(FunctionDeclSyntax.self), fd.modifiers.contains(where: { $0.name.text == "override" }) {
            info.isOverride = true   // R1105 audit
        }
        if let fd = Syntax(node).as(FunctionDeclSyntax.self),   // R1499
           fd.attributes.contains(where: { a in a.as(AttributeSyntax.self).map { ["objc", "IBAction", "NSManaged"].contains($0.attributeName.trimmedDescription) } ?? false })
            || fd.modifiers.contains(where: { $0.name.text == "dynamic" })
            || typeStack.last.map({ objcMembersTypesR1499.contains($0) }) == true {
            info.isObjcR1499 = true
        }
        info.enclosingType = typeStack.last
        info.enclosingTypePath = tyPath
        // SOUNDNESS R265 — the declaration's EFFECTIVE access, for the visibility filter on the
        // unqualified member arms. `WithModifiersSyntax` covers func/init/subscript/var alike.
        info.access = effectiveAccess(own: accessModifier(node.asProtocol(WithModifiersSyntax.self)?.modifiers))
        // ⟨0.23⟩ `typeSurface.returns`: what a binding bound from THIS function actually holds. See
        // `plainNominalTypeName` for why this is not `typeName` — a wrapper return must publish nothing.
        info.retBoundTypeSpelling = sig.returnClause.flatMap { plainNominalTypeName($0.type) }
        info.retProtocolSpelling = sig.returnClause.flatMap { oneProtocolSpelling($0.type) }
        info.selfElementType = selfElementStack.last ?? nil   // collection-extension element bound, if any
        info.body = body.map { Syntax($0) }
        info.isMain = name == "main"
        info.isConditionallyCompiled = ifConfigDepth > 0
        // capture capitalized @-attributes on the func (`@EffBuilder`) — Driver edges to a result-builder
        // type's build methods once all `@resultBuilder` decls are known (declaration order is not assured).
        for attr in Syntax(node).as(FunctionDeclSyntax.self)?.attributes ?? [] {
            if let a = attr.as(AttributeSyntax.self) {
                let an = a.attributeName.trimmedDescription
                if an.first?.isUppercase == true { info.uppercaseAttrs.append(an) }
                // R61 — `@_silgen_name("system")` / `@_extern(c, "name")`: direct C-symbol linkage, no
                // Swift body. Prefer the symbol string the attribute names; fall back to the Swift-side
                // name so a `native:` disclosure is never empty (`@_extern(c)` alone names no string —
                // the linked symbol IS the Swift function's own name in that form).
                if an == "_silgen_name" || an == "_extern" {
                    info.ffiNative = lastStringLiteralArgument(a) ?? name
                }
            }
        }
        // Generic constraints — a value param typed `T` then dispatches like its bound `P`-typed param.
        // BOTH forms bind the same way: the inline `<T: P>` clause AND the `where T: P` clause (the latter
        // was ignored, so `func f<T>(_ x: T) where T: P { x.method() }` read silent-pure — R26).
        var genericBounds: [String: String] = [:]
        let genClause = Syntax(node).as(FunctionDeclSyntax.self)?.genericParameterClause
            ?? Syntax(node).as(InitializerDeclSyntax.self)?.genericParameterClause
        var allBoundsR1677: [String: [String]] = [:]
        for gp in genClause?.parameters ?? [] {
            if let it = gp.inheritedType, let bound = typeName(it).name { genericBounds[gp.name.text] = bound }
            if let it = gp.inheritedType { allBoundsR1677[gp.name.text, default: []] += requiredProtocolNames(it) }
            info.genericParamNames.insert(gp.name.text)   // R999
        }
        let whereClause = Syntax(node).as(FunctionDeclSyntax.self)?.genericWhereClause
            ?? Syntax(node).as(InitializerDeclSyntax.self)?.genericWhereClause
        for req in whereClause?.requirements ?? [] {
            guard case .conformanceRequirement(let conf) = req.requirement,
                  let lhs = typeName(conf.leftType).name, let rhs = typeName(conf.rightType).name else { continue }
            genericBounds[lhs] = rhs   // `where T: P` — same binding as `<T: P>`
            allBoundsR1677[lhs, default: []] += requiredProtocolNames(conf.rightType)   // R1677 — a SECOND requirement does not replace the first
        }
        // SOUNDNESS R1463 (exposed) — …AND THE ENCLOSING TYPE'S GENERIC PARAMETERS, which a method's parameter may be
        // typed by: `class Pool<Element: PE> { func put(_ e: Element) { e.ev() } }` was ABSENT over a conformer whose
        // `ev` deletes a file (executed), while the stored-property spelling `var x: Element` dispatched over the bound.
        // In swift-nio's `Pool.put` the release covered it only with a false operator hedge that R1073 keeps while a
        // member call is dropped; resolving that drop withdrew the hedge. A method's own generic parameter of the same
        // name shadows the type's (Swift's own scoping). Kill switch `CANDOR_R1463_OFF`.
        // The bounds are the DECLARATION's, overridden by the method's OWN enclosing extension clause (`extension S where
        // T == X` / `where T: P`) — never another extension's (see `typeDeclGenericBounds`).
        if !CallCollector.r1463Off, let owner = typeStack.last {
            var tb = typeDeclGenericBounds[owner] ?? [:]
            var tbAllR1677 = typeDeclGenericBoundsAllR1677[owner] ?? [:]
            var anc: Syntax? = Syntax(node).parent
            while let a = anc, !a.is(ExtensionDeclSyntax.self), !a.is(StructDeclSyntax.self), !a.is(ClassDeclSyntax.self),
                  !a.is(EnumDeclSyntax.self), !a.is(ActorDeclSyntax.self) { anc = a.parent }
            if let ext = anc?.as(ExtensionDeclSyntax.self) {
                for req in ext.genericWhereClause?.requirements ?? [] {
                    switch req.requirement {
                    case .conformanceRequirement(let c):
                        if let l = typeName(c.leftType).name, let r = typeName(c.rightType).name,
                           typeGenericParamNames[owner]?.contains(l) == true {
                            tb[l] = r
                            tbAllR1677[l, default: []] += requiredProtocolNames(c.rightType)   // R1677
                        }
                    case .sameTypeRequirement(let st):
                        if let lt = typeSyntax(st.leftType), let rt = typeSyntax(st.rightType),
                           let l = typeName(lt).name, let r = typeName(rt).name, !typeName(rt).isFunction,
                           desugaredType(rt).is(IdentifierTypeSyntax.self),
                           typeGenericParamNames[owner]?.contains(l) == true, typeGenericParamNames[owner]?.contains(r) != true {
                            tb[l] = r
                            tbAllR1677[l] = nil   // an EXACT type replaces the protocol requirements
                        }
                    default: continue
                    }
                }
            }
            for (gp, b) in tb where genericBounds[gp] == nil && !info.genericParamNames.contains(gp) {
                genericBounds[gp] = b
                if let all = tbAllR1677[gp] { allBoundsR1677[gp] = all }   // R1677
            }
        }
        // SOUNDNESS R1677 — the REST of each parameter's bound set (everything but the protocol `genericBounds` names).
        if !r1677Off {
            for (gp, all) in allBoundsR1677 {
                var rest: [String] = []
                for n in all where n != genericBounds[gp] && !rest.contains(n) { rest.append(n) }
                if !rest.isEmpty { info.genericBoundExtras[gp] = rest }
            }
        }
        info.selfExtrasR1706 = selfBoundsR1706(of: Syntax(node), ownWhere: whereClause)   // SOUNDNESS R1706
        // R532 — published, so the Driver can tell a TYPE NAME from a TYPE-PARAMETER NAME at the one
        // place ⟨0.39⟩ spells one onto the wire. Set here rather than recomputed there: both spellings
        // are already unioned above, and a second reader of the generic clause is the two-copies-of-one-
        // question shape this register keeps paying for (R346/R347).
        info.genericBounds = genericBounds
        if !Self.r1270Off {
            info.opOperandR1270 = selfOperandType(sig, ownGenerics: !info.genericParamNames.isEmpty,
                                                  ownWhere: whereClause != nil, node: Syntax(node))
            if let owner = typeStack.last {
                let leaf = owner.split(separator: ".").last.map(String.init) ?? owner
                let ps = Array(sig.parameterClause.parameters)
                func named(_ t: TypeSyntax) -> String? {
                    var t = t
                    while true {
                        if let o = t.as(OptionalTypeSyntax.self) { t = o.wrappedType; continue }
                        if let a = t.as(AttributedTypeSyntax.self) { t = a.baseType; continue }
                        break
                    }
                    return t.as(IdentifierTypeSyntax.self)?.name.text ?? t.as(MemberTypeSyntax.self)?.name.text
                }
                info.opSelfOperandsLooseR1270 = ps.count == 2 && ps.allSatisfy { named($0.type).map { $0 == "Self" || $0 == leaf } ?? false }
            }
        }
        for (idx, p) in sig.parameterClause.parameters.enumerated() {
            let pname = (p.secondName ?? p.firstName).text
            let t = Self.parameterTypeName(p.type)
            // SOUNDNESS R563 — the METATYPE spelling, recorded beside the ordinary one. `.Type` only:
            // `P.Protocol` is the existential metatype and a member call on it does not dispatch to a
            // conformer, so it is deliberately not recorded.
            // SOUNDNESS R585 (b8) — …AND THE OPTIONAL SPELLING OF IT. This read `p.type.as(Metatype…)`
            // directly, so `_ t: CBase.Type?` + `if let t = t { t.validate() }` — the idiomatic way a
            // metatype reaches a function at all — was ABSENT from `functions[]` while the non-optional
            // twin one character away resolved. `metatypeBaseName` peels exactly the wrappers `typeName`
            // peels, and an Optional metatype IS a metatype once unwrapped: if it is nil the call does
            // not happen, so the resolution is the same one, not a wider one. `.Type` only — the
            // `P.Protocol` exclusion now lives in that one function rather than in this call site.
            if let base = Self.r585Off
                        ? p.type.as(MetatypeTypeSyntax.self).flatMap({
                              $0.metatypeSpecifier.text == "Type" ? typeName($0.baseType).name : nil })
                        : metatypeBaseName(p.type) {
                info.metatypeParams[pname] = base
            } else if let elem = metatypeArrayElementName(p.type) {
                info.metatypeArrayParams[pname] = elem   // R585 (b6)
            } else if let mv = metatypeDictValueName(p.type) {
                info.metatypeDictParams[pname] = mv      // R615
            }
            info.paramNames.insert(pname)
            info.paramDeclTypes[pname] = p.type   // SOUNDNESS R992 — re-read once every alias is known
            info.paramIndex[pname] = idx        // R178 — see `paramIndex`
            let targs = genericArgumentNames(p.type)
            if !targs.isEmpty { info.paramTypeArgs[pname] = targs }       // R951
            if let comps = compositionTypeNames(p.type) { info.compositionParams[pname] = comps }   // R866
            if !r1677Off {   // SOUNDNESS R1677 — the REST of this parameter's declared bound set, asked beside the primary
                let all = requiredProtocolNames(p.type)
                if let only = all.first, all.count == 1, let rest = info.genericBoundExtras[only], !rest.isEmpty {
                    info.paramExtraProtos[pname] = rest                      // `d: D` / `repeat each D` / `d: D?`
                } else if all.count > 1, let first = typeName(p.type).name {
                    info.paramExtraProtos[pname] = all.filter { $0 != first }   // `d: some P & Q` / `any P & Q` / `P & Q`
                }
            }
            // ordered signature for overload resolution: the param's simple type name (nil if unresolvable)
            // and whether it has a default (so a call may legitimately omit it).
            info.paramSig.append((typeNameForSignature(p.type).name, p.defaultValue != nil, p.ellipsis != nil))
            info.paramLabels.append(p.firstName.text)   // SOUNDNESS R999 — the argument LABEL at this position
            if t.isFunction { info.fnTypedParams.insert(pname); info.fnTypedParamIndex[pname] = idx }
            if isAutoclosureType(p.type) { info.autoclosureParams.insert(pname) }   // R1009
            // Container ELEMENT extraction runs before the plain-typed-param branch: a generic container
            // (`Array<T>`/`Set<T>`/`AsyncStream<T>`/`TaskGroup<T>`) has a non-nil simple name, so without
            // this it landed in `params` as the useless container name and `for x in p` left the loop var
            // untyped — the structured-concurrency `for await x in stream` silent-pure hole. `[T]`/`[K:V]`
            // (no simple name) were already reaching here; this just also catches the angle-bracket forms.
            // `[T]`/`AsyncStream<T>`/…; resolve a GENERIC element to its protocol BOUND (`[T]` where
            // `<T: Doer>` → element `Doer`), mirroring the plain-param resolution below, so `for x in items
            // { x.go() }` dispatches over the bound exactly like an existential `[any Doer]` element does.
            // …and it dispatches over the bound *sound only for the erased spelling*. `[any Doer]` really
            // may hold any conformer; `[T]` under `<T: Doer>` and `[some Doer]` are monomorphized by the
            // CALLER, so the element binder is flagged opaque and the Driver's local-conformer CHA skips
            // it (every other use of the element type — classifier, §2 dep join — proceeds).
            else if let inner = nestedArrayElementName(p.type) {        // R278 — a `[[T]]` parameter
                info.arrayParamsNested[pname] = genericBounds[inner] ?? inner
            }
            else if let elem = arrayElementName(p.type) {
                info.arrayParams[pname] = genericBounds[elem] ?? elem
                if genericBounds[elem] != nil || (arrayElementType(p.type).map(isOpaqueParam) ?? false) {
                    info.opaqueArrayParams.insert(pname)
                }
            }
            else if let val = dictValueName(p.type) { info.dictParams[pname] = val }        // `[K: V]`/`Dictionary<K,V>`
            else if let tn = t.name {
                // resolve a generic param to its protocol BOUND (`x: T` where `<T: Sender>` → dispatch P)
                let resolved = genericBounds[tn] ?? tn
                // SOUNDNESS R534 — THESE TWO RECORDS ARE NOT ALTERNATIVES, and the `else` that made them
                // one encoded an ORDER DEPENDENCE rather than a choice. `protocolMethods` is THIS FILE's
                // map, filled as the walk descends, so `protocolMethods[resolved] != nil` answers "was
                // this protocol spelled ABOVE this function, in this file?" — and under the old exclusive
                // `else` that question decided whether the parameter reached `info.params` AT ALL. The
                // same program with the protocol moved below the function built a different index and
                // gave a different answer.
                //
                // MEASURED on a 66-arm fixture whose three configurations differ ONLY in where the
                // protocol is declared (above / below / another file), every arm compiled and EXECUTED:
                // with the protocol ABOVE, `func f(_ h: P?) { h?.emit() }` and six sibling unwrap
                // spellings were ABSENT from `functions[]` and `deny Net` exited 0, while the
                // byte-identical file with the protocol BELOW charged them. The INVERSE existed too —
                // `h.map { $0.emit() }` and a generic `if let` charged ABOVE and went silent BELOW and
                // cross-file — because those consumers read `protoParams` where the others read `params`.
                // Populating whichever ONE map blinds the other's consumers, so populate BOTH; the
                // Driver's `backfillProtoParams` closes the half this file cannot see.
                if protocolMethods[resolved] != nil { info.protoParams[pname] = resolved }
                // …and the TYPE, unconditionally. Not a new index shape: this is exactly what the
                // protocol-declared-BELOW spelling has always recorded, now recorded for both orders.
                info.params[pname] = tn
                if isOpaqueParam(p.type) { info.opaqueParams.insert(pname) }
                // ERASED vs MONOMORPHIZED. `typeName` collapses `some P` and `any P` to `P`, but they are
                // not interchangeable for class-hierarchy analysis: `any P` is an existential, so the
                // types conforming here really are its candidate witnesses, whereas `some P` is opaque and
                // the CALLER picks the single concrete type — dispatching it over every local conformer
                // charges effects the callee cannot perform. Measured: with an IMPORTED protocol,
                // `func f(_ s: some Speaker) { s.speak() }` called only with a pure conformer was charged
                // the effectful conformer's Env. Recording nothing here leaves `some P` behaving exactly
                // like its equivalent spelling `<T: P>`, which was already inert.
                //
                // THE LOCAL-PROTOCOL ARM IS DELIBERATELY UNTOUCHED, AND HERE IS THE ARGUMENT. This
                // comment used to end "see the note in SOUNDNESS-VEIN-crossing-the-scan-boundary.md",
                // and that note WAS NEVER WRITTEN — a citation of an argument that does not exist, which
                // is worse than no comment because a reader cannot tell the two apart. Replaced with the
                // reasoning and the measurement that settled it (2026-07-26).
                //
                // The two cases are NOT the same question. For an IMPORTED protocol the conformers
                // visible here are an ARBITRARY SUBSET of the candidate set: the caller lives in another
                // module and may supply a type this scan has never seen, so unioning our few conformers
                // is neither the true set nor a bound on it — it is one member picked out of an
                // unbounded one. For a LOCALLY declared protocol the conformers in scope BOUND the
                // instantiations (and where they do not — an open hierarchy, an unresolvable witness —
                // `protoDispatches`' completeness test already falls to a disclosed `Unknown` rather
                // than to a partial union). So the union over local conformers is the sound
                // over-approximation of a generic function, not a fabrication.
                //
                // MEASURED, both candidate treatments, 14 real Swift targets / 12 004 entries. The
                // trigger is small and real: 17 monomorphized local-protocol dispatch sites
                // (swift-syntax 4, Alamofire 4, TCA 7, SQLite.swift 1, console-kit 1).
                //   - SUPPRESS THE ARM: 5 effect losses and 7 entries REMOVED, and among them
                //     `_$willModify` goes from a disclosed `Unknown[dispatch:…]` to ABSENT. That is a
                //     purity claim manufactured by a fabrication fix — disqualified outright.
                //   - DISCLOSE `Unknown` INSTEAD: nothing goes silent (Unknown 10 539 → 10 540), but 9
                //     concrete effects degrade to a hedge. Traced, and the headline row is what decides
                //     it: TCA's `final class ScopedCore<Base: Core>: Core { func send() { base.send() } }`
                //     — `Base` is bounded by `Core`, EVERY one of the 8 in-scan conformers is a legal
                //     instantiation, and they compose, so the union IS the candidate set. Replacing it
                //     with `Unknown` trades a correct answer for a hedge.
                // The residual this leaves is real and general rather than protocol-specific: candor
                // does not specialize at call sites, so a generic function whose only instantiation in
                // THIS program is pure still carries the union. That is a statement about what a public
                // generic function can be asked to do, and it is the same answer any caller-agnostic
                // per-function analysis gives.
                //
                // (RESTORED, and now unconditional — see the two lines above. Suppressing the type here,
                // the first version of that fix, killed far more than the local-conformer CHA it was
                // aiming at: `vars` is seeded from `info.params`, so the receiver lost typed resolution
                // for the classifier AND for the SPEC §2 cross-package join — `func upload(_ c: some
                // Uploader) { c.send() }` went from Fs to ABSENT-and-pure against a chained report that
                // named Uploader.send. The erasure distinction belongs on the CHA arm alone; it is
                // recorded, not enforced, here.)
            }
            // protocol COMPOSITION param (`_ x: A5 & B5`): `t.name` is nil (`typeName` does not collapse
            // a composition to one name — dispatch has to try EACH member, not pick one), so none of the
            // branches above fire and this param was left completely untyped: `x.a5()` inside `func
            // runComposed(_ x: A5 & B5) { x.a5() }` read silent-pure. Record every LOCALLY-declared
            // composed protocol (an imported one has no conformers here to dispatch over anyway); see
            // `protoCompositionSep`'s doc for the encoding and why it is safe through every other consumer.
            else if let comps = compositionTypeNames(p.type)?.filter({ protocolMethods[$0] != nil }), !comps.isEmpty {
                info.protoParams[pname] = comps.joined(separator: String(protoCompositionSep))
            }
            else { let te = tupleElements(p.type); if !te.isEmpty { info.tupleParams[pname] = te } }  // `p: (A, B)`
        }
        fns.append(info)
        // DEFAULT-ARGUMENT expressions: `func f(_ x: T = effExpr())` — when a caller OMITS the arg the
        // default expr runs. It only runs when `f` is CALLED, so its effects are a subset of what every
        // call to `f` reaches — charging them to `f`'s unit (a same-qual accessor unit that unions in
        // propagation) is sound and reaches every omitting caller. (Mislocates onto the callee rather
        // than the caller — accepted, never silent-pure; the precise per-caller attribution would need
        // call-site omission analysis, out of scope for this LOW-priority hole.)
        for p in sig.parameterClause.parameters {
            guard let dv = p.defaultValue?.value else { continue }
            var d = FnInfo(qual: info.qual, loc: loc(node))
            d.simpleQual = info.simpleQual
            d.enclosingType = typeStack.last
            d.enclosingTypePath = tyPath
            d.access = info.access
            d.body = Syntax(dv)
            d.isAccessor = true
            fns.append(d)
            // R532 — a default-argument EXPRESSION is a body too, and the declaration-kind sweep found it
            // was the one host in the class the four `.skipChildren` sites do not name: it reaches here
            // rather than through them, so `func f(_ s: Sink = { struct C: Sink {…}; return C() }())` was
            // silent BEFORE this row and would have stayed silent after it. Fixing the trigger's four
            // sites and not this one is an audit boundary drawn around the trigger.
            queueBodyLocalTypes(dv)
        }
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        if node.modifiers.contains(where: { $0.name.text == "mutating" }) { mutatingMethodNames.insert(node.name.text) }
        if node.modifiers.contains(where: { $0.name.text == "static" || $0.name.text == "class" }), let ty = typeStack.last {   // R2045
            staticMembersR2045.insert("\(ty).\(node.name.text)"); staticMembersR2045.insert("\(typeStack.joined(separator: ".")).\(node.name.text)")
        }
        // R243 — a MEMBER may carry the constraint instead of the extension:
        // `extension Gen { func run(_ v: [Int]) -> [Int] where F == (Int) -> Bool { v.filter(op) } }`.
        // Measured silent in exactly the same way as the extension-level spelling, so the clause is
        // recorded under the ENCLOSING TYPE, the one scope a field of `F` can be reached from. Recording
        // it type-wide cannot over-charge a sibling method: the field is only ever CHARGED where it is
        // INVOKED, and it can only be invoked where some constraint makes it callable.
        if let ty = typeStack.last, node.genericWhereClause != nil {
            recordTypeGenerics(ty, nil, node.genericWhereClause, memberLevel: true)
        }
        recordReturn(node.name.text, node.signature,
                     generics: Set(node.genericParameterClause?.parameters.map { $0.name.text } ?? []))
        if !Self.r1044bOff {   // SOUNDNESS R1044 residual
            let own = Set(node.genericParameterClause?.parameters.map { $0.name.text } ?? [])
            if let ty = typeStack.last {
                let g = node.signature.returnClause.flatMap { bareGenericName($0.type) }.flatMap { own.contains($0) ? nil : $0 }
                lgMemberReturns.append((ty, node.name.text, g))
            }
            let ra: [String]? = node.signature.returnClause.flatMap { rc -> [String]? in
                let a = directGenericArgumentNames(rc.type); return a.isEmpty || a.contains(where: own.contains) ? nil : a }
            if let e = lgReturnArgs[node.name.text] { if e != ra { lgReturnArgs[node.name.text] = [String]?.none } }
            else { lgReturnArgs[node.name.text] = ra }
        }
        if let rc = node.signature.returnClause {   // SOUNDNESS R990/R991 — see `returnDecls`
            // The function's OWN generic parameters travel with the type: `-> T` names no type at all, and
            // a local type that happens to be called `T`/`Value`/`Element` must not answer for it. The
            // owner's generic parameters are added in the Driver, once every file's are known.
            let gens = Set(node.genericParameterClause?.parameters.map { $0.name.text } ?? [])
            let scope = typeStack.isEmpty ? nil : typeStack.joined(separator: ".")
            returnDecls[node.name.text, default: []].append((rc.type, gens, scope))
            if let owner = typeStack.last {
                returnDecls["\(owner).\(node.name.text)", default: []].append((rc.type, gens, scope))
                // SOUNDNESS R1513 — and under the nested declaration's FULL path: `Owner.leaf` is POISONED the moment
                // two same-named types (`A.T`, `Z.T`) declare `leaf` with different returns, and the path key is
                // the one that still answers for each (`mk().eff()` in `A.T` was dropped, executed).
                if let sc = scope, r1513Path(owner, sc) {
                    let k = "\(sc).\(node.name.text)"
                    returnDecls[k, default: []].append((rc.type, gens, scope))
                    returnDeclPathOwnerR1513[k] = (owner, sc, node.name.text)
                }
            }
        }
        recordOpaqueSeqReturn(node.name.text, node.signature, body: node.body)
        collect(node.name.text, sig: node.signature, body: node.body, node: node)
        queueBodyLocalTypes(node.body)   // R532 — the conformance the lexical walk does NOT carry
        return .skipChildren // nested decls attribute lexically via the body walk (documented)
    }
    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        if !Self.r1044bOff, let ty = typeStack.last {   // SOUNDNESS R1044 residual
            let own = Set(node.genericParameterClause?.parameters.map { $0.name.text } ?? [])
            var shape = LocalGenericInit(labels: [], sig: [], bind: [:])
            for (i, p) in node.signature.parameterClause.parameters.enumerated() {
                shape.labels.append(p.firstName.text)
                shape.sig.append((nil, p.defaultValue != nil, p.ellipsis != nil))
                if let g = bareGenericName(p.type), !own.contains(g), p.ellipsis == nil { shape.bind[i] = g }
            }
            lgInits.append((ty, shape))
        }
        collect("init", sig: node.signature, body: node.body, node: node)
        queueBodyLocalTypes(node.body)   // R532
        return .skipChildren
    }

    // SUBSCRIPT accessor units (the silent-pure hole: `obj[i]` runs the getter/setter body, which
    // had no visitor at all). A subscript collects under `Type.subscript`; a read `obj[i]` / write
    // `obj[i] = v` edges to it (CallCollector models the SubscriptCallExpr). Getter AND setter bodies
    // union — a read of an effectful setter over-approximates (the sound direction), as candor can't
    // tell read vs write apart at every site (`obj[i] += 1` does both).
    override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
        queueBodyLocalTypes(node.accessorBlock)   // R532 — ahead of the guard, which is a skip site too
        guard let ty = typeStack.last else { return .skipChildren }
        let tyPath = typeStack.joined(separator: ".")
        // the element type — types the setter's implicit `newValue` so `newValue.effectfulMethod()` in a
        // subscript setter resolves (else it read silent-pure, the property-setter hole, subscript edition).
        let elemType = typeName(node.returnClause.type).name
        var bodies: [(body: Syntax, setterParam: String?)] = []
        if let ab = node.accessorBlock {
            switch ab.accessors {
            case .getter(let items): bodies.append((Syntax(items), nil))
            case .accessors(let list):
                for acc in list {
                    guard let b = acc.body else { continue }
                    let sp: String?
                    switch acc.accessorSpecifier.text {
                    case "set", "willSet": sp = acc.parameters?.name.text ?? "newValue"
                    case "didSet":         sp = acc.parameters?.name.text ?? "oldValue"
                    default:               sp = nil
                    }
                    bodies.append((Syntax(b), sp))
                }
            }
        }
        if node.modifiers.contains(where: { $0.name.text == "open" }) { openMemberQuals.insert("\(tyPath).subscript") }   // R1416
        for (b, setterParam) in bodies {
            var info = FnInfo(qual: "\(tyPath).subscript", loc: loc(node))
            info.selfExtrasR1706 = selfBoundsR1706(of: Syntax(node), ownWhere: node.genericWhereClause)   // SOUNDNESS R1706
            info.simpleQual = "\(ty).subscript"
            info.enclosingType = ty
            info.enclosingTypePath = tyPath
            info.body = b
            info.isAccessor = true
            info.subscriptParamsR1526 = node.parameterClause.parameters.map { $0.type.trimmedDescription }
            // a subscript parameter has NO argument label unless it spells two names (`subscript(dynamicMember k: …)`)
            info.subscriptLabelsR2043 = node.parameterClause.parameters.map { p in
                (p.secondName != nil && p.firstName.text != "_" ? p.firstName.text : nil, p.defaultValue != nil) }
            if let sp = setterParam {
                info.paramNames.insert(sp)                   // a binder even when its type didn't resolve
                if let et = elemType { info.params[sp] = et }
            }
            fns.append(info)
        }
        return .skipChildren
    }

    // `deinit` I/O (no visitor existed — its body was invisible). Collect under `Type.deinit`; the
    // effect attributes to the deinit unit itself (it runs at scope-exit; there is no single caller
    // site to charge, mirroring a JVM finalizer / the spec's scope-exit attribution).
    override func visit(_ node: DeinitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        queueBodyLocalTypes(node.body)   // R532
        guard let ty = typeStack.last else { return .skipChildren }
        let tyPath = typeStack.joined(separator: ".")
        var info = FnInfo(qual: "\(tyPath).deinit", loc: loc(node))
        info.simpleQual = "\(ty).deinit"
        info.enclosingType = ty
        info.enclosingTypePath = tyPath
        info.body = node.body.map { Syntax($0) }
        info.isAccessor = true
        fns.append(info)
        return .skipChildren
    }

    // ---- SOUNDNESS R532 — body-local conformers -------------------------------------------------

    /// Queue every OUTERMOST supertype-declaring type declaration inside `body` (see
    /// `pendingBodyLocalTypes`). Outermost only: once the queued node is walked, a type nested inside
    /// IT is reached by the ordinary member walk, exactly as it is at file scope.
    private func queueBodyLocalTypes(_ body: (some SyntaxProtocol)?) {
        guard let body else { return }
        let finder = BodyLocalTypeFinder(viewMode: .sourceAccurate)
        finder.walk(body)
        for n in finder.found {
            // `#if`-gated INSIDE the body, or the whole declaration gated from further out — either way
            // this declaration is conditional, which is what `declaredTypesUnconditional` records.
            var conditional = ifConfigDepth > 0
            var p: Syntax? = n.parent
            while let cur = p, cur.id != Syntax(body).id {
                if cur.is(IfConfigDeclSyntax.self) { conditional = true; break }
                p = cur.parent
            }
            pendingBodyLocalTypes.append((node: n, conditional: conditional))
            if Env.traceValue("CANDOR_R532_INSTR") == "1" {
                let l = n.startLocation(converter: converter)
                FileHandle.standardError.write(
                    "R532HIT \(file):\(l.line) \(n.asProtocol(NamedDeclSyntax.self)?.name.text ?? "?")\n".data(using: .utf8)!)
            }
        }
    }

    /// Walk the queued body-local type declarations. Called ONCE per file, by the Driver, after
    /// `walk(tree)`. Each declaration is walked by a FRESH sub-collector whose tables are discarded,
    /// and exactly three outputs are copied back: the minted UNITS, and the conformance edge in its two
    /// spellings (`conformers`, keyed on the protocol; `pathSupers`, keyed on the subtype's path).
    ///
    /// THE ENUMERATION IS THE FIX, AND IT WAS MEASURED, NOT REASONED. The first cut merged the
    /// body-local declaration into this collector wholesale — the identical treatment a file-scope type
    /// gets — and the 12-package A/B came back `ADDED 13 REMOVED 2 CHANGED 22`. Both removals were
    /// swift-syntax, both in the SILENT direction, and both were ONE mechanism: `validateLayout` declares
    /// `enum TokenChoice { case keyword(StaticString) … }` inside its body, while the package also has a
    /// file-scope `public enum TokenChoice { case keyword(Keyword) … }`. `caseAssoc` is keyed on the CASE
    /// NAME, scan-globally, and the Driver binds a `case .keyword(let k)` pattern only when that name has
    /// exactly ONE associated type (`ts.count == 1`, never guess). The extra entry made `keyword`
    /// ambiguous, `k.spec` stopped resolving, and `TokenChoice.identifier` went from `inferred:
    /// ["Unknown"]` to ABSENT — a purity claim manufactured by a fabrication fix, plus the
    /// `SwiftSyntax#Equatable.identifier` union entry it fed. Ground-truthed from swift-syntax's own
    /// source (`RawSyntaxValidation.swift:22` and `CodeGeneration/…/Child.swift:17`), not from a report.
    ///
    /// WHY AN ENUMERATED CONTRIBUTION AND NOT A CASE-BY-CASE EXCLUSION. `caseAssoc` is not the only
    /// index here whose semantics is "unique ⇒ resolve, ambiguous ⇒ give up" or "last write wins":
    /// `returnsTmp`, `constStrings`, `typeAliases`, `fields`, `declaredTypes`, the `typeGeneric*` maps
    /// are all keyed on a BARE name and all fail in the same direction. Excluding the one that bit
    /// would be an audit boundary drawn around its own trigger. Enumerating what a body-local
    /// declaration MAY contribute inverts the failure direction: an index this method forgets to copy
    /// stays byte-identical to the pre-fix engine, so an omission costs precision on the NEW unit and
    /// can never delete an existing row.
    ///
    /// AND THE ENUMERATION IS EXACTLY WHAT THE LANGUAGE LICENSES. A body-local type's NAME is
    /// unspellable outside its own body — `extension` and `protocol` are file-scope-only in Swift — so
    /// every index that answers *"what does this type name written elsewhere mean"* can only be made
    /// wrong by it. The one question where a body-local conformer is a genuine answer is the CHA's,
    /// which is keyed on the PROTOCOL and asks who implements it; that is `conformers`, and it is the
    /// direction that over-charges rather than the one that goes silent.
    ///
    /// The units are appended under the BARE type name, exactly as a file-scope declaration's are.
    /// Two same-named conformers merge into one over-charging unit — the bare-name identity this engine
    /// already has for file-scope types across files. The alternative, a path-qualified `register.L`, is
    /// worse and measurably so: the ⟨0.39⟩ union loop skips any bare tail owned by two distinct paths,
    /// so a qualified body-local `L` beside a file-scope `L` would DELETE the file-scope type's union
    /// entry.
    func finishBodyLocalTypes() {
        var rounds = 0
        while !pendingBodyLocalTypes.isEmpty {
            rounds += 1
            if rounds > 64 { break }   // a body-local type inside a body-local type's method, ad infinitum
            let batch = pendingBodyLocalTypes
            pendingBodyLocalTypes = []
            for item in batch {
                let sub = DeclCollector(file: file, converter: converter)
                sub.ifConfigDepth = item.conditional ? 1 : 0
                sub.walk(item.node)
                // ---- THE ENUMERATED CONTRIBUTION. Everything else in `sub` is discarded. ----
                fns.append(contentsOf: sub.fns)
                for (proto, types) in sub.conformers { conformers[proto, default: []].append(contentsOf: types) }
                for (path, sups) in sub.pathSupers { pathSupers[path, default: []].append(contentsOf: sups) }
                // a body-local type declared inside a body-local type's own method
                pendingBodyLocalTypes.append(contentsOf: sub.pendingBodyLocalTypes)
            }
        }
    }
}

/// SOUNDNESS R532 — finds the OUTERMOST supertype-declaring type declarations in a statement body.
/// Stops at each hit (`.skipChildren`): what is nested inside a queued declaration is reached by
/// `DeclCollector`'s ordinary member walk once that declaration is walked.
private final class BodyLocalTypeFinder: SyntaxVisitor {
    var found: [Syntax] = []
    private func take(_ n: some SyntaxProtocol, _ inh: InheritanceClauseSyntax?) -> SyntaxVisitorContinueKind {
        guard let inh, !inh.inheritedTypes.isEmpty else { return .visitChildren }
        found.append(Syntax(n))
        return .skipChildren
    }
    override func visit(_ n: StructDeclSyntax) -> SyntaxVisitorContinueKind { take(n, n.inheritanceClause) }
    override func visit(_ n: ClassDeclSyntax) -> SyntaxVisitorContinueKind { take(n, n.inheritanceClause) }
    override func visit(_ n: EnumDeclSyntax) -> SyntaxVisitorContinueKind { take(n, n.inheritanceClause) }
    override func visit(_ n: ActorDeclSyntax) -> SyntaxVisitorContinueKind { take(n, n.inheritanceClause) }
}

/// SOUNDNESS R951 — the type names appearing as GENERIC ARGUMENTS of a spelled type, recursively, in source
/// order and de-duplicated: `Tiny<Noisy>.Storage` -> [Noisy]; `[Pair<A, B>]` -> [Pair, A, B]; `Noisy?` and
/// `[Noisy]` -> [Noisy] (an Optional / Array / Dictionary spelling IS a generic argument). The outermost
/// nominal type itself is not included.
/// SOUNDNESS R905 — the DIRECT generic arguments of a nominal type spelling, in order, or `[]` when any of them
/// has no name (a function type, a tuple) — a partial list would misalign the positions a caller indexes.
/// SOUNDNESS R1044 residual — one initializer of a local generic type: its argument labels (`_` = none), the
/// default/variadic shape `alignWitnessArgs` needs, and which parameter positions are written as exactly one of
/// the type's generic parameters (`v: V`, `_ v: V?`).
struct LocalGenericInit {
    var labels: [String]
    var sig: [(type: String?, hasDefault: Bool, variadic: Bool)]
    var bind: [Int: String]
}

/// SOUNDNESS R1044 residual — THE INSTANTIATION OF A LOCAL GENERIC TYPE, which no fact carried: `rootOf` types a
/// value by a bare name, so `Box(v: E())` was a `Box` and `get() -> V` / `.v` answered nothing (`V` names no type,
/// R1010). The value's generic ARGUMENTS are read off the expression that made it (CallCollector
/// `localGenericArgs`), and these facts say which argument a member's return or a field's type is.
struct LocalGenericFacts {
    var order: [String: [String]] = [:]          // Type -> generic params in order
    var memberReturns: [String: Int] = [:]       // "Type.leaf" -> index of the param its return is
    var fieldParams: [String: Int] = [:]         // "Type.field" -> index of the param its type is
    var inits: [String: [LocalGenericInit]] = [:]
    var returnArgs: [String: [String]] = [:]     // factory leaf -> its return type's direct generic arguments
    var memberLeaves: Set<String> = []
    var fieldNames: Set<String> = []
    /// Names that are NOT types anywhere in the scan — every type's and function's generic parameters and every
    /// protocol's associated types. A generic argument spelled with one (`DLEQProof<GE.Scalar>`, a factory's
    /// `-> InputSpan<Element>`) names the DECLARATION's parameter, not a type at the use site, so it answers
    /// nothing (R1010's rule, which a local type that happens to share the name must not defeat).
    var nonTypeNames: Set<String> = ["Self"]
    /// SOUNDNESS R1515 — `"Type.field"` / `"Full.Path.field"` -> a field spelled `G.Assoc` (see `assocFieldsR1515`).
    struct AssocFieldR1515: Equatable { var param: String; var assoc: String; var wrap: String; var path: String }
    var assocFieldsR1515: [String: AssocFieldR1515] = [:]
}

/// SOUNDNESS R1044 nested — one generic argument of a local generic type's instantiation, with ITS OWN arguments
/// when it is itself a local generic type whose arguments were read (`Box(v: Box(v: E()))` -> `[Box[E]]`). `args` is
/// empty where they were not read, which is every answer the residual fix gave.
struct LocalGenericArg: Equatable {
    var name: String
    var args: [LocalGenericArg?] = []
}

/// SOUNDNESS R1044 residual — `V`, `V?`, `V!`, `Optional<V>` written as a bare identifier with no arguments.
func bareGenericName(_ t: TypeSyntax) -> String? {
    var x = desugaredType(t)
    if let a = x.as(AttributedTypeSyntax.self) { x = a.baseType }
    if let o = x.as(OptionalTypeSyntax.self) { x = o.wrappedType }
    else if let o = x.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { x = o.wrappedType }
    guard let id = x.as(IdentifierTypeSyntax.self), id.genericArgumentClause == nil else { return nil }
    return id.name.text
}

/// SOUNDNESS R1176 — the stdlib container a WRITTEN type is (`[T]`/`Array<T>`, `Set<T>`, `[K: V]`/`Dictionary<K, V>`),
/// seeing through one level of Optional; nil for anything else.
func stdlibContainerKindR1176(_ t: TypeSyntax) -> String? {
    var x = desugaredType(t)
    if let o = x.as(OptionalTypeSyntax.self) { x = desugaredType(o.wrappedType) }
    else if let o = x.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { x = desugaredType(o.wrappedType) }
    if x.is(ArrayTypeSyntax.self) { return "array" }
    if x.is(DictionaryTypeSyntax.self) { return "dictionary" }
    if let id = x.as(IdentifierTypeSyntax.self), id.name.text == "Set", id.genericArgumentClause?.arguments.count == 1 {
        return "set"
    }
    return nil
}

/// SOUNDNESS R1523 — the PLATFORM generic types whose arguments are ELEMENTS, not a base the type iterates: iterating
/// `[L]`, `Set<L>`, `AnySequence<L>` or `Optional<L>` yields `L` values and never runs `L`'s own iterator. A DENYLIST of
/// platform names only — a name missing here is read as a wrapper (charged), the direction that cannot hide an effect.
let ELEMENT_GENERIC_TYPES_R1523: Set<String> = [
    "Array", "ContiguousArray", "ArraySlice", "Set", "Dictionary", "Optional", "CollectionOfOne", "Repeated",
    "EmptyCollection", "AnySequence", "AnyIterator", "AnyCollection", "AnyBidirectionalCollection",
    "AnyRandomAccessCollection", "UnfoldSequence", "UnfoldFirstSequence", "StrideTo", "StrideThrough", "KeyValuePairs",
    "Range", "ClosedRange", "PartialRangeFrom", "PartialRangeUpTo", "PartialRangeThrough", "Result", "Task",
    "UnsafePointer", "UnsafeMutablePointer", "UnsafeBufferPointer", "UnsafeMutableBufferPointer", "Unmanaged",
    "AsyncStream", "AsyncThrowingStream", "CheckedContinuation", "UnsafeContinuation", "TaskGroup", "ThrowingTaskGroup",
    "Published", "Binding", "State", "StateObject", "ObservedObject", "Just", "Future", "AnyPublisher",
    "PassthroughSubject", "CurrentValueSubject", "NSCache", "NSMapTable", "NSHashTable",
    "KeyPath", "WritableKeyPath", "ReferenceWritableKeyPath", "PartialKeyPath",
]

/// SOUNDNESS R1523 — a WRITTEN type read as a generic instantiation and its arguments: `G<A, B>`, `G<A>.Iterator`
/// (a type nested in the instantiation), `Module.G<A>`, through `inout`/attributes and one Optional. `args` is every
/// argument name, recursing into an argument that is itself a non-element generic (`G<H<A>>` gives `H`, `A`); an
/// element-generic argument (`[A]`, `Set<A>`) contributes nothing below it. nil for a non-generic or element-generic head.
func typePositionArgsR1523(_ t: TypeSyntax) -> (head: String, args: [String])? {
    var x = desugaredType(t)
    if let a = x.as(AttributedTypeSyntax.self) { x = desugaredType(a.baseType) }
    if let o = x.as(OptionalTypeSyntax.self) { x = desugaredType(o.wrappedType) }
    else if let o = x.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { x = desugaredType(o.wrappedType) }
    func flatten(_ a: TypeSyntax, _ depth: Int) -> [String] {
        guard depth < 8 else { return [] }
        let y = desugaredType(a)
        var name: String? = nil, clause: GenericArgumentClauseSyntax? = nil
        if let id = y.as(IdentifierTypeSyntax.self) { name = id.name.text; clause = id.genericArgumentClause }
        else if let mt = y.as(MemberTypeSyntax.self) {
            clause = mt.genericArgumentClause
            name = clause != nil ? mt.name.text : typeName(y).name
        }
        guard let n = name else { return [] }
        guard let c = clause else { return [n] }
        if ELEMENT_GENERIC_TYPES_R1523.contains(n) { return [] }
        return [n] + c.arguments.compactMap { $0.argument.as(TypeSyntax.self) }.flatMap { flatten($0, depth + 1) }
    }
    // the innermost generic instantiation along a member-type path: `G<A>.Iterator`, `M.G<A>`, `G<A>.Inner.Deeper`
    var cur: TypeSyntax? = x
    while let c = cur {
        var name: String? = nil, clause: GenericArgumentClauseSyntax? = nil
        if let id = c.as(IdentifierTypeSyntax.self) { name = id.name.text; clause = id.genericArgumentClause }
        else if let mt = c.as(MemberTypeSyntax.self) {
            guard let cl = mt.genericArgumentClause else { cur = mt.baseType; continue }
            name = mt.name.text; clause = cl
        }
        guard let n = name, let cl = clause, !ELEMENT_GENERIC_TYPES_R1523.contains(n) else { return nil }
        return (n, cl.arguments.compactMap { $0.argument.as(TypeSyntax.self) }.flatMap { flatten($0, 0) })
    }
    return nil
}

func directGenericArgumentNames(_ t: TypeSyntax) -> [String] {
    var x = desugaredType(t)
    if let o = x.as(OptionalTypeSyntax.self) { x = o.wrappedType }
    guard let id = x.as(IdentifierTypeSyntax.self), let clause = id.genericArgumentClause else { return [] }
    let names = clause.arguments.compactMap { $0.argument.as(TypeSyntax.self).flatMap { typeName($0).name } }
    return names.count == clause.arguments.count ? names : []
}

func genericArgumentNames(_ t: TypeSyntax) -> [String] {
    var out: [String] = []
    func add(_ x: TypeSyntax) {
        if let n = typeName(x).name, !out.contains(n) { out.append(n) }
        walk(x)
    }
    func walk(_ x: TypeSyntax) {
        let x = desugaredType(x)   // R976 — `Optional<Noisy>` walks as `Noisy?`
        if let id = x.as(IdentifierTypeSyntax.self) {
            for a in id.genericArgumentClause?.arguments ?? [] {
                if let at = a.argument.as(TypeSyntax.self) { add(at) }
            }
        } else if let m = x.as(MemberTypeSyntax.self) {
            walk(m.baseType)
            for a in m.genericArgumentClause?.arguments ?? [] {
                if let at = a.argument.as(TypeSyntax.self) { add(at) }
            }
        } else if let a = x.as(ArrayTypeSyntax.self) { add(a.element)
        } else if let d = x.as(DictionaryTypeSyntax.self) { add(d.key); add(d.value)
        } else if let o = x.as(OptionalTypeSyntax.self) { add(o.wrappedType)
        } else if let o = x.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { add(o.wrappedType)
        } else if let at = x.as(AttributedTypeSyntax.self) { walk(at.baseType)
        } else if let tu = x.as(TupleTypeSyntax.self) { for e in tu.elements { add(e.type) } }
    }
    walk(t)
    return out
}
