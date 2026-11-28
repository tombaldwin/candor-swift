import XCTest
import Foundation
import SwiftParser
import SwiftSyntax

/// THE SET OF NAME-KEYED MAPS A REBIND MUST INVALIDATE IS NOW DERIVED, NOT LISTED.
///
/// One mechanism has produced SEVEN defects in this collector across three days, every one the same
/// shape: a name-keyed fact outliving the binding that set it. Each fix removed one enumeration and
/// left another standing.
///
///   `71de627`, `83cd607`  — a binder form nobody had enumerated did not clear
///   `42093b6`             — THE CATCH-ALL BINDER: `visit(IdentifierPatternSyntax)` is where the
///                           language puts every pattern binding, so an unenumerated binder FORM now
///                           defaults to dropping a stale binding. It removed the enumeration of
///                           binder forms — and clears a LIST of maps, which is the same enumeration
///                           one level up.
///   `c77038f`             — `protoTyped` and `localConstStrings` were not on that list
///   `c2c85e3`             — nor was `fnValueAlias`, and the audit that produced `c77038f` had
///                           explicitly cleared it by probing only the LOSS direction
///
/// So the remedy is not another entry on another list. This file makes the OBLIGATION derived: it
/// parses `CallCollector.swift` with the same parser the engine uses, enumerates the class's stored
/// properties from the parse tree, and requires each one to appear in `disposition` below. Adding a
/// map without classifying it fails a test. Classifying it as cleared without writing the clear fails
/// a test. Classifying it as scoped without saving AND restoring it fails a test.
///
/// WHAT IS AUTHORED AND WHAT IS DERIVED. The SET is derived — nobody keeps it current, and neither a
/// forgotten entry nor a stale one can survive. The JUDGEMENT is authored, and it has to be: whether a
/// `[String: X]` is keyed by a BINDING name or by a TYPE name is a fact about meaning, not syntax, and
/// the two hedging sets must NOT be cleared (clearing them lets a shadowed name resolve to silence,
/// which is the mirror sin). Forcing that judgement to be written down, once per property, is the
/// whole of what this file buys.
///
/// WHAT THIS FILE CANNOT SEE, STATED SO THE NEXT READER DOES NOT ASSUME IT IS COVERED. The derivation
/// is over DECLARATIONS: which maps exist, and whether the clear/save/restore paths mention each one.
/// It says nothing about whether every BINDER SITE takes those paths, and a review found exactly that
/// defect after this file shipped — `typeEnumCaseBinding`'s TYPED branch called `shadowName` (the four
/// FLAGS) and wrote `vars` over the top, so `protoTyped` survived and an enum payload binding shadowing
/// a protocol-typed parameter dispatched over that protocol's conformers. Every row here was green
/// through it, correctly: `protoTyped` IS classified, IS cleared in `clearBindingTypeOnly`, and IS
/// saved and restored. The map's disposition was right; one branch did not honour it.
///
/// THE STRENGTHENING WAS CONSIDERED AND REFUSED, and the reason is a property of the property. What was
/// violated is per-NAME and per-CONTROL-PATH — "before a binder writes a fact about `x`, every other
/// per-binding map keyed by `x` is invalidated" — and a parse tree shows declarations and mentions, not
/// which of two branches ran. The two derivable approximations were both priced:
///   - "every METHOD that writes a per-binding map must also mention a clear helper" — the defective
///     method mentioned BOTH `shadowName` and `clearBinding`; it would have passed.
///   - "every WRITE SITE must be listed in an authored allowlist" — derivable and exact, but the site
///     in question predates the wave, so its entry would have been written years before the branch went
///     wrong; it would have passed too. It also re-introduces the authored list this file exists to
///     delete, one level down, over ~25 `vars` writes.
/// So the remedy is at the SITE, not in a test: the branches were fused so that no path through
/// `typeEnumCaseBinding` can write a type without the clear having run. `TypedRebindShadowProcessTests`
/// is the behavioural gate, with a rename control per row. If a third form of this defect appears, the
/// thing to re-price is the binding-model rewrite (see `enterShadowScope`), not another derivation here.
///
/// A SOURCE-LEVEL TEST BECAUSE REFLECTION IS NOT AVAILABLE: `CallCollector` lives in the EXECUTABLE
/// target, which a test target cannot import, so `Mirror` over a live instance is out. The parse tree
/// is the next-best derivation and is exact rather than approximate — a regex over the source would be
/// the "parser that silently mis-attributes" this project has already been bitten by, so this uses
/// SwiftParser and asserts the extracted set both ways.
final class NameKeyedStateTests: XCTestCase {

    enum Disposition {
        /// A per-binding FACT. A rebind must drop it (`shadowName` or `clearBindingTypeOnly`), and if
        /// `scoped` the enclosing block must give it back (`ShadowSave`) — because dropping it at scope
        /// close costs a real reach, which is the mirror of the fabrication the clear closes.
        case clearedOnRebind(scoped: Bool)
        /// A HEDGE. Clearing it lets a shadowed name fall through to silence — the cardinal sin — so it
        /// is deliberately left alone and over-hedges instead. The reason is the payload.
        case deliberatelyKept(String)
        /// A LEXICAL EXISTENCE SET: not a per-binding FACT that a rebind invalidates, but a claim that
        /// a name IS a local right here. Nothing clears it — a binder only ever adds — so the discipline
        /// it needs is the SCOPE half alone: saved on entry, restored on close, because the claim stops
        /// being true when the block ends. The reason is the payload.
        case lexicallyScoped(String)
        /// KNOWN DEFECTIVE, measured, filed. Recorded here so the next audit inherits the numbers
        /// instead of the surprise.
        case knownDefect(String)
        /// A program-wide index injected at construction — keyed by a TYPE name, a MODULE name or a
        /// declaration name, never by a binding. A rebind has nothing to say about it.
        case immutableIndex
        /// Output, accumulator, or scope bookkeeping. Never consulted to resolve a NAME to a binding.
        case notPerBinding
    }

    /// EVERY stored property of `CallCollector`, and what a rebind does to it.
    static let disposition: [String: Disposition] = [
        // ── per-binding facts: cleared, and scoped because dropping them at scope close costs a reach
        "monoNames":         .clearedOnRebind(scoped: true),
        "depBoundLocals":    .clearedOnRebind(scoped: true),
        "localConstStrings": .clearedOnRebind(scoped: true),
        "fnValueAlias":      .clearedOnRebind(scoped: true),
        // SOUNDNESS R1873 — the method reference a `let g = r.get` holds; `fnValueAlias`'s twin, on its lifecycle.
        "methodRefR1873":    .clearedOnRebind(scoped: true),
        "protoTyped":        .clearedOnRebind(scoped: true),
        "opaqueElem":        .clearedOnRebind(scoped: true),
        // ── per-binding TYPES: cleared, deliberately NOT scoped. A stale type is dangerous inward and
        //    merely lossy outward, so the clear is enough; `typeScopes` restores them for a `for`
        //    binder, whose scope is strictly the loop, and that is the only place it is needed.
        "vars":              .clearedOnRebind(scoped: false),
        // SOUNDNESS R610 — the GUESS FLAG that travels with `vars`. Not a second type index: it says
        // that the type in `vars` came from `rootOf`'s outer-base CONVENTION (an unexplained `.member`
        // hop) rather than from a resolution, so the §2 key site can refuse it the way it refuses the
        // DIRECT spelling. Its disposition is `vars`'s, necessarily — it describes that entry and is
        // dropped in the same `clearBindingTypeOnly` call, so the two can never disagree about which
        // binding they are talking about.
        //
        // THE FAILURE DIRECTION IF A BINDER REBINDS WITHOUT THE CLEAR, stated because this file's own
        // header says the derivation cannot see that: a stale entry makes the engine treat a
        // RESOLVED binding as a guess, which refuses a §2 key and DISCLOSES. That is over-hedging —
        // the safe side — where a stale `vars` entry is a fabrication. Same map, opposite exposure.
        "opaqueVars":        .clearedOnRebind(scoped: false),
        // ⟨0.40⟩ (SPEC §2 ⟨0.40⟩, R843) the HOP a binding was bound from (`let s = Wrong.shared` -> `Wrong.shared`)
        // and the flag that its `vars` type is the singleton convention's GUESS. Both describe the `vars`
        // entry of the same binding and take its disposition, dropped in `shadowName` on every rebind.
        // FAILURE DIRECTION IF A REBIND SKIPPED THE CLEAR: a stale hop would ask the dependency's `holds` for
        // an earlier binding's declared type — a fabrication; a stale guess flag would hedge a resolved
        // binding — an over-disclosure. Not scoped, as `vars` is not: a hop lost at an inner block's close
        // only loses the resolution, and the guess beside it is still charged AND hedged.
        "holdsVars":         .clearedOnRebind(scoped: false),
        "conventionVars":    .clearedOnRebind(scoped: false),
        "arrayElem":         .clearedOnRebind(scoped: false),
        // SOUNDNESS R585 — THE METATYPE A BINDING HOLDS (`let t: CBase.Type = CSub.self`), and the
        // ELEMENT of a binding that holds `[CBase.Type]`. These are `vars` and `arrayElem` for the ONE
        // type spelling `typeName` cannot record, so they take `vars`'s and `arrayElem`'s disposition
        // necessarily: both are per-BINDING facts, both are dropped in the same `clearBindingTypeOnly`
        // call, and both ride `snapshotType`/`restoreType` so a closure parameter, a `for` binder and a
        // `case let` payload give the name back when their scope closes.
        //
        // THE FAILURE DIRECTION IF A BINDER REBINDS WITHOUT THE CLEAR, stated because this file's own
        // header says the derivation cannot see that: a stale entry charges a later same-named binding
        // the EARLIER one's class hierarchy or conformer set — a fabrication over a call that never
        // performs it. `MetatypeBinderProcessTests.testARebindDropsTheMetatypeBinding` is the
        // behavioural gate, with the no-metatype-binder rename control beside it.
        "metatypeBinders":   .clearedOnRebind(scoped: false),
        "metatypeArrayElem": .clearedOnRebind(scoped: false),
        // VEIN B (R615) — `metatypeArrayElem`'s dictionary twin, on its lifecycle.
        "metatypeDictValue": .clearedOnRebind(scoped: false),
        // VEIN B (R618) — "this container's element was read off a guessed root", moving with `arrayElem`; and
        // "this binding's type came from such an element", moving with `vars` (as `opaqueVars` does).
        "guessElem": .clearedOnRebind(scoped: false),
        "elemGuessVars": .clearedOnRebind(scoped: false),
        // SOUNDNESS R1499 — "this binding's guessed type came through a platform-declared hop", moving with `vars`.
        "platformHopVarsR1499": .clearedOnRebind(scoped: false),
        // SOUNDNESS R1938 (lane LS) — the platform name a LOCAL was typed with by this unit's own spelling. It describes the `vars`
        // entry of that binding (and is read only while `vars` still holds exactly that name), so it is dropped in both
        // `shadowName` and `clearBindingTypeOnly`. SCOPED, unlike `vars`: a stale entry is the fabrication direction (an inner
        // `for d in nested` would read the outer platform binding), and dropping it at an inner block's close would lose the
        // outer binding's platform reading for the rest of the body — fx12 `O12.rebind_block` is the measured cell.
        "lsVarsR1938": .clearedOnRebind(scoped: true),
        // R278 — `[[T]]`'s INNER element, for a binder whose own element is a container. Keyed by the
        // binding name and cleared with `arrayElem` in the same call, for the same reason: a stale entry
        // would hand a later binder over the same name somebody else's element type, which is the
        // fabrication direction. Saved and restored by `snapshotType`/`restoreType` alongside it too, so
        // a loop binder's nested element does not outlive its loop.
        "arrayElemNested":   .clearedOnRebind(scoped: false),
        "dictElem":          .clearedOnRebind(scoped: false),
        "tupleElem":         .clearedOnRebind(scoped: false),
        // R269 — the container-holding SLOTS of a local tuple (`let t = (cbs, 1)`). Same disposition as
        // `tupleElem`, which describes the same binding one index over, and cleared in the same call so
        // the three cannot drift apart on a rebind.
        "tupleArrayElem":    .clearedOnRebind(scoped: false),
        "tupleDictValue":    .clearedOnRebind(scoped: false),
        // ── hedges: MUST NOT be cleared
        "fnTyped": .deliberatelyKept(
            "invoking a fn-typed param defers to callback-flow; clearing it on a rebind sends the "
            + "invocation to the unqualified-free-call arm, which resolves to nothing and reads pure"),
        "opaqueFnLocals": .deliberatelyKept(
            "an opaque fn-typed local invoked is §4 Unknown; clearing it drops the Unknown, and an "
            + "over-hedge on a shadowing binder costs precision where the clear would cost soundness"),
        "opaqueCallableOrigin": .deliberatelyKept(
            "R178 — the `owner.member` an entry in `opaqueFnLocals` was unwrapped OUT OF, so that "
            + "`if let c = self.handler { c() }` answers `dispatch:Type.handler` (the one normative "
            + "detail in the §4 vocabulary) rather than the owner-less `callback:c`. Kept for exactly "
            + "the reason `opaqueFnLocals` is, and it MOVES IN LOCKSTEP WITH IT AT EVERY WRITE ON "
            + "BOTH SIDES: `markOpaqueCallableBinding` sets or clears it with the insert, and the two "
            + "sites that REMOVE a name from `opaqueFnLocals` clear it on the same line. The lockstep "
            + "is not decoration — without it a rebind could leave a stale owner standing while "
            + "`fnTyped` still held the name, and a later binder over that name would report somebody "
            + "else's `dispatch:owner.member`, which is a WRONG normative detail and worse than none. "
            + "Clearing it independently of the hedge could only downgrade a disclosure's KIND, never "
            + "remove the disclosure."),
        // ── R178: a program-wide TYPE-SPELLING index, injected at construction
        "fnTypeAliases":     .immutableIndex,
        // ── a lexical existence set: nothing clears it, the scope gives it back
        "casePayloadLocals": .lexicallyScoped(
            "enum-case payload bindings (`case let .x(a)` / `case .x(let a)`), which the collector's own "
            + "guards consult alongside `boundLocals`. SEPARATE from it because a payload binding's scope "
            + "is the one case body — folding them into the function-wide set drops the genuine property "
            + "read after the block (swift-syntax `IfConfigDiagnostic.asDiagnostic`), and scoping "
            + "`boundLocals` instead un-shadows the Driver's post-walk guard. Both measured; see "
            + "`EnumPayloadBindingProcessTests`."),
        // ── R362's remaining half: the same shape, one question over
        "literalLocals": .lexicallyScoped(
            "EVERY local binding name, written at the same three sites as `boundLocals` and differing "
            + "from it in exactly one respect: it is saved and restored with each shadow scope. It exists "
            + "because the shadow guard consults six TYPED indexes and a literal-typed local (`let h = "
            + "42`) is in none of them, so a bare read of that name fell through to the module-scope "
            + "global and charged its initializer — measured on swift-nio, where it made a `deny Net` "
            + "gate FAIL `EchoHandler.channelActive` over a network effect the function does not "
            + "perform. Nothing clears it; the scope gives it back, which is the whole point: "
            + "`isBoundLocal` was built, measured and REJECTED for this guard because `boundLocals` is "
            + "function-wide and monotone, so it silences the genuine trailing read after an inner block "
            + "(`if c { let h = 1 }; return h` goes ABSENT). Both directions are pinned by "
            + "`testTheShadowGuardKnowsTupleElemAndAScopedLiteralLocalButNotFunctionWideBoundLocals`, "
            + "and neither is safe to assert alone."),
        // ── SOUNDNESS R847: the same lexical existence claim, written by EVERY binder (via `shadowName`)
        "binderShadow": .lexicallyScoped(
            "every name a binder has rebound in the current scope — `let`/`var`, `if`/`guard`/`while let`, "
            + "`for`, `catch` (and its implicit `error`), closure parameters — saved and restored exactly as "
            + "`literalLocals` is. Read ONLY to decide whether a bare name may be a chained DEPENDENCY's "
            + "declaration: nio-http2's `while let next = it.next() { … next.count … }` read `next` as a "
            + "global and joined `swift-nio#next`, a method leaf, charging `Env` to array iteration. Not "
            + "consulted by the LOCAL global-read guard, deliberately: that changes which local units a "
            + "bare read reaches, a separate claim with its own measurement."),
        // ── the locator-move PRE-PASS: kept, and kept for the OPPOSITE reason to the two hedges above
        "movedNames": .deliberatelyKept(
            "the flow-insensitive move set behind locator provenance, computed over the WHOLE body "
            + "BEFORE any call is collected. Every other row here asks what a rebind does to a fact; "
            + "this map IS the record that a rebind happened, so clearing it on one would delete the "
            + "evidence that suppresses the claim and leave a stale host/command literal standing — a "
            + "FABRICATION, the mirror of the silence the other hedges guard. It is not per-binding at "
            + "all: a name in it is refused for the whole unit, deliberately, including at a use that "
            + "is lexically EARLIER than the move (the loop-carried rebind case)."),
        "typeAliasArms": .deliberatelyKept(
            "SOUNDNESS R429 — every underlying type a `typealias` NAME was declared over, not just the "
            + "last one written. It is keyed by a TYPE name, not by a binding, so a rebind is not a "
            + "question that arises: the map is built once by DeclCollector, unioned across files by the "
            + "Driver, and read at exactly one site (the typed member-call edge) to emit one edge per "
            + "arm. Clearing or overwriting it is what the row was FILED against — `typeAliases` is a "
            + "plain map merged last-writer-wins, so a `#if`/`#else` alias pair kept only the arm "
            + "written last and the other arm's effects were dropped, making a scoped `deny Fs` depend "
            + "on where `#else` sat. This map exists precisely so that collapse cannot happen."),
        "callsOnName": .deliberatelyKept(
            "SOUNDNESS R419 — the third member of the locator-move pre-pass: the member CALL spellings "
            + "made on each name. Same body-wide, flow-insensitive discipline as `movedNames` and "
            + "`propWrites` beside it, and kept for the same reason — it IS the record that a mutation "
            + "happened, so clearing it on a rebind would delete the evidence and leave the binder's "
            + "ORIGINAL literal standing as the published destination, which is precisely the "
            + "fabrication R419 records: `var u = URL(fileURLWithPath: \"/bin\"); u.appendPathComponent(s)` "
            + "published `cmds: [\"/bin\"]` and `allow Exec /bin` certified `/bin/<caller>`. It is read "
            + "against a PER-BINDER-KIND allowlist, not a global one: for a `Process` (a CLASS) no call "
            + "can move the name at all, and the consumer passes `inertCalls: nil` to say so."),
        "propWrites": .deliberatelyKept(
            "the companion of `movedNames` — the property spellings written on each name, judged at the "
            + "point of use against a per-binder-kind inert allowlist. Same argument for keeping it: it "
            + "records that `req.url` (or `p.launchPath`) was assigned, and dropping that on a rebind "
            + "would re-admit exactly the locator the write moved. Body-wide by construction, and never "
            + "consulted to resolve a name to a binding — only to REFUSE a literal claim about one."),
        "execLocatorWrites": .deliberatelyKept(
            "the program a `Process` LOCAL was told to execute (`p.launchPath = \"/bin/sh\"`), carried to "
            + "the launching verb, which takes no argument and so has no other source for it. Kept — and "
            + "THE ARGUMENT FOR KEEPING IT WAS WRONG IN ITS PREMISE. It read: a rebind of the handle is "
            + "already recorded in `movedNames` and `recordProcessRun` consults it, so clearing this map "
            + "would lose the literal while the refusal stands. True of a REBIND, false of a shadow "
            + "BINDER — nothing assigns to the outer name, so the move pre-pass has nothing to record, "
            + "and `let p = make(); if true { let p = Process(); p.launchPath = \"/bin/x\" }; p.launch()` "
            + "reported a program that handle never ran (measured; `allow Exec /bin/x` certified it). The "
            + "CONCLUSION survives — clearing the value while the refusal stands is the wrong direction — "
            + "but the shadow needed a gate of its own: `multiplyBoundNames`, consulted at the READ. "
            + "RENAMED from `execLocatorOfLocal` and no longer a flat `Set` of literals: each write now "
            + "carries the chain of statement lists enclosing it, so a LATER write can kill an earlier one "
            + "it dominates (see `ExecLocatorOverwriteProcessTests` — two straight-line writes to one "
            + "handle reported BOTH programs, though only the second can run). That is a kill WITHIN one "
            + "binding and is orthogonal to this file's question: it says nothing about what a REBIND of "
            + "the name does, which is still `movedNames`/`multiplyBoundNames`' job, and the kill is "
            + "gated on statement-list ancestry precisely so it can never reach across a binder."),
        "execLocatorInvisible": .deliberatelyKept(
            "the half that keeps the Exec gate closed: a `launchPath`/`executableURL` write whose value "
            + "could NOT be read statically. Clearing it on a rebind would let a benign visible literal "
            + "certify an `allow Exec` for a function that also spawns a runtime program — the AS-EFF-008 "
            + "masking evasion, and the precise way this mechanism could have made the gate quieter. It "
            + "is monotone by construction: an entry is only ever ADDED, and never for a name."),
        "multiplyBoundNames": .deliberatelyKept(
            "names with more than ONE binder site in this unit, the function's own parameters counted as "
            + "binders. Computed in the locator PRE-PASS, so — like `movedNames` — it is not a fact about "
            + "a binding but the record that the NAME is ambiguous across the body, and clearing it on a "
            + "rebind would delete the refusal it exists to raise. It is the SHADOW half of what "
            + "`movedNames` does for reassignment: `let p = make(); if true { let p = Process(); "
            + "p.launchPath = \"/bin/x\" }; p.launch()` moves nothing, so the move set is empty and the "
            + "second binder's literal stood under the outer name. Refusing costs precision on a name "
            + "reused by two disjoint bindings (both surfaces are dropped, which reads as an incomplete "
            + "surface — the closed direction) and that is the trade the fabrication is worth."),
        // ── known defective, measured and filed rather than patched
        "boundLocals": .knownDefect(
            "written by only 2 of the ~7 binder forms. The ENUM-CASE payload forms are now covered by "
            + "`casePayloadLocals` above (0 gains / 15 report changes over 13 packages, every one traced "
            + "to a fabrication); a CATCH binder, a CLOSURE parameter and a FUNCTION parameter still "
            + "register no shadow, so a bare read of one edges to the enclosing type's same-named "
            + "property or to a same-named global. Writing it in `shadowName` for ALL of them was "
            + "measured at 305 report changes and reverted; what the payload round then established is "
            + "that the vanishing entries in that arm were fabricated `invisible` disclosures being "
            + "withdrawn, and that the residual risk is scope, not the claim. See the work queue."),
        "catchBindings": .knownDefect(
            "same mechanism in the stringification arm: function-wide, and its shadow guard is a "
            + "`!boundLocals.contains` PROXY that stops working the moment `boundLocals` is written by "
            + "every binder. Entangled with the row above and filed with it."),
        // ── program-wide indexes injected at construction
        "moduleConstStrings": .immutableIndex, "fields": .immutableIndex,
        "fieldArrayElem": .immutableIndex, "fieldArrayElemNested": .immutableIndex,
        "fieldDictValue": .immutableIndex,
        "opaqueFields": .immutableIndex, "localTypesAllR1938": .immutableIndex,
        "existentialFieldsR1473": .immutableIndex,   // SOUNDNESS R1473 — keyed by TYPE, then field name
        "fieldBoundSpecR1677": .immutableIndex, "paramExtraProtosR1677": .immutableIndex, "genericBoundExtrasR1677": .immutableIndex,   // SOUNDNESS R1677 — keyed by TYPE/field and by PARAMETER/generic NAME; the hook re-checks `isBoundLocal`/`binderShadow` at the read
        "protocolSupersR1490": .immutableIndex,      // SOUNDNESS R1490 residual (3) — keyed by PROTOCOL name
        "declaredTypesAllR1938": .immutableIndex,
        // SOUNDNESS R1938 (lane LS) — `localTypes`/`declaredTypes` are now computed VIEWS of the two indexes above. The unit's
        // platform names and the extension-only ones are TYPE names injected at construction; the per-name views are a cache of
        // the indexes; the context is scope bookkeeping (set and restored around one syntax node), never a binding.
        "lsNamesR1938": .immutableIndex, "lsKeepLocalR1938": .immutableIndex, "lsViewsR1938": .notPerBinding, "lsCtxRawR1938": .notPerBinding, "l2R1938": .immutableIndex, "lsAnyR1938": .immutableIndex, "lsTreeRootR1938": .immutableIndex, "l3R1938": .immutableIndex, "t4L3RawR1938": .notPerBinding, "t4L3ClosureParamsR1938": .notPerBinding, "enclosingMembers": .immutableIndex,
        "localFreeFns": .immutableIndex, "localProtocols": .immutableIndex,
        // SOUNDNESS R563 — keyed by a GENERIC PARAMETER name and by `"<Proto>.<member>"`, both supplied
        // by the Driver from the DECLARATION indexes (`FnInfo.genericBounds`, `typeGenericBoundsAll`,
        // `FnInfo.metatypeParams`, `DeclCollector.protocolFnTypedMembers`). A generic parameter is not a
        // binding a rebind can invalidate — but a LOCAL may shadow its spelling in expression position,
        // and that is handled by CHECK ORDER rather than by clearing: `typeReceiverProto` answers nil
        // whenever `vars` already knows the spelling, so a shadowing local falls through to the ordinary
        // receiver paths. Same discipline as `globalTypes` two rows down.
        "protoBoundParams": .immutableIndex, "protoFnTypedMembers": .immutableIndex,
        // VEIN B — program-wide or per-unit indexes injected at construction, keyed by a type, a protocol or a
        // parameter name; a rebind is answered by `vars`/`binderShadow` at the one reader of each.
        "compositionParams": .immutableIndex, "protoReqFieldTypes": .immutableIndex, "protoReqProps": .immutableIndex,
        "genericCallableFields": .immutableIndex, "classSupertypes": .immutableIndex,
        "supertypesAll": .immutableIndex, "objcRootSupers": .immutableIndex,   // R1485
        "nestedTypePairs": .immutableIndex, "memberTypeAliases": .immutableIndex,   // R915
        "paramNamesR851": .immutableIndex, "variadicParamsR915": .immutableIndex,
        // SOUNDNESS R584 — the CLASS twin of the row above: the same key space (a generic-parameter name,
        // or a metatype PARAMETER's name standing for one), the same Driver-supplied declaration indexes,
        // so the same reasoning holds for the same reason. Its two readers both refuse a spelling that is
        // already a binding — `rootOfUnaliased` consults it only AFTER `vars`, the implicit-self field
        // walk and `globalTypes` have all missed, and `typeReceiverType` carries the `vars` guard
        // explicitly. A rebind has nothing to say about it: `let P = Holder()` just means the earlier arms
        // answer first, which is Swift's own lookup order, pinned by
        // `ClassTypeReceiverDispatchProcessTests.testALocalBindingShadowsTheTypeParameterSpelling`.
        "typeBoundParams": .immutableIndex,
        // R73 — module-scope GLOBAL name -> concrete type (and its array-element sibling), injected at
        // construction from the Driver's module-sliced merge (`globalTypesByModule`). Keyed by the
        // GLOBAL's own declaration name, not by any binding local to the walked function, and `rootOf`/
        // `elementTypeOf` only ever consult it AFTER `vars`/`fields` have both already missed — so a local
        // binding that shadows a global's bare name is resolved by that CHECK ORDER, exactly the same way
        // an implicit-self field shadow already is, never by clearing this table. A rebind has nothing to
        // say about it, same as `fields` immediately above.
        "globalTypes": .immutableIndex, "globalArrayElem": .immutableIndex,
        // SOUNDNESS R990–R996 — the dictionary twin of `globalArrayElem` (a GLOBAL name, read after a
        // local binding is excluded), the container-alias table (keyed by an ALIAS name), the declared
        // return facts (keyed by a FUNCTION leaf / `Owner.leaf`) and each PARAMETER's written type (keyed by
        // the signature, read only while the name is bound nowhere else in the body —
        // `multiplyBoundNames`). All computed before the walk; a rebind has nothing to say about any.
        "globalDictValue": .immutableIndex, "containerAliases": .immutableIndex,
        "returnFacts": .immutableIndex, "paramDeclTypesR996": .immutableIndex,
        // SOUNDNESS R999 — keyed by a callee's `simpleQual`, consulted only after the callee NAME has been
        // shown not to be a local binding (`implicitArgumentType`).
        "implicitParams": .immutableIndex, "implicitMemberUnits": .immutableIndex,
        "memberUnitKeys": .immutableIndex, "genericReturnArgs": .immutableIndex,   // R1032 / R1044
        "platformExtLeaves": .immutableIndex,   // R1071 — member names, not binding names
        "iterableLocalTypes": .immutableIndex,                                     // R1048
        "collWitnessR1526": .immutableIndex,   // R1526 — keyed by local TYPE names, built once by the Driver
        "autoclosureParams": .deliberatelyKept(
            "R1009: read only together with `fnTyped`, and only where `isBoundLocal`/`binderShadow` say no binder "
            + "has claimed the name — a rebind falls back to the general callback arm"),
        "localGenerics": .immutableIndex,                                          // R1044 residual
        "lgBindings": .deliberatelyKept(
            "R1044 residual: built flow-insensitively by a prescan that DROPS any name bound twice or by a closure/"
            + "pattern binder, and read only where `multiplyBoundNames` says the name has one binder in the unit"),
        "annotatedLocalsR1523": .deliberatelyKept(
            "R1523: `lgBindings`' own prescan (a name bound twice or by a closure/pattern binder is DROPPED), kept for the "
            + "written annotation only, and read only where `multiplyBoundNames` says the name has one binder in the unit"),
        "untypedCopiesR1706": .deliberatelyKept(
            "R1706: `lgBindings`' own prescan (a name bound twice or by a closure/pattern binder is DROPPED), kept for the "
            + "initializer of an UNTYPED copy (`var j = i`) alone; a copy has its source's static type for the binding's whole life, and "
            + "the source is read by the same one-binding rules as an annotated local"),
        "elementCopiesR1706": .deliberatelyKept("R1706: `for var it in a` binders, collected by the same prescan beside `untypedCopiesR1706`; read only where `multiplyBoundNames` says the name has one binder in the unit, and only when `a` is a one-binding array-typed parameter or annotated local"),
        "binderCountsR1706": .deliberatelyKept("R1706: `LocatorMoveScanner.binderCounts`, computed before the walk beside `multiplyBoundNames`; read only to tell the one shadow copy of a parameter (`var i = i`) from a second binder"),
        "paramsR1706": .immutableIndex,   // R1706 — the unit's parameter names, set before the walk
        "localPlatformGenerics": .deliberatelyKept(
            "R905: built flow-insensitively by a prescan that DROPS any name bound twice, by a closure parameter, "
            + "or by a non-`let` binder, so no rebind can leave a stale entry behind"),
        // SOUNDNESS R905 — Type -> field -> written generic arguments (the `fieldArrayElem` twin); R974 (c) —
        // this function's OWN generic parameter names, a signature fact.
        "fieldTypeArgs": .immutableIndex, "genericParamNamesFn": .immutableIndex,
        // ⟨0.33.1⟩ the SIBLING of `localFreeFns`, injected at construction the same way: bare free-fn
        // names shadowed only by a `#if`-gated declaration (no unconditional one exists). A rebind has
        // nothing to say about it — it is computed scan-wide/per-module in the Driver, not per-binding.
        "conditionallyShadowedFreeFns": .immutableIndex,
        // ⟨0.33.1⟩ the TYPE analogue of the row directly above, same reasoning: bare type names shadowed
        // only by a `#if`-gated declaration, scan-wide/per-Driver, never per-binding.
        "conditionallyShadowedTypes": .immutableIndex,
        "mixedArmNamesR1714": .immutableIndex,   // R1714 — scan-wide, TYPE names; no binding keys it

        "returns": .immutableIndex, "enumCaseValueType": .immutableIndex,
        // SOUNDNESS R585 — the METATYPE twins of `returns`, `enumCaseValueType`, `globalTypes`/
        // `globalArrayElem` and `fields`/`fieldArrayElem`. Same disposition as each twin, for the twin's
        // reason: every one is computed scan-wide in the Driver and keyed by a FUNCTION LEAF, a CASE
        // name, a GLOBAL name or a TYPE+MEMBER pair — none of them by a binding this collector creates,
        // so a rebind has nothing to say about any of them. The binding-keyed half of R585 is
        // `metatypeBinders`/`metatypeArrayElem` above, and the read path (`metatypeBinder`) consults
        // these ONLY after `vars` and the binding map have both missed — so a local shadowing a global
        // or an implicit-self field is decided by that CHECK ORDER, exactly as it already is for
        // `globalTypes`.
        "metatypeReturns": .immutableIndex, "metatypeEnumCaseValueType": .immutableIndex,
        "globalMetatypes": .immutableIndex, "globalMetatypeArrayElem": .immutableIndex,
        "fieldMetatypes": .immutableIndex, "fieldMetatypeArrayElem": .immutableIndex,
        "dynamicMemberTypes": .immutableIndex, "propertyWrapperTypes": .immutableIndex,
        "wrappedProps": .immutableIndex, "wrappedPropsQ": .immutableIndex, "projectedValueTypes": .immutableIndex, "typeAliases": .immutableIndex,
        "opaqueSeqBuilders": .immutableIndex, "seqBuilderConcrete": .immutableIndex,
        "closureFields": .immutableIndex,
        // R96 — the REASSIGNABLE (`var`) subset of the row above, keyed by TYPE + property name and
        // built once in the Driver from every file's declarations. A local binding never reaches it:
        // the sole reader is `closurePropertyInvocation`, asked about an already-resolved receiver
        // type, and each caller gates on `isBoundLocal`/`rootOf` before it gets there.
        "mutableClosureFields": .immutableIndex,
        // MODULE names — this file's imports, and the modules the project itself defines. Keyed by a
        // MODULE, never by a binding: a local `let Foundation = …` does not make the qualifier a value,
        // and `isModuleQualifier` asks `vars`/`fields`/`localTypes` about exactly that at the use site
        // rather than mutating these.
        "importedModules": .immutableIndex, "projectModules": .immutableIndex,
        // The CANDOR_DEPS/--workspace chain (`depShadows`) — keyed by MODULE name (`pkg#leaf`), injected
        // once at construction exactly like the two rows above, and consulted the same way: a rebind of a
        // local name has nothing to say about which packages this SCAN chained.
        "deps": .immutableIndex,
        // ── outputs, accumulators and scope bookkeeping
        "enclosingType": .notPerBinding, "selfElementType": .notPerBinding,
        "calls": .notPerBinding, "directEffects": .notPerBinding, "unresolved": .notPerBinding,
        "why": .notPerBinding, "hosts": .notPerBinding, "cmds": .notPerBinding,
        "paths": .notPerBinding, "tables": .notPerBinding, "incompleteSurfaces": .notPerBinding,
        // R429 — a WRITE-ONCE output flag: this function made a call through a `#if`-duplicated alias
        // one of whose arms the engine could not read. It sits beside `incompleteSurfaces` because it
        // becomes exactly that, one stage later — the Driver expands it into real effect names once
        // `inferred` exists, since the effects arrive by propagation and are not known at collection
        // time. Keyed by nothing: it is a property of the FUNCTION, never consulted to resolve a name,
        // and a rebind cannot make an unreadable arm readable. Set, never cleared — the fail-closed
        // direction, and the only one that is safe for a flag whose meaning is "something here was
        // not read".
        "unreadableAliasArm": .notPerBinding,
        // SPEC §2 `fs` — a flat per-FUNCTION accumulator of read/write kinds, exactly like the
        // literal surfaces beside it. Not keyed by a binding name, so a shadow scope must neither
        // save nor clear it: a `let` rebinding a name says nothing about which disk verbs the
        // function called.
        "fsKinds": .notPerBinding,
        // Same shape as fsKinds: a flat per-FUNCTION accumulator (effect → directions), not keyed by a
        // binding name. A rebind says nothing about which sensor verbs the function called.
        "privacyKinds": .notPerBinding,
        // The deferred capture-ambiguity pair. Both are FUNCTION-scoped accumulators like `directEffects`
        // — nothing about them is keyed by a binding name, so a rebind is not their concern. What IS
        // their concern is that `resolveAmbiguousCapture` runs once after the whole body is walked, and
        // that is the collector's contract with Driver, not this file's.
        "ambiguousCapture": .notPerBinding,
        "determinateCapture": .notPerBinding,
        // CONSTANT PROVENANCE rung 3. Keyed by a BINDING name, so a rebind must drop it — `let p = home
        // + "/Desktop"` in one function must not charge a later `func f(_ p: String)`'s parameter the
        // Desktop key. Unscoped like `vars`: the collector walks one function at a time and `shadowName`
        // fires on every binder, so a stale entry cannot outlive its scope.
        "homeAnchoredLocals": .clearedOnRebind(scoped: false),
        "existentialLocalsR1473": .clearedOnRebind(scoped: false),   // SOUNDNESS R1473
        "existentialArrayLocalsR1490": .clearedOnRebind(scoped: false),   // SOUNDNESS R1490 (f)
        "codingContainerLocalsR1490": .clearedOnRebind(scoped: false),   // SOUNDNESS R1490 residual (1)
        "arrayTupleLocalsR1498": .clearedOnRebind(scoped: false),        // SOUNDNESS R1498 residual (for-in over `[(A, B)]`)
        "existentialClosureParamsR1490": .notPerBinding,   // SOUNDNESS R1490 (f) — keyed by closure node, like monoClosureParams
        // Path VALUES and a per-call flag — not keyed by any binding name.
        "resolvedHomePaths": .notPerBinding,
        "lastResolvedHomePath": .notPerBinding,
        "protoDispatches": .notPerBinding, "protoPropReads": .notPerBinding,
        "stringifyDispatches": .notPerBinding,
        "stdReqReads": .notPerBinding,   // SOUNDNESS R1473
        "stringifyExistentialR1473": .notPerBinding,   // SOUNDNESS R1473
        // R1415 — output: the one dependency-member candidate map (and its overload-precise keys)
        "externalMembers": .notPerBinding, "externalMemberPrecise": .notPerBinding,
        "globalReads": .notPerBinding, "depGlobalReads": .notPerBinding, "globalReadsUnshadowedR1514": .notPerBinding,
        // R1472 — output: the bare names the closure-parameter skip withheld, and the unit's dropped member calls
        "r1472Withheld": .notPerBinding, "r1472DroppedMembers": .notPerBinding, "floorSitesR2047": .notPerBinding, "subscriptSitesR2043": .notPerBinding, "muteVbR2047": .notPerBinding,
        // R853 — scope bookkeeping: `binderShadow` before a statement's conditions, keyed by the statement
        "binderSnapshots": .notPerBinding, "caseSnapshots": .notPerBinding,
        // VEIN B — scope and walk bookkeeping keyed by syntax node, or a flag read around one call.
        "elseTypeSnapshots": .notPerBinding, "reqFloor": .notPerBinding, "elemGuessRecv": .notPerBinding,
        "platformHopExprsR1499": .notPerBinding,   // R1499 — keyed by syntax node, as `elemGuessRecv`
        // SOUNDNESS R1498 — the tuple-typed FIELD and RETURN facts, keyed by type / fn leaf, and a lazy name set over them.
        "tupleFactsR1498": .immutableIndex, "tupleFieldNamesR1498": .immutableIndex,
        "r915NestedDotted": .notPerBinding,
        // R1073 — output flag: the unit dropped a member call (read once by the Driver after the walk)
        "droppedMember": .notPerBinding,
        // R1455 probe — the unit's qual/loc labels for the measurement-only partition probe (no behaviour)
        "r1455Qual": .notPerBinding, "r1455Loc": .notPerBinding,
        // R1480 — scratch for one implicit-member lookup: the recorded types of the operand's arithmetic run, reset per ask
        "r1480RunTypes": .notPerBinding, "r1480LegacyAsk": .notPerBinding,
        "elementWalkedGuess": .notPerBinding, "forElemGuess": .notPerBinding,
        // R853 — payload names bound by an enclosing `if`/`guard` whose `else` this is: scope bookkeeping
        "caseElseOut": .lexicallyScoped("the payload names an `if case`/`guard case` bound, inside that statement's `else`, where they are out of scope; saved and restored with the block"),
        // R844/R846 — output: each external member candidate with the module(s) the source spelled
        "externalCandidateModules": .notPerBinding, "externalCandidateOpen": .notPerBinding,
        "propertyEdges": .notPerBinding, "callbackInvoked": .notPerBinding, "usedDepAliases": .notPerBinding,
        // R1879 / Q1 floor — OUTPUT sets (the κ names a unit answered; the dependency modules whose declaration a platform name may bind): they only ADD `invisible`, never suppress a charge.
        "kappaFloorHits": .notPerBinding, "platformBinderModules": .notPerBinding,
        // `localFuncs` is a DECLARATION set, not a binding fact: a nested `func` name suppresses the
        // same-named module-level free fn for the whole unit. Its leak direction is SUPPRESSION (a
        // loss), not fabrication, and it is unmeasured — recorded here so it is not mistaken for swept.
        "localFuncs": .notPerBinding,
        // R33's escape gate reads SYNTAX, not names: `bodyRootID` is the identity of the unit BODY node,
        // the stop condition for `constructionEscapes`' ancestor walk. Set once at init from the FnInfo
        // this collector was handed, never written again, so a rebind cannot reach it — and its failure
        // direction if it were ever wrong is a walk that climbs OUT of the unit and reads an enclosing
        // declaration's `return` as this construction's escape, i.e. a silent under-report.
        "bodyRootID": .notPerBinding,
        // Likewise a fact about the unit's own DECLARATION — whether its body IS a stored property's or
        // a global's initializer expression, in which case nothing built there is released there. Set
        // once at init; no binding name reaches it.
        "bodyIsStoredInitializer": .notPerBinding,
        "handledBinders": .notPerBinding, "typeScopes": .notPerBinding,
        "shadowScopes": .notPerBinding, "monoClosureParams": .notPerBinding,
        // SOUNDNESS R1455 T4 — `monoClosureParams`'s twin: closure-node keyed, consumed once by that closure's own visit.
        "depFactoryClosureParamsR1455": .notPerBinding,
        // R98 — a set of SYNTAX IDs, not names: which `if/guard case` conditions deferred their binder
        // clear to `visitPost` because the initializer mentions the bound name. Entered and removed by
        // the same node's visit/visitPost pair, so no binding name reaches it and a rebind cannot.
        "deferredPatternClears": .notPerBinding,
        // R534 — the SAVE SIDE of `vars`' nested-func scoping, keyed by FunctionDecl SyntaxIdentifier
        // with the shadowed names underneath. Not itself a per-binding fact a rebind invalidates: it is
        // the *previous* fact, parked for the duration of one nested signature and handed back by that
        // node's own `visitPost` — written and drained by the same visit/visitPost pair, exactly as
        // `deferredPatternClears` and `shadowScopes` are, so no rebind can reach it. (`vars` itself stays
        // `.clearedOnRebind(scoped: false)` above: this adds ONE scope, a nested func's parameter list,
        // and does not make `vars` block-scoped in general.)
        "nestedFuncSavedVars": .notPerBinding,
        // VEIN A(i). `ai` is the Driver's type-identity scope (immutable). `bodyAliases` is keyed by a
        // `typealias` NAME — a type spelling, not a value binding: no `let`/`var` can rebind it, and it is
        // filled once by `prescanBodyAliases` before the walk. `aliasScopeOwners` is derived from `ai` once.
        "ai": .notPerBinding,
        "bodyAliases": .notPerBinding,
        "propertyReadEdges": .notPerBinding,   // R1105 — `Type.member` keys, like `propertyEdges`
        "aiResolving": .notPerBinding,         // R1101 — a recursion guard over TYPE spellings
        "r1105Rule": .notPerBinding,           // R1105 — reach-probe label of the last classification
        "aliasScopeOwners": .notPerBinding,
        // SOUNDNESS R1492 — the unit's enclosing-path owners (derived from `ai` once, like `aliasScopeOwners`) and the
        // flag that scopes ONE `.init` context question; neither is keyed by a binding name.
        "r1492OwnerPaths": .notPerBinding, "r1492InitAsk": .notPerBinding,
        // SOUNDNESS R951. The two maps keyed by a BINDING name feed only `comparisonWitnesses`, which ADDS
        // witness edges; a stale entry after a rebind can only over-charge (a witness of the old type's
        // arguments), never silence, so they are kept rather than cleared — the hedge direction.
        "localTypeArgs": .deliberatelyKept("R951: a stale entry adds a witness edge, never removes one"),
        "paramTypeArgsR951": .deliberatelyKept("R951: a shadowed parameter's type arguments can only over-charge"),
        "paramIndexR951": .deliberatelyKept("R951: a shadowed generic parameter name can only add a caller-side witness"),
        "paramTypesR951": .deliberatelyKept("R951: a shadowed parameter type can only add a caller-side witness edge"),
        "genericBoundsR951": .immutableIndex,
        "opWitnessTypes": .immutableIndex,
        "fieldContainersR1176": .immutableIndex,
        "optionalContainerFieldsR1463": .immutableIndex, "enumPayloadsR1272": .immutableIndex, "classNamesR1175": .immutableIndex, "classSubtypesR1175": .immutableIndex, "closureSigsT4": .immutableIndex,
        "localInitContainersR1176": .deliberatelyKept("R1176: localTypeArgs's twin for an initializer; a stale entry adds a witness edge, never removes one"),
        "genericWitnessReqs": .notPerBinding,
    ]

    // ── the DERIVATION ──────────────────────────────────────────────────────────────────────────────

    private static let collectorPath = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/candor-swift/CallCollector.swift")

    private func parsedCollector() throws -> ClassDeclSyntax {
        let src = try String(contentsOf: Self.collectorPath, encoding: .utf8)
        let tree = Parser.parse(source: src)
        final class Finder: SyntaxVisitor {
            var found: ClassDeclSyntax?
            override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
                if node.name.text == "CallCollector" { found = node }
                return .visitChildren
            }
        }
        let f = Finder(viewMode: .sourceAccurate)
        f.walk(tree)
        return try XCTUnwrap(f.found, "no `class CallCollector` in \(Self.collectorPath.path)")
    }

    /// Instance stored properties, from the parse tree. `static` is excluded (a constant table, not
    /// per-instance state) and so is anything with an accessor block (a computed property stores
    /// nothing).
    private func storedProperties(_ cls: ClassDeclSyntax) -> [String] {
        var out: [String] = []
        for m in cls.memberBlock.members {
            guard let v = m.decl.as(VariableDeclSyntax.self) else { continue }
            if v.modifiers.contains(where: { $0.name.text == "static" || $0.name.text == "class" }) { continue }
            for b in v.bindings {
                guard let name = b.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
                guard b.accessorBlock == nil else { continue }
                out.append(name)
            }
        }
        return out
    }

    /// The identifier TOKENS inside a named method's body — trivia (so comments) excluded, which is
    /// what stops a justification written in a comment from satisfying an assertion about the code.
    private func identifiers(inMethod name: String, of cls: ClassDeclSyntax) throws -> Set<String> {
        for m in cls.memberBlock.members {
            guard let f = m.decl.as(FunctionDeclSyntax.self), f.name.text == name, let body = f.body else { continue }
            var out: Set<String> = []
            for tok in body.tokens(viewMode: .sourceAccurate) where tok.tokenKind.isIdentifierToken {
                out.insert(tok.text)
            }
            return out
        }
        XCTFail("no method `\(name)` on CallCollector")
        return []
    }

    // ── the assertions ──────────────────────────────────────────────────────────────────────────────

    /// THE ONE THAT MAKES THE OBLIGATION DERIVED. A new name-keyed map cannot be added without a
    /// decision being written down about what a rebind does to it, and a deleted one cannot leave a
    /// stale claim behind.
    func testEveryStoredPropertyOfTheCollectorIsClassified() throws {
        let props = storedProperties(try parsedCollector())
        XCTAssertGreaterThan(props.count, 40,
                             "the parse found \(props.count) stored properties — that is too few to be "
                             + "the real class, so the DERIVATION is broken and every row below is vacuous")
        let classified = Set(Self.disposition.keys)
        let found = Set(props)
        XCTAssertEqual(found.subtracting(classified), [],
                       "a stored property of CallCollector is not classified in `disposition`. If it is "
                       + "keyed by a BINDING name, deciding what a rebind does to it is the whole of "
                       + "this file's job — seven defects have come from that decision being skipped.")
        XCTAssertEqual(classified.subtracting(found), [],
                       "`disposition` classifies a property that no longer exists — a stale entry hides "
                       + "the absence of a real one")
    }

    /// A CLASSIFICATION IS NOT A CLEAR. Saying a map is cleared on rebind and not writing the clear is
    /// exactly the failure mode this file exists to catch, one indirection along.
    func testEveryMapClassifiedAsClearedIsActuallyCleared() throws {
        let cls = try parsedCollector()
        let shadow = try identifiers(inMethod: "shadowName", of: cls)
        let typeOnly = try identifiers(inMethod: "clearBindingTypeOnly", of: cls)
        // the derivation's own control: these must be the real bodies, or the rows below pass vacuously
        XCTAssertTrue(shadow.contains("monoNames") && typeOnly.contains("vars"),
                      "the two clear paths were not found as expected — the extraction is broken")
        for (name, d) in Self.disposition {
            guard case .clearedOnRebind = d else { continue }
            XCTAssertTrue(shadow.contains(name) || typeOnly.contains(name),
                          "`\(name)` is classified as cleared on rebind but neither `shadowName` nor "
                          + "`clearBindingTypeOnly` mentions it")
        }
    }

    /// …AND A SCOPE IS SAVE **AND** RESTORE. `opaqueElem` shipped with the clear and without the save,
    /// and an inner block's monomorphized `let` then suppressed the CHA on the erased binding it
    /// shadowed for the rest of the function — a silent under-report produced by half a discipline.
    func testEveryMapClassifiedAsScopedIsBothSavedAndRestored() throws {
        let cls = try parsedCollector()
        let enter = try identifiers(inMethod: "enterShadowScope", of: cls)
        let leave = try identifiers(inMethod: "leaveShadowScope", of: cls)
        XCTAssertTrue(enter.contains("monoNames") && leave.contains("monoNames"),
                      "the two scope paths were not found as expected — the extraction is broken")
        for (name, d) in Self.disposition {
            switch d {
            case .clearedOnRebind(let scoped): if !scoped { continue }
            case .lexicallyScoped: break
            default: continue
            }
            XCTAssertTrue(enter.contains(name), "`\(name)` is classified as scoped but `enterShadowScope` does not save it")
            XCTAssertTrue(leave.contains(name), "`\(name)` is classified as scoped but `leaveShadowScope` does not restore it")
        }
    }

    /// A KEPT MAP MUST CARRY ITS REASON, and a defective one its measurement. An empty string is a
    /// classification nobody thought about, which is the state this file is trying to make impossible.
    func testEveryJudgementCarriesItsArgument() {
        for (name, d) in Self.disposition {
            switch d {
            case .deliberatelyKept(let why):
                XCTAssertGreaterThan(why.count, 40, "`\(name)` is kept with no argument for keeping it")
            case .knownDefect(let why):
                XCTAssertGreaterThan(why.count, 40, "`\(name)` is filed as defective with no description")
            case .lexicallyScoped(let why):
                XCTAssertGreaterThan(why.count, 40, "`\(name)` is scoped with no argument for the scope")
            default: continue
            }
        }
    }
}

private extension TokenKind {
    var isIdentifierToken: Bool { if case .identifier = self { return true }; return false }
}
