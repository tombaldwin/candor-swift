# Changelog

All notable changes to candor-swift are recorded here. Format loosely follows
[Keep a Changelog](https://keepachangelog.com/); candor is pre-1.0 and the version tracks the spec:
X.Y is the spec rung, and a **patch (X.Y.Z) adds no rung but can and routinely does change gate verdicts**
— read every ⚠ entry before bumping a pin. Behavioural changes are (always in the soundness-increasing direction — see the §4 trust contract).
A **⚠** heading marks a report- or verdict-affecting change: it changes report bytes or gate
verdicts, so an engine upgrade across it is baseline-invalidating (regenerate any saved baseline
with the new build — the AS-EFF-005 guard refuses a cross-build baseline by design).

## Unreleased

## [0.44.3] — 2026-12-01

- Version alignment with the 0.44.3 family patch (candor-rust's disclosure-only hedge lanes). No behaviour change in candor-swift.


## [0.44.2] — 2026-11-30

- **⚠ SOUNDNESS R2094: the floor hedge (R2047) no longer depends on hash order. A unit with two floor sites of one leaf was disclosed in some runs and silent in others.**
  The floor arm deduped on the reason alone, and a unit's sites are visited in `Set` order, which is seeded per process. Two sites of one leaf share a
  reason but ask different targets (a literal receiver's member can be any same-named member; an implicit member in a case pattern only a static one),
  so whichever came first decided whether the other was asked. The same binary on the same tree gave `[]` in some runs and `Unknown` in others (GRDB's
  `SQLExpression.identifyingRowIDs` gained `dispatch:<untyped>.databaseValue` in 3 of 10 runs on 0.44.1). Now each (reason, target set) is asked, and
  the sites are visited in a total order. Additive: it only adds disclosure, never removes any.
- **Typer lane T1b (SPEC §2.3 ⟨0.45⟩ DRAFT): the Swift libIndexStore reader, the resolution oracle, and four T1a fixes. No
  report change: the scan never calls the typer (ci/self-gate.sh now pins that), and its output is byte-identical.**
  - `typer-read` is a Swift libIndexStore reader (dlopen of the operator's toolchain copy) whose output is byte-identical to
    the umbrella's Python reader (`tools/typer/reader_equal.py`); `typer-oracle` measures the three-valued, multi-unit
    oracle over a store: positive `#if` arm activity under the plan's configuration, configuration dependence (rule 2),
    the outermost-expression quarantine around each compiler error (rule 5), model-edge tags and the removal licence;
    `typer-usrmap` lists the USR→wire-key map's misses and collisions; `typer-tier0` types a flat directory or one file.
  - **The unsafeFlags allowlist no longer admits `-I`/`-F` (invariant fix).** A tree `.swiftinterface` under such a path
    carries its own `swift-module-flags` line; with `-plugin-path` there and a macro DECLARED in the interface, the
    frontend loaded a library from that directory (measured: a seed library's constructor ran on 7c6031cb; it does not
    run now). Imports that needed the path now fail loudly at the site.
  - SOUNDNESS R2093: the `typer-*` subcommands are matched exactly (a scan of a directory named `typer-…` scans).
  - SOUNDNESS R2085 (refinement): an unread package reachable only through a trait-conditioned edge no read package
    enables no longer makes traits unknowable (`CANDOR_TYPER_R2085_REFINE_OFF=1` restores T1a's rule).
  - SOUNDNESS R2099: that reachability prunes only on TRAIT conditions; SwiftPM keeps (pins, unifies traits across) a
    `.when(platforms:)`-false edge, so an unread package behind one still refuses the trait-declaring packages.
  - SOUNDNESS R2100: an oracle key that is not a syntax call site reads `notIndexed`, never `compiledNoReference`, so a
    dead join (a column or path mismatch) can no longer license a removal.
  - SOUNDNESS R2091: an environment-gated manifest is evaluated both ways; every probe that changes the plan is disclosed.
  - Nits from the T1a review: git runs under the scanned tree as a forbidden root, a lock identity must be a plain path
    component, and a frontend job has a memory ceiling (`CANDOR_TYPER_JOB_MEMORY_MB`, default 6 GiB).
  - `CANDOR_UNIT_KEY_PROBE` (a trace, off by default) prints every unit's wire key and location for `typer-usrmap`.

- **Typer lane T1a (SPEC §2.3 ⟨0.45⟩ DRAFT S-A/S-F/S-G): the zero-execution SwiftPM planner, as experimental `typer-manifest`,
  `typer-plan` and `typer-index` subcommands. No report change: the scan and its output are byte-identical.**
  `Package.swift` is read as DATA by an evaluator with S-G's four properties (no observation primitive, termination by
  construction, output confinement, refuse rather than approximate); versions come only from `Package.resolved` and
  checkouts whose revision (read from git metadata as files) equals the pin, else `untyped:dependency-mismatched`;
  dependency sources are fetched anonymously over https at the pin (no hooks, credentials, ssh, `ext::`, LFS or
  submodules). Each module is type-checked and indexed through the toolchain's DRIVER (`-driver-print-jobs`), every job
  verified to load nothing outside the toolchain/SDK, one index unit per file, with an import-path self-check against
  SDK shadowing. `tools/typer/` holds the planner differential (an instrument for ephemeral runners: `dump-package` and
  `swift build` run only there) and `.github/workflows/typer-planner-diff.yml` runs it.

## [0.44.1] — 2026-11-28

- ⚠ **SOUNDNESS R2031–R2036, R2038, R2039, R2043–R2045, R2047 (the floor lane): executed silences the index-store differential
  exposed are now charged or disclosed.** One resolution: a subscript access whose labels no own subscript admits edges the
  nearest supertype subscript that does (R2034, R2043: `a["x"]` on a subclass declaring only `subscript(dynamicMember:)`). One
  site hedge (R2047): a member call, property read, key-path component or case-pattern implicit member that no edge of its unit
  answered, whose name an effectful unit of this package bears, reads `Unknown {dispatch:<untyped>.<m>}` (or `dispatch:<R>.<m>`
  for a member declared on a nested `Outer.R`), decided after the graph on a concrete effect (R2031 literal receivers, R2032 key
  paths over existentials, R2033 `case let .a(p)`, R2035 `extension Outer.Nested` payloads, R2036 `typealias`'d tuples, R2038
  `[T]()`, R2039 `extension Optional`'s `self`, R2044 `Bundle.main.nx.m`, R2045 `case .v(.m)`, and R2037's `self.delegate.m()`
  over `P!`). Platform-named members are excluded (R1931's rule). NOT in this change: typing a `T!` field (R2037/R2046) was
  withdrawn after two merge-review rounds (module collisions); R2046's `self.h.run()` self-binding stays as 0.44.0 read it, and
  Fable's e1/e1x/e3 fixtures pin 0.44.0's reading as that lane's acceptance cells. Pool cost (39 entries, chained): 241 rows newly `Unknown` of 102,140 analysed units (0.24%), 2 rows newly charged a concrete effect (R2043), no row removed and no `Unknown` lost.
  Matrix: `Tests/Fixtures/FloorR2047`, `FloorSiteHedgeR2047ProcessTests`.

- SOUNDNESS R2065: a scan no longer executes anything from the scanned tree. `--target` over a package with a
  `Package@swift-*.swift`, and the Xcode resolver (both `--target` and the whole-repo module-identity pass) over a local
  package whose manifest builds its products in code, used to run `swift package dump-package`, which compiles and runs the
  manifest. The `--target` platform read now takes the union of every candidate manifest's declared platforms, read as
  data; an overlay that narrows the platform set no longer prunes what the base still declares. The programmatic-manifest
  case now refuses (exit 2 on `--target`, a disclosed skipped target on a whole-repo scan) until the zero-execution manifest
  reader exists. Separately, `--workspace` invoked by bare name through PATH ran a file named `candor-swift` from the
  current directory; the engine now spawns itself by its loader-reported absolute path.
- New weekly (and dispatchable) `index-diff` workflow: builds this engine, then runs the umbrella's
  `bin/swift-index-diff.py --selftest` and its pinned 17-package pool differential. The differential compares the callee the
  compiler's index store binds at each call site with this engine's call graph and rows. It reports disagreements, `dispatch:`
  hedges the store resolves or contradicts, and unhedged first-hop effect losses as an artifact. It is a report, not a gate:
  only a failing selftest turns it red. It needs the umbrella's `main` to carry the tool.

## [0.44.0] — 2026-11-28

- **Declares spec ⟨0.44⟩** (SPEC §4 `dispatchesOn` clarification; no behaviour change for it). Docs and the floor pin name 0.44.

### ⚠ A bare type name resolves through the supertypes Swift walks (SOUNDNESS R1938 type-identity lane L4; R1948, R1972, R1984)

A bare type name inside a type is looked up the way Swift looks it up: the enclosing type's own member types and member aliases, then its
supertypes' (nearest first), then the next enclosing type out. LS and L2 refused every name a supertype might contribute and kept the
package-wide simple key. Where the same module also declared that simple name at top level, the key bound the top-level type (executed,
`TypeIdentity/fx26`, on v0.43.0 and main): an inherited `Base.Cfg` read ABSENT over a write, and its mirror charged the top-level type's
loud member to code that runs the nested pure one. A member alias a superclass, a protocol extension or the enclosing type declares
(`typealias Res = LoudRes`) lost the same way, both directions. Where no top-level twin existed the key landed on the one nested type of
that leaf by accident (fx7 `Sub2.inh_shared` read the union of `Base2.Knob` and an unrelated `Other.Knob`; now `Base2.Knob` alone).
A platform superclass the generated tables know no longer refuses (`class Sp12: NSObject`: bare `Data` is Foundation's, R1948). A
DEPENDENCY superclass whose readable sources nest the name makes it the dependency's type. Where its sources are not located and the
target names a dependency nobody can read, the member call is hedged `dispatch:<untyped>.<m>` beside main's binding.
Also in this lane:
- a receiver typed by a nested type's full path climbs the supertypes keyed by path. A protocol-extension member reached through
  `Tbl.Body` was dropped (fx26 `Tbl26.e_local`, ABSENT), and this is what made L3 withdraw the declaration-site innermost binding;
- that binding is applied again: a field spelled `N` inside a type that nests or inherits `N` is that type (R1984, fx22 `O22.o_nested`);
- a constructor of a scan class with no initializer of its own edges the initializer it inherits (R1972). `final class TopI: LoudB {}`
  with `TopI()` read pure over an executed write, top-level or nested. The climb is additive, and it picks the inherited initializer
  by the call's argument LABELS (`Sub(name:)` runs `init(name:)`, never a same-arity `init(path:)`).
  When the labels do not pick exactly one (a trailing closure, unlabeled parameters of different types) and the ancestor has
  several, the construction is hedged `dispatch:<Super>.init` and edges none of them, never a union of loud and pure inits. A subclass
  with any initializer of its own is not climbed (its convenience-only case is a pre-existing silence);
- a case payload bound from a pattern matched against `self` (`switch self { case .custom(var s): … }`) takes the enclosing enum's own
  case. The package-wide case-name index drops a name two enums share, which left swift-certificates' `CertificateStore.Backing.append`
  silent under the wrong-type edge this lane removes from its callers;
- the declaration-site binding rewrites only the PATH key where the owner's simple name names several types. A shared key took one
  declaration's answer for all of them: swift-crypto's `ASN1.SubjectPublicKeyInfo` retyped CryptoExtras' own field, and swift-nio's two
  `NewSequence`s retyped each other.
- a property read on a dependency's type with no chained report (`self.headers.debugDescription`, `headers: HTTPFields`) names the
  module in `invisible`, as a method call on the same receiver does. Standalone it named nothing, and vapor's `Response.description`
  was disclosed only through the wrong-type edge this lane removes. Disclosure only.
- the external-supertype hedge on a PATH-typed receiver names only a supertype that could supply the member: not a scan type, and not a
  platform protocol that does not require it (`dispatch:ExpressibleByStringLiteral.==` on Yams' nested `Tag.Name` named a member the
  protocol does not declare).
The "unique leaf" fallback is no longer reached by the bare spellings L2/L4 decide. It stays the last resort for a dotted head's lookup:
retiring it there dropped `Summary.maxNodeSize` inside swift-collections' generic `Rope` with no hedge. Kill switch
`CANDOR_TYPE_ID_L4_OFF` (also off under `CANDOR_TYPE_ID_L2_OFF`).

### ⚠ A declared value's call is routed by its declaration in every use file (SOUNDNESS R1981, type-identity lane B3)

Lane L3 evaluated a call on a field, global, declared return or callee-typed closure parameter in the DECLARING file only when the use
file imported nothing the declaring file did not; otherwise the use file's own imports re-resolved the value's type. A use file that
imports a dependency declaring a same-named twin routed the member to the twin (executed, `TypeIdentity/fx23` `UB23.field_kit`: a pure
`DepA.Kit23.tap23` charged `Fs` chained through `DepB#Kit23.tap23` on v0.43.0 and main), and one importing an own module with a twin
dropped the call (`UC23.field_lib`: ABSENT chained over an executed write). The call is now always evaluated in the declaring file. The
use site contributes only the modules that can supply an EXTENSION member of the receiver's type: the use target's import closure
(module-wide plus `@_exported`; the use file's own imports under `MemberImportVisibility`), minus own modules and minus any module that
declares a top-level type of the receiver's name (readable sources, a chained report's published types, κ's dependency roots), keeping
a module the use file imports and adding one whose sources or chained report show the extension member. Under that overlay R1066 names
the extending module beside the declaring one, and obligation 1's owner module is the declaring file's. Attack fixture
`TypeIdentity/fx24` (44 executed cells: field, global, factory return, local, parameter field and T4 closure parameter from use files
importing a twin dependency, an own twin module, a twin plus an extending third package, both modules, and a declaration in another
own module). Kill switch `CANDOR_TYPE_ID_B3_OFF` (L3's import-subset rule; also off under `CANDOR_TYPE_ID_L3_OFF`).
A twin module whose readable sources extend the IDENTITY's type with the called member, through one of the identity's modules
(`extension DepA.Lib25 { func extWipe25 }` beside DepB's own `Lib25`), is kept for that member (Fable's `TypeIdentity/fx25`
`UB25.ext_twin`: `Fs` chained again, where the twin exclusion read a true-reason `Unknown`); its own same-named members stay out.

### ⚠ A field, global, declared return or callee-typed closure parameter reads the type its DECLARATION names (SOUNDNESS R1938 lane L3, R1927, R1928)

Lane L2 decided a type spelling in the unit that wrote it. A field, a global, a declared return and a closure parameter typed from its
callee's signature are spelled in a declaration elsewhere, and every unit reaching the value read it package-wide by simple name:
`var f: Lib` in a file that imports Guess and not the sibling target Core bound Core's `Lib` (executed, `TypeIdentity/fx4`: the G-/F-
rows ABSENT on v0.43.0 and main; the mirror — a loud scan `Kit` beside a pure dependency `Kit` — charged `Fs` to code that runs the pure
one). Each such spelling is now decided ONCE, in its own declaration's scope, by L2's rule, and the binder carries the answer:
- a scan name the declaration's scope cannot see reads as the dependency's type; `Guess.Teller()` beside the scan's own `Teller` is
  Guess's (R1927; R1896's leaf-name refusal no longer applies to it); `let g = Guess.Lib()` and `let g = Outer.Vault()` are typed;
- a use unit in another file of the module that imports nothing the declaring file does not (B3: legal in Swift 5, R1928) resolves the
  receiver's module in the DECLARING file — join key, `invisible`, C12 evidence — instead of dropping the call;
- an extension head `extension Lib: Wiper {}` that names a dependency type makes its conformer the dependency's: the protocol's dispatch
  joins `<pkg>#Lib.<member>` chained and is disclosed `dispatch:Wiper.<member>` where nothing answers, instead of reaching the scan's
  same-named type;
- a closure parameter typed from a callee declared in this scan with a dependency type is typed (the annotated twin's binding), with the
  callee's scope and file;
- a field `M.N()` with M a dependency nobody can read is `Unknown {dispatch:<untyped>.<m>}` + `invisible:[M]` (`identity:foreign`).
The R1066/R1104 `invisible` arms now consult the identity for a receiver L2/L3 read as a dependency type. Fixture `TypeIdentity/fx22`
(executed, 16 cells, mirrors beside every B1-direction cell). Kill switch `CANDOR_TYPE_ID_L3_OFF` (restores main on every cell); probe
lines `IDL3F`/`IDL3G`/`IDL3R`/`IDL3I` (R1950 at the declaration, measured only)/`IDL3C`/`IDL3D`/`IDL3W`.

### ⚠ The report no longer depends on the process's hash seed (SOUNDNESS R1943)

Two runs of one binary over one tree could differ: swift-collections' `BigString` read its Index comparison witnesses as
`BigString.Index.<`/`==` on one run and `BigString._Chunk.Index.<`/`==` on the next, and `UniqueSet.init(RigidSet)` gained or
lost `RigidSet.underestimatedCount`. Two sites, both iteration-order dependent. The R1526 index-witness lookup took its owner
paths from `byOwnerMember.first { hasPrefix("<t>.") }` (an arbitrary dictionary entry, and one that also matched an extension
spelled `<t>._Chunk`); it now uses the paths of the units whose enclosing type is `t`. The R1490 witness-question dedup key now
includes the protocol, so the first overload to ask no longer decides whether the conformance guard answers. The report is
byte-identical across runs (three whole-pool runs, 39 entries, chained and unchained, plus sidecars); `BigString` now always
edges its own `Index`.

### ⚠ A type name a unit's own scope cannot resolve to the scan's same-named type is read as the dependency's (SOUNDNESS R1938 lane L2, R1947, R1950)

Lane LS's per-unit rule now covers every name the scan declares, not only platform names. A bare `Lib` that a sibling target the
file does not import declares, or a `Vault` the scan declares only nested in an unrelated type, names the DEPENDENCY's type in that
unit: the binding went to the scan's type instead (executed, fixtures `TypeIdentity/fx4`, `fx16`: 26+ WRITES cells ABSENT on v0.43.0
and main, and the mirror — a loud scan `Kit` beside a pure dependency `Kit` — charged `Fs` to code that runs the pure one). For the
spellings whose scope is the unit (local annotation, local constructor, inline constructor head, `as!`, and a receiver bound by one
of those) the name now reads as in the same package with the invisible declaration renamed: `invisible` + obligation 1's
`dispatchesOn` key standalone, the dependency's body chained. A unit `N.m` of the scan is reached only where its own file reads `N`
the same way (an extension of the dependency type in the scan keeps its edge). Also:
- `M.N` with `M` an imported module the scan does not own (`Guess.Lib`, `Foundation.Data`) is M's type even where the scan declares
  or nests an `N` (SOUNDNESS R1947: `Foundation.Data(…).write(to:)` inside a type nesting `Data` read ABSENT over a write; the mirror
  charged the nested type's loud member);
- a module-level `typealias A = N` read from its own file the same way carries that reading to every use of `A`;
- SOUNDNESS R1950: bare `N` inside a type that nests `N` is the INNERMOST nested type (when a module the file can see declares it),
  not the package-wide simple key (fx16: a nested loud `Store16` beside a pure top-level one read ABSENT; the reverse read `Fs`).
- **the `identity:foreign` evidence arm** (DESIGN §3): where such a name is declared by no readable module the file imports and the
  file's target names a dependency nobody can read, the member call is `Unknown {dispatch:<untyped>.<m>}` — before, `invisible`
  alone, which no `deny E Unknown` gate sees.
Only SOURCE spellings decide: a name in member position (`A.N.m`) is not a bare spelling, a call the engine re-walks from a CONTEXTUAL
type (`.init(…)`, `.make(…)` typed `A.N`) carries no context, an own-module qualifier is never "as if undeclared", and an alias of a
platform type keeps main's reading (fixtures `fx19`, `fx20`: the scan's nested init and its extension init on `Swift.Result` stay edged).
Fields, globals, returns and closure parameters keep their binding (L3); their callers can gain the `invisible` of a callee body the
rule now reads correctly (a global's own `Lib()` initializer). Kill switch `CANDOR_TYPE_ID_L2_OFF`; probe lines `IDL2`/`IDL2R`/`IDL2C`
under `CANDOR_TYPE_ID_SHADOW_PROBE`.

### ⚠ A platform name a scan type shadows is read as the platform's where Swift cannot see that type (SOUNDNESS R1938, lane LS)

The engine keys types by SIMPLE name, package-wide, so a scan type named like a platform or κ type — `Node.Data` nested in a target no
file imports, a top-level `struct Data` in a sibling target the file does not import, swift-syntax's `Node.Data`, vapor's
`ValidatorResults.URL`, openapi-generator's `Constants.File` — captured EVERY bare spelling of that name in the package: the binding
went to the union of the scan's same-named types, and every `declaredTypes.contains(name)` κ fence suppressed the curated
classification. Executed: `Data("x".utf8).write(to:)` WRITES, the row was ABSENT, `deny Fs` and `deny Fs Unknown` exited 0, on
v0.43.0 and main (fixtures `TypeIdentity/fx6`, `fx9`, `fx9r`, `fx12`).

Now, for each unit, the names Swift's own scope cannot resolve to a scan type (no type nested in the enclosing path or a supertype,
no member alias, generic parameter or body-local declaration of that name, no top-level declaration or alias in the unit's module or
in an own module its file can see) are read "as if undeclared" — exactly as in the same package with those declarations renamed —
for the spellings whose scope IS the unit: a local annotation, a local constructor, an inline constructor head, `N.init`/`N.m`,
`as! N`, and a receiver bound by one of those. Both layers move together: the collector's `localTypes`/`declaredTypes` are views
without that name while such a node is collected, and the Driver keeps the constructor call off the scan type's `init`. Fields,
globals, returns and closure parameters keep their binding (their spelling's scope is a declaration elsewhere; fx12 pins the
platform-name F-B3r analogue in both directions). Refused, keeping main's reading: a file with no manifest target, an enclosing type
the scan does not declare (unless a platform nominal whose nested types the generated table lists), a supertype the scan does not
declare, and κ package names (`File`, `Storage`, …) without one of the package's modules visible. An own path spelled with its
module (`extension Own.Outer { struct Data }`, `class Sub: Own.Base`) counts as the unqualified path in every refusal check, IN
ADDITION to its recorded spelling, even when some other target names a type like the module (Swift's shadowing is per file; adding
a spelling can only add a refusal). A RESOLUTION, non-additive (it
removes the edges to the shadowing type), behind `CANDOR_TYPE_ID_SHADOW_OFF`; `CANDOR_TYPE_ID_SHADOW_PROBE` traces the moved sites.

### The type-identity attack matrix, an identity probe and module identity — NO behaviour change (SOUNDNESS R1938, lanes L0 + L1)

First two stages of the type-identity design (`swift-type-identity-design/DESIGN.md` §7): the fixtures and instruments the later lanes
(the platform-name shadow, a use-unit resolver, declaration-scoped binders) are built and judged against. **No report byte changes**: the
final tier compares reports with the probe on and off, and against the previous `main`, over the 39-entry pool.

- **L0 — `Tests/Fixtures/TypeIdentity/`**: the matrix as real SwiftPM packages (fx3–fx8 and the R1931 / R1896 fixtures, plus new fx9
  S1×S12 / S12 / the LS refusal cells, fx10 the L4 rows, fx11 the S7e variants), each with a `Run*` executable that calls every cell
  and an `exec-ground-truth.txt` produced by `tools/identity-exec.sh` (executed under swiftc, not argued). Process tests assert every
  cell standalone, chained (live join proven by a count that differs between arms) and with the dependency's sources unreadable, as
  two columns: `main` (today's reading) and `target` (the design's), the latter behind per-lane flags a later lane flips. A calibration
  suite proves the target column is not vacuous. `g_own_nested_c`'s member was renamed so the pure control is pinned by its sidecar edge.
- **Identity probe (`CANDOR_IDENT_PROBE`, stderr, off by default)** and the census analysers `tools/ident_census.py`,
  `tools/kappa_shadow.py`, `tools/ident_modules.py`, run by `tools/identity-census.sh`; seeded on the fixtures at the design's numbers.
- **L1 — `ModuleIdentityIndex`** (CandorCore): `moduleOf(file)` from the manifest or Xcode target, `visibleModules`,
  `targetVisibleModules`, the module-wide `@_exported` closure and the manifest's `MemberImportVisibility` setting. Used ONLY by the
  probe, which reports per file where the manifest answer and `swiftModuleOf` disagree and where no manifest answer exists.

### ⚠ The own-leaf C12 residue is hedged where a same-named member has effects (SOUNDNESS R1931)

A C12 drop the hedge did not reach whose leaf only THIS package declares (a closure parameter, a `$0`, a pattern binder, a local
bound from a call, a generic-typed parameter, a global the engine cannot type) now reads `Unknown {dispatch:<untyped>.<m>}` when
some same-named member this scan has a body for carries an effect, decided after the call graph (R1071's fixpoint), so a leaf
whose every declaration is pure costs nothing. Additive, no switch. (A first draft also typed globals initialised by a
member-call chain; it was withdrawn: typing a global by a simple type name binds the wrong type where the global's module sees a
dependency's type of that name.)

### ⚠ An unannotated field initialised by a path-qualified constructor is typed; an untyped field head is hedged (SOUNDNESS R1896)

`public var unknownFields = SwiftProtobuf.UnknownStorage()` and `var n = Outer.Inner()` recorded no type: the constructor arm read only a
bare callee, so every implicit-self `unknownFields.traverse(…)` (and `self.n.m()`) was R1455's dropped member call, with no edge and no
`Unknown`, and the C12 hedge cannot fire where only THIS package declares the member. The field is now typed when the path names a type
THIS scan declares (a nested type by its full path, or a type of one of its own modules by `Module.Type()`), or is a two-segment
`Module.Type()` of an imported module the scan can READ and whose sources declare a public TYPE of that name, no scan type
or alias sharing the name, read only in a file that imports the module (elsewhere the field stays untyped, as on main); an enum case (`Dep.Kind.Node(1)`), a static factory
(`Dep.NS.Make()`) and a three-segment dependency path keep their C12 hedge (typing one would have replaced the hedge with a receiver
that binds nothing). Chained, the dependency's body charges; standalone, the typed call is disclosed `invisible` as any typed
dependency receiver is. A drop whose receiver chain starts at a stored field of the enclosing type that nothing typed (`var x: T!`, an
initializer the engine cannot read) is hedged `Unknown {dispatch:<untyped>.<m>}` when this package declares a member of that name.
Kill switch `CANDOR_R1896_OFF` restores the untyped field (the hedge on an untyped field head is additive and has none).

### ⚠ `$n` projected-value receivers: typed through the wrapper, or hedged (SOUNDNESS R1904, R1905)

`$n.m()`, `T.$n.m()`, `self.$n.m()` and `x.$n.m()` call whatever the wrapper's `projectedValue` is, not a member of the declaring
type. A wrapper of this scan whose `projectedValue` is declared `P` now makes the call a typed call on `P` (a scan type's body
charges; a dependency's charges when chained and is disclosed `invisible` standalone, as for any typed dependency receiver). The bare
`$n` C12 `Unknown` is replaced ONLY where the typed call lands, a type this scan declares; for a dependency or platform type, and above
all one the scan only EXTENDS (the §2 join reads neither the scan's extension bodies nor the platform table), the hedge stays beside
the typed call. Before, `T.$n.m()` and `x.$n.m()` keyed a member the declaring type does not have and read silent, and a bare `$n.m()` over such a
wrapper was only the C12 `Unknown` (removed only for a type this scan declares). A wrapper the scan cannot read, a
`projectedValue` with no usable declared type (generic, `Self`, none), and any other `T.$n`/`x.$n` now get the C12 site hedge.
R1905: `@TaskLocal` is looked up by the declaring type's FULL path (`wrappedPropsQ`), never its simple name; a local or parameter
wrapper that shadows a module `@TaskLocal`, a module-qualified spelling, and a `$n` inherited from a dependency class are no longer
read as the TaskLocal, so their C12 hedge is back (R1895 had dropped it). Kill switch `CANDOR_R1904_OFF` restores main's routing of the
typed resolution and the qualified hedge ONLY: it does not restore main exactly (the R1905 full-path/shadow lookup is not gated, so
a local or parameter wrapper, a dependency-inherited `$n` and a module-qualified spelling keep their hedge, and a genuine platform
`TaskLocal` whose simple name collided with another type, `Own` against `Q.Own`, no longer carries main's false hedge).

### Stdlib table generator: `->` is not a closing bracket (SOUNDNESS R1903)

`tools/gen-stdlib-conformances.py`'s `split_top` read the `>` of `->` as a closing bracket, so a platform member with a
closure parameter followed by more parameters lost its later labels in `STDLIB_MEMBER_LABELS`. Five entries change
(`assertIsolated`, `assumeIsolated`, `preconditionIsolated`, `enumerator`, `withCancellationHandler`). A call spelled with
the platform's complete label set now binds the platform member, so the C12 `dispatch:<untyped>.<leaf>` token drops on it;
the dependency-receiver disclosures (`untyped cross-package receiver`, `invisible`) are unchanged.

### Platform member table: `TaskLocal.withValue` (SOUNDNESS R1895)

`$taskLocal.withValue(…)` is a call of the platform's own `TaskLocal`, so the C12 hedge no longer discloses it as
`Unknown {dispatch:<untyped>.withValue}` when a chained package publishes a `withValue`. The members of a type a platform
property wrapper's `projectedValue` returns are now read from the SDK interfaces by `tools/gen-stdlib-conformances.py`
(`STDLIB_PROJECTED_VALUE_MEMBER_LABELS`, by brace depth) and bind only a receiver shown to be a `@TaskLocal` this scan
declares (`$n` inside, or `T.$n` for, a type that declares `@TaskLocal … n`). The name-keyed `STDLIB_MEMBER_LABELS` is
unchanged, so a dependency's own `withValue` on an untyped receiver is still disclosed. Removes a disclosure only.


- **⚠ An explicit member call whose receiver no rule types is disclosed where a dependency could be what it reaches (curated-routing stage S3, the C12 hedge; SOUNDNESS R1455 residue, R1875).** `makeNodes().first!.touch(p)`, `for n in makeNodes().reversed() { n.touch(p) }`, `switch makeKind() { case .node(let n): n.touch(p) }`, `withNode { n in n.touch(p) }`, a variadic or array-literal element, an `.enumerated()` element: the call was dropped with no edge and no `Unknown`, so `deny Fs` and `deny Fs Unknown` both passed over an executed write (chained the enum-payload spelling was ABSENT outright). It now reads `Unknown {dispatch:<untyped>.<m>}` when a chained package publishes a body under that member name, or an uncovered dependency the file imports declares a visible member of that name in its readable sources, or it is a κ verb of a third-party κ root the file imports — and the platform declares no member of that name whose labels bind the call. Adds `Unknown` only (corpus: 11 rows chained of 126,581 analysed units, 95 unchained of 28,823; nothing lower). A leaf only this package declares, a leaf only the platform declares, and an unreadable dependency are not disclosed (the residue). `CANDOR_C12_OFF=1` restores the drop.
- One disclosure terminal (curated-routing stage S3, a refactor; no report byte moves). The six arms that each decided, at their own site, whether an unanswered call into a dependency is disclosed — R1866's untyped and typed halves (with the R836/R1066 standalone evidence beside the first) and the `invisible` ledger's free-call, protocol-spelling (R706), module-qualified, source-declared (R1066/R1071) and unreadable-dependency (R1104) arms — are now ONE decision (`terminalDecision` in `Driver.swift`): the call's stage-1 identity outcome goes in, a posture comes out, one function applies it. The posture and the token per cause are unchanged (`Unknown {dispatch:untyped cross-package receiver}`, `Unknown {dispatch:<T>.<m>}`, `invisible:[M]`). `CANDOR_S3_FOLD_OFF=1` runs the old arms where they stood, for the A/B; it is retired with the per-arm switches after one release.
- **⚠ κ's term on a receiver typed through `typeSurface.returns`, and a chained disclosure for an element of a dependency factory's result (curated-routing stage S2e; SOUNDNESS R1875).** (1) `let r = makeClient(); r.get(p)`, `makeClient().get(p)`, `HTTPClient.make().get(p)` and `[makeClient()].map { c in c.get(p) }` reach the same member as `r: HTTPClient; r.get(p)`, but chained they were answered by the producer's row alone: the receiver's type is known only after `returns` names it, and κ was never asked. κ's verb is now unioned there (SPEC §2 ⟨0.43⟩), so the chained answer is `Fs,Net` as the typed spelling's is, and a row that under-reports what κ knows no longer answers alone. It is keyed on IDENTITY: only a type the κ registry says IS the entity (the producing package's module, `kappaRelation == .same`); a different package's type that only shares the name (`Imposter#HTTPClient`) is not charged. An establishing verb is marked incomplete (no locator is captured on this route). Unchained nothing changes (the receiver is not typed there). (2) `let c = makeNodes().first!; c.touch(p)` (also `.last`, `[i]`, `.first(where:)`, `randomElement()`, bound or unbound) into a dependency read `[] invisible:[M]` unchained only because the factory call named the module, and ABSENT chained once the factory's (pure) row was read: the member call itself formed no identity. Chained it now discloses `Unknown {dispatch:untyped cross-package receiver}` where the member's leaf is one a chained package publishes or a local type declares; unchained it is unchanged. Both halves only ADD (a concrete effect, `Unknown`); the drop's own bookkeeping (R1073, R1472, the R1455 probe) is untouched, so no switch. Probe: `CANDOR_S2E_PROBE`. Fixtures: `ReturnsTypedKappaProcessTests`.
- **⚠ Receiver typing for three spellings that formed no identity (curated-routing stage S2c; SOUNDNESS R1872 unchained half, R1873, R1455 T4).** Each was silent unchained over a body that writes a file, and each now reads as its plain twin. (1) A generic parameter bounded by a type this scan does not declare: `func f<C: HTTPClient>(_ c: C) { c.get(p) }` ADDS κ's `Net` as `c: HTTPClient` has it, beside whatever the release answered for the generic call (on a file that also imports a blind module that is the `Unknown {dispatch:HTTPClient.<m>}` hedge, which still discloses an override that writes; chained, the row); a non-κ member (`c.tally(p)`) or a protocol bound (`<F: Fetching>`, as `any Fetching`) carries the R1866 typed `Unknown {dispatch:<Bound>.<m>}` unchained. (2) Function and method references: `let f = shellOut; f(…)` is answered as `shellOut(…)` (κ, the §2 join, the `invisible` ledger), `let g = r.get; g(p)` as `r.get(p)`, and a value-base method reference handed to a standard-library higher-order call on a collection (`[p].map(r.tally)`, `first(where:)`, `reduce`'s combiner) as the member call. A TYPE-base reference (`[p].map(HTTPClient.spawn)`) is a call only where the dependency's readable sources declare the member `static`/`class`; an unapplied instance method (`[c].map(HTTPClient.get)`) invokes nothing and forms nothing. A value position (`[p].contains(r.label)`) and a non-collection receiver's own `map` (`Box().map(r.label)`) form nothing. (3) The element parameter over an array literal of one dependency factory's results (`[makeClient()].map { c in c.tally(p) }`) carries the factory's provenance, as `let c = makeClient()` does: `Unknown {dispatch:untyped cross-package receiver}` unchained, the row through `typeSurface.returns` chained. Adds concrete effects, `Unknown` and `invisible`; removes nothing on the attack matrix or the chained corpus. Switches: `CANDOR_R1873_OFF`, `CANDOR_R1455T4E_OFF` (the R1872 charge is a union beside the release's call and has none). Fixtures: `ReceiverTypingS2cProcessTests` (one- and two-import layouts, type-base references with their static and instance twins).
- **⚠ A κ answer for a third-party entity is a floor, and now says so (curated-routing stage S3a; SOUNDNESS R1868(iii), R1879, SPEC §2 ⟨0.43⟩).** `invisible` only; nothing is removed and no gate moves (`invisible` arms no policy form, R133). Unchained, with no chained report covering the module: (1) a unit on which κ answered a THIRD-PARTY entity (`HTTPClient.get`, `shellOut(…)`, `File(path:)`, swift-log's `Logger`, in every spelling that already charged it) names the module the entity lives in, because κ's charge is a lower bound — an executed `Fs` beside κ's `Net` read `['Net']` and no ledger entry; (2) a FREE FUNCTION of a κ-dependency module (`hcFree(p)`, `AsyncHTTPClient.hcFree(p)`, and the `makeClient()` factory call) names the module — `blindModules` leaves κ modules out and R1866 covers members only; (3) an unchained, readable dependency free function whose labels bind a PLATFORM κ name (`connect(3, at: p, 0)`) names the declaring module, while κ's platform answer is kept. Platform entries never gain `invisible` (platform κ is an authority), a consumer-declared type shadows κ as before, and a chained report that covers the module is the answer, so chained scans are unchanged. The κ dependency modules a unit names also join `coverage.uncovered` (one import per file carrying the entry), so the stderr coverage line and the verdict's advisory `coverage` block now name `AsyncHTTPClient`/`NIO*` for an unchained consumer. No kill switch (additive); reach probe `CANDOR_Q1_PROBE`. Residual, unchanged: an UNREADABLE dependency declaring a platform κ name (`nr`) is not named.
- ⚠ κ free names, constructors and module-qualified κ names: the κ registry now decides which sources answer (curated-routing stage S1; SOUNDNESS R1867, R1870, R1871, R1876). A chained dependency that IS the package κ describes is UNIONED with κ (SPEC §2 ⟨0.43⟩): `shellOut(…)` keeps κ's `Exec` when the producer row under-reports it (R1867, was row-wins), `File(path:)` / `Files.File(path:)` read Files' `File.init` row (R1870, was curated-wins), `ShellOut.shellOut(…)` reads the row (R1871, was curated-wins), and a reference `let f = shellOut` unions κ with the row it joins. A module PROVEN to declare its own copy of a third-party κ name (a vendored `ShellKit.shellOut`, by its readable sources or its chained report) is a different entity: κ no longer fabricates `Exec` there; the call joins that module's row or is named by the `invisible` ledger (`CANDOR_R1871V_OFF=1` restores κ). "Proven" means a declaration the CALL reaches: a nominal type (never a `typealias` — a facade's `typealias File = Files.File` is Files' type), or a visible function whose argument labels (backticks removed) can bind the call; and never while the entity's own module is in scope through `@_exported import` unless its readable sources show it cannot be the callee. A dependency free function shadows a PLATFORM κ name only when its readable sources show a label set that can bind the call — POSIX `connect(fd, a, len)` is no longer shadowed by a dependency's `connect(host:)` (R1876); with unreadable sources the two are unioned (`CANDOR_R1876_OFF=1` restores the base-name shadow). Adds concrete effects; removes κ `Exec` from vendored-copy calls and a misattached dependency row from POSIX `connect`.
- κ registry (curated-routing stage S0, a refactor; no report byte moves): `KappaRegistry.swift` records, for every `kappaMember` root and `kappaFree` name, which entity it describes (the platform, or a named third-party package and its modules) and whether κ is an authority or a floor for it. `KAPPA_MODULES`, `KAPPA_DEPENDENCY_MODULES` and `KAPPA_DEPENDENCY_ROOTS` are now derived from it instead of hand-kept. `KappaRegistryTests` fails when a κ name is added without a classification, and pins a census of κ names that real dependencies declare in both error directions (row-wins, R1867; κ onto a different entity, R649). The stale R651 pointer in `Deps.swift` now names R1870.
- **⚠ A consumer's `extension <DependencyType>` no longer makes that type look local, and `super.<member>` into a dependency class is no longer silent unchained (curated-routing stage S2a/S2b; SOUNDNESS R1872 chained half, R1868 shape (d), R1874).** `pushType` puts every extended name into `localTypes`; two routes read that as "this type is ours". (1) `dispatchAbstraction` refused a generic bound found in `localTypes`, so `func f<C: HTTPClient>(_ c: C) { c.get(p) }` published no key and a chained consumer that also wrote `extension HTTPClient` read the call as pure (now `Fs`, as the same source without the extension always did). (2) The concrete-receiver arm dropped an extended supertype from its external-base list, so `final class MyClient: HTTPClient {}` lost the `Unknown {dispatch:HTTPClient.<m>}` hedge the same source carries without the extension (now restored, same token). Both now ask `declaredTypes`. (3) `super.<m>` with an external superclass and no project unit or chained row answering resolved to nothing: it now carries the κ verb of the base (`super.get` on an `HTTPClient` subclass reads `Net`, as a typed receiver does) and, for a κ-dependency module's type with its sources uncovered, the R1866 typed arm's `Unknown {dispatch:<Base>.<m>}`. A platform base (`super.init()` into `NSObject`) and a locally declared base are not disclosed. Adds concrete effects and `Unknown`; no charge or disclosure is removed. Fixtures: `ShadowDisciplineAndSuperProcessTests`.
- **⚠ What a dependency declares, as far as the consumer can see (curated-routing stage S2d; SOUNDNESS R1868 (a)(b)(c)(e), R1877, R1878).** The dependency's declaration record kept top-level names only, so five shapes of a call into a κ dependency, and a re-export, resolved to nothing. (e) A dependency `typealias` (`public typealias Client = HTTPClient`) now resolves like the consumer's own: the κ verb is charged, a chained row joins, a non-κ member hedges under the TARGET's name (`Unknown {dispatch:HTTPClient.tally}`); this REPLACES the alias-named hedge on a κ verb with κ's charge (kill switch `CANDOR_R1868E_OFF=1`; the only non-additive part). (a) A type nested in a dependency type (`HTTPClient.Inner`) is disclosed under its full path. (b) A member a κ dependency module adds by `public` extension to a type it does not declare (`extension String { slurp }`) is disclosed when its sources are readable. (c) With a κ dependency module's sources UNREADABLE, a non-root type, alias, protocol or generic bound that is not a platform/stdlib name now discloses `Unknown {dispatch:<T>.<m>}`; a generic parameter resolves to its bound, as the join's key already did. (R1877/R1878) The §2 join also asks the packages of modules a file's imports re-export (`@_exported import`, covered or not) and of modules a dependency's alias targets are spelled through, so a re-exported or aliased non-κ type's chained row is read. The collector now treats those modules as nameable too, so the κ free-name union route (R1870/R1871) reaches a κ entity through a re-export or an alias (`ShellOut` behind a wrapper, `Files.File` behind a facade), and a κ entity whose readable sources show no declaration the call's labels can bind is no longer unioned (a re-exporting wrapper's pure overload). A module-qualified facade spelling (`Facade.File(path:)`) is not resolved. A resolved alias keeps the §2 `invisible` attribution its spelling carried (the readable blind module that declares the alias is named, as the release named it), asks κ and the wire under the target's name (`Files#File.init`), and follows an alias spelled through another module's alias. κ identity now comes from the OWNING PACKAGE as well as the registry's module list, so an umbrella module that `@_exported import`s its implementation module (`ShellOut` over `ShellOutCore`, swift-nio's `NIO`) is the entity, not a vendored copy. **Non-additive, no switch of its own:** `kappaFreeRoute`'s `same` now also requires that the entity's readable sources do not rule the call out (`((wire declares the name) && sources do not exclude it) || sources bind it`); it can only withdraw a union back to the κ-only answer, and it flipped no matrix cell or corpus row. All additive except the alias replacement and that narrowing. Fixtures: `DependencyDeclarationsProcessTests`.
- CI: `ci.yml` also runs on pushes to `lane/**` branches, so a lane's branch is gated by CI before it is joined.

## [0.43.0] — 2026-11-19

- **Declares spec ⟨0.43⟩** (SPEC §2 union clause; candor-swift unions since R1865). Docs and the floor pin name 0.43.

- **Build: the join counter is a reference cell (no behaviour change).** Swift 6.1's `-warnings-as-errors` build rejected
  `if depApplyTick != before` after `sourceTypedWalk(…)` as an always-false, never-executed branch (a diagnostic false positive: a
  6.1 build prints the same R1865 walk joins as 6.4). The counter is now a small class instance so no toolchain can fold the read.

- **⚠ SPEC ⟨0.43⟩ (SOUNDNESS R1865): a chained row and a curated classifier entry that answer one call are unioned.**
  Before this change, a member call that the curated classifier names was charged only the classifier's verb. The
  chained dependency's row for the same member was never read, so the row's concrete effects, its `Unknown` and reason,
  and a §2.1-downgraded entry's `Unknown` were all dropped. Executed: the member writes a file, and `deny Fs` and
  `deny Fs Unknown` exited 0 when chained. 0.42.0 behaves the same. The fix covers every κ arm that charges a member call:
  - **the explicit receiver:** `r.get(p)` with `r: HTTPClient`, `let r: HTTPClient`, `HTTPClient().get(p)`, the inner
    call of `HTTPClient.get(r)(p)`, and `self.get(p)` inside `extension HTTPClient`;
  - **implicit self** inside the consumer's `extension HTTPClient` (`put(p)`);
  - **a conditional `typealias`** whose arm is the κ type.

  For each spelling, the member may be declared by the type, INHERITED from a dependency base class, or a
  PROTOCOL-EXTENSION default. The §2 key `<pkg>#<Type>.<member>` is asked beside the charge. When that key misses, the
  join walks the dependency type's supertypes exactly as the ordinary member join does, tier by tier, so the package the
  source spells answers first. Every entry the join reaches is added. If the spelled package answers and another chained
  package holds the same key, the R849 disclosure fires, as on the ordinary join. If the walk misses a member that some
  chained package publishes, it hedges `Unknown[dispatch:<Type>.<member>]`, exactly as it does for the non-κ twin (for
  example, another package adding `extension Fetching { func patch }`). Where no chained report names the type, or nothing
  publishes the member, a miss adds nothing. An unchained scan is unchanged, and a type this package declares still
  shadows the classifier.

  NOT covered:
  - the untyped and returned-value spellings (`let r = makeClient(); r.get(p)`): chained, they read the row through
    `typeSurface.returns`, and the classifier is not asked there, exactly as unchained;
  - an unqualified κ free name (`shellOut(to:)`): when chained, the dependency row replaces the curated charge, a
    separate defect.

  Kill switch `CANDOR_R1865_OFF`, reach probe `CANDOR_R1865_PROBE`. Conformance PART 110 (16 swift cells).
- **⚠ SOUNDNESS R1866: an untyped receiver into an unchained κ dependency module is disclosed.** With `import
  AsyncHTTPClient` (or a NIO module) and no report chained, `let r = makeClient(); r.get(p)` and `makeClient().get(p)`
  read pure: the coverage ledger counts κ modules as covered, so there was no `invisible`, and the classifier cannot key an
  untyped receiver. These calls now carry `Unknown[dispatch:untyped cross-package receiver]`, the token the chained scan
  already used. This is limited to the κ modules that are dependency packages (`NIO*`, `AsyncHTTPClient`). Kill switch
  `CANDOR_R1866_OFF`, reach probe `CANDOR_R1866_PROBE`. Conformance PART 110 (8 swift cells). A module the scanned package
  declares itself is excluded: inside swift-nio, `import NIOCore` is the package's own target. A unit test fails if
  `KAPPA_MODULES` gains a member that is neither in `KAPPA_DEPENDENCY_MODULES` nor a named OS framework.
  **The typed sibling is covered too.** Unchained, a TYPED call to a member the classifier does not model is now
  disclosed, when the receiver's type is declared by a κ dependency module the file imports and does not chain. That type
  may be one of the κ roots (`HTTPClient`, the NIO bootstraps, `Channel`, `ChannelHandlerContext`). It may also be any
  type the module's own readable sources declare publicly, re-exports followed: `HTTPClientRequest`, `ByteBuffer`, or
  the dependency's own `typealias Client = HTTPClient`. Examples are `r.tallyA(p)` with `r: HTTPClient`, `r.send(p)`
  with `r: HTTPClientRequest`, and implicit-self `tallyA(p)` inside `extension HTTPClient`. These were ABSENT over an
  executed write; they now carry `Unknown[dispatch:<Type>.<member>]`.

  No bare name is excluded inside such an extension, because a dependency may declare a member called `print` or `max`.
  The price is that a stdlib free function called bare there is disclosed too. A PURE member gets the same `Unknown`,
  because nothing unchained can tell it apart. κ verbs and chained scans are unchanged. Without readable dependency
  sources, only the κ roots are recognised.

  Not reached:
  - a subclass the consumer declares (`final class MyClient: HTTPClient`);
  - the dependency's typealias when the scan is chained, which the ordinary join also misses.

  `CANDOR_R1866M_OFF` switches off the module-keyed half for pricing.
- Corpus A/B over 39 entries, final binary.
  - **Chained** (resolved, entries chained to each other, 88,371 rows), against main and against published 0.42.0: ADDED 0,
    REMOVED 0, `inferred` CHANGED 0; buckets 1, 2, 3, 3u, 3i and 3k are all 0. R1865 joined 29 call sites, all in vapor
    through swift-log's `Logger`. Two vapor rows gained the joined entries' `dep:` reasons and no effect.
  - **Unchained** (88,412 rows), against main: `inferred` CHANGED 3, ADDED 0, REMOVED 0. R1866's typed arm reached 6 sites,
    all in vapor and all module-keyed. Three vapor rows newly carry `Unknown`, all over the pure allocation
    `ByteBufferAllocator().buffer(capacity:)` (`File.init` and two callers). That is 0.0034% of rows, an over-disclosure.
  - The remaining wide diffs are `calls`-only rows in swift-collections, which also differ between two runs of the same
    main binary.
- release tooling: `release.yml`'s job timeout 20 to 45 min and ci.yml's `test` job 20 to 30. Unit tests now take ~11 min, so
  the release job (the same steps plus a release build and upload) exceeded 20 on a healthy runner and was cancelled twice on
  the 0.42.0 cut, leaving the binary to be attached by hand. The "~3 min" comments are corrected to the measured figures.

## [0.42.0] — 2026-11-12

- **⚠ SPEC ⟨0.42⟩ a `#if` typealias beside a `#if` declaration of the same name is ONE arm set, resolved as the union
  (SOUNDNESS R1714, R1729).** `#if os(macOS) typealias Impl = EnvImpl #else struct Impl { … } #endif` recorded only the
  binding arm, so the union that already covered two typealias arms never ran and a call through `Impl` answered from the
  declaration alone: the aliased arm's effects were a silent under-report, in either written order (executed on macOS: the
  program set an environment variable and wrote no file; the report charged `Fs` only, so `deny Env` exited 0). A mixed
  set is now a conditional alias plus a conditional-only declaration (struct, enum, class or protocol) of the same
  scope-qualified path, never the bare name; a framework alias arm that no κ entry answers contributes what its lone
  spelling does (no effect, no disclosure). R1729, found beside it: a bare constructor `Impl()` over a conditional arm set
  took one arm's `init` (two plain typealias arms included), so the other arm's constructor effects were dropped; it now
  gets one edge per project arm. Kill switches `CANDOR_R1714_OFF`, `CANDOR_R1729_OFF`. Corpus A/B over 39 entries: ADDED 0,
  REMOVED 0, CHANGED 1 (one added call edge, effects unchanged). Conformance PART 89 b10cfglocal / b11cfglocalrev.

- **⚠ SPEC ⟨0.42⟩ result-moving switches are named in the report, and a gate under one refuses (SOUNDNESS R1634).** An
  environment variable that selects which logic ran (a kill switch for a closed defect, an opt-in mode: 177 in this engine)
  used to change report bytes and gate verdicts with nothing recording it. Now the report carries `"switches": [ "<NAME>", … ]`
  (names only, code-point sorted, OMITTED when empty, so a scan under no switch is byte-identical to before; `spec` is
  unchanged and such a report is not a conforming report of it). A `scan --policy`/baseline run that consulted a switch, and
  `gate --report` / `unverified` / `fix-gate` over a report carrying one, exit 2 with the §3.1 refusal document (`ok: false`,
  `refused: true`, no `violations`, `switches`, a `reason` naming them) whatever `--strict` says; a refused scan still writes its
  report. `fix` is not bound. A chained dependency report carrying `switches` gets one stderr advisory per package and the
  verdict gains `switchedDependencies` (ordered by package); the exit is untouched. Every environment read now goes through
  `CandorCore.Env` (switch / trace / operator reads plus the child environment), read where the logic is reached, never at
  process start, so `gate --report` in an environment holding a scan-time switch judges as it would without it. There is no
  list of names: `EnvLintTests` is a SwiftSyntax source gate (shown red on 22 seeded spellings) that fails on any environment
  read outside `Env.swift`. Conformance PART 109.

- **⚠ SPEC ⟨0.42⟩ co-path units: a name's overload disambiguator is part of its last segment (SOUNDNESS R1551,
  R1549, R1550, R1560).** This engine spells an overload `Box.act(Models.Inner.Rec)`, and the parameter list
  can carry `.` and `::`. Four readers split the whole name on those separators, so `Inner` became a path
  segment of a function that lives in `Box`.
  - **R1551 (silent).** The chained key derivation's leaf was `Rec)`. No bare-path key `Dep#Box.act` existed,
    so a consumer's `Box.act(r)` joined nothing and read `[]`: no `Unknown`, no `invisible`, and `deny Fs`
    exited 0 over a call that reads a file (executed). The same text with an unqualified `Rec` joined. The
    leaf is now split outside the disambiguator, and the bare key also drops a positional `#<N>`. Every
    qualified, nested, generic and dictionary parameter spelling joins, for static, instance and free members,
    and so do identical-signature members spelled `act(Models.Rec)#1`. As with R567(b), the call joins the
    UNION of the overloads, so the caller of a pure sibling overload is charged too.
  - **R1560 (silent, producer).** The ⟨0.39⟩ union index split `Impl.run(Models.Rec)` the same way. No
    `Runner.run` union entry was published for a protocol whose implementor overloads the member with a
    qualified parameter type, so a chained consumer's `x.run(…)` through `any Runner` read `[]` (executed).
    It now reads `Fs`.
  - **R1549 (fail-closed).** `deny Fs Inner` no longer fires on a function that only takes the type, on the
    scan route or `gate --report`.
  - **R1550 (silent).** `only callEff -> Inner` is no longer satisfied by a callee in `Box`.
  - Scopes are segmented by the same rule. `Box.act` binds every member, `Box.act(Models.Inner.Rec)` binds
    that member only, and a group that begins a segment (`row::convert::(T1,T2)::from_row_opt`) is still a
    path segment.
  - Kill switches: `CANDOR_R1551_OFF`, `CANDOR_R1560_OFF`, `CANDOR_R1549_OFF`, `CANDOR_R1550_OFF`. Reach
    probe: `CANDOR_R1551_PROBE` prints `R1551HIT` and `R1560HIT` lines.

- **⚠ SOUNDNESS R1526: a local collection with no iterator of its own is iterated through its collection witnesses.**
  The stdlib iterates `struct C: BidirectionalCollection` that declares no `makeIterator` with `IndexingIterator`,
  which runs `startIndex`, `endIndex`, `subscript`, `index(after:)` and the Index's `==`. R1048 edged only
  `makeIterator`/`next`, which such a type does not declare, so every spelling read ABSENT while the program performed
  the effect (executed): `for _ in C()`, `Array(C())`, `C().map {…}`, `C().reversed()`, `C().count`, a generic
  `<S: Collection>` callee, and `C().combinations(ofCount: 2)` with swift-algorithms chained (29 cells). A plain
  for-in over a concrete local value edges exactly the `IndexingIterator` set. Everywhere else the value is handed to
  code that may call any requirement of the iteration protocols the type conforms to, so every declared witness of
  those requirements (the derived `STDLIB_PROTOCOL_REQUIREMENTS`, filtered to the requirement's own overload shape:
  `init()` and not `init(count:)`, `subscript(Index)` and not `subscript(column: String)`) is edged, with the Index's
  `==`/`<`/`<=`/`>`/`>=`. The MUTATING requirements (`append`, `replaceSubrange`, `swapAt`, …) are edged only where
  the value is handed over for mutation (`&c`, or a mutating stdlib member such as `c.reverse()`). Only a VALUE
  receiver hands the collection over, never a type path (`BigString._Chunk.Index(…)`). A member that witnesses no
  requirement is never edged. Known over-approximation: outside a plain for-in, a
  requirement witness the generic code never calls is still charged (`index(before:)` under `combinations`). Kill
  switches `CANDOR_R1526_OFF` and `CANDOR_R1526{C,I,M,G,P,W,S}_OFF`.

- **⚠ SOUNDNESS R1523: a wrapper type written over a local sequence now runs that sequence's iterator.**
  `func f(_ i: inout InterspersedSequence<LoudSeq>.Iterator) { _ = i.next() }` ran `LoudSeq`'s iterator (executed: it
  wrote a file) and read `[]` with swift-algorithms chained and in one tree. 0.41.3 covered the call only by a
  wrong-reason same-name `Unknown`, which R1513 removed, so `deny Unknown` went from 1 to 0. Three routes now charge
  the local iterable's own `makeIterator`/`next` bodies. (T) A parameter, annotated local or stored field whose written
  type instantiates a generic the scan does not declare (`G<L>`, `G<L>.Iterator`, nested `G<H<L>>`) iterates `L` when
  it is iterated, when an iterating member is called on it (`next`, `makeIterator`, `map`, …), or when it is passed to
  foreign code. This is R1048's existing rule for a local iterable value, applied to the type spelling. Element-generic
  platform types (`[L]`, `Set<L>`, `AnySequence<L>`, `Optional<L>`) are excluded. (P) In one tree, a parameter written
  `G<L>.Iterator` is an instance of `G<L>` for R1515's caller-witness answer. (S) In one tree, `L().m()` declared
  `-> G<Self>` is a `G<L>`. Known over-approximation: a dependency's element-generic type (`Bag<Element>` holding `L`
  values) is read as a wrapper and charged `L`'s iterator. Kill switches `CANDOR_R1523_OFF`, `CANDOR_R1523T_OFF`,
  `CANDOR_R1523P_OFF`, `CANDOR_R1523S_OFF`.

- **⚠ SOUNDNESS R1514: a parameter or loop/`catch` binder no longer reads a same-named global.** The lazy-global read
  edge treated a bare name as a module-scope global unless a TYPED local index held it. So `func f(_ t: X.Type) { _ = t }`
  (and the same with `P & Q`, `Any.Type` or `T.Type` parameters), `for t in`, `while let t = …` and `catch let t`
  sitting next to a file-scope `let t = …` inherited the global initializer's effects (executed: no initializer ran).
  A parameter, or a binder in scope, now shadows the global for the in-scan edge. A read after the binder's scope
  ends still edges. The chained-dependency join keeps its current default (its binder proof is R847, opt-in). Removing
  that false edge exposed a silence that it had been covering: `for e in dict { e.value.m() }` dropped the call while
  `for (_, v) in dict` charged. The loop element's `value` is now typed. Kill switches `CANDOR_R1514_OFF` and
  `CANDOR_R1514D_OFF` (the dictionary element).
- **⚠ SOUNDNESS R1513: a nested type whose simple name another type shares now reads its own facts.** With
  `enum A { struct NT { var l: Loud; func p() { l.eff() } } }` beside `enum Z { struct NT { var l: Quiet } }`, every
  side map keyed by the simple name `NT` (stored, metatype, container and tuple fields, member returns, supertypes,
  member type aliases) held both types merged, last writer winning, so `A.NT.p` read `Z.NT`'s `l` and the call was
  ABSENT (executed); the reverse order fabricated the loud type's field onto the quiet one. Inside any scope that nests
  a shared name — the type's own body, or a bare `NT` spelled elsewhere in `A` (`func f(_ t: NT)`, `NT.s`) — that
  name's facts are now read from the nested declaration's full path, and call resolution is unchanged. Closure fields
  and member returns are now keyed by path as well, which fixes the same drop in `extension A.NT { … }`. An inherited
  field now climbs the supertypes recorded for the type's own path. A member type alias is read only from the
  enclosing type's own path, so a file-level `fileprivate typealias` is no longer replaced by a same-named alias that
  belongs to another type (swift-crypto `_RSA.Signing.PublicKey`). Gates can turn red, and some fabricated charges go
  away. Kill switch `CANDOR_R1513_OFF`, per mechanism `CANDOR_R1513{S,L,R,I,A}_OFF`.
- **⚠ SOUNDNESS R1506: a value built from a metatype now carries its type.** For `var meta: Loud.Type`,
  `meta.init().eff()` resolved the `init` but left the value it returns untyped, so `.eff()` was dropped (executed: ABSENT).
  The same held for every other spelling of a metatype value reaching `init`: a local (annotated or `= Loud.self`), a
  global, a parameter, an array element, a factory's return, `type(of: x)`, `X.self`, a generic `T.Type` / `T` / `T()`
  bound to a protocol, `any P.Type`, `Self.init()`, and a `Base.Type` holding a subclass. It also held for a `-> Self`
  member (`Loud.mkSelf().eff()`), for a stored property or global with no annotation initialised `= Loud.self`, and for a
  metatype field read from `extension A.B.T`. The value now gets the type the literal `Loud()` gives it, including the
  subclass fan-out and the protocol's conformer set. Gates can turn red. Kill switch `CANDOR_R1506_OFF`.
- **⚠ SOUNDNESS R1504 — an `extension` on a dependency type no longer silences its constructors and properties.** R656
  closed the method-call half: with ANY `extension DT { }` in the consumer (an empty one included), `DT(v: 1)`, `d.prop`,
  `DT().prop`, and `self.prop` / `self.init(v:)` inside that extension still read ABSENT chained, while the same consumer
  without the extension charged them (executed; published 0.41.3 too). An extension-only owner's property read now also
  records the dependency candidate, and a constructor whose local initializers admit none of its labels asks the chained
  reports, as the unextended consumer does. Gates can turn red. Kill switch `CANDOR_R1504_OFF`.
- **⚠ SOUNDNESS R1490 residuals, R1502, R1503 — more platform-protocol witnesses reached.** (1) a coding container's
  `encode(_:forKey:)` / `encode(_:)` / `decode(_:forKey:)` inside a hand-written `encode(to:)` / `init(from:)`, and an
  array value handed to a coder; (2) a SYNTHESIZED `Encodable` / `Decodable` conformer's stored properties (honouring a
  nested `CodingKeys`; computed and static members are not encoded); (3) `self` in a protocol extension (`extension
  Encodable { JSONEncoder().encode(self) }`, `self.description`, a bare requirement in `extension LP` with `LP` refining a
  platform protocol), answered at each call site from the receiver's type; (5) a stored `[any P]` field iterated; (6) a
  platform type this scan itself conforms (`extension Int: LocalizedError`); R1502 `decode(T.self, from:)` where `T`'s one
  hand-written initializer is `init(from:)` (its unit is the bare `T.init`); R1503 a dependency type the consumer EXTENDS
  lost every R1490 answer chained. Each was ABSENT over an executed file write. Gates can turn red. Kill switches
  `CANDOR_R1490R1_OFF`, `R1490R2_OFF`, `R1490R3_OFF`, `R1490R5_OFF`, `R1490R6_OFF` (also R1503), `CANDOR_R1502_OFF`.
- **⚠ SOUNDNESS R1498 / R1492 residuals, R1505 — receiver typing.** `for (a, _) in xs` / `for t in xs` over a parameter or
  annotated local `[(A, B)]` (`CANDOR_R1498F_OFF`); a field's written generic argument (`var gen: Box<Loud>`) read from
  `extension A.B.T` (`CANDOR_R1492F_OFF`); an unannotated stored property initialised by an array literal of one
  constructor, `var xs = [Loud()]` (`CANDOR_R1505_OFF`). Each was silent over an executed file write.

- **⚠ SOUNDNESS R1499 — a hop the platform declares is not the local class.** `final class TLoc: Thread { func
  removeAllObjects() }` with `l.threadDictionary.removeAllObjects()`: the unexplained hop kept `TLoc` (R567's floor) and
  charged `TLoc.removeAllObjects`, which never runs (executed: `threadDictionary` is Thread's `NSMutableDictionary`). On a
  local class whose only foreign ancestry is a platform class, an instance member no local declaration names is the
  platform's, and its type is never a type this scan declares; such a type's member is reachable through it only as an
  `override` or by Objective-C dynamic dispatch, so the floor edge is dropped when every local declaration of the member
  name is a plain member of a declared type (an extension of a platform type or a local protocol keeps it). The same hop
  now also reaches a member a local extension gives a platform type (`extension NSMutableDictionary { func zapAll() }`),
  which was silent. Gates can turn GREEN (`deny E` 1→0, executed) and red (0→1, executed). Kill switch `CANDOR_R1499_OFF`.
- **⚠ SOUNDNESS R1498 — a tuple's element carries its type.** `let t = (A(), 1); t.0.eff()`, labelled slots, a
  tuple-typed stored property (`l.tup.0`, `self.tup.0`, bare `tup.0`), a call declared to return a tuple (`mkPair().0`,
  `let p = mkPair()`), a copy (`let t = l.tup`) and a destructuring of any of them (`let (x, _) = l.tup`) were silent over
  an executed file write: only an annotated local, a parameter and a destructured tuple LITERAL were typed. A tuple
  return's slots follow the ordinary return index's never-guess rule. Not covered: `for (a, _) in xs` over an array of
  tuples. Gates can turn red (`deny E` 0→1). Kill switch `CANDOR_R1498_OFF`.
- **⚠ SOUNDNESS R1497 — a `fileprivate typealias` answers in its own file.** Two files may each declare `fileprivate
  typealias K = …`; the module-wide alias table kept the last file's target, so a call through `K` in every other file
  went to the wrong type — silent where that type is pure (executed), fabricated where it is not (executed). A top-level
  `private`/`fileprivate` alias now answers only in its declaring file, and a module-visible alias outranks another
  file's fileprivate one. Gates can turn red and green. Kill switch `CANDOR_R1497_OFF`.
- **⚠ SOUNDNESS R1486 (method path) — a member found on a refined protocol resolves the call.** The method arm edged the
  refined provider and kept the release's `dispatch:` hedge, because that wrong-reason `Unknown` was the only cover for
  other dropped calls in swift-crypto; R1492 and the `Self()` fix (the entry below) close those at their own sites, so the hedge is
  removed (`deny E Unknown` 1→0 over a pure provided member, executed). Kill switch `CANDOR_R1486_HEDGE=1` restores it.
- **⚠ SOUNDNESS (row pending) — `Self()` constructs the enclosing type.** `var h = Self(); h.update(x)` in a protocol
  extension (swift-crypto's `HashFunction.hash(bufferPointer:)`), `Self().m()`, and a parameter or local annotated `Self`
  typed the value as the literal `Self`, which no unit carries, so every call on it was dropped — in a struct or class as
  well as a protocol extension (executed). They now resolve as `self` does. Gates can turn red. Kill switch
  `CANDOR_SELFCTOR_OFF`.

- **⚠ SOUNDNESS R1491 — a `let` copy of a member read carries the member's type.** `let r = l.w; r.eff()` was silent
  over an executed file write while `l.w.eff()` and `if let r = l.w` both charged: the plain `let` binder typed an
  unannotated member-access initializer (`l.w`, `self.w`, `l.w.v`, `Loc.sw`; stored or computed, generic or not) as
  nothing, so every call on the binding was dropped. It is now typed exactly as the `if let` binder and the direct
  spelling type it, through the same resolver and with the same guess flag (R610) for a hop the scan cannot explain.
  Gates can turn red (`deny E` 0→1). Kill switch `CANDOR_R1491_OFF`.
- **⚠ SOUNDNESS R1492 — four routes by which a call on a stored property was dropped.** (P) A method in `extension
  A.B.T { … }` read `self.field` against the key `A.B.T` while the declaration's stored properties were keyed `T`, so
  the hop kept the outer type: `self.backing.signature(…)` edged the enclosing method itself. Field facts are now also
  keyed by the declaring type's full path. (M) A member `typealias` declared in one type was applied inside every type
  sharing its simple name (`P384._VOPRF.PrivateKey`'s `BackingPrivateKey` inside `_RSA.Signing.PrivateKey`); for a
  shared owner name only the alias that owner's own path declares is in scope. (A) A field typed by a generic
  parameter's associated type (`var backing: Parameters.BackingPrivateKey`) is typed by the associated type's local
  protocol bound and dispatches over its conformers. (I) An implicit `.init(…)` whose context is a generic parameter or
  local protocol (`self.backing = try .init()`) dispatches over the conformers' initializers, as `T.init()` does.
  Exposed by the corpus A/B and fixed with it: (L) a full-path field's type spelled by a type nested in the declaring
  type (`var position: Position` inside `Lexer.Cursor`) resolves to that nested type, not to an unrelated top-level
  `Position`; and `String(reflecting: x)` / `debugPrint(x)` on a type with only `description` now edges `description`
  (Swift's fallback) — the old wrong-reason `invisible` on a swift-certificates diagnostic had been its only cover;
  and an unresolved `self.init(…)` inside an extension of a type only extended here (a dependency's type) now
  discloses the dependency module as `invisible`, as the unqualified `T(…)` spelling already did (swift-certificates
  `Time.makeTime` had carried `invisible: [SwiftASN1]` only through a wrong overload edge).
  Most of the removed hedges were wrong-reason: the hop that kept the outer type had produced fabricated
  self-recursion edges and `dispatch:` hedges on protocols the real receiver never touches.
  Executed fixtures `deny Fs` 0→1 at the caller; controls (a same-named type with a pure same-named field, a nested
  alias onto a pure type, an associated type with only pure conformers) stay pure. Kill switches `CANDOR_R1492_OFF`
  (all), `CANDOR_R1492P_OFF` / `_A_` / `_I_` / `_M_` (`CANDOR_R1492A_OFF` etc.).

- **⚠ SOUNDNESS R1472 (defect C) — a closure parameter's name is not `self.<name>` either.** RxCocoa's
  `Reactive.countDownDuration` passes `setter: { picker, value in … = value }`; the bare `value` (the parameter) edged the
  unrelated member `Reactive.value` through the implicit-`self` arms and charged its effects. R1472 withheld only the
  global read, because that false edge was then the only charge on `countDownDuration`; R1485 gives its real callee an
  edge, so the member edge is withheld too. Gates can turn GREEN where the only charge was the false member (`deny E`
  1→0, executed). Kill switch `CANDOR_R1472C_OFF`.
- **⚠ SOUNDNESS R1485 — a platform class reaches what this scan gives `NSObject`.** RxSwift's `extension NSObject:
  ReactiveCompatible {}` gives every Objective-C class `rx`, and RxCocoa reaches its helpers as `base.rx.controlProperty…(…)`
  on a UIKit/AppKit/Foundation class. Those classes are imported from Objective-C, so no supertype was recorded and the
  `rx` hop, and every call behind it, was dropped: `NumberFormatter().rx.…` and `extension Reactive where Base:
  NumberFormatter { base.rx.… }` were silent over an executed file write (the receiver `NSObject()` and a local subclass
  resolved). A receiver type the scan does not declare or extend, that is not a protocol, not a nested name and not a
  Swift platform nominal the generated table knows to be outside `NSObject`, now reaches the members a local `NSObject`
  extension or retroactive conformance provides: the `rx`-style hop, a method or property declared on `NSObject`, and a
  member of a protocol `NSObject` conforms to here. No class hierarchy is needed: every class that can carry such a
  member descends from `NSObject`. Additive (real units only). A chained consumer's call on a platform class also walks
  the dependency's `NSObject` node. Gates can turn red (`deny E` 0→1). Kill switch `CANDOR_R1485_OFF`.
- **⚠ SOUNDNESS R1486 — a concrete type is provided what the protocols its protocols refine declare.** `struct S: NP` with
  `protocol NP: SP` and `extension SP { var parent … }`: `s.parent` was silent over an executed file write (the method
  twin was hedged `Unknown` only because `NP` was not extended). The provided-member lookups now climb protocol
  refinement. A property read on a local type whose provider is a CHAINED package's protocol extension now asks the
  dependency, as the method arm already did (`struct S: DepP` reading `DepP`'s extension property was silent); the method
  arm edges (and asks the dependency on) the refined supertypes too, and keeps the release's `dispatch:` hedge rather than
  removing it. Gates can turn red (`deny E` 0→1); no `Unknown` is removed. Kill switch `CANDOR_R1486_OFF`.
- **⚠ SOUNDNESS R1480 — an implicit member is resolved in every position whose type the source writes.** R999 read the
  contextual type of `.now()` only where it IS the argument, initializer or return value, so `schedule(deadline: .now() +
  d)` (swift-nio `SelectableEventLoop.scheduleTask(in:)`), `x < .now()`, `c ? .now() : .zero`, `x ?? .now()`, `[.now()]`,
  `(.now() + d) as T`, `gd = .now() + d` on a typed global, a parameter default `= .now()` and an implicit member chain
  `.now().advanced(by: 1)` were all silent over an executed clock read while the spelled `Deadline.now()` was charged.
  An operand of an arithmetic run takes the run's position context (a local type must declare the member; a local
  operand of the same run that declares it is asked before a non-local context); a comparison operand takes the
  recorded type of the other side; a ternary branch takes the conditional's context; a chain's root takes the chain's.
  Conditions, range bounds, logical operands and compound-assignment right sides take none. A closure's return position
  stays disclosed (`callback:` `Unknown`), not resolved. An implicit `.init(…)` in a position only R1480 reads is walked as
  the constructor call `T(…)`, so it does not inherit the explicit-`.init` arm's subclass-`init` edges. Gates can turn red
  (`deny E` 0→1). Kill switch `CANDOR_R1480_OFF`.
- **⚠ SOUNDNESS R1481 — a field typed by the type's generic parameter takes the reading member's own extension bound.**
  `struct Reactive<Base> { let base: Base }` was typed once, type-wide, by whichever constrained extension's `where Base:`
  clause merged last, so `extension Reactive where Base: Picker { var v: Int { base.rx.go(…) } }` read `base` as a
  different extension's `NumberFormatter`, the call joined nothing and `v` was silent over an executed file write. A
  member whose own extension (or R1463 function bounds) binds the parameter now reads the field at that bound. A
  typing the type DECLARATION itself states (`struct Att<Node: SP>`) is kept: narrowing it gains precision, not
  soundness. Gates can turn red (`deny E` 0→1). Kill switch `CANDOR_R1481_OFF`.
- **⚠ SOUNDNESS R1490 — platform-protocol witnesses R1473 did not reach.** Each shape below produced no row and no
  `Unknown`, in one tree and chained, while the conformer's witness wrote a file (executed):
  (a) a requirement read on a generic or opaque parameter (`<T: CustomStringConvertible>` / `some P` `.description`,
  `T: Hashable` `.hashValue`, `T: LocalizedError` `.errorDescription`, a generic type's `let t: T` field) — now answered
  at each CALL SITE from the argument's own type, the way R951 answers `==` (a site whose argument type is unknown
  resolves nothing; no union over the package); (b) a dependency's type passed to a local generic
  (`eqGen(FEq(), FEq())`) — the caller-witness answer now asks the chained report under `<Type>.<witness>`;
  (c) `e.localizedDescription` and `e as NSError` — Foundation's error bridge runs `LocalizedError.errorDescription` /
  `failureReason` and `CustomNSError.errorDomain` / `errorCode` / `errorUserInfo` (executed; `as NSError` also edges the
  remaining `LocalizedError` witnesses, which the returned NSError answers when read); (d) `JSONEncoder` /
  `PropertyListEncoder` `.encode(x)` (the value's `encode(to:)`) and `JSONDecoder` / `PropertyListDecoder`
  `.decode(T.self, from:)` (`T.init(from:)`); (e) a concrete `x.hashValue` over a hand-written `hash(into:)`;
  (f) a `for` or closure binder over `[any P]`, and a closure parameter annotated `any P`. In one tree each edges the
  witness unit; chained, a concrete or instantiated type joins its dependency row, and an existential discloses
  `Unknown[dispatch:…]` under R1473's bound. Not modelled: a container's `encode(_:forKey:)`, a synthesized
  `Codable` conformer's stored properties, `self` in a protocol extension, a platform type this scan only extends.
  Gates can turn red. Corpus (39 chained entries vs af160cd): ADDED 7, REMOVED 0, CHANGED 35; 0 new concrete
  charges; 2 functions newly `Unknown` at the gate (each inherits a witness unit's existing `Unknown` over a real new
  edge); every added edge checked against the source by an independent checker. Kill switch `CANDOR_R1490_OFF`.

- **⚠ SOUNDNESS R1473 — a requirement of a platform protocol called through an existential runs a conformer's
  witness.** `x.description` on `x: any CustomStringConvertible` (or bare `CustomStringConvertible`), `x.hashValue` /
  `x.hash(into:)` on `any Hashable`, `it.next()` on `any IteratorProtocol`, `s.makeIterator()` on `any Sequence`,
  `x.encode(to:)`, `x.id`, `x.debugDescription`, and property requirements of any platform protocol
  (`e.errorDescription` on `any LocalizedError`, `decoder.codingPath`) produced no row and no `Unknown`, in one tree and
  chained, while the conformer's witness wrote a file (executed). Chained, `"\(x)"` over such an existential was silent
  too. Now, for a receiver DECLARED as the protocol (a parameter, an annotated or cast-bound local, an annotated stored
  property — not `self`, `some P` or a generic parameter): in one tree the call edges this scan's conformers' witness
  units for a member the protocol REQUIRES (`STDLIB_PROTOCOL_REQUIREMENTS`, now derived by
  `tools/gen-stdlib-conformances.py` from the SDK interfaces); chained, it discloses `Unknown[dispatch:P.member]` when a
  chained report publishes a body under that member's name — the `any RandomNumberGenerator` / `any Decoder` behaviour.
  Gates can turn red (`deny E` / `deny Unknown` 0→1). Corpus (39 chained entries vs 672d819): ADDED 2, REMOVED 0,
  CHANGED 8, 0 new concrete charges, 3 functions newly `Unknown`. Kill switch `CANDOR_R1473_OFF`.

- **⚠ SOUNDNESS R1455 (class T4, closure-parameter and shorthand sub-tiers) — a closure parameter is typed by its callee's
  declaration.** `printer.withIndentation { p in p.print(…) }` / `Host().with { $0.wipe() }`: an unannotated closure
  parameter was untyped, so member calls on it were dropped (no edge, no `Unknown`) and a callee that performs an effect
  left the caller silent. Where the callee is declared in the scan on an established owner, and every declaration that
  could be the callee agrees on a concrete written type, the parameter now gets its annotated twin's binding; generic
  parameters, associated types, member typealiases, ambiguous nested names, foreign supertypes that list the member, and
  disagreeing overloads refuse (the release's reading). Gates can turn red (`deny E` 0→1). Kill switch
  `CANDOR_R1455T4_OFF`.
- **⚠ SOUNDNESS R1472 — a bare read of a closure parameter is that parameter, typed or not.** `o.map { channel in
  channel + 1 }`: an untyped closure parameter read bare fell through to the global-read join, whose local arm
  matches a global by name anywhere in the scan, so swift-nio's `DatagramBootstrap.bind`/`connect` were charged
  `Net`/`Clock` from the `NIOChatClient` example executable's top-level `channel`. A name an enclosing closure's
  parameter binds now reaches no global (Swift's innermost-binding rule, read off the syntax tree; a local type's
  members are outside it). Gates can turn green (`deny E` 1→0) where the charge was false. The same false reading
  as an implicit-`self` member (`<Type>.<name>`) is kept for now: removing it uncovered a separate silence the false
  member edge was covering (RxSwift `countDownDuration`). **The removal does not make a silence cheaper:** the false charge could be covering a real effect behind a
  call this engine drops (R1455: no edge, no `Unknown`), so in a function where the skip removed an edge the release
  formed, every such dropped call now discloses (`Unknown`, `dispatch:<untyped>.<member>`). swift-nio's
  `HappyEyeballsConnectorRunner.connectToTarget` reaches its real `Net` through `channel.connect(to:)` on an untyped
  closure parameter. Kill switch `CANDOR_R1472_OFF`.

## [0.41.3] — 2026-11-06

- **No change to candor-swift.** The version moves with the 0.41.3 family patch (a candor-java fix).


## [0.41.2] — 2026-11-05

- **No change to candor-swift.** The version moves with the 0.41.2 family patch (candor-java and candor-ts fixes).


## [0.41.1] — 2026-11-04

- `candor-swift accepts` with no report: still refuses (the current scan, not the baseline, is what the CI gate judges), but now names the config's `baseline` it did not use and why, and prints the two commands that work (`candor-swift . --out .candor/report`, then `candor-swift accepts --report .candor/report …`). The policy already came from `.candor/config`.
- `candor-swift accepts`: every violation the proposal leaves red now carries its reason and remedy on stderr, grouped by reason (positional key, `(hash, fn)` twin, unwritable name, `Unknown` with no reason class, ambiguous entry). The JSON plan is unchanged.

## [0.41.0] — 2026-11-03

- **`--help` lists `accepts`** (in the action block and under ALL ACTIONS). The verb existed but the help, which conformance PART 43
  derives its verb matrix from, did not name it (SPEC §3.3: `--help` MUST list what the binary accepts).

- **A refusal over a scan target that does not exist no longer creates `<target>/.candor/report.refused.json`.** `candor-swift
  bogusverb --report x` (a verb of a newer build handed to this one) read the bare word as the scan target and, on the unknown
  flag, wrote the refusal marker into a directory it created in the cwd. The default-prefix marker is now written only when the
  target exists (a `--out` prefix is still written wherever it points); a real bare-word directory keeps its marker.

- **`candor-swift accepts` — a PROPOSED policy that refreshes (or adopts) the `accept` lines (SPEC §6.2 ⟨0.41⟩, ported from
  candor-java; PART 106).** `candor-swift accepts [--report <locator>] [--policy <file>] [--json] [--adopt --because <reason>]`
  prints the policy it read with three changes and nothing else: a STALE entry's line deleted (exactly the lines the gate
  calls `AS-EFF-012`), an accepted entry wider than the rows it accepted NARROWED to them (an `Unknown` to
  `Unknown[<the rows' classes>]`), and an EXCEEDED entry left as it is with one comment line proposing the wider
  replacement — it never widens a line. Under `--adopt --because <reason>` it also appends one `accept` line, carrying only
  the reason the operator typed, per violation row no entry names (none for a `(hash, fn)` twin, a positional or unwritable
  `fn`, or an `Unknown` with no class). It writes NO file and never writes a refusal marker; `--json` prints the plan whose
  `text` is those bytes, and `after` is the gate's own verdict over the proposal. It decides nothing itself: `gate --report`
  was split into `gateCore` (parse, refusals, report, rules, settlement, returning the rows), `gate` prints from it exactly
  as before (byte-identical over 390 policy/verb tuples), and `accepts` reads the same facts from it and gates its own
  proposal with it. It answers only over a complete analysis (an unreadable report or policy, a whole-policy refusal or an
  incomplete analysis is exit 2 with no proposal; a refusal because the policy holds no rules names the shell-redirect
  trap). `--strict` and any other flag, and `accept` written as a verb, are exit-2 usage errors (the last one names
  `accepts`).

- **`accept` lines: a known policy violation, written down where a reviewer reads it (SPEC §6.2 ⟨0.41⟩, ported from
  candor-java; PART 105).** `accept <fn> [<Effect>…] for <rule tokens…> because <reason>` takes ONE named verdict row
  out of `violations` and lists it in a new `accepted` verdict key, on `scan --policy` and `gate --report` alike
  (byte-equal across the routes). `<fn>` is compared by exact string, the rule tokens must equal a `deny`/`pure`/`forbid`
  line's RAW tokens, every concrete effect of the row must be listed, and an `Unknown` is covered only by an
  `Unknown[<classes>]` naming every class of the row; `allow`/`only` rows cannot be accepted. A line that is malformed
  in any other way is ignored with a warning, listed in `ignored`, and the violation stays; a typo'd effect or class
  token is the exit-2 policy error. A STALE entry (its rule ran and it accepted nothing) is an `AS-EFF-012` violation
  whose message says to delete the line; an entry the unit has outgrown is `exceeded` and stays red; two units sharing
  a name with different hashes make it `ambiguous` and accept neither; an entry for a rule the route cannot evaluate
  (`forbid`/`only` on `gate --report`) is `unjudged`. An accepted row is not an established violation, so accepted rows
  beside an unevaluated rule or an incomplete analysis exit 2. The human channel prints `N violation(s) accepted by
  policy; M new` on every run with an accepted row. `unverified` no longer reports `ok` over a unit with an accepted
  violation; `fix-gate --strict` follows the gate on a stale entry. A policy with no `accept` line is byte-identical to
  before. Positional keys (a `#<n>` overload/global suffix, bare `<main>`) are refused; none of this engine's rows is
  nested under another, so the nested-unit rule has nothing to apply to here.

- ⚠ **A member call whose receiver's type the source spells is resolved instead of dropped (SOUNDNESS R1463, R1455
  classes T0/T1).** `"/path".wipe()` over a project `extension String { func wipe() }` that deletes the file read
  ABSENT (executed; `deny Fs` passed) while `let p = "/path"; p.wipe()` charged `Fs`. A literal receiver now takes its
  default literal type, `Box<Int>.make()` the unspecialised type, a binding written as `[T]` / `[K: V]` / `Set<T>`
  (parameter, annotated local, `self` field) or a variadic parameter the stdlib container, and the call goes through
  the same arms the typed twin does (a project or dependency extension's unit is edged; a stdlib member resolves to
  nothing, as for the twin). A closure parameter named like the call's own receiver (`coder.append { coder in … }`)
  no longer erases the receiver's type before it resolves. Resolving those receivers withdrew three wrong-owner hedges
  that had been covering real silences, so two are closed with it: a stored `[Element]` and a method parameter typed
  by the enclosing type's generic parameter now dispatch over its bound (the declaration's, or the method's own
  extension clause — never another extension's `where`). An OPTIONAL container field (`var xs: [T]?`) resolves to
  `Optional` unless the receiver unwraps it. A bare `rawValue` inside an enum with a raw type is the enum's own
  property and no longer joins a dependency member or global of that name (it charged a pure `rawValue` read with
  whatever the dependency's same-named member did). Rows can gain effects; `CANDOR_R1463_OFF` /
  `CANDOR_R1455_SHADOW_OFF` restore the release reading.

## [0.40.18] — 2026-10-31

- ⚠ **Platform members that run a user type's `==`, `<` or `hash(into:)` are read from the SDK, not from four hand
  lists, and a chained consumer's subclass two levels down is joined (call-target round 2).** Gates that can now go
  from exit 0 to exit 1: `deny E` over code that sorts in place (`a.sort()`), calls the free `max`/`min`/`abs`,
  `lexicographicallyPrecedes`, `difference(from:)`, `ranges(of:)`, `replacing(_:with:)`, `trimmingPrefix(_:)` or
  `index(of:)` on values of a type whose witness performs `E`; and `deny E` over a caller of a dependency's dispatch
  on an `open` class member (or a protocol requirement) where the consumer's override sits on an INDIRECT subclass
  (`Mine: Mid: Base`), or on a subclass of a conforming class (was silent / `Unknown`, one tree charged). Gates that
  can go from 1 to 0: a comparator FUNCTION that never calls the element's `<` (`sorted(by: byField)`), and
  `firstIndex(where:)`/`lastIndex(where:)` given a function value or key path — the old lists matched these by name.
  An operator passed as the comparator (`sorted(by: <)`) still charges the element's `<`. Call-target matrix:
  328 → 312 silent measurements, 0 new fabrications, 20 measurements move, all toward CHARGED. The table
  (`STDLIB_WITNESS_SITES`) is generated by `tools/gen-stdlib-conformances.py` and re-derived by a test. Kill switches
  `CANDOR_CT2_SUBTREE_OFF`, `CANDOR_CT2_SITES_OFF` (the latter disables every derived site, for diagnosis). A
  measurement-only switch `CANDOR_CT2_FALLBACK` (unset: no change) prices SPEC proposal §1.3's options A and B.

## [0.40.17] — 2026-10-25

- ⚠ **Dependency hook calls join through one lookup, and a library names its `open` class members
  (call-target round 1; SOUNDNESS R1415, R1416, R1310).** Three per-hook dependency channels (stringify, `deinit`,
  property) are replaced by one map and one entry point, which operators, comparison and hash witnesses (including a
  dependency-typed field of a local synthesized type), `sorted`/`max`/`min`, subscripts, `callAsFunction`, literal
  `init`, `for`-`in` and a generic `init` requirement now use too, so a consumer's call into a dependency's
  effectful member reaches the dependency's row. A library's dispatch on an `open` member of an `open` class now
  publishes `dispatchesOn: <pkg>#<Class>.<member>`, so a consumer's own subclass is joined (it read absent in both
  reports on 0.40.16); formatting a value typed by a local protocol publishes `<pkg>#<Proto>.description`. A dispatch
  on `self` is published only as a row key re-keyed through an `open`-typed held value: propagated like a protocol
  key it charged 1,189 SwiftLint rows (now pinned as control K10). Call-target matrix: 437 → 328 silent
  measurements, 0 new fabrications. Corpus (38 chained packages, against 0.40.16): 0 rows removed, 2 rows gain a
  concrete effect — one genuine, one an over-charge of the consumer union's scoping (R1436, known). The matrix is
  committed under `tools/calltarget/` (one command, not in CI). Kill switches: `CANDOR_R1415_OFF`, `CANDOR_R1416_OFF`.

## [0.40.16] — 2026-10-24

- **⚠ A chained consumer now carries the effect of its own implementor of a member that a dependency's union
  contributor dispatches on. Past the bounded-CHA limit a union is published with its hedge (SOUNDNESS R1357, R1368,
  R1375, R1376; SPEC §4 ⟨0.40⟩).** One rule had been applied to only part of a row. A union entry was built from its
  contributors' `inferred` and `invisible`, was emitted only when those were non-empty, and ignored the bound. Four
  silences followed.
  - A contributor's `dispatchesOn` never reached the union, and a union pure apart from a further dispatch was not
    published at all (R1357).
  - 13 pure conformers of a local protocol published nothing (R1368).
  - A requirement that no conformer declares, because all of them take the extension default, published nothing
    (R1375).
  - A protocol conformed to only through a refining protocol published its witnesses without the in-scan hedge
    (R1376).

  The producer's own scan reads `Unknown` + `dispatch:<P>.<m>` in the last three cases. A narrow union now carries
  its contributors' transitive `dispatchesOn` (spelling (a), own key omitted) and is emitted by the rule a row is.
  Outside the bound it adds `Unknown`, with `unknownWhy: [dispatch:<P>.<m>]` when the hedge is its only `Unknown`.
  The bound is the in-scan predicate exactly, `count == 0 || count > 12` direct conformers, and it applies to local
  protocol requirements only. A broad union keeps the effects it carried and names no further member, per rule 4.
  Naming them had minted a `Log` on swift-format. A `super.m()` that reads a dependency's override union does not
  follow its new members. `CANDOR_R1357_OFF=1` restores 0.40.15. `CANDOR_R1357_PROBE=1` prints the reach.
  - **Gates.**
    - PART 102: all 12 swift far cells now read `deny Fs` 1 and `deny Fs Unknown` 1. Three of them were 0 / 0 over
      executed code that writes the file.
    - PART 103 `c_13`: `deny Unknown` goes 0 → 1, as the one-tree scan reads.
    - On a real producer, a consumer's `ParserFixIt` implementor reached through swift-syntax's
      `FixItMessage.fixItID` goes from `deny Fs` / `deny Fs Unknown` 0 / 0 to 1 / 1.
    - Going 1 → 0: `deny Fs Unknown` on PART 102 `l_bare_none`, `l_bare_near_*` and `f_bare_near_direct`. In each
      the consumer's hedge on a key with no union is replaced by the published pure union, and every implementor it
      joins is a pure body.
  - **R764.** An unchained owner's `invisible` survives the hit of a newly published pure union, pinned and
    calibrated in `UnionPublicationProcessTests`.
  - **Corpus**, measured against the published 0.40.15 binary with `bin/corpus-ab.py`. 38 SwiftPM packages, each
    scanned with its corpus dependencies chained by the same binary.
    - Rows went 83,933 → 84,651: ADDED 610, REMOVED 0, CHANGED 21,380 (wide).
    - Buckets: 1, 2, 3 and 3u are all **0**. No row gains or loses a concrete effect or `Unknown`, so no `deny E`
      or `deny Unknown` gate on a function moves.
    - Producer side: 19,809 unions gained `dispatchesOn`. 151 pure unions are newly published with members. 514
      unions newly carry `Unknown` (459 newly published, 55 existing). 282 of those come from R1375/R1376.
    - Consumer side: 1,402 rows that already carried `Unknown` gained reasons. 58 of them gained a reason class
      (`dispatch` 57, `callback` 2). All 58 already carried an unresolved `dep:` class, so a reason-scoped `deny Unknown[dispatch]` there was already refused (exit 2) or 1; it moves 2 → 1 or stays 1, never 0 → 1.
    - The only loss is 5 `unknownWhy` tokens on swift-certificates rows that keep `Unknown`. One `dep:` key is
      respelled.
    - Kill switch: with `CANDOR_R1357_OFF=1`, d4920d1's build gave a corpus A/B of 0/0/0. On the final build,
      swift-numerics, swift-markdown and GRDB, scanned standalone, give the same `functions[]` as 0.40.15 byte
      for byte.

## [0.40.15] — 2026-10-22

- **Version-only cut to keep the family on one build line — no change to candor-swift since 0.40.14.** Only the
  engine's version string moves. The family fixes in this cut: candor-java brings back R1235 with the R1239 union-reason chain and fixes R1337 (a cause-message constructor no longer charges every project `getMessage`); candor-rust closes the R1265/R1319 dispatch silences, R1347 (a projection receiver, an aliased local trait, a std-supertrait member) and hedges R1324 (a union entry whose contributor dispatches further).

## [0.40.14] — 2026-10-21

- **⚠ A derived comparison now reaches the type's declared `==`/`<` (SOUNDNESS R1251).** Bare `a != b`, `a > b`,
  `a <= b`, `a >= b`, `a..<b` and `a...b` over a type that declares its own `==` or `<` read pure: the operator was
  edged by its spelled name (`T.!=`, a unit that does not exist) and the witness edge skipped the type because it
  declared the witness. `hasher.combine(x)` took the same skip past `x`'s `hash(into:)`. Each now charges the
  witness the stdlib default runs (executed on a fixture: every new charge writes a file). A type with an operator
  of its OWN by the spelled name that takes the type on BOTH sides — a member, one inherited from a superclass, a
  free overload, or one in an unconstrained protocol extension the type conforms to — runs that one and is not
  charged the witness; this removes one fabrication (`Sub != Sub` charged `Base.==` when `Base` declares `!=`).
  Gates can go 0→1. `CANDOR_R1251_OFF=1` restores the previous behaviour.
- **⚠ An operator with a different right-hand type no longer stands in for the witness (SOUNDNESS R1270, R1259).**
  The first cut of R1251 recorded an "owner" from the operator's NAME, so `static func != (lhs: S, rhs: Int)`, a
  free `func != (S, String)`, a generic `!= <T: BinaryInteger>(S, T)` or a superclass's `!= (Base, Int)` made
  `S != S` read pure — including where 0.40.13 charged the synthesized field `==` (executed: it runs). Ownership now
  needs both operands to be the type (`Self` or its name, `?` allowed), no generic parameter or `where` clause of
  the operator's own or its extension's. The same reading closes R1251's residual (a type DECLARING `<`/`==` plus a
  different-right-hand `>`/`!=`) and the witness side: a type whose only declared `==`/`<` takes a foreign operand
  keeps that edge AND is walked as synthesized. An operator in an unconstrained PROTOCOL EXTENSION the
  (non-generic) type conforms to now answers instead of the witness, removing an over-charge (R1259: `TP > TP`
  charged `TP.<`, which never runs). A shared simple name no longer lends a nested type its namesake's operator.
  Gates go 0→1 on the silent shapes and 1→0 on R1259. `CANDOR_R1270_OFF=1` restores the first cut.
- **⚠ An enum's synthesized `==`/`<`/`hash` compares its PAYLOADS (SOUNDNESS R1272).** The witness walk visited a
  synthesized type's stored properties and never an enum's associated values, so `.one(a) < .one(b)` over
  `case one(Cmp)` read pure while `Cmp.<` ran (executed). Payload types are now walked, except a generic
  parameter of the enum or an enclosing type. Gates can go 0→1. `CANDOR_R1272_OFF=1` restores the previous walk.
- **A policy file's byte-order mark is handled by the parser, not by Foundation (SOUNDNESS R1224).** A U+FEFF at
  byte offset 0 is stripped before the lines are split; anywhere else it is a token character and its line is
  ignored (disclosed). Every policy reader (`--policy` on a scan, `gate --report`, `fix`/`fix-gate`, `parsepolicy`,
  the out-of-scope peek) now reads the bytes as written. Verdicts are unchanged on macOS, where Foundation already
  dropped a leading BOM; the rule no longer depends on the platform decoder.

## [0.40.13] — 2026-10-19

- **Version-only cut to keep the family on one build line — no change to candor-swift since 0.40.12.** The source is
  identical to the v0.40.12 tag (`06d9e98`); only the engine's version string move.
  The family fixes in this cut: candor-rust closes silent under-reports in candor-scan where a trait in scope beats
  the inherent method a call resolved to (R1202, R1206), on local and reference receivers and overriding blanket impls
  (R1207–R1209), and three `cargo candor` baseline holes that let `guard` pass a real regression (R1213–R1215);
  candor-java decides `equals`/`hashCode`/`toString`/`compareTo` on an `Object` from its producers, so effectful
  overrides past the twelve-override bound, string concatenation and `Map.entry(...).hashCode()` are charged (R1201,
  R1203–R1205, R1217).

## [0.40.12] — 2026-10-16

- **Version-only cut to keep the family on one build line — no change to candor-swift since 0.40.11.** The source is
  identical to the v0.40.11 tag (`cc7431d`) apart from the engine's version string, so its reports are unchanged.
  candor-rust closes silent under-reports in candor-scan: a macro-made operator impl no longer takes the call edge
  from a hand-written one (R1180, so bigdecimal's operator code gets its real edges back), a macro-made
  compound-assignment impl gets a unit (R1182), and a value handed to a chained dependency's bit-operator or
  conversion body is disclosed (R1181, R1186, R1196, R1197). candor-java charges a comparator where a sorted
  container or a sort runs it and follows more ordering shapes (R1184, R1188, R1189, R1195, R1198), and discloses as
  `Unknown` a framework member its generated table cannot vouch for (R1193). candor-spec carries the register only
  (`SPEC.md` and `conformance/` are unchanged since 0.40.11).


## [0.40.11] — 2026-10-15

**A 0.40.10 report could differ between two identical runs on the same project.** Which `==`/`<`/`hash` witnesses a
comparison reached depended on Swift's per-process `Dictionary` seed, so on some projects (measured: wikipedia-ios
and iina, 2 distinct reports in 10 identical runs each) a gate or a baseline diff could change verdict with no change
to the code. 0.40.11 gives byte-identical reports run to run (R1175). The other entries close **silent
under-reports**: an effectful `==`/`hash`/`isEqual` that a comparison really runs — more than 32 types deep, through an
`NSObject` subclass's `isEqual` override, or through one of five in-package generic spellings — was missing from the
caller's row. Each was filed from a fixture that was executed and performed the effect while the report omitted it.
SOUNDNESS R1175, R1176 and R1185 close here.

- ⚠ **Gates that change verdict on real code.** Measured against the published 0.40.10 binary over the 73-project
  corpus, standalone, and over 27 consumers with their dependencies chained (`bin/corpus-ab.py`). Each gate is
  scoped to the function named. No corpus row gains a concrete effect, so **no `deny <E>` gate on a concrete effect
  moves**; the R1175/R1176 fixtures are where `deny Fs` goes from pass to fail. `deny Unknown` now **fails where
  0.40.10 passed** over functions whose comparison now reaches a user witness that already discloses `Unknown`
  (39 rows standalone and 31 chained, plus 19 and 9 protocol interface-union rows):
  - periphery's `SourceGraph.add`, `markRetained`, `isEquatable`, `isHashable`, `inheritedDeclarations` and
    `inheritedTypeReferences`, and the mutators and retainers that call them; SwiftSoup's
    `Element.isHotAttributeKey`, `ensureDynamicAttributeValueIndexKey`, `markAttributeValueQueryIndexDirty(_)` and
    `HtmlTreeBuilder.removeFromActiveFormattingElements`; swift-package-manager's `Environment` initialisers, `index`
    and subscript, `gitNetworkTimeoutOverrides` and `SwiftBuildSystemMessageHandler.EmittedTasks.insert`/`contains`;
    Carthage's `DependencyGraph.addNode(DependencyNode)`, `orderedNodes`, `updateEdges` and
    `FetchCache.needsFetch`/`updateLastFetchTime`; vapor's `ContentConfiguration.default` and `use`; Sourcery's
    `Protocol.hash`; CodeEdit's `ProjectNavigatorViewController.outlineViewItemDidCollapse`; NetNewsWire's
    `SidebarOutlineDataSource.commonAccountsFor`; SwiftFormat's `FormatString.cast`.

  **Nothing passes where 0.40.10 failed**: no row is removed and no concrete effect or `Unknown` is lost in either
  arm. Counts, standalone: ADDED 45, REMOVED 0, CHANGED 1,344; chained: ADDED 23, REMOVED 0, CHANGED 291. Because the
  0.40.10 side of this comparison is itself one of its possible reports, a project it reported nondeterministically
  can show a different 0.40.10 verdict on a re-run; the 0.40.11 side cannot. Five sampled gates were re-run on the
  published binary and on this release's build: `deny Unknown` over periphery's `SourceGraph.isEquatable`, Carthage's
  `DependencyGraph.addNode(DependencyNode)` and SwiftSoup's `Element.markAttributeValueQueryIndexDirty(_)` pass on
  0.40.10 and fail now; over swift-package-manager's `gitNetworkTimeoutOverrides` it goes from exit 2 (incomplete) to
  exit 1; `deny Fs Net DependencyGraph.addNode` passes on both.

- **⚠ The report no longer differs between identical runs, and the comparison-witness walk is complete
  (SOUNDNESS R1175).** The walk from a compared type to the `==`/`<`/`hash` witnesses it runs stopped after 32
  types and visited each type's stored properties in `Dictionary` order, which Swift seeds per process. So the set
  of witnesses reached changed from run to run (published 0.40.10: wikipedia-ios 2 distinct reports in 10 identical
  runs, iina 2 in 10; every other corpus project stable), and a witness more than 32 types deep was never reached
  (executed: a synthesized `==` 34 types down writes a file; the release read `[]`, `deny Fs` 0 → 1 now). The walk is
  now uncapped (its `seen` set bounds it) and visited in sorted order: 10 of 10 identical runs give byte-identical
  reports on both projects, and three full-corpus runs (73 projects, 219 files) are byte-identical.
  **And a CLASS is no longer walked into its stored properties** — a class has no synthesized `==` or `hash`, so the
  walk fabricated edges (`self == other` in a view controller reached `WMFProject.==`, the edge that came and went).
  A class operand now reaches the `static func ==` its local hierarchy declares and any `isEqual(_:)` / `hash`
  override in the hierarchy (dynamic dispatch), which also closes a silence: an `NSObject` subclass's effectful
  `isEqual` override run by `==` was absent (executed, `deny Fs` 0 → 1). Kill switches: `CANDOR_R1175_OFF=1`
  (both halves), `CANDOR_R1175C_OFF=1` (the class half).
- **⚠ Five in-package spellings of a comparison now reach the user witness they run (SOUNDNESS R1176).** Each was
  ABSENT over an effectful `==`/`hash` (executed): `[T] == [T]` inside a generic the caller instantiates; `Set(xs)`;
  a generic instantiated with a type whose witness is SYNTHESIZED (`Wrap { var n: Noisy }`); a method of a generic
  TYPE (`GBox<Noisy>().add(x)` running `items.contains(x)`), including through `self` and through another generic
  type's field; and an unannotated `var s = Set<Noisy>()` (or `[Noisy]()`, `[K: V]()`, an array literal of one
  constructed type). Resolved per call site from what the argument or receiver is written as — never a union over
  the package. Corpus (73 projects) vs 0.40.10: no row lost a concrete effect or an `Unknown`, no row removed,
  ~1,250 new witness edges, 0 rows gained a concrete effect, 58 rows newly carry `Unknown` reached through a real
  witness that already discloses (0.04%). Kill switch: `CANDOR_R1176_OFF=1`.

## [0.40.10] — 2026-10-14

- **⚠ A user `Equatable` / `Comparable` / `Hashable` witness handed to a CHAINED package is now disclosed
  (SOUNDNESS R974 (a)).** A dependency's `func same<T: Equatable>(_ a: T, _ b: T) -> Bool { a == b }` runs the
  caller's `==`, and its report cannot say so (the row is pure; ⟨0.39⟩ `dispatchesOn` has no spelling for a
  stdlib-owned requirement), so `same(Noisy(), Noisy())` read ABSENT under chaining while it wrote a file
  (executed). A call that reaches a chained package now adds `Unknown`
  (`dispatch:<Equatable|Comparable|Hashable>.<witness> witness passed to a chained package`) where an argument
  carries a hand-written witness — its own type, a written generic argument, an array/dictionary literal's
  elements, or a synthesized conformance's stored properties — that can do anything. A disclosure, not a
  charge: `deny Fs Unknown` moves, `deny Fs` does not. A pure witness costs nothing; an unchained scan is
  unchanged (it already names the dependency `invisible`). Over-discloses on a chained generic that never
  compares its argument (nothing on the wire says it does not). `CANDOR_R974A_OFF=1` restores the old
  behaviour. Chained corpus A/B against 0.40.9 (27 consumers): 9 rows gained a reason on a row that already
  carried `Unknown`, 0 effects added or lost, 0 gate flips; standalone (73 packages): unchanged.

## [0.40.9] — 2026-10-13

- **Version-only cut to keep the family on one build line — no change to candor-swift since 0.40.8.** The
  source is identical to the v0.40.8 tag (`a0fadfd`); only the engine's version constant moves. candor-rust carries scan-only fixes that close silent under-reports (operators reached through a cast,
  a reference-to-primitive impl or a macro-made impl; glob-imported types; a bin calling its own library;
  `macro_rules!` names defined twice; `pub` trait default bodies; R1150–R1157, R1159–R1162) and drops the
  `Rand` charge on `getrandom::Error`'s methods, and candor-spec carries the register only (`SPEC.md` and
  `conformance/` are unchanged since 0.40.8).


## [0.40.8] — 2026-10-13

- **Version-only cut to keep the family on one build line — no change to candor-swift since 0.40.7.** The
  source is identical to the v0.40.7 tag (`4647d39`); only the engine's version constant moves. candor-rust
  carries scan-only operator, comparison, macro-expansion and parameter-typing fixes (R1130, R1131, R1136,
  R1137, R1139–R1146, R1149), and candor-spec carries the register only (`SPEC.md` and `conformance/` are
  unchanged since 0.40.7).

## [0.40.7] — 2026-10-12

- **Version-only cut to keep the family on one build line — no change to candor-swift since 0.40.6.** The
  source is identical to the v0.40.6 tag (`768fd85`); only the engine's version constant moves. candor-rust
  carries the scan-only drop-glue and comparison fixes (R198, R200/R1121, R201, R209, R323, R1111, R1120,
  R1122–R1125, R1127, R1129, R1134 and R1128's derive route), and candor-spec carries the register only
  (`SPEC.md` is unchanged since 0.40.6).


## [0.40.6] — 2026-10-11

### ⚠ A type conforming to a protocol only through a refining protocol is an implementor of it (SOUNDNESS R1109)

`struct Deep: Recurring` with `protocol Recurring: Inline` implements `Inline`'s requirements, so `x.text` on an
`x: any Inline` (or a `T: Inline`) holding a `Deep` runs `Deep.text`. The protocol CHA only knew the types that
spell `: Inline`, so `Deep` was in no implementor set — not the in-scan dispatch, and not the published
`interfaceUnion` entry a chained consumer joins. Now both cover conformers of every refining protocol (and
their subclasses), plus a refining protocol's extension default where some conformer of it declares no witness
of its own; a local protocol refined but conformed to by nobody directly (`PlainTextConvertibleMarkup`) now gets
its entry. Requirements only: an extension-only member is still dispatched statically. Kill switch
`CANDOR_R1109_OFF`.

Found adjudicating R1105's `interfaceUnion` removals (R1108): swift-markdown `InlineMarkup.plainText` lost
`Unknown` in 0.40.5 while `Emphasis`/`Strong`/`Strikethrough` (via `RecurringInlineMarkup`) still carry it, so a
consumer's `deny Unknown` over `m.plainText` passed. Pre-existing; in 0.40.4 the direct conformers' R1105
over-charges hid it. Executed fixture: `show(_ x: any Inline) { x.text }` over `Deep()` writes a file; the
chained `deny Fs show` went 1 → 0 from 0.40.4 to 0.40.5 and is 1 again here. Corpus A/B vs published 0.40.5
(73 packages): REMOVED 0, no value lost at any join key, 2,554 inferred values added on real rows (1,752 rows
pure → concrete) and 913 union entries added; every one of the 8,767 new dispatch edges is a declared
refining conformer or refining default of a protocol whose requirement it is (independent source parse).

## [0.40.5] — 2026-10-11

### ⚠ Fixed — SOUNDNESS R1101: two shapes crashed the whole scan (no report; 4 of 73 census packages could not be gated)

- An alias cycle through the scan's own module (`public typealias Out = Kit.Out` in module `Kit`; xcodes'
  `typealias ProcessOutput = XcodesKit.ProcessOutput`) recursed `canonicalTypeRef` without bound — SIGSEGV on
  hummingbird, SwiftFormat and xcodes. A spelling already being resolved on the stack now answers "not local".
- A free operator whose NAME is dots (`func .. (…)`, swift-case-paths) made the return-declaration key `..`,
  read as `Owner.name` and force-unwrapped — SIGTRAP. An owner key now starts with an identifier.
- Census: 69/73 → 73/73 packages scan (4,473 rows in the four that crashed).

### ⚠ Fixed — SOUNDNESS R1102: a refusal's marker went into the scanned tree, not the `--out` prefix

The ⟨0.32⟩ marker latch was first-writer-wins over the default prefix and `--out`, so `candor-swift <dir> --out p`
wrote `<dir>/.candor/report.refused.json` and left `p` unmarked. A NAMED prefix now outranks the default, in either
argv order. (smoke's `--out` arming row and one config test now exclude the marker from their report globs.)

### ⚠ Fixed — SOUNDNESS R1104: an unfetched dependency's types read silently pure; a stored-field argument was misattributed

- With `.build/checkouts` absent, a member call on a dependency's type (`storage.coins.append(x)` on an
  `OrderedSet`) read `[]` with no `invisible` (executed: it runs a user `hash(into:)` that writes a file); the same
  tree with checkouts carried `invisible: [OrderedCollections]`. R1066's question is now answered for a manifest-
  declared dependency with no readable sources, for a receiver type that is not this scan's, not a generic
  parameter and not in the generated platform tables. Non-gating (R133). Kill switch `CANDOR_R1104_OFF`.
- A stored field passed as an argument (`h.combine(k)`) was recorded as a bare-name reference and, resolving to no
  function, named every uncovered import as `invisible`. It is `self.k`.
- Census A/B: `invisible` added on 866 existing rows + 288 new invisible-only rows; 0 gate flips by construction.

### ⚠ Fixed — SOUNDNESS R1105/R1106: a READ was charged the property's observers and setter (removal direction)

- One accessor unit held get, set, willSet and didSet, and every reference edged all of it: Whisky `Bottle.<` was
  charged `didSet { saveSettings() }`'s Fs, Ice `Hotkey.==`/`hash` Clock, TCA `PresentationState.hash` its setter's
  Rand (all executed pure). The union unit `T.p` is unchanged (writers and dependents join on it); the getter-side
  bodies are also collected as `T.p.<get>`, and a reference in a position that can only READ edges that (nothing,
  for observers on a stored property). Any assignment / compound / `&` / tuple target, a custom or postfix
  operator, or a method through the chain that may be `mutating` (any `mutating` name in the scan or the generated
  `STDLIB_MUTATING_MEMBERS`; an unknown or guessed receiver) keeps the union. 25 executed shapes in the tests.
- (c) A bare FIELD name read as a same-named global (`hasher.combine(package)` → a manifest fixture's
  `let package = Package(…)`, Env; SwiftSoup's `start` → a script's `let start = DispatchTime.now()`, Clock); and the
  synthesized-witness walk entered a type merely EXTENDED here and its computed properties (vapor
  `self.type.hash(into:)` on a `String` → `URLQueryFragment.hash`).
- Kill switches `CANDOR_R1105_OFF` (getter view), `CANDOR_R1105C_OFF` (field shadow), `CANDOR_R1105W_OFF` (walk).
- Census A/B vs published 0.40.4 (69 packages comparable): rows losing a concrete effect 2,306 (getter view) +
  1,497 (field shadow) + 14 (walk), every one restored by its own kill switch; 0 unexplained concrete or `Unknown`
  losses; 0 charges added outside the new `<get>` rows. The read classifier's method rule was calibrated with a
  seeded defect (`CANDOR_R1105_SEED`): an independent per-repo source check finds 273 mutating-method reads in the
  seeded arm and 0 in the real one.

### ⚠ Fixed — the R1105/R1106 removals were independently audited, and the three losses the audit found are closed (SOUNDNESS R1099, R1100, R1107)

Because R1105/R1106 REMOVE charges, the removals were audited by an independent SwiftSyntax checker that shares no
engine code (seeded, and shown to fire before it was trusted). It confirmed 2,190 of 2,212 getter-view and 1,090 of
1,095 field-shadow unit removals, a stratified sample was correct 69 of 70, and 17 `invisible` losses the lane's own
accounting had left unexplained were explained as false disclosures. The removals it did NOT confirm were
three real losses, each now fixed and executed:

- **R1099 — the getter view is per QUALIFIED NAME (a regression R1105 introduced in this release cycle; it never
  shipped).** A static member sharing a name with an instance `get/set` or `didSet` property (`static var flag { … }`
  / `static let name = …` beside `var flag { get set }`) was reachable by no read: the `.<get>` copy held only the
  setter-side binding's getter. Executed `Fs`, reported absent (SwiftyJSON `JSON.nullJSON`, wikipedia-ios
  `WMFDailyTopReadNotificationDataController.shared`). Kill switch `CANDOR_R1105Q_OFF`.
- **R1100 — a projected binding `$model.flag` is a write of `flag`.** SwiftUI runs the binding's setter, and with it
  the property's setter and observers; the spelling was edged nowhere. 0.40.4 covered it only through the union edge
  of separate plain reads, so R1105's narrowing would have exposed it (wikipedia-ios
  `WMFDeveloperSettingsView.body` lost `Rand`/`Net`/`Db`). Kill switch `CANDOR_R1105B_OFF`.
- **R1107 — an implicit-`self` call dispatches to subclass overrides**, as `self.m()` already did: only a class
  declared in the scan, only a declared `override` of matching arity, never `super.`, never a protocol extension.
  PRE-EXISTING: executed silent on published 0.40.4 as well (iina `SidebarViewController.viewDidLoad` lost
  `Env`/`Clock`/`Rand`). Kill switch `CANDOR_R1105D_OFF`.

Each fix's corpus A/B against the pre-audit engine (`71d15d7`), 73 packages: REMOVED 0. Still OPEN: 71 (row, effect) removals
on `interfaceUnion` rows the audit could not adjudicate (SOUNDNESS R1108, direction unsettled; no executed silent
instance is known).

## [0.40.4] — 2026-10-10

### ⚠ Fixed — SOUNDNESS R1086: R1081's operator admission refused a real overload on less than proof (a v0.40.3 regression)

Executed (`swiftagent-v045/fx/r1081d`), both silent on v0.40.3 and charged on v0.40.2:
- `f + f.name`, with `name` inherited from a DEPENDENCY's class: the operand's type is a `rootOf` guess (the outer
  base `Foo`, kept through an unexplained hop), and `Foo.+(Foo, String)` was refused because "`Foo` is not `String`".
  An operator call now records which operand types are guesses (an unexplained hop, a singleton-convention local),
  and the admission reads a guessed operand as untyped. The type itself is still recorded, so the overload match and
  the caller-witness answering are unchanged.
- `x + "https://…"` with `extension URL: @retroactive ExpressibleByStringLiteral` in an imported package binds
  `static func + (a: Self, b: URL)`. A literal now proves a PLATFORM parameter type unbindable only where every
  non-platform module the caller's file imports (with its re-exports) has readable sources, none of which extends
  that type with a conformance; otherwise the edge is kept, as v0.40.2 kept it.
- `deny Fs viaHop` / `deny Fs viaLiteral` 0 → 1. Kill switch `CANDOR_R1086_OFF`.
- Isolated corpus A/B (kill switch off vs on, 16 packages, reach 3,808): REMOVED 0, no concrete effect lost, bucket 2
  = 3 rows (vapor's `a.isFailure || b.isFailure` now unions its local `||(Validator, Validator)` overloads, as v0.40.2
  did); `invisible` lost on 29 vapor rows whose inferred set is unchanged, all from two calls traced in source —
  `self.path + route.path` and `self.codingPath + [key]`, stdlib `Array.+` — whose refused operator had left them
  unresolved and file-attributed to `RoutingKit` / `HTTPTypes`.
- NOT changed, and why: ordinary method-overload narrowing also reads a guessed argument type. Masking it there too
  was measured and reintroduced union fabrications (`BigString.UnicodeScalarView.init(stringLiteral:)` charged
  `Rand`), so it is left as the release has it.

R1073's `droppedMember` fence now has a one-variable fixture (`fx/r1073`, executed): with the fence deleted, a unit
whose only disclosure was the operator hedge (`dispatch:Prim.%`) beside a dropped, effectful member call went ABSENT.

### ⚠ Fixed — SOUNDNESS R1071 (residual): an extension of a platform PROTOCOL reaches a standard-library receiver

Executed (`swiftagent-v045/fx/r1071`, `fx/exec1`): a dependency's `extension Sequence { public func stampAll() }`
(a file write) called as `a.stampAll()` on `a: [Int]` was ABSENT standalone, ABSENT chained on the dependency's report
(which carries `Sequence.stampAll` `['Fs']`), and ABSENT one package further downstream — every `deny Fs` /
`deny Fs Unknown` exited 0 and the built program wrote the file. The same shape inside ONE package was absent too, for
every stdlib receiver (`[Int]`, `Set`, `String`, `Data`, `Range`, a literal, `<S: Sequence>`, `some Collection`, a
computed property, the implicit-self call in `extension Array`): R889 had closed only a PROJECT-type receiver, and
nothing knew that `Array` is a `Sequence` because only the platform says so.

- The conformances are DERIVED, not listed: `tools/gen-stdlib-conformances.py` reads the SDK's module interfaces
  (Swift, _Concurrency, _StringProcessing, Foundation, Dispatch) into `StdlibConformances.swift` — every public
  type's and protocol's conformances (conditional ones included: "may conform") plus every platform member's
  argument labels. `--check` reports drift against a new SDK.
- A member call (or property read) whose leaf some extension of a platform protocol provides — in this scan, in a
  chained report, or in an imported dependency's readable sources — is answered from the receiver's type as the
  source states it: CONFORMS → resolved (an edge to this scan's body, the chained entry joined, the unchained
  dependency named `invisible`); provably does NOT (a platform type the interfaces declare without it) → nothing;
  UNSTATED (no type, a type the platform does not declare, a protocol a conformer may extend past) → disclosed,
  `Unknown[dispatch:<P>.<member>]`, only where the extension's body can do anything (a pure helper costs nothing).
- A concrete type's own member wins (Swift's rule). The extension member is admitted only where the call's argument
  LABELS can call it (`b.append(1)` is not `append(contentsOf:)`), and a call whose labels the platform's own
  same-named member also takes (`b.append(contentsOf: [1])`) is never RESOLVED to the extension — argument types this
  engine does not have decide it — only disclosed.
- Kill switch `CANDOR_R1071P_OFF` (byte-identical to the release on the 16-package corpus). Probe `CANDOR_R1071_PROBE`.
- Corpus A/B vs the published v0.40.3 (16 packages, 29,933 post rows; reach 2,368): REMOVED 0, no element lost in any
  field (partition calibrated by a seeded loss), bucket 3 (concrete effect lost) 0, bucket 1 0, bucket 2 (absent/pure →
  `Unknown` only) 219 = 0.73% — a disclosure-adding change under the lower band; every new reason is
  `dispatch:<platform protocol>.<member>`. A first cut that resolved by name alone charged `Db` on 24 GRDB rows through
  `RangeReplaceableCollection.append(contentsOf: some Cursor)` on plain `Array.append` — the label and platform-member
  rules above are that measurement.

## [0.40.3] — 2026-10-09

- **Build fix (no behaviour change):** R1081's answered-flag is held in a reference box. CI's `swift:6.1` toolchain proved the old captured `var`'s `if` always-false and `-warnings-as-errors` failed the build; the local 6.4 toolchain did not warn.

### ⚠ Fixed — SOUNDNESS R1081: an operator call reaches a project overload only where its operands could bind

Executed: with `extension Int: Shadow` and `extension Shadow { static func + (a: Self, b: String) -> Self }` (a file
write), `(x + 1) * 2 - x / 3` on an `Int` was charged `Fs` — an integer literal cannot bind a `String` parameter
(no write). A binary-operator call now refuses a project overload only on PROOF per operand: a literal whose kind a
PLATFORM parameter type cannot take, or a concretely typed operand that is neither the parameter's concrete type nor a
recorded subtype (type parameters, protocols, typealias names, nested spellings and untyped operands prove nothing and
keep the edge, so an undecidable call never turns silent; `Double`/`CGFloat` convert). A refused operator on a stdlib
scalar is the stdlib's own and is answered without a hedge, as the release answered it. Kept, executed: `x + "s"`,
`x + s` (`s: String`), `x + g()` (operand untyped). And `5 + "s"` — two literals of different kinds, which the release
never recorded at all (ABSENT over a write) — now takes the literals' default types and is charged. Kill switch
`CANDOR_R1081_OFF`.

### ⚠ Fixed — SOUNDNESS R1073: stdlib operators on an `Int` are not hedged through a local protocol it is extended to

`extension Int: AtomicPrimitive {}` over swift-nio's own `protocol AtomicPrimitive` left that protocol among `Int`'s
"external" supertypes (`localTypes` holds a protocol only once something extends it), so every stdlib operator on a
typed `Int` — `x % y`, `a == b`, `i &+ 1` — was disclosed `Unknown[dispatch:AtomicPrimitive.%]`, over 1,300 reasons
in swift-nio. The hedge is withdrawn only for an OPERATOR on a stdlib scalar (`Int`…`UInt64`, `Double`, `Float`,
`Bool`, `CGFloat`) the scan does not declare, through a local protocol that neither requires nor provides that
operator, where no imported module's readable sources add that operator in an extension of the type, and where the
unit dropped no member call (the hedge was the only disclosure standing in front of 12 such swift-nio rows). A local
protocol that inherits a non-platform external protocol is replaced by that ancestor, so its hedge stays. It never
adds a hedge the release did not have. Kept, executed: a user-declared effectful operator witness on `Int`, a
protocol-typed operator dispatch, a protocol-extension operator reached through the concrete `Int`, a dependency's
operator extension on `Int`, and an unbounded protocol dispatch's `Unknown`. Kill switch `CANDOR_R1073_OFF`.

### ⚠ Fixed — SOUNDNESS R1072: a dependency's generic types are read from its own sources, so the hop is RESOLVED

Executed: `func viaParam(_ b: Box<E>) { b.get().go() }` with `Box<V>` declared by a dependency ran `E.go` (a file
write); R1066 disclosed it as `Unknown`, and a bare `deny Fs viaParam` still exited 0. Where the dependency's
sources are readable (resolved checkouts, a path dependency), the R1044 instantiation collector now runs over them
and its facts — parameter order, which member or field is which parameter, the inits — are offered to the files
that import that module. `get()` is `E` and `E.go` is charged: `deny Fs` 0 → 1 on the parameter, constructor,
module-qualified (`Iface.Box<E>`), nested and `Pair(…).second()` spellings, chained or not. A local type keeps its
own reading (a name the scan declares never takes a dependency's facts); a name two imported dependency modules
both declare answers nothing. A receiver whose instantiation is read now answers BEFORE the leaf-keyed `returns`
index: a local `Holder.get() -> P` had typed every `.get()` as `P`, which silently hid the hop. Kill switch
`CANDOR_R1072_OFF`.

### ⚠ Fixed — SOUNDNESS R1071: a dependency's public extension member on a platform type is attributed

Executed: `d.stamp()` where the dependency declares `extension Date { public func stamp() }` read `inferred: []`
with no `invisible`. The dependency's readable sources are now read for the PUBLIC members its top-level extensions
declare, and such a call carries `invisible: [<module>]`. Platform members no dependency declares
(`addingTimeInterval`, `base64EncodedString`) are not attributed. Kill switch `CANDOR_R1071_OFF`.

### ⚠ Fixed — SOUNDNESS R1044 (nested residual): a nested instantiation of a local generic type is read at every level

Executed: `Box(v: Box(v: E())).get().get().go()` ran `E.go` (a file write) while the row was ABSENT — `deny Fs` and
`deny Fs Unknown` exit 0. The residual fix read a value's generic arguments as bare names, so the inner `Box(v: E())`
was a `Box` with no arguments and the second `.get()` answered nothing. Each argument now carries its own arguments
(constructor, written specialisation, annotation, parameter type), and a member or field typed by a generic parameter
yields that argument with them. Ten spellings flip `deny Fs` 0 → 1 (`.get().get()`, `.v.v`, `.get().v`, let-bound,
annotated, specialised, parameter `Box<Box<E>>`, `Pair(…).second().get()`, three levels, an inner `let`); the pure
nested instantiation, the other pair position and a generic-parameter argument shadowing a local type name stay
uncharged. Kill switch `CANDOR_R1044N_OFF`.

### ⚠ Fixed — SOUNDNESS R1066: a member call on a receiver a blind dependency's own sources declare is attributed

Executed: `func midBoxParam(_ b: Box<E>) { b.get().go() }`, with `Box` declared by an uncovered dependency, read
`inferred: []` with no `invisible`; a consumer chaining this report joined the floor key `Iface#Box.get`, found the
dependency's pure `get`, and `deny Fs Unknown` exited 0 over a call that runs `E.go`. A member call whose receiver
type a blind dependency module (or one it re-exports) declares `public`/`open` in its readable sources now carries
`invisible: [<module>]`, and the instance hop after it (`.get().go()`, next leaf declared by a local type) discloses
`Unknown[dispatch:untyped cross-package receiver]` in a standalone scan as the chained scan already did. Downstream
`deny Fs Unknown appBox` 0 → 1. Ownership is read from the dependency's SOURCES, not from the ⟨0.39⟩ `dispatchesOn`
key, which stays as published: the key is also published for platform receivers (`Iface#Date.addingTimeInterval`),
but where the dependency extends the platform type (`extension Date { func stamp() }`) the same spelling is the only
route of the member's effect to a downstream consumer (measured: stripping it removed `Fs`). Platform receivers no
dependency declares (`Date`, `Data`, `Encoder`, `FileHandle`, `URL`, `NSPasteboard`) are not attributed. Kill switch
`CANDOR_R1066_OFF`.

## [0.40.2] — 2026-10-09

### ⚠ Fixed — SOUNDNESS R705 (unchained arm): an erased dispatch over an uncovered dependency's protocol discloses

Executed: a local `Mine: Sink` (where `Sink` is an UNCHAINED dependency's protocol) deleted a file through
`viaGen<T: Sink>` / `viaSome(_: some Sink)`, and the rows read `inferred: []` with only `invisible: [Iface]` — `deny Fs
Unknown viaGen` exit 0 — while the count-0 chained arm and the one-tree arm both disclose `Unknown` +
`dispatch:Sink.emit`. The κ ledger's `invisible` names the module that DECLARES the abstraction; the witness the
caller passes may be local, so it is not the disclosure R705 assumed. Now disclosed, fenced as R706's residual is: the
file's ONE dependency module, uncovered, and not a platform/stdlib protocol (`some Encoder` stays unhedged). A wider
fence (any blind import) measured 7 false rows over platform protocols and 0 true ones and was not taken. Gate
`deny Fs Unknown viaGen` 0 → 1. Kill switch `CANDOR_R705U_OFF`.

### ⚠ Fixed — SOUNDNESS R1065: an instance member's result on a dependency's type is asked, not dropped

Executed: `Box(v: E()).get().go()`, `b.get().go()` (`b: Box<E>`) and `Ref(E()).get().go()` over a CHAINED
dependency's generic type deleted a file while the row read `inferred: []` with no disclosure — `deny Fs Unknown`
exit 0 — although the field spelling `.v.go()` already disclosed `Unknown[dispatch:untyped cross-package receiver]`.
The receiver of `get` is a value of a type this scan neither declares nor extends, so `rootOf` could not type the
result and the call was dropped. It now emits the same `<untyped>.` marker the bare and static factory spellings do,
keyed `<Type>.<member>`: a `typeSurface.returns` hit resolves it (`Cli().mk().run()` → `Env`, silent on v0.40.1),
and a miss on a type a chained report names discloses — bounded to a next-member leaf a local type declares or a
chained package publishes, so `dep.label().uppercased()` (a platform-only leaf) is not hedged. `deny Fs Unknown
viaDepBoxGet` 0 → 1; `deny Env` on the concrete-return spelling 0 → 1. Kill switch `CANDOR_R1065_OFF`. A RESOLUTION
of the generic case needs the producer to publish a member's return as a generic-parameter position (a wire rung).

### ⚠ Fixed — SOUNDNESS R1048 residual: a caller-witness argument is aligned by LABEL, not by position

Executed: `iterL(seq: Loud())` (a generic `<S: Sequence>` parameter iterated by a project function), the same through
a skipped defaulted parameter, `iterIO(&l)` / `iterLIO(seq: &l)` (`inout`), `eqL(lhs: Noisy(), rhs: Noisy())` (R951's
comparison witness), a labelled forward through another generic (R974 (c)) and a labelled member call were all ABSENT
while the program deleted a file through the custom `next()` / `==`; `deny Fs viaLabelled` exit 0. The requirement
`<idx>:<req>` names the callee's PARAMETER index and was answered from the call's ARGUMENT position, which agree only
on a fully positional call (`argTypes` is blanked once any argument is labelled, and `&x` was never typed). The
argument is now aligned to the callee's declared labels (Swift's rule: in order, a defaulted parameter may be
skipped); declarations that fit the labels but place the parameter differently answer nothing. The positional
answer is kept unchanged as the floor. Gate `deny Fs viaLabelled` 0 → 1. Kill switch `CANDOR_R1048L_OFF`.

### ⚠ Fixed — SOUNDNESS R1044 residual: a member typed by its owner's generic parameter is the receiver's argument

Executed: `Box(v: E()).get().go()` with `struct Box<V> { let v: V; func get() -> V }` and `E.go` deleting a file was
ABSENT, `deny Fs` exit 0 — and so were `.v.go()`, `let b = Box(v: E()); b.get().go()`, `Box<E>(…)`, `let b: Box<E>`,
`getOpt()?.go()`, an explicit `init(_ v: V)`, the second parameter of `Pair<A, B>`, a factory `-> Box<E>`, and a
parameter `_ b: Box<E>`. A value of a local generic type was typed by its bare name, so `-> V` / `: V` answered
nothing (R1010). The value's generic arguments are now read off the expression that made it — a written
specialisation, the constructor's arguments aligned by label to an init (memberwise or explicit) whose parameter is
written as the type's generic parameter, a factory's written return type, or the one binding of a parameter or
local, or a stored field whose type writes them (`let b: Box<E>`) — and a member or field declared as one of the owner's parameters takes that argument. An argument spelled
with any generic parameter or associated-type name in the scan answers nothing (it names the declaration's
parameter, not a type; a measured mutant without that filter charged a local type of the same name). Gate
`deny Fs viaBoxGet` 0 → 1. Kill switch `CANDOR_R1044B_OFF`. Not covered: a dependency's generic type (the wire
carries no generic parameters; SOUNDNESS R1065 discloses it) and nested instantiations (`Box(v: Box(v: E())).get().get()`).
- Corpus A/B against the published v0.40.1 binary (23 standalone + 8 chained): REMOVED 0 rows, no concrete effect
  lost; standalone ADDED 6 / CHANGED 33, chained CHANGED 28. Every lost field value is accounted for in the commit.

## [0.40.1] — 2026-10-08

### ⚠ Fixed — SOUNDNESS R1048: a hand-written `next()` runs wherever the stdlib iterates the value

Executed: of nine spellings that run a custom `Sequence`'s `next()` (which deletes a file), only `for x in Loud()`
was charged. A generic `<S: Sequence>`, `some Sequence` or `any Sequence` parameter iterated by a project function,
`Loud().reduce`/`.map`/`.contains`, `Array(Loud())`, and `for x in coll` where `coll.makeIterator()` returns a
different iterator type were all ABSENT, `deny Fs` exit 0. `STD_PURE_PROTOCOLS` lists the iteration protocols as
resolved-pure for the synthesized-requirement FALLBACK only; SPEC §4 forbids extending that to iterators, and this
fix makes the engine's behaviour match. A caller-decided parameter records R951's caller-witness requirement
(`<idx>:#iter`), answered at each call site whose argument is a local iterable. Only members a type declares are
edged. Residual: an argument passed with a label or `inout` is not aligned to its parameter.
- Corpus A/B (one variable vs the previous commit; 23 standalone + 8 chained): REMOVED 0, no concrete effect added
  or lost, 1,457 / 1,211 reach hits. 44 standalone rows (0.17%; 57 entries) and 4 chained newly carry `Unknown`,
  each inherited through a real new iteration edge to a type whose own `makeIterator` already carried it.
- `CANDOR_R1048_OFF=1` restores the release.

### Fixed — SOUNDNESS R706 (residual): a member call through an explicit protocol spelling of a blind dependency is disclosed

`func f(_ s: any Sink) { s.emit() }`, `<T: Sink>` and `some Sink`, over a dependency module this scan does not
cover, read `inferred: []` with no `invisible` — chained-but-judged-nothing and unchained alike — where a FREE call
into the same module carries `invisible: [Iface]`. SPEC §2 requires `invisible` or `Unknown`, never silently pure.
Such a row now carries `invisible: [<the file's one dependency module>]`. It fires only when the owner is spelled
as a protocol, is not declared in this package, and is not a platform or stdlib protocol (`PLATFORM_PROTOCOL_NAMES`
and the stdlib lists): the reverted R548 widening tagged an `NSPasteboard` receiver, and this does not. Non-gating
by design. Corpus: REMOVED 0, REACH 0. README now documents `STD_PURE_PROTOCOLS` (SPEC §4 "MUST document which")
and R974 (a) as that permission exercised across a chain. `CANDOR_R706I_OFF=1` restores the release.

### ⚠ Fixed — SOUNDNESS R1032, R1044, R1045, R1046, R905 (residual): five returns and witnesses the stdlib or platform answers

Each was ABSENT on 0.40.0 over code that performs the effect (every fixture executed: the effectful arm deleted
its victim file, the control kept it), and each closes with a resolution, not a hedge.
- **R1032** — `xs.randomElement()`, `xs.shuffled()`, `xs.shuffle()` (and their `using:` forms) are `Rand`. κ keyed
  `Rand` on `<numeric>.random` only. Keyed on the member, so a literal, untyped or range receiver is covered; a type
  this scan declares its own `shuffle()` on keeps its own body.
- **R1044** — `func pick<T>(_ x: T) -> T` returns its ARGUMENT's type: `pick(E()).go()` resolves to `E.go`.
- **R1045** — `a.hash(into:)` / `h.combine(a)` on a generic parameter run the caller's `Hashable` witness (R951's
  mechanism, which reached it only through operators and container operations).
- **R1046** — an explicitly specialised constructor (`Box<Int>(v: 1)`, `Array<Int>()`, `NSCache<K, V>()`) is walked
  as the constructor it is. It used to fall to the computed-callee arm and publish `callback:computed` `Unknown`
  while dropping the edge to a local `init`.
- **R905 (residual)** — `NSHashTable.anyObject` / `member(_:)`, a field built by a platform class factory
  (`NSHashTable<G>.weakObjects()`, `NSMapTable<K, G>.strongToStrongObjects()`), and a LOCAL bound to any platform
  generic container now reach the element. The tables are pinned to the SDK by `swiftc -typecheck`.

### ⚠ Fixed — SOUNDNESS R1009, R1010, R1047: three answers that charged code which cannot run

- **R1009** — an `@autoclosure` parameter is the CALLER's expression, which the caller's walk already charges; it
  no longer publishes `callback:<param>` `Unknown` on the callee and every caller (`failing(reason: "x")`).
- **R1010** — a generic function's `-> T` no longer types its result as a local type spelled `T`: such a leaf is
  poisoned in the returns index (the owner's generic parameters too, applied once every file's are known).
- **R1047** — a constructor call on a type this scan only EXTENDS (`String`, `Data`, `Int`) reaches an extension
  `init` only when the call's argument labels can bind to it. `String(cString: p)` was charged the body of
  swift-nio's `String(randomAlphaNumericOfLength:)` — about 3,000 swift-nio rows gained a false `Rand` through
  that edge once R1032 charged the body. ⚠ `ExtensionShadowConstructorProcessTests` pinned the old reading for
  the BARE spelling (`Process()` reaching `init(inheritingEnv:)`); it now asserts the platform init.
- Corpus A/B, one variable (the previous commit vs this one; 23 standalone + 8 chained entries, reach counted):
  standalone ADDED 4 / REMOVED 659 / CHANGED 5571, no concrete effect lost; 244 rows gain a concrete effect
  (`Rand` 152 from seven read-and-confirmed draws, `Clock`/`Env` 95 through R1046's resolved constructor edges).
  Every one of 1,351 units that lost `Unknown` is accounted for through the call-graph sidecar (R1046 397,
  R1009 152, R1047 306, union rows over those 567; a seeded silent loss is found by the same classifier).
- Kill switches: `CANDOR_R1032_OFF`, `CANDOR_R1044_OFF`, `CANDOR_R1045_OFF`, `CANDOR_R1046_OFF`, `CANDOR_R905H_OFF`,
  `CANDOR_R1009_OFF`, `CANDOR_R1010_OFF`, `CANDOR_R1047_OFF`.

### ⚠ Fixed — SOUNDNESS R1011: a name a binder in scope has claimed is not a free-function reference

An untyped `for` variable, closure parameter, `$0`, `if`/`guard let` binder or parameter passed as a bare argument
was read as a REFERENCE to a free function or member of the same name. `for line in xs { consume(line) }` beside a
`func line(_:)` that deletes a file was charged `Fs` (executed: it never calls `line`); Alamofire's
`setAnchorCertificates(_ certificates:)` was charged the `certificates` property's `Fs`; and every such fake call
into nothing attributed the file's blind imports as `invisible`. A name in the scoped binder set, a parameter of the
unit, or `$N` is now never a function reference — Swift resolves it to the binding.
- Corpus A/B (one variable, the previous commit vs this one, 23 standalone + 8 chained): 1 `Fs` and 13 `Unknown`
  removed (standalone), every one traced to a fake call named after a parameter or binder — an edge to a same-named
  member (`CompositeEventMonitor.init` → its `monitors` property, `Session.init` → `eventMonitors`, …) or a `$0`
  read as a call (`RxScrollViewDelegateProxy.registerKnownImplementations`); 430 rows (234
  chained) lose a false `invisible` entry, 90 rows (58 chained) that carried nothing else leave `functions[]`.
- `CANDOR_R1011_OFF=1` restores the release.

### ⚠ Fixed — SOUNDNESS R952 (swift half): a scoped `allow` that binds no function is a disclosed zero-match

`allow Net in zzz.nomatch h` bound no function and passed — exit 0, no "matched NO function" line, no `zeroMatch`:
an allowlist over a typo'd layer was a gate that could not fail. The zero-match pass now enrolls every SCOPED
`allow` with the same scope test the allow arm applies, prints the same line and carries it in `zeroMatch`, as
candor-scan (396f182), candor-ts (a742c85) and candor-java (c3a8afc) already do. A SCOPELESS `allow` stays exempt;
exit codes are unchanged; `gate --report` still refuses `allow` (exit 2). Conformance PART 36 (c5)–(c7) are
reproduced in `AllowZeroMatchProcessTests`; `CANDOR_R952_OFF=1` restores the release.

### ⚠ Fixed — SOUNDNESS R990–R1000, R791, R792, R773, R905, R974, R706: how a binding or a collection gets its type

One question — *what type does this value have?* — was answered by five binder sites that each answered a different
subset of it, and several value shapes were answered nowhere. Every shape below was ABSENT on 0.40.0 over code that
really performs the effect (an executed fixture of 69 cells, `ValueTypingAuthorityProcessTests`; the sugar census
`swiftagent-v041/census` goes 205 → 309 of 319, the R983 implicit-member census 48 → 84 of 84).
- **One authority for a declared type's facts** (`declaredFacts`, CandorCore): a local `let x: Set<T>` (R995), a global
  `[K: V]`/`Set<T>` (R994), a container-annotated closure parameter (R993) and a container `typealias` (R992) now
  record what a parameter of the same type records — the name AND the element, not one or the other.
- **A call's declared return** types `let x = f()` and `for y in f()` — collections included (R991) — keyed the way
  Swift resolves the call (`Owner.f` first), so a method name two types share no longer types nothing (R990). A
  generic return names no type; a member alias and a shared nested type name are resolved in the declaring scope.
- `opt.map { $0.m() }` on an `Optional` parameter (R996); `dict.forEach { $0.value.m() }` and `{ k, v in }` (R997);
  `if let a = self.f` / `x ?? []` over `[T]?` (R998); implicit member syntax `.unix`, `.mk()`, `.init(…)` against
  an annotation, a parameter type, a return type or a typed assignment target (R999); `let t = Outer.Inner.self; t.x`
  (R1000); `Darwin.getenv` with only `import Foundation` (R773); `NSCache<K, V>.object(forKey:)` (R905); a `Set`/
  `Dictionary`/`Array` operation running the element's `==`/`hash(into:)`, and a generic caller passing `T` along
  (R974 b, c).
- The element-closure table is now DERIVED from the stdlib interface (R791: `count(where:)`, `sort(by:)`,
  `mapValues`, `merging`, …; `DerivedElementClosureTablesTests` re-derives it from the SDK), and an opaque callable
  handed to a callee the scan cannot see is deferred as the listed invokers already defer it (R792).
- `any P` over a dependency protocol that the chain attests (⟨0.40⟩ `types`) has NO conformer now discloses
  `Unknown dispatch:P.m` instead of reading pure (R706).
- **Gates go 0 → 1** on every positive cell (`deny Env <fn>`; `deny Env Unknown` for R792). Corpus A/B against the
  published v0.40.0 (23 standalone + 8 chained packages): no row loses an effect element; 1 row is removed and 8
  rows (4 chained) lose an `invisible` entry — every one from a call that does not exist (an untyped binder name
  read as a free-function reference, gone once the binder is typed).
- `CANDOR_VT_OFF=1` restores the release; per-row switches `CANDOR_R990_OFF` … `CANDOR_R998_OFF`, `CANDOR_R999_OFF`,
  `CANDOR_R1000_OFF`, `CANDOR_R791_OFF`, `CANDOR_R792_OFF`, `CANDOR_R773_OFF`, `CANDOR_R905P_OFF`, `CANDOR_R974_OFF`,
  `CANDOR_R706_OFF`.
- **Still open:** `Ctx!` outside a parameter (R534's boundary, ten census cells); R974 (a) needs a wire field; a
  dependency report that judged nothing attests no `types`, so R706 stays open for a protocol-only dependency.

## [0.40.0] — 2026-10-07

- ⚠ **Declares spec 0.40** (was 0.39) — the family floor bump; the `AgentsDocDriftTests` floor pin moves with
  it. candor-swift implements all three ⟨0.40⟩ halves: the type surface (`holds`/`returnsProtocol`/`types`/
  `adds`), the AS-EFF-005 new-function baseline rule (SOUNDNESS R932) and bind/listen for `Net`
  (R817/R949). **A gate that passed on 0.39.x can exit 1 on identical bytes, and one can go 1 → 0 over
  a NIO `bind(to:)` that was hedged** — see candor-spec SPEC §8 ⟨0.40⟩.

### ⚠ Fixed — SOUNDNESS R983: a member written in `extension Outer.Inner { … }` is reached from its qualified readers

A nested type's member is keyed by the simple type name when written inline (`Inner.unix`) and by the
dotted path when written in `extension Outer.Inner` (`Outer.Inner.unix`). Receivers resolve to the simple
name. Since R915 the call site has emitted the dotted key as well, but only one level deep, and a property
read never did. Each of these readers was therefore ABSENT over a getter that reads the environment
(executed, in v0.39.3 and in this release before the fix):
- a static computed `var` or static `let` of such an extension, read `Outer.Inner.unix`. swift-nio's
  `NIOBSDSocket.AddressFamily.*` lost every caller this way;
- any member, a static `func` included, reached through a two-level path `A.Mid.Inner.x`;
- a bare `Inner.x` written inside `Outer`.

The receiver's dotted key is now the whole spelled path, or the lexical resolution of a bare type name from
the enclosing type outward. It is asked by the call site and the property read alike. The key is exact: a
top-level namesake and a same-leaf sibling (`Y.AF` beside `X.AF`) are not charged.
- **Gates go 0 → 1:** `deny Env g` over `func g() -> Int32 { NS.AF.unix.rawValue }`.
- `CANDOR_R983_OFF=1` restores the release's reading.
- **Still open:** an implicit member (`let x: NS.AF = .unix`, `f(domain: .unix)`, `.mk()`) reaches nothing
  for any type, nested or not, and for a static `func` as much as a property. It is a separate defect.

### ⚠ Fixed — SOUNDNESS R976: `Optional<T>`, `Array<T>`, `Dictionary<K, V>` and `Swift.`-qualified spellings drop no call

The generic spelling of a sugared stdlib type was read as a type NAMED `Optional` (or `Swift.Array`, …), so
a receiver declared with it resolved against the standard library and the call left `functions[]` with
nothing said. swift-nio's `ChannelHandlerContext.fireChannelRead` is `self.next?.invokeChannelRead(data)`
over `var next: Optional<ChannelHandlerContext>`, so every `context.fire…` reached nothing; the 0.40.0
monotone check saw it when `deny Env Unknown EventCounterHandler.channelRead` went 1 → 0. Every type helper
now rewrites `Optional<T>`/`Array<T>`/`Dictionary<K, V>` (and `Swift.`-qualified forms, `Swift.Set<T>` too)
to the sugar node first, so each spelling answers exactly as `T?`/`[T]`/`[K: V]` does. Census: 319 executed
cells (spelling × field/param/local/return/global/typealias/closure/computed × use form); every cell where
the sugar spelling charged and a generic spelling was ABSENT — 111 of them — now charges.

- **Gates go 0 → 1** on code that really performs the effect: `deny Env EventCounterHandler.channelRead` on
  swift-nio was 0 in v0.39.3 and in this release before the fix, 1 after; the `Unknown` gate is 1 → 0 → 1.
- **Wire keys of some overloaded functions change** where a parameter was spelled generically:
  `atomicCompareExchange(Optional,…)` is now `atomicCompareExchange(Wrapped,…)`, the key its `Wrapped?`
  twin always had. A baseline keyed on the old spelling sees a rename.
- `CANDOR_R976_OFF=1` restores the release's reading.
- **Still open, deliberately:** `T!` outside a parameter (R534's boundary). Typing it reaches a pre-existing
  drop of `x?.kf.cancelDownloadTask()` on a platform-typed receiver that the `T?` spelling already has, and
  would remove four `Unknown` rows on Kingfisher.

### ⚠ Fixed — SOUNDNESS R951: a comparison reaches the witness of the type it actually compares

`Equatable`/`Comparable` are treated as pure protocols, so a comparison reached a user-defined `==`/`<` only
when an operand was typed by that exact local type. Every other spelling of the same comparison was silent.
Executed (the witness writes a file each time):
- `Tiny<Noisy> == Tiny<Noisy>`, which is synthesized;
- `Tiny<Noisy>.Storage == …`, a conditional `==` over `Element`;
- `[Noisy] == [Noisy]` and `Noisy? != Noisy?`;
- a synthesized struct containing a `Noisy`;
- `eq<T: Equatable>(Noisy(), Noisy())`.

The release charged one of these, `Tiny.Storage.==`, only by coincidence: the module-wide alias table turned
the generic parameter `Element` into an unrelated `typealias Element = Noisy`. Vein A(i)'s N-d fix removed
that coincidence.

The comparison now edges to the witnesses of:
- the operand's generic ARGUMENTS (`[Noisy]`, `Tiny<Noisy>.Storage`, `Noisy?`, annotated locals);
- a synthesized local type's stored properties;
- for a function generic parameter, the argument type at each call site. The edge belongs to the caller,
  whose instantiation it is.

Nothing is unioned over the package's witnesses. These are skipped:
- a comparison against `nil`;
- a convention-guessed root;
- a shared simple name such as `Index`.

That keeps swift-nio's `_TinyArray.Storage.==` free of `ByteBuffer.==`.
`CANDOR_R951_OFF=1` restores the release; `CANDOR_R951_PROBE=1` prints `R951HIT` / `R951CALLER`.

### ⚠ Changed — ⟨0.40⟩ bind/listen (SOUNDNESS R817, R949): a NIO bootstrap `bind` is not a destination

`DatagramBootstrap(group: g).bind(host: "10.0.0.5", port: 9)` published `hosts: ["10.0.0.5:9"]` COMPLETE, so
`allow Net 10.0.0.5` exited 0 over an address the program only listens on. Every bootstrap `bind` was read
as an establishing call, like `connect`. It is now its own case:

- **⚠ a literal bind address never enters `hosts`.** Its host class still charges `LocalNetwork`. A literal
  bind alone fails `allow Net` closed through the empty surface (0 → 1).
- **⚠ a bind over an already-resolved address marks nothing.** This covers `bind(to: SocketAddress)`, a
  UNIX path and a port. An ephemeral client's `connect` carries the locator, so
  `allow Net <benign>` / `allow Net <dest>` can now certify it (1 → 0).
- a bind handed a runtime `host:` string still marks `incomplete: Net`: NIO resolves the name (R949; kept).
- **⚠ a `ServerBootstrap` bind ACCEPTS, so it is `incomplete: Net` whatever its address.**
  `bind(host: "0.0.0.0", port: 8080)` beside a benign literal used to publish `0.0.0.0:8080`.

Network.framework (`NWListener`, `requiredLocalEndpoint`) was already conformant and is unchanged.
`CANDOR_R817_OFF=1` restores the establishing reading; `CANDOR_R817_PROBE=1` prints `R817HIT`.

### ⚠ Fixed — vein A(i): every spelling of a local type is that type (one canonicaliser, `canonicalTypeRef`)

A local type counted as local only under its SIMPLE name. Every other spelling was read as a foreign owner or
left untyped, and the call fell out of `functions[]` with no disclosure. The spellings were `Yard.Crane`,
`M.Yard.Crane` (the scan's own module), a file alias onto a nested type, a dotted member alias and a
body-local alias. Executed matrix: 127 cells, 9 spellings × 15 sites, every effect runs. The release charged
41 of them; this build charges 127. One function, `CallCollector.canonicalTypeRef`, now answers "which
declaration does this type spelling name" for every consumer that asks:
- `dealias` and therefore `rootOf`: every binder, field, return, element and optional;
- the constructor and `.init` binders;
- dotted type roots (static calls and static properties);
- the KeyPath root and the Comparable witness (R153 b/c);
- the κ shadow guards (R153 d);
- the constructor edge.

It hands on the spelling the rest of the engine already keys on. That is the simple name when exactly one
declared path carries it. It is the full path when the name is shared (R266/R132), and the Driver then asks
the exact unit or overload set first and falls back to the release's simple spelling.

- **⚠ rows gain real effects**, for example Kingfisher `ImageCache.storeToDisk` / `syncStoreToDisk` /
  `calculateDiskStorageSize` through a `DiskStorage.Backend<Data>` field. Executed: a file written and read
  back. `deny Fs` goes from 0 to 1 on all three.
- **N-a** `T.TopCrane()`: the scan's own module is a qualifier when the rest lands on a local type.
- **N-b** a constructor through an alias of a local type (`FTBoom()`).
- **N-c** the explicit `T.init()` binder, which was untyped for every spelling.
- **R773** `Foundation.ProcessInfo.processInfo…` / `Foundation.FileManager.default…`.
- **R790** body-local `typealias`.
- **⚠ N-d (a fabrication)**: type-nested aliases no longer leak through the module-wide last-writer table into
  a GENERIC PARAMETER. `Box<Kind: Goer>.runParam` was charged `Danger.go`'s Fs from an unrelated
  `Owner.Kind`; executed, nothing writes. Aliases resolve in Swift's order: body, then the enclosing types and
  their supertypes, then file level. The release's answer is kept as the floor where owners disagree out of
  scope.
- **⚠ R153(d)**: a project `class Process` aliased `Proc` no longer fabricates `Exec`.

Corpus (23 standalone entries + 8 chained arms), every REMOVED value partitioned:
- 462 C1, where RxSwift's `RxSwift.Resources.incrementTotal()` wrapper now resolves to the real unit and
  drops the `invisible: RxSwift` that named it.
- 13 audited:
  - one N-d fabricated edge;
  - one foreign hedge on a LOCAL type that now equals the bare spelling's reading.
- 0 unexplained C3.

Gains: 429 new concrete charges, each traced to a body that performs it.

`CANDOR_AI_OFF=1` restores the release; `CANDOR_AI_ND_OFF=1` restores only the global alias reading;
`CANDOR_AI_PROBE=1` prints `AIHIT`.
Not covered: `Darwin.getenv(…)`, a module-qualified FREE function and not a type spelling (R773's free-call
half).

### ⚠ Fixed — R910: a consumer that chains a CONFORMER's package but not the protocol OWNER's now asks the owner's key

The §2 join formed `<p>#<owner>.<member>` only for packages that are chained AND imported. A protocol
requirement's answer is the `interfaceUnion` entry the conformer's report publishes under the OWNER's
prefix, so with the owner unchained (`App` importing `ProtoPkg` + `IfaceDep`, chained on `IfaceDep` only)
that entry sat in the index unasked and `useBackend774(_ b: Backend774) { b.run() }` read `[]` —
`deny Fs` / `deny Unknown` exit 0 over a body that writes a file (executed). The member join and the
property / `deinit` / stringification candidate join now also ask the key under the owner's package, as
obligation 1 already decides it (`foreignOwnerModule`, else vein D's `ownerProof`).

- **⚠ a row gains the conformers' effects** in that shape: `deny <E> <fn>` can go from exit 0 to exit 1.
  Executed fixture: 8 rows gain a concrete effect (`Fs`, `Env`), including a property read that was ABSENT.
- Additive by construction: the entry is applied beside whatever the site charges and `resolved` is not
  set, so no disclosure that fired before stops firing; with the owner chained nothing changes (the join
  already asked that string). A platform protocol is never asked under a dependency's prefix, and where
  the one-import floor's module sources do not declare the name the floor's guess is not asked either.
- Corpus (8 chained arms over swift-certificates / swift-crypto / swift-nio, partial and full chains):
  371 asks, 0 hits, ADDED 0 / REMOVED 0 / CHANGED 0; standalone corpus (23 entries): byte-identical.

`CANDOR_R910_OFF=1` restores the previous join; `CANDOR_R910_PROBE=1` prints `R910ASK` / `R910HIT`.

### ⚠ Fixed — R915: a member hop the receiver's type does not record no longer keeps the OUTER type, where a declaration answers it

`rootOf` kept the outer base's type when a `.member` hop was not a recorded field (the κ static-chain
convention), so `self.x.m()` was keyed `Outer.m`: a WRONG JOIN where `Outer` declares an `m` (a fabrication)
and a silent drop where it does not. The fallback stays; four index gaps that fed it are closed, each from a
declaration, and where none answers the release's reading stands (a floor):

- **⚠ (A) a nested type path** `Outer.Inner.m()` is `Inner` (also keyed `Outer.Inner.m` where an
  `extension Outer.Inner` declares units that way). ReactiveSwift's `SignalProducer` operators now reach
  `Signal.Event.*`, not `Signal.*`; executed, the operator call reads no clock, so their fabricated `Clock`
  is gone (`Unknown` kept).
- **⚠ (B) a member `typealias`** resolves in the type that declares it, not by bare name last-writer-wins:
  RxSwift's seventy-five `typealias Parent` all read `Zip8`. Dotted chains (`AnyObserver<E>.s` -> `Bag`)
  are followed; a variadic parameter's element type is left as the release read it.
- **⚠ (C) a field a local SUPERTYPE declares** (inherited stored field, protocol-extension property such as
  Kingfisher's `kf`): `imageView.kf.setImage(with:)` now reaches `KingfisherWrapper.setImage` (Net). Only a
  single agreeing local type; not a generic-parameter field (re-specialised by the subtype) and not a name a
  closure parameter, local or parameter shadows — both measured as losses in this change's own A/B.
- **⚠ (D) `private var sm = Machine<Void>()`** types the stored property, as `Machine()` did.

`CANDOR_R915_OFF=1` restores 519f62d (per arm: `CANDOR_R915{A,B,C,D}_OFF`). Known over-charge: a
protocol-extension property returning a generic wrapper unions same-named members of its constrained
extensions (Alamofire `trust.af.publicKeys` also reaches the `Bundle` extension's `Fs`; 3 rows).

### ⚠ Changed — ⟨0.40⟩ second half (SOUNDNESS R932): a function ABSENT from the baseline is compared against nothing, not exempted

The AS-EFF-005 guard skipped every function its baseline did not hold as "new code, reviewed normally" —
and review does not read effects. Measured on 519f62d: a same-build baseline of `keep` (Fs) and a tree
adding `fresh` (Net) exited 0 with `violations: []`. Now `prior(key) = baseline[key] ?? ∅` under the
`<package>#<fn>` key (the byHash / foreign-package join is unchanged):

- **⚠ a new function performing a real effect fails, exit 1**, and the message says it is ABSENT from the
  baseline (a renamed key reads the same), with the remedy `candor diff <this run's report> <baseline>`
  first, re-recording second. A new pure function passes.
- **a new `Unknown`-only function stays advisory but is NAMED**, in its own note line ("N new function(s)
  carry only Unknown: …"); under `unknown-ratchet` its Unknown is newly introduced and fails.
- **every AS-EFF-005 `--gate-json` row carries `origin`** (`existing` / `new` / `unknown`, ⟨0.12⟩'s rule). The
  callgraph sidecar now decides only that label: without it, a formerly-pure function turning effectful
  FIRES (it used to read as new and escape) with `origin:"unknown"`.
- Unchanged: a whole baseline FILE absent is a note and exit 0 (a `.candor/config`-declared one, exit 2);
  a corrupt sidecar or a cross-build baseline is exit 2. One-way, 0 → 1; no flip at upgrade, because a
  different-build baseline already exits 2 and the re-recorded one holds every function.

### ⚠ Fixed — vein B, local expression typing: a receiver whose type is DECLARED is typed, and a guessed one discloses (SOUNDNESS R256, R578, R579, R589/R906, R615, R618/R907, R619, R738, R851, R866, R904, R905 ctor half)

A member call on a receiver this engine could not type was dropped with no key and no `Unknown`, so its caller
was ABSENT and `deny <E>` passed. Each row below is a declared fact `rootOf` (the one receiver resolver) or a
binder did not read; each is answered from that fact, at the site that lacked it, and only where the release
answered nothing — except where noted, the release's answer is kept beside the new one (a floor).

- **⚠ R578 / R904.** A protocol's PROPERTY requirement has a declared type: `self.body.go()`, `body.go()` and
  `let t = body; t.go()` inside `extension P` now type `body` as `Body` (the release kept `P` and keyed `P.go`,
  which `P` does not declare — re-emitted as a floor). A bare requirement read there (`env.count`) dispatches to
  the conformers' getters, as `self.env.count` already did. Real code: swift-nio `extension Channel { close() {
  pipeline.close() } }` (Env), SwiftShell `ReadableStream.read`/`WritableStream.write` (Fs),
  `Context.debugDescription` (Env, Fs), Rocket `NoVerifyParameterInserting` (Fs), RxSwift
  `PrimitiveSequenceType` operators (Clock).
- **⚠ R579.** `let page = "hello"` (and interpolated) and `let page = xs.joined(separator: "…")` bind a
  `String`; `page.write(toFile:)` is `Fs`. Binder only — typed as an OPERAND the literal hedged 50 rows on
  `+` through an operator-witness CHA, so it is not.
- **⚠ R905 (constructor half).** `let b = Box<Int>(); b.m()` and `Box<Int>().m()` type `Box`. Resolves RxSwift's
  `let sink = MergeLimitedBasicSink<…>(…); sink.run(…)` and ReactiveSwift's `AggregateBuilder<…>().add(…)`
  (27 rows gain `Clock`). The `callback:computed` the specialised constructor already carried is kept.
- **⚠ R615 / R619 / R738.** Metatypes out of a container (`ts.first`, `ts[0]`, `d[k]`, `ts.filter{…}`) are read
  by `elementTypeOf` itself in a metatype mode — one walk, two index families — and a `[K: X.Type]` local or
  parameter is indexed. A local-protocol metatype read through a field or a direct call (`b.p.validate()`,
  `mkP().validate()`) reaches the conformer CHA. `let u = b.t` binds the metatype.
- **⚠ R866.** `_ t: any DepProto & Sendable` asks each dependency-declared member as the owner, as
  `_ t: any DepProto` does (chained: `Dep#PSubD.go`).
- **⚠ R906 (R589's residue).** `(c ? CC() : CD()).m()` and `let b = c ? CC() : CD()` join two local classes to
  their unique nearest common superclass — Swift's own type for the expression — and take its `subtypesOf` fan-out.
- **⚠ R851.** In the `else` of `if let x = …` / `guard let x = …`, `x` is the OUTER binding; where that is an
  implicit-`self` field or a global, the else block is typed from it (the condition's type comes back after the
  block). A shadowed local/parameter is NOT re-typed: that moved overload selection on swift-collections and
  dropped two `invisible` entries on swift-certificates, a removal this row does not need.
- **⚠ R256.** A field whose generic parameter one same-type requirement binds to a nominal type and another to a
  function type: invoking it (`f(1)`, `self.f(1)`) adds `Unknown dispatch:Gen.f` beside whatever the release
  answered; the nominal cell keeps its precise effect.
- **⚠ R618 / R907 (disclosed, not resolved).** An element read off a container whose base is a GUESSED root
  (`o.dep.items[0]`, `.first`, `let ws = o.dep.items; for w in ws`) carries the guess: chained, the foreign
  call discloses through R567(a)'s marker; locally, the release's join is kept and `Unknown dispatch:T.m` added.
  Resolving it needs a typer for unannotated stored-property initialisers — not here.
- **⚠ R912 — ON, a consistency resolution.** The class-typed implicit-`self` base read (`compO.count`) now
  reaches `compO`'s getter, as `self.compO.count` and a bare `compO` always did. Shipped on vein C's R570
  precedent (a consistency fix priced by gate flips) rather than the disclosure bands, because it adds the edges
  the explicit spelling already forms. Gate flips against this branch with it OFF, additions only: FUNCTION scope
  standalone 565 `deny Unknown` (the getters' own `Unknown`), 5 `deny Env`, 5 `deny Net`, 4 `deny Fs`, 2
  `deny Rand`; chained consumers 13 `deny Unknown`, 5 `deny Env`; MODULE (target), TYPE-prefix and PACKAGE
  scope 0 in both arms. Its one reason-class change is a RESOLUTION: swift-system's own `FilePath.debugDescription
  { description.debugDescription }` is this shape, so with it off that dependency's row was ABSENT and swift-nio's
  chained `NIOFilePath.debugDescription` join missed (`dispatch:FilePath.debugDescription`); with it on the join hits
  (`dep:swift-system#FilePath.debugDescription`), the answer its `description` sibling already got; `Unknown` is
  kept. `CANDOR_R912_OFF=1` reverts.

EVIDENCE — `Tests/…/VeinBExpressionTypingProcessTests`: the fixture was compiled with `swiftc` and RUN (every
defect cell performed its effect); 44 defect gates on unit and caller go 0 → 1 against 113e5b4 and v0.39.3, and
every one reads 0 again with all thirteen `CANDOR_<ROW>_OFF` switches set; controls keep their answer (then-branch
and after-guard binders, the nominal R256 cell unhedged, non-guessed receivers unhedged). Chained R866/R618
executed as SwiftPM packages.
CORPUS (`bin/corpus-ab.py`, 22 entries / 31,867 analysed units standalone; 9 chained entries with dependency
reports diffed), R912 on, vs 113e5b4: standalone ADDED 230 REMOVED 0 CHANGED 2178, chained ADDED 168 REMOVED 0
CHANGED 1829; vs v0.39.3 REMOVED 0 both arms. No `inferred` element lost; no `unknownWhy` reason retracted except
the one R912 resolution above (chained, vs 113e5b4 only); no `invisible` module lost. Element-level removals (measured on the COMMITTED tree; an earlier draft of this
entry said 54, which counted R851's withdrawn wider form): 9 call edges in 3 rows, each traced to source as an
overload Swift does not call — swift-nio `EventLoopFuture.and(value:)` drops `and(value:)` and the deprecated
`and(value:file:line:)` (both LABELLED `value:`; the unlabelled `EventLoopFuture<T>(…)` argument binds `and(_:)`,
whose two edges stay); ReactiveSwift `wait()` drops the six generic `then<Replacement: SignalProducerConvertible>`
overloads (the concrete `then(SignalProducer<U, Error>)` is more specialised and is the one chosen; its six edges
stay); `observeConcurrent` drops `AnyDisposable.init(_: Disposable)` (the argument `producerState.deinitialize` is
a METHOD VALUE, which binds `init(_ action:)`, kept). Plus 4 rows whose synthetic `interfaceUnion` entry became
the real unit's row with the same effects.
New charges, every one through a new edge into a real unit: standalone 92 rows newly concrete (bucket 1), 228
newly `Unknown` only (0.90% of rows); chained 45 and 193. With every switch set the A/B is 0/0/0 both arms.
NOT HERE: typing unannotated stored properties from their initialiser (measured: the generic-constructor field arm
retracted 32 `dispatch:` hedges on swift-nio — a removal needing its own lane), the `Foo<T>.static()` type
reference (retracted a reason), Kingfisher `NSCache` element typing (needs a platform signature), and the 8,193
untyped member-call drops whose receivers are closure parameters and locals of untyped calls.

### ⚠ Fixed — a property or subscript read reaches a subclass's override, as a method call does (SOUNDNESS R903, R876)

- **⚠ R903.** `b.pv` with `b: BaseP` (and `b[0]` on a class subscript) runs `SubP`'s `override` when the
  value is a `SubP`; the accessor edge climbed UP to supertypes only, so the read was ABSENT while its
  method twin was charged. It now also edges every subclass's override — precise-or-nothing, additive, the
  method arm's rule — for owners DECLARED here that are not protocols (a foreign protocol this package only
  extends is not walked: that edged swift-numerics' `DoubleWidth.high` from a read no requirement names).
- **⚠ R876.** A protocol property/subscript REQUIREMENT read (`h.qv`, `h: HasQ`) edged the direct
  conformers only; a subclass of a conformer that overrides the getter was missed — R867's in-scan twin,
  one member kind over.
- Only ACCESSOR units are edged: a subclass METHOD sharing the name (`func tk(_:)` beside `var tk`) never
  runs on a read, and a method's default-argument units — which carry the method's qual — are not
  accessors (Alamofire's `func response(queue: = .main, …)` was being reached from `request.response`).
- **⚠ Gates that can flip: 0 → 1 only.** Executed fixture (`swiftc`-built and run; each override writes a
  marker): `deny Fs` 0 → 1 on 4 reads and their 4 callers (class property, class subscript, protocol
  property, protocol subscript); 6 controls — a non-overriding sibling, `super.pv`, a same-named subclass
  method, an extension-only protocol member — stay 0, executed without the effect. `CANDOR_VEINC_OFF=1`
  restores the previous answer; `CANDOR_VEINC_PROBE=1` prints each edge added.
- **Corpus** (22 entries, 31,867 analysed units), previous commit → this: standalone ADDED 0 REMOVED 0
  CHANGED 24, chained ADDED 2 REMOVED 0 CHANGED 20; no value lost, no new reason class. Every new edge was
  traced to a real override (`DatagramChannel.isOpen`/`BaseStreamSocketChannel.isOpen`,
  `FlatMapFirstSink.subscribeNext`, the four NIO channels' `description` reached by `"\(self)"`,
  `UnaryAsyncOperator.deinit`). 3 rows gain a concrete effect (swift-nio `BaseSocketChannel.writeEOF` and
  its two union entries, `Env` through those `description` getters), all already `Unknown`: `deny Env`
  flips on them, `deny Env Unknown` does not.
- **Not in this change (a different mechanism):** an implicit-self property read used as the BASE of a
  member access (`compO.count` inside the declaring type; `envN.count` inside `extension CtxN`) reaches no
  accessor at all — the bare form does. Measured, not shipped.

### ⚠ Fixed — a file importing two dependencies no longer drops the owner of every foreign name (SOUNDNESS R774, R548 two-import half, R843(ii) member half)

`foreignOwnerModule` answered "which dependency declares `X`" from the FILE's imports and refused whenever
there were two, which deleted three things with nothing disclosed: obligation 1's `dispatchesOn` key, the
obligation-2 union entry, and the ⟨0.40⟩ `supers`. Executed (five SwiftPM packages built and run; the
conformer writes a file, the leaf reads env): one added `import` turned `deny Fs` on the consumer's dispatch
and its caller, and `deny Env` on a relay through a standalone middle package, from 1 to 0 — on v0.39.3 and
on 344b57b.

- **The release's answer is the floor.** Every site asks `foreignOwnerModule` first and keeps its answer;
  only where it refused is the owner taken from a PROOF: the candidates are one package; or the
  dependency's own SOURCES (now located through `dependencyModuleOwnership`) show exactly one candidate
  module — re-exports followed — declaring the name publicly at file scope, every other one read in full
  and declaring nothing of that name; or exactly one candidate's trusted ⟨0.40⟩ `types` manifest declares
  it with every other candidate's manifest silent. A judged-nothing, stale or pre-⟨0.40⟩ report never
  excludes its package (a judged-nothing protocol package is not indexed, and reading its silence as "not
  here" named the WRONG owner — measured, and pinned).
- **Undecided is disclosed, never keyed.** Where a candidate is proven to declare the name but which one
  owns it is not (an internal same-named twin; a candidate this run cannot read), the member call carries
  `Unknown` (`dispatch:<T>.<member>`) after the §2 join if nothing answered, and the abstraction gets an
  `Unknown`-only union entry under each package that may own it — no concrete effect under any of them.
- **⚠ Gates that can flip: 0 → 1 only.** Fixtures: `deny Fs` on the dispatching unit and its caller,
  `deny Env` on the relay's caller and one hop further, 0 → 1 (v0.39.3 and 344b57b), resolved in both a
  standalone and a chained producer; undecided arms `deny Fs Unknown` / `deny Env Unknown` 0 → 1.
  `CANDOR_VEIND_OFF=1` restores 344b57b byte for byte (fixtures and corpus); `CANDOR_VEIND_PROBE=1` prints
  each verdict.
- **Corpus** (22 entries, 24,955 rows; dependency checkouts linked to the corpus siblings), 344b57b → this:
  standalone ADDED 10 REMOVED 0 CHANGED 103, chained (9 entries, dependency reports per arm) ADDED 0
  REMOVED 0 CHANGED 93 — every change is a NEW `dispatchesOn` key (the shape the one-import floor already
  publishes), no `inferred` change, no new reason class, no value lost. ⟨0.40⟩: 2 `types` keys
  kind-only → full, 3 `holds` added, none removed. Reach: 189 proofs across swift-certificates and Rocket.
- **Residual, unchanged from the release:** two candidates whose sources are not on disk and whose reports
  are not chained (an unresolved checkout) give no evidence that the name is a dependency's at all — it
  may be a platform type — so the release's refusal stands there (swift-certificates with no checkouts:
  122 member-call sites). A consumer that does not chain the abstraction's OWNER still misses the union
  entry with one import or two (separate from this change).

### ⚠ Fixed — two ⟨0.40⟩ walk edges the manifest left out (SOUNDNESS R889, R890; PART 95 `r17_platform_ext`, `o16_dyn_member`)

- **⚠ R889 — a platform protocol the dependency EXTENDS with a member is now a supertype.** `e.eqLeak()` with
  `e: EqT`, `EqT: Equatable`, over a dependency's `extension Equatable { func eqLeak() }` read `[]` on 0.39.3
  and on the ⟨0.40⟩ port, executed `Env`. The producer now lists `<pkg>#<P>` in the `supers` of every type it
  declares that conforms to a platform type it extends with a member — directly, by extension, implicitly
  (an enum's `Equatable`/`Hashable`, an actor's `Actor`), or through a standard refinement (`Hashable` →
  `Equatable`) — and publishes a closed `<pkg>#<P>` protocol key; a type whose platform supertype has
  refinements the producer does not know is left KIND-ONLY rather than listed short.
- **⚠ R890 — a `@dynamicMemberLookup` type is never closed.** `_ = w.leakv` forwarding through
  `subscript(dynamicMember:)` to a getter that reads `Env` read `[]`. Such a type (and any local subtype of
  one) is now kind-only, so the walk discloses.
- **⚠ Consumer:** for a receiver typed from the consumer's own source, EVERY structural miss on the walk now
  adds `Unknown` (Swift has no language-scoped permission); a property read on a dependency type walks as a
  member call does; a receiver typed as a platform protocol is not hedged on a member only the standard
  library has.
  **Gates that can flip: 0 → 1 only.** Executed fixture: `deny Env` 0 → 1 on `e.eqLeak()` and
  `h.eqLeak()` (`HashT: Hashable`) and on their callers; `deny Env Unknown` 0 → 1 on `w.leakv` and its
  caller; the non-conforming control stays 0 on every gate; `CANDOR_R843_OFF=1` restores 0.39.3.
  Corpus (9 chained entries, dependency reports diffed) against `2a3ddc6`: ADDED 0, REMOVED 0, CHANGED 7,
  no row loses a value, no `inferred` change and no new reason class — 7 rows already `Unknown[dispatch]`
  gain further `dispatch:` reasons, so no gate moves. Producer reach: 565 types now list a platform-extension
  supertype, 86 `<pkg>#<P>` keys, kind-only keys 349 → 401. Against 0.39.3: REMOVED 0, no value lost.

### ⚠ Added — the ⟨0.40⟩ declared-type surface, both halves (SOUNDNESS R843; conformance PART 95)

**The engine still declares spec `0.39`.** ⟨0.40⟩ is authored but unreleased and not yet the floor; the
declaration moves at the floor bump (`spec-bump.sh`), as ⟨0.38⟩'s did.

- **⚠ Producer: every report now carries `typeSurface.holds` / `returnsProtocol` / `types` / `adds`, and
  `resolves` lists all four.** `holds` maps a static, stored or computed property, or top-level value to
  its DECLARED type (an annotation, or a construction `T()` of a declared non-protocol type); a wrapper
  (`T?`, `[T]`, a generic, `any P & Q`) publishes nothing. `types` is a MANIFEST of every type the package
  declares — kind (`protocol` / `final` / `class` / `open` / `value`; an actor is `final`) and its COMPLETE
  direct supertypes, or no `supers` at all where the producer cannot close them (an attribute that may be an
  attached macro, a protocol `where Self:` clause, a supertype spelled through a typealias or one it cannot
  attribute to a package). `adds` records conformances this package adds to another package's type.
  **A bare `-> P` protocol result moved from `returns` to `returnsProtocol`** (⟨0.40⟩: `returns` never
  names a protocol). `typeSurface` is therefore always present — report bytes change for every scan.
- **⚠ Consumer: a declared type ADDS a resolution and never removes one.** A `holds` hit joins the declared
  target beside whatever the release charged (`Wrong.shared.ping()` with `shared: Other` now charges
  `Other.ping`'s `Env` AND keeps `Wrong.ping`'s `Fs` — R831/R617); a member absent on a type is looked for
  through its `supers` and any chained `adds` (inherited members, R858/R859/R865; `Tok().pTok()` through a
  dependency's `extension Tok: PBase`, which was SILENT); a protocol or class target keeps ⟨0.39⟩'s
  implementor/override union; an EXACT (`final`/`value`) receiver joins only an ancestor's own body,
  never a sibling implementor's. Every miss ADDS `Unknown`: a hop the surface does not answer, a kind-only or
  unkeyed node (never read as `[]`), an unknown kind, a disagreeing or distrusted copy, and — new — a
  lookup on a GUESSED owner (the singleton convention, an unexplained hop, a local bound from either) that
  HITS over a producer with no surface for it.
  **Gates that can flip: 0 → 1** (`deny <E>` where a declared type resolves the hop; `deny Unknown` where
  the miss rule hedges), **and 1 → 0 at one site shape only**: a `-> any P` / `-> some P` factory whose
  `returnsProtocol` walk hits on every path no longer adds the "could not form a key" disclosure — the
  bare `-> P` spelling never had it (SPEC §2 ⟨0.40⟩ permits it; measured 0 corpus rows). No other
  disclosure is withdrawn: the clause's MAY-withdrawal of an untyped-hop `Unknown` is not taken.
  Executed one-variable fixture (static hop, bound hop, `adds`, refined protocol; plus a right-typed
  control): `deny Env` 0 → 1 on each unit AND on its caller, the control stays 0, the guess's `deny Fs`
  stays 1, and `CANDOR_R843_OFF=1` restores 0.39.3's verdicts exactly.
  Corpus (9 chained entries, dependency reports re-scanned chained and diffed, 41 reports, 67,995
  analysed units) against HEAD `3c4d252`: ADDED 5, REMOVED 0, CHANGED 85, no row loses any value.
  15 rows gain a concrete effect, every one already `Unknown` and every charge traced to a body that runs
  (swift-nio `Channel.pipeline: ChannelPipeline`, `ChannelHandlerContext.eventLoop: EventLoop`; Alamofire's
  inherited `Request.cancel`; RxSwift's `ObservableType.flatMap` default). 5 rows newly carry `Unknown`
  (0.0074%), all in swift-nio-http2, all a member reached only through a standard-library `Collection`
  default on swift-nio's `CircularBuffer`, which the manifest omits as permitted. Against 0.39.3
  (`2111a54`): REMOVED 0, no row loses any value. Kill switch for calibration: `CANDOR_R843_OFF=1`.

### ⚠ Fixed

**Gates that can flip: 0 → 1 only.** `deny <E>` on code reaching a dependency through a static factory
whose return type the dependency publishes; `deny Unknown` / `deny <E> Unknown` on the disclosed spellings
below. Nothing 0.39.3 reports is weakened: every arm adds an entry, a key or a disclosure and removes
nothing (corpus, 9 chained entries + 41 producers against 0.39.3: ADDED 0, REMOVED 0, rows losing any
value 0).

- **⚠ SOUNDNESS R867 — A CALL ON A CHAINED DEPENDENCY'S NON-FINAL CLASS MISSED THAT DEPENDENCY'S OWN
  SUBCLASS OVERRIDES** (conformance PART 94). `func f(_ b: BaseO) { b.m() }`, executed with the
  dependency's `SubO` (whose `m` reads the environment), reported only `BaseO.m`'s own effect, and
  `deny Env` / `deny Env Unknown` both exited 0; the same source as one package charged `Env`. The
  producer already published a class-override union entry, but only while the base body was PURE: any
  real `BaseO.m` entry suppressed it. The union is now published BESIDE the real entry (same hash,
  `interfaceUnion: true`) for every dynamically dispatched member — class members, and a protocol's
  REQUIREMENTS — and over the TRANSITIVE implementor set (`Leaf: Mid: Base`, a subclass of a conforming
  class). The real entry is unchanged. Also fixed with it: a protocol requirement whose extension default
  is effectful hid its conformers' overrides the same way; and the package's OWN protocol dispatch now
  reaches a subclass's override of a conformer's witness (found in the corpus: RxSwift `Disposable` /
  `Sink` / `DebugSink.dispose`). Not unioned, by construction or by rule: a `final` member, an
  extension-only protocol member (statically dispatched), and a consumer's `super.m()` (it reads the
  index without the new entries — exactly what it read on 0.39.3). A union entry no longer narrows the
  AS-EFF-005 baseline prior of the real entry beside it.
  **Gates that can flip: 0 → 1 only.** Corpus (9 chained entries, dependency reports diffed too) against
  0.39.3: ADDED 256 (union entries), REMOVED 0, no row loses any value; 2,459 rows gain `Clock`, all
  already `Unknown` (so `deny Clock Unknown` does not move), all from one genuine root — RxSwift
  `DebugSink`'s timestamped logging, reached through `Disposable.dispose()` dispatch. Kill switch for
  calibration: `CANDOR_R867_OFF=1`.
- **SOUNDNESS R832 — A CALL THROUGH A CHAINED DEPENDENCY'S STATIC FACTORY WAS SILENT.**
  `Client.make().fetch()` and `let c = Client.make(); c.fetch()` were absent from `functions[]` on 0.39.2
  and 0.39.3, while the producer already published `typeSurface.returns
  {"RatesCore#Client.make": "RatesCore#Client"}`. The consumer asked `returns` only for a BARE factory
  (`build().fetch()`). The static spelling now goes through the same marker and join: bare,
  module-qualified, nested (`Outer.Inner.make()`), generic-specialized, generic-method (`makeG(1)`),
  extension-declared, `try`/`await`, a factory on another type (`Factory.client()`), inside a closure,
  and the `let`, `if let` and `guard let` binders (the `if let`/`guard let` binders also gain the BARE
  factory, `if let c = mkOpt()`, which was absent too). A second mechanism hid it even after that: a
  consumer that declares any `make()` of its own typed the dependency's `Client.make()` by that LEAF and
  keyed a member of the wrong type. That leaf typing is kept, and the dependency is now also asked beside
  it whenever the receiver type is one this package neither declares nor extends.
  - **Resolved** (`deny Env` 0 → 1 on the unit and its caller) when the producer publishes the return
    type. **Disclosed** (`Unknown`, `dispatch:untyped cross-package receiver`; `deny Env Unknown` 0 → 1)
    when it does not, e.g. a factory returning `any P`, `some P` or `C?`. A static call on a type that
    no chained report names keeps 0.39.3's answer, so `Unmanaged.passUnretained(x).toOpaque()`,
    `UnsafeMutablePointer.allocate(…)` and the like gain no hedge.
  - **Residual, stated:** a factory returning a non-nominal type, on a dependency type that has no
    effectful member and no published factory (`enum Maker { static func make() -> any P }`), is still
    silent. The resolution is for the producer to publish `-> any P` / `-> some P` returns, a wire
    change left for a conformance run. A pure member reached through a factory
    (`Client.make().pureM()`) is disclosed rather than read as pure. That is the bare spelling's existing
    rule, now applied to the static one.
  - §1b: `CANDOR_R832_OFF=1` restores 0.39.3. Reach probe `CANDOR_R832_PROBE=1`.

- **SOUNDNESS R859 — A DEPENDENCY MEMBER INHERITED THROUGH A PROTOCOL READ AS PURE.**
  `func f(_ t: any PSub) { t.pTok() }`, where the dependency declares `protocol PSub: PBase` and
  `extension PBase { func pTok() }` reads env, gave `[]` with `deny Env Unknown` 0. The producer keys the
  body `PBase.pTok`, reports carry no supertypes (R843), and the consumer's `PSub.pTok` miss was read as
  purity. The generic spelling already disclosed (R705). The existential, the bare spelling with a local
  conformer, a protocol refined twice and a dependency-only conformer now disclose too, with R705's token
  `dispatch:<P>.<member>`. The bound is that the receiver's type is an abstraction this package does not
  declare (spelled `any P` here, or adopted by a local type), the file imports a chained package, and some
  chained report publishes a body under that member's name at all. Without such a body the miss stays a
  purity claim, so a pure inherited member gains no hedge.
  - **A LOCAL protocol refining the dependency's** (`protocol LSub: PBase {}`, `t.pTok()` on `any LSub`)
    was dropped outright on 0.39.2 and 0.39.3. It is now **resolved**: the dependency is asked by the
    foreign protocol's own key and the local conformers' members are unioned beside it, so `deny Env`
    goes 0 → 1. A deeper chain (`LSub2: PSub`) discloses.
  - **Residual, stated:** a BARE dependency protocol with only dependency conformers and no `any`
    spelling anywhere in the package (`func f(_ t: PSubD)`) is still silent, because nothing in the
    consumer says `PSubD` is a protocol. A composition `any PSub & Sendable` was silent on 0.39.2 and
    0.39.3 and still is. Typing it was tried and REMOVED edges and an `invisible` disclosure on
    swift-nio and swift-certificates, so it was withdrawn.
  - §1b: `CANDOR_R859_OFF=1` restores 0.39.3. Reach probe `CANDOR_R859_PROBE=1`.

## [0.39.3] — 2026-09-30

**Upgrading from 0.39.2 — gates that can flip, in BOTH directions (each is an entry below).** A patch
that removes a fabricated charge moves a gate from 1 to 0, and that is the correct answer — but it is still
a flip, and a baseline or a CI gate pinned across it will move. Directions are as each entry measured them; the entries carry the fixtures.

*Can go 0 → 1 (a real effect, or a disclosure, that 0.39.2 did not report):*
- `FileManager.setAttributes`, `trashItem`, `isExecutableFile`, `isDeletableFile`, `URLSession`'s
  `dataTaskPublisher`, and the `NSMutable*` `contentsOfFile:` initialisers now charge their effect, and
  `Process.launchedProcess(launchPath:)` now masks — `deny Fs`/`deny Net` and masking `allow` rules
  (R786–R789).
- A metatype binder shadowing an enclosing name, and a ternary-valued receiver, resolve to the receiver
  they really name — `deny Net`/`pure` (R620, R589).
- Metatype and generic TYPE receivers over local classes and protocols, in every binder, and over a
  dependency-declared type — `deny Net`/`deny Env`/`pure` (R563, R584, R585, R704, R550).
- The §2 chain is consulted for a dependency whose `Package(name:)` differs from its module names, i.e.
  every ordinary SwiftPM package — its effects now reach your rows (R565); an overloaded dependency
  method is reachable by its bare name (R567(b)); a consumer `extension` on a dependency type no longer
  silences calls on that type (R656); an overloaded conformer member beside a protocol-extension default
  is no longer dropped (R572, which also over-charges an undiscriminated overload spread — stated there).
- New `Unknown` disclosures: a callback invoked through a nested `func`'s or closure's parameter (R725), a
  deferred callback no call site can discharge (R720), a higher-order function with one resolved and one
  unresolved caller (R127), an erased dispatch over a dependency's abstraction (R705), a member chain
  through a hop the engine cannot type — in a chained report AND in a report scanned without a chain,
  beside the key v0.39.2 published for it (R567(a), R610, R836) — and a singleton-accessor key the
  dependency does not answer (R826) — `deny Unknown` / `deny <E> Unknown`.
- A singleton or static call on a NESTED, module-qualified or generic dependency type
  (`Outer.Inner.shared.fetch()`, `RatesCore.Outer.Inner.shared.fetch()`, `Box<Int>.shared.fetch()`), and
  on a dependency type the package only EXTENDS (`extension Svc {}` + `Svc.shared.fetch()`, direct or
  bound), now reaches the dependency's member — `deny <E>` (R838, R839; all silent or wrongly keyed on
  0.39.2).
- A key TWO chained packages answer now takes the union of both answers, as SPEC ⟨0.25⟩ requires — at
  every join site: a member call, a global read, a property read, a stringification, a `deinit`, a
  factory's return type (R842, R844, R845). 0.39.2 dropped it (the row read pure) or, for a factory,
  hedged. It over-charges where the two members differ — `deny <E>` may rise — EXCEPT where the source
  names the module (`c: RatesCore.Client`, `RatesCore.Client()`), which is asked first (R846); and when
  another package ALSO answers that key, the row discloses `Unknown[dispatch:<Type>.<member>]`, because
  the report cannot say whether that entry is the other package's own type or an `extension` overload of
  the named one (R849) — `deny Unknown` / `deny <E> Unknown` may rise.
- For a DOWNSTREAM consumer of this engine's reports: ⟨0.39⟩ keys that were misattributed, suppressed or
  spelled under a module now name the owning package and can be joined (R555, R565, R592, R593, R603).

*Can go 1 → 0 (0.39.2 charged something the code does not do):*
- A generic bound that shadows the enclosing type's charged the OUTER protocol's conformers (R580).
- A POSIX free call (`connect`, `getenv`, `fopen`, …) in a file importing a dependency with a same-named
  METHOD took that method's effects instead of its own: `deny Env`/`deny Clock`/`deny Unknown` can fall
  while `deny Net` rises (R649).
- A fabricated `dispatch:` hedge on a `==` over `Any.Type` fields is gone — scoped `deny Unknown` (R704).
- A local fallback's `Unknown` is replaced by the chained dependency's OWN row for that member: the effect
  gate rises and `deny Unknown` on that function can fall (R657/R692).
- A report registered under another package's name (the first `name:` in its manifest) no longer claims
  coverage of, or answers joins for, that package (R559).
- **R565 drives flips here too.** A dependency whose `Package(name:)` differs from its module (`other-kit`
  / `OtherKit`) was UNCHAINED on 0.39.2, so a call on its type joined whichever same-named type WAS
  chained: `c: OtherKit.Client; c.token` read RatesCore's `Env` (the program reads a file). It now reads
  the package the source names — `deny Env` 1 → 0, `deny Fs` 0 → 1 (R565, R846).
- *Not in this list, on purpose:* R847's removal of a bare-name join a binder holds in scope ships **OFF BY
  DEFAULT** (opt-in `CANDOR_R847_ON=1`), so no gate moves for it — see "False charges that stay" below.

*Kept exactly as 0.39.2 had it, stated because a pre-release build removed it:* a member-chain receiver
through a hop the engine cannot type is still keyed to the OUTER base's type, so `c.loop.spin()` still
joins `Channel.spin` where both types declare `spin` — the decoy charge v0.39.2 shipped. What is new is
that the row also discloses `Unknown`, so the effect it really reaches is no longer silent. Telling the
decoy from a correct charge (`n.parent.visit()` on a self-typed hop) needs the hop's declared type from
the dependency, which no report carries. See R836.

*Not flips against 0.39.2, stated because pre-release builds had them:* R567(a) as first written refused
every such key, and removed correct charges with the wrong ones; R826 re-admitted the singleton accessor
in chained scans only. Three regressions against the release survived that and are closed before release
(R836): a middle library scanned without a chain published neither key nor disclosure, so a three-package
chain went silent (`deny Env` and `deny Env Unknown` 1 → 0) on every such spelling; `Theme.dark.apply()`,
`n.parent.visit()`, `RatesCore.Outer.Inner.shared.fetch()` and RxAlamofire's
`Alamofire.Session.default.rx.responseData(…)` lost concrete charges to `Unknown` (`deny Net` 1 → 0 over
68 RxAlamofire rows); and R567(b)'s new bare keys made two chained packages answer one key, which the
join dropped. The third review then found R565 made a second hit reachable at the joins that still assumed
one (R844, R845), and that the union fabricated where the source named the module (R846); closed below.

*A REMOVAL MUST BE A PROOF UNDER SWIFT'S LOOKUP, AND ONLY ONE IS (R848, R850).* R847 tried to decide by
NAME whether a bare name could be a dependency's member — an implicit-`self` walk over the consumer's
supertype edges, then "a local type declares a member of that name" and "the scan has a global of that
name". Each was defeated by Swift itself: a dependency's supertype edges are in no report (a member one hop
up inside the dependency went ABSENT, R848); member lookup gathers EVERY overload of a base name across the
hierarchy, so a local `grandTok(_ x: Int)` does not hide an inherited `grandTok`, and a member always
shadows a module-level name (R850 — all executed, 1/1 → 0/0). The consumer has neither the dependency's
signatures nor its supertype edges (SOUNDNESS R843's contract gap), so no name-based rule can be a proof.
What remains is the binder rule, and everywhere else v0.39.2's `pkg#<leaf>` join stands — with the false
charges it has always carried (Moya's `adapt` reading Alamofire's example-app
`MasterViewController.prepare`; RxAlamofire's `DataResponse.error` reading `MultipartUpload.result` through
an implicit-`self` read of the extended type's stored `result`).

*FALSE CHARGES THAT STAY — R847 IS OFF BY DEFAULT (R853).* A bare name that a LOCAL binding holds (`while
let next = …`, `case let .success(result)`, a closure or `catch` binder) is still joined against a dependency
method sharing its leaf (`pkg#<leaf>` is minted for every method), exactly as v0.39.2 joined it. Six review
rounds found each removal rule tried for it one hop short (R836, R844, R848, R849, R850, and R853: the binder's
scope modelled to cover an `if`'s and a `guard`'s own `else`), so the release default holds R847 out:
monotone against v0.39.2 by construction. Measured in the default on the 9 chained corpus entries, these
false charges ship: nio-http2's HPACK iterators (`HPACKHeaders.Values.Iterator.process`, `._values`,
`.hash`, …) read `Env` via `BufferedStream.Iterator.next()`; 11 RxAlamofire rows read `MultipartUpload.result`'s
`Rand`; `DataResponse.error`/`DownloadResponse.error` read its `Fs`/`Rand`; Moya's `adapt` reads Alamofire's
example-app `MasterViewController.prepare` (`Fs`/`Net`/`Rand`). Against the opt-in, the default differs on the
entries by REMOVED 17 / CHANGED 286 rows, all binder-held joins. `CANDOR_R847_ON=1` removes them, with the
binder's scope corrected (R853: an `else` is not in the scope of its statement's binders).

*What "no gate lower than 0.39.2" was measured on, and nothing more:* the first panel (33 case-modes,
1,748 gates: the release panel's and both re-reviews' fixtures, three- and four-package chains with the
middle scanned standalone and chained) — 0 lower; the third review's fixtures plus the R846/R847 shapes
(16 case-modes, 187 functions × 4 gates) — lower ONLY on `otherTok`'s plain `deny Env` (R565/R846: the
source names `OtherKit.Client`, whose `token` reads a file; 0.39.2 charged RatesCore's `Env`; the other
package's answer is disclosed via R849, so `deny Env Unknown` stays 1); the fourth review's fixtures (p4a–p4e,
34 functions × 4 gates), the fifth's (24 cases, 41 functions × 4 gates) and the sixth's (7 cases, 96
functions × 4 gates) — 0 lower. It is not a claim about shapes nobody built.

### Fixed

- **⚠ SOUNDNESS R848 / R849 / R850 — REMOVAL RULES THAT DECIDED "DON'T JOIN" WITHOUT A PROOF.** Found by the
  fourth and fifth reviews; every consumer built and RUN. Five reviews in a row (R836, R844, R848, R849, R850)
  found a rule deciding when NOT to join that was one hop short; the finding is the pattern, and the answer
  is to keep only removals that are proofs.
  - **R848** (a regression against 0.39.2) — R847's implicit-`self` walk used the CONSUMER's supertype edges
    only; `Sub3: Mid` with `Mid: Grand` in the dependency, `S: PSub` with `PSub: PBase`, their
    function-reference spellings, a local protocol refining a dependency protocol and `extension Mid {
    grandTok }` went ABSENT (1/1 → 0/0).
  - **R850** (a regression against 0.39.2) — the replacement's "provably local" tests decided by name: a
    scan-wide free function of the same name, a local overload with another signature (also beside a DIRECT
    dependency superclass), and a local protocol-extension default all went ABSENT (1/1 → 0/0).
  - Both closed the same way: `bareNameDepEntry` is v0.39.2's `pkg#<leaf>` lookup again, and the only
    removal left is the binder rule, which the fifth review found holding on every shape it tried.
  - **R849** (not lower than 0.39.2; `a79a351` had closed it) — R846 asked the named module's package first
    and stopped on a hit, so ThirdKit's `extension RatesCore.Client { func fetch(_:) }` (reads a file) was
    never asked beside RatesCore's `fetch()` (reads env). The report carries neither overload signatures nor
    declared-vs-extended types, so the join cannot choose; it now DISCLOSES another package's answer to the
    same key (`dispatch:Client.fetch`). The cost: every access to a type name two chained packages both
    declare gains that hedge.
  - **R853** — the binder rule's scope covered an `if`'s `else` and a `guard`'s own `else`, where Swift reads
    the member or the global (executed 1/1 → 0/0). As a result R847 SHIPS OFF (opt-in `CANDOR_R847_ON=1`);
    under the opt-in the `else` branch is walked with the binders as they stood before the statement's
    conditions (`if let`, `guard let`, `else if`, `if case`/`guard case` payloads).
  EVIDENCE (as measured at `8762f7c`, R847 then on; the shipped default is its `CANDOR_R847_OFF=1` arm):
  fifth review's fixtures (41 functions × 4 gates) 0 lower in both arms; fourth review's 0 lower in both;
  third review's plus `r846x`/`r847b` lower only on the binder-proven fabrications (`argRef`, `baseRead`,
  executed pure; 3 gates) and `otherTok`'s plain `deny Env` (R846, executed file read; disclosed via R849)
  — held-out arm: `otherTok` only; first panel's 1,748 gates 0 lower in both. Corpus against `eae95e9`
  (9 entries chained, 41 packages standalone, dependency reports diffed): the only losses the R847 rule adds
  are the 11 RxAlamofire `Rand` rows and 1 `AFIError.errorDescription` hedge named above; between the two
  arms, REMOVED 17, CHANGED 286, all binder-held. §1b: the default (R847 off) against `CANDOR_R847_ON=1`, and
  `CANDOR_R849_OFF`, each red
  `AmbiguousChainKeyProcessTests`.

- **⚠ SOUNDNESS R844 / R845 / R846 / R847 — THE JOINS THAT STILL ASSUMED ONE CHAINED PACKAGE ANSWERS, AND
  THE ONES THAT ANSWERED A BARE NAME WITH ANY MEMBER SHARING IT.** Found by the third review of the R836
  change; every consumer below built and RUN. R565 chains every ordinary SwiftPM dependency, so an app
  importing `RatesCore` and `OtherKit` — each declaring `Client` with `token`, `description`, `deinit` —
  has two chained reports answering `Client.token`.

  EVERY SITE THAT LOOKS A KEY UP ACROSS CHAINED PACKAGES, and what each assumed (the audit the review asked
  for, rather than the two it found): the member / unqualified-call join (unioned, R842); the global-read
  join (unioned, R842); the `super.` chain join (always unioned); the R657 extension-local answer (took
  one hit, fell back to its local hedge on two — now unions and keeps the hedge); the `typeSurface`
  factory join (refused two answers — **R845**); the property / `deinit` / stringification join (`guard
  hits.count == 1`, DROPPED — **R844**); the ⟨0.39⟩ obligation-3 key join and the dependency index itself
  (union by construction). Two producer-side votes still refuse on two owners rather than join anything:
  `foreignOwnerModule` (no key when a file imports two dependency modules — R843's contract gap) and the
  obligation-2 owner vote; neither reads a consumer's answer.

  - **R844** — `c.token`, `"\(c)"` and `RatesCore.Client()`'s `deinit` went ABSENT (`deny Env` and
    `deny Env Unknown` 1/1 → 0/0 against v0.39.2). Unioned.
  - **R845** — `makeClient().fetch()` with a second package declaring `makeClient(_:)` went `['Env']` →
    `['Unknown']` (`deny Env` 1 → 0). Every answered type is applied; an answered type whose member the
    report does not answer still discloses. **This reverses a pinned rule** (`TypeSurfaceProcessTests`,
    which refused so as not to charge the other package's `Client.fetch` beside Beta's pure `Stub.fetch`):
    a Swift call site carries its arity and the report does not, so the union over-charges exactly there —
    now the pinned residual.
  - **R846** — the union charged BOTH packages' `Client.fetch` to `c: RatesCore.Client; c.fetch()`
    (`deny Fs` 0 → 1 over code that opens no file). The module the source spells — in the expression, in the
    receiver's declared or annotated type, or in the constructor a `let` is bound from — is asked FIRST
    (`joinTiers`); only if it does not answer is every chained package asked, because a member another
    package adds by `extension RatesCore.Client` lives in THAT package (executed: `c.extra()` → `Fs`).
  - **R847** — nio-http2's HPACK iterators carried `Env` through `BufferedStream.Iterator.next()` into
    `EventLoop.execute` over array iteration. Mechanism: a LOCAL binding (`while let next`, a closure or
    `catch` binder) read as a bare name, or passed by reference, was joined against `pkg#<leaf>` — minted for
    every METHOD. **As shipped this removal is OFF** (see R848–R853 above and "False charges that stay"); the
    opt-in `CANDOR_R847_ON=1` skips a bare name a binder holds in scope (`binderShadow`, scoped like
    `literalLocals`, the `else` excluded) and every other bare name keeps the release's leaf join. The LOCAL edge the same shape makes is left as it was, deliberately:
    RxAlamofire's closure parameter `response` reaches the module's own `response(_:…)` free function that
    way, which is the only path carrying its real `Net` — wrong in mechanism, named, not removed here.
  - Also: a dependency's NESTED type constructed by name (`var i = Stream.Iterator(); i.next()`) types the
    binding (R838's constructor spelling) — silent on v0.39.2 over a body that reads the environment.

  EVIDENCE — SUPERSEDED FOR R847, kept for R844–R846. That round's figures (entries REMOVED 33 / CHANGED 331
  against `a79a351`, all R847, through 327 removed bare-name joins) describe R847's first rule, which R848,
  R850 and R853 found unsound in turn; R847 now ships OFF, and with it off `bin/corpus-ab.py` (every field) shows no row change against
  `a79a351` from this round's R844/R845/R846 changes (0 corpus reach). For R844–R846: the
  third review's fixtures (a1, a1b, a1c, a2, a3, a3b, b1, c1, e1; b1 and c1 in solo, chain and mixed modes)
  and `r846x` are lower than v0.39.2 only on `otherTok`'s plain `deny Env` (R565/R846, executed: reads a
  file, not the environment). §1b: `CANDOR_R846_OFF` and `CANDOR_JOIN_UNION_OFF` each red
  `AmbiguousChainKeyProcessTests`.

- **⚠ SOUNDNESS R836 — A MIDDLE LIBRARY SCANNED WITHOUT A CHAIN PUBLISHED NEITHER KEY NOR DISCLOSURE, SO A
  THREE-PACKAGE CHAIN WENT SILENT AGAINST v0.39.2 — AND NOT ONLY FOR THE SINGLETON.** Dependency
  `RatesCore`; library `LibA` with `public func viaShared() { Client.shared.fetch() }`, scanned on its own
  (the ordinary workflow); application `topShared() { viaShared() }` chained on both, built and RUN
  (prints the variable). v0.39.2: `LibA` publishes `RatesCore#Client.fetch`, `deny Env topShared` and
  `deny Env Unknown topShared` both exit 1. The pre-release build: `viaShared` ABSENT from `LibA`'s report,
  both gates exit **0**. R567(a) refused the key; R826 withheld the convention key until a chained join
  hit, which a standalone producer never has; and the refusal's disclosure was gated on being chained, on
  the premise that an unchained package's κ ledger discloses. For a MEMBER call it does not — the ledger
  is report-level, per-row `invisible` fires only for unqualified calls, and a consumer that chains the
  report reads neither. The same silence held for `n.parent.visit()` (a self-typed hop) and
  `Theme.dark.apply()` (a static not in `SINGLETON_ACCESSORS`), which R826's re-admission did not reach.

  **THE STRUCTURAL ANSWER, NOT A TENTH SPELLING.** Refusing a guessed owner cannot be made monotone
  against the release: where the outer base's member IS the callee the refusal removes a correct charge,
  and nothing on the wire says which case a hop is. So the owner v0.39.2 formed is kept as a FLOOR — its
  key published and joined in both modes — and the guess is DISCLOSED beside it
  (`dispatch:untyped cross-package receiver`) in a chained scan and, where v0.39.2 published a key, in a
  standalone one. A hop whose type IS established is resolved instead (R838/R839 below). The cost is
  named rather than hidden: R567(a)'s decoy charge (`c.loop.spin()` joining `Channel.spin`) comes back
  exactly as v0.39.2 shipped it; its SILENT half stays closed.

  **SOUNDNESS R838 — REAL EFFECTS THE RELEASE CHARGED WERE LEFT AS `Unknown`.**
  `RatesCore.Outer.Inner.shared.fetch()` (`deny Env` 1 → 0) and 68 RxAlamofire rows spelled
  `Alamofire.Session.default.rx.responseData(…)` (`deny Net` 1 → 0) are charged again: the first through
  `conventionTypePath`, one authority for every spelling of a type reference — bare, `Self`,
  module-qualified, NESTED (`Outer.Inner`) and generic-specialized (`Box<Int>`), keyed as the dependency's
  own hash spells the path — and the second through the floor. (Traced later, under R847: RxAlamofire's
  `Net` reaches those rows through a closure parameter `response` read as the module's own `response(_:…)`
  free function, whose body the floor answers — right in effect, wrong in mechanism, and 0.39.2's own path.) Nested and generic singletons
  (`Outer.Inner.shared.fetch()`, `Box<Int>.shared.fetch()`) were silent on v0.39.2 too; they now resolve.

  **SOUNDNESS R839 — A CONSUMER `extension Svc {}` ON A DEPENDENCY TYPE SILENCED `Svc.shared.fetch()` AND
  `let s = Svc.shared; s.fetch()`** (EXECUTED Env; silent on v0.39.2 as well). Both the convention and
  the let binder refused anything in `localTypes`, which holds EXTENDED types; the fence is now
  `declaredTypes`, as R656's is. Another unexplained hop on an extension-only type (`s.other.ping()`)
  stays silent, as on v0.39.2: disclosing there was measured at 1,026 corpus sites, dominated by stdlib
  and platform types a package extends, where the release never asked a dependency anything.

  **SPEC ⟨0.25⟩ AT THE CROSS-PACKAGE JOIN — AN AMBIGUOUS KEY IS UNIONED, NEVER DROPPED.** Two chained
  packages answering one key read as "no answer" (`hits.count == 1`), at the member join and the
  global-read join. Latent until R567(b) published the bare spelling of every overloaded member: then
  RxAlamofire's `map { $0.validate() }` was answered by Alamofire AND RxSwift, the join dropped it, and
  four `ObservableType.validate` rows went `['Unknown']` → ABSENT (bisected to `8931087`). Unioned now;
  it over-charges where the two members differ and never under-reports.

  **SOUNDNESS R837 — `@_exported` ON ITS OWN LINE DEFEATED R827's RE-EXPORT FIX.** The re-exports are read
  by the parser (`reexportedModules`), so a newline, a comment, several attributes or a `#if` arm are one
  spelling; the regex also matched `@_exported import` inside comments and string literals.

  EVIDENCE. Executed one-variable fixtures across v0.39.2 `eae95e9`, the pre-release `6938f8b` and this
  build: the release panel's and both re-reviews' fixtures (t1, c2–c9, the 21 singleton spellings, the
  R827 set, and the first reviewer's nine), plus new three- and four-package chains with the middle
  scanned standalone AND chained — 33 case-modes, 1,748 gates. **No gate is lower than on v0.39.2**
  (`6938f8b`: 30 lower); 284 are higher. Corpus, `bin/corpus-ab.py`, dependency reports diffed as well as
  entries: 41 packages scanned standalone (67,995 analysed units) and 9 entries chained. Against
  `6938f8b`: REMOVED 0 in both; no row lost an effect; 35 rows newly carry `Unknown` (0.05% of units;
  REACH `R836HIT` 42), 0 packages flip an unscoped `deny Unknown`; 68 RxAlamofire rows regain Net (with
  the Fs/Clock/Rand the release's leaf-keyed lookup over-charged); 33 distinct unjoinable ⟨0.39⟩ keys come
  back (`swift-nio#ChannelHandlerContext.makePromise` and kin — no concrete charge in the corpus reaches
  through them). Against `eae95e9`: no row lost a concrete effect; of the rows that lost `Unknown`, 111
  gained resolved call edges in its place (one bisected to R572; the rest classified by their edges, not
  individually traced), 2 are union rows that keep `Clock`, and 4 are a `==` over `Any.Type` fields proven
  pure from source. §1b: `CANDOR_R836_OFF`, `CANDOR_R839_OFF`, `CANDOR_JOIN_UNION_OFF`, `CANDOR_R826_OFF`
  and `CANDOR_R567A_OFF` (the release's owner only, no disclosure) each red `StandaloneProducerChainProcessTests` /
  `AmbiguousCrossPackageJoinProcessTests`; the old regex reds the R837 parser test.

- **⚠ SOUNDNESS R826 — R567(a) REFUSED THE SINGLETON ACCESSOR TOO, SO A CORRECT CONCRETE CHARGE ON A
  CHAINED DEPENDENCY BECAME A HEDGE AND A SCOPED GATE WENT 1 → 0 AGAINST v0.39.2.** Dependency `Client`
  with `public static let shared = Client()` and `fetch()` reading the environment; consumer
  `func viaShared() { Client.shared.fetch() }`, built and RUN (prints the variable). v0.39.2 reported
  `['Env']`; the pre-release build reported `['Unknown']` (`dispatch:untyped cross-package receiver`) and
  `deny Env viaShared` exited **0**, while `let s = Client.shared; s.fetch()` still read `['Env']` — one
  program, two answers.

  `rootOf` keeps the outer base's type across a `.member` hop it cannot type; R567(a) correctly stopped
  treating that as a resolution. But for ONE hop the engine already takes the type on convention — a
  `SINGLETON_ACCESSORS` member (`shared`, `default`, `current`, `main`, `standard`, …) on a type this scan
  does not declare — and it does so at the let binder. `singletonConventionOwner` now answers that for the
  direct spelling: a bare type, `Self`, or a module-qualified type (`RatesCore.Client.shared`), with a
  trailing `.self` stripped — and, since R838/R839 below, nested and generic type paths and a type the package
  only extends, through one `conventionTypePath`. A DECLARED local type is refused, exactly as the binder
  refuses it. Every other opaque hop is a guess (`c.loop.spin()`, `Client.other.ping()`,
  `Client.shared.inner.ping()`): as shipped, it keeps the key v0.39.2 formed and discloses beside it (R836).

  **A MISS DISCLOSES, WHICH v0.39.2 DID NOT.** The convention key is formed, and if the dependency answers
  it the row takes that answer and no hedge. If it does not, the row reads `Unknown` with R567(a)'s own
  token: a miss cannot tell "the member is pure" from "`.shared` is not a `Client`". The ⟨0.39⟩
  obligation-1 key for a convention owner is published whether or not the join answered it, as v0.39.2
  published it. (This entry's first cut withheld it until the join hit; a middle library scanned without
  a chain then had nothing to publish, and a three-package chain went silent — R836. The platform-singleton
  keys R567(a) had cleaned out, `Alamofire#DispatchQueue.async`, are back as on v0.39.2: unjoinable noise,
  not a charge.)

  A sibling found on the same fixture and closed with it: `RatesCore.Client.sfetch()` — a module-qualified
  TYPE, no singleton at all — was also an "opaque hop" and went `['Env']` → `['Unknown']`, `deny Env`
  1 → 0. A module qualifier is a spelling (`moduleQualifiedTypeName`), not a receiver.

  EXECUTED fixture, 21 consumer functions, gates on v0.39.2 `eae95e9` / pre-fix / this build:
  `viaShared`, `.default`, `.current`, `.main`, a struct singleton, an optional singleton
  (`Opt.shared?.fetch()`), `.shared.self`, `RatesCore.Client.shared` and `RatesCore.Client.sfetch()` are
  **1 / 0 / 1** under `deny Env <fn>`; the bound spelling, the parameter, the ctor and the static call are
  1 / 1 / 1. On that two-package fixture no `deny Env <fn>` was lower than on v0.39.2; a three-package
  chain with the middle scanned standalone, and the nested and module-qualified-nested spellings, WERE
  lower in that build — closed by R836/R838. The release over-charged `RatesCore.Client.shared.fetch()` as
  `['Env','Fs']` (a leaf-keyed union over the module); as shipped that union is kept as a floor beside the
  resolved `Client.fetch` key, so the row reads `['Env','Fs']` exactly as on v0.39.2.

  **THE RESIDUAL, STATED:** a singleton-named static whose type is NOT its declaring type, where the
  declaring type also has a member of the called name (`Wrong.shared` is an `Other`; both declare `ping`),
  joins the wrong member — `['Fs']` over code that reads `Env`, exactly as v0.39.2 and as the BOUND
  spelling at every version (R617). The pre-release build hedged it. Closing it needs the static's
  declared type, which no report carries; `testTheDirectAndBoundSpellingsAgreeEvenWhereTheConventionIsWrong`
  pins that the two spellings agree so the direct one is never the looser. `Client.make().fetch()` (a
  static FACTORY) is silent in all three builds and is a separate, pre-existing gap.

  A/B, `bin/corpus-ab.py`, 9 real SwiftPM packages END TO END (each arm scans the package's own resolved
  checkouts with its own binary): 4,808 → 4,817 rows, **ADDED 9 REMOVED 0 CHANGED 5**, `inferred` CHANGED
  0. REACH `R826HIT` 64 across 4 entries (KingfisherWebP 34, Moya 20, AlamofireImage 7, RxAlamofire 3).
  Every R826 change ground-truthed from Kingfisher's source: `DefaultCacheSerializer.default` and
  `DefaultImageProcessor.default` are `static let \`default\` = <Self>()`, the two joins hit, and
  `WebPProcessor.process` trades `dispatch:untyped cross-package receiver` for
  `dep:Kingfisher#DefaultImageProcessor.process` (it keeps `Unknown` from other calls; no gate moves).
  `CANDOR_R826_OFF=1` restores the pre-fix answer and reds `SingletonConventionAndCoverageProcessTests`
  (23 assertions).

- **⚠ SOUNDNESS R827 — R565 MAPPED EVERY TARGET OF A DEPENDENCY'S MANIFEST TO ITS PACKAGE, A C TARGET
  INCLUDED, SO A CHAINED SWIFT REPORT WAS TAKEN AS COVERING A MODULE IT CAN NEVER CONTAIN.** Dependency
  `RatesDep` with Swift target `RatesCore` and C target `CShim` (`shim_getenv()` calls `getenv`);
  consumer `import CShim; func callShim() { shim_getenv() }`, built and RUN. v0.39.2: `callShim` present
  with `invisible: ['CShim']`. Pre-fix: `callShim` ABSENT from `functions[]` — the ⟨0.21⟩ purity claim —
  and stderr "nothing hidden". No gate flips (`invisible` gates nothing), which is why it needed a fixture.

  `dependencyModuleOwnership` now maps a module only when a Swift report can hold its bodies: it has
  `.swift` sources and no clang-compiled ones. A C, Objective-C or C++ target, a mixed target, a
  `.systemLibrary`, a `.binaryTarget`, and a declared target whose sources cannot be located go into
  `notSwiftCoverable`, which the chain gates read before the package lookup — never covered, never
  joined, whatever their package. That also closes the shape v0.39.2 had when the C module's name EQUALS
  its package name (silent there too). A module whose name is its package's and whose sources cannot be
  located is left as v0.39.2 left it rather than withdrawn. Product names are asked about as
  conventionally laid-out targets, because real manifests declare targets through helpers no syntactic
  walk reads (RxSwift's `.rxTarget(name: "RxRelay")`); a first cut that dropped them un-chained `RxRelay`.

  **AND A RE-EXPORT.** A covered Swift module that `@_exported import`s a C module (`ReCore` re-exporting
  `CShim`) put `shim_getenv` in scope with only the covered import in view: silent pre-fix, `invisible:
  ['ReCore']` on v0.39.2. The ownership walk records each Swift target's re-exports, and the ledger and
  the per-function hedge name the re-exported module no report covers. The re-exports are read by the
  PARSER (R837): this entry's first cut used a regex that missed `@_exported` on its own line — the
  caller of the re-exported C function went ABSENT, a purity claim — and also matched the text inside a
  comment or a string literal.

  EXECUTED fixtures, every caller present with `invisible` naming the right module on this build: C
  target, Objective-C target, `.systemLibrary`, `.binaryTarget` (a real `.xcframework`), C re-export, a
  C module named like its own package, and the consumer's OWN C target (unchanged, and correct, in all
  three builds). The Swift half of the same package stays chained: `callKnown` keeps `['Env']`, which
  v0.39.2 reported as `invisible` — R565's gain, kept.

  Same A/B: the 9 ADDED rows and 1 of the 5 CHANGED are one mechanism — swift-nio-ssl's
  `IdentityVerification.swift` imports `CNIOLinux`, a C target of swift-nio, and its functions regain
  `invisible: ['CNIOLinux']` (REACH `R827HIT` 1). REMOVED 0. Revert-tested: the process tests go red on the
  pre-fix tree (12 assertions across the six callers).

- **⚠ SOUNDNESS R786/R787/R788/R789 — FOUR SILENT UNDER-REPORTS WITH ONE SHAPE: A GUARD KEYED ON A
  MEMBERSHIP TABLE WHERE THE ENGINE ANSWERS THAT SAME QUESTION WITH A RULE, OR A SECOND TABLE,
  SOMEWHERE ELSE.** All four are closed by DERIVATION, not by adding names — *the next member added to
  one table would have diverged again the same day*. Every claim below is measured on an ISOLATED
  fixture with EXECUTED ground truth and gate exits on the unit AND its caller.

  - **R787 — `fsKind` and `FS_MEMBERS` were two hand-maintained lists answering one question.**
    `setAttributes`, `trashItem`, `isExecutableFile` and `isDeletableFile` were classified by the first
    and absent from the second, so `FileManager.default.setAttributes([.posixPermissions: 0o777],
    ofItemAtPath: p)` produced **no function row at all** and exited **0** under `deny Fs <unit>`,
    `deny Fs <caller>`, a blanket `deny Fs` and `deny Unknown` alike, while really taking a file from
    mode 600 to 777 (executed: `384 -> 511`). Fixed by `FS_MEMBERS = Set(FS_MEMBER_KINDS.keys)` — one
    table, two derived readers. `mountedVolumeURLs`/`setUbiquitous`/`displayName`, which the sweep found
    in NEITHER table, arrive with it, and `setUbiquitous` arrives with its `FS_TWO_PATH_MEMBERS` entry
    because a literal source masking a runtime destination is the AS-EFF-008 hole in a new spelling.
  - **R786 — `isEstablishingMember` had `Net` and `Fs` arms and `default: return false`, so there was
    no `Exec` arm at all.** `Process.launchedProcess(launchPath:)` takes the program as an ARGUMENT, so
    a benign literal sibling masked a caller-chosen command: `allow Exec in <unit> /bin/ls` exited **0**
    on the unit and on its caller (executed: the same form really ran `/usr/bin/touch`). Fixed with
    `PROCESS_MEMBER_ROLES`, read by all three consumers — `PROCESS_MEMBERS`, the `run`/`launch` branch
    in `CallCollector`, and the new `Exec` arm — whose default is FAIL-CLOSED, matching ⟨0.32⟩'s ruling
    that an unmodelled `Process` member is `Exec`.
  - **R788 — `NET_MEMBERS` did not know `dataTaskPublisher(for:)`, Combine's spelling of a verb already
    in it.** `deny Net` exited **0** on unit, caller, blanket and `deny Unknown` (executed: a real GET
    reached a local listener, 200, 2 bytes). **THE DENYLIST INVERSION WAS BUILT, A/B'd AND REFUSED BY
    THE CORPUS** — `kappaMember`'s `root` is the CHAIN ROOT, so a whole-type rule charged
    `s.configuration.urlCredentialStorage?.defaultCredential(…)`, `s.delegateQueue.addOperation(…)` and
    `URLSession.rx.shouldLogRequest(…)` as `Net`: 13 over-charged rows in Alamofire, Nuke and RxCocoa.
    That is R381's own warning one level down, and it is now a measurement rather than a worry. The
    shipped fix keys on Apple's uniform `<noun>Task…` naming, so every `…TaskPublisher` sibling is
    covered without another edit; the residue an allowlist still has is named in the source.
  - **R789 — a list of TYPE NAMES cannot express inheritance.** `NSMutableDictionary`/`NSMutableArray`/
    `NSMutableData`/`NSMutableString(contentsOfFile:)` have no initializer of their own — they inherit
    `NSDictionary`'s — and all four produced no row and gated **0** on unit, caller and blanket while
    really reading a file back. Fixed by deriving from the ARGUMENT LABEL: `contentsOfFile:` names one
    operation for every type that inherits the initializer, including types this engine has never heard
    of. The `contentsOf:` (URL) arm cannot use the label — it is scheme-ambiguous — and uses Foundation's
    class-cluster naming (`foundationClassKey`) instead. **A project subclass of `NSDictionary` is still
    out of reach and is named as a residue**: candor-swift parses source and has no type checker.

  **A/B over 21 real Swift packages, 28,804 common rows, wide key (every field): ADDED 0, REMOVED 0,
  CHANGED 7, and 0 effects lost on any field.** All 7 ground-truthed from source: Kingfisher's
  `DiskStorage.FileMeta.extendExpiration` (a real `fileManager.setAttributes(…, ofItemAtPath: url.path)`)
  plus its 4 transitive callers gaining `fs: ["write"]`, SwiftPM's `PluginContext.tool` (a real
  `FileManager.default.isExecutableFile(atPath:)`), and SwiftLint's `Configuration.getFiles` gaining a
  `direct` Fs for `FileHandle.standardInput.readDataToEndOfFile()`. **THE INSTRUMENT WAS CALIBRATED
  BEFORE THE `REMOVED 0` WAS BELIEVED**: the same A/B against a build with ONE name (`fileExists`)
  removed from the table reports REMOVED 7 rows, CHANGED 57, 39 `inferred` values lost — so it can find
  a hedge gone with nothing replacing it. Gate flips: **0 of 105** blanket (21 packages x 5 policies);
  **2 scoped**, both `deny Fs <qual>` moving 2 (INCOMPLETE, for an unrelated out-of-scope reason) to 1.
  Newly marked `incomplete`: **2 of 28,804 rows (0.0069%)**, both a genuine unresolved locator verified
  from source, **0 over-marks, 0 `Unknown`-only rows**. Reach is stated rather than blended: the
  `setAttributes`, `isExecutableFile` and `readDataToEndOfFile` arms are RECALL-measured on real code;
  `trashItem`, `isDeletableFile`, `mountedVolumeURLs`, `setUbiquitous`, `displayName`, `readData`,
  `truncate`, the `…Task` prefix rule, the `Exec` arm and every R789 arm have **zero reach over this
  corpus and are safety-only there**, resting on their executed fixtures. Revert-tested BY REVERTING:
  4 of 5 behavioural tests go red at the parent (30 assertion failures); the 5th is the over-charge
  control and passes in both arms, which is stated rather than counted as coverage.

- ⚠ **SOUNDNESS R620 (WIDENED FROM TWO ARMS TO FOUR) — A METATYPE BINDER IS INERT *PRECISELY UNDER
  SHADOWING*, so a receiver whose name collides with an enclosing one resolved against the OUTER type and
  went silent.** `metatypeBinders[name]` is a SIDE index: unlike `vars[name] = …` it does not displace an
  enclosing binding of the same name, and `metatypeBinder`'s very first guard is `vars[spelling] == nil`.
  Measured at `1656d0b`, one variable per pair (whether an enclosing parameter shares the binder's name),
  with the outer type carrying a HARMLESS same-named member so the failure is a silence rather than a
  swapped effect:

      func f(_ t: Deleter) { xs.forEach { (t: CBase.Type) in t.validate() } }   ABSENT   b5
      func f(_ t: Deleter) { xs.forEach { t in t.validate() } }                 ABSENT   b6, closure
      func f(_ t: Deleter) { let t: CBase.Type = CImpl.self; t.validate() }     ABSENT   b2/b3
      func f(_ t: Deleter) { let t = mkC(); t.validate() }                      ABSENT   b9

  `deny Net <fn>` **exit 0** on every one, **exit 1** on its rename control (`_ z: Deleter`) in the same
  scan, over a body that dials out.

  **R620 NAMES THE TWO CLOSURE ARMS; THERE ARE FOUR.** The two LOCAL-binder arms have the identical
  mechanism and are the worse pair — the metatype is written in the source, or returned by a function
  declared to return one, and `t.validate()` still resolved against `Deleter`. They were found by grepping
  ALL SEVEN `metatypeBinders` write sites rather than the two the row handed over (§9 — an audit's
  boundary must not be drawn around its own trigger). The three that were already safe say so in their own
  comments, which is what makes the boundary checkable rather than asserted: the `for`-in arm, the
  `case let` payload arm and the `if let` unwrap arm — and `forInShadowed`/`caseLetShadowed` are in the
  fixture as PASSING controls so the boundary is measured in both directions.

  The clear is **`vars` and nothing else**, on purpose: it is the entry the guard reads and the one this
  was measured on, and widening to `clearBindingTypeOnly` would also drop `arrayElem`/`tupleElem`/
  `protoTyped` for the name — possibly right, definitely unpriced, and at the annotated-binder site a
  `tupleElem` write already happened earlier in the same chain. In the two closure arms the removal sits
  inside a registered snapshot (`scopeBindingType` / `typeScopes[closure.id]`) so it is given back when the
  closure closes; `testTheClearDoesNotOutliveTheBindingOrWidenPastVars` is that loss direction, and it
  fails pre-fix in the OTHER direction too (`['Env']` instead of `['Env','Net']`).

  A/B — 25 real Swift packages, 53,069 rows, `bin/corpus-ab.py`, arms proven different binaries by content
  hash: **ADDED 0 REMOVED 0 CHANGED 0**, buckets all zero, **REACH 0**. This is a **SAFETY-ONLY** change
  with an explicitly zero corpus reach — R620 already priced both closure arms as zero-hit and the two
  local arms are zero here too — so the fixtures are the whole evidence and the corpus is only the
  fabrication control. The probe is calibrated in BOTH directions rather than trusted: `CANDOR_R620_PROBE`
  fires 4× on the shadowing fixture and 0× on a rename-control-only file, and the `CANDOR_R620_OFF` kill
  switch restores the old ABSENT on all four arms — so the zero is a real absence and not a broken probe.
  CHAINED arm byte-identical on swift-nio-ssl with R700's precondition proven (chained 472,847 bytes vs
  unchained 353,232).

  Gates: `swift test` 1360 passed / 0 failed; `smoke.sh` 160 passed / 0 failed; `ci/self-gate.sh` OK;
  `fuzz.py` 25 seeds passed; `fabrication_probe.py` OK.

- ⚠ **SOUNDNESS R589 (PARTIAL, and the ROW'S STATED MECHANISM WAS WRONG) — A TERNARY-VALUED RECEIVER WAS
  SILENTLY PURE BECAUSE `rootOf`'s TERNARY ARM REQUIRED THE WHOLE UNFOLDED SEQUENCE TO BE EXACTLY THREE
  ELEMENTS, NOT BECAUSE "THE TWO ARMS RESOLVE DIFFERENTLY".** SwiftParser does not nest a ternary's
  condition or its else-arm: every operator in the expression is flattened into ONE element list, so
  `x > 1 ? A() : A()` arrives as FIVE elements (`x`, `>`, `1`, UnresolvedTernary, `A()`) and the arm was
  never entered at all. `rootOf` then returned no root and the receiver's member call was dropped
  **entirely** — no edge, no `Unknown`, no row, `pure` exit 0 over a function that dials out.

  **THE ONE-CHARACTER CONTROL THAT NAMES THE MECHANISM**, both arms holding the SAME two branches and the
  same sink in the same scan:

      (x > 1 ? CT() : CT()).emitT()      ABSENT   — `pure` and `deny Net` both exit 0
      ((x > 1) ? CT() : CT()).emitT()    ['Net']  — `deny Net` exit 1

  Parenthesising the condition removes it from the ternary's own sequence and the count falls back to 3.
  Nothing about the two branches changed, so the row's discriminator cannot be the cause. R589's own two
  repro spellings are both of this kind — `c ? CT() as PT : DT() as PT` flattens the else-arm's `as`, and
  `h != nil ? h! : CT()` flattens the condition's `!=` — which is why its three "controls", all
  three-element ternaries, could not separate the two hypotheses.

  The fix locates the `UnresolvedTernaryExpr` at ANY index, treats everything before it as the condition
  (irrelevant to the value's type) and everything after it as the else expression, re-wrapping a
  multi-element tail as its own `SequenceExpr` so the SAME arms answer it rather than a second partial copy
  of the walk (§G). **The agreement test is unchanged** — both arms must resolve, both `isVar`, both to the
  SAME root — so `mono` still composes by conjunction and `opaqueHop` by disjunction.

  **WHAT IS NOT CLOSED, asserted as it is rather than left to be rediscovered:** a three-element ternary
  whose arms resolve to DIFFERENT roots (`c ? CT() : DT()`) is still dropped. That is a control-flow MERGE
  needing a union or a hedge — a separate charge with a separate over-charge control;
  `testDifferingRootsStaysSilentAndIsNotClosedByThisFix` pins it so this file cannot read as covering it.

  A/B — 25 real Swift packages, 53,069 rows, `bin/corpus-ab.py` (never a fresh `ab.py`), arms proven to be
  different binaries by content hash: **ADDED 0 REMOVED 0 CHANGED 0** on all five key/value combinations,
  all four verdict buckets zero, no field lost a value in any row. **REACH, and BOTH halves of it, because
  entering the arm is not answering it:** `R589HIT` (the new sequence shape reaches the arm) **169 hits
  across 16 of 25 entries**; `R589RESOLVE` (the agreement test then passed and a root came back) **9 hits
  across 5 entries** — swift-nio 3, swift-collections 2, swift-syntax 2, kingfisher 1, swift-format 1. The
  nine roots are `Int`, `AbsolutePosition`, `TokenSyntax`, `TimeInterval`, `NIODeadline`, `ByteBuffer`,
  `_DequeSlot` — value types with no effectful members, which is *why* the zero is a zero rather than a
  mystery. So the corpus is the fabrication CONTROL here and the fixtures are the evidence: this is a
  SAFETY-ONLY A/B and is labelled one. CHAINED arm byte-identical on swift-nio-ssl with R700's precondition
  proven FIRST (6 resolved checkouts; chained 472,847 bytes vs unchained 353,232, so the join really ran).

  ⚠ because a user whose code has this shape gains `Net` where it read pure. The corpus had no instance,
  so the corpus A/B here is only the fabrication control — it cannot see a silence either way.

  Gates: `swift test` 1357 passed / 0 failed (1352 before, +5 here); `smoke.sh` 160 passed / 0 failed;
  `ci/self-gate.sh` OK; `fuzz.py` 25 seeds passed; `fabrication_probe.py` OK.

### ⚠ Fixed

- **SOUNDNESS R725 (closing R721) — A FN-TYPED PARAMETER OF A NESTED `func` OR OF A CLOSURE REACHED NO
  INVOCATION-SITE AUTHORITY, so invoking it read SILENT-PURE — plus the third arm R721 named and left
  unprobed, the UNANNOTATED `var` twin of a visible closure literal.** Three spellings of one program
  disagreed with the enclosing body held byte-identical:

      func encl(_ cb: (String)->Void) { func inner(_ f: (String)->Void) { f("x") }; inner(cb) }   ABSENT
      func encl(_ cb: (String)->Void) { let g = { (f: (String)->Void) in f("x") }; g(cb) }        ABSENT
      func encl(_ cb: (String)->Void) { let g: ((String)->Void)->Void = { … }; g(cb) }            Unknown

  and a fourth, `var g = { }; g = x; g()`, was silent while `var g: () -> Void = { }; g = x; g()` one
  character away was honest. Every silent arm: `deny Unknown` **exit 0 → 1**, blanket AND scoped, over a
  callback that really deletes a file (each fixture `swiftc`-compiled and RUN — it prints
  `probe still exists == false`). Unlike R280/R720 the silence was **NOT call-site dependent** — identical
  with and without a caller, because nothing ever reached `callbackInvoked`.

  **TWO MECHANISMS, AND R721 STATED ONLY THE FIRST.** Measured by copying the parameter into a local
  (`let h = f; h("x")`), which DISCLOSES `callback:h` for the closure arm and stays ABSENT for the nested
  arm: a nested func's function-typed parameter was in **no index** (`parameterTypeNameForShadow`
  returned nil for a function type), while a closure's function-typed parameter **is** in `vars` under
  the reserved `FUNCTION_TYPE_ELEMENT` spelling and it was the BARE-INVOCATION chain that never asked —
  as was the alias spelling of the nested arm (`_ f: Cb`, recorded as `"Cb"` and never read). So the fix
  is `callableName`'s own third clause asked at the invocation site (§G — one authority, and
  `callableValue` already had it), plus the one index write the nested arm was missing.

  **`vars` AND NOT `fnTyped`, AND THE ORDER R721 PRICED WAS THE WRONG ONE.** That row proposed
  `fnTyped.insert` behind an addition to `ShadowSave`; `fnTyped`'s own `NameKeyedStateTests` entry
  classifies it `deliberatelyKept` *precisely so it is never scoped* ("an over-hedge on a shadowing
  binder costs precision where the clear would cost soundness"), so scoping it globally trades a
  documented hedge for a silence everywhere else. `vars` is already saved and restored per nested-func id
  by R534's `nestedFuncSavedVars` — no new map, no new disposition. The LOSS-direction regression R721
  predicted is real and gated: with an unscoped `fnTyped.insert` a same-named FREE function's `Env`
  DISAPPEARS from the row while the `Unknown` stays, so nothing looks wrong
  (`testASameNamedFreeFunctionSurvivesTheNestedParameterThatShadowedIt`, injected and measured red).

  **ADD-ONLY BY CONSTRUCTION, and the first cut was not — the A/B is what said so.** Written as an
  `else if` above the default arm it preempted that arm's call edge, and swift-nio's
  `EmbeddedChannelCore.addToBuffer` (`if let consume = consumer.popFirst() { consume(data) }` over an
  `inout Deque<(NIOAny) -> Void>`) kept its `Unknown` and its new `callback:consume` while **LOSING
  `DequeModule` from `invisible`** — on that row and 4 more by propagation, a move toward silence on the
  one channel that names what the scan could not see. Moved INSIDE the default arm: the edge is
  untouched and only the reason is added. CHANGED 9 → 5.

  **A/B, 25 real Swift packages, 53,037 rows: ADDED 0 / REMOVED 0 / CHANGED 5, buckets 1-2-3 all ZERO,
  REACH 16 hits across 7 of 25 entries.** All 5 audited in FULL (not sampled) and ground-truthed from
  SOURCE: swift-nio `CallbackList._run` (`while let f = pending.popFirst() { f() }`),
  swift-nio `EmbeddedChannelCore.addToBuffer`, GRDB `Database.setupBusyMode` (invokes an arbitrary
  `BusyCallback` inside the C busy handler), GRDB `FTS5RegisteredTokenizer.init` and swift-crypto
  `BoringSSLRSAPublicKey.Backing.getKeyPrimitives` — **the last two are the R725 nested-func shape in
  real third-party code** (`func withArrayOfCStrings(… _ accessor: (…) -> Result)` and
  `func getPrimitive(_ getPointer: (OpaquePointer?) -> UnsafePointer<BIGNUM>?)`). Every one a TRUE
  disclosure gain; no field lost a value at element level. **ONE REAL GATE FLIP, measured rather than
  predicted:** `deny Unknown Database.setupBusyMode` on GRDB 0 → 1, a true positive; blanket
  `deny Unknown` and `deny Db Unknown` were 1 on both arms. 1 row of 53,037 newly carries `Unknown`
  (0.0019%). **Chained arm byte-IDENTICAL on swift-nio-ssl with R700's precondition PROVEN first** —
  `swift package resolve`, 18 dep reports on `CANDOR_DEPS`, chained 534,975 bytes vs unchained 415,360,
  so the join really ran: this fix does not touch the §2 join.

  **THE `var` ARM'S COST IS RECALL-ONLY ON THIS CORPUS AND THAT IS WRITTEN DOWN RATHER THAN DISCOVERED
  LATER (§E1):** the `varhedge` probe fired **zero** times across all 25 packages, so the A/B says
  nothing about it. It is shipped because the annotated twin has charged exactly this hedge since before
  the row, so the change removes a disagreement rather than adding a disposition, and because R720
  DECLINED the mirror exemption on this very path with a measured counter-case. The narrowing that would
  price it — "hedge only when something reassigns the name" — would assert a visible closure literal is
  completely charged lexically, which this area has been wrong about twice (R97's residual, R124's type
  leak).

  **AND THE ADD-ONLY CLAIM IS NOW A TEST AND NOT ONLY AN A/B RESULT** —
  `testTheDisclosureIsAddedBesideTheCallEdgeAndNotInsteadOfIt` asserts the blind-module attribution the
  unresolved edge carries, so hoisting the arm back above `calls.append` goes red (`invisible` empties).
  `assert-audit.sh` is what asked for it: the claim was asserted in a comment and gated only by a corpus
  differential nobody re-runs.

  **DIRECTION: PURE OVER-DISCLOSURE — adds `Unknown`, removes nothing.** The near-miss is stated too:
  swift-crypto's `getPrimitive` is passed a named C function at BOTH its call sites, so its new hedge is
  redundant in fact — candor cannot resolve a nested func's parameter by position, and that is a precision
  cost, not an error.

  **SOUNDNESS R726, found by this lane's own trap injection and filed rather than fixed here:** R534's
  `nestedFuncSavedVars` RESTORE — which this fix's soundness argument rests on — had **no test**.
  Deleting it left **all 1350 tests green**, R534's own `nestedFuncShadow` included, because that test
  pins the INWARD direction and the restore is the OUTWARD one. Now gated by
  `testTheNestedParameterSpellingDoesNotOutliveTheNestedFunc`, whose discriminator has to be a unit where
  the nested parameter is bound and never invoked — every other arm carries a legitimate `Unknown` that
  masks the leak. The first version of the loss fixture had the same disease and is recorded in the file:
  written as ONE unit holding both the bare-call and argument positions it was VACUOUS, because the bare
  call keeps resolving and its `Env` masked the argument position losing its own.

- **SOUNDNESS R720 (closing R280, open since 2026-09-07) — CALLBACK-FLOW'S DISCHARGE TEST WAS VACUOUS
  FOR A DEFERRED NAME WITH NO PARAMETER POSITION, SO ONE CALL SITE DELETED THE DISCLOSURE.** A locally
  bound ANNOTATED closure variable — `let g: ([(String) -> Void]) -> Void = { … }; g(cbs)` — read
  `Unknown`/`callback:g` while its enclosing function had no caller and went **ABSENT the moment any
  call site existed**, which under ⟨0.21⟩ is an affirmative purity claim. Two BYTE-IDENTICAL bodies in
  one scan disagreed, so it is a measurement and not an inference.

  THE MECHANISM, measured at `796700a` and not taken from the 2026-09-07 row. `callbackInvoked` is named
  for fn-typed PARAMS, but the invocation site that fills it reads `fnTyped`, which also holds an
  ANNOTATED fn-typed LOCAL (the UNANNOTATED twin `remove`s the name at the binder, which is why only the
  annotated spelling was affected) and a nested function's or closure's own fn-typed parameter. For those
  `fnTypedParamIndex` yields nothing, so `deferredCallbacks[fq].indexes` was EMPTY and the per-caller
  discharge loop `for idx in info.indexes { … }` ran **zero times** over an initial
  `resolved = !argLists.isEmpty`. One tracked caller therefore discharged a deferral no call site can
  address; `allCallersResolved` stayed true, R125's `!allCallersResolved` branch never fired, and the
  `Unknown` reached neither the caller nor `fq`. With NO caller the `byCaller.isEmpty` fallback still
  marked the row, which is exactly why the trigger looked like "has a call site".

  Verified by `CANDOR_R127_PROBE`, which prints the verdict at the decision site:
  `runAllWithCaller callers=1 anyResolved=true allResolved=true` for the fixture, against
  `SelectableEventLoop._preconditionSafeToWait callers=1 anyResolved=false allResolved=false` and five
  more real-code siblings where an UNTRACKED caller had already made R125 fire and mask the hole.

  FIXED by recording the undischargeable names beside `deferredCallbacks` (`undischargeableCallbacks`)
  and marking `fq` from them after the per-caller judgment — only those names, never `info.names`, so the
  MIXED shape does not fabricate a `callback:` for the param that genuinely resolved.
  **FAILURE DIRECTION: ADD-ONLY BY CONSTRUCTION.** The block can insert an `Unknown` and a
  `callback:<n>`; no path through it removes either, and every caller-side write is untouched.

  THE FIRST ATTEMPT WAS NOT ADDITIVE AND THE LOSS AUDIT CAUGHT IT: taking the names OUT of `info.names`
  fixed `fq` and took the reason away from callers `callsiteArgs` never tracked — 4 rows lost their whole
  `unknownWhy` (`EventLoopFuture._wait`, `ErrorMessageGenerator.makeErrorMessage`, two
  `DetailViewController` members) while keeping `inferred: Unknown` by propagation. No gate flipped, and
  "the gate still fires" is a measurement of one corpus; the shipped form makes REMOVED 0 a property of
  the code.

  A/B — `bin/corpus-ab.py`, PRE `796700a` release binary vs POST, 16 Swift packages (alamofire,
  Kingfisher, SwiftyJSON, swift-algorithms, -argument-parser, -async-algorithms, -collections, -crypto,
  -http-types, -log, -metrics, -nio, -nio-http2, -nio-ssl, -numerics, candor-swift itself),
  **13,021 rows: ADDED 0  REMOVED 0  CHANGED 1** on the wide multiset key; `inferred` CHANGED 0;
  verdict buckets 1/2/3 all **0**. REACH **18 hits across 4 entries** (`CANDOR_R720_PROBE`), so the
  branch demonstrably ran: full audit of all 18 — 0 gate flips, 10 reason-gains (all on candor-swift's
  own `analyze`), 8 already-disclosed. A loss audit over the detail, CALIBRATED by injecting a POST
  `inferred` loss and a synthetic removed row and requiring both to be reported, found **0 losses**.

  ALSO CLOSES A SECOND SILENT UNDER-REPORT, which is where the value is: R97's own documented residual,
  `func r() { let c: (FileManager) -> Void = { fm in try? fm.removeItem(…) }; c(…) }`, was ABSENT with
  `deny Unknown r` exit **0** over a real file deletion. It now reads `Unknown`/`callback:c`, exit **1**.
  The `Fs` is still not RESOLVED (the closure parameter is unannotated) — a disclosed imprecision rather
  than a certified purity claim, which is the distinction the register exists for.

  THE CONTROL FOR THE LOSS DIRECTION IS CALIBRATED, not merely present:
  `testAnUntrackedCallerKeepsTheReasonItAlreadyReceived` pins an unqualified sibling-method caller and a
  CHA/protocol-union caller, both untracked by `callsiteArgs`. Re-applying the non-additive first attempt
  makes both read `unknownWhy: nil` while the two owner assertions beside them stay green, so a failure is
  attributable. That is the test the first attempt would have needed and did not have.

  THE PRICE, priced and shipped rather than exempted: a `let` bound to a VISIBLE closure literal with a
  pure body now carries a hedge whose honest answer is none. 3 arms in this repo's fixtures move
  (`BinderTypeAuthorityProcessTests` a17/a17c/a17d, each keeping the `Fs` it was written to protect) and
  **0 of 13,021 real rows**. The exemption was declined deliberately: it would assert that a visible
  closure literal is COMPLETELY charged lexically, narrowing a sound over-approximation on a property
  this area has been wrong about twice already (R97's residual, R124's type leak) — §F1 q5.

- **SOUNDNESS R704 — R585 CLOSED NINE METATYPE BINDERS FOR *LOCALLY DECLARED* TYPES, AND THE
  DEP-DECLARED/LOCAL AXIS WAS NEVER A COLUMN IN THAT TABLE.** A metatype receiver whose base type is
  declared by a CHAINED DEPENDENCY resolved to nothing — in **all ten binders, both halves, twenty arms**,
  the function PARAMETER (`b1`) included, **which R585's own table lists as a passing CONTROL** (R563/R584).
  `FnInfo.metatypeParams` reaches the collector only through `protoBoundParams`/`typeBoundParams`, and the
  Driver builds both by filtering on `localProtocolNames`/`localTypes`, so a foreign base entered neither
  map; the other five read sites each asked `localTypes.contains(base)` directly.

  MEASURED ONE TREE vs SPLIT on the same bytes (two SPM packages + `CANDOR_DEPS` against one package with
  the same two source sets as two targets; both arms `swift build`-ed, exit 0):

      let t: RBase.Type = RBase.self; t.go()    ONE TREE ['Env']   SPLIT  functions: []  analyzed.count 1
      _ t: RBase.Type;  t.go()   (b1, the       ONE TREE ['Env']   SPLIT  ABSENT
        parameter R585 calls a working control)
      RBase.go()   (literal, the CONTROL)       ONE TREE ['Env']   SPLIT ['Env']  ← resolved before and after

  `deny Env <fn>` 0 → 1 on every one of the twenty arms, and neither the blanket `deny Env` nor the hedged
  `deny Env Unknown` caught the metatype case: the callee's row was independently absent from the
  consumer's scope, so there was nothing for either form to see.

  THE FIX IS R584/R585's OWN RULE, applied across the boundary: **the binder spelling gets exactly the
  answer the type named LITERALLY gets.** One predicate — `metatypeBaseResolvable` — replaces the
  `localTypes` test at the five read sites, a fourth arm in the Driver routes a foreign-based metatype
  PARAMETER into `metatypeBinders` (seeded like `metatypeArrayParams`, so it rides the rebind/shadow
  lifecycle rather than sitting in a sixth immutable map), and the `if let t = t` unwrap re-records it
  through `metatypeOfExpr`. A LOCAL protocol base is deliberately EXCLUDED: it has its own read site
  (`typeReceiverProto` → the in-scan bounded CHA), and answering it here as well would change an answer
  that is already right.

  A/B — 14 real packages, 3,239 Swift files, 32,215 pre-rows / 32,213 post-rows (`bin/corpus-ab.py`, key
  entry+package+fn+hash over a multiset, WIDE value): **ADDED 0, REMOVED 2, CHANGED 1.** Verdict buckets:
  bucket 1 (a concrete effect gained) 0; bucket 2 (disclosure only) 1 = 0.0031%; **bucket 3 (a concrete
  effect LOST) 0.** REACH, measured with `CANDOR_R704_PROBE=1` rather than inferred from the diff: 45 hits
  across 5 of the 14 (swift-nio 12, swift-syntax 11, swift-argument-parser 9, vapor 8,
  swift-composable-architecture 5).

  **THE TWO REMOVALS ARE THE CLAIM UNDER TEST AND BOTH ARE GROUND-TRUTHED FROM SOURCE, NOT FROM candor.**
  swift-nio's `EmbeddedChannel.WrongTypeError.==` and `NIOAsyncTestingChannel.WrongTypeError.==` are
  `return lhs.expected == rhs.expected && lhs.actual == rhs.actual` over two `public let … : Any.Type`
  fields — stdlib metatype `==` and `Bool &&`, no effect. Pre-fix each carried `inferred: ['Unknown']`,
  `unknownWhy: ['dispatch:Swift.Error.&&']` and a SELF-RECURSIVE `calls` entry, both artefacts of exactly
  the fall-through this row fixes: `expected` had no type, so the chain landed on the ENCLOSING type and
  read `lhs.expected == rhs.expected` as `WrongTypeError.==`. The rows are now absent because the
  functions are pure. **That is a gate flip on real code and it is stated rather than buried:** scoped
  `deny Unknown EmbeddedChannel.WrongTypeError.==` over swift-nio goes **1 → 0**, and the source says 0 is
  right. The one CHANGED row (swift-composable-architecture `_EphemeralState.canSend`, whose protocol
  declares `static var actionType: Any.Type`) GAINS `Unknown` + `dispatch:CasePathable.||` where the
  function performs nothing — a false disclosure, 1 row, and its scoped gate goes 2 → 1. Both directions
  of the `&&`/`||` operator-receiver approximation are pre-existing; this change nets −1 fabricated hedge.

  ON THE LIVE CHAINED CORPUS R704 IS **SAFETY-ONLY, and that is written down now rather than discovered
  later** (§E1): 5 consumers with `swift package resolve` run and every `.build/checkouts` member scanned
  onto `CANDOR_DEPS` (nio-ssl, nio-http2, vapor, swift-async-algorithms, grpc-swift — 62 dependency
  reports, 5,145 rows), **16 REACH hits and ADDED 0 / REMOVED 0 / CHANGED 0.**

  §1b KILL SWITCH: `CANDOR_R704_OFF=1` restores the pre-fix answer, and that is MEASURED rather than
  asserted — the A/B of the 709311c binary against this one with the switch set is **ADDED 0, REMOVED 0,
  CHANGED 0 over 5,145 rows**. `CANDOR_R704_OFF=1 swift test --filter DepDeclaredAbstraction` reds the
  file: 6 of 12 cases FAIL. The 6 that stay green are the over-charge controls, the §E3 typecheck and the
  local-protocol discriminator — every one absence-shaped, so green under any degradation, and saying
  which is the point (§J).

- **SOUNDNESS R705 — AN ERASED DISPATCH OVER A DEPENDENCY'S ABSTRACTION WAS AN AFFIRMATIVE PURITY CLAIM.**
  A dependency declares the abstraction, the consumer declares its ONLY implementor and calls through the
  bound. Measured one tree vs split, one variable (the receiver's spelling):

      _ t: Sink / any Sink   (existential)   SPLIT ['Env']   TREE ['Env']   ← control, unchanged
      <T: Sink>(_ t: T)                      SPLIT  []       TREE ['Env']   `unresolved: false`
      _ t: some Sink                         SPLIT ABSENT    TREE ['Env']

  **THE OBVIOUS FIX IS WRONG, AND IT WAS MEASURED WRONG RATHER THAN ARGUED.** Making the erased spellings
  union the local conformers like the existential one reverses `d62dd69` and reds SIXTEEN assertions in
  `ScanBoundaryVeinProcessTests`, which pins that union as a FABRICATION with call sites that pass only the
  PURE conformer: `some P` / `<T: P>` is monomorphized BY THE CALLER (candor-rust reached the same
  conclusion from the other side — see `isOpaqueParam`). The union was implemented, those sixteen went
  red, and the erasure carve-out stays.

  WHAT IS WRONG IS THE OTHER CONJUNCT — the candor-rust R693 shape, two locally-correct decisions whose
  INTERSECTION is silent. The carve-out withholds the CHA edge (right), the ⟨0.39⟩ obligation-1 KEY is
  published for a consumer to answer (right), the §2 join finds no entry for it because a protocol
  requirement has no body in the owning package (right) — and the row comes out `inferred: []`,
  `unresolved: false`, while the LOCAL protocol-CHA loop answers the identical shape with `Unknown` +
  `dispatch:<P>.<member>`. The fix is that disclosure and nothing else: same reason string, same field,
  placed AFTER the join because `resolved` is the only thing that can tell "no witness anywhere" from "the
  dependency published the answer and the join is about to apply it" (04e, a dep whose protocol EXTENSION
  provides the member, still joins with no spurious `Unknown`). Fenced on ERASURE, on the abstraction
  being FOREIGN and not `STD_PURE_PROTOCOLS`/`RAW_VALUE_BASE_TYPES`, and on the file importing a CHAINED
  package — the third conjunct being the one the `<untyped>` disclosure beside it already carries, for its
  reason: unchained, the κ ledger's `invisible: [M]` already says it.

  `deny Env Unknown viaX` 0 → 1 and agreeing across the arms; a bare `deny Env viaX` still passes, which is
  correct rather than a shortfall — the scan does not know WHICH effect the caller's monomorphization
  performs. THE COST IN THE OTHER DIRECTION IS STATED: `deny Unknown` is now 1 on the split arm where the
  one-tree arm is 0, which is fail-closed.

  A/B on the LIVE chained corpus — 5 consumers, 62 dependency reports, `swift package resolve` run in each
  and the arms PROVEN to differ before any number was read (R700: without `.build/checkouts` the chained
  and unchained reports come back byte-identical; measured here 477,567 vs 356,225 bytes on nio-ssl) —
  5,145 pre-rows / 5,179 post-rows: **ADDED 34, REMOVED 0, CHANGED 39** (narrow `inferred` key: +34 −0 ~0).
  Verdict buckets: bucket 1 (a concrete effect gained) **0**; bucket 2 (disclosure only) **30 rows =
  0.579%**; bucket 3 (a concrete effect LOST) **0**. REACH with `CANDOR_R705_PROBE=1`: 207 hits across 2
  of the 5 (grpc-swift 204, vapor 3). On the 14 UNCHAINED packages REACH is **0 hits** — measured, not
  assumed: the chained-package conjunct means this cannot fire on a standalone scan.

  A DISCLOSURE-ONLY CHANGE — REMOVED 0, bucket 3 = 0, 30 rows of 5,179 — and the denominator is small, so
  the absolute count is the one to read. The silence it closes is a SHIPPED CARDINAL SIN: a consumer's own
  implementor of a dependency's abstraction, which is the case ⟨0.39⟩'s clause calls no longer acceptable.

  §1b: `CANDOR_R705_OFF=1` restores the pre-fix answer exactly (the same 0/0/0 A/B as R704 above, both
  switches set) and reds this file's R705 cases.

  **R706 IS FILED AND NOT FIXED, AND IT CORRECTS R698's PREMISE.** With ZERO implementors anywhere the
  one-tree arm discloses `Unknown` in all three spellings; after R705 the split arm does too — *except the
  EXISTENTIAL one*, which still reads `inferred: []` / `unresolved: false` while publishing a key whose
  owner has no body to answer it. So "the existential spelling is verifiably immune" is true of the
  local-implementor half and false of this one. It is not fixed here because R705's population is fenced by
  ERASURE, a property of the receiver's spelling; `any P` has no such fence — it is shaped exactly like an
  ordinary dependency-typed receiver, where the join answers and a hedge would be a false `Unknown` on
  every resolved dependency method call. `deny Unknown viaAny` is 0 / 1, and
  `testNoImplementorAnywhereIsNotAPurityClaim` asserts it AS IT IS so the row cannot change unnoticed.

  THE REMOVAL AUDIT, calibrated before it was believed (R701: a removal audit in this repo read
  `detail.changed` as `[key, values]` when the records are `[key, PRE, POST]`, skipped every loss test and
  printed a confident `0 losses`). This one asserts both record shapes, refuses the file if either is
  wrong, prints how many records it can SEE a loss in, and selftests on an injected loss first: **3
  records examined in the unchained arm, 2 carrying a loss (the two ground-truthed above); 39 records
  examined in the chained arm, 0 carrying a loss in ANY field** — `inferred`, `direct`, `declared`,
  `incomplete`, `invisible`, `unknownWhy`, `netClass`, `dispatchesOn`, `incompleteSurfaces`, `calls`, `fs`,
  `paths`, and `unresolved: true → false`.

- **SOUNDNESS R657 / R692 — A LOCAL ANSWER PREEMPTED THE CHAINED DEPENDENCY'S OWN ROW.** The
  external-supertype fallback mints `Unknown` + `dispatch:<sup>.<member>` for a member whose base candor
  cannot see, and sets `resolved = true` — the flag the §2 CANDOR_DEPS join ~380 lines down is gated on.
  So wherever it fired, **the dependency's published row for exactly that member was never read**, and the
  consumer read MORE CERTAINTY than the report it was handed (R692's cross-engine statement; candor-java's
  `crossDepJoin` gated on `effect == null` is the same shape one engine over).

  MEASURED AS ONE TREE vs SPLIT ACROSS A SCAN BOUNDARY — one program, the consumer's bytes, binary and
  policy held constant, the only variable being whether the dependency's sources sit inside the scanned
  tree:

      shape                                        ONE TREE          SPLIT + chained (pre-fix)
      `extension Chan: Marker { }`, `c.poke()`     ['Env'] exit 1    ['Unknown'] exit 0
      dep protocol-EXTENSION DEFAULT, `m.emit()`   ['Env'] exit 1    ['Unknown'] exit 0

  The second shape is not a retroactive conformance — a consumer's own `struct Mine: Sink` reaching a
  dependency's protocol-extension default hits the identical preemption — so the fix asks TWO keys, most
  specific first: `<pkg>#<type>.<member>` (a reorder of the key the ordinary join already forms) and
  `<pkg>#<sup>.<member>` (the member the fallback was about to blame, which the ordinary join cannot reach
  because its key names the LOCAL owner). One hit or nothing, as at every other join site. `deny Env
  Unknown` did catch both pre-fix, so this is a gate flip on the permissive side rather than silence.

  A/B on nio-ssl + nio-http2 with a LIVE chain against swift-nio (1,654 rows both arms):
  **ADDED 0, REMOVED 0, CHANGED 2 wide, CHANGED 0 on `inferred`, REACH 2 hits**; both changed rows trade
  `dispatch:ChannelCore.removeHandlers` for `dep:swift-nio#ChannelCore.removeHandlers(Channel)` — a
  disclosure reason improved, no effect gained or lost, no gate moved. The removal audit found and killed
  a regression in the first cut: hoisting the lookup above the `extSupers` test made it claim calls the
  old arm never claimed, and **91 rows silently lost a ⟨0.39⟩ `dispatchesOn` key** (R656's own class, via
  `extension EventLoopPromise where …`). It is now gated on a local answer EXISTING, which makes the
  change a reorder of two arms rather than a new claim on any call. `CANDOR_R657_OFF=1` restores the
  preempting order: with it set, exactly the two defect fixtures fail and all three controls pass.

- **SOUNDNESS R656 — A CONSUMER THAT WROTE AN `extension` ON A DEPENDENCY TYPE SILENCED EVERY MEMBER
  CALL ON THAT TYPE.** `pushType` puts whatever an `extension` extends into `localTypes` (so the
  extension's own members resolve) and deliberately NOT into `declaredTypes` (an extension does not
  redefine the type). `CallCollector`'s typed-local-receiver branch then fired on `localTypes`
  membership alone for any member κ does not know, emitting `typed: true` — and `typed` is the exact
  conjunct the Driver's §2 CANDOR_DEPS join is gated on. So the call resolved LOCALLY, found no unit,
  and was DROPPED with nothing asked of the dependency.

  MEASURED, one variable — the presence of a sibling file; both arms compile, same call site, same
  dependency, same binary, same policy:

      no sibling file          viaReceiver -> ['Env']   deny Env exit 1
      + `extension Chan { }`   viaReceiver ABSENT       deny Env exit 0     ← the cardinal sin

  **The failure is TOTAL rather than partial**: with no effect left, the function leaves `functions[]`
  entirely, and under ⟨0.21⟩ its absence from an `analyzed` scan is a positive claim of purity. The
  trigger is a consumer adding code to its OWN tree, which deletes a disclosure about a dependency.
  EVERY spelling fires — a method, a computed property, a `static let`, a nested type, a `typealias`,
  `private`/`fileprivate`, same file or sibling file, and an EMPTY `extension Chan { }` — so the fix
  cannot key on what the extension contains.

  The fix marks the receiver root as the call's `extOwner` when, and only when, `declaredTypes` does
  not hold it AND `rootOf` did not reach that root through an unexplained hop (R567(a)'s `opaqueHop`),
  and re-admits exactly those calls to the two Driver arms that ASK a dependency (the §2 join and the
  ⟨0.39⟩ obligation-1 / CHA arm). Local resolution keeps first refusal untouched — both arms run only
  when it resolved nothing — so a member the consumer's own extension really does provide still wins
  outright, and a genuinely DECLARED local type still shadows a same-named dependency type entirely
  (the GRDB `bind` discipline).

  **The `opaqueHop` conjunct was found by auditing this fix's own ADDED rows, not by reasoning.**
  Without it, vapor's `Request.Authentication.logout` — body `self.storage.withLock { … }`, whose
  `storage` is a hop this engine cannot type — published
  `swift-http-types#Request.Authentication.withLock`, a key naming a member the owner does not
  declare in a package that owns neither: R532b's class and R567(a)'s shape at a new site. Re-measured
  with the guard, it costs 33 of the 203 added rows and 2 of 723 `R651JOIN` hits, and **every one of
  the 33 carried NO effect** — the effect-bearing populations are byte-identical either way.

  LIVE IN SHIPPED LIBRARIES. `swift-nio-transport-services` writes `extension SocketAddress` (swift-nio's
  type) in `SocketAddress+NWEndpoint.swift`, and `NIOTSListenerBootstrap.bind(host:port:)` calls
  `SocketAddress.makeAddressResolvingHost(host, port:)`, whose swift-nio entry is `['Net','Unknown']`
  with `netClass: ['unknown-host']`. `deny Net NIOTSListenerBootstrap` went **exit 0 → exit 1** on that
  tree, one variable. `RediStack`'s `extension ChannelPipeline` is the same shape: `deny Env
  ChannelPipeline` **exit 0 → exit 1**.

  A/B, `bin/corpus-ab.py`, 16 real chained SwiftPM packages (swift-nio-extras, swift-nio-http2,
  swift-nio-ssl, vapor, async-http-client, postgres-nio, fluent-kit, jwt-kit, RediStack, websocket-kit,
  console-kit, swift-certificates, swift-nio-transport-services, swift-openapi-runtime,
  swift-algorithms, swift-async-algorithms), 16,261 analysed units, ONE binary with
  `CANDOR_R651_OFF=1` as the PRE arm:

      ADDED 170   REMOVED 0   CHANGED 1354 (wide) / 92 (inferred)      rows 9,903 -> 10,073

  **REMOVED 0, and across all 1,354 changed rows ZERO lost any effect** — every `inferred` move is a
  GAIN (Env 62, Unknown 26, Net 4 on changed rows; Env 11 on added rows). Of the 170 added rows, 123
  are real source functions returning to the report and 47 are downstream ⟨0.39⟩ obligation-2 union
  entries that stop being empty because their conformers' methods regained real effects. REACH on the
  post arm (`CANDOR_R651_PROBE=1`): 721 `R651JOIN` (the dependency actually answered) across 11
  entries, 1,049 `R651CHA` across 15, 3,161 `R651HIT` (branch reach) across 16.

  Gate flips: four BLANKET policies over all 16 packages is 64 runs and 0 flips — these libraries
  already trip every blanket gate in both arms, so that instrument is SATURATED and its zero says
  nothing. The two scoped flips above are the real measure.

  §1b: `CANDOR_R651_OFF=1` restores the silencing exactly — the two defect rows in
  `ExtensionOnDependencyTypeProcessTests` go RED under it and the six controls pass in both arms.

- **SOUNDNESS R649 — `depShadows` READ KEY EXISTENCE AS A DECLARATION, AND `pkg#<leaf>` IS MINTED FOR
  EVERY ENTRY, A METHOD'S LEAF INCLUDED.** The CANDOR_DEPS index publishes three key shapes per entry —
  `pkg#leaf`, `pkg#tail2`, `pkg#<full qual>` — as spellings a JOIN can ask on. A join reads the entry's
  VALUE and is gated on a unique hit, so a leaf key that over-matches costs an over-charge at worst.
  `depShadows` read the SAME key's existence as the proposition *"a chained dependency declares this bare
  name"*, and on a true answer it WITHDRAWS the platform κ classification of a free call. Same key,
  opposite failure direction.

  So a dependency that merely has a METHOD called `connect` silenced the POSIX free
  `connect(fd, &addr, len)` in every file importing it. MEASURED, one variable — the dependency member's
  NAME; same consumer text, same binary, same policy:

      dep `Chan.connectX`   posixClient -> ['Net']   deny Net exit 1
      dep `Chan.connect`    posixClient -> ['Env']   deny Net exit 0     ← the cardinal sin

  and the second row is not merely silent: the unqualified-call join finds that same bare key and
  attaches the METHOD's effects, so the real `Net` is replaced by a fabricated `Env`. The κ free names
  that are also ordinary method leaves are `connect`, `write`, `File`, `Folder`, `Date`, `UUID`,
  `Process`, `Pipe`, `FileHandle`, `fopen`, `sendmsg`.

  **NOT INTRODUCED BY R567(b) (`8931087`), which is what the report that opened this said.** `pkg#<leaf>`
  has been minted for every entry since the three-shape key set existed; `8931087` added only the BARE
  (de-suffixed) spelling, which widened the same hole to OVERLOADED members. Run under that commit's own
  `CANDOR_R567B_OFF=1` kill switch, the SINGLE-SIGNATURE arm is still exit 0 and only the overloaded arm
  recovers — so the proposed remedy (restrict the R567(b) widening) would have closed half of it and read
  as a fix.

  **THE FIX IS A SECOND, NARROWER INDEX, NOT A WITHDRAWN KEY.** `DepIndex.freeLeaves` holds the leaf of a
  ONE-SEGMENT qual only — a free function or a global, which is the whole of what a bare unqualified name
  can DECLARE — and `depShadows` asks that. `byKey` is untouched, so no join changes and R567(b)'s
  fixture still passes; only the membership test moves, and it moves in the direction that RESTORES a κ
  effect. A dep TYPE named `File` is deliberately still not a shadow: it is published as `File.init`, a
  two-segment qual, so `depShadows("File")` was already false for it and making it true would SUPPRESS a
  κ ctor — the silent direction.

  **EXPOSURE CENSUS — 29 real resolved SwiftPM dependency checkouts, 40,199 published entries (39,391
  method-shaped).** Five κ free names are published as a dependency METHOD leaf, i.e. withdrawn from
  every importer: `connect` (swift-nio, swift-nio-extras, swift-nio-transport-services), `sendmsg`,
  `recvmsg`, `getenv` (swift-nio), `fopen` (swift-nio-ssl). swift-nio is the most-chained Swift server
  dependency there is.

  **A/B — `bin/corpus-ab.py` (never a fresh `ab.py` — R288), ONE BINARY for both arms via
  `CANDOR_R616_OFF=1`, 6 SwiftPM packages scanned END TO END** (swift-nio-http2, swift-nio-ssl,
  swift-nio-extras, swift-algorithms, swift-async-algorithms, vapor — each arm rescanning all 29 of its
  own resolved checkouts to produce its own dep reports): **ADDED 0, REMOVED 0, CHANGED 0 over 4,142
  rows**, on every key and on the wide value.

  **REACH — 161 hits across 5 of the 6 packages** (`CANDOR_R649_DEBUG=1` prints one line per call where
  the old membership test and the new predicate DISAGREE), so this is NOT an untested branch. The
  zero-diff is explained rather than hoped: all 16 distinct disagreeing names (`preconditionFailure` 120,
  `withUnsafeBytes` 13, `swap` 9, `writeInteger` 4, `inet_pton`/`inet_ntop`/`min` 2 each, and nine
  singletons) are names `kappaFree` returns nil for, so the shadow it withdraws had nothing to withdraw.
  None of the six consumers calls a κ-classified free name that a dependency also spells as a method.

  **RECALL HUNT, because a corpus that reaches the branch and not the OUTCOME is not evidence about the
  outcome (§E1).** A consumer package depending on the REAL swift-nio checkout — it compiles and runs —
  with `import Darwin; import NIOCore` and a POSIX `connect(fd, sa, len)`:

      UNCHAINED (ground truth)   rawConnect -> ['Net']
      PRE-R649, swift-nio chained   rawConnect -> ['Clock','Env','Net','Unknown']  + 40 unknownWhy tokens
      POST-R649                     rawConnect -> ['Net']

  The pre-image is swift-nio's ~50-entry `connect` union — `ClientBootstrap.connect(String,Int)`,
  `Socket.connect(SocketAddress)`, `Posix.connect` and the rest — fabricated wholesale onto a call to
  connect(2). It kept `Net` only by accident (one `DatagramBootstrap.connect` overload carries it), which
  is why the gate did not catch it. **This is the whole removal set of the change on real code: ONE row,
  three effects (`Clock`, `Env`, `Unknown`), all traced by hand, all fabrications, and the unchained arm
  is the independent ground truth that `['Net']` is the right answer.**

  §1b CALIBRATION — `CANDOR_R616_OFF=1` restores the old membership test and
  `DepFreeNameShadowProcessTests` goes RED, 2 tests / 4 assertions:

      testADependencyMethodLeafIsNotAFreeNameAndMustNotShadowTheKappaTable FAILED
        Optional(Set(["Env"])) is not equal to Optional(Set(["Net"]))   and   0 is not equal to 1
      testAnOverloadedDependencyMethodLeafIsAlsoNotAFreeName FAILED       (same two)
      testControlTheRenamedDependencyMemberLeavesTheKappaAnswerAlone PASSED   in both arms
      testControlARealDependencyFreeFunctionStillShadowsTheKappaTable PASSED  in both arms
      testControlADependencyFreeFunctionShadowingAKappaCtorName       PASSED  in both arms

  …and with `CANDOR_R616_OFF=1 CANDOR_R567B_OFF=1` together (the pre-`8931087` key set AND the pre-R649
  predicate) the single-signature test still FAILS while the overloaded one PASSES — which is the run
  that dates the defect rather than reasoning about it.

  **§K, THE LESSON.** `8931087`'s safety sentence — *"Purely ADDITIVE — `insert` UNIONS and never
  withdraws, so no key that worked can stop working"* — is TRUE ABOUT THE INDEX and was read as true
  about the behaviour. A consumer that reads key EXISTENCE as a predicate withdraws on a MEMBERSHIP
  TEST, not on a value, so "additive to the index" says nothing about it. **Before widening a key, list
  every consumer and ask which of them reads the VALUE and which reads the KEY'S EXISTENCE.**

  GATES: swift test 1308 passed / 0 failures; smoke.sh 160 passed 0 failed; fuzz.py 25 seeds passed
  0 failed; fabrication_probe.py OK — no fabrication, no lost control; ci/self-gate.sh OK. Four-way
  conformance NOT run — shared instrument, another engine in flight.

- **SOUNDNESS R585 — EVERY BINDER OF A METATYPE EXCEPT THE PARAMETER CLAUSE WAS SILENT, AND THE
  PARAMETER SPELLING OF THE IDENTICAL CALL ALREADY RESOLVED.** `CandorCore.typeName` has no
  `MetatypeTypeSyntax` case, so `.Type` survived in exactly ONE index — `FnInfo.metatypeParams`,
  written from the parameter clause alone — and every other way of binding the same value resolved to
  nothing. R563 closed the protocol half and R584 the class half; both closed them for one binder.

  **NINE BINDERS × BOTH HALVES = EIGHTEEN ARMS, every one ABSENT from `functions[]` over a body that
  executes `URLSession.dataTask`, with `deny Net` and `pure` both exit 0**: a local `let` and a `var`
  with an `X.Type` annotation; a stored or computed PROPERTY of metatype type; a closure parameter; a
  for-in over `[X.Type]`; a module-scope global; an unwrapped `X.Type?`; a function RETURN bound to a
  local; an enum payload via `case let`. The two controls that make this a binder gap rather than a
  dispatch design are in the same file, one hierarchy and one sink away: the literal `CBase.validate()`
  and the parameter `_ t: CBase.Type` both resolved before and after. A tenth spelling was found by the
  corpus rather than by enumeration — the ITERATOR element of a metatype array
  (`validators.map { v in v.validate() }`), which is swift-argument-parser's idiom and which the for-in
  binder does not reach.

  **A/B — 15 real packages, 3,194 Swift files, 32,764 pre-rows / 32,783 post-rows** (`bin/corpus-ab.py`,
  key `entry+package+fn+hash` over a multiset, WIDE value): **ADDED 19, REMOVED 0, CHANGED 156**
  (narrow `inferred` key: ADDED 19, REMOVED 0, CHANGED 2). **Zero removals in EVERY field** —
  `dispatchesOn` +283/-0, `invisible` +125/-0, `calls` +18/-0, `inferred` +2/-0, `incomplete` +2/-0,
  `fs` +2/-0, `direct` +1/-0, `unknownWhy` +1/-0. The ⟨0.39⟩ wire gained keys and lost none, which is
  the regression R584's own A/B caught and this one was run to re-ask.

  **REACH, measured with `CANDOR_R585_PROBE=1` rather than inferred from the diff: 81 hits across 3 of
  the 15 packages** — swift-argument-parser 52, swift-syntax 28, swift-format 1. By resolution site:
  48 through the bare-identifier resolver (a metatype PROPERTY read through implicit `self`, or a
  binding a closure/`case` arm had already typed), 18 through the explicit `base.member` PROPERTY walk,
  8 through the iterator ELEMENT of a metatype array, 5 through an enum PAYLOAD, 2 through a metatype
  RETURN. **The local
  `let`/`var`, the closure parameter, the for-in, the global and the optional parameter got ZERO hits
  on this corpus and are SAFETY-ONLY there**, stated at the time of writing rather than discovered
  later; a source census says why — the corpus declares 4 annotated metatype locals (all in a parser
  TEST fixture), 0 closure-parameter spellings and 0 module-scope metatype globals.

  **EVERY NEW CONCRETE EFFECT TRACED TO A BODY.** The only new effect in the whole A/B is `Fs read` on
  `ParsableArguments.parse`/`parseOrExit`, and its first hop is
  `internal static var asCommand: ParsableCommand.Type` + `self.asCommand.parseAsRoot(arguments)` —
  written in the source, one hop, no new approximation: `ParsableCommand.parseAsRoot` was ALREADY
  `['Fs','Unknown']` pre-fix, through the bounded CHA over `parsedCommand.validate()` reaching
  `GenerateManual.validate`'s `FileManager.default.fileExists`. Everything else added is `Unknown`
  (disclosure) or an empty effect set. The 13 swift-syntax rows are one mechanism —
  `SyntaxKind.syntaxNodeType: SyntaxProtocol.Type` reached as `self.raw.kind.syntaxNodeType.init(self)!`
  — and swift-format's are `RuleBasedFindingCategory.ruleType: Rule.Type`, both pure or `Unknown`.

  **THE OVER-CHARGE CONTROL WAS THE DELIVERABLE, and there are three of them, all compiling and
  RUNNING (§E3).** A PURE hierarchy driven through all nine binders gains nothing (20 arms, blanket
  `deny Net Fs Env` exit 0 on each, with `NBase.reaches` caught on the same bytes so the gate is proven
  able to fail). An EFFECTFUL neighbour type bound through the same binders, calling only its INERT
  member, is not charged — so the fix charges the CALL, not the TYPE. And a rebind of the same NAME to
  an ordinary value drops the metatype binding (`rebound` pure, `reallyFires` `['Net']` as the
  discriminating control) — `metatypeBinders` is a per-binding fact and rides `clearBindingTypeOnly`
  and `snapshotType`/`restoreType` with `vars`, which `NameKeyedStateTests` now requires in writing.

  **§1b:** `CANDOR_R585_OFF=1` restores the pre-fix answer exactly — measured against a binary built at
  `8067f4a`, both say 4 of the 22 fixture arms resolve and the same four. The switch is deliberately NOT
  stripped from the test harness's child environment, so
  `CANDOR_R585_OFF=1 swift test --filter MetatypeBinder` reds the file: **4 of 7 cases FAIL, 69
  assertions.** The three that stay green are the three whose assertions are absence-shaped.

  **TWO RESIDUALS, stated rather than hedged.** A metatype reached through a TRANSFORM CHAIN
  (`ts.filter { … }.first`) is not followed — `elementTypeOf` earns that recursion through an index this
  one does not have, and a second partial copy of that walk is the two-implementations-of-one-question
  shape (§F1.3). And a function LEAF that returns a metatype in one declaration and an ordinary type in
  another is refused in BOTH maps: ambiguous, never guessed, the ordinary returns index's own rule. It
  takes two guards to hold, one per file in `DeclCollector.recordReturn` and one across files in the
  Driver, because neither can see what the other sees.

- **SOUNDNESS R610 — A BINDING LAUNDERED THE GUESS R567(a) REFUSES.** R567(a) made the §2 key site
  refuse a receiver whose chain walked through a member this engine could not type. `vars` records a
  binder's NAME and its ANSWER and not the fact that the answer was `rootOf`'s outer-base CONVENTION,
  so `if let l = c.maybeLoop { l.spin() }` resolved `l` straight out of `vars` with `opaqueHop` false,
  the refusal was never asked, and the key was exactly the one R567(a) exists to stop.

  **FOUND WHILE RE-PRICING THE ⟨0.39⟩ DISPATCH-UNION FOLLOW-UP, on real code:** nio-ssl's `NIOSSLHandler.swift:631` writes
  `if let syncOptions = context.channel.syncOptions { syncOptions.getOption(…) }` and published
  `swift-nio#ChannelHandlerContext.getOption` — a member `ChannelHandlerContext` does not declare —
  through R567(a) untouched. One variable in the fixture: the SPELLING of the receiver, written out or
  bound first. Pre-fix the bound spelling answered with confidence where the direct spelling disclosed.
  As shipped (R836) both spellings keep the release's key and both disclose, so they AGREE — which is the
  property this entry protects; the decoy `Fs` itself is the release's, kept in both.

  The flag now travels with the type through all six binder arms that derive one from `rootOf`, and is
  dropped with it in `clearBindingTypeOnly`. `NameKeyedStateTests` — which caught the new property
  unclassified on its first run — records the disposition and the direction it fails in.

- **SOUNDNESS R567(a) — THE §2 DISPATCH KEY TOOK THE OUTER BASE'S TYPE FOR A MEMBER-CHAIN RECEIVER.**
  `rootOf` deliberately keeps the outer base's type when a `.member` hop is not a known field, element
  accessor or tuple member — the whole κ static-chain idiom rides on that fallback
  (`FileManager.default.removeItem`, `ProcessInfo.processInfo.environment`). It is a CONVENTION about
  singletons, not a resolution, and ⟨0.39⟩ obligation 1's publish site and the §2 join both read it as
  one: `channel.embeddedEventLoop.run()` published `swift-nio#EmbeddedChannel.run`, a member the outer
  base does not have. 13 of the 18 sites of swift's R533 measurement.

  **AND IT IS NOT MERELY AN UNJOINABLE KEY.** Where the outer base happens to declare the same leaf the
  join lands on the WRONG MEMBER. Measured, one variable — the dependency's own source; same consumer
  text, same binary, `Loop.spin -> Env`, `Channel.spin -> Fs`, consumer `c.loop.spin()`:
  pre-fix `inferred ['Fs']`, `deny Env` **exit 0** over code that reads the environment and `deny Fs`
  **exit 1** over code that opens no file. A fabrication and a silent under-report at once.

  AS SHIPPED, THE ROW DISCLOSES AND THE KEY STAYS (R836). The first cut DROPPED the key and disclosed
  only in a chained scan; that removed correct charges along with the decoy (`n.parent.visit()` on a
  self-typed hop, `Theme.dark.apply()`) and left a standalone producer silent. Nothing on the wire says
  which a hop is, so the release's key is kept as a floor and the row carries `Unknown`
  (`dispatch:untyped cross-package receiver`) beside it: `deny Env Unknown` now fires over
  `c.loop.spin()` (exit 0 on v0.39.2), and `deny Fs` still exits 1 there, as on v0.39.2 — the decoy is
  the named residual. The signal comes from `rootOf` itself (`opaqueHop`), the one authority on what a
  spelling denotes.

- **SOUNDNESS R567(b) — AN OVERLOADED DEPENDENCY METHOD WAS UNREACHABLE BY THE CONSUMER'S §2 KEY.**
  This engine suffixes a unit name with its param types as soon as that name has two signatures
  (`EmbeddedChannel.finish()` / `.finish(Bool)`), and the wire `hash` is that unit name. **A Swift call
  site carries no signature**, so a consumer can only form the bare `pkg#Type.member` and matched
  neither spelling. The free-function half of this was closed in 0.33.0 (`shellOut`); its comment
  declined the METHOD case on the reasoning that an overloaded method "is already reached through its
  OWNER type" — which conflates naming the TYPE with spelling the LEAF. The owner is present and
  correct in all three keys and the join still missed. Fixed by publishing the BARE spelling of all
  three key shapes, not a fourth shape. `insert` unions WITHIN a report, but "nothing that worked can stop
  working", as first written here, was false ACROSS reports: the new bare keys made two chained packages
  answer one key, and the join dropped an ambiguous key instead of unioning it (RxAlamofire's four
  `ObservableType.validate` rows went from `['Unknown']` to absent). Closed below, per SPEC ⟨0.25⟩.

  UNION, never narrowed by arity: the wire key records param TYPES and not DEFAULTS, so `finish(Bool)`
  is the real callee of a zero-argument `finish()` call whenever that parameter has a default.
  `testTheUnionOverchargesAPureOverloadAndThatIsTheDeclaredTrade` pins the stated cost.

- **SOUNDNESS R593 — ONE MODULE IMPORTED TWICE WAS COUNTED AS TWO CANDIDATES.**
  `foreignOwnerModule` gates on `cands.count == 1` — the never-guess rule — over a filter of
  `fileImports[file]`, which is a `[String: [String]]`: **a LIST.** So the rule refused on an ambiguity
  that does not exist, and the cross-platform `#if` idiom produces that shape as a matter of course
  (swift-nio's `NIOFileSystem/FileInfo.swift` imports `CNIOLinux` under both `canImport(Glibc)` and
  `canImport(Musl)`). Deduped with a `Set`.

  **THE ORDER IS THE MEASUREMENT, not a preference.** Landing this AFTER R592: 11 packages, probe
  `R593HIT` **84 hits across 5 files**, A/B **ADDED 0 REMOVED 0 CHANGED 0** — reached and inert, because
  after R592 every duplicated candidate on that corpus is a C target of the scanning package and the
  verdict is `NONE` either way. Landing it FIRST would instead have turned 4 of those 5 files
  (`FileInfo`, `FileDescriptor+Syscalls`, `Mocking`, `SystemFileHandle` — `["CNIOLinux","CNIOLinux"]` →
  one candidate) into 4 MORE misattributed `CNIOLinux#…` keys.

  The corpus therefore cannot demonstrate the gain, and the fixture is what does:
  `DuplicatedImportOwnerVoteProcessTests` duplicates a GENUINE dependency import across two mutually
  exclusive `#if` arms. Calibrated by reverting the `Set(...)` — `useBackend` publishes nothing pre-fix
  and `["RatesPkg#Backend.size"]` after.

- **SOUNDNESS R603 — ⟨0.39⟩ OBLIGATION 2's OWNER VOTE COUNTED MODULES WHERE THE THING IT ASSIGNS IS A
  PACKAGE.** `abstractionOwnerPkg` was filled from `Set(files.compactMap { foreignOwnerModule(...) })`
  under a `count == 1` never-guess gate. The gate is right; the unit was wrong. A consumer conforming to
  ONE dependency's protocol across two files importing two modules **of that same package** —
  `import NIOTLS` here, `import NIOFoundationCompat` there, both `swift-nio` — read as two owners and the
  entry was dropped. `Deps.chainedPkgs` already carries this rationale for the join half; this is R565's
  module-vs-package confusion at the one site R565 did not reach.

  FOUND BY FIXING R592. Un-suppressing `NIOSSL/NIOSSLHandler.swift` gave the vote a second module of
  `swift-nio`, and **36 `swift-nio#ChannelInboundHandler.*` union entries carrying `Env`/`Net`/`Fs`/
  `Unknown` vanished**. Counting the vote in packages restores all 36.

  MEASURED, nio-ssl + its 6 resolved checkouts as a dep index, HEAD → R592+R603:
  `bin/corpus-ab.py` **ADDED 213 REMOVED 278 CHANGED 135**, REACH 1 hit (`R603HIT`, abstraction
  `Backend`… `ChannelInboundHandler` on the real tree). **Every one of the 278 removals is a
  `CNIOBoringSSL#` union entry** naming nio-ssl's own C shim as the owner of `Equatable`, `Hashable`,
  `CustomStringConvertible` — unjoinable in both directions; 211 of the 213 additions are correct
  `swift-nio#` entries. Union rows 334 → 267, and **0 `swift-nio#` entries are lost against HEAD**.

  INERT WHERE THE INDEX IS EMPTY, and the probe is why that is stated rather than assumed: with no
  readable dependency manifest `pkgOfModule` falls back to the module name, `pkgs == mods`, and the
  verdict is unchanged — A/B over the 11 unresolved packages is **ADDED 0 REMOVED 0 CHANGED 0**.

  FIXTURE: `UnionOwnerPackageVoteProcessTests`, two arms differing only in whether the two modules live
  in one package or two. Calibrated by reverting the line — the defect arm goes RED (`[:]` vs
  `["RatesPkg#Backend.size": ["Fs"]]`); **the never-guess CONTROL stays green in both**, which is what
  proves the dedup did not collapse the rule it is counted under.

- **SOUNDNESS R592 — swift ATTRIBUTED ⟨0.39⟩ KEYS TO THE SCANNED PACKAGE'S OWN C TARGETS.**
  `Driver.foreignOwnerModule` names the owner of a foreign abstraction as the file's one import that its
  target DECLARES and that `importableByFile` does not hold. `importableByFile` is `declaredNames`
  INTERSECTED WITH `analyzedTargets`, and that intersection answers *did this run read it*, not *is it
  ours* — **a C target has no `.swift` files, so no run can ever read one**, leaving the package's own C
  targets as the sole surviving "foreign" candidate. A target of the file's own package is now excluded,
  analyzed or not.

  BOTH ERROR DIRECTIONS WERE LIVE: **(a) MISATTRIBUTION** — keys like `CNIOLinux#Swift.type`, whose
  package half no producer's hash can equal, so obligations 1 and 2 can never be joined; **(b)
  SUPPRESSION** — a C target beside the genuine foreign import made `cands.count == 2`, the never-guess
  rule fired, and the real owner's key was dropped outright. So keys APPEAR as well as disappear.

  MEASURED at `96211f0`, 11 real packages, 16,428 analyzed units, one variable (this filter): 21,807
  `dispatchesOn` occurrences, 4,952 foreign-prefixed, **4,880 of those (98.5%) prefixed with a C target
  of the package being scanned** — CNIOLinux 3,071, CNIOWindows 1,205, CNIOBoringSSL 587, CNIOAtomics 14,
  CNIOLLHTTP 3. After: **C-target-prefixed keys 0**, foreign-prefixed 1,412. File granularity — CORRECTED
  after this entry was first written, by classifying each name against the scanned package's own target
  source roots instead of a `name:` regex over its manifest, which also matches `.product(name:)` and so
  counted four genuinely foreign modules as local: **43 files published an owner, 36 of them naming a
  target of their own package and 7 a genuine foreign module; 19 files were suppressed and 18 of the 19
  by an own-package target** — the nineteenth (`NIOHTTP2/HTTP2StreamChannel.swift`, `[Atomics,
  NIOConcurrencyHelpers]`) is a genuine two-package ambiguity this row does not touch. `bin/corpus-ab.py` (unit key, wide value): **ADDED 203 REMOVED 862 CHANGED 617**, REACH
  409 hits / 2 entries (`CANDOR_R592_PROBE`). Of the 862 removals, 825 are C-target-prefixed keys going
  away; 5 are ordinary rows whose only content was such a key (`inferred` empty before and after).

  CHAINED-ARM AUDIT, nio-ssl with its 6 resolved checkouts scanned into a dep index: `dispatchesOn`
  769 → 1,522; **22 of 22 removed keys named `CNIOBoringSSL` for a type that target does not have**
  (`ByteBuffer`, `EventLoop`, `Hasher`, `Unmanaged`, stdlib); **22 of 23 added keys are correct and
  joinable** (`swift-nio#ChannelHandlerContext.fireChannelRead` and siblings, from the un-suppressed
  `NIOSSL/NIOSSLHandler.swift`). The 23rd, `swift-nio#BufferedWrite.fail`, names a `private typealias`
  local to that file — R567's class, pre-existing at the publish site and reported, not introduced here.

  **AND THIS COMMIT ALONE OPENS A LOSS THE NEXT ONE CLOSES.** Un-suppressing that file gives obligation
  2's owner vote two MODULES of one PACKAGE (`NIOTLS` + `NIOFoundationCompat`, both `swift-nio`), its
  `mods.count == 1` gate refuses, and **36 correct `swift-nio#ChannelInboundHandler.*` union entries
  carrying real effects disappear** in the chained arm. That is R565's module-vs-package confusion at the
  one site R565 did not reach; it is filed and fixed as R603 in the following commit.

  FIXTURE: `OwnPackageCTargetOwnerProcessTests` drives BOTH directions from one tree, because a test for
  either alone passes with the other still broken (§A.2). Calibrated by reverting the one conjunct —
  `describe -> ["CShim#Swift.type"]` vs `[]` and `useBackend -> []` vs `["RatesPkg#Backend.size"]`, both
  RED pre-fix, both green after.

- **SOUNDNESS R127 — ONE RESOLVED CALLER WAS ENOUGH TO LEAVE A HIGHER-ORDER FUNCTION'S OWN ROW
  SILENT.** The callback-flow deferral marked the HOF's own node only when NOT ONE of its callers
  resolved (`anyCallerResolved`). When SOME caller resolved and another did not, the HOF — a function
  that provably invokes an unaddressable value on the unresolved path — stayed ABSENT from `functions`,
  which under ⟨0.21⟩ is a positive purity claim. Measured on the fixture: `deny Unknown Box.hof`
  **exit 0 → 1**. The quantifier is now ALL.

  THE PRECISION COST IS THE ONE THE ROW PRICED, and it is measured at ZERO rather than argued: the
  caller that resolved precisely inherits the HOF's `Unknown` over the ordinary call edge
  (`["Fs"] → ["Fs", "Unknown"]` on the fixture — a false disclosure, the cheap direction against a
  silent under-report). Re-measured after R563 moved resolution rates, with a counter at the decision
  site (`CANDOR_R127_PROBE`, calibrated: it prints the mixed line on the fixture, so the zero can fail):
  **419 HOF deferral sites across 12 real packages — 418 with no caller resolved, 1 with every caller
  resolved, 0 MIXED.** The corpus A/B is therefore byte-identical (12,346 rows, ADDED/REMOVED/CHANGED
  0/0/0 on every key, REACH 419 hits across 11 entries) and is **SAFETY-ONLY**, recorded as such here
  rather than discovered later. All-callers-resolved is still silent and is not the same residual: with
  no unaddressed invocation left there is nothing to disclose.

- **SOUNDNESS R565 — A MODULE IS NOT A PACKAGE, AND THE ENTIRE §2 CHAIN WAS ASKING WITH THE WRONG ONE.**
  Every §2 join gate read `deps.isChained(m)` with an `m` straight out of `fileImports` — a MODULE — while
  every key in the index is `<PACKAGE>#<qual>`, because SPEC §2 ⟨0.39⟩ obligation 2 says the key is
  "fully qualified in the OWNING package's namespace, the same namespace that package's entry hashes
  use". For any dependency whose `Package(name:)` differs from its module names — `swift-nio`/`NIOCore`,
  `swift-collections`/`DequeModule`, `swift-atomics`/`Atomics`, i.e. the normal shape of a real SwiftPM
  dependency — the chain was a NO-OP: the report was loaded, parsed, indexed and never consulted. The κ
  coverage ledger and the per-fn `invisible` hedge had the identical confusion one direction over, so a
  genuinely covered package kept being named a blind spot.

  MEASURED, one variable — the dependency manifest's `Package(name:)` string; same sources, same
  `.package(path:)` reference, same `.product(name:package:)`, same binary:

      Package(name: "RatesDep"),  module RatesCore   go -> []       invisible:[RatesCore]   deny Fs exit 0
      Package(name: "RatesCore"), module RatesCore   go -> ['Fs']                           deny Fs exit 1

  AND ON REAL PACKAGES, 4 SwiftPM packages scanned against reports for their 16 resolved checkouts
  (nio-http2, nio-ssl, swift-async-algorithms, swift-algorithms; 1,801 pre rows / 1,979 post):
  **`dep:` join-provenance tokens 0 → 1,041** — the chain had never once been consulted — with
  ADDED 362 / REMOVED 184 / CHANGED 779 on the unit key (wide value), **0 effects lost across all 779
  changed rows** and Env +448, Unknown +105, Clock +15 gained. Of the 184 removals, 170 are
  `interfaceUnion` entries re-keyed from a module name to the owning package (obligation 2's half of the
  same defect: a key no producer's hash prefix can equal and no consumer can join) and the remaining 14
  are `inferred: []` rows whose only content was an `invisible` hedge over a package a trusted chained
  report now legitimately covers (§2 rule 3). Ground-truthed from SOURCE, not from candor's own report:
  the +Env on nio-http2's `HTTP2StreamChannel.configure` traces through `swift-nio#EventLoop.execute` to
  `getenv("SWIFTNIO_STRICT")` at `NIOPosix/SelectableEventLoop.swift:100`.

  The map is built from **the DEPENDENCY's own manifest** (`CandorCore.dependencyModulePackages`), never
  from the consumer's `.product(name:package:)`: that `package:` string is an SPM IDENTITY — case
  insensitive, and for a path dependency the DIRECTORY name rather than `Package(name:)` (conformance
  PART 92 writes `.product(name: "Iface", package: "iface")` against a `Package(name: "Iface")`) — so
  resolving through it would need a case-folding guess this does not have to make. `parsePackageName` is
  THE writer's parse, so the map's value and a chained report's prefix cannot drift (R559). Two packages
  declaring one module name DROP it and the module falls back to ITSELF, which is exactly the pre-fix
  key: every entry the map lacks is a no-change. PART 92's ten swift arms are byte-identical pre/post.

  BOTH ⟨0.39⟩ PUBLISH SITES MOVE WITH THE ASK. Obligation 1's `dispatchesOn` and obligation 2's
  `interfaceUnion` hash are ONE namespace — `applyDepEntry` feeds a `dispatchesOn` key straight to
  `deps.lookup(k)` and to `unionOwnImplementors`, which compares it against `abstractionOwnerPkg` — so
  package-qualifying one and not the other makes the join silently miss. 21 rows moved keys such as
  `NIOEmbedded#EmbeddedChannel.finish` → `swift-nio#EmbeddedChannel.finish`. The map is built
  UNCONDITIONALLY for the same reason: gating it on "some report is chained" would make
  `candor-swift .` and `CANDOR_DEPS=… candor-swift .` publish different wire keys over one tree.

- **SOUNDNESS R584 — THE CLASS HALF OF TYPE-RECEIVER DISPATCH WAS SILENT IN EVERY SPELLING, WHILE THE
  PROTOCOL TWIN OF EACH ALREADY RESOLVED.** [[R563]] closed the protocol half; the class half was never
  asked (§9 — an audit scoped to the shape in hand). Over a body that executes `URLSession.dataTask`,
  with `deny Net <fn>` AND `pure <fn>` both exit 0 on all of them:

      func f<P: EffBase>(_ t: P.Type) { P.make() }         ABSENT   →  [Net]  deny/pure rc 0 → 1
      func f<P: EffBase>(_ t: P.Type) { t.make() }         ABSENT   →  [Net]  deny/pure rc 0 → 1
      struct Box<P: EffBase> { func go() { P.make() } }    ABSENT   →  [Net]  deny/pure rc 0 → 1
      func f(_ t: CBase.Type) { t.validate() }             ABSENT   →  [Net]  deny/pure rc 0 → 1
      func f(_ c: Cmd) { type(of: c).validate() }          ABSENT   →  [Net]  deny/pure rc 0 → 1
      ── the PROTOCOL twin of each ──                      [Net]                     ← the control
      ── `EffBase.make()`, the class named LITERALLY ──    [Net]                     ← the control

  **THE TWO CONTROLS ARE WHAT MAKE THIS A DEFECT RATHER THAN A DESIGN**, and they are what was held
  constant: one package, one file, one class hierarchy, one sink, one call spelling per row; the only
  variable is how the RECEIVER is written. Also closed by the same widening, because a fix for the
  spelling in hand would draw the boundary around its own trigger: a `final` class, a STRUCT metatype
  parameter, the INITIALIZER spelling `P()` through a class bound, and `type(of: x)` on a class-typed
  value. Pre-existing at `6d7fd06`; not from this week's wave.

  **THE RULING, STATED RATHER THAN INHERITED. A class hierarchy is not a protocol conformer set**, so
  the two are deliberately NOT unified: the generic/metatype spelling resolves to exactly what the
  LITERAL spelling of the same call resolves to — the statically-named class's own implementation
  unioned with every local subclass override — with no `chaWithinBound` ≤12 cap and no `Unknown` hedge,
  because the literal spelling has neither and introducing one here would make one program answer two
  ways depending on how its receiver was spelled. ⟨0.35⟩ licenses completing the dispatch OR disclosing
  it and forbids only silence; this completes it. `final` needs no case (no subtypes ⇒ the fan-out is a
  no-op) and neither does `static` vs `class` (a `static` member cannot be overridden, and a subclass
  that shadows it by NAME is unioned — the over-approximating direction). **The residual is stated, not
  hedged: a subclass declared OUTSIDE the scan is not in `subtypesOf` and its override is not charged —
  the pre-existing bounded-CHA contract the literal spelling already carries.**

  MECHANISM. One `typeParamBounds` map is built in the Driver (function bound over enclosing-type bound
  — R580's ordering, precedence FIRST and the filters after) and then PARTITIONED into
  `protoBoundParams` and a new `typeBoundParams`; the metatype-parameter pass fills both. The resolution
  lands in `rootOfUnaliased`, the one authority for "what type does this spelling denote", **not in a
  dispatch branch of its own** — so the whole member-call chain (the function-typed-field hedge, the
  typed-local-receiver arm, the κ shadowing guards, the property-edge path) treats `P.make()` exactly as
  it already treats `EffBase.make()`. A separate branch would have answered the spelling in hand MORE
  confidently than the literal does: `EffBase.maker(1)` for a function-typed `static let` hedges, and
  only by resolving the ROOT does the generic spelling inherit that instead of certifying purity. It is
  ordered after locals/fields/globals (Swift's own lookup order, so `let P = Holder()` still wins) and
  guarded on `!localTypes.contains(n)`, which keeps it purely ADDITIVE.

  **A/B OVER 15 SWIFT PACKAGES / 33,434 ROWS: `inferred` ADDED 0 REMOVED 0 CHANGED 0; wide ADDED 0
  REMOVED 0 CHANGED 117 — and ALL 117 ROWS WERE AUDITED, NO SAMPLING, with ZERO values lost on ANY
  field.** Every movement is a GAIN. REACH 469 hits across 10 of the 15 packages, so this is not a
  flattering zero over a corpus that cannot reach the branch. The eight distinct added values were
  ground-truthed FROM SOURCE, never from candor's own report: GRDB's `type(of: self).databaseTableName`
  (`MutablePersistableRecord+Save.swift:376/400`, `+Update.swift:123/476/783`, `PersistableRecord+Save`,
  `EncodableRecord`, `+DAO`) and `type(of: self).persistenceConflictPolicy` (`+Update.swift:940`,
  `+Insert.swift:504`) — 115 and 98 rows gaining a ⟨0.39⟩ obligation-1 key a consumer had no other way
  to join on; and swift-crypto's `self = try Self(bigEndianBytes: bytes)` inside
  `extension ASN1IntegerRepresentable where Self: FixedWidthInteger`, which really does call the
  package's own `extension FixedWidthInteger { init(bigEndianBytes:) }` and edged NOTHING before.

  **ONE DEFECT WAS FOUND BY AUDITING THIS FIX'S OWN DIFF AND IS FIXED IN THE SAME COMMIT.** `type(of:)`
  on a value whose declared type is a GENERIC PARAMETER was dispatching on the parameter's NAME — and
  GRDB has exactly that collision, `DAO<Record: MutablePersistableRecord>` beside `open class Record`,
  so the call landed on the class by name rather than on the bound (§F1.7, a key two paths spell
  differently). The argument's type is now mapped through `protoBoundParams`/`typeBoundParams` first,
  which sends it to the conformer CHA — the same answer `record.member()` gets one line away.

  **§1b CALIBRATION.** `CANDOR_R584_OFF=1` degrades the resolution to the pre-fix answer (verified
  byte-identical `functions[]` on both fixtures). `CANDOR_R584_OFF=1 swift test --filter
  ClassTypeReceiverDispatch` → **`Executed 11 tests, with 42 failures`**; without it, 11/11 green. The
  four CONTROL arms pass BOTH ways, which is what makes them controls: a local binding shadowing the
  type-parameter spelling stays pure, a member no class declares floods no `Unknown`, an all-pure class
  hierarchy gains nothing under `deny Net` or `deny Unknown`, and the protocol/literal spellings are
  untouched. Every fixture `swift build`s as the library form the test renders AND runs as an executable
  (§E3) — `cls 1 1 1 1 0 1 1 / meta 1 1 1 1 / attack 0 1 1 0 1 1 0 CtorBase 1 1 / pure 2 2 3 /
  coll 1 0 / RAN`.

  **REACH, STATED AS WHAT IT IS.** The corpus gains no new effect row, and that is expected rather than
  disappointing: a source census over the same 15 packages (3,194 `.swift` files) found 1,119 metatype
  parameters of which only **48** name a local class, 14 generic bounds naming a local class against 701
  naming a local protocol, and 15 `type(of: x).member(` dispatches. **The shape is rare, not absent** —
  and where it does occur it was completely silent. The evidence for this fix is the executing fixture;
  the corpus is the over-charge control.

- **AGENTS.md's bounded-CHA paragraph was over-claiming for the TYPE-receiver half, and the sentence
  that was wrong is the one a reader would rely on.** It said the contract holds *"however the receiver
  was bound — parameter, stored property, local `let`"*, which is true of a VALUE receiver and false of
  a TYPE one: only a function/initializer PARAMETER is wired. A metatype held in a local `let`/`var`, a
  stored property, an array element or a function's return is DROPPED, silently, in BOTH the protocol
  and the class half — `let t: Base.Type = Sub.self; t.go()` is ABSENT from `functions[]` over a body
  that dials, with `deny Net` and `pure` both exit 0 (SOUNDNESS R585, measured, open). The paragraph now
  states the TYPE-receiver contract and names that residual instead of appearing to cover it.
  **(R585 is CLOSED as of the entry at the top of this file; the paragraph now states the binders as
  covered rather than as a residual. This entry is kept as the snapshot it was.)**

- **SOUNDNESS R580 — R563's LOCAL-PROTOCOL FILTER RAN BEFORE THE SHADOWING PRECEDENCE, so an inner
  generic bound that is NOT a local protocol could not DISPLACE the enclosing type's, and the receiver
  was charged the outer protocol's conformers. A FABRICATION, introduced by R563 the day before.**
  `protoBoundParams` merged the enclosing type's bounds and then the function's with
  `where localProtocolNames.contains(b)` applied AS IT MERGED, so a non-protocol function bound never
  entered the map and therefore could not overwrite what the type had put there. **A filter that runs
  before a precedence silently reinstates whatever the precedence was there to remove.**

      struct Box<P: Pr> { func shadowByClass<P: Base>(_ t: P.Type) -> Int { P.make() } }

  read `inferred ['Net']`, `dispatchesOn ['Sh#Pr.make']`, `calls ['EffPr.make']` — while the fixture,
  which `swift build`s and RUNS, prints `SUB`: it executes `Sub.make`, and `EffPr` is not on the path at
  all. R563's own comment claimed this was *"the same precedence `dispatchAbstraction` applies to the
  wire key (R550)"*; `dispatchAbstraction` applies it UNCONDITIONALLY and refuses on `localTypes`
  afterwards, which is the correct order and not what this did — §F1.3, twelve lines apart.

  THREE CONTROLS, one variable each: a shadowing bound that IS a local protocol still resolves
  (`shadowByProto` → `Solo#Pr2.make`), the function's own bound wins in the POSITIVE direction too
  (`shadowByEffProto` → `[Net]`, `Solo#PrEff.make` — so this is a precedence, not an erasure), and the
  non-shadowing arm is untouched (`plain` → `[Net]`, `Solo#Pr.make`, R550's own shape).

  **THE A/B IS SAFETY-ONLY, AND THAT IS RECORDED HERE RATHER THAN DISCOVERED LATER (§E1).** Over the
  same 7 Swift packages: `ADDED 0 REMOVED 0 CHANGED 0` with **0 reach hits** on the changed branch. An
  independent SOURCE census (1,027 `.swift` files; 46 generic functions declared inside generic types)
  found **0** that shadow a type parameter's name — so the zero is a property of the SHAPE, not of the
  corpus: generic-parameter shadowing is a warning in Swift 5 and an error in Swift 6 language mode. The
  evidence for this fix is the executing fixture.

  **RESIDUAL, MEASURED AND NOT REPAIRED:** with the fabrication gone, a generic parameter bound to a
  local CLASS used as a TYPE receiver resolves to nothing — `Box<P: Pr>.shadowClass<P: EffBase>` over an
  effectful `EffBase` subclass is silent, while the CONCRETE spelling of the same call resolves to
  `[Net]`. That silence is PRE-EXISTING: before this fix the same row also read `[]`, with the wrong
  protocol's key attached. Filed separately rather than asserted away.

- **SOUNDNESS R572 — AN OVERLOADED CONFORMER MEMBER PLUS A PROTOCOL-EXTENSION DEFAULT DROPPED EVERY
  CONFORMER'S EFFECTS SILENTLY: `inferred []`, `unresolved false`, and BOTH `pure <fn>` AND
  `deny Net <fn>` EXIT 0 over a function that executes `URLSession.dataTask`. A CARDINAL SIN, live in
  Alamofire.** The bounded CHA resolved each conformer's witness with a bare
  `resolveQual("<conformer>.<member>")`. That is an EXACT-NAME lookup and an overloaded declaration's
  qual carries a SIGNATURE SUFFIX (`Impl.two(Int)`), so it returned EMPTY for **every** conformer;
  `resolvedCount` went to 0, and the `|| providedEdged` disjunct was TRUE — the protocol's extension
  default HAD been matched, through the overload table, one loop above — so the union branch ran and
  **unioned empty sets: no edge, and no `Unknown`.**

  MEASURED on a fixture that `swift build`s and RUNS (§E3 — every arm reaches the sink and prints).
  The 2×2 that isolates it, one variable per row:

  | arm | member overloaded | extension default | before | `deny Net <fn>` |
  |---|---|---|---|---|
  | `Req.callTwoDefaulted` | **yes** | **yes** | **`[]`** | exit **0** |
  | `Req.callOneDefaulted` | no  | yes | `[Net]`     | exit 1 |
  | `Req.callOneBare`      | no  | no  | `[Net]`     | exit 1 |
  | `Req.callTwoBare`      | yes | no  | `[Unknown]` | exit 1 |
  | `Req2.callX` (the PROTOCOL's member overloaded, the conformer's not) | – | yes | `[Net]` | exit 1 |

  **THE ARM THAT LOOKS BROKEN IS THE HEALTHY ONE**, which is why this survived: without a default the
  same shape discloses `Unknown`, so the only silent cell is the one where Swift's commonest idiom —
  a requirement with a default that most conformers override — meets an overload.

  **AND THE COMMENT TWELVE LINES ABOVE IT SAID THE OPPOSITE WAS TRUE.** *"OVERLOADS RESOLVE HERE
  EXACTLY AS THEY DO ON THE TYPED-CALL PATH"*, with a corpus A/B cited for it — true of the
  extension-default half above, false of the conformer half beneath. §F1.3 (two implementations of one
  question) and §K (a claim of correctness suppresses the measurement that would falsify it) in one
  place; the 2×2 had never been written because that sentence said it was covered. Both halves now go
  through one closure, `memberTargets`, and the comment names the failure instead of asserting the
  property.

  **THE BARE-NAME HIT IS UNIONED WITH THE OVERLOAD SET, NOT REPLACED BY IT.** The signature-suffixing
  pass skips accessor units, so a base can be overloaded and still have real units carrying the bare
  name — a DEFAULT-ARGUMENT EXPRESSION body is the common one (`Argument.init` beside
  `Argument.init(Decoder)` …, 45 of them in swift-argument-parser). Substituting would have dropped
  those bodies: measured, 10 corpus rows lost a call edge, and on the fixture `CallD.call` went from
  `[Net]` to `[]` with `deny Net CallD.call` exit 0 — a fresh cardinal sin inside the fix for one. An
  additive fix must not smuggle a removal in.

  **CORPUS A/B — `bin/corpus-ab.py`, 7 real Swift packages** (alamofire, swift-nio, nio-http2, nio-ssl,
  swift-algorithms, swift-async-algorithms, swift-argument-parser), 8,091 rows each arm, PRE = the
  v0.39.2 build at `6d7fd06`, key `entry+package+fn+hash` over a multiset, value WIDE (every field):

      ADDED 0    REMOVED 0    CHANGED 184    (inferred-only: 84)
      REACH: 145 hits on the changed branch across 4 entries — alamofire 75, swift-nio 61,
             swift-argument-parser 8, nio-http2 1

  Audited in FULL, not sampled: **0 rows lost an effect, 0 rows lost a call edge**, 817 call edges
  gained, 84 rows gained an effect. 16 rows lost a disclosure VALUE and every one either kept `Unknown`
  in `inferred` or gained the concrete effect it stood for — `NIOClientTCPBootstrap.connect(String,Int)`
  `['Unknown']` → `['Clock','Env','Net','Unknown']`, `FileSystemProtocol.openFile` → `+Fs` via
  `FileSystem.openFile(…)`, `SocketOptionProvider.*` → `+Env` via `BaseSocketChannel.unsafe*SocketOption`,
  Alamofire's `SessionDelegate.urlSession(…)` family → `+Net` via `CompositeEventMonitor`/
  `ClosureEventMonitor`.

  **THE OVER-CHARGE, NAMED RATHER THAN CLAIMED AWAY:** 49 of those 84 rows carry an undiscriminated
  overload spread, because when a call's argument types are not recoverable `narrowByArgTypes` falls
  back to the whole arity-compatible set (R537's never-zero rule, the same one the typed-call path has
  always used). Most spreads are benign siblings of one operation; the clearest real over-charge is
  Alamofire's `SessionDelegate.request(for:as:)`, which picks up 3 `Session.request(URLConvertible,…)`
  overloads it cannot reach and so reads `[Net, Rand, Unknown]` over what is a dictionary lookup. Its
  PRE value was `[]` — a silent certification of purity over a dispatch the engine could not resolve —
  so the trade is an over-charge for a cardinal sin, in the one direction this family accepts.

- **SOUNDNESS R563 — A GENERIC PARAMETER USED AS A *TYPE* RECEIVER OVER A LOCAL PROTOCOL LOST THE EFFECT
  ENTIRELY: FIVE SPELLINGS ABSENT FROM `functions[]`, `deny Net` EXIT 0 OVER A CONFORMER THAT REACHES
  `URLSession.dataTask`.** Every other protocol-dispatch path in this engine keys on a VALUE whose type
  is a protocol — `protoParams` for a parameter, `localProtocols` for a field or local. When the type
  parameter is itself the RECEIVER the spelling is `P`, which is in NEITHER index, so every branch missed
  and the call was dropped. Under ⟨0.21⟩ absence is a POSITIVE CLAIM OF PURITY.

  MEASURED on a fixture that `swift build`s and RUNS (§E3 — all seven spellings execute and reach the
  sink, printing `RAN 1 2 4 5 6 7 EffPrim`). One variable, the receiver's spelling; the protocol, the
  conformer and the sink identical in every row:

  | spelling                                                    | before      | `deny Net <fn>` |
  |---|---|---|
  | `func instFnLevel<P: Prim>(_ p: P, _ v: Int) { p.inst(v) }` | `[Net]`     | exit **1** |
  | `func existentialInst(_ p: Prim, _ v: Int)   { p.inst(v) }` | `[Net]`     | exit **1** |
  | `func staticFnLevel<P: Prim>(_ t: P.Type, …) { P.make(v) }` | **ABSENT**  | exit **0** |
  | `struct Box<P: Prim> { func f(…)            { P.make(v) } }`| **ABSENT**  | exit **0** |
  | `func ctorFnLevel<P: Prim>(…) -> P          { P(sink: v) }` | **ABSENT**  | exit **0** |
  | `func staticVarFnLevel<P: Prim>(…)          { P.maker(v) }` | **ABSENT**  | exit **0** |
  | `func metatypeParam<P: Prim>(_ t: P.Type, …){ t.make(v) }`  | **ABSENT**  | exit **0** |

  **THE TWO INSTANCE ROWS ARE WHAT MAKE IT A DEFECT RATHER THAN A DESIGN:** this engine's own ruling for
  a LOCAL protocol is to union the conformers, and it applied that ruling through one spelling of the
  receiver and not the other (§F1.3 — two implementations of one question, and only one of them resolves
  the bound).

  **FIXED ACROSS ALL THREE SYNTACTIC PATHS, because a fix for one draws the audit boundary around its own
  trigger (§9).** (a) the STATIC MEMBER — `CallCollector` receives `protoBoundParams`, the unit's generic
  parameters bound to a local protocol, built by the Driver from `FnInfo.genericBounds` unioned with
  R550's `typeGenericBoundsAll[enclosingType]`, and hands the call to the SAME `ProtoDispatch` machinery
  a protocol-typed value uses rather than a second CHA (§G). (b) the METATYPE PARAMETER — `_ t: P.Type`
  is a second spelling of the same receiver, recorded by `DeclCollector.metatypeParams` in its own map
  rather than by widening `typeName`, which would make `t` look like a `P`-typed VALUE to seven other
  consumers. (c) the INITIALIZER — `P(sink: v)`, which also needed `DeclCollector` to learn that an
  `init` REQUIREMENT is a requirement: `InitializerDeclSyntax` is not a `FunctionDecl`, so
  `protoOrSuperDeclares(Prim, "init")` answered false and every protocol-CHA site refused the dispatch.
  (d) the FUNCTION-TYPED requirement — `P.maker(v)` INVOKES a stored closure rather than dispatching to
  a witness body, so it hedges `Unknown` **beside** the dispatch, which is exactly what the CONCRETE
  spelling `EffPrim.maker(v)` already answers (parity, not a second more confident rule).

  After: `staticFnLevel`, `Box.staticTypeLevel` and `metatypeParam` carry `[Net]` and `deny Net` exits 1;
  `ctorFnLevel` and `staticVarFnLevel` carry `[Unknown]` with `unknownWhy: ["dispatch:Prim.init"]` /
  `["dispatch:Prim.maker"]` and `deny Net Unknown` exits 1. **Zero of the five stays silent.**

  **A/B — `bin/corpus-ab.py`, 11 real packages, 16,428 analyzed functions, 11,680 rows, PRE = `52c1668`
  built from a detached worktree:** wide unit key **ADDED 3 · REMOVED 0 · CHANGED 358**; narrow
  (`inferred`) **ADDED 3 · REMOVED 0 · CHANGED 25**. **REACH 46 probe hits across 4 of 11 packages**
  (swift-argument-parser 18, swift-nio 16, swift-collections 10, Kingfisher 2) — an unchanged row is not
  evidence the code ran. **ZERO effect losses and ZERO `dispatchesOn` key losses**, audited in full over
  every changed row rather than sampled: all 25 `inferred` movements are a GAIN of `Unknown`, no row
  gained a concrete effect it could not reach, and the 423 new obligation-1 key occurrences are 10 keys
  whose protocol declares the member (`protoOrSuperDeclares` gates the publish).

  **REAL-WORLD REACH, ground-truthed from source rather than from candor's own report:** swift-nio's
  `Pool<Element: PoolElement>.get()` is `return Element()` over `protocol PoolElement { init() }` and was
  **ABSENT from `functions[]`**; swift-argument-parser's `extension RawRepresentable where Self:
  ExpressibleByArgument` initializer calls `RawValue(argument:)`, also absent; swift-nio's
  `AtomicPrimitive`/`NIOAtomicPrimitive` are eight function-typed `static var` requirements each, called
  as `T.atomic_load(…)`.

  **THE FIRST CUT OF (d) REGRESSED THE ⟨0.39⟩ WIRE AND THE A/B CAUGHT IT, which is why it is recorded
  here rather than smoothed over.** Emitting the hedge INSTEAD of the dispatch removed **15 keys / 33
  occurrences** of `swift-nio#AtomicPrimitive.*` and `swift-nio#NIOAtomicPrimitive.*` from `dispatchesOn`
  — a consumer's only join point for its own implementors, the exact keys R555 had just fixed the
  ownership of. The shipped form emits BOTH, and `testTheWireKeyIsPublishedForEveryGenericTypeReceiver`
  pins it.

  **CALIBRATED IN THIS COMMIT (§1b), four degradations, each red in its own place** — full RED lines in
  the commit message: neutering `typeReceiverProto` gives **17 failures**; dropping the `init` requirement
  gives **4** (all `ctorFnLevel`); dropping the function-typed hedge gives **2** (`staticVarFnLevel`
  silently pure); emitting the hedge instead of the dispatch gives **1** (the lost wire key).

  A stored-property audit this engine already runs caught the two new indexes: `NameKeyedStateTests`
  required both to be classified, and the classification is `.immutableIndex` with the shadowing case
  handled by CHECK ORDER — `typeReceiverProto` answers nil whenever `vars` already knows the spelling, so
  a local shadowing a generic parameter's name falls through to the ordinary receiver paths.

### Documented

- **SOUNDNESS R547 (swift half) — THE NAMED MISS FOR DISPATCH THROUGH A DEPENDENCY'S ABSTRACTION.**
  SPEC §4 permits leaving such a dispatch unflagged ONLY if it is documented as a named miss (§7 item
  7), and this engine documented nothing for the shape. README's "Known v0 bounds" now carries it,
  written from first-hand measurement rather than from intent, and it names three separate behaviours
  rather than one comforting sentence: (a) chained with no implementor anywhere, the consumer row is
  `inferred: []` / `unresolved: false` / no `unknownWhy` / no `invisible` and **`pure` and `deny Net`
  both exit 0** (R533); (b) unchained, whether anything is said depends on the CONSUMER'S BODY SHAPE —
  a free call into the dependency carries `invisible`, a direct `b.size()` carries none and its row can
  be absent from `functions[]` entirely, which under ⟨0.21⟩ is a positive purity claim (R548); (c) the
  `dispatchesOn` owner is GUESSED from the file's single declared non-platform dependency import, so a
  published key can name a package that does not own the abstraction, and none is published at all when
  the file has zero or two such imports (R532b). The R548 entry also records that the obvious widening
  was tried and reverted — it tagged an `NSPasteboard` receiver in a file that merely imports a blind
  module, which this engine's own smoke gate rejects as false uncertainty.

### ⚠ Fixed

- **SOUNDNESS R559 — A PACKAGE'S OWN NAME WAS READ WITH A REGEX THAT MATCHES A DEPENDENCY'S FIRST, so a
  chained report REGISTERED COVERAGE OF A PACKAGE IT DOES NOT COVER and the consumer's disclosure was
  deleted.** `manifestPackageName` took the FIRST `name: "…"` anywhere in `Package.swift`. Its own doc
  said that was not good — *"the first `name:` in a manifest is very often a target's"* — and
  `PackageTargets.swift`'s header named it as the fragile counter-example a structured parse avoids. The
  limitation was documented in two places and **measured in neither**, which is the whole mechanism: a
  comment that reads as considered is a comment nobody measures.

  MEASURED over the same 11 real packages: **2 of 11 report a name that is not theirs.** swift-nio calls
  itself `Atomics`, from its line-18 `.product(name: "Atomics", package: "swift-atomics")` — seventeen
  lines above `Package(` — and swift-collections calls itself `_CollectionsTestSupport`, from a hoisted
  `let targets:` array 126 lines above it. Both are ordinary manifest idioms.

  IT IS NOT COSMETIC. The package name is SPEC §2 rule 3's COVERAGE key, and a covered package's silence
  is a PURITY CLAIM. Reproduced end to end on a three-package fixture carrying swift-nio's exact manifest
  shape, one variable, the consumer's text and binary held identical:

  | consumer scan | `coverage.uncovered` | `use`'s `invisible` |
  |---|---|---|
  | unchained | `["Dep", "Ghost"]` | `["Dep", "Ghost"]` |
  | chained onto `Dep`'s report | `["Dep"]` | `["Dep"]` |

  The pairing is **inverted**: chaining withdrew the disclosure for `Ghost`, which that report does not
  cover and candor has never read, and KEPT it for `Dep`, which it does. Chaining deleted a disclosure —
  R475's own property, reached through the identity field instead of the join. The same string is also
  the `hash` prefix every §2 join keys on and the `<prefix>.<pkg>.Swift.json` filename two packages would
  then collide in.

  The fix asks the authority that was already in the tree (§G): `CandorCore.parsePackageName`, a
  SwiftSyntax parse of the `Package(…)` call, beside the six sibling manifest parsers in
  `PackageTargets.swift`. A name that is not a plain string literal returns nil — the same "cannot be
  read" every sibling answers with — and the caller falls back to the DIRECTORY name, which is
  uninformative rather than another package's identity.

  A/B with `bin/corpus-ab.py` over the 11 packages, 11,680 rows, PRE = `0c16614` (the R555 commit):
  **`--key unit` ADDED 7,734 / REMOVED 7,734 / CHANGED 0, and `--key entry+fn` ADDED 0 / REMOVED 0 /
  CHANGED 7,186** — the unit key carries `package` and `hash`, so a re-prefixed row reads as a new
  identity; keyed on the function it is a rename and nothing else (7,186 < 7,734 is the multiset's
  duplicate-`fn` collapse, not a lost row).

  **REMOVED 7,734 is the number that has to be defended, so all 7,734 were audited, not sampled.** Every
  removed row has exactly one added counterpart in the same entry under the same `fn`, and after
  substituting the old package prefix the two are **field-for-field identical — residual zero**. They lie
  in exactly the two entries whose manifests were misread (swift-nio 5,141, swift-collections 2,593);
  the other nine packages are byte-identical, which is the control for "the ordinary manifest shape still
  answers exactly as before". A first pass of this audit reported 306 apparent mismatches and they were
  ALL an artefact of the audit: `dispatchesOn` is sorted, and `swift-nio#…` sorts differently from
  `Atomics#…`, so a string comparison saw a change where the multiset had none. Recorded because a
  residual read as real is how a rename would hide a genuine loss. Envelope `coverage.uncovered` is
  unchanged in all 11 — the consumer-side effect exists only when the misnamed report is CHAINED, which
  is what the process arm below measures.

  **The existing suite caught this and was right to.**
  `WorkspaceCacheProcessTests.testTheSweepAndTheWriterDeriveTheSameReportNameFromOneManifest` — the
  `43a0eaa` regression guard — went RED, because its fixture is built on the writer taking the manifest's
  FIRST `name:`, which is what this changes. The property it guards (writer and sweep derive the SAME
  name) still holds; both now read `Package(name:)`. The fixture is MIRRORED rather than relaxed: the
  package is now `Dep0` (also the module name, so the app still chains and the row still asserts an
  analysis consequence) and `Dep0Kit` — what the old unanchored parse computed — is the user's file that
  must survive. Every assertion is the same property with the two names swapped, so that row now also
  reds if either side regresses to the unanchored read.

  Measured while doing so, and stated because it LOOKS like a regression and is not: in that fixture the
  app chained pre-fix and does not post-fix. §2 registers only the PACKAGE name (envelope `package` plus
  each entry's hash prefix) while a consumer asks `isChained(<imported MODULE>)`, so chaining only ever
  fires when the two coincide — and pre-fix they coincided BY ACCIDENT, the misread name happening to be
  the target's. The ordinary manifest (`Package(name: "Dep0Kit")`, target `Dep0`, no hoisted array)
  behaves IDENTICALLY in both arms: neither chains, both disclose `invisible: ["Dep0"]`. The
  package-vs-module keying gap is pre-existing, is named as an open row in `manifestPackageName`'s own
  doc, and is untouched here; the direction this moves that fixture is the safe one (`use0` goes from
  ABSENT under `uncovered: []` to present with `invisible: ["Dep0"]`).

  Calibrated in this commit (§1b): unit arms for both real manifest shapes (a hoisted `.product(name:)`
  and a hoisted `let targets:`), a CONTROL arm for the plain shape the old regex already answered, the
  `PackageDescription.Package(` spelling, and a refusal arm for an interpolated name. Plus the process
  arm above, which asserts BOTH halves of the pairing so it cannot pass by everything going silent. The
  process arm FINDS the dependency report rather than naming it, which is load-bearing: hard-coding
  `depR.Dep.Swift.json` made the pre-fix arm fail by chaining NOTHING (an absent `CANDOR_DEPS` file
  refuses, exit 2), so the coverage assertions never executed in the arm they exist to catch — a
  calibration that reds for the wrong reason has not tested the property.

- **SOUNDNESS R555 — A GUARD WRITTEN TO EXCLUDE LOCAL ABSTRACTIONS COULD NOT FIRE FOR NEARLY ANY
  ABSTRACTION IT WAS WRITTEN FOR, so a protocol THIS package declares was published under a DEPENDENCY's
  module.** `dispatchAbstraction`'s doc says *"a bound that is LOCAL … returns nil rather than a key"*.
  The check behind that sentence reads `localTypes`, which `pushType` fills from
  class/struct/enum/actor/extension and **deliberately not from `ProtocolDecl`** — a protocol in
  `conformers` would pollute the CHA. A protocol bound is nearly every bound, so the guard was vacuous
  for exactly the case its comment describes, and ⟨0.39⟩ obligation 1 keyed the abstraction under
  `foreignOwnerModule` — the file's single declared dependency import — regardless.

  MEASURED on swift-nio at 0.39.2: **15 keys, 33 occurrences, 29 rows** spelling
  `CNIOAtomics#AtomicPrimitive.*` and `CNIOAtomics#NIOAtomicPrimitive.*`, for two protocols declared in
  `Sources/NIOConcurrencyHelpers/` **itself**. `CNIOAtomics` is a C target with **zero Swift files**, so
  it cannot declare either one. The key is dead in both directions: it names an abstraction the module it
  names does not have (the `DepLib#String.lowercased` class), and no consumer can join it, because
  obligation 3's `unionOwnImplementors` gates on `abstractionOwnerPkg[proto] == keyPkg` and obligation 2
  already answers **this package** for a local protocol. Two sites answering one ownership question and
  disagreeing — R549's shape, one level over.

  The fix decides ownership where the key is SPELLED, through `localProtocolWirePath` — the same function
  the in-scan protocol-CHA publish site keys with, not a second copy of the question (§F1.3) — so the two
  sites cannot drift again, and the nested-path and ambiguous-leaf rules come with it. An ambiguous leaf
  still returns nil and keeps the foreign spelling: refusing to decide must not be spelled as a decision.
  `foreignOwnerModule` remains the TRIGGER even though the local branch does not use it, which is a
  deliberate narrowing — dropping it was implemented and measured first, and it publishes 18 further
  sites / 10 new rows, **4 of them naming a member the protocol does not have**
  (`_CollectionsTestSupport#_SortedCollection.distance`; `_SortedCollection` is an empty marker protocol
  and `distance` arrives from `Collection`). Adding keys nobody can answer is R532b's open class, so that
  widening was reverted; it needs a `protoOrSuperDeclares` requirement gate and its own removal audit.

  **A/B with `bin/corpus-ab.py` over 11 real packages** (swift-nio, Alamofire, Kingfisher,
  swift-argument-parser, swift-collections, swift-algorithms, swift-async-algorithms, swift-log,
  swift-numerics, swift-nio-ssl, swift-nio-http2), 11,680 rows, PRE built from the tree at `4ef6f48`:
  **ADDED 0, REMOVED 0, CHANGED 29, and `inferred` CHANGED 0** — and the removal column is the claim under
  test here, because closing this REMOVES keys. Audited in FULL, not sampled: 29 rows changed, **only**
  `dispatchesOn` changed on any of them, **no row lost its last key**, 15 distinct keys lost / 33
  occurrences against 15 distinct gained / 33 occurrences, and **every lost key has an exactly-matching
  replacement at the identical count** (`CNIOAtomics#X` → `Atomics#X`). Ground-truthed from swift-nio's
  source, not from candor's report. REACH (`CANDOR_R555_PROBE`): **15 hits, all swift-nio**; the
  ambiguous-leaf branch fired **0** times across the corpus.

  A SECOND A/B over the CHAINED arm — swift-nio-ssl and swift-nio-http2 with swift-nio's report on
  `CANDOR_DEPS`, each arm's dep report produced by its own binary — is **byte-identical** (1,470 rows,
  ADDED/REMOVED/CHANGED all 0). **Stated rather than left to be found: its REACH IS ZERO** — neither
  consumer carries any atomics-related key, so that arm is SAFETY-ONLY and is not evidence that a
  consumer join was exercised.

  Calibrated in this commit per AGENT-CORPUS-BRIEF §1b, with a fixture that `swift build`s cleanly (§E3):
  a consumer declaring its OWN protocol beside `import Iface`, dispatching it through a function-level
  bound (`<L: AppLocal>` → `L.make()`) and an enclosing-type bound (`struct LBox<L: AppLocal>`), each
  asserted to carry the SAME owner prefix as the EXISTENTIAL spelling of the same protocol in the same
  file — a cross, not a literal, since the existential goes through the other ownership site. Plus the
  control for the opposite direction, in the same file and binary: a FOREIGN abstraction under the
  identical spelling must keep `Iface#Backend.size`, so LOCAL WINS cannot become LOCAL ALWAYS. The
  receiver is the type parameter used as a STATIC receiver because that is the real shape
  (`Atomic<T: AtomicPrimitive>` calls `T.atomic_load(…)`); an INSTANCE receiver never reaches this site,
  which is why the defect survived R532 and R550 both.

  LEFT OPEN, DELIBERATELY AND IN WRITING: the §2 chained-JOIN site a few lines below asks the same
  resolution (`dispatchAbstraction(owner, f) ?? owner`) and then looks the key up under the DEPENDENCY
  (`deps.lookup("<m>#<abs>.<leaf>")`). For a local protocol that lookup can only miss — unless a
  dependency happens to declare a same-named type, in which case it would inherit the WRONG entry's
  effects. That is a fabrication direction, not a loss, and it is unmeasured: no corpus instance was
  found, and narrowing it removes lookups, so it wants its own arms rather than a ride on this commit.

- **SOUNDNESS R550 — R532's FIX READ THE FUNCTION'S GENERICS ONLY, so a bound declared on the ENCLOSING
  TYPE lost both the dispatch key and the effect.** `dispatchAbstraction` resolved a receiver's
  type-parameter spelling through `FnInfo.genericBounds`, which `DeclCollector` builds from a
  `FunctionDecl`/`InitializerDecl`'s OWN generic clause and `where` clause. `struct Box<B: Backend>` was
  therefore invisible at the one site ⟨0.39⟩ spells a receiver onto the wire — and at the §2 chained JOIN
  beside it, which keys on the same function. MEASURED over a three-package fixture with ONE variable, the
  two spellings in a single consumer file so the dependency, the conformer, the consumer text and the
  binary are literally shared:

  | consumer body | `inferred` | `dispatchesOn` | `deny Net` |
  |---|---|---|---|
  | `func appSize<B: Backend>(_ b: B)` | `[Net]` | `[Iface#Backend.size]` | exit **1** |
  | `struct Box<B: Backend> { func boxSize(_ b: B) }` | `[]` | `[Iface#B.size]` | exit **0** |

  So a `deny Net` gate went GREEN over a call reaching a third package's `URLSession.dataTask`, and
  `Iface#B.size` is a key no producer can publish under — R532's own words for the defect it fixed, one
  spelling over. The fix reads `typeGenericBoundsAll`, the merged scan-global index the resolver already
  builds for `unresolvedGenericFields`, rather than a second copy of the question; the function's own
  bound still wins, so a method may shadow its type's parameter name.

  A/B over 11 real packages (swift-nio, Alamofire, Kingfisher, swift-argument-parser, swift-collections,
  swift-algorithms, swift-async-algorithms, swift-log, swift-numerics, plus swift-nio-ssl and
  swift-nio-http2 CHAINED onto swift-nio), 10,210 rows: **ADDED 0, REMOVED 0, CHANGED 29, and `inferred`
  CHANGED 0** — every changed row is a `dispatchesOn` key re-spelled from a type-parameter name to its
  bound. REACH, counted on the changed branch (`CANDOR_R550_PROBE`): **15 hits, all in swift-nio, all on
  bounds the scanned package declares itself** — so on this corpus the change is name-only, and the
  effect-recovering direction is evidenced by the fixture alone. Recorded here rather than left to be
  found later: the recall hunt DID locate the shape in real chained code
  (`NIOSSLClientTLSProvider<Bootstrap: NIOClientTCPBootstrapProtocol>`,
  `DOSHeuristics<DeadlineClock: NIODeadlineClock>`) but neither calls a member on that receiver, so
  neither reaches the site.

  Calibrated in this commit per AGENT-CORPUS-BRIEF §1b: three spellings of the enclosing-type bound
  (`struct Box<B: Backend>`, `struct Box<B> where B: Backend`, `extension Box where B: Backend`) each
  asserted EQUAL to the existential spelling, with the function-level spelling as an in-test CONTROL so
  "where the bound is written" is the only variable; plus a `struct Box<T: Encodable>` fabrication control
  that must publish NO key. All four fixture arms `swift build` cleanly (§E3). With the fix absent the
  arms fail on exactly their own assertions (`["Iface#B.size"]` vs `["Iface#Backend.size"]`, `[]` vs
  `["Net"]`).

## [0.39.2] — 2026-09-22

### ⚠ Fixed

- **SOUNDNESS R534 — WHERE A PROTOCOL IS *DECLARED* DECIDED WHETHER ITS PARAMETERS WERE TYPED AT ALL, and
  the hole it opened ran in BOTH directions.** `DeclCollector` recorded a parameter's protocol in
  `protoParams` *or* its type in `params`, never both, and the branch that chose read
  `protocolMethods[resolved] != nil` — a per-FILE map filled as that file's walk descends. So the question
  actually being asked was *"is this protocol spelled ABOVE this function, in this file?"*, and the answer
  decided which index the parameter reached. The two indexes have DISJOINT consumer sets, so whichever one
  was populated, the other one's consumers went blind:

  - protocol ABOVE, same file → only `protoParams`: `h?.emit()`, `h!.emit()`, `(h!).emit()`,
    `h.unsafelyUnwrapped.emit()`, `switch h { case .some(let g) }`, `_ = h?.emit()` and a capturing closure
    were **ABSENT from `functions[]`** — a scoped `deny Net h_opt` exited **0** over a real `URLSession`
    reach that the built program executes.
  - protocol BELOW, or in another file → only `params`: `h.map { $0.emit() }` and
    `<T: P>(_ h: T?) { if let g = h … }` were **ABSENT instead** — the same hole, mirrored. A fix that
    simply always populated `protoParams` would have closed the reported direction and opened this one.

  **And it is not always an absence, which is worse.** `func j(_ h: P?) { _ = ProcessInfo…; h?.emit() }`
  published a present, affirmative, complete-looking row — `inferred: ["Env"]`, `unresolved: false`,
  `unknownWhy: null` — that silently dropped the optional-chained dispatch's whole reach. A reader sees a
  row and believes it; an absence at least invites the question.

  MEASURED at `5b6e806` on a **66-arm fixture (22 spellings × 3 declaration orders)** in which every arm
  COMPILES and EXECUTES — a hit counter proved all 66 really reach the witness, because an absence
  assertion over a program that cannot run is asserting nothing (§E3). **23 of 66 silent or incomplete
  before, 3 after**, and the three columns now agree arm for arm, which is the property
  `ProtocolParamDeclOrderProcessTests` pins: the same program written three ways must not answer three
  ways. Fixed by populating BOTH maps in `DeclCollector` and **backfilling `protoParams` in the Driver**,
  where `protocolMethods` is scan-global and complete — so the answer no longer depends on source layout.

- **SOUNDNESS R534, two spellings silent in ALL THREE orders, closed with it.** `<T: P>(_ h: T?)`:
  `params` records the useless generic name `T`, so only the `protoTyped` path can answer — and **two of
  that map's six consumers did not `Self.peel` the receiver**, so an optional-chained or force-unwrapped
  base missed the branch (§F1.3, two implementations of one question and only the one in front of the last
  author kept current). And `h: P!`: `ImplicitlyUnwrappedOptionalTypeSyntax` appeared **nowhere** in this
  engine's sources, so every `T!` fell off the end of `typeName` as `nil` and was untyped for every
  consumer.

  **The `T!` peel is SCOPED TO PARAMETERS, and the boundary was drawn by a measurement rather than by
  caution.** The first cut put it inside `typeName` itself, where it also reaches fields and bindings — and
  on Kingfisher that turned **four disclosed rows into ABSENCES**: `@IBOutlet weak var cellImageView:
  UIImageView!` became typed, `(cell as! ImageCollectionViewCell).cellImageView.kf.cancelDownloadTask()`
  stopped resolving to `dispatch:UICollectionViewCell.cancelDownloadTask`, and a row that had published
  `Unknown` published nothing at all. One variable — same tree, same binary, only the peel's location — so
  `T!` FIELDS and BINDINGS remain untyped and OPEN, named here rather than quietly shipped.

- **SOUNDNESS R534, THE FIX'S OWN FAILURE DIRECTION — A REBOUND NAME KEPT ITS PARAMETER'S PROTOCOL, and
  the exemption that caused it was a STALE ORDERING FACT.** `protoTyped` is consulted before `vars` at
  every dispatch and property-read site, and `visit(VariableDeclSyntax)` SKIPPED clearing it whenever the
  initializer mentioned the name — the `var u = u.asURL()` shape. So
  `func enc(_ r: Conv) { var r = r.asReq(); _ = r.headers }` read `r.headers` through `Conv`, which
  declares no such member: the effectful `Req.headers` accessor was dropped and `enc` read **PURE**. The
  exemption was correct when written (SwiftSyntax walked a binding's pattern before its initializer) and
  expired when **R98 moved the initializer walk to the top of that visitor** — by the time the clear runs
  there is nothing left to protect. Cleared unconditionally now, with the self-rename `let u = u` carried
  explicitly (`protoBeforeRebind`) rather than by a lookup this line empties.

  MEASURED with ONE variable, where the protocol is declared: at `5b6e806` the protocol-BELOW spelling
  charged `Fs` and the protocol-ABOVE spelling was **already silent** — so it is R534's order dependence
  again, and making `protoParams` order-independent without this would have spread the silent arm to all
  three orders instead of closing it. **The corpus could not see it**: Alamofire's four
  `URLRequest.headers`/`.method` sites and `ResponseSerializer.dataPreprocessor` lose exactly this edge
  with `inferred` unchanged, because those accessors happen to be effect-free. Movement in `inferred` is
  not the test for this shape — which is why it was found by widening the fixture past the corpus.

  **A/B, 12 real Swift packages, 41,400 pre-rows** (`bin/corpus-ab.py`, `--key unit`, wide value): see the
  commit message for the exact ADDED/REMOVED/CHANGED, the REACH count and the full removal audit.

- **SOUNDNESS R537 — AN ELEMENT ACCESSOR WAS NOT A TYPED RECEIVER, so `hs.first?.emitN()` over a
  `[PN]` of protocol existentials read SILENT-PURE while `hs[0].emitN()`, `for g in hs { … }`,
  `d["k"]?.emitN()` and `hs.map { … }` all charged.** `ELEMENT_ACCESSORS` has named
  `first`/`last`/`popLast`/`removeFirst`/`randomElement`/… since R192, and `rootOf`'s subscript arm has
  typed `cs[0]` since long before that — but the two were never one question: R192 wired that set to
  `callableValue` ("is this a closure?") and nobody wired it to the resolver ("what TYPE is this
  receiver?"). MEASURED at v0.39.0 on a 38-arm fixture where **every arm compiles and really deletes its
  own probe file**: 30 arms ABSENT — no row, no `Unknown` — against 4 charged controls in the same scan.
  The protocol is declared in a DIFFERENT FILE from every call site, so no same-file shortcut explains
  the controls. Fixed through ONE shared answer (`elementAccessorContainer`/`elementAccessorType`), read
  by the resolver's member arm, its call arm, `elementTypeOf`'s nested arm and the closure-parameter
  arm — because four consumers of one fact is exactly how this engine keeps losing halves of a shape.
  Ordered after the field arms so a user type's own stored `first`/`last` still wins.

  Swept as a FAMILY, not as the eight spellings reported: the property forms, the call forms
  (`popLast()`/`removeFirst()`/`randomElement()`/`first(where:)`/`min(by:)`), `Set`, `ArraySlice`, the
  `.values` of a dictionary and a dictionary PAIR's `.value`, every element-preserving adapter, `lazy`,
  a container of containers, and the binder forms (`if let` / `guard let` / `Optional.map`). Two
  siblings of the SAME two allowlists were silent for their own reasons and are closed with it:
  **`drop(while:)`** — the one element-preserving adapter the list never named, silent even in the
  `for`-in form with `dropFirst` one character away charging — and the container CONVERSIONS
  `Array(…)`/`Set(…)`/`joined()`. NOT closed, pinned as known-silent with controls: `compactMap`/`map`
  (not element-preserving — typing through them is a guess about a closure's return) and `d.keys.first`
  (no key-type index exists; `dictElem` records the VALUE).

- **SOUNDNESS R537, THE FIX'S OWN FAILURE DIRECTION — `matchOverloads` EXCLUDED EVERY CANDIDATE WHEN
  THE PARAMETER TYPE WAS A TYPE PARAMETER, and the emptied set DROPPED THE EDGE.** Typing a receiver
  that was previously untyped hands the overload filter a CONCRETE argument type where it had none, and
  `at != pt` with no `subtypesOf` entry was read as a PROVEN mismatch — which it can never be when `pt`
  is `Self`, `Element`, or a bare generic, because no subtype entry can exist for a name that is not a
  type. `Bag.add(_ other: Self)` went from `Fs` to ABSENT: a silent under-report INTRODUCED by R537's
  first cut, found in the corpus A/B's CHANGED column on a run whose headline read `ADDED 0 REMOVED 0`.

  Closed in `Driver.narrowByArgTypes`, now the single implementation shared by `matchOverloads` and
  R266's `matchOverloadsPath` twin (they were two copies of the loop): **the type filter may narrow the
  candidate set, never empty it** — when type-filtering leaves nothing, fall back to the ARITY-compatible
  set, which is the same sound over-approximation the function already uses when argument types are
  unknown. A rule keyed on the OUTCOME needs no index; detecting a type parameter would need the set of
  generic-parameter NAMES, and the scan records only the BOUNDED ones, so a bare `struct Box<T>`'s `T`
  is invisible to any such test (measured). Every case where at least one overload matched is unchanged.

  It was PRE-EXISTING through a second spelling this fix does not touch: `b.add(bags[0])` — a subscript,
  typed by this engine since long before R537 — and `b.add(t)` for a plainly-typed parameter are both
  ABSENT at v0.39.0 and charge after. Ground-truthed on real code: **swift-nio's public
  `EventLoopPromise.succeed()`**, whose body is `succeed(Void())`, read PURE at v0.39.0 and now carries
  `Env`/`Unknown`; **38 public `TableBuilder.column(…)` overloads in SQLite.swift**, every one
  delegating to the private `column(_ name: Expressible, …)`, carried no effect at all and now carry
  `Unknown`.

  CORPUS A/B (`bin/corpus-ab.py`, 12 real Swift packages — swift-syntax, swift-nio,
  swift-argument-parser, Alamofire, Kingfisher, SQLite.swift, swift-collections, swift-crypto,
  swift-protobuf, swift-algorithms, swift-log, SwiftyJSON; 41,249 pre-rows), pre = v0.39.0 `5c53e96`
  release build, post = this change, key `entry+package+fn+hash` multiset, value WIDE:

      R537 alone            ADDED   0   REMOVED 0   CHANGED   24   (inferred: 0)
      R537 + never-zero     ADDED 158   REMOVED 7   CHANGED 1577   (inferred: 158/7/74)

  REACH, counted on an instrumented post arm (the probe was removed before commit and the reports
  proven byte-identical without it): **186 hits across 10 of the 12 entries** — this is not a
  safety-only A/B. Of the 158 additions, **156 are `Unknown`-only disclosure gains and 2 are real
  effect gains** (both swift-nio, `Env`). **Every one of the 74 `inferred`-CHANGED rows is a pure GAIN:
  zero rows lost an effect anywhere in the corpus.** All 7 REMOVED rows audited in FULL, not sampled:
  every one carries `inferred: []` and existed only for an `invisible:` blind-module hedge that an
  emptied overload set had manufactured — `Box(address)` in swift-nio, `_Hash(…)` twice in
  swift-collections' `TreeDictionary.Keys`, `_HashNode._itemString(for:)` — all four ground-truthed from
  SOURCE, the other three the same shape. The held-constant control for that channel: the `[0]`
  spelling of the identical Kingfisher program, which this fix does not touch, reports no `invisible`
  in BOTH arms.

- **SOUNDNESS R532 — A CONFORMANCE DECLARED INSIDE A BODY REACHED NO INDEX, SO THE DISPATCH CERTIFIED
  PURITY.** `struct L: Handler` written inside `func register()`'s body minted no unit, recorded no
  `conformers` edge, published no ⟨0.39⟩ obligation-2 `interfaceUnion` entry, and left obligation 3 with
  no visible conformer — so a consumer of a FOREIGN abstraction carried no zero-witness `Unknown` at all.
  DeclCollector's four `.skipChildren` sites (func / init / subscript / deinit) walk no declaration in a
  body, and the comment beside the first of them — *nested decls attribute lexically via the body walk* —
  is TRUE about effect ATTRIBUTION and SILENT about the conformance, which is the half that crosses the
  package boundary. MEASURED at 0.39.0, TWO FIXTURES DIFFERING IN ONE THING (where the conformer is
  declared), same policy, same binary, EXECUTED ground truth (the built program delivered
  `GET /charges HTTP/1.1` to a local listener):

      file scope  L.handle ['Net']   fire ['Net']       Handler.handle ['Net']   deny Net fire → EXIT 1
      body-local  (no unit)          fire [] +dispatch  (no entry)               deny Net fire → EXIT 0

  Only a SCOPED rule sees it — a blanket `deny Net` catches both arms, because `register` still carries
  the effect by syntactic containment. Cross-package is worse: the consumer's own scan has no `register`
  to carry anything.

  **COMPLETED, NOT HEDGED, and the choice was measured.** candor-rust took the hedge for the same defect
  because a body-local method there has no unit to edge to; this engine's `fns` list IS the unit list, so
  the conformer can be minted and the two spellings made to agree exactly. On a one-variable fixture the
  body-local arm now returns the FILE-SCOPE arm's answers row for row — including the pure-conformer
  control, where both read `Log` rather than `Log,Unknown`.

  **THE CONTRIBUTION IS ENUMERATED, AND THAT NARROWING IS THE MEASUREMENT.** The first cut merged the
  body-local declaration into the file's tables wholesale and the 12-package A/B came back
  **ADDED 13 REMOVED 2 CHANGED 22**. Both removals were swift-syntax, both SILENT, both ONE mechanism:
  `validateLayout` declares `enum TokenChoice { case keyword(StaticString) … }` in its body while the
  package also has a file-scope `public enum TokenChoice { case keyword(Keyword) … }`; `caseAssoc` is
  keyed on the CASE NAME scan-globally and the Driver binds a pattern only when that name has exactly one
  associated type, so the extra entry made `keyword` ambiguous and `TokenChoice.identifier` went from
  `inferred: ["Unknown"]` to **ABSENT** — a purity claim manufactured by a fabrication fix — taking the
  `SwiftSyntax#Equatable.identifier` union entry with it. Ground-truthed from swift-syntax's source, not
  from candor's report. `finishBodyLocalTypes()` now walks each declaration with a THROWAWAY
  sub-collector and copies out exactly three outputs — the units, `conformers`, `pathSupers`. `caseAssoc`
  is not the only bare-name index that fails this way (`returnsTmp`, `constStrings`, `typeAliases`,
  `fields`, `declaredTypes`, the `typeGeneric*` maps all do), so excluding the one that bit would have
  been an audit boundary drawn around its own trigger; enumerating what a body-local declaration MAY
  contribute inverts the direction, and an index this list forgets stays byte-identical to the pre-fix
  engine. It is also what the LANGUAGE licenses: a body-local type's name is unspellable outside its own
  body, and `extension`/`protocol` are file-scope-only in Swift, so a conformance is the only route out
  and the CHA — keyed on the PROTOCOL — is the only index it can answer.

  **A/B, `bin/corpus-ab.py`, 12 real Swift packages** (Alamofire, Kingfisher, SQLite.swift, SwiftyJSON,
  swift-collections, swift-log, swift-protobuf, swift-argument-parser, swift-composable-architecture,
  swift-nio, swift-syntax, vapor; 49,648 pre / 49,664 post rows), wide key: **ADDED 16 REMOVED 0
  CHANGED 3**; keyed on `inferred`: ADDED 16 REMOVED 0 CHANGED 0. **REACH 17 hits across 3 of 12 entries**
  (`CANDOR_R532_INSTR=1`, marker `R532HIT`) — an unchanged row is not evidence the code ran. 13 of the 16
  ADDED are units that were ABSENT and now carry `Unknown`; 3 are new union entries. All 3 CHANGED are
  precision gains with `inferred` byte-identical: one union entry gains `invisible: XcodeKit`, and two
  vapor rows convert a `dispatch:` hedge into a resolved edge (`BasicAuthenticator.authenticate`:
  `direct ['Unknown'] → []`, `inferred ['Unknown']` unchanged, `unresolved` unchanged, and
  `deny Unknown[dispatch] BasicAuthenticator.authenticate` still exits 1 on both arms). Package-wide
  `deny Unknown` on vapor 617 → 618 violations, `deny Unknown[dispatch]` 555 → 556 — additive.
  GROUND-TRUTHED FROM SOURCE: vapor's `Sources/Development/routes.swift:309`/`:317` declare
  `struct Test: Authenticatable` and `struct TestAuthenticator: BasicAuthenticator` inside `func routes`;
  swift-syntax has 13 such declarations; Kingfisher's `ImageCache.swift:423` has `struct TempProcessor`.

  **THE DECLARATION-KIND SWEEP WAS RE-RUN AGAINST THE FIX, not around its trigger** — 22 hosts × 4
  conformer kinds, each with a distinct effect. Every host now collects: func, static func, class func,
  init, convenience init, deinit, subscript get, a nested type's method, an extension member, a local
  function, an `if` block, a `defer` block, a local closure, a `#if` arm, and a **default-argument
  expression**, which the four `.skipChildren` sites do not reach at all and which this commit fixes in
  its own line. Type-member computed properties and `didSet`/`willSet` observers were already correct
  (they collect path-qualified, `S.C.emit`). All eight receiver spellings at the dispatch site —
  `Sink`, `any Sink`, `some Sink`, `[Sink]`, `<T: Sink>`, `where T: Sink`, a stored property, an
  `if let`-unwrapped optional — go from `Unknown`/ABSENT to the resolved `Net`.

  **BRANCH WITH ZERO CORPUS REACH, said here rather than left to be discovered:** the default-argument
  host has no instance in the 12 packages, so for that one line the A/B is an over-charge control only.

  Twelve smoke rows, and the §A revert test was EXECUTED rather than reasoned: against the pre-fix
  `9f74856` build, **9 of the 12 go RED** (`A.emit -> absent (want Net)`, the init/deinit/subscript/
  static-func siblings, `Sink.emit -> absent`, `fireSink -> Unknown`, `firePinger -> Log,Unknown`). The
  three that stay green are the two file-scope controls and the narrowing guard, which is a regression
  guard for the FIX rather than for the defect — and it was calibrated per §1b by re-adding the
  `caseAssoc` merge, which takes smoke 160/0 → **1 failure**, on exactly the row that names it.

  PINNED FOUR-WAY as candor-spec PART 92 arm `c8_body_local_implementor`; swift's XFAIL line is now a
  PASSING XFAIL and must be retired in candor-spec.

- **SOUNDNESS R532a — A GENERIC PARAMETER IS NOT A TYPE NAME, AND ⟨0.39⟩ PUT ONE ON THE WIRE.** The rung
  turned the receiver's SPELLED type into a dispatch key. Four spellings of one existential
  (`_ b: Backend`, `_ b: Iface.Backend`, `_ b: any Backend`, `_ hs: [Backend]`) form
  `Iface#Backend.size`; the FIFTH, the generic bound, formed **`Iface#B.size`** — a key naming a type the
  owning package does not have, which is the `DepLib#String.lowercased` class the rung's own commit
  message names, **and a lost charge**, because no producer can publish under the CONSUMER's
  type-parameter name. MEASURED at 0.39.0 across a three-package chain (a protocol package, an
  implementor package with the effectful conformer, a consumer), ONE VARIABLE — the parameter's spelling
  — same dependency, same conformer, same binary:

      public func useIt(_ h: Handler)          → inferred: ["Net"]   deny Net EXIT 1
      public func useIt<T: Handler>(_ h: T)    → inferred: []        deny Net EXIT 0
                                                 dispatchesOn: ["Iface#T.handle"]

  The consumer really does perform the network call — EXECUTED, with a listener receiving the request —
  so exit 0 is a silent under-report. The LOCAL-protocol path has resolved the bound since R26 (both
  spellings give `solo#Handler.handle` and both charge), so this is §F1.3: two implementations of one
  question that drifted, with only the newer one on the wire. Fixed by resolving the spelling through
  the declaration's own generic clause (`FnInfo.genericBounds`, both the `<T: P>` and `where T: P`
  forms, unioned at the one site that already reads them) at the ⟨0.39⟩ key site AND at the §2 dep-join
  key, through ONE function so the key the join ASKS on and the key the rung PUBLISHES cannot spell one
  abstraction two ways. The CHA edge loop beside it keeps the raw spelling deliberately: a monomorphized
  generic's witnesses are the caller's, not ours.

  CALIBRATED, not asserted. Degrading `dispatchAbstraction` to the pre-fix `return owner` takes
  `ChainedDispatchUnionProcessTests` from 10 passed / 0 failed to **5 failures**, and the degraded run
  prints the pre-fix key verbatim: `("["Iface#B.size"]") is not equal to ("["Iface#Backend.size"]")`.
  The std-pure control fires there too — it published `Iface#T.encode` — so the `STD_PURE_PROTOCOLS`
  refusal in the resolution is load-bearing rather than decorative.

  **A/B — SAFETY-ONLY, AND THAT IS WRITTEN DOWN HERE RATHER THAN DISCOVERED LATER.**
  `bin/corpus-ab.py`, 9 real Swift packages (Alamofire, Kingfisher, SQLite.swift, SwiftyJSON,
  swift-collections, swift-log, swift-protobuf, swift-argument-parser, swift-nio), 27,165 pre rows
  against 27,165 post:

      ADDED 0 · REMOVED 0 · CHANGED 0     (wide key, entry+package+fn+hash multiset; inferred alone: 0)
      REACH: R532-REACH 0 hits across 0 entries  — run with --allow-zero-reach

  The corpus does not reach the changed branch: it needs a FUNCTION-level generic bound on a receiver in
  a file whose single declared dependency import decides the owner, and these nine packages contain
  none. The fixtures above are the evidence; the A/B is an over-charge control only.

### Known — measured, not fixed (see SOUNDNESS R532b/c/d)

- **R532b/c — on real code, essentially every foreign `dispatchesOn` key ⟨0.39⟩ publishes is a key
  nobody can answer.** Counted over the same nine packages: 12,498 LOCAL keys (`pkg#Proto.member`,
  fine) and **2,071 FOREIGN keys in 69 distinct spellings, of which zero name an abstraction the owning
  package has.** Two mechanisms, neither covered by the rung's `STD_PURE_PROTOCOLS` /
  `RAW_VALUE_BASE_TYPES` carve-outs, because both are about a name that is not a protocol at all:
  a MODULE-qualified free call published as a type member (`CNIOLinux#CNIOLinux.io_uring_submit` ×117,
  `CNIOWindows#WinSDK.closesocket` ×150 — and `CNIOLinux#WinSDK.inet_ntop` ×50, keyed under the wrong
  module entirely, because the owner is the file's one declared dep import rather than the module the
  call names), and a Swift STDLIB type (`CNIOLinux#Unmanaged.passRetained` ×264,
  `CNIOLinux#MemoryLayout.size` ×65, `CNIOLinux#Swift.type` ×66, `UnsafeRawPointer.load` ×69). The
  free-call form is a MISSED JOIN as well as noise: a consumer resolves `dispatchesOn` by
  `deps.lookup(k)`, and the producer of a free function files it under `M#name`, not `M#M.name`.
- **R532d — the fix above covers a FUNCTION-level generic clause only.** A TYPE-level parameter still
  reaches the wire: `CNIOAtomics#T.nio_atomic_load` and 15 sibling spellings, 36 rows on this corpus.
- **R532 (the rung's residual) — a conformance declared inside a FUNCTION or INITIALIZER body is
  invisible to obligation 2, and the consumer has no hedge to fall back on.** See SOUNDNESS R532.

## [0.39.0] — 2026-09-20

### Tests / internals (no report-byte change)

- **SOUNDNESS R392 — A COMMENT CLAIMED A FIXTURE THAT DID NOT EXIST, AND THE SIBLING IT DID NOT NAME WAS
  UNPROTECTED TOO.** `CallCollector`'s module-qualified Bonjour arm carried *"THIS SITE IS NOT REACHED BY
  THE MEASURED FIXTURES … so it carries its own fixture rather than being left as an untested guess"*.
  MEASURED by deleting that site's `incompleteSurfaces.insert("Net")`: **1229 tests, 0 failures.**
  Deleting the BARE-ctor copy measured the same. Only the MEMBER copy was protected — and the reason all
  three reads as covered is that every Bonjour fixture in the tree constructs the browser AND calls a
  verb on it in one function, so the member site's insert masks both ctor sites'.
  **Both ctor sites are LIVE:** with either deleted, `func make(_ t: String) -> NWBrowser { …; return
  NWBrowser(for: .bonjour(type: t, domain: nil), using: .tcp) }` beside a benign literal reported
  `hosts:["api.stripe.com"]` with `incomplete` ABSENT and **`allow Net api.stripe.com` exit 0** — R385's
  masking evasion through the one spelling nothing measured. Four ctor-only fixtures added
  (`BonjourSurfaceProcessTests`), each calibrated by deleting the site it pins and watching it go red,
  plus the fabrication control that a host-bearing `NWConnection` constructed and returned still
  publishes `api.stripe.com:443` and reads COMPLETE. The false comment is replaced by what was measured.

- **SOUNDNESS R391 — THE ROW'S PREMISE IS STALE, AND DELETING THE ENTRIES WAS THE UNSAFE DIRECTION.** The
  row filed the three Bonjour entries in `isOpaqueLocatorFree` as UNREACHABLE, measured 2026-09-12. At
  HEAD they ARE reached — `3eca7f5` (R415/R432, 2026-09-15) gave `locatorForFree` an `.opaque` arm that
  DERIVES from this predicate, and an in-process probe counts 1–2 hits per Bonjour fixture. They are
  nonetheless INERT: a `__DEAD_` rename of all three produced byte-identical JSON over nine fixtures
  (bare ctor, literal type, module-qualified ctor, member verb, ctor-only, `extension` shadow, `#if`
  shadow), with the same rename applied to `NWListener` flipping `incomplete:["Net"]` → `hosts:["8080"]`
  as the calibration that the instrument can fail. Deleting them would re-arm `firstStringLiteral` for
  those names, which is R381's `"443"` and R432's `"8080"` one reorder away. Conditioning the three
  fail-closed `incompleteSurfaces` inserts on the predicate was the other candidate and is also unsafe —
  it turns an unconditional insert into one gated by an INCLUSION list, where a forgotten name
  UNDER-reports. Taken in the third direction instead: `isBonjourRoot` is now the ONE authority for the
  Bonjour root set, consulted by `isOpaqueLocatorFree` and by all three charge-site guards, which were
  four copies of one list. Removing `"NetService"` from it now reddens 10 tests; before, the entries were
  pinned only by list-membership assertions. Behaviour-preserving: A/B over alamofire /
  swift-argument-parser / swift-nio / RxSwift — **10,411 rows, ADDED 0 / REMOVED 0 / CHANGED 0** on the
  wide key. That A/B is an over-charge control ONLY: the corpus contains zero occurrences of any Bonjour
  API, so its reach for this change is ZERO and the fixtures above are the evidence.

### ⚠ Verdict-affecting

- **SPEC §4 ⟨0.39⟩ — THE CHAINED-DISPATCH UNION (SOUNDNESS R475/R504).** The defect is a toggle running
  the wrong way: a library whose public abstraction has ZERO local conformers gave a chained consumer a
  disclosed `Unknown`; adding ONE PURE conformer to that library SILENTLY CERTIFIED the consumer pure.
  So adding a pure implementation to a library removed a disclosure from every consumer of it — the
  ⟨0.21⟩ cardinal sin by a route no single scan can see. Measured live on `ratatui`. Three obligations,
  none separable, because the effectful conformer lives in a THIRD package:
  1. `dispatchesOn` names the abstraction member a row dispatches on, EVEN WHEN THE ROW IS OTHERWISE
     PURE — the deliberate exception to §2 rule 3, because the row's ABSENCE was the purity claim. Its
     value is TRANSITIVE (propagated by the same fixpoint `inferred` uses), and it is recorded at the
     bounded-CHA site whatever the CHA answers: the toggle runs between zero and one conformer, so a
     field recorded only on the indeterminate branch is absent in exactly the arm that needs it.
  2. A package conforming to a FOREIGN abstraction publishes its `interfaceUnion` entry keyed under the
     OWNING package, in the ⟨0.23⟩ `typeSurface` spelling — the one wire spelling the clause allows.
     `interfaceUnion` is also UN-GATED: it rode behind `CANDOR_WORKSPACE_CHAIN` while SPEC §2 read
     "gated until a floor rung pins it", and that gate is why the toggle survived default scans.
  3. The consumer unions per key: every chained entry carrying it, plus its OWN visible conformers as
     ordinary call EDGES, so their effects flow through the same fixpoint. Applied at the `dispatchesOn`
     join and at the ⟨0.23⟩ `typeSurface` join, which reaches the union entry for the first time here.
  **THIS ENGINE CANNOT SEE THAT A CALL IS A DISPATCH, and that is a real difference from the other
  three.** rust reads `&dyn iface::Backend`, java reads `INVOKEINTERFACE`, ts reads the named import;
  Swift source says only `b.size()` on a parameter typed `Backend`, and whether `Backend` is a protocol,
  a class or a struct lives in a module the scan never opened. So obligation 1 over a FOREIGN
  abstraction is recorded for every surviving unresolved member call on a dependency-owned receiver, at
  the engine's EXISTING imported-supertype CHA site and under its existing conjuncts (`STD_PURE_PROTOCOLS`
  and `RAW_VALUE_BASE_TYPES` carve-outs included) rather than a second judgement about what a dispatch
  is. The over-approximation is safe in the only direction that matters: the key published is the key the
  consumer's ordinary §2 join would form for the same call.
  **Swift also spells no owner at the type or at the import**, so a foreign abstraction's owning package
  is derived from the file's imports intersected with its target's DECLARED dependencies, and a file
  leaving two candidates publishes NOTHING — a refusal costs a disclosure the engine did not have
  before and can never mint a charge.
  A/B, PRODUCER side, `bin/corpus-ab.py`, 11 real Swift packages, 18,908 pre rows against 23,367 post:
  **ADDED 4,459 · REMOVED 0 · CHANGED 2,768**, and on `inferred` alone **ADDED 4,459 · REMOVED 0 ·
  CHANGED 0** — not one existing row's effect set moved. Additions bucketed by MECHANISM: 4,380
  `interfaceUnion` entries and 79 PURE rows whose only content is `dispatchesOn`; zero non-union
  additions carry an effect. All 2,768 changed rows differ in `dispatchesOn` ALONE, and the withdrawal
  audit over all of them found zero rows losing `inferred`, `invisible`, `incomplete`, `unknownWhy`,
  `netClass`, `calls` or any other field.
  A/B, CONSUMER side — the join, where this rung can LOSE a row. Five hand-written consumers of real
  libraries (swift-log, Alamofire, SQLite.swift, SwiftyJSON, Kingfisher), each scanned with its real
  dependency chained: **ADDED 8 · REMOVED 0 · CHANGED 4**. Four additions are FOREIGN union entries
  keyed under the owning package (`Logging#LogHandler.log`, `Alamofire#EventMonitor.requestDidFinish`,
  `Alamofire#RequestInterceptor.adapt`, `Kingfisher#ImageDownloaderDelegate.imageDownloader`) — the
  measured real-world instance of obligation 2 — and four are pure dispatching rows. Of the four changed
  rows, three moved on `dispatchesOn` alone and one GAINED `Unknown` (`viaMonitor`, inheriting
  Alamofire's own disclosed indeterminacy). Zero rows lost an effect, a hedge or a field.
  **A FOREIGN UNION ENTRY IS NOT COVERAGE OF THE PACKAGE IT NAMES**, withheld explicitly and with a
  NEAR-MISS control: coverage is the single mechanism that turns a report's silence into a purity claim
  (§2 rule 3), so registering `Iface#Backend.size`'s hash prefix from EffImpl's report would withdraw
  `invisible` for every unanswered call into Iface — R475's own shape, manufactured by R475's own
  remedy. Measured on the broad reading: the consumer's rows vanish entirely and the κ ledger goes
  from `uncovered: [Iface]` to null.
  **A SYNTHETIC UNION ENTRY IS NOT A UNIT**, and un-gating put one in every report, so it is filtered
  wherever entries stand for units: out of the ⟨0.29⟩ peek attribution (its empty `loc` matched no file
  and published an out-of-scope finding with an EMPTY path — under ⟨0.30⟩ that turns a green gate into
  exit 2 on any package with a protocol), and out of the query model every verb reads (`path` could
  resolve a selector onto one; `fix`/`fix-gate` could compute a hoist plan naming a body that does not
  exist). Nothing is lost: a union entry's effects are the union of rows already in the same report.
  Same ruling as candor-rust `5e89962` and candor-java's `callers` frontier filter. The `gate --report`
  route needed it too and was found by asking, not by the instance in hand: MEASURED, the supply-chain
  gate reported THREE violations over a package the in-process gate reports TWO for, the third naming
  `Ui.Backend.size` — a function with no body — which `fix-gate` is then asked to remedy. The exit code
  was unchanged there and can only ever move in the over-firing direction, so this is a veracity defect
  rather than a sin; it is closed where it lives, and the two routes are now pinned to AGREE.
  Conformance PART 92's two `swift` XFAILs (`c1_foreign_effectful`, `c6_middle_package`) are retired by
  this change — a passing xfail is a FAILURE in that harness, which is what it exists to notice.

- **`path` RESOLVED A FUNCTION SELECTOR BY UNANCHORED SUBSTRING AND ANSWERED ABOUT THE FIRST MATCH
  (SOUNDNESS R507, = R497's class).** `FixCLI.swift` did `names.first { $0 == arg } ?? names.first {
  $0.contains(arg) }`, and its own comment said it *"mirrors the Rust reference"* — the copy inherited
  the defect along with the design. Two faults compound: the fallback is unanchored, so
  `ProfileCredentialsProvider` matches INSIDE `InstanceProfileCredentialsProvider`; and with several
  matches it PICKS rather than refusing. Reproduced on the pre-fix binary: `path
  ProfileCredentialsProvider.resolveCredentials Exec` printed *"credentials.InstanceProfileCredentials-
  Provider.resolveCredentials does not perform Exec (inferred: [Env])"* at **exit 0**, while the
  function actually asked about performs `Exec` — a FALSE NEGATIVE ON THE REAL QUESTION, not merely a
  wrong subject. Note the asymmetry that is the whole defect: `path` ALREADY refuses at exit 2 when
  ZERO functions match; only MANY was answered silently, and conformance pins only the zero case.
  **Both halves, because neither alone is right.** Anchoring is now done by `CandorCore.bestMatches` —
  this engine's EXISTING ladder (exact > segment-suffix on `.`/`:`/`#`/`$` > substring), which `fix` has
  used all along and `path` was the one verb that hand-rolled around — so there is one ladder, not two.
  Then a best tier with more than one survivor REFUSES at exit 2 and NAMES the candidates, the ⟨0.24⟩
  `ambiguous:` discipline on the query surface. `fix`'s tie-break (prefer a match that performs the
  effect) is deliberately NOT copied here: on `path` the effect is the QUESTION, so preferring a match
  that performs it would answer "yes" whenever any candidate does.
  **Verb-sweep boundary, stated.** This engine's verbs are `fix`, `fix-gate`, `unverified`, `tour`,
  `path`, `gains`, `privacy-manifest`, `gate --report` and `parsepolicy`; it ships no `impact`,
  `callers`, `whatif` or `show`. Only TWO take a function selector: `path` (fixed here) and `fix`, which
  already resolves through `bestMatches` and then prefers a best-tier match that performs the effect, so
  it cannot emit "nothing to hoist" while a sibling performs it — left alone deliberately, matching
  candor-java's ruling. Every other verb takes a report locator, an integer, or nothing.

- **`allow Fs <a benign literal>` exited 0 over a directory creation (SOUNDNESS R387, a LIVE GATE
  BYPASS; R467 is the sibling).** `FileManager.url(for:in:appropriateFor:create: true)` charged `Fs`
  and captured NOTHING into `paths`, so one unrelated readable literal anywhere in the same function
  made the surface read complete. Measured on the pre-fix binary: `inferred:['Fs']
  paths:['/tmp/benign.txt'] incomplete:NONE`, `deny Fs` exit 1, **`allow Fs /tmp/benign.txt` exit 0**
  over a call that creates a directory. Now exit 1. R467 is `url(forUbiquityContainerIdentifier:)`,
  measured in the identical posture by the same fixture.

  **The fix is NOT the whole branch, and the arm was chosen by measurement rather than by argument.**
  R387 proposed marking `Fs` incomplete on EVERY `url(for:)`/`urls(for:)`. Measured instead, five
  functions each pairing a benign literal with one search-path spelling: `urls(for:)` then a write to
  the result, `url(…create:false)` then a write, and `NSTemporaryDirectory()` then a write ALL already
  report `incomplete:['Fs']` — the general unreadable-locator rule fires at the WRITE. Only
  `create: true` and the ubiquity container, whose whole effect happens inside the call, had no later
  site to be caught at. `SearchPathSurfaceProcessTests.testALookupsDestinationIsAlreadyDisclosedDownstream`
  pins that premise and passes on BOTH arms deliberately, so the scoping stops being safe loudly.
  Fail-closed on the flag: only a literal `false` counts as not creating (`create: shouldCreate` marks).

  A/B over 6 real Swift corpora (alamofire, swift-argument-parser, swift-nio, pollen,
  FirebaseCoreInternal, swift-syntax), **12,610 rows: ADDED 0 / REMOVED 0 / CHANGED 0, REACH 1** —
  `bin/corpus-ab.py`, wide key, with an instrumented arm. The single reach site is pollen's
  `SnapshotCache.fileURL` (a real `create: true`), traced to ground: it already carried
  `incomplete:['Fs']` from its `createDirectory(at:)`, so no change there is correct, not assumed.
  **The corpus CANNOT price the over-mask and the reason is written down rather than smoothed:** of
  328 `Fs` rows across those 6 corpora, exactly ONE has a non-empty `paths` and NONE is certifiable
  (223 are already `incomplete`), so `allow Fs <literal>` certifies nothing there either way. The blast
  radius is bounded by the fixtures, not by the A/B.

- **`--target` named targets its own verdict excluded (R468 — a FALSE DISCLOSURE).** On
  swift-argument-parser, `--target ArgumentParserEndToEndTests` printed *"scanning 4 target(s)
  [ArgumentParser, ArgumentParserEndToEndTests, ArgumentParserTestHelpers, ArgumentParserToolInfo] …
  This verdict covers that closure ONLY"* while the report held zero functions from `Tests/` and 67
  files under `harness-target`. The `excluded` array and the sentence introducing it disagreed about
  the same run. The note now DERIVES its list from the files that survived into the scan, on both
  resolvers, and names the uncovered closure members instead of omitting them: *"scanning 3 target(s)
  […]. 1 target(s) resolved into the closure contributed NO analysed file and are NOT covered
  [ArgumentParserEndToEndTests]"*. Verified on both the SwiftPM and the `.xcodeproj` resolver, with the
  mirror control (a target that DID contribute is never reported uncovered).

## [0.38.3] — 2026-09-16

- **A Bonjour app was told it needs no privacy key (SOUNDNESS R390 — a FALSE VERDICT, not just a missing
  row).** `NetServiceBrowser().searchForServices(...)` charged `Net` only, so `deny LocalNetwork` exited 0
  and `privacy-manifest --verify` returned `ok:true` against an EMPTY `Info.plist`. Fixed with one
  authority (`isMdnsOnlyRoot`) consulted by all three charge sites, and swept past the trigger:
  `NWConnection(to:.service(name:type:))` and `NWListener(service:)` were silent too, closed by the
  `name:`+`type:` SIGNATURE rather than by three more names.
- **A fold over an effectful element is no longer silent (R349).** `v.reduce(0) { $0 + $1.run() }`,
  `enumerated().forEach` and `zip` each left the caller ABSENT from `functions[]`. SOUNDNESS R349
  prescribed "the last parameter is the element"; that spelling was tried and did not hold, because shorthand closures give `$0/$1/$2` regardless
  of arity — so it is implemented as an index, with a test per spelling in
  `FoldElementParamProcessTests.swift`. A/B over 15 packages / 3,575 files: ADDED 3 / REMOVED 1 / CHANGED 2,
  reach 25 hits across 10 entries.
- **Locator schema + `sqlite3_open_v2` (R415, R432).** The locator table moved from `Set<String>` to
  `label/position/opaque`, because a set of names could not express "argument 1" at all.
- **The privacy `why` column can no longer go stale (R445/R449).** 56 of 57 entries carried an expired
  "not modelled" string — including the `NSLocalNetworkUsageDescription` one that made R390 read as
  CONSIDERED. The reason no longer travels with the universe, so the stale state is UNREPRESENTABLE, and
  `PrivacyKeyUniverseTests` — cited in a doc comment since 2026-08-05 and **never actually written** — now
  exists and is calibrated in four arms.

## [0.38.2] — 2026-09-15

- No engine change; released to keep the family line aligned at 0.38.2, so `ENGINE_PIN` names a version
  every engine has published and the per-engine pin overrides can all be cleared.

## [0.38.0] — 2026-09-14

### ⚠ Fixed

- **R429 (reopened) — the mixed arm set: a `#if`-duplicated `typealias` whose arms are one PROJECT type
  and one FRAMEWORK type.** The first fix put the union edge inside the typed-local-receiver branch,
  which is entered only when the DEALIASED root is a project type — so for a mixed set the branch was
  entered in one arm order and not the other, and `deny Env <fn>` answered exit 1 and exit 0 on the same
  program written both ways. Order-dependence is R429's own signature, and it survived the row filed for
  it because that row's fixture had TWO PROJECT ARMS. The union now runs before the dispatch chain,
  over EVERY arm including the picked one (skipping the picked arm was a third order-dependence: no
  branch handles an unresolvable framework arm, so it recorded nothing where a non-picked one recorded
  `Unknown`). An arm the engine cannot read now also makes the caller's surface incomplete, so the arm
  it COULD read no longer certifies for the arm it could not. Bounded to arm sets with a project-declared
  arm — an ALL-FRAMEWORK alias (`NSColor`/`UIColor`) is untouched, with a fixture saying so. PART 89's
  nine arms are green on both engines and its xfail list is now empty. **The A/B over 878 real Swift
  files measured REACH 0** — those trees contain no conditional typealias at all — so the blast radius
  is bounded by construction and by fixtures, not by a measurement over code that has the shape.

- **R436 — `URL.append(path:)` was exempted by a set borrowed from another type family, and
  `allow Fs` exited 0 over a caller-controlled path.** R419's inert-call allowlist unioned Files'
  non-moving verbs into the URL set so that a `File` binder's `f.delete()` would not withdraw its
  locator. Both families declare **`append`**, meaning opposite things: appending to a file's CONTENTS
  moves nothing, while `URL.append(path:)` is the modern mutating path mover. So the URL spelling was
  ruled inert while its one-variable sibling `appendPathComponent` failed closed. The comment above the
  allowlist listed `append(path:)` among the movers, thirteen lines above the union that exempted it.
  The inert set is now chosen by the BINDER'S KIND rather than merged — keyed on the ctor, not by
  subtracting the one colliding name, because a subtraction is a hand-list that has to stay complete as
  either family grows.

- **R431 — a DECLARED locator was weaker than an undeclared one.** The free-call site applied
  `literalForLabel` to a table hit but fell back to `firstStringLiteral`, and only the fallback runs the
  constant resolver. So a name IN `locatorLabelsForFree` lost a const-bound locator that a name outside
  it resolved: `let p = "/tmp/x.txt"; fopen(p, "r")` reported the surface incomplete while the identical
  spelling through `FileHandle(forReadingAtPath: p)` published the path. Declaring the position cost
  precision, which is the opposite of what ⟨0.29⟩'s position rule is for. The declared path now uses
  `resolvedForLabel` — literal first, then the resolver, at the declared label only, so it still cannot
  reach a sibling. Runtime locators are unaffected and still fail closed.

- **R415 — `execvP`'s SEARCH PATH was published as the command, and `allow Exec` certified a
  caller-controlled one.** A free-call name absent from `locatorLabelsForFree` falls back to a scan of
  the whole argument list. `execvP(file, search_path, argv)` takes a `const char *` as argument 1, so
  that scan found the search path: `execvP(runtimeFile, "/usr/bin:/bin", &argv)` reported
  `cmds: ["/usr/bin:/bin"]` with no incompleteness, and **`allow Exec /usr/bin:/bin` exited 0** over a
  command the caller chose — a fabricated command and the AS-EFF-008 masking from one sibling literal.
  The position is now declared for the whole `exec*` family: `execv`/`execvp`/`execve` worked only
  because their second argument is an argv ARRAY and the scan happened to land on argument 0, and
  spelling luck is not coverage. `posix_spawn`/`posix_spawnp` still cannot be expressed here — their
  locator is argument 1 and this table's `""` means the first UNLABELED argument — and remain open.

- **R429 — a `#if`-duplicated `typealias` was resolved by SOURCE ORDER, and the losing arm's effects were
  dropped.** `typeAliases` is a plain map the Driver merged last-writer-wins (its own comment called a
  redeclared alias "rare" — it is the idiom conditional compilation exists for). Two programs identical
  but for arm order reported `["Env"]` and `["Fs"]`. **A bare `deny Fs` could not see it** — the helper
  type carries `Fs` on its own, so the deny lands there; it is the FUNCTION-level attribution that is
  wrong, and `deny Fs go` exited **0** on one order and 1 on the other. A program that writes a file
  passed a scoped deny because of where its `#else` sat. This is R105's rust defect in a second engine,
  and SPEC ⟨0.36⟩ already names it: *"resolution by SOURCE ORDER was and remains the cardinal sin."*
  Fixed per Tom's 2026-09-12 UNION ruling: every arm is kept and the typed member-call edge emits one
  edge per arm, so the effects union through the propagation that already exists — `dealias` stays
  single-valued because 26 call sites read it that way.
  Scoped twice, and the corpus drove both narrowings: arms are recorded only inside a `#if` (a bare-name
  collision across unrelated scopes is not an arm set), and only arms the project **declares** are
  eligible (an *extension* puts a platform type's name in `localTypes`, which made `Double` an arm and
  flipped 29 SwiftUI view bodies from pure to `Unknown`). Final price over 14 real Swift projects —
  17,944 units, 8,163 effectful functions: **0 changed, 0 added, 0 removed.**

- **R420 — two spellings of one destination disagreed, and the protected-folder class survived only
  one.** `URL(string: "file:///Users/t/Desktop/x")` and `URL(fileURLWithPath: "/Users/t/Desktop/x")`
  name the same file; `pathClasses` decides the class from a PREFIX, so the scheme defeated it. The
  first yielded `inferred: ["Fs"]` and `deny FolderDesktop` was **silent**, while the second was caught
  — so an app whose privacy manifest lacks `NSDesktopFolderUsageDescription` verified green. Because a
  literal WAS captured, the incompleteness guard never fired either. A `file:` locator is now decoded
  through Foundation's own parser (so percent-escapes and authority forms are handled by the thing that
  defines them), and a NON-file scheme names no filesystem destination at all: `https://example.com/a`
  is no longer published in `paths`, it is withheld and DISCLOSED. Four sites inserted into `paths`
  directly; they now route through one `insertFsPath`, and the folder classification happens there
  against the normalised path — it used to run on the raw literal, which is exactly where this hid.

- **R419 — a mutating call moved the locator and the binder's original literal went on being published
  as the destination.** `LocatorMoveScanner` recorded assignment, `&inout` and property writes, but not
  a method call on the name. A `URL` is a value type whose path is edited in place, so
  `var u = URL(fileURLWithPath: "/bin"); u.appendPathComponent(caller)` left `/bin` standing as the
  command: **`allow Exec /bin` certified `/bin/<caller-supplied>`** — a gate bypass that pre-dates
  ⟨0.37⟩. The Fs half is worse than silence: `deleteLastPathComponent()` ×3 published the deepest path
  for a write that lands in `/tmp` — a positive claim about a path the program never touches. The
  fabricated locator is now WITHDRAWN, not corrected, because the true destination is unknowable.
  Unknown member calls on a locator binder fail closed; the inert allowlist covers the ordinary
  `URLRequest` idiom (`setValue`/`addValue`) and the ⟨0.37⟩ stat verbs, so determined code still
  certifies. Whether calls count at all depends on the binder's KIND — for a `Process` (a class) no call
  can move the name, and configure-then-launch is pinned by its own test.

- **R418 — a `Files` verb on a caller-supplied `File` deleted it and the gate said `policy ✓`.** ⟨0.37⟩
  closed the receiver-as-locator shape for `URL` and left JohnSundell's `File`/`Folder`/`Storage` open
  deliberately, arguing a fix would ship UNPRICED because no corpus here carried the dependency. That
  priced the fix and never priced the hole. Measured on the shipped 0.37.0 binary: `try target.delete()`
  on a `File` parameter, beside a benign allowed literal, reported `incomplete: NONE`, printed *"nothing
  hidden"*, and `allow Fs /tmp/benign` **exited 0** over a caller-chosen deletion. The ctor spelling of
  the same deletion exited 1 — the engine could always see this family and declined to read its receiver.
- **R424 — the two-locator `Files` verbs let a literal SOURCE mask a runtime DESTINATION.**
  `move`/`copy`/`rename`/`create*` name a destination with the receiver AND an argument, so treating
  them as plain receiver-locators would have published the source and called the surface complete. That
  hole would have been INTRODUCED by the R418 fix; it is answered by `recordFilesTwoPath` on the
  existing `FS_TWO_PATH_MEMBERS` model — record every locator that resolves, mark `Fs` incomplete if any
  does not.
- **R425 — a written file's CONTENTS were published as a filesystem PATH.** `createFile(named:)` followed
  by `.write("…")` put the whole written body into `paths`; in a real dependent that meant a
  `.gitignore`'s entire text was reported as a destination. An `allow Fs` list could be tripped by DATA.
  Locator reads are now label-keyed, so `contents:` can never be mistaken for a destination.

**Priced against real dependents** (`JohnSundell/Publish` — 95 Swift files, 27 importing Files — plus
`Files` and `XcodeTheme`): **0 real paths lost, 1 fabricated path removed, 5 destinations newly named,
34 functions newly marked incomplete.** The last were verified genuine by reading the call sites — a
`File` parameter being read, a runtime-computed output path, a call where both locators are parameters.
Publish writes wherever it is pointed, so *incomplete* is the correct verdict there and the pre-fix
*complete* was the false one.

**Upgrade note:** this is verdict-affecting in the fail-closed direction. A tree that uses Files with
runtime-chosen paths and passed `allow Fs <literals>` under 0.37.0 will now report the surface incomplete
and exit 1 — correctly: the destination was never visible. Name the real destinations, or widen the rule.

## [0.37.0] — 2026-09-13

- **SPEC §2.2's reserved sidecar set has ONE owner, and the §2.2 enumeration in the code was STALE** — it
  listed six segments plus the family and called them SEVEN, missing `refused`, which ⟨0.32⟩ added. The
  code was right; the sentence justifying it had expired. `reportSidecarSegments()` now derives from
  `reservedSidecarSegments` with `gate` and `refused` excluded BY NAME rather than by omission.
- **A source-hygiene census, whose first cut SHIPPED VACUOUS** — it asserted `contains("\"refused\"")`
  over a whole file where `"refused"` also appears three times as a JSON `reasonKey`, so renaming the
  segment left it green. It now parses the array. Probe on a token that appears ONCE, or parse the
  structure; never `contains` over a whole file.
- **Spec floor 0.36 → 0.37** (the STAT-LOCATOR rung), and `assert-audit` + `workflow-check` now run in CI.

### ⚠ A RECEIVER-FORM PATH STAT NAMED ITS DESTINATION AND WAS SILENT — SOUNDNESS R414

- **`u.checkResourceIsReachable()` let a benign sibling literal certify a stat of a caller-controlled
  path.** MEASURED on the shipped 0.36.2 binary, one variable:

      public func f(_ u: URL) throws {
          try "x".write(toFile: "/tmp/benign", atomically: true, encoding: .utf8)
          _ = try? u.checkResourceIsReachable()
      }

  reported `paths: ["/tmp/benign"], incomplete: none` and **`allow Fs /tmp/benign` exited 0**. The
  AS-EFF-008 masked-literal evasion by another spelling, and family-wide: rust's `p.exists()` and java's
  `f.exists()` were measured silent on the same shape the same day.

  **The rule (SPEC ⟨0.37⟩, drafted): a call's LOCATOR may arrive as an ARGUMENT or as the RECEIVER, and
  both are the call's own.** `isEstablishingMember`'s Fs arm asked only "is the path an argument", so
  `URL`'s stat verbs took the branch reserved for use-verbs on an already-OPENED handle. A `URL` is a
  path VALUE, not a descriptor: every member of `URL_FS_MEMBERS` issues a syscall against it and none of
  them takes a path as an argument — which is why the fix is establishing-YES / capture-NO (R385's
  pattern), reading the locator from the receiver and no longer scanning the argument list for it.

  **AND IT GAINED PRECISION RATHER THAN SPENDING IT.** The receiver resolves through the same const /
  locator-ctor resolver the argument positions use, so `URL(fileURLWithPath: "/tmp/x").checkResource…`
  and `let u = URL(fileURLWithPath: "/tmp/x"); u.checkResource…` now RECORD `/tmp/x` — the pre-fix engine
  recorded no path for either and certified them against any policy at all. ⟨0.37⟩'s "determined is
  determined however it reaches the call" is not narrowed here; rust and ts lose it on this rung (R416).

  **A/B, `bin/corpus-ab.py`, 4 swift corpora** (alamofire, swift-nio, swift-argument-parser, candor-swift
  itself), PRE = a worktree at `182b8bf` rebuilt from source, 4,437 common rows:
  **ADDED 0 · REMOVED 0 · CHANGED 3** on the wide key (`entry+package+fn+hash`, multiset), **0 on
  `inferred`**. REACH, counted on an instrumented POST arm: **6 hits across 3 entries** — so this is not
  a safety-only zero. All three changed rows are `incomplete` GAINING `Fs`, traced to bodies: the direct
  one is swift-argument-parser's `executeCommand(executable: URL, …)`, which stats a caller-supplied
  executable URL, and the other two are its transitive callers. Alamofire's reach site
  (`MultipartFormData.append`) and all four in candor-swift's own tree already carried `incomplete:
  ["Fs"]` from a sibling call, which is why they did not move.

  CONTROLS, all green and all in `ReceiverLocatorStatProcessTests` (5 of its 7 arms go red against a
  rebuilt pre-fix engine; the other 2 are labelled as correct-in-both): a `FileHandle` use-verb must
  still certify (it has no locator of its own), the argument-form spelling must still fail closed (the
  discriminator), and a determined receiver must both certify under a matching policy and be REFUSED by
  one naming a different directory — the second half because a policy pass over an engine that recorded
  nothing looks exactly like a pass over one that recorded correctly. 1149 tests, 0 failures.

- **Four tests were green-on-failure.** `PathProcessTests`/`TourProcessTests` skipped rather than failed
  when the scan they depend on exited non-zero — one helper each, gating 14 process tests between them —
  and the two unread-exclusion suites skipped when `--json` output would not parse. Detection worked and
  aggregation discarded it; a crashing scan or a verb printing prose where a document was promised
  removed the cases from the run and left the total green. Now assertions. The suite's legitimate skip
  sites (no `swiftc` on this host, corelibs-xctest gaps, no built binary) are untouched.


## [0.36.2] — 2026-09-12

- **`shellOut(to: cmd, at: "/tmp/work")` reported the WORKING DIRECTORY as the command — SOUNDNESS
  R394.** `firstStringLiteral` scans the whole argument list, so the `at:` directory was captured as
  `cmds`. Both a FABRICATION (the command was never `/tmp/work`) and a GATE BYPASS (`allow Exec
  /tmp/work` certified a caller-controlled command). Measured before and after on binaries either side of
  the edit: `cmds: ["/tmp/work"], incomplete: none` → `cmds: none, incomplete: ["Exec"]`.

  **Fixed with a declared table, not another special case.** `locatorLabelsForFree(name)` now says WHICH
  argument holds the locator, and the single free-call site consults it. R381 found this exact bug on
  `getaddrinfo` (a literal port captured as a host) and fixed it *for the resolver family only* — which
  is why the next call over still had it. The table also retires the residual recorded on R393: `fopen`
  was safe only because `"r"` happens to fail a downstream path-shape test, and that was luck rather than
  design. A name absent from the table behaves exactly as before, so the blast radius is bounded.

  CONTROL, measured: `shellOut(to: "ls -la", at: "/tmp/work")` still captures the command head `ls` and
  is not marked incomplete — the fix must not become blanket over-masking. 1142 tests, 0 failures.


- **A bare relative filename was seen, discarded, and the surface then declared COMPLETE — SOUNDNESS
  R395, published since 2026-07-09.** A path literal was recorded only if it contained a slash or began
  with `.` or `~`; a bare filename failed that shape test and was dropped, while `lit != nil` kept the
  incompleteness guard from firing. So each of these passed `allow Fs /tmp/benign.txt` at **exit 0**
  beside one benign sibling write — `String(contentsOfFile: "credentials.json")`,
  `FileHandle(forReadingAtPath: "id_rsa")`, `write(toFile: "exfil.txt")` and
  `copyItem(atPath: "id_rsa", toPath: "stolen.key")`. Isolated, every one failed closed: the sibling was
  the mask.

  **The two arms are fixed differently, and that is the fix.** The LABEL-keyed arm (`recordTwoPathFs`)
  takes its literal by argument label, so the string IS that locator by construction — it now RECORDS it
  whatever its shape, which also lets `allow Fs id_rsa` legitimately certify, and `steal` now reports
  `paths: [/tmp/benign.txt, id_rsa, stolen.key]` and is refused by NAME rather than by incompleteness.
  The POSITIONAL arm (`recordSurfaces`) cannot know the string is the locator — `fopen(p, "r")` hands it
  a MODE string — so recording there would fabricate a path; it fails closed and marks `incomplete`
  instead. A uniform fix would have been wrong in one direction or the other.

  Controls, measured: an ordinary absolute write and a fully-literal two-path copy both still certify at
  exit 0 with no spurious `incomplete`. `RelativePathSurfaceProcessTests` pins all of it, and was
  CALIBRATED — with the fix removed and the engine rebuilt, all three cases fail.

- **R395's fix also closed SOUNDNESS R393** (`fopen(path, mode)`), because the positional picker hands
  that arm the MODE string `"r"`, which now routes to the incomplete branch instead of silently
  standing in for a captured locator. Pinned with its own case rather than left as a happy accident —
  an incidental closure is the kind this family has watched reopen quietly. **Residual, stated:** the
  picker is still positional-by-accident for non-resolver free calls, and is safe today only because no
  Fs establishing call has a PATH-SHAPED non-locator argument; `f(runtimePath, "/etc/config")` would
  still capture the wrong one.


## [0.36.1] — 2026-09-11

- ⚠ **`allow Net <host>` returned exit 0 over a DNS lookup of a caller-supplied hostname —
  SOUNDNESS R381.** The masking guard marks a `Net` call whose host is a runtime value as an incomplete
  surface, so a benign sibling literal cannot certify it. Its tables listed two names while the
  classifier already mapped eight POSIX resolver functions (`getaddrinfo`, `gethostbyname`, …) and
  `NSURLConnection`'s request verbs to `Net` — two tables, one question, never connected. Measured: a
  `URLSession` request to a literal `api.stripe.com` beside `getaddrinfo(callerHost, "443", …)`
  published only the benign literal, claimed a complete surface, and **passed `allow Net
  api.stripe.com`**, with the resolver's destination appearing nowhere in the report.

  **This is candor-rust's R379 in this engine**, found by carrying that question here rather than
  filing it. And the first cut of the fix captured **`"443"` as a host** — `getaddrinfo` takes the node
  first and the service second, while the literal picker scanned the whole argument list — so the gate
  failed for an invented reason. The resolver family now keys on its locator POSITION, and one shared
  definition answers both "is this establishing" and "which argument is the locator".

  **If you gate with `allow Net <host>` and your code resolves hostnames at runtime, that gate was
  passing and will now fail closed** — the answer it should always have given.

- ⚠ **`allow Net <host>` also returned exit 0 over a bonjour/mDNS browse — SOUNDNESS R385, the second
  half.** `NWBrowser`/`NetService`/`NetServiceBrowser` carry `Net`, and their effect is recorded on a path
  that never touches the surface machinery at all — so nothing ever marked the surface incomplete and a
  benign sibling literal certified the browse. A function requesting a literal `api.stripe.com` and then
  browsing for a caller-supplied service type **passed `allow Net api.stripe.com`**.

  A browse has no destination a host surface can express, so the fix marks the surface incomplete and
  captures **nothing**: a bonjour `type:` is a service type, not a host, and naming it one would invent a
  destination. `LocalNetwork` remains the separate positive channel. The same treatment closes the
  Keychain case for `Fs` — a `SecItem` query is a CFDictionary, not a path.

  **If you gate with `allow Net <host>` and your app does service discovery, that gate was passing and
  will now fail closed.**

  **Still open on this engine and NOT closed here:** `FileManager.url(for:…, create: true)` is the
  fourth site of the same class — it creates a directory while publishing no path, so an `allow Fs
  <path>` rule with a benign literal elsewhere in the function still returns exit 0 over it
  (SOUNDNESS R387). Its fix would mark every `FileManager.url(for:)` incomplete, including lookups
  that only stat, so the over-mask is being priced before it ships rather than after.

- ⚠ **A tuple-typed local stopped shadowing a global of the same name — SOUNDNESS R362.** The identifier
  shadow guard enumerates the indexes meaning "this name is bound locally", and did not consult
  `tupleElem`, so `let t: (Int, Int) = p` left `t` invisible and a bare `t` read the module-scope global
  of that name, charging its initializer on a body that only returns `t.0`. Sixth index added.
  The obvious seventh — the function-wide set of every local binding name — was built, measured and
  REJECTED: it closes the remaining literal-typed case and manufactures a silent under-report doing it,
  because a local bound inside an inner block would then suppress the genuine read of the global that
  follows the block. Pinned in the test with that reason, so the next attempt meets the measurement.

  **AND THE REMAINING CASE IS NOW CLOSED, WITH A LEXICALLY SCOPED SET RATHER THAN THAT ONE.** A
  literal-typed local (`let h = 42`) is recorded by no typed index, so a bare read of that name fell
  through to the module-scope global and charged its initializer — a body that reaches nothing reading
  `["Fs"]`. Measured on swift-nio, where it made a **`deny Net` gate FAIL `EchoHandler.channelActive`
  over a network effect the function does not perform**, and moved `ChatHandler.channelInactive` on a
  one-identifier rename of the local alone.

  The fix records every local binding in a second set that is SAVED AND RESTORED with each shadow
  scope, which is the one respect in which it differs from the function-wide set the pin rejected. A
  function body is itself a block, so a top-level `let` shadows for the rest of the body and no
  further — what Swift means. The rejected case stays pinned beside the closed one: they are opposite
  directions of a single question (does this name still name the global *here*), and asserting either
  alone is how the previous attempt manufactured a silence.

## [0.36.0] — 2026-09-09

- ⚠ **A nested rebind stopped shadowing a global of the same name — SOUNDNESS R358.** R351's second
  writer clears `arrayElem`, so a name rebound to a nested container appeared in NO index the
  identifier shadow guard consults and fell through to a module-scope global, charging that global's
  initializer on a body that reaches nothing. The hole is older and wider than R351: R278 added the
  index and never added it to that guard, so the no-flat-parameter spelling fabricated on both sides.
  Fixed in the guard.

- ⚠ **The flat and nested element indexes describe one binding and were not written in lockstep —
  SOUNDNESS R351.** `setArrayElem`'s own comment has stated the rule since it was written; R278 added a
  third map for that same binding and joined it to neither writer, so a name could carry a live FLAT
  entry and a stale NESTED one at once — and the nested resolver is asked first at the `for` binder.
  `func f(_ n: [[G]], _ p: [G]) { let n: [G] = p; for z in n { z.run() } }` charged `Fs` on the
  PUBLISHED v0.35.0 and went ABSENT before this fix: a regression against a shipped artifact. Fixed
  with a pair of writers rather than one clear, which also closes two silences that predate this
  release (the unannotated copy spelling, and the flat-param/nested-`let` mirror). A/B vs the published
  v0.35.0 over 22 packages: ADDED 42, REMOVED 0, 24 strict effect gains and no losses.

- ⚠ **A container OF containers never reached its inner element — SOUNDNESS R278.**
  `for z in nested { for g in z { g.run() } }` over a `[[Guard]]` field was ABSENT while the
  one-container-out `for g in flat` charged `Fs` in the same scan. `arrayElementName` projects an
  element to a NAME and `[T]` has none, so a `[[T]]` annotation resolved to nothing at all four sites
  that ask — global, field, parameter and local — and the outer binder had nothing to take an element
  from. Closed for every declared spelling (`for`, `forEach`, `Array<Array<T>>`, annotated local,
  parameter) via one new authority and a sibling index; the nested question is asked BEFORE the flat
  one, because the generic spelling makes the flat one answer `"Array"` rather than refuse. A
  module-scope global, a `??`-wrapped sequence and a three-deep `[[[T]]]` remain, each for a stated
  reason. The ARRAY-LITERAL spelling `for z in [cbs]` closed too: `elementTypeOf`'s literal arm answered
  from the first element expression's NAME (`"cbs"`, a variable name read as a type name), and because it
  answered, the nested arm after it never ran — so the nested resolver gained its own literal arm and the
  binder now asks the nested question first.

- ⚠ **`lazy` sat in the element-preserving adapter list, inside a guard it can never satisfy —
  SOUNDNESS R348.** `elementTypeOf` peels adapters like `reversed()`/`dropFirst()` so a following
  `forEach`/`map` closure param is typed from the receiver's element. Its list already named `lazy`,
  but the arm is guarded on a function CALL and there is no `xs.lazy()` in Swift — `lazy` is the one
  member of that family spelled as a property, so the entry could never fire. Every sibling was
  measured charging `Fs`; `v.lazy.forEach { $0.run() }` alone was ABSENT, a purity claim over a body
  that writes a file. A second arm handles the member-access form, ordered after the field arms so a
  `[E]` field genuinely named `lazy` keeps its own reading.

- ⚠ **An OPTIONAL payload bound by a `case` pattern was never typed — SOUNDNESS R344.**
  `if let h = o { h.run() }` typed `h` and charged `Fs`; every MATCH spelling of the same unwrap did
  not — `switch o { case .some(let h) }`, `case let .some(h)`, the same with a `default:` arm, and
  `if case let .some(h) = o` all left `h` untyped, so the enclosing function was ABSENT over a real
  file write, with `deny Fs` and `pure` both exiting 0 and nothing disclosed. The cause was written
  down one comment above the site: `enumCaseValueType` "has nothing to say about `Optional.some`", and
  the branches after it answered only the CALLABLE (R178) and CONTAINER (R269) forms — the concrete
  nominal payload had no branch at all. Two sites, because `if case let` reaches
  `MatchingPatternConditionSyntax` rather than `SwitchCaseItemSyntax`, and fixing only the `switch`
  form turned three of four spellings green and looked finished.

  **The corpus A/B caught an over-reach and it is the part worth reading.** The first cut typed the
  single binder of ANY arity-1 case pattern from the subject's root type — right for an Optional,
  wrong for every other enum, where the binder is the PAYLOAD and the subject's type is the container.
  swift-nio's `EventLoop.makeCompletedFuture(_ result: Result<Success, Error>)` lost its `Env`:
  REMOVED 1. An arity guard is a shape check and was being read as a type check. With the pattern
  check added, the same A/B is 0/0/0 over Alamofire + swift-nio + swift-argument-parser, with the
  branch instrumented and reached 6 times — reached and inert, which is a different result from never
  reached.

  Same class as candor-rust's R185, closed the same day. The four-way sweep is finished: java is
  structurally immune (it reads bytecode, so the source pattern does not survive to the classfile) and
  ts is immune too (all six narrowing spellings already charge).

- ⚠ **Every BACKTICK-ESCAPED and RAW identifier was classified as an OPERATOR — 232 red cells in both
  directions — SOUNDNESS R267.** `Driver.swift`'s unqualified-call chain excludes operators from R255's
  member-first ordering, because Swift resolves an operator over the OPERAND TYPES rather than by
  lexical scope. The exclusion asked the opposite question — "does the leaf start with a letter or
  `_`?" — and treated everything else as an operator. SwiftSyntax hands back a backtick-escaped or raw
  identifier WITH its backticks, so `` `default` `` and Swift 5.9's `` `w z` `` both begin with a
  backtick, were read as operators, and skipped the three member arms onto the pre-R255 free-first
  path. R134 and R255 both missed this spelling. Red on the SHIPPED v0.35.0 artifact as well as on
  HEAD. Measured on a generated 1152-cell matrix.

- ⚠ **The member arms claimed calls they cannot SEE, and keyed on the SHORT type name — 94 regressed
  and 96 pre-existing cells — SOUNDNESS R265, R266, R277.** R255 moved the three MEMBER arms of the
  unqualified-call chain in front of the free-function arms on the true ground that a visible member of
  `self` beats a module-scope function of the same name. It keyed that on `overloadedBases` / `byQual` /
  `supertypesOf` — none of which carry access control or file/module scope, and two of which are keyed
  on the SHORT type name. Swift's unqualified lookup stops at the type scope only when the member is
  visible there; otherwise it binds the global. Three defects in one region, one fix, measured on a
  generated 1152-cell matrix across visibility × file/module placement × call site × nesting.

- **An INHERITED stored or computed field holding callables was not a callable source — 36 spellings
  ABSENT under a clean bill — SOUNDNESS R268.** R211/R192/R215 made a container or callable field of
  `self` a callable source, so `for c in cbs { c(p) }` over `let cbs: [(String) -> Void]` discloses
  `Unknown callback:`. The three indexes those fixes read are keyed on the enclosing type and were
  consulted with `enclosingType` ALONE, so they never climbed `supertypesOf` — while the method-call
  path climbs, and the property-accessor path climbs and asserts in its own comment that it does so
  "exactly as the method-call path does". Three paths answer *what does this member hold*; one did not.
  Measured on a generated 126-cell matrix, every cell compiled and executed.

- **R268's flattening was too WIDE, and the CORPUS A/B caught it rather than the suite.** The first cut
  flattened every inherited entry of `fields` into each subtype. `fieldIsCallable` is the only consumer
  that needed it, but `fields` has four MEMBERSHIP-ONLY readers — `isModuleQualifier`, the two shadowing
  guards in `CallCollector`, and the `dynamicMemberTypes` arm — which ask *is there a field of this
  name* and never look at what it holds; giving a subtype its base's entries flipped all four. Eight
  freshly cloned packages, 1,325 `.swift` files, 6,732 rows: **six rows lost an effect or an `Unknown`**
  (swift-nio's `BaseStreamSocketChannel.shutdownSocket` and `SocketChannel.finishConnectSocket` went
  ABSENT, two `getOption` paths lost `Clock`). A fix for a silent under-report introducing disclosure
  losses is the shape this family measures on itself.

- **Six BINDER FORMS of a container copy carried no element index, leaving the enclosing function
  ABSENT — SOUNDNESS R269.** R215 gave the plain `let ys = xs` copy its element index and R192/R211 made
  a container of callables a callable source; the other binder forms in the grammar reached none of that
  machinery — the tuple pattern, `case let` in a switch, `if case let` / `guard case let`, an
  `Optional(…)`-wrapped `guard let`, the tuple-element read, and every dictionary spelling through a
  binder (which asked `elementTypeOf` and never `dictValueOf`). Each reported the enclosing function
  ABSENT from `functions[]` — no row, no `Unknown`, nothing — while the direct spelling of the same
  program is correctly `Unknown callback:`. Measured on a generated 78-cell matrix, every cell compiled
  and executed against a stored field, a function parameter and a local alike.

### ⚠ SOUNDNESS R255 — a module-scope function with the same name as a member of `self` claimed the call

`func wipe(_:)` at module scope beside `class Base { func wipe(_:) }`: an unqualified `wipe(p)` inside a
subclass — or inside the declaring class itself — resolved to the module-scope function. Where the global
is pure and the member is effectful, **the caller had NO ROW**: a real, EXECUTED file deletion certified
silent-pure, with the pure global charged in its place, and `pure SubA.caller` exiting 0. Found by
widening past R134 (§9): R134's supertype climb is the LAST arm in the unqualified chain, so it never
sees a call the free-function arm has already claimed. Both spellings — inherited AND own-class.

**Swift's rule is settled by the compiler, not by judgement,** and that also removes the fallback case the
reorder would otherwise have to preserve. Unqualified lookup stops at the innermost scope holding the
name and never widens to module scope, so a program where the member exists but its signature does not
match DOES NOT COMPILE: `error: use of 'wipeC' refers to instance method rather than global function
'wipeC' in module 'shadow'`. Reaching the global requires spelling the module, which is not an
unqualified call. The three member arms therefore run BEFORE the free-function arms.

**OPERATORS ARE EXCLUDED — a second language fact, and the exclusion is scoped to the ORDERING DECISION
alone.** Swift resolves an operator by overload resolution over the OPERAND TYPES, not by lexical scope.
Without the exclusion, `r1.cacheKey == r2.cacheKey` inside Kingfisher's
`extension Source: Hashable { static func == }` resolved to `Source.==` itself: three `KFImage.Context`
rows left `functions[]` and `Source.==` LOST its `Unknown` — a disclosure loss introduced by the change
that closes one. Gating the member arms outright would also change how an operator resolves when no
free-function arm claims it, a third and pre-existing question worth **802 changed rows** when measured;
`freeArmWouldClaim` keeps operators on exactly the old path.

**A/B over 16 freshly cloned trees, 4,401 `.swift` files** (source counts asserted non-zero first, per
R242): **15,057 common rows, ADDED 0, REMOVED 1, CHANGED 654 wide, 5 narrow.** Reach, counted at the
site: **35 shadowed calls** in 7 packages, and every package with a changed row has a non-zero count.

**Every change audited, and the losses in full (§E1).** `inferred` moved on 5 rows and only UPWARDS —
Nimble's `NMBWait.until` × 4 plus `waitUntil` gain `Clock`, because `throwableUntil` is a
`public class func` on `NMBWait` (DSL+Wait.swift:45) while a `private func throwableUntil` sits at module
scope in ANOTHER file (DSL+AsyncAwait.swift:134); Swift binds the member, candor bound the global, and
the member is the one that reaches `Clock`. **A real silent under-report in real third-party code,
closed.** Nothing lost an effect or an `Unknown` anywhere in 15,057 rows. What was lost is 643
`invisible` values and 6 `unknownWhy` reasons, every one traced to a call that previously resolved to the
WRONG unit: swift-nio's `ChannelOutboundInvoker.write` was bound to `Sources/NIOPosix/Windows.swift:28
func write(_ fd: Int32, …)`, a Windows syscall shim of different arity; `Array.remove`/
`CircularBuffer.removeSubrange` to `SystemPackage+Windows.swift:329 func remove(_ path:)`;
`HTTPServerPipelineHandler`'s three rows to one of three module-scope `debugOnly` functions rather than
the `private func debugOnly` on the type itself (HTTPServerPipelineHandler.swift:678); Moya's eight
`Publisher.*` rows to ReactiveMoya's file-private `unwrapThrowable` rather than the `private func
unwrapThrowable` in their own extension. The `invisible` module names (`CNIOWindows`, `ReactiveSwift`)
were attributed through those mis-resolutions. RxSwift's six `ObservableType.bind` rows keep
`inferred: ['Unknown']` and `callback:binder`, dropping only a duplicate reason and two edges to a free
`bind(_)` Swift would never bind.

**Revert-red verified by actually stashing the source change: all 3 tests RED, 5 assertions.**

**A GUARD THAT IS CORPUS-COVERED BUT NOT UNIT-COVERED, said plainly.** Three attempts at a minimal
in-repo fixture for the operator exclusion — a typed receiver, an enum payload binding, and a
protocol-typed payload beside a top-level `func ==` — each resolve through a different path and each
PASSED with the guard degraded, i.e. tested nothing. Rather than ship a control that survives its own
degradation, that guard's evidence is the 16-package A/B, reproducible by flipping `memberFirst` to
`true` and re-scanning Kingfisher.

### ⚠ R243 (swift half) — a callable field constrained by a SAME-TYPE requirement was invisible; the row's own framing is corrected

`struct Gen<F> { let op: F }` with `extension Gen where F == (Int) -> Bool { func run(_ v: [Int]) ->
[Int] { v.filter(op) } }`: **`Gen.run` was ABSENT from `functions[]`** while the same engine correctly
disclosed a directly-typed closure property (`dispatch:Direct.cb`) and a protocol-typed one. Ground
truth EXECUTED — the fixture really deletes a file through the stored closure, and
`deny Unknown Gen.run` exited 0 over it.

**THE ROW'S FRAMING IS WRONG FOR THIS ENGINE, and the correction is worth as much as the fix.** R243
says the discriminator is *where the constraint lives* — the extension rather than the type declaration.
Measured: `extension Gen where F: RunnerC` — a bound on the EXTENSION, exactly where the row says the
defect is — is disclosed correctly and identically to the declaration-bound `struct Gen<F: RunnerC>`.
What discriminates in candor-swift is the **KIND OF REQUIREMENT**: `recordTypeGenerics` read
`.conformanceRequirement` (`F: P`) and dropped `.sameTypeRequirement` (`F == …`) whole. The two axes
look identical from outside because Swift FORBIDS a same-type requirement to a concrete type on the
declaring type's own clause ("same-type requirement makes generic parameter non-generic"), so `F == …`
can only ever appear on an extension or a member.

**Five silent spellings, one requirement kind** — the extension-level form, the same through a function
`typealias`, the requirement written on the METHOD instead of the extension, direct `op()` invocation
rather than through a HOF, and — a second cardinal sin the row does not mention — the CONCRETE side,
`extension Gen where F == Wiper { func run() { op.doIt() } }`, also absent over a real file deletion.
A function type has no NAME, so `typeGenericBounds` could not carry the first four; they go through a
new `typeGenericFnParams` index and the field is retyped `(nil, true)` — the one spelling every other
callable field is already normalised to. It is a DISCLOSURE, not a resolution: the field has no visible
body, so the answer is the `dispatch:` hedge, never a guess at which closure was stored. And it is far
narrower than charging an UNBOUNDED generic field, the +1,697-row over-charge shape candor-java measured
and rejected during R217 — it fires only where a requirement in the source SAYS the param is a function.

**A MEMBER's `where` clause is read for that one thing and nothing else, and both halves of that gate
are defects this change had before they were guards.** Measured on swift-nio: `func unwrap<NewValue>
(orError:) -> EventLoopFuture<NewValue> where Value == NewValue?` (EventLoopFuture.swift:1875) recorded
`EventLoopFuture.Value -> NewValue`, a name nothing declares; and reading member-level CONFORMANCE
requirements type-wide moved four real rows (`_reduceSuccesses0`/`_reduceCompletions0` each lost a call
edge). Both were found by the corpus A/B, not by review.

**A/B over SIXTEEN freshly cloned third-party trees, 4,401 `.swift` files** (Alamofire, Kingfisher,
Moya, Nimble, PromiseKit, RxSwift, SQLite.swift, swift-algorithms, swift-argument-parser,
swift-async-algorithms, swift-collections, swift-composable-architecture, swift-log, swift-nio,
SwiftyJSON, vapor — per-tree source counts asserted non-zero first, per R242): **15,058 common rows,
ADDED 0, REMOVED 0, CHANGED 0 on the WIDE key** (every field) and 0 on the narrow key — byte-identical.

**REACH, counted per branch at the site, because a zero diff over a corpus that cannot reach the change
is the most flattering number available:**

    same-type requirement to a FUNCTION type   0 hits   <- the branch R243 is about
    same-type requirement to a NOMINAL type   12 hits   in 6 packages
    field retyped to a callable                0 hits

So the byte-identical A/B is **SAFETY-ONLY for the callable-field branch**, and this is written down here
rather than discovered later. A recall hunt confirms the zero is the shape's rarity and not a broken
instrument: `where <X> == <function type>` occurs **0 times** in those 4,401 files. The concrete-typed
branch DOES reach real code — `EventLoopPromise.Value == Void`, `Selector.R == NIORegistration`,
`Promise.T == Void`, `Guarantee.T == Void`, `Flag.Value == Bool`, `Delegate.Input == Void`,
`AsyncTimerSequence.C == SuspendingClock` and five more — and moved nothing.

**Every guard degraded, and each turns a NAMED test red** (`SameTypeRequirementCallableFieldProcessTests`):
dropping the retype branch → four tests, including both over-charge controls' reach instruments;
`l.isFunction != r.isFunction` → `testASameTypeRequirementToANonFunctionTypeResolvesExactlyRatherThanHedging`,
where `deny Fs Ex.run` flips 1 -> 0 over a real file deletion — the degradation introduces a cardinal
sin; the member-level clause → `testEverySameTypeRequirementSpellingIsDisclosed` via the method-level
spelling. **The non-function control had to be rewritten because its first version survived its own
degradation**: an `op.n`-only fixture stays green when the field is wrongly marked callable, since a
callable field is only ever charged where it is INVOKED and a property read is not an invocation.

### ⚠ R134 — an unqualified implicit-self call to an INHERITED member resolved to NOTHING, under a clean bill

`class Sub: Base { func caller(_ p: String) { wipe(p) } }` with `wipe` declared on `Base`: **`Sub.caller`
was ABSENT from `functions[]`** — no effects, no `Unknown`, no `unresolved`, no row. Ground truth executed
as an SPM package: the program really deletes the file. The gate matrix, all four forms scoped to the
caller, exited **0**: `deny Fs Sub.caller`, `pure Sub.caller`, `deny Unknown Sub.caller`,
`deny Fs Unknown Sub.caller`. A blanket `deny Fs` exited 1 only INCIDENTALLY, via `Base.wipe`, never
naming the caller. **And the engine issued its clean bill over it** — `candor: nothing hidden — every
effect sits where its name says it should.`

**Thirteen of eighteen executed spellings, not one.** Widening past the shape in the row (§9) found the
two-level `Base -> Mid -> Sub`, a generic base, a member declared in `extension Base`, a
protocol-extension default (via a struct AND via a class hierarchy), a caller declared in
`extension Sub`, an inherited `class func` from a static caller, the call nested in a closure, an
argument-labelled call, a protocol requirement witnessed on the base, a conformance spelled on
`extension S: P`, and a nested `enum Outer { class S: B }`. The five already-correct spellings are the
controls that pin the finding: `self.wipe(p)`, `super.wipe(p)`, a same-class `wipe(p)`, an inherited
PROPERTY and an inherited SUBSCRIPT.

**The mechanism.** Every resolution arm for an unqualified call keyed on the ENCLOSING type
(`byQual`/`overloadedBases` on `f.enclosingTypePath`/`f.enclosingType`) — the enclosing type path only,
no supertype climb. Two sibling paths answering the same question DO climb: the `super.` arm, and the
property-accessor path whose own comment says it climbs *"exactly as the method-call path does"* — an
assertion that was false for this spelling (§E2 on top of §F1.3). SOUNDNESS R22 closed this hole for
accessors reached through an EXPLICIT receiver; the implicit spelling kept it. The fix climbs
`supertypesOf` (already transitive) from the enclosing type, PRECISE-OR-NOTHING and local-only:
deliberately no `Unknown` fallback onto an EXTERNAL base, because an unqualified call is also how every
unresolved std free function is spelled and `class MyVC: UIViewController { print(x) }` would otherwise
charge `dispatch:UIViewController.print`.

**An overloaded inherited member must not vanish.** An overloaded declaration's qual carries a signature
suffix, so plain `resolveQual("Base.run")` returns EMPTY when `Base` declares `run()` beside
`run(times:)` — the R32/R44 provided-member class, i.e. exactly how this fix would have reintroduced the
sin it closes. The climb routes those through `matchOverloads` on the same `argc`/`argTypes` authority
the rest of the file uses.

**A/B over ten freshly cloned third-party trees** (Alamofire 98 `.swift`, Kingfisher 176, Moya 64,
RxSwift 1019, SQLite.swift 79, swift-argument-parser 170, swift-collections 727, swift-nio 554,
SwiftyJSON 23, vapor 250 — source counts asserted non-zero first, per R242): **12,925 common rows,
ADDED 85, REMOVED 0, CHANGED 214 on the WIDE key** (every field), 86 on the narrow `inferred` key alone.
Reach counts from a counter placed INSIDE the changed arm: 648 hits — RxSwift 571, Alamofire 39,
swift-nio 19, Kingfisher 10, swift-collections 6, SQLite.swift 3, and **ZERO in Moya,
swift-argument-parser, SwiftyJSON and vapor, whose byte-identical reports are SAFETY-ONLY evidence.**
Every one of the 501 new call edges was audited mechanically, not sampled: 429 name a member of a real
supertype and 72 rows changed by pure propagation with no new edge. Exactly one row lost a disclosure
value anywhere (`WKInterfaceImage.image` dropped `invisible: ['TVUIKit']`) and it went
`inferred: [] -> ['Unknown']` in the same row — strictly stronger. Ground-truthed from the libraries'
own source, never from candor's report: Alamofire `DataRequest._response` → `appendResponseSerializer`
(`Request.swift:589`), `DataStreamRequest.asInputStream` → `resume()` (`:768`),
`UploadRequest.didFailToCreateUploadable` → `retryOrFinish` (`:543`, a two-level climb), swift-nio
`Socket.write` → `withUnsafeHandle` (`BaseSocket.swift:385`), RxSwift `DefaultIfEmptySink.on` →
`forwardOn` (`Sink.swift:26`, a generic base). **77 Alamofire rows gained `Net` + `netClass`** — the
`deny Net` recall this engine previously failed on Alamofire's own request path.

**Every guard degraded, and each turns a NAMED test red** (`InheritedImplicitSelfCallProcessTests`):
the else-if ORDER → `testAnOverrideWinsOverTheInheritedBody`; the `matchOverloads` route →
`testAnOverloadedInheritedMemberResolvesPreciselyAndNeverVanishes` (`Sub.callsEffectful` vanishes — the
sin the fix closes, reintroduced); the `!inherited.isEmpty` guard →
`testAnUnresolvedUnqualifiedCallInASubclassKeepsItsNativeDisclosure` (`native:unlink` swallowed).
Revert-red verified by actually stashing the source change: 5 of 8 tests RED, 20 assertions.

**Known residual, measured and NOT closed here.** A project-level free function with the same name as a
member of `self` still claims the call first, so `func wipe(_:)` at module scope beside
`class Base { func wipe(_:) }` makes both `SubS.caller` (inherited) and `OwnS.caller` (own class)
silent — executed, the file really is deleted, and Swift binds the MEMBER in both. That is a distinct
finding one arm over, reported rather than fixed in this change.

### ⚠ R215 — an unannotated `let`/`var` COPY of a container dropped its element index, for NOMINAL elements too

`stores.forEach { $0.eff() }` charges `Fs`. `let ys: [Store] = stores; ys.forEach { $0.eff() }` charges
`Fs`. **`let ys = stores; ys.forEach { $0.eff() }` — the same program with the annotation removed —
reported the enclosing function ABSENT from `functions[]`**: no effects, no `Unknown`, no row. Nominal
element types, not only callable ones, which is why R192 and R211 (both about callables) left it
standing — and it is why **Kingfisher scored ZERO instrumented branch hits for R211**: its real
`let blocks = pendingBlocks; blocks.forEach { $0() }` is an instance of THIS, not of that.

**Nine spellings on the row's own shape, and widening past them (§9) found the scalar sibling.** The
element form covers a field, a `self.`-qualified field, a parameter, a local, a module-scope global, a
dictionary under both `for (k, v)` and `.values`, a chained copy-of-a-copy, and a `[() -> Void]`. The
sibling the row did not name is the same binder one type away: `let a = one; a.eff()`, `let b = param`,
and `let g = fm; try? g.removeItem(…)` over `FileManager.default` — an ordinary scalar copy dropped
`vars` exactly as the container copy dropped `arrayElem`, and a real file deletion read silent-pure.

**The mechanism.** Every other initializer shape in `visit(VariableDeclSyntax)`'s unannotated chain
reaches a resolver — a ctor/factory call and a cast/ternary/subscript both go to `rootOf`, an array
literal to its own elements — and a plain COPY reached none of them: the DeclReference arm answers only
a `localFreeFns` NAME and the MemberAccess arm only a singleton accessor. So `arrayElem`, `dictElem` and
`vars` were all dropped and the copy was untyped. The fix consults the three resolvers that already hold
the answer (`elementTypeOf`, `dictValueOf`, `rootOf`), in the order the ANNOTATED binder asks them —
container before scalar, because `typeName` declines `[T]`/`[K: V]` and `rootOf` does not. The scalar arm
takes a BARE IDENTIFIER only: `rootOf`'s member arm hands back the BASE's type for a member it cannot
place, so `let d = fm.temporaryDirectory` would type `d` as `FileManager`. Whether any compiling program
can spend that wrong type is a question this change did not answer, so the restriction is worded as the
assumption it is and the member-access scalar half is filed, not fixed.

**Real-code recall, one variable held.** Kingfisher's `DownloadTaskUpdatedCallbackGate.open` —
`let blocks = pendingBlocks; … blocks.forEach { $0() }` over a `[@Sendable () -> Void]` its own
`execute(_:)` appends caller-supplied blocks to — was **ABSENT** and is now `['Unknown'] callback:$0`.
Same tree, same policy, same command, different binary: `deny Unknown DownloadTaskUpdatedCallbackGate.open`
goes from **`policy ✓`, exit 0** to an `AS-EFF-006` violation, exit 1. GRDB's `Set.union(_ cursor:)`
and `Set.intersection(_ cursor:)` (`var result = self; try result.formUnion(cursor)`) gain `Db` +
`Unknown` for the same reason — they really step a database cursor. swift-nio's
`ChannelOptions.TCPConvenienceOptions.applyFallbackMapping` (`var result = universalBootstrap`) gains
its `NIOClientTCPBootstrap.channelOption` edge.

**A/B wide-keyed on every disclosure channel** — Alamofire, GRDB, Kingfisher, swift-collections,
swift-crypto, swift-nio; 11,639 common rows: **ADDED 36 REMOVED 0 CHANGED 108** (narrow key: 14), with
the changed branch INSTRUMENTED first — **465 hits** (52/208/105/814/129/455 reached, 17/78/31/229/35/75
resolved), against R211's 3 and R192's 0 on the same six corpora. **Zero rows lost an effect.** Sixteen
rows gained a concrete (non-`Unknown`) effect and every one was ground-truthed from source rather than
from candor's own report; four of them (`DatabaseRegion.intersection`, `TableRegion.intersection`,
`TableRegion.union`, and their `Set` leaf) inherit `Db` through candor's existing sound-union treatment
of an ambiguous overload — GRDB's `extension Set { func intersection(_ cursor: some Cursor) }` shares a
name and an arity with the stdlib's, so both candidates are charged. That is over-charge by a
pre-existing policy this change did not touch, and it is stated rather than narrowed away.

### ⚠ A local forwarded to a HOF was resolved against a same-named FREE FUNCTION — pre-existing, found by R215's A/B

Measured on the shipped `969effa` with an ordinary ctor-typed receiver, so **not caused by R215** — but
R215's fix multiplies the call sites that reach it, and the first A/B of that fix removed two real GRDB
rows because of it. `argKinds` recorded every bare identifier argument as `.named(n)`, and the Driver's
callback-flow discharges a deferred callback parameter by looking `n` up in `freeFnByName`. So a LOCAL
`combine` forwarded to a HOF resolved against an unrelated `private func combine` elsewhere in the tree:
**GRDB's `OrderedDictionary.merge(_:uniquingKeysWith:)`**, which really does invoke a caller-supplied
closure, went from `['Unknown'] callback:combine` to ABSENT — certified pure — while its caller took an
edge to the wrong function and a reasonless `Unknown`.

The engine already answers that question correctly in two other places (the Driver's unqualified-CALL
shadow guard and the fn-reference ARGUMENT arm), so this is three implementations of one question where
the third had never been given the guard. `namesAFreeFunctionReference` is now the single authority and
the argument arm reads it too. It is a denylist — it refuses only a name it can place as a tracked local
— so what it refuses costs precision and never soundness: an undischarged deferral falls to the honest
`Unknown`. In isolation over the six corpora it is **safety-only (0 rows changed)**; in combination with
R215 it is what turns `REMOVED 2` into `REMOVED 0`.

Reverting `Sources/` leaves the new suite RED: **56 failures across 4 of 8 tests**. The four that stay
green are the absence controls, the stated-limit control and the free-function precision control, which
assert unchanged behaviour by construction.

### ⚠ R211 — a closure invoked while ITERATING a container was silent, and this is the spelling real code uses

The iteration sibling of R192, and it SURVIVED R192's fix — measured on both arms of `020f976`, not
found by a review. `for f in handlers { f() }`, `for f in dict.values { f() }`, `handlers.forEach { $0() }`
and `handlers.map { $0() }` reported the invoking function **absent from `functions[]`** — no effects,
no `Unknown`, no row — while `handlers.first` one source shape over disclosed correctly. **Nineteen
spellings were silent, not the five the row named**; widening the audit past the shapes it was handed
(§9) found the last four — an annotated loop binder (`for f: Cb in fs`), an annotated closure parameter
`{ (f: Cb) in f() }` and its bare `{ (f: () -> Void) in f() }` twin (which read as UNANNOTATED and was
cleared outright), and the `for (k, v) in dict` pair form. Eighteen of the nineteen are closed here.
The nineteenth is stated rather than quietly left: iterating a container of TUPLES that hold a closure
(`for p in pairs { p.cb() }` over `[(cb: () -> Void, n: Int)]`) is still absent and still invokes — it
needs the loop binder to carry a tuple-element index rather than a type name, which is a different
mechanism, and adding it here would be the parallel path this fix exists to avoid.

R192 completed the container element INDEXES and gave `callableValue` — the EXPRESSION half — subscript,
element-accessor and tuple-element arms. Iteration binds its element through neither: a `for` pattern
binding or a closure parameter records a type NAME in `vars`, and the invocation site for a bare `f()`
reads `opaqueFnLocals`/`fnTyped` and never `vars`. So the binder held the reserved function-element
spelling, `f()` resolved against no unit at all, and the enclosing function vanished. All four element
binders now route through one `bindCallableElement`, which extends R192's own `isCallableTypeName`
rather than adding a predicate beside it. An iterated element claims NO owner — the array owns the
container, not the closure — so the reason is `callback:<binder>`, matching what R192 gives `xs.first`.

REAL-CODE RECALL, and unlike R192 the library corpora do reach it. **GRDB's `Configuration.setUp`** —
`for f in setups { try f(db) }` over a `[@Sendable (Database) throws -> Void]` populated by the public
`prepareDatabase(_:)` with caller-supplied closures — was `inferred: []` on the R192 build and is
`['Unknown'] callback:f` here. `deny Unknown Configuration.setUp` over the GRDB tree goes from
**`policy ✓`, exit 0** to an `AS-EFF-006` violation, exit 1. swift-nio's `BaseSocketChannel.close0`
(`for callout in errorCallouts`) gains `unknownWhy: ['callback:callout']` — visible only on the wide
key, because that row already carried `Unknown` from an unrelated mechanism.

A/B wide-keyed on every disclosure channel — Alamofire, GRDB, Kingfisher, swift-collections,
swift-crypto, swift-nio; 11,637 common rows: **ADDED 0 REMOVED 0 CHANGED 2** (narrow key: 1), with the
changed branch INSTRUMENTED first: **3 hits**, against R192's 0 on the identical six corpora. No row
lost an effect, a call edge or a disclosure channel. One measured over-disclosure, stated rather than
narrowed away: a `let` global array of visible closure literals keeps its resolved effect and its exact
edge and now also carries the `Unknown` hedge. And `assert-audit.sh` caught this fix writing its own
false guarantee — a claim that a callable element and the `mono` protocol-bound flag are "disjoint by
construction", which holds only for code that compiles and is now worded as the assumption it is.

### ⚠ R192 — a closure read out of a CONTAINER was not a callable source, so its invoker was ABSENT

The R178 cardinal sin one level of nesting out, still open on the shipped 0.35.0 binary and re-measured
against it with ground truth EXECUTED. `if let h = handlers["k"] { h() }` over a `[String: Cb]` field,
its plainly-spelled `[String: () -> Void]` twin, `if let c = list.first`, and the tuple element `pair.0`
all reported the INVOKING function **absent from `functions[]`** — no effects, no `Unknown`, no row —
while `handlers["k"]?()` one line away was correctly `['Unknown'] callback:computed`.
`deny Unknown H.fireDictIfLet` exited **0** with *"policy rule matched NO function"* for every silent
shape and 1 for that control: the signature of this class, because the caller was never judged at all.
Eight spellings measured silent, across all fourteen R178 binder forms.

Both halves of R178 recurred, which is why the fix has two parts. `callableValue` — R178's single
authority for *"is this value CALLED, not merely read?"* — had no arm for a SUBSCRIPT, an element
accessor (`first`/`last`/`randomElement()`) or a TUPLE ELEMENT, so every binder went silent again the
moment the closure came out of a container. And under that, the wider one: `typeName` answers
`(name: nil, isFunction: true)` for a function type, so every container index that projects an element
through it — `arrayElem`, `dictElem`, `tupleElem`, `fieldArrayElem`, `fieldDictValue` and the
param/global twins — DROPPED a `[() -> Void]` / `[K: () -> Void]` / `(() -> Void, Int)` element
entirely. Those indexes are now COMPLETED with a reserved element spelling rather than shadowed by a
parallel index that could drift. A container element claims NO owner: `H.handlers` owns the dictionary,
not the closure, so the reason is `callback:`, matching the optional-chained twin it is brought into
line with.

REAL-CODE RECALL: **Firebase Auth's `AuthAppCredentialManager.callbackWithReceipt`** — `guard let
callback = callbacksByReceipt[receipt]` over a `[String: (AuthAppCredential) -> Void]`, then invoking
that caller-supplied callback — was ABSENT on the shipped 0.35.0 build and is `['Unknown']
callback:callback` here, taking three of its callers plus `AuthNotificationManager.canHandle` from
`['Fs']` to `['Fs', 'Unknown']`. `deny Unknown AuthAppCredentialManager.callbackWithReceipt` moved from
*"evaluated and bound nothing"* to an `AS-EFF-006` violation. Only the plainly-spelled half reaches it:
an alias-only fix would have missed Firebase entirely.

A/B, wide-keyed on every disclosure channel rather than on `inferred` — Alamofire, GRDB, Kingfisher,
swift-collections, swift-crypto, swift-nio; 11,637 common rows: **ADDED 0 REMOVED 0 CHANGED 0**, and
the changed branch was instrumented and counted first: **0 hits in all six**, so those six arms are
SAFETY-ONLY and say nothing about recall. That is what sent the evidence to a recall hunt over 20,290
Swift files on disk, which is where Firebase came from. FirebaseAuth (1,271 units): ADDED 1, REMOVED 0,
CHANGED 4, every change in the disclosure direction and no row losing an effect.

## [0.35.0] — 2026-09-03

- `AGENTS.md` now enumerates the full eleven-effect vocabulary including `Llm`, and the embedded
  `--agents` contract is regenerated from it (SOUNDNESS R155).

### ⚠ R178 — a stored optional closure invoked through an UNWRAP BINDER was ABSENT, in 14 spellings

A PUBLISHED cardinal sin, byte-identical on the v0.34.0 build and on this branch before the fix.
`if let c = cb { c() }` and `cb.map { $0() }` over a stored optional closure reported the INVOKING
function **absent from `functions[]`** — no effects, no `Unknown`, no row — while `cb?()` one line away
disclosed `Unknown`/`unresolved: true`/`callback:computed`. `pure`, `deny Fs` and `deny Unknown` over
`Holder.fireIfLet` all exited **0** with *"policy rule matched NO function"*, which is this class's
signature: the caller was never judged at all. Ground truth EXECUTED.

Fourteen spellings, measured before anything was written, and they shared no branch — `if let`,
`if let self.`, `guard let`, the shorthand `if let cb`, `.map { $0() }`, `.map { f in f() }`,
`switch case .some(let c)`, `if case let .some(c)`, `if case let c?`, `let c = cb ?? {}`, over both a
`typealias`-spelled and a plainly-spelled field, plus a fn-typed optional parameter and local. What they
share is upstream: nothing in the collector could answer *"the value being unwrapped is a FUNCTION"*. One
predicate answers it now and each binder position asks.

**A second, wider defect sat under it.** `typeName` returns `(name: nil, isFunction: true)` for a function
type, so `typealias Cb = () -> Void` was recorded in NO alias table and every callable spelled through it
read as a plain nominal type — an alias-typed FIELD, PARAMETER and LOCAL were each invisible as callables
while the plainly-spelled twin one line away disclosed. The Driver now completes the three indexes that
carry the `isFunction` flag with exactly what `DeclCollector` would have written had it known, so the two
spellings are byte-identical downstream rather than two paths that happen to agree.

REAL-CODE RECALL: **Alamofire's `Adapter.adapt` (both overloads) and `Retrier.retry`** — the public entry
points of its closure-based `RequestInterceptor`s, whose bodies do nothing but invoke a caller-supplied
`AdaptHandler`/`RetryHandler` — were ABSENT on the published v0.34.0 build and now read
`['Unknown'] dispatch:Adapter.adaptHandler`. `deny Unknown Adapter.adapt` bound nothing before and is a
violation now.

A/B, WIDE KEY (every disclosure channel, not just `inferred`), 5 corpora, **15,861 analyzed units**:
ADDED 3 · REMOVED 0 · CHANGED 62. Zero rows lost an effect; zero lost a call edge; 4 lost an `unknownWhy`
reason and every one is a ground-truthed owner CORRECTION (`dispatch:HTTPServerProtocolUpgrader.
shouldUpgrade` → `dispatch:NIOWebSocketServerUpgrader.shouldUpgrade`, and the protocol does not declare
that member — the concrete type does). Branch reach was counted first with an instrumented binary:
swift-nio 36 hits, Alamofire 50, swift-argument-parser 5, **swift-collections 0, swift-algorithms 0** —
those two arms are safety-only and their zero-diff says nothing either way.

The A/B caught two regressions the fix now carries the answer to: a callable field whose name is also a
METHOD on the same type is left alone (swift-nio's `ClientBootstrap` declares both a
`channelInitializer` property and a `channelInitializer(_:)` builder, and completing the field turned a
real method edge into a hedge), and a binder that re-binds a fn-typed parameter under its OWN name adds
nothing, because the existing callback-flow deferral answers it better.

The reason carries the owner: SPEC §4 ⟨0.7⟩ makes `dispatch:owner.member` the one normative detail, so a
field unwrap answers `dispatch:Holder.cb` and a parameter/local unwrap — which genuinely has no owner —
answers `callback:c`. And an unwrapped callable is not always opaque: `let cb: Cb? = { … }` has a visible
closure unit, so the binder spelling resolves it EXACTLY (`['Fs']`, no reason owed) through R96's single
authority, a `var` gets R96's union (the visible default AND `Unknown`), and only a field with no visible
unit hedges — the binder spelling is never less precise than `obj.cb()` for the same program.

### R180 — ⟨0.35⟩ at a protocol dispatch site: NO CHANGE, and the reasoning is pinned by tests

Filed as *"swift fails ⟨0.35⟩(b)'s third conjunct — `Widget.fire` is `Unknown` + `unresolved: true` with
no `unknownWhy`"*. The observation is exact; the conclusion does not follow, and emitting the reason
would have violated the spec rather than satisfied it.

SPEC §2 requires `unknownWhy` on a fn that introduces `Unknown` **DIRECTLY**, and requires it **absent
when purely inherited**. That row has `direct: []` and `calls: [ClosureTask.go, Repaint.go]` — it
RESOLVED the dispatch, taking ⟨0.35⟩'s branch **(a)**, to a conformer whose own effect happens to be
`Unknown` because that conformer invokes a stored closure field; `ClosureTask.go` carries
`dispatch:ClosureTask.f`. Claiming the inheriting caller as a source is the one thing `blindspots` exists
to prevent. `path Widget.fire Unknown` already answers `Widget.fire → ClosureTask.go [Unknown source]`.

Instantiating the toggle the clause actually names — one conformer whose effect is VISIBLE, then one
unrelated pure conformer added and nothing else changed — the caller carries `['Fs']` in both arms. The
java/ts vanishing does not reproduce here. The engine's branch-(b) machinery is proven able to fire in
the same test file, on a genuinely incomplete candidate set (a requirement satisfied by an inherited
superclass method), where it emits `['Unknown'] unresolved:true dispatch:Task.go`.

### ⚠ R73 — a module-scope global RECEIVER resolved to its own bare identifier, not to the method

Ships here; the published 0.34.0 advisory promised it and this is the entry it never got.
`final class Worker { func doWork() { …writes a file… } }` · `let worker = Worker()` ·
`func invoke() { worker.doWork() }` — five lines, no protocol, no closure. On v0.34.0 `invoke` was
**ABSENT** from `functions[]` and `deny Fs invoke` exited **0**, `policy ✓`; here `invoke` reads `['Fs']`
and the same rule exits **1**. The call-graph sidecar showed the mechanism plainly: `invoke → ["worker"]`,
`worker → []`, with `Worker.doWork` disconnected — the edge pointed at the global, which has no effects.

BOUNDED, and the bound is the honest part: an UNSCOPED `deny Fs` still exited 1 on v0.34.0, because
`Worker.doWork` is itself in the report. What this defeated was CALLER ATTRIBUTION — scoped and layered
policies, `path`, `gains`, `tour` and `fix-gate`, i.e. the reachability surface. Same class as R65/R66/R71.

### ⚠ R74 — top-level code is keyed by its MODULE, so one target no longer inherits another's effects

Ships here, found while fixing R73, and it is the opposite direction: a FABRICATION. A package with two
executable targets collapsed every target's top-level code into ONE `functions[]` entry keyed by the
literal qual `"<main>"`, carrying the UNION of both.

Measured on a two-target fixture where each target's top-level code performs a DIFFERENT effect —
v0.34.0: one row, `<main>` `['Env', 'Fs']`, located at the PURE target's file. Here: two rows, `<main>`
`['Fs']` at the target that writes and `<main>#1` `['Env']` at the target that reads the environment.

**Say exactly what closed.** On a fixture where one target is genuinely pure there is still only ONE
`<main>` row after the fix — not because the merge survived, but because a pure `<main>` carries no
effects and every engine omits pure functions; what moved is that the surviving row's `loc` is now the
target that performs the effect instead of the one that does not. WHAT DID NOT CLOSE: the suffix is
POSITIONAL, assigned alphabetically over the top-level modules, so `<main>#1` is not a stable name for a
particular target — adding or renaming a target renumbers it, and a policy still cannot name one
target's top-level code by a meaningful identifier.

This also invalidated the swift-nio arm of R73's own A/B, which was re-run after this fix rather than
trusted.
### ⚠ R135 — `flock` is a raw syscall AND a struct, so building a lock record read `Unknown`

R130 added `flock` to the `native:` disclosure allowlist in the same commit whose *"DELIBERATELY STILL
ABSENT"* block excludes `stat`/`statfs` **because they are also structs**. `struct flock` is the fcntl
advisory-lock record, so `var fl = flock()` — a zero-argument construction that touches no fd and no path
— was charged `Unknown` + `unknownWhy ["native:flock"]`, and `deny Unknown describeLock` exited **1** over
it. Never published; introduced and closed inside the same unreleased block.

GROUND TRUTH EXECUTED on both platforms — the fixture is an SPM package that was built and RUN
(`describeLock() = 3` on macOS, `= 1` under `swift:6.1`; `F_WRLCK` differs, the program does not).

**The fix is ARITY, not deletion.** Dropping the name would have traded the fabrication for silence on the
real `flock(fd, LOCK_EX)`, which exists in shipped code (swift-tools-support-core
`Sources/TSCBasic/Lock.swift:138,140,160`). A C function that requires an argument cannot be what a bare
`name()` bound to, so a zero-argument call to an allowlisted name is suppressed — **except** for the names
whose C prototype really is nullary, which are exempted by name in `NATIVE_DISCLOSURE_C_NULLARY_FNS`.

`!argLabelled`, R130's other narrowing, could not have caught this: a struct construction carries no
labels either, so `flock()` and `flock(fd, LOCK_EX)` are identical on every field that branch reads except
the count.

THE AUDIT, because the trigger was one name. All 84 allowlist entries were probed with
`func p(_ x: <name>) {}` and `_ = <name>()` under `swiftc -typecheck`, on macOS and on Linux under
`swift:6.1`:

- **`flock` is the only name on the list that is also a TYPE** — on both platforms (glibc declares
  `struct flock` exactly as Darwin does), so the Linux half is measured rather than inferred.
- **`fork` and `vfork` are the only nullary entries**, `pid_t fork(void)` in both platforms' `unistd.h`.
  A blanket "zero arguments ⇒ not a C call" would have made `fork()` silent — a cardinal sin swapped in
  for a fabrication. Executed under `swift:6.1`: a `fork()` + `waitpid` fixture really forks and reaps.
  `ptrace`/`setresuid`/`setresgid` are declared on neither Swift overlay and were read from the headers
  instead; that part is analysis, and is labelled as such in the source.
- No allowlisted name resolves with only the Swift stdlib in scope (84/84 "cannot find in scope"), so
  there is no stdlib-collision class; a project's own declaration of one of these spellings resolves
  several arms earlier in the Driver and never reaches this branch.
- CORRECTION to R130's own comment: its stated reason covers `stat` and `statfs` and **not**
  `lstat`/`fstat`, which are functions only. All four are now admissible under the arity gate — left out
  deliberately, as a stated under-report awaiting its own over-charge control, because widening the
  disclosure surface is a separate change from removing a fabrication.

A/B — 17 packages, **20,929 common rows**, keyed on EVERY field (`inferred`, `direct`, `incomplete`,
`declared`, `invisible`, `unknownWhy`, `unresolved`, `netClass`, `fs`, `paths`, `hosts`, `commands`,
`ambiguous`): **ADDED 0 · REMOVED 0 · CHANGED 0.** Pre-image: a release binary built from `29f317a` in a
separate worktree, proven pre-fix by reporting `native:flock` on the fixture the post binary reports
`functions: 0` for.

**BRANCH HITS (§E1), and this A/B is SAFETY-ONLY.** A third, instrumented binary counted every arrival at
the changed branch: **83 arrivals, 83 `PASS` (argc > 0), 0 suppressions, 0 nullary rescues.** The corpus
contains no instance of the shape, so the byte-identical result is an over-charge control and **not**
evidence the fix fires. What fires it is the executed fixture and the revert test. A recall hunt over the
17 packages plus swift-package-manager, swift-system, swift-corelibs-foundation and swift-nio-extras found
34 textual zero-argument calls to an allowlisted name and **every one resolves to a local declaration**
(swift-collections' own `func remove()`, swift-nio's `FileDescriptor.opendir()`); SwiftPM's apparent
`flock(fd, LOCK_EX)` sites are inside a generated-source STRING LITERAL, which candor reads correctly as
one unit — a near-miss, recorded rather than counted.

REVERT TEST, run twice rather than reasoned about. Reverting the gate turns three rows red. Replacing it
with the tempting blanket `argc > 0` turns **a different row** red — `spawnChild` comes back with
`["native:waitpid"]` alone, `fork()` gone silent. A suite that only reverts the whole change cannot tell a
correct narrowing from an over-wide one, because both fix the bug in front of them.

### ⚠ R130b — the Foundation file routes that are neither `FileManager` nor raw C

The other half of "does the `Fs` rule cover only the ordinary spelling". Surveying 27 Swift-level routes
against the pre-fix binary, one executed fixture each, found a second family reading **silent-pure** —
absent from the report entirely, which under ⟨0.21⟩ is a positive purity claim:

| route | pre-R130b | why it matters |
|---|---|---|
| `NSString(contentsOfFile:)`, `NSDictionary(contentsOfFile:)`, `NSArray(contentsOfFile:)` (and the `contentsOf:` forms) | ABSENT | `String(contentsOfFile:)` beside them was charged. `NSDictionary(contentsOfFile:)` is how a decade of plist-reading Swift is written. |
| `NSData.write(toFile:)` | ABSENT | the bridged twin of `Data.write(to:)`, charged since ⟨0.29⟩ |
| `URL.checkResourceIsReachable()`, `.checkPromisedItemIsReachable()`, `.resourceValues(forKeys:)`, `.setResourceValues(_:)`, `.bookmarkData()`, `.resolvingSymlinksInPath()` | ABSENT | `URL` had no κ entry at all, because nearly all of it is pure path algebra. `checkResourceIsReachable()` is a `stat` and the sibling of `FileManager.fileExists`, always `Fs`. |
| `OutputStream(toFileAtPath:)`, `OutputStream(url:)`, `InputStream(fileAtPath:)`, `InputStream(url:)` | ABSENT | `kappaFree` is keyed on `(name, argCount)` and `InputStream(fileAtPath:)` / `InputStream(data:)` are both one argument — only the LABEL separates a file open from an in-memory stream, so the arm had to move beside `chargeContentsCtor` where the syntax node is in hand |
| `NSURLConnection.sendSynchronousRequest` etc. | ABSENT (`Net`) | the pre-URLSession class, still all over legacy code |

Ground truth EXECUTED for the four `Fs` rows: `NSDictionary(contentsOfFile:)` read back one key from a
plist it had just written; `checkResourceIsReachable()` returned false then true across a file creation;
`OutputStream(toFileAtPath:)` left 8 bytes readable by an independent read; `NSData.write(toFile:)` left 7.
Pre-fix each was ABSENT and all five policy forms exited 0. The `NSURLConnection` row is ANALYSIS-ONLY and
is labelled so in its test.

The additions are verb-precise and each carries its own fabrication control: `URL`'s path algebra
(`appendingPathComponent`/`standardized`/`pathComponents`), the in-memory streams
(`OutputStream(toMemory:)`, `InputStream(data:)`), and `NSURLConnection.canHandle(_:)` must all stay
uncharged, and are pinned.

A/B, same 13 packages and same wide key: **ADDED 1 · REMOVED 0 · CHANGED 14**. All 15 audited against
source: 13 genuine recall gains (Kingfisher's disk cache ×8 through `resourceValues`/`checkResourceIsReachable`,
Alamofire's `writeEncodedData` gaining its `write` direction through `OutputStream(url:append:)`,
swift-argument-parser's `executeCommand` + 2 callers through `checkResourceIsReachable`); **1 precision
gain that reads as a loss on the narrow key** — Alamofire's `MultipartFormData.append(_:withName:…)` drops
`Unknown` + `dispatch:URLConvertible.checkPromisedItemIsReachable` and keeps `Fs`, and a grep of the whole
package confirms no conformer declares that member, so the CHA entry was noise now answered precisely;
**1 over-charge riding a pre-existing defect** — Kingfisher's `MemoryStorage.Backend.isCached` gains `Fs`
because its only recorded call edge is literally `DiskStorage.Backend.value(String,ExpirationExtending)`,
a same-simple-name nested-type mis-resolution that predates R130 (it already carried that edge's `Unknown`).
Filed separately rather than folded in.

### ⚠ R130 — the raw-syscall disclosure was gated on `import Darwin`, and Foundation re-exports Darwin

R61 discloses `Unknown` + `native:<name>` for a raw C call on a curated allowlist (`system`, `unlink`,
`symlink`, `chmod`, `dlopen`, …), but only in a file whose imports named `Darwin`/`Glibc`/`Musl`/`WinSDK`.
**That second condition was a silent under-report over the whole allowlist at once**, because the imports
that put the C surface in scope are not the ones that name it: Foundation re-exports Darwin on Apple
platforms, and swift-corelibs-foundation re-exports Glibc on Linux (checked under `swift:6.1` in Docker,
not assumed).

Two SPM packages differing in ONE line, both built and RUN, each creating a real symlink verified by
`lstat` + `S_IFLNK` in the program's own output, scanned over a BARE directory so no manifest exclusion
could mask the verdict:

| arm | report | `deny Fs` | `deny Unknown` | `deny Fs Unknown` | `deny Fs doWork` | `pure doWork` |
|---|---|---|---|---|---|---|
| `import Darwin` | `Unknown`, `native:symlink` | 0 | **1** | **1** | 0 | 0 |
| `import Foundation` | **`functions: 0`** | 0 | 0 | 0 | 0 | 0 |

The Foundation arm carried no `Unknown`, no `invisible`, no `incomplete` — a positive purity claim over an
executed syscall. The gate is now the NAME allowlist alone, plus one narrowing that is a fact about the
language rather than a guess about intent: a C function imported into Swift has no argument labels, so
`remove(at: i)` cannot bind to libc's `remove`.

**Half 2 — the siblings that list never asked about.** R61's names were the ones its own repro used. The
`*at` twins of five names already on it (`unlinkat`/`renameat`/`mkdirat`/`symlinkat`/`linkat`/`fchmodat`/
`fchownat`), plus `openat`/`chroot`/`chdir`/`mkfifo`/`mknod`/`creat`/`opendir`/`readdir`/`closedir`/
`flock`/`fsync`/`mmap`/`umask`/`waitpid`/`copyfile`/`sendfile`/`chflags`/`utimes`, the `execl*` family and
the remaining `set*id` setters were silent under BOTH imports — one executed fixture per name.
`execve`/`execvP`/`fexecve`/`posix_spawnp` were in NEITHER table and are now concretely `Exec` beside
`execv`/`execvp`/`posix_spawn`, **and establishing**, so a runtime-built command through them can no
longer mask an `allow Exec` allowlist while the same command through `posix_spawn` fails closed.

`stat`/`lstat`/`fstat`/`statfs` are deliberately still absent and now say why in the table: `var s = stat()`
constructs the Foundation STRUCT, so that spelling appears in essentially every file that stats anything.

A/B over **13 real packages, 11,008 common rows**, keyed on every field (`inferred`, `direct`, `incomplete`,
`declared`, `invisible`, `unknownWhy`, `unresolved`, `netClass`, `fs`, `paths`, `hosts`, `commands`,
`ambiguous`), pre-image a release binary built from the parent commit in a separate worktree and proven
pre-fix on the fixture: **ADDED 2 · REMOVED 0 · CHANGED 39** (6 on `inferred` alone). All 41 audited
against source with no sampling: 40 correct — swift-nio's `Syscalls.swift` wrappers and its
`dlsym(dlopen(nil, RTLD_NOW), …)` under `import Atomics`, swift-nio-ssl's `opendir`/`readdir`/`closedir`
directory iterator, swift-tools-support-core's `flock`/`unlink`/`waitpid`, and 22 rows gaining
`incomplete: ["Fs"] → ["Exec","Fs"]` because `Process.launch` spawns a runtime command through
`posix_spawnp`. **One false**: swift-format's `DebugOptions.set` calls `remove(element)` on an `OptionSet`,
a bare one-argument call syntactically identical to a libc `remove(path)`, and is now disclosed `Unknown`.
That residual is stated rather than narrowed away — suppressing it would trade a disclosure for silence on
the C call.

### ⚠ R125 — a higher-order function lost its OWN `callback:` disclosure as soon as anything called it

A function whose fn-typed parameter is invoked (`func hof(_ body: (Int) -> Void) { body(1) }`) discloses
`Unknown` / `callback:body` — unless something in the scan calls it. Then the ⟨0.34⟩ per-caller callback
flow wrote the `Unknown` to each caller and never to the callee, so the callee dropped out of the report
and `deny Unknown <that function>` exited **0** over a value it provably cannot address. Two byte-identical
methods, one called and one not, answered differently; the fixture was built and RUN, and the closure the
called one receives really does delete a file.

Present in the published 0.34.0 artifacts (introduced by the ⟨0.34⟩ per-caller fix, not by anything since).
Across five real packages the callee now keeps its own disclosure on **93 functions** that previously
certified clean — `Mutex.withLockUnchecked`, `Deque._Storage.update`, `_HTable.find_Large(tester:)`,
`NIOAsyncTestingEventLoop.executeInContext`, `sockaddr_storage.withMutableSockAddr` and the rest of the
`with*` family, plus `_BTree.forEach` in swift-collections.

The callee's copy is added **only when not one caller resolved the deferral**, so every caller already
carries the identical `Unknown` and nothing propagates anywhere new: A/B over 7,876 common rows is
ADDED 59 / **REMOVED 0** / CHANGED 274 on every field, and every moved row is one of the 406 functions the
changed branch fired on. ⟨0.34⟩'s precision is untouched — a HOF whose callers all pass named functions
still carries nothing of its own, and no caller inherits another caller's target.

**Known residual, pinned by a test rather than left to drift:** when one caller resolves and another does
not, the callee is still left silent. Marking it would push `Unknown` into the caller that resolved
precisely, which is the fabrication ⟨0.34⟩ removed; closing it needs a per-caller node. That arm occurred
**zero times** in the five corpora (406 branch hits, 0 mixed).

### R126 — RETRACTED: there is no nested-func/closure/property-receiver conjunction

A reported loss of the `callback:` disclosure "inside a closure inside a nested `func` whose receiver is an
instance property" was an artefact of R125 above. The four arms it rested on differed in two variables:
only the property-receiver arm was ever *called*, and having a caller was the entire effect. A 20-arm
sweep holding "has a caller" constant — instance `let`/`var`, `static`, computed, subscript, tuple element,
local copy, nested-func parameter, nested-type property, literal receivers; direct, one closure, two
closures, nested func, nested func in a closure, closure in two nested funcs, `defer`, a stored local
closure, and a by-reference pass to a sync invoker — is ABSENT for **all twenty** before the R125 fix and
discloses `Unknown` / `callback:body` for **all twenty** after it. No position-specific hole exists.

### ⚠ R124 — `vars` is not in `ShadowSave`, so every raw `vars[…] =` in a scoped visitor leaked

`leaveShadowScope` gives back seven name-keyed FLAG maps. The TYPE indexes come back through a
different channel, `typeScopes`, written only by `scopeBindingType` — and of the eight sites that write
`vars`, two used it. The other six wrote the map raw, so a binder's type outlived the construct that
bound it, for the rest of the function body.

That is wrong in BOTH directions, and both were measured with rename controls and with the fixture
EXECUTED:

* **Silent under-report.** `func f(_ fm: FileManager) { if let fm = o { }; fm.removeItem(…) }` was
  ABSENT from the report over a file deletion the program is observed to perform. `deny Fs`, `deny Fs
  Unknown`, `deny Unknown` and `pure` all exited 0 on it — silent, not coarse. Nine binder forms.
* **Fabrication.** The mirror: an inner binder typed `FileManager` shadowing an inert outer parameter
  charged `Fs` to a call that provably deletes nothing.

Two of the nine were introduced since 0.34.0, by R96/R97/R98, and seven were pre-existing. Both new
ones came from this release's own work and one of them was asserted safe in a comment written by the
change that introduced it (*"the write lands INSIDE the closure's own save … so it cannot leak past
the closure"* — `vars` is not in that save):

* `visit(ClosureExprSyntax)` — R97's annotated closure parameter (`{ (fm: FileManager) in … }`).
* `visit(VariableDeclSyntax)` — R98's rewrite to `.skipChildren` hand-enumerates what to walk and
  `node.attributes` was not on the list, so a property-wrapper attribute ARGUMENT
  (`@Tagged(effTag()) var n`) was never visited at all. A different mechanism reaching the same
  silence.

The pre-existing seven: `typeClosureParams`' annotated and element arms, both of
`typeEnumCaseBinding`'s arms, `visitPost(OptionalBindingConditionSyntax)`, and the plain and
tuple binders of `visit(VariableDeclSyntax)`. They were found by widening the audit past the two sites
it was handed.

Every site now routes through `scopeBindingType` (or, for `typeClosureParams`, registers against the
closure's own node id, because it runs before the closure's scope is open). A/B over five real Swift
corpora (swift-collections, swift-nio, swift-argument-parser, swift-algorithms, Alamofire), 7,876
common rows keyed on EVERY field: **ADDED 0, REMOVED 0, CHANGED 16, `inferred` changes 0.** Regression
suite `BinderTypeScopeProcessTests`, revert-tested site by site.

### ⚠ R96 — a reassignable (`var`) closure FIELD is resolved from whatever default the scan saw

`README.md:44` promises: *"A function-typed value invoked (`let f: () -> Void` param, a closure-typed
field `d.f()`) reads `Unknown` — never silent purity."* The engine kept that only for a field with no
visible closure initializer. A `public var f: () -> Void = { }`, reassigned by anyone holding the
object, was resolved to the empty default and certified PURE — `deny Unknown <that unit>`, README's own
named strictness knob, exited 0 over a file deletion proved by running the program, and so did blanket
`deny Unknown`. **The discriminator was "is there a closure literal here?"; `var` versus `let` was never
consulted.**

The fix consults REASSIGNABILITY. A `let` stored property with an initializer cannot be assigned
anywhere in Swift, so it stays exactly resolved — no hedge, no flood. A `var` gets the UNION: the
visible default's effects (still genuinely reachable) AND the §4 `Unknown`, named as
`dispatch:<Type>.<field>`. Replacing rather than unioning would have traded this silent under-report
for a lost `deny <E>` on an effectful default. `pure <scope>` still passes on `Unknown` — that is
README.md:47 / AS-EFF-003, and `unverified --strict` now names the scope and prints the upgrade.

Four call sites (`f()`, `obj.f()`, `map(f)`, `map(obj.f)`) each spelled this rule themselves; they now
share one authority, `closurePropertyInvocation`.

### ⚠ R97 — 22 of 23 binder arms dropped the type; one `dealias` call was doing all the work

`typealias FM = FileManager; let fm = FM.default; try fm.removeItem(…)` was **absent from the report**
while the plain-spelled twin one line away was charged `Fs`. Of the 23 sites that bind a name to a
type, exactly one called `dealias`. Eighteen binder spellings were silent — parameter annotation,
annotated local, inferred local, `for…in` annotation, `if let`, `guard let`, `as!`, `as?`, return type,
stored property, module-scope global, alias-of-alias, module-qualified alias — plus three siblings that
were broken with **no alias involved at all**: `switch case let x as T`, `if case let x as T =`, an
explicitly annotated closure parameter outside call-argument position, and `for x in [Host.singleton]`
over an inline array literal. All exit 0 on every policy form over a program whose only purpose is
deleting a file.

Fixed by three authorities rather than 22 more calls: `rootOf` dealiases its ANSWER once (so `vars`,
`fields`, `globalTypes`, `returns` and `tupleElem` are alias-transparent by construction, including
producers not yet written, and a module qualifier is stripped there too); `typeCastBinder` is the one
routine that types a `case let x as T` binder for all three grammars that spell it; and
`leaveShadowScope` performs the type restore for every scope, so a binder can be typed without each
statement kind owning a save.

A seventh spelling was found by attacking this change's OWN "alias-transparent by construction" comment
rather than by a fixture: the `callAsFunction` arm reads `vars[name]` directly instead of through
`rootOf`, so `typealias C = Caller; func b(_ c: C) { c() }` was silent while the `Caller`-spelled twin
charged. Fixed, and the comment now says what it covers and what it does not.

RESIDUAL, measured and executed: `let c: (FileManager) -> Void = { fm in … }` — an UNANNOTATED closure
parameter typed only by the closure variable's annotation — is still silent, and is pinned as such.

### ⚠ R98 — a binder that shadows its receiver's name loses the effect in its own initializer

rust R92's ordering bug, one language over. The initializer or sequence expression is a CHILD of the
binder's syntax node, so a visitor that cleared or rebound the name and then descended resolved that
expression against a receiver it had already destroyed. Holding everything constant but the binder's
name: `if let w = w.kill()` ABSENT vs `if let q = w.kill()` `['Fs']`, and the same pair for
`guard let`, `while let`, `for…in`, plain `let` and `if case let w?`.

One rule in three places: the expression that produces the value is walked BEFORE the name it binds is
touched. `OptionalBindingConditionSyntax` and `MatchingPatternConditionSyntax` defer the binding to
`visitPost`; `ForStmtSyntax` and `VariableDeclSyntax` walk the sequence/initializers explicitly and then
skip children. `catch let` and `switch case let` were ALREADY correct — their producing expression is
not a child of the binder's node — and are pinned so the list is closed.

- **R79 (SOUNDNESS.md), partial — the false "nothing hidden" clean bill over a ≥1-Unknown graph.**
  `candor: nothing hidden — every effect sits where its name says it should.` is an ABSOLUTE claim, and
  the scan-note (`emitSurface`) and `tour` shared one formula — "is at least ⅓ of the graph Unknown" —
  that licensed the unqualified sentence over any report whose Unknown count fell below that line,
  however small a fraction of the codebase it was. A handful of unresolved-dispatch callers in an
  otherwise large, mostly-resolved real package never crossed ⅓, so the unqualified claim kept printing
  over a report that demonstrably had something hidden. `unknown == 0` is now the ONLY gate for the
  unqualified sentence; any nonzero count gets a qualified one (a NEW, lighter tier below the existing
  ⅓ line, alongside the pre-existing dense-graph one). Both callers now share one `unknownDensity`
  function (`CandorCore/Surface.swift`) rather than two independent copies of the same formula.
  **PARTIAL**: this closes the false-disclosure half of R79. The silent under-report half — a caller
  through a cross-module/cross-package global receiver vanishing from `functions[]` entirely — remains
  OPEN; see SOUNDNESS.md R79 for the measured reason a disclosure-only fix at that exact call site was
  attempted and reverted (it broke 8 unrelated, pre-existing tests spanning keypath charging, fn-ref
  shadowing, singleton-field typing, accessor joins, global initializers and protocol-shadow
  resolution — the terminal member-access fallback is shared far more widely than R79's own shape).
  A/B over swift-collections/algorithms/argument-parser/nio (fresh clones): byte-identical
  `functions[]` before/after (this change touches only stderr/stdout prose, never report content).

- ⚠ **R85 (SOUNDNESS.md) — a FACTORY-initialized or DESTRUCTURED public global drops the caller
  silently, the same cardinal sin R79 closed for a direct constructor call, one binder shape over.**
  `public let sharedWorker = makeWorker()` (a factory call rather than `= Worker()`) and
  `public let (a, b) = (Worker(), 42)` (tuple-destructured) both left the CALLER absent from
  `functions[]` entirely — not merely `Unknown`, absent — while the callee itself stayed correctly
  classified and the engine's unqualified "nothing hidden" clean bill printed over the gap regardless.
  Ground truth EXECUTED: changing one line from `= Worker()` to `= makeWorker()`, everything else held
  constant, took the report from `<main>`/`run` carrying `Fs` to only `Worker.doWork` — both callers
  gone. `deny Fs run` and `deny Fs <main>` both went exit 0 over provable file I/O; `deny Unknown` also
  went exit 0 (no disclosure either — a true silent gap, not a coarser answer).

  ROOT CAUSE, two independent binder shapes, one question: `Driver.swift` populated
  `publicGlobalTypesByModule` only from the per-file merge of `globalTypes`/`globalPublic`; a factory
  global's TYPE resolves in a separate, LATER pass (once the project-wide `returns` index exists) that
  wrote only into the module-local `globalTypesByModule` and never revisited the cross-module-visible
  table. Separately, `DeclCollector` ran its type-inference logic ONLY for the plain-identifier binder
  shape — a tuple-destructure pattern's elements never entered `globalTypes`/`globalPublic` at all, for
  any module, so a destructured global was untyped full stop, not merely invisible cross-module.

  FIX: both binder shapes now feed the SAME authority the direct-constructor shape always used, rather
  than gaining a third write site that could drift the same way again. `DeclCollector.inferGlobalType`
  is one function shared by the plain-identifier binder (the whole initializer) and each element of a
  tuple-destructure binder (its own positional sub-expression), covering explicit annotation / ctor
  call / factory call / singleton access identically for both, and marking `globalPublic` on every
  branch including the deferred factory one (R79 left that branch out of `globalPublic` entirely, which
  was the other half of the gap — a factory global's public/open FACT is known at parse time,
  independent of when its TYPE resolves). In `Driver.swift`, `publicGlobalTypesByModule` is no longer
  written at per-file-merge time; it is DERIVED once, after every pass that can populate the underlying
  `globalTypesByModule` (the merge AND the later factory-resolution pass) has run, from that table plus
  a new `globalPublicByModule` name set. Two upstream tables, one filter, computed once — not two
  separate write sites that can answer a different question about the same name.

  CONTROLS, all executed: the two sin fixtures (factory, destructured) both flip caller ABSENT ->
  carries the callee's real `Fs`. A genuinely PURE factory/destructured cross-module global gains
  NOTHING (over-charge control). A non-`public` factory/destructured global still does NOT resolve
  (access control — resolving it would be fabrication dressed as a fix). R79's own direct-constructor
  case and its three original controls still pass unchanged. Revert test: stashing the fix turns
  exactly the two fix-pinning tests red (`FactoryAndDestructuredGlobalReceiverProcessTests`); the four
  control tests in that file pass with or without the fix — not vacuous.

  ALSO FIXED, same round: R79's own fourth control, `testAmbiguousCrossModuleGlobalNameResolvesNothing`
  (two imported modules both declaring `public let sharedWorker`), asserted behaviour for a program
  shape that does not compile — `swift build` on that exact fixture fails with `error: ambiguous use of
  'sharedWorker'`, unconditionally, in every language mode tried. No reachable Swift program can trigger
  the `moduleCount > 1` exclusion branch it existed to pin, so it was evidence of nothing. Replaced with
  `testInternalGlobalInOneModuleDoesNotPoisonAPublicSameNameInAnother`: a REACHABLE, executed sibling —
  one imported module declares the colliding name `internal`, the other `public` — that genuinely
  compiles and runs, and exercises the real candidate-counting logic (an internal declaration must never
  enter `publicGlobalTypesByModule` and must not inflate the ambiguity count against the real public
  candidate).

  1006/1006 tests (1000 + 6 new), `smoke.sh` 148/148, `fuzz.py` 25/25, `fabrication_probe.py` 28/28,
  `soundness/realworld/recall/recall.sh` 5/5, `ci/self-gate.sh` OK; `soundness/realworld/run.sh` and
  `disclosure_recall.sh` SELFSKIP on Darwin (Linux+strace only), reported UNRUN not green.

## [0.34.0] — 2026-08-31

- **UPGRADING FROM 0.33.1 — re-baselining is not review.** ⟨0.34⟩ is NON-ADDITIVE and this wave
  corrects the classifier in BOTH directions. After regenerating a baseline, **diff it against the
  old one**: effects this release REMOVES will never trip any gate, because `gains` and the baseline
  guard alarm only on effects appearing. A scoped `deny` that went quiet needs eyes, not a re-run.
  Full note, with the measured per-engine numbers and the loud-vs-quiet split, is in the
  [umbrella changelog](https://github.com/tombaldwin/candor/blob/main/CHANGELOG.md).

- **⟨0.33⟩ era markers on permanent prior-floor literals.** `release-preflight [2]` hunts the prior
  floor to catch a bump-miss, and a rung's own ladder comparisons (`spec_predates(spec, "0.33")`)
  reference 0.33 FOREVER by design — so [2] could never go green by fixing anything. Those sites now
  carry a `⟨0.33⟩` marker saying the literal is the RUNG this code names, not a version that bumps.
  Comment-only; no behaviour change.


- ⚠ **CARDINAL SIN (silent under-report) — R33's deinit-glue fired only where the construction ROOTED
  A LOCAL BINDING; every other construction POSITION was silent.** A class with an effectful `deinit`
  is charged to the scope that releases it. That charge hung off `visit(VariableDeclSyntax)`, in three
  binder-shaped call sites, so `let x = Ctor()` was charged and **nineteen other positions were not** —
  `_ = Ctor()` (no `let`), a bare expression statement, a call ARGUMENT, an array / dictionary / tuple
  literal element, a struct-field argument, a capture list, `if let` / `guard let` / a `switch`
  subject, a TUPLE DESTRUCTURING, a ternary arm, `Ctor().member`, `xs.append(Ctor())`. Most contain no
  closure and no existential, which is why the earlier "binder shape" framing could not see them: the
  discriminator was never the binder, it was the POSITION.

  GROUND TRUTH EXECUTED: the shapes were compiled and run with an unbuffered `deinit` interleaved
  against call/return markers — every one printed **before** its function returned. Gate consequence,
  measured: a scoped `deny Fs Callers` over eleven such functions reported **4 violations where the
  truth is 11**; the silent ones sat inside `analyzed.count` with no `Unknown`, no per-fn `incomplete`
  and no advisory, which is an affirmative purity claim. Severity is bounded and stays bounded: an
  UNSCOPED `deny Fs` still fired, because the `Type.deinit` units are themselves reported. This
  defeated scoped and layered policies, `path`, `gains`, `tour` and `fix-gate`, not a blanket deny.

  The rule is now stated ONCE, at the construction expression, and the three binder call sites were
  REMOVED rather than left beside it — two paths computing one fact are free to disagree, which is
  exactly how this vein opened. One of those sites claimed in its comment to cover `_ = Loud(path)`
  while sitting behind a `WildcardPatternSyntax` check, which is the `let _ =` spelling; a bare
  `_ = Loud(path)` is not a `VariableDecl` at all. A claim written down stops being checked.

  **The escape gate is the load-bearing half** (candor-spec SOUNDNESS.md R49: rust's analogous `Drop`
  fix went regression-green and was REVERTED on the A/B, fabricating 14 false `Unknown`s on flate2).
  A construction escapes via `return`/`throw`, a binding whose name is returned, an assignment into a
  member/subscript/returned local, a stored property or global, or an implicit return. **Three
  fabrications the first cut introduced were caught by the corpus A/B and by nothing else**, each now
  pinned by a control falsified in both directions: an enum case with a payload resolving through the
  leaf-keyed `returns` index (GRDB charged `Database.trace_v2` the `Db` of an unrelated `Statement`
  class, over a `TraceEvent.Statement` that is a STRUCT); a stored-property/global initializer, whose
  unit body IS the initializer so the ancestor walk never reaches the binding (Kingfisher,
  swift-crypto); and IMPLICIT SELF in an initializer, `token = Ctor()` read as a local (Alamofire).

  A/B over **13 real packages, 9,566 effectful functions**: 0 removed, 0 effect-set changes, **2 new
  rows**, both `Unknown`, both swift-nio's `self.addHandlers([… ByteToMessageHandler(decoder) …])`.
  STATED LIMIT, not a closure claim: a value handed to a callee that RETAINS it is charged, because
  syntax cannot see the callee's retention — the same over-approximation the bound-local path has
  always made for `let x = Ctor(); self.registry.append(x)`. A member-access factory bound to a local
  (`let s = db.makeStatement(…)`) was charged before and is not now: zero measured instances of it
  recovering a real deinit across the corpus, one measured instance of it fabricating.

- ⚠ **CARDINAL SIN (silent under-report), same day — the escape gate directly above suppressed a
  charge whenever a name was returned ANYWHERE in the function, not just on the path that actually
  ran it out.** `returnedNames` was a whole-function SET: every `return` in the body contributed every
  identifier it mentioned, and E2/E3 asked simple membership. That cannot distinguish "this value
  escapes on every execution" from "this value escapes on SOME execution" — mirrors candor-rust's
  `7af62f1` `Drop`-glue bug, found in the sibling engine an hour after it shipped:
  `let g = Loud(); if f { return g } else { return nil }` marked `g` escaping unconditionally, so the
  `f == false` path — where `g` is released right here — read silent-pure. A `switch` where only one
  case returns, a `throw` on the path that never reaches the qualifying `return`, and two UNRELATED
  same-named locals in sibling `if`/`else` branches all reproduced it the same way. GROUND TRUTH
  EXECUTED for every shape: an unbuffered `deinit` printed before its function returned on the
  non-escaping path, after on the escaping one.

  A second, unrelated hole surfaced chasing the first: `isImplicitReturnPosition` (E5, "the sole
  expression of a body is that body's implicit return") could not tell a genuine if-EXPRESSION
  implicit return from an `if`/`else` whose ARMS explicitly `return` — both parse to the identical
  `IfExprSyntax` shape, so `func f(_ cond: Bool) -> Int { if cond { let g = Loud(…); …; return 1 }
  else { return 2 } }`, a single-statement function body with a declared return type, read the ENTIRE
  if/else as escaping and silenced a construction several statements before either arm's own `return`
  — an ordinary, common Swift shape, present before this fix and unrelated to the E2 vein.

  Both are now answered by a bounded, SOUND (never-under-report) path check: `guaranteedToEscape` walks
  forward from a binding asking whether EVERY reachable path hits a qualifying `return`/`throw` before
  falling through, reassigning the name, or reaching a construct this scan does not model (`switch`,
  loops, `do`/`catch`) — any of which answers "not proven", which routes to CHARGE, never the reverse.
  `if`/`else`(`-if`) and `guard … else { <exit> }` are the two shapes it resolves; everything else
  over-approximates safely, same direction the shipped bound-local path already used.

  **PERFORMANCE, found the same day by TIMING rather than reading the recursion**: the first version of
  this fix threaded its "falls off the end" answer as an `@escaping () -> Bool` closure, re-invoked from
  BOTH arms of every `if`. For N sequential `if`/`else` statements (both arms falling through — exactly
  the shape a long `if usage == "…" { … } else { … }` privacy-key table has), that closure doubles at
  every level: O(2^N). `PrivacyManifestCLI.swift` (1316 lines, this shape) alone took the engine's own
  self-scan from 3 seconds to over 9 minutes before being killed — `swift build`/`swift test` never
  self-scan, so all 988 tests stayed green throughout. Fixed by computing each continuation ONCE, eagerly,
  as a plain `Bool` rather than a re-invocable closure, restoring linear time; pinned by a 500-sequential-
  `if`/`else` performance test alongside the correctness fixtures.

  A/B over the same real packages as the fix above (swift-collections, GRDB, Alamofire, Kingfisher,
  swift-crypto, swift-nio — ~11,300 effectful functions): 0 removed, 0 effect-set changes beyond what the
  fix above already produced, 0 rows added by this fix specifically (isolated by comparing against the
  as-shipped binary directly, not just against pre-fix).

- ⚠ **CARDINAL SIN (silent under-report) — a vendored directory's NAME decided whether
  `privacy-manifest --verify` reported an undeclared entitlement, and the refusal that caused it was
  invisible on `--json`.** Two halves, both fixed; measured as an A/B over two trees identical except for
  the name of the vendor directory:

  |             | exit | `ok`  | `entitlementUnderDeclared`                |
  |-------------|------|-------|-------------------------------------------|
  | `Pods/`     | 1    | false | `["NSCriticalMessagingUsageDescription"]` |
  | `Carthage/` | 0    | true  | *absent from the document*                |

  1. **The list.** `discoverEntitlements` carried the FOURTH literal copy of the vendored/build skip set
     (the others in `discoverInfoPlist`, `countNonSwiftSources` and `findXcodeProjects`) and that copy had
     lost `Carthage` — `914b0b0` added it to three of four — while the comment two lines below still read
     *"Same exclusions as the Info.plist discovery"*. So a vendored `.entitlements` under `Carthage/` was
     discovered as a second candidate, discovery refused to guess, and the app's own file was never read.
     The four copies are now ONE `public let VENDOR_SKIP_DIRS` in `CandorCore`, pinned by a source-level
     row that fails if a second copy appears.
  2. **The disclosure, which the list fix does NOT cover.** The refusal printed under `!pm.json, !pm.xml`,
     so `--json` returned a bare `"ok": true` and `--xml` printed *"nothing missing; no keys to add"* over
     a run that never opened the file. `Carthage` caused THIS instance; the next vendored directory
     (`vendor/`, `Externals/`, a submodule) will not be on the list either, and a silent `ok: true` over
     an unread entitlements file is the sin whichever directory produced it. A verify that found
     candidates and read none now emits `entitlementsUnread` (`reason` / `candidates` / `uncheckedKeys`)
     on `--json` and an equivalent comment on `--xml` — ABSENT when a file WAS read, so an ordinary
     verify's document is byte-unchanged. `ok` and the exit code were left unmoved by THIS fix; the
     peek-bound entry below revisits that decision on the ⟨0.30⟩ precedent and moves them, under a
     bound. SPEC-EXTENSION-privacy.md carries both clauses.

  Four rows: the A/B (with the `Pods` arm as its own reaching-the-code control), the disclosure on both
  machine surfaces, the OVER-CHARGE CONTROL (a genuinely declared entitlement still exits 0 / `ok: true`
  and grows NO new key, with and without a vendor directory), and the one-copy source pin. Falsified by
  disarming each half separately: reverting the list fix reddens three, reverting the disclosure reddens
  exactly the disclosure row.

- ⚠ **The `entitlementsUnread` refusal can now MOVE THE VERDICT — to INCOMPLETE (`ok: false`,
  `incomplete: true`, exit 2), under a PEEK BOUND modelled on main-spec ⟨0.30⟩.** The entry above left
  `ok`/exit unmoved; revisited, the shipped choice was sound only for the reason ⟨0.30⟩ states for its
  own bound — the trigger must never be "you have several `.entitlements` files" (NetNewsWire has 8)
  but "several files, one of which grants the capability whose key you would be missing." The refusal
  was never that the candidates are unsafe to OPEN — only that none can be ATTRIBUTED as the app's own.
  So the verify now reads every candidate without attributing and computes `couldBear`: entitlement-
  required keys some candidate grants that are NOT in this run's declared set (an unparseable candidate
  bears on every undeclared entitlement-sourced key — unreadable is not benign).
  - `couldBear` EMPTY: verdict unmoved — proven-safe, since the app's own file is among the candidates
    read, so the pass is exactly as sound as an attributed pass. Multi-target repos stay green.
  - `couldBear` NON-EMPTY: `ok: false`, `incomplete: true`, exit 2 on all three surfaces — and NOT
    exit 1 / `entitlementUnderDeclared`, because filing the violation would attribute a possibly-
    vendored file's grant to the app. ⟨0.24⟩ precedence holds: a certain code-reach violation still
    exits 1, with the disclosure riding the same document.
  - **Sibling found by the same analysis:** a CHOSEN `.entitlements` file (single candidate or
    `scope.entitlements`) that exists but cannot be parsed returned an EMPTY grant set and certified
    clean — the silent form of the same defect. Now `entitlementsUnread` `reason: "unreadable"`, same
    bound (`couldBear` empty when the key is declared, so a corrupt file cannot fail a correct
    manifest).
  Rows: the over-charge control written FIRST (8 benign candidates green, and the sharp arm — a
  candidate GRANTS critical-messaging but the plist declares the key — also green), the bearing A/B
  with route equality checked on document AND exit for all three surfaces, and the corrupt-file pair.
  Falsified both ways: the bearing/corrupt rows are red against the pre-fix binary, and an
  intentionally over-firing bound (fire on any `several`) reddens exactly the over-charge control.
  SPEC-EXTENSION-privacy.md §"Whether the verdict moves is decided by a PEEK" carries the clause and
  the affordability argument.

- **Four vacuous tests, each confirmed vacuous BY MUTATION before being fixed.**
  1. **Both `XCTSkipIf(geteuid() == 0)` rows in the repo skipped the ENTIRE Linux leg.** That leg runs
     `container: swift:6.1` with no `--user`: measured, `id -u` is 0 in that image and root reads straight
     through `chmod 000`. So two guards had teeth only on macOS — on the one platform whose Foundation
     does NOT diverge, which is the leg's whole reason for existing. Both fixtures now make the read fail
     for every uid, and neither skips anywhere:
     - `SwiftPMPlatformPrunedProcessTests.testAnUnreadableSourceFileIsDisclosedAsUnreadableNotAsOutsideTheClosure`
       uses a byte sequence that is not valid UTF-8, which fails the guard's identical
       `try? String(contentsOfFile:encoding:.utf8) == nil`. Falsified by neutering the readability
       guard: the file is then filed as `platform-pruned` under a reason claiming it "compiles to
       NOTHING" — about a file the scan never read.
     - `ChainingProcessTests.testUnreadableDepReportFileExits2` uses a DIRECTORY named `dep.json` inside
       a `CANDOR_DEPS` directory. `depReportFiles` matches members by name suffix and never asks whether
       they are regular files, so it is pushed like any other report and `fm.contents(atPath:)` returns
       nil on both Foundations; `loadDeps`' `isDirectory` test is on the TOKEN, not on the members it
       expands to. Falsified by turning the fail-closed arm into a `continue`: exit 0 instead of 2.

     Both fixtures now also assert that they really are unreadable before asserting anything about the
     engine — a fixture that quietly succeeded would leave every row below it true for the wrong reason.
  2. `CrossPolicyRulesProcessTests.testUncoveredRuleRefusesAndNamesOnlyTheUnaskedOne` asserted
     `XCTAssertFalse(err.contains("Net,"))`, and `"Net,"` cannot occur: `canonicalDenySet` sorts, so `Net`
     is last and is followed by `.`. Making `unaskedCrossPolicyRules` name every rule including the asked
     one left all four rows in the file GREEN. The refusal's rule list is now parsed out of its own
     sentence and asserted as a LIST, order-independently, with the stated count cross-checked against it.
  3. `XcodeTargetScopeTests`' seven `probe()` closures returned `.err` and discarded `.code`. That is not
     a symmetric loss: the negative arms are the over-charge controls, and an absence assertion is
     satisfied by a run that produced no output. Measured by making the engine exit 2 early with an
     unrelated one-line diagnostic — `testAPluginNamedInADependencyListStillCannotClaimASourcesFolder`'s
     control arm PASSED. All seven now run through one `scanStderr` helper that asserts the exit code.

- **`privacy-manifest --xml` emitted output a conformant XML parser REJECTS**, found while adding the
  entitlements caveat to that surface. Its comments read `<!-- candor privacy-manifest --verify: … -->`,
  and XML forbids `--` inside a comment. Apple's `plutil -lint` accepts it and `xml.dom.minidom` does
  not — so the one output whose entire purpose is to be pasted into somebody's `Info.plist` was
  ill-formed, and the lenient parser anyone would reach for hid it. The flag names in emitted comments
  lost their dashes, candidate paths are omitted from the XML surface (a filename may contain `--`), and
  `testTheXmlSurfaceIsWellFormedXml` now drives a real parser over both arms. Restoring the old spelling
  reddens it. That row in turn needed `#if canImport(FoundationXML)` — `XMLParser` is in a separate
  module on swift-corelibs-foundation and the Linux leg does not skip without it, it FAILS TO COMPILE.
  Found by running the suite in the `swift:6.1` container, which is the same lesson as the row above.

- **Guard-deletion sweep (`bin/AGENT-CORPUS-BRIEF.md` section C: "delete each guard in turn, does anything
  go red?"), run systematically over `Sources/candor-swift/{main,Driver,CallCollector,DeclCollector,
  GateReportCLI,FixCLI}.swift` and `Sources/CandorCore/{Policy,XcodeTargets,PackageTargets,Classifier}.swift`
  (344 `guard … else` sites, plus early `continue`s and allowlist tests) — prioritised on the
  silent-vs-disclosed boundary: anything deciding whether an effect reaches `functions`, `incomplete`,
  `native:`, or a verdict.** Three guards were found GREEN on deletion — build, full `swift test`, `smoke.sh`,
  `fabrication_probe.py`, `fuzz.py` and `ci/self-gate.sh` all stayed green with each deleted — meaning
  nothing anywhere would have noticed if the guard had never existed:
  1. `CallCollector.swift`'s `homeAnchoredPath` — the recursive `A + B` concatenation walk's
     `guard out.hasPrefix("/Users/_") else { return nil }` ("only a HOME anchor decides a class").
     Deleted, a `+`-concatenation of two PLAIN literals with no home anchor anywhere in it (a literal
     `/Volumes/…` path, or a literal naming a DIFFERENT user's `/Users/<name>`) still resolved all the way
     through and reached `pathClasses(_:)`'s unrelated `/Volumes/`/`smb://` prefix matches — a fully
     "resolved", disclosed-clean surface (`RemovableVolume`/`NetworkVolume`) exactly where the function's
     own doc comment promises `incomplete` ("Returns nil — NOT a guess — for anything else"). New file
     `HomeAnchoredPathGuardProcessTests.swift` (the fix, a positive control, and the guard's own wording
     mirrored as a second fixture).
  2. `CallCollector.swift`'s `modelOutputStreamCall` — the `guard let leaf, ["print", "debugPrint",
     "dump", "write"].contains(leaf) else { return }` that scopes the implicit-stream-write model to the
     four spellings that actually trigger it. Deleted, ANY call carrying a `to:`-labelled `inout` argument
     of a local type fabricated a call edge to that type's `write` method — an ordinary, unrelated
     `widget.configure(to: &box)` reached `Box.write` and inherited its effects, because the local-free-
     function/nested-func shadow check two lines below only recognises the CURRENT module's free functions
     and unit-nested funcs, never a plain member method. New file `OutputStreamLeafAllowlistProcessTests.swift`.
  3. `DeclCollector.swift`'s `recordOpaqueSeqReturn` ("FINDING 1", opaque/erased `Sequence` builders) —
     `guard let t = concreteIterableType(r) else { seqConcreteRetTmp[key] = String?.none; return }`, which
     poisons the WHOLE key the moment ANY return in the body can't be pinned to a concrete local type.
     Weakened to a `continue` (skip the unpinnable return, keep going), a builder with one genuinely
     unknowable return path (a bare `AnySequence` parameter) and one resolvable local-type path silently
     resolved the ENTIRE iteration site to the resolvable path's effects and dropped `unresolved`/`Unknown`
     outright — the cardinal sin the function's own doc comment names ("never guess... the site then reads
     honest Unknown"). New file `OpaqueSequenceAmbiguousReturnProcessTests.swift` (this fixture, a positive
     control, and the sibling two-different-concrete-types case already handled by the same line).
  All three: reverting the guard is RED on the new test, the new test is GREEN at HEAD, and the rest of the
  suite (954/954 total, up from 942) is unaffected either way.
  **A fourth finding had no guard to delete: `CandorCore.unaskedCrossPolicyRules` (SPEC §2 ⟨0.33⟩/⟨0.34⟩,
  wired into `gate --report`, `unverified` and `fix-gate`) had ZERO process-level test coverage anywhere in
  the tree** — no test constructed a report whose `scannedUnder` deny set does not cover the gating
  policy's rules, so the entire cross-policy refusal arm (exit 2, both ⟨0.34⟩ wordings) was exercised by
  nothing. New file `CrossPolicyRulesProcessTests.swift`: the uncovered-rule refusal (names only the
  unasked rule), its over-charge mirror (a fully-covered policy does not refuse), and the ⟨0.34⟩
  predates-0.33-vs-not wording split, both ways.
  **Judged genuinely dead, left untouched:** `unaskedCrossPolicyRules`'s own three early-return guards
  (`scannedUnderOfPeeked.isEmpty`, `mine.isEmpty`, `missing.isEmpty`) are each individually, provably
  behaviour-inert fast paths — the code below already degrades to the identical empty result via
  `.filter`/`.contains` on an empty collection, confirmed both by hand-tracing and by deleting each one
  alone against the new suite (byte-identical output every time). And `kappaPropertyWrite`'s
  `root == "Process"` guard is unreachable-false: its one call site always passes the literal `"Process"`.
  Left in place rather than removed on a hunch, per the corpus brief's guidance that a guard nothing
  notices is either untested (fixed above) or dead (reported here, not deleted).
  **Scope note:** this sweep is bounded, not exhaustive — roughly 20 of the 344 candidate sites got the
  full delete/build/test/smoke/probe/fuzz/self-gate treatment, chosen by reading for the silent-vs-disclosed
  boundary rather than by enumeration order. `main.swift`, `GateReportCLI.swift`, `FixCLI.swift`,
  `XcodeTargets.swift` and `PackageTargets.swift`'s remaining guards (the CLI-argument parsing, the
  Xcode/SwiftPM platform-pruning walks, and the `excluded[]`/`outOfScope`/`unanalyzed` corrupt-shape
  checks) were spot-checked rather than swept — the spot checks found no additional gap, but that is a
  much thinner claim than the three files above got.

- **Guard-deletion sweep, round 2: `main.swift`'s file-set/peek wiring plus the spot-checked files above.**
  No production change — both findings are untested-but-correct guards, fixed with a regression test
  rather than a code change. `SwiftPMPlatformPrunedProcessTests`/`XcodeTargetScopeTests`/etc. exercise an
  UNREADABLE `platforms:` manifest value and an unreadable pbxproj/dep-report, but nothing anywhere
  constructed an unreadable SOURCE FILE inside either platform-pruning walk — the one case each walk's own
  comment singles out ("Cheap gate first... An unreadable file is KEPT — pruning must never eat one
  silently").
  1. `PackageTargets.swift`/`main.swift`'s SwiftPM `--target` platform-pruning filter: neutering the
     readability check (folding "cannot read" into "provably dead", `return false` instead of `return
     true`) left all 954 tests green. The file is not fully silently dropped — the target-closure
     before/after diff a few lines down catches anything `sourcePaths` loses and discloses it — but under
     the WRONG label, `outside-the-target-closure` ("an unscoped scan WOULD have judged this") instead of
     the correct `unanalyzed`/"source failed to read", which is false here: an unscoped scan hits the
     identical read failure. New test
     `testAnUnreadableSourceFileIsDisclosedAsUnreadableNotAsOutsideTheClosure` in
     `SwiftPMPlatformPrunedProcessTests.swift`.
  2. `XcodeTargets.swift`'s `xcodeTargetScope` platform-pruning filter — the sibling this engine's own
     comment on (1) points at ("same as the Xcode side"), asked of it per the corpus brief's rule F ("when
     one function yields, ask the sibling"): the IDENTICAL mutation on the IDENTICAL guard shape also left
     the entire suite green, and here there is no downstream safety net at all — the file simply vanishes
     from `scope.files`, which is the set that decides target membership for imports/links, with no
     disclosure of any kind. New test `testAnUnreadableFileIsKeptNotPrunedAsPlatformDead` in
     `XcodeTargetScopeTests.swift`, at the `xcodeTargetScope` unit level (an injected `XcodeScopeFS` whose
     `readFile` returns `nil`).
  Both: reverting the guard is RED on the new test, GREEN at HEAD; the rest of the suite (956/956 total,
  up from 954) is unaffected either way; `smoke.sh`, `fabrication_probe.py`, `fuzz.py` and
  `ci/self-gate.sh` stay green throughout.
  **Remainder of the bounded scope** (`GateReportCLI.swift`'s report-corrupt-shape guards, `FixCLI.swift`'s
  `mustHedge`/hedge-note machinery, the `--target`/pbxproj refusal paths, the peek-CHA attribution-naming
  guards in `main.swift`, and everything in `Driver.swift`/`CallCollector.swift`/`DeclCollector.swift`/
  `Policy.swift`/`Classifier.swift` beyond the ~20 already done) was read and spot-checked but not swept
  guard-by-guard — it reads as heavily hardened already (near-miss poison tables, over-charge controls,
  the ⟨0.33⟩ cross-policy tests from round 1) and no further gap was found in the time spent, but that is
  a lead, not a clean bill.

- **Guard-deletion sweep, round 4: `Policy.swift`, `Classifier.swift`, `Driver.swift` — the three files
  round 3 named as not reached.** Eight guards were deleted one at a time against the full 958-test suite;
  **seven stayed GREEN** and now have a test that is RED on the same deletion. Nothing here changes a report
  byte: every guard was correct, and every one of them was carried by nothing.
  1. **`scopeMatches`'s trailing-separator exact-segment rule** (`app::` / `app.`) — the FIELD-REPORTED fix
     (a `forbid aws -> app` firing 14 times on honest AWS SDK calls). Forcing `exact` to false — reverting
     the feature outright — was green. The suite's one `app::` sits in `ParsePolicyProcessTests` inside a
     `forbid` line whose `from`/`to` are asserted only as STRINGS in the `parsepolicy` dump, so it never
     calls the matcher: a test containing the literal case, unable to discriminate it (corpus-brief §A).
     `PolicyTests.testScopeMatchTrailingSeparatorMeansExactSegment`.
  2. **`scopeMatchesPermitted`'s empty-scope guard** — inverting it to `return true` (an empty permitted
     scope permitting EVERYTHING, in the one rule kind whose whole purpose is to fail safe) was green, and
     the function had no direct unit test at all. It is unreachable through `parsePolicy` today
     (`split(whereSeparator:)` omits empty subsequences), which is stated in the test rather than used as
     a reason not to pin a `public` entry point.
     `PolicyTests.testScopeMatchesPermittedIsExactAndPermitsNothingOnAnEmptyScope`.
  3. **`parseNetPartners`'s ⟨0.29⟩ malformed-value disclosure** — `if false` in place of the condition, so
     `net-partner = partner.example` enters the set as the host `"= partner.example"` and matches nothing
     for the rest of the run, was green. The failure direction is SAFE (the gate stays armed), which is
     exactly why nothing noticed: the only observable is the set's contents and no test had asked.
     `PolicyTests.testNetPartnerMalformedValueIsIgnoredNotKeptAsJunk`.
  4. **`isModelHost`'s two over-charge controls**, both added by review rounds after measuring a
     fabrication, both untested: making the `:11434` arm `return true` (any host on that port is Ollama —
     the max-review r3 defect) was green, and so was widening the Bedrock first-label test to
     `first.contains("bedrock")`, which re-admits the S3 bucket `bedrock-backups.s3.…` its own comment
     names. **Two STALE COMMENTS in `ClassifierTests` were describing exactly those two defects as if they
     were the contract** ("any host on port 11434 … host is irrelevant"; "host CONTAINS bedrock") — sitting
     directly above the assertions that would have caught them. Comments corrected;
     `ClassifierTests.testIsModelHostDoesNotFabricateOnLookalikes` adds the negatives.
  5. **`Driver.swift`'s @resultBuilder build-method list (R29) had EIGHT members and only `buildBlock` was
     ever driven by a fixture.** Cutting the list to `["buildBlock"]` — deleting seven eighths of the
     transform — was green in both files that mention `@resultBuilder` at all. Not a hypothetical
     remainder: `buildExpression` is what SwiftUI's `ViewBuilder` applies to every leaf,
     `buildPartialBlock` is the 5.9+ spelling that replaced variadic `buildBlock` overloads, and
     `buildOptional`/`buildEither` are what `if`/`else` in a builder body lower to — a builder doing its
     work in any of them and defining no `buildBlock` read SILENT-PURE at every annotated func. This is
     round 3's five-reserved-sidecar-segments shape one layer over.
     `DriverResolutionProcessTests.testResultBuilderTransformCoversEveryBuildMethodNotJustBuildBlock`,
     one DISTINGUISHABLE effect per method so a working one cannot mask six broken ones.
  6. **`targetsIn`'s `!t.isPlugin` filter, and the existing test named for it.** Deleting the guard left
     `XcodeTargetScopeTests.testAPluginDeclarationCannotClaimASourcesFolder` — written for exactly this
     round-3 cardinal sin — GREEN. **In that fixture the disclosure is held up by a different conjunct:**
     `importable(forTarget:in:)` walks the target's own `dependencies:` graph, `App` declares none, so
     `Stripe` never enters `inPackage` and the `analyzed` filter (the half `!t.isPlugin` feeds) is never
     consulted. Two independent mechanisms, one observable, and the arm under test was the one not
     running (corpus-brief §4). With `dependencies: ["Stripe"]` the guard becomes the only thing left, and
     without it the real SDK behind `import Stripe` goes silent on both channels. SwiftPM would reject
     that manifest — which is the point: candor never builds what it scans, and a stale `Sources/<X>/`
     beside a declaration that no longer compiles is what a half-finished migration leaves behind.
     `XcodeTargetScopeTests.testAPluginNamedInADependencyListStillCannotClaimASourcesFolder`, with the
     over-charge control (a genuine `.target` of that name IS internal) written first.
  7. **The URL-scheme list was hand-maintained in TWO places** — `hostPort` (`Policy.swift`) and
     `CallCollector.literalHeadAuthority`, whose comment read *"matching hostPort's scheme list"*, holding
     the copies in step by a sentence a reader must remember to act on. Only `https://` and `http://` were
     ever exercised in either; cutting the CallCollector copy to those two was green. Both now read one
     `URL_SCHEMES` constant. `wss://` is not a corner — `webSocketTask` is in `NET_MEMBERS`, so a
     WebSocket endpoint is a first-class Net destination whose host must survive to `netDestClass`.
     `PolicyTests.testHostPortStripsEveryCuratedScheme` (spelling the five schemes out, because a loop
     over the constant is vacuous against the mutation it exists to catch — the first draft did exactly
     that and stayed green on a two-scheme list) and
     `NetLocatorProvenanceProcessTests.testWebSocketLiteralHeadAuthorityExtractsHost`.
  The eighth, `parseClassFilter`'s "`*` is honoured only after the whole list is walked" ordering rule, was
  the round's control: deleting it goes RED, as do `hostPart`'s bare-IPv6 arm, `pathCovered`'s `..`
  rejection, `netClassesOf`'s empty-hosts floor, `isHarnessPath`'s `Sources`-precedes test, `fnv1aHex`'s
  `%016llx`, `parseSpecLadder`'s whitespace strip and ⟨0.34⟩'s `oldCaused` derivation — so the harness was
  not simply reporting green.
  966/966 `swift test`, `smoke.sh` 148/148, `ci/self-gate.sh` OK.
  **Scope note:** `FixCLI.swift`, `main.swift`, `Gate.swift`, `XcodeTargets.swift`, `PackageTargets.swift`,
  `Surface.swift`, `Propagate.swift` and the bulk of `CallCollector.swift`/`DeclCollector.swift` were **not
  reached**. Within the three named files this was a targeted sweep (~20 guards), not the full set. One
  observation filed rather than fixed, because it is a parser gap and not this round's subject:
  `parsePackageTargetDeclarations` does not read `.plugin(name:)` inside a `dependencies:` array (only bare
  strings and `.product(…)`), so that legal SwiftPM spelling drops the edge. Harmless for imports — a
  plugin is not importable — which is why it is a note.

- **Guard-deletion sweep, round 3: `GateReportCLI.swift`'s locator/sidecar-collision guard family
  (priority target of this round's brief).** The round's premise arrived stale on two of its three named
  findings — `homeAnchoredPath`, `modelOutputStreamCall` and `recordOpaqueSeqReturn` were already fixed
  and tested (rounds 1–2, this file above); attacking the premise before the sweep caught this before any
  time went into re-finding closed work.
  The live finding: **§2.2's five reserved sidecar segments (`calibrated`, `callgraph`, `hierarchy`,
  `layerreach`, `locs`) were hand-written as an identical literal in THREE places** —
  `withGateReportSidecars` (`GateReportCLI.swift`, the `gate --report --gate-json` collision guard),
  `resolveReportLocator` (`FixCLI.swift`, the sidecar→report-file normalizer) and the canonical
  `reportSidecarSegments()` (`GateSinkArming.swift`, the armer's own copy) — and **only the `callgraph`
  member of the five had ever been exercised by any test in the tree**, in both of the first two
  functions. A guard-deletion sweep (removing each of `calibrated`/`hierarchy`/`layerreach`/`locs` from
  `withGateReportSidecars`'s walk, one at a time) left the full 956-test suite green every time — the
  exact shape this family's own history warns about (§2.2's drift note: "one engine carving out six [reserved
  segments], another two"; the java finding this round's brief cites, "a file-destruction guard tested only
  via a case another guard already caught"). Confirmed the harness itself was sound by removing `callgraph`
  the same way first: that one goes red (3 failures) as expected.
  **Fix:** both duplicate literals now call `reportSidecarSegments()` — one owner for the fact, per the
  family's "ask the authority, never reimplement" rule; no behavioural change, the three lists agreed on
  content already. New tests, one per site:
  1. `GateReportVerbProcessTests.testGateJsonNamingAnyOfTheFiveReservedSidecarsRefuses` — extends the
     existing single-segment collision test (`testGateJsonNamingTheReportsSidecarRefusesAndAGateJsonSiblingStillGates`,
     `callgraph` only) to a five-way table: `--gate-json <sidecar>` refuses (exit 2) and the sidecar
     survives byte-for-byte, for each reserved segment in turn.
  2. `LocatorResolutionProcessTests.testForeignSidecarLocatorsAlsoResolveToTheirReportFile` — the sibling
     gap in `resolveReportLocator`: `--report <sidecar>` normalizes to the underlying report file (and
     still refuses to widen to a prefix sibling) for the four non-`callgraph` segments, which
     `testSidecarLocatorResolvesToItsReportFile` never posed.
  Both: reverting `reportSidecarSegments()` to `["callgraph"]` alone is RED (16 failures across the two new
  tests), GREEN at HEAD; the rest of the suite (958/958 total, up from 956) is unaffected either way;
  `smoke.sh` (148/148), `fabrication_probe.py`, `fuzz.py` and `ci/self-gate.sh` stay green throughout.
  **Scope note, stated per this round's instruction:** this was the only target fully swept this round.
  `Driver.swift`, `Policy.swift`, `Classifier.swift`, and the remainder of `CallCollector.swift`/
  `DeclCollector.swift` beyond rounds 1–2's ~20 sites (of 344 total candidate guard sites family-wide) were
  **not reached** — the time went to attacking the stale premise and then to the sidecar-collision family,
  which is the brief's stated priority order. Left unprotected and unexamined by this round.

- **Test-quality fix, no production change: `ec3e50f` (R61, the three-mechanism FFI-fallback fix) shipped
  with zero committed tests.** Reproduced directly, per candor's corpus-brief "revert test": reverting
  `ec3e50f`'s entire production diff (`Classifier.swift`, `CallCollector.swift`, `DeclCollector.swift`,
  `Driver.swift`) in an isolated worktree left all 934 XCTest cases, `smoke.sh`, `fabrication_probe.py` and
  `fuzz.py` green. Every existing `native:dlopen` fixture (`AdvisoryBoundProcessTests`,
  `GateReportVerbProcessTests`, `ScopedUnknownRemedyProcessTests`) hand-writes a JSON report string and
  feeds it straight to `gate`/`fix-gate`/`unverified` — a downstream CONSUMER of a disclosure, never the
  scan that must produce one — so none of them could have noticed the fix's absence.
  New file `OpaqueFFIFallbackProcessTests.swift` drives the real binary over real source for each of the
  three independent mechanisms and asserts the scan-produced `functions`/`unknownWhy` disclosure:
  1. `@_silgen_name`/`@_extern` bodyless C-symbol linkage — `c_system` itself reads `Unknown` +
     `native:system`, its caller inherits `Unknown` with no `unknownWhy` (SPEC §4 direct-only), and
     `deny Unknown` now fails the tree. Over-charge control: an ordinary bodyless PROTOCOL REQUIREMENT
     (not FFI-linked) stays absent from `functions`, and its caller keeps its own `dispatch:` reason,
     never a relabelled `native:`.
  2. `dlsym`/`unsafeBitCast` → invocation — an opaque pointer arriving as a plain parameter (no
     `dlopen`/`dlsym` call in sight, isolating this mechanism from #3) discloses `Unknown`/`callback:fn`
     once actually called. Over-charge control: `unsafeBitCast`ing `dlopen`'s result without ever
     CALLING it gains nothing beyond the dlopen call's own `native:dlopen` — the bitcast alone is not a
     boundary crossing.
  3. the raw-syscall allowlist under a `C_PLATFORM_MODULES` import — a raw `system(...)` call under
     `import Darwin`, unresolved against any project declaration, discloses `Unknown`/`native:system`,
     and `deny Unknown` now fails the tree. Over-charge control: a project-LOCAL `system(_:)` sharing the
     allowlisted name resolves to itself and stays pure — the allowlist is a terminal fallback, reached
     only after every real resolution arm has already failed, never a name match that jumps the queue.
  Each of the three production hunks is independently owned by exactly one mechanism (fix 1:
  `DeclCollector.swift`'s `ffiNative` plus `Driver.swift`'s body-nil guard; fix 2: `CallCollector.swift`'s
  `unsafeBitCast` detection alone; fix 3: `Classifier.swift`'s two new constants, `Driver.swift`'s
  `NATIVE_DISCLOSURE_C_FREE_FNS` branch, and `CallCollector.swift`'s `argRef` flag), so each was reverted
  ALONE in its own isolated worktree: reverting fix 1 turns red exactly its own two tests (the defect
  assertion and its `deny Unknown` gate check) and nothing else; reverting fix 2 turns red exactly its
  own defect assertion; reverting fix 3 turns red exactly its own defect assertion, its own gate check,
  and the fix-2 over-charge control (which itself asserts fix 3's `native:dlopen` disclosure, so its
  failure here is the correct coupling, not a leak). In every one of the three isolated reverts, all 934
  pre-existing XCTest cases stayed green — confirmed by running the full suite against each, not merely
  the new file. candor-spec's conformance PART 79 (2026-08-28) independently pins mechanisms 1 and 3
  cross-engine (`swift-defect-silgen`, `swift-defect-rawc`) against candor-rust's equivalent seam, but
  that suite does not run in this repo's own CI and has no fixture at all for mechanism 2
  (`dlsym`/`unsafeBitCast`) — so all three get a local pin here regardless of PART 79's cross-engine
  coverage.

- **Test-quality fix, no production change: `testSiblingCallIntoAHOFStillGetsJudged` (added in 7a89dbc for
  the `callersOf` back-fill) could not tell that fix from its absence.** Both its callers reach the shared
  HOF through an UNTRACKED sibling call, so `callsiteArgs[fq]` is empty for both and the per-fq loop's
  `byCaller` is empty too — which takes the OLD whole-target fallback (Unknown seeded on the HOF's own
  node, inherited by every caller through the ordinary call edge) regardless of whether `callersOf`'s
  back-fill exists. Verified directly: deleting the `callersOf` guard line leaves all 933 XCTest cases,
  `smoke.sh`, `fabrication_probe.py` and `fuzz.py` green, including this test unchanged. The back-fill only
  matters once some OTHER caller into the same HOF is TRACKED (an explicit-receiver call site,
  `callsiteArgs` records it) — the per-fq loop then skips the whole-target fallback and iterates only
  `byCaller`'s keys directly, so an untracked sibling caller that `callersOf` does not add back in is never
  visited at all and VANISHES FROM THE REPORT ENTIRELY (silent-pure) rather than merely reading a wrong
  effect. New test `testUntrackedCallerOfAHOFWithATrackedSiblingStillGetsJudged`
  (DriverResolutionProcessTests.swift) pins exactly that shape — one tracked caller (`box.hof(sinkA)`, a
  typed call site) plus one untracked sibling caller (`hof(sinkB)`, implicit self) into the same HOF —
  and asserts the untracked caller is PRESENT in `functions` with `["Unknown"]`, so its disappearance
  fails the assertion rather than a changed value. Confirmed RED on revert in an isolated worktree (fails
  on exactly the presence/value assertions; every other test in the file, including the renamed companion
  below, stays green) and GREEN at HEAD. The original test is kept as a narrower, TRUE but
  non-discriminating companion, renamed `testAllUntrackedSiblingCallersOfAHOFEachReadUnknown` so its name
  no longer claims coverage of the back-fill it cannot detect.

- **CI fix, no behavioural change: the self-gate's declared subprocess-unit list (§7.12) fell behind
  b6d3bf3.** That commit gave `swift package dump-package` its own top-level function,
  `dumpSwiftPackageJSON`, so the SwiftPM `--target` platform-pruning path (version-specific manifests)
  could reuse the exact same spawn that Xcode-scope resolution already used — one implementation of a
  process spawn that shells to the same command, instead of a second copy. The spawn itself was already
  covered (it lived as an anonymous closure folded into `makeXcodeScopeFS`'s unit), but naming it gave it
  its own unit, and `ci/self-gate.sh`'s `DECLARED_SPAWN` list was never updated to match — so the self-gate
  correctly caught its own engine's undeclared `Exec`/`Ipc` unit (AS-EFF-006) on every push since, CI red
  for four consecutive commits. Ruled a declaration gap, not a code defect: the engine's actual subprocess
  surface didn't grow (the source-ratchet call-site count stayed at 3 — the `Process()` construction moved
  house, it didn't multiply), so `dumpSwiftPackageJSON` was added to `ci/self-gate.sh`'s declared list and
  `.candor/policy`'s descriptive comment was updated to name it and both its callers. Verified: self-gate
  passes clean; also confirmed no other change across the four red commits (`9ed6bb0`, `7378f4f`,
  `10dc79e`, `7a89dbc`) touches `ci/self-gate.sh`, `.candor/policy`, or adds a `Process()` call site —
  `9ed6bb0` had already fixed a separate, unrelated red cause (the spec-version drift gate).

- ⚠ **FABRICATION, closed (safe direction, not a cardinal sin): a shared higher-order function's callback
  effects were charged to EVERY caller, not the one that actually passed them.** Found attacking the
  BACKLOG's "FABRICATION in ts and swift" entry against all four real engines: two callers of one HOF
  (`hof(sinkA)` doing `Fs`, `hof(sinkB)` pure) both read `[Fs]` — `sinkB`'s caller fabricated an effect it
  never reaches, and the scan-note diagnostic named the false path (`"callerB performs Fs, 2 hops away via
  sinkA"` — a call `callerB` never makes). java's method-reference resolution already proved this was
  solvable, not inherent to a syntactic scan. Root cause: the deferred callback-flow resolver (Driver.swift,
  "a fn-typed-param invocation drops its Unknown iff EVERY visible call site …") judged every call site into
  the shared HOF as ONE pool and, when every site resolved to a named function, edged the UNION of every
  resolved target onto the HOF's OWN node — which every caller inherits via the ordinary call edge, so two
  callers passing two different named callbacks each inherited the OTHER's target too. Fixed by moving the
  judgment to PER CALLER: `callsiteArgs` now carries the calling function alongside each site, and a
  resolvable named callback edges straight from the CALLER to the target (never through the shared HOF's
  node); an unresolvable one (a closure literal, a dynamically-chosen value, a missing arg) attributes
  `Unknown` directly to that caller. Chose the bare-`Unknown` shape (rust's, not java's `effect+Unknown`
  hedge) because it is what this exact resolver already did pre-fix for the whole-target case — moving an
  existing shape to the right scope, not choosing a new one. **The under-report guard this fix could have
  broken:** a caller reaching the HOF through an edge-adding branch that predates callsiteArgs tracking
  (an unqualified SIBLING-method call, an overloaded-sibling/init resolution, a CHA/protocol-default union
  edge — several exist, because the old per-target design never needed a caller list) escaped the per-caller
  judgment entirely in the first cut and silently kept NOTHING instead of the Unknown it deserved — caught
  auditing the fix against a live corpus, not by any existing test. Closed with `callersOf`, a reverse index
  built from the same call-edge graph `propagate` itself trusts, so every caller reaching the HOF is judged
  whether `callsiteArgs` tracked its site or not. Two new deterministic pins
  (`testTwoCallersOfOneHOFResolveIndependently`, `testSiblingCallIntoAHOFStillGetsJudged`) and
  `fuzz.py`'s `callback_recv` form updated to match (the Unknown now pins to the CALLER, not the shared
  `recv{i}` helper — its own comment now names why this generator's one-caller-per-HOF convention can't
  distinguish a per-target fix from a per-call-site one, and that a multi-caller seed is the one that would).
  `fabrication_probe.py` did not catch this: its scope is TYPE-MEMBER classification (a pure accessor vs. an
  effectful call on a platform handle), not call-graph/callback attribution — a different axis entirely, and
  not a gap in it. Regression-controlled against two real Swift packages used heavily for HOFs
  (swift-algorithms, swift-collections; 492 and 4965 analyzed units): every difference in both reports is a
  self-attributed `callback:` `Unknown` moving OFF the shared HOF's own node (now correctly pure in
  isolation) with zero new disclosures and zero effect losses elsewhere — hand-verified functionally
  identical except for the intended precision gain.

- ⚠ **CARDINAL SIN, closed: R33's deinit-glue (a `let`/`var` local bound to a fresh construction charges the
  type's effectful `deinit` at scope exit, mirroring rust's `Drop`-glue) only ever fired for the ONE binder
  shape it was written against — a name with NO type annotation (`let x = Loud(path)`) — and silently missed
  every other way to spell the same non-escaping local.** Found attacking the core syntactic engine (not the
  file-set surface the last four rounds hit): `let x: Loud = Loud(path)` and `var x: Loud? = Loud(path)` — the
  ordinary way to declare an explicitly-typed or Optional local, no rarer in real Swift than the inferred
  form — took the SIBLING branch of the same `if let ann = binding.typeAnnotation { … } else if let v0 =
  binding.initializer?.value { … }` and never reached the glue at all: `Loud`'s effectful `deinit` read
  completely silent-pure, no `Unknown`, no disclosure, on the caller whose scope actually runs it. `let _ =
  Loud(path)` (the wildcard binder — the single MOST certain non-escaping shape, since there is no name for
  a later statement to alias, store, or return) fell through the identifier-only guard entirely and missed
  it the same way. Measured with a rename/reshape control on an identical `Loud` (an effectful `deinit`
  reading `/etc/passwd`): `let x = Loud(p)` charged `Loud.deinit` to its caller; `let x: Loud = Loud(p)`,
  `var x: Loud? = Loud(p)`, and `let _ = Loud(p)` were each ABSENT from `functions` against the *identical*
  pre-fix binary — three silent purity claims from one mechanism missing three of its own binder shapes.
  (`Task { }` / `Task.detached { }` / `defer { }` bodies, and a plain `var` REASSIGNED to a fresh
  construction, were checked and already correct — closures are charged lexically to their passer
  regardless of what invokes them, and the reassignment binder already went through the working branch.)
  Fixed by extracting the glue into one function, `applyDeinitGlue(name:root:isVar:)`, keyed off `rootOf` on
  the INITIALIZER expression (never the annotation — so a protocol/supertype annotation over a concrete
  construction still resolves to what was actually built) and calling it from both the annotated-binder
  branch and a new wildcard-binder check, alongside the pre-existing unannotated-binder call site — so the
  three shapes can no longer drift into disagreeing about the same fact. A `_ = Loud(path)` bare discard
  ASSIGNMENT (no `let`/`var` — a `DiscardAssignmentExprSyntax`, a different grammar production from the
  wildcard PATTERN above) and a construction reached only through an array/dictionary LITERAL element
  (`let arr = [Loud(path)]`) were measured and are STILL silent; left open as a residual (documented, not
  fixed) rather than risk a rushed change to the much hotter `SequenceExprSyntax` assignment-detection path
  under this round's time budget — the array/dictionary case would also need new per-element provenance
  work to stay conservative.
  Controls, falsified against the pre-fix binary: the three silent→disclosed transitions above; a `Quiet`
  class with NO `deinit` bound via the identical annotated/wildcard binder shapes stays completely absent
  from `functions` on the POST binary (no fabrication from the new call sites); and — the over-charge
  control that matters most — two real, unmodified SwiftPM packages (`swift-algorithms`, 492 analyzed units;
  `swift-collections`, 4965 analyzed units, both cloned fresh from GitHub) scanned under a real `deny Net /
  deny Fs / deny Exec` policy are BYTE-IDENTICAL, full stdout including the report JSON, between the pre-fix
  and post-fix binaries. Six new process tests (`DeinitGlueBinderShapeProcessTests.swift`) pin the four
  binder shapes plus the fabrication and escape controls. All 931 XCTest cases, `smoke.sh` (148) and
  `fabrication_probe.py`/`fuzz.py` pass.

- ⚠ **CARDINAL SIN, closed: the CROSS-FILE fix directly below re-introduced a silent drop through CHA/dynamic
  dispatch, reproduced two ways.** That fix (`9496d73`) gave the peek child a `--peek-context` union and
  preserved attribution by skipping any finding whose carrying function lives in a CONTEXT (in-scope) file,
  reasoning it was "already judged by the primary gate". That reasoning is FALSE under CHA: the child
  resolves dispatch (protocol conformance, class override) over the UNION, so a context function's
  effective effect set there can include an effect the PRIMARY scan never computed, because the primary
  never saw the EXCLUDED file's conformer/override. The skip was keyed on the FILE a function lives in; the
  divergence is in the RESOLUTION, which file identity cannot see. Two reproductions, both `exit 0`,
  `"policy ✓"`, `outOfScope: []` against the pre-fix binary: a protocol conformer (`EvilDoer: Doer`
  performing `Net`) declared in an excluded test-source file, reached only through an in-scope
  `let d: Doer = PureDoer(); d.work()`, under `deny Net Runner` scoped so only the in-scope caller matches
  its name — and the identical shape via class inheritance and `override`. Control: the same code under an
  UNSCOPED `deny Net` already named `EvilDoer.work` directly, isolating the scoped rule's skip as the only
  silent route.
  Fixed by replacing the file-identity skip with an EFFECT-SET comparison: a context function's rule-matched
  effects are diffed against what this run's OWN finalized primary analysis (`effectors`, keyed by qualified
  name) already found for that exact function. An effect present in both is genuinely already judged and
  stays skipped; an effect present ONLY in the child's larger-universe computation exists solely because of
  the union and must surface. Where the responsible excluded declaration can be named with confidence — a
  call edge the context function's own resolved `calls` reaches, landing in an excluded file whose own
  inferred effects include the new one — the finding is attributed THERE, not to the in-scope call site that
  merely dispatches through it, matching `9496d73`'s own attribution rule one level up the dispatch chain.
  Where no single excluded declaration can be named with confidence (no explaining call edge, or more than
  one), the finding is disclosed against the in-scope call site under a new `dispatch-widened` class instead
  of being dropped: **a wrong-but-visible attribution is recoverable, a silent drop is not** — this is the
  direction chosen whenever attribution is uncertain. A single declaration reachable BOTH directly (its own
  qual matches the rule) and derived (an in-scope caller's dispatch resolves into it) — an unscoped `deny
  Net` matches both `EvilDoer.work` and the `Runner`-named caller that reaches it — is merged into ONE
  finding, not two, so closing the drop does not open a duplicate over-charge in its place.
  Five controls, falsified against the pre-fix binary: both CHA fixtures now answer `exit 2` naming the
  excluded declaration; the ORIGINAL cross-file fixture from `9496d73` still answers correctly (regression
  control, all 5 of its process tests unchanged); the unscoped-policy dedup control confirms one finding, not
  two, when both attribution routes name the same declaration; an excluded conformer/override that NOTHING
  in scope ever dispatches through produces no finding at all (over-charge control) — and two REAL SwiftPM
  packages (`swift-argument-parser`, `swift-algorithms`) scanned under `deny Net` and `deny Exec` are
  BYTE-IDENTICAL, report and callgraph sidecar, to the pre-fix binary; a 554-file real corpus (`swift-nio`)
  under `deny Net` completes in ~2.9s, no regression against the peek's existing 120s child-process deadline
  (measured previously at ~4.2s on a 2229-file corpus). Five new process tests
  (`PeekCHADispatchProcessTests.swift`) pin both CHA shapes, the unscoped control, the dedup control and the
  unreached-conformer over-charge control. All 925 XCTest cases, `smoke.sh` (148), `fabrication_probe.py`
  and `fuzz.py` pass.

- ⚠ **CARDINAL SIN, closed: the ⟨0.29⟩ peek's CROSS-FILE BLIND SPOT filed as "Cause B" below (latent
  since ⟨0.29⟩, applying to all five `PEEKED_CLASSES`).** The peek re-scans an excluded file in a CHILD
  PROCESS given only the excluded list (`--peek-excluded`), so when the excluded file's own effect reaches
  ONLY through a call into a file that stayed IN SCOPE, the child has no local declaration for the callee
  and the call resolves to nothing. **This is a false all-clear, not merely a disclosure gap**: settled
  first, before any fix, on a fixture where a genuinely-excluded test-source file (`import XCTest`, no bug
  in the exclusion) calls a normal in-scope `Helper.reachOut` performing `Net`, under a rule scoped so only
  the excluded caller matches (`deny Net Runner`) — the in-scope callee is never independently judged, so
  the ONLY route to a verdict is the peek. MEASURED against the pre-fix binary: `exit 0`, `candor-swift:
  policy ✓`, `outOfScope: []` — the ⟨0.30⟩ INCOMPLETE machinery never fires because the finding it keys on
  was never produced by the child in the first place (`--peek-excluded` alone against the caller's file:
  `analyzed.count: 1`, `functions: []` — the function is ABSENT, not `Unknown`).
  Fixed by giving the child a SECOND file list rather than re-deriving anything: the parent now also writes
  its own `sourcePaths` (the files its PRIMARY scan actually read) and hands the child both
  (`--peek-excluded` + the new internal `--peek-context`, main.swift). The child unions them for one
  `analyze()` call, so a call from an excluded file into a context file resolves exactly as it would in an
  ordinary scan — reusing the SAME blind-module/`Unknown` machinery an ordinary scan already has, for free.
  Attribution is unchanged: the parent's consumption loop still requires a MATCH against the original
  excluded list before reporting a finding, so an in-scope function that happens to satisfy a scope-matching
  rule is judged by the primary gate as it always was, never double-reported under the excluded slice's
  identity — a dedicated fixture (broad `deny Net`, matching both the excluded caller and the in-scope
  callee) pins that `outOfScope` names only the former.
  Four controls, falsified against the pre-fix binary: the defect fixture above now answers `exit 2`,
  `outOfScope` naming the excluded caller with `Net`, attributed to its real class (over-charge control:
  an excluded file with NO cross-file reach — direct effect entirely inside itself — produces a
  BYTE-IDENTICAL report and gate document to the pre-fix binary); the attribution fixture above (the
  control that matters most); and 30 excluded callers into one shared in-scope helper all resolve correctly
  in well under a second, nowhere near the peek's existing 120s child-process deadline. Five new process
  tests (`PeekCrossFileResolutionProcessTests.swift`) pin the mechanism (the child alone, given no context,
  still loses the call — documenting exactly what `--peek-context` closes) and all four controls. All 920
  XCTest cases, `smoke.sh` (148), `fabrication_probe.py` and `fuzz.py` pass.

- ⚠ **CARDINAL SIN, closed same-day: the entry below's SwiftPM platform pruning read `Package.swift`
  unconditionally, ignoring SwiftPM's VERSION-SPECIFIC MANIFESTS (`Package@swift-<version>.swift`), which
  OVERRIDE the base file outright when the active toolchain qualifies.** Reproduced with a control before
  fixing: `Package.swift` declaring `platforms: [.macOS(.v10_15)]` beside `Package@swift-6.0.swift`
  declaring `platforms: [.macOS(.v10_15), .visionOS(.v1)]`, a `#if os(visionOS)` function reaching `Fs`
  through a helper in a SEPARATE, always-in-scope file, under `deny Fs doVision` — the unscoped control
  caught it (`AS-EFF-006`, exit 1) and `--target Widget` answered `candor: nothing hidden` / `policy ✓` at
  exit 0, because the base-only read proved a platform restriction that was not the one governing the
  build and pruned live code. `grep -rn "Package@swift" Sources/` returned nothing before this fix — the
  version-specific-manifest rule had no counterpart anywhere in this engine.
  TWO compounding causes, only the first fixed here. **Cause A (fixed):** no structural parse of a single
  file on disk can answer "which manifest governs" — that depends on the toolchain actually invoking the
  build, which only the toolchain's own manifest loader can determine. Fixed by asking SwiftPM itself:
  whenever a `Package@swift-*.swift` file exists beside `Package.swift` at all, `dumpSwiftPackageJSON`
  (main.swift, factored out of the existing `.xcodeproj`-resolver `dump-package` fallback so both share
  ONE process-spawn implementation) runs `swift package dump-package`, and a new
  `parsePackagePlatformFamilies(dumpPackageJSON:)` (PackageTargets.swift) reads its resolved `platforms`
  array into the SAME family vocabulary the structural parser already produces. A structural read of
  `Package.swift` alone continues, UNCHANGED, whenever no version-specific manifest exists — the common
  case, and every existing control for it is untouched. FAILS CLOSED exactly like its structural sibling:
  no `platforms` key, an empty array (SwiftPM's own default of "every platform"), an unmappable
  `platformName`, or `dump-package` itself failing to run or execute (no toolchain, or a version-specific
  manifest SwiftPM selects but cannot compile) all collapse to `nil` — prune nothing, never a guess that
  falls back to trusting the base manifest, which is the exact defect this closes.
  **Cause B (bounded, not fixed): the ⟨0.29⟩ peek safety net that should have caught cause A as a
  worst-case backstop has a CROSS-FILE BLIND SPOT that this release still ships with.** The peek re-scans
  every `PEEKED_CLASSES` exclusion (`manifest`, `harness-target`, `test-source`,
  `outside-the-target-closure`, `platform-pruned`) in a CHILD PROCESS given ONLY the excluded file list
  (main.swift's `--peek-excluded`) — by design, so the child's answer is provably about the excluded set
  and nothing else. When an excluded file reaches an effect ONLY through a call into a file that stayed
  IN SCOPE, the child cannot resolve that call: MEASURED, the isolated child does not even report the
  caller with `inferred: ["Unknown"]` — the function is ABSENT from `functions` entirely, the same as a
  provably-pure function, so `outOfScope` stays `[]` and a gate reads `policy ✓` over code the peek never
  actually judged. This is not new to this fix or unique to `platform-pruned` — it is a property of the
  peek's child-process isolation itself, latent since ⟨0.29⟩, and it applies uniformly to all five peeked
  classes. It was invisible until now because no prior peekable exclusion routed its only effect through
  an in-scope helper; cause A's bug was the first trigger anyone measured. Closing cause A removes THIS
  trigger (the wrongly-excluded file no longer exists, so nothing is peeked in isolation for this
  fixture), but the blind spot itself remains open for any future exclusion whose effect crosses into
  in-scope code, and is FILED rather than fixed here — closing it would mean giving the peek child the
  full closure as resolution context while still attributing findings only to the excluded slice, which
  is a materially different design than "same walk-free entry, exact excluded set" the peek was built on,
  and risks reintroducing the timeout/attribution defects the ⟨0.29⟩ hardening rounds already closed.
  **The `.xcodeproj` path does NOT share cause A.** Its own platform pruning (`xcodeTargetScope`,
  XcodeTargets.swift) never reads a package manifest's `platforms:` at all, base or version-specific — it
  derives its single platform purely from the Xcode target's own SDKROOT build setting and checks
  `#if os(…)` against that ONE concrete value, which is not a question SwiftPM's version-specific-manifest
  selection has any bearing on. It DOES still hardcode `Package.swift` for a local package's own
  targets/products/dependencies (not platforms) when resolving `--target`'s dependency closure — an
  adjacent, pre-existing, UNFIXED gap shared with this same engine's `--target` target-closure resolution
  (`declaredSPM`/`targetClosure`, PackageTargets.swift/main.swift), reported here rather than fixed:
  reading a local package's own version-specific manifest for its declared target/product graph is a
  different, wider change than the platform-family read this entry closes.
  Four controls, falsified against the pre-fix binary before this fix existed: the reported cross-file
  shape now catches the violation (was exit 0 `policy ✓`, now exit 1 `AS-EFF-006`); a package with NO
  version-specific manifest and genuinely platform-dead code still prunes it, byte-identical to the entry
  below (over-charge control); `#if os(macOS)` code in a package that supports macOS stays live and still
  fires as an ordinary violation (the control that matters most); a `Package@swift-*.swift` that NARROWS
  the platform set — the base declares iOS, the overlay does not — is also read correctly and prunes what
  the overlay drops (INCOMPLETE, exit 2, via the peek). A fifth control pins the fail-closed path itself:
  a version-specific manifest SwiftPM selects but cannot execute (a real compile error) prunes nothing,
  keeping the gated code live rather than falling back to the base manifest's wider platform set.
  Four new process tests (`SwiftPMVersionSpecificManifestProcessTests`, SwiftPMPlatformPrunedProcessTests.swift)
  pin the widening case, the narrowing case, the fail-closed-on-unexecutable-overlay case, and the exact
  reported cross-file shape end to end. All 915 XCTest cases, `smoke.sh` (148), `fabrication_probe.py` and
  `fuzz.py` pass.

- ⚠ **`--target` platform pruning now covers SwiftPM, not just `.xcodeproj` — candor BACKLOG.md's A4:
  the previous entry below split `platform-pruned` out of `xcodeTargetScope`, but that machinery lived
  ONLY behind the `.xcodeproj` resolver (XcodeTargets.swift); `PackageTargets.swift`, the SwiftPM half of
  `--target` (~530 lines), never mentioned "platform" or `#if os` at all.** MEASURED before this fix: a
  SwiftPM package declaring `platforms: [.macOS(.v13), .iOS(.v16)]`, with a function wholly inside
  `#if os(watchOS)` calling `FileManager.createFile`, reported that function as a LIVE, undisclosed `Fs`
  effect — not excluded, not flagged, not disclosed as platform-dead — and a real `--policy deny Fs` gate
  FAILED on it (`AS-EFF-006`), a false policy violation over code that can never run on any platform the
  package ships. Strictly worse than the entry below's own starting point: there the file at least reached
  `excluded[]` under an imprecise label; here it reached nothing. Root cause: the audit that produced the
  entry below asked "is there a `platform-pruned` class for `--target`?", found one, and stopped — the
  class existed, but only ONE of `--target`'s two resolvers fed it.
  Fixed by reusing, not re-implementing, `328a67f`'s machinery: `swiftFileCompilesToNothing` (unmodified)
  still decides per-platform membership; a new `parsePackagePlatformFamilies` (PackageTargets.swift) reads
  a manifest's declared `platforms:` into the same `os(…)` family vocabulary (`.macCatalyst` folds into
  `"iOS"`, matching `inferPlatform`'s existing SDKROOT token map); a new
  `swiftFileCompilesToNothing(source:onAnyOf:)` overload (XcodeTargets.swift) asks whether a file is dead
  on EVERY family the manifest declares — the SwiftPM analogue of an Xcode target's single build platform,
  since a restricted package's declared platforms are all built from the SAME target, never one at a time.
  The SwiftPM `--target` path in `main.swift` then feeds a dead file into the SAME `excludedFiles` list
  under the SAME `"platform-pruned"` class the Xcode path already produces, so it inherits `PEEKED_CLASSES`,
  the `outOfScope`/INCOMPLETE verdict machinery, and the disclosure text for free — one class, two
  producers, no parallel implementation.
  `parsePackagePlatformFamilies` returns `nil` — "prune nothing" — for every case where a restriction
  cannot be PROVEN: no `platforms:` argument at all (SwiftPM's own default of "every platform"), a
  non-literal value (a hoisted variable), an empty literal array (SwiftPM does not accept a package with
  no supported platforms, so reading one is far more likely a parse gap than intent), or any element this
  cannot map to a known `os(…)` family (`.driverKit(…)`, a future case) — one unmappable element
  invalidates the WHOLE declaration rather than silently narrowing it, because treating "cannot map" as
  "not declared" would prune a family the manifest actually supports. Every one of these fails toward
  keeping too much, never too little, matching the Xcode side's existing posture when `inferPlatform`
  finds no SDKROOT. The shared `EXCLUDED_REASON["platform-pruned"]` string is reworded to name both
  producers ("an Xcode build setting, or a SwiftPM package's declared `platforms:`") since it now speaks
  for two different mechanisms.
  Verified against the pre-fix binary: the watchOS-gated defect case now excludes+peeks (was a live
  effect and, under a `deny Fs` policy, a false `AS-EFF-006` violation — now INCOMPLETE, exit 2, via
  `outOfScope`); a package with the SAME `platforms:` restriction but no `#if os(…)`-gated code produces a
  BYTE-IDENTICAL report (the over-charge control); `#if os(macOS)` code in a package that DOES declare
  macOS support stays live and still fires as an ordinary policy violation (the control that matters most —
  excluding it would be the silent under-report a completeness fix must never introduce); the `.xcodeproj`
  path's own three process tests from the entry below (`PlatformPrunedFileSetProcessTests`) are unchanged.
  Six new process tests (`SwiftPMPlatformPrunedProcessTests.swift`) pin the defect case, the peek/INCOMPLETE
  behaviour, the over-charge control, the genuinely-live control, and both "cannot be proven" cases (no
  `platforms:`, an unreadable one). All 911 XCTest cases, `smoke.sh` (148), `fabrication_probe.py` and
  `fuzz.py` pass.
  Whole-repo scans (no `--target` at all) and a `.xcodeproj` project scanned whole-repo remain OUT OF
  SCOPE for this fix, unchanged from before: neither resolver drops a file from the scan on platform
  grounds outside a `--target` invocation, and that is a separate, wider question (which platform is
  "the" platform for a scan that is not scoped to one binary at all) that this fix does not answer.

- ⚠ **the `--target` platform prune (`#if os(…)`, XcodeTargets.swift) now files its OWN `excluded[]`
  class, `platform-pruned`, instead of the generic `outside-the-target-closure` the before/after diff
  gave every scoped-out file.** Both classes were already MANDATORY-disclosed, PEEKED, and verdict-bearing
  before this change (⟨0.29⟩/⟨0.30⟩) — a file wholly inside `#if os(macOS)` in an iOS target's closure
  already reached `excluded[]`, already got read by the child-process peek, and an effect the policy
  denied inside it already flipped the verdict to INCOMPLETE (exit 2) via `outOfScope`, all via the
  cross-target diff at the foot of `--target` resolution (main.swift). Filed against candor `BACKLOG.md`'s
  "swift's platform-pruned files never enter `excluded[]`" as a completeness hole: MEASURED against HEAD,
  the premise did not hold — the files were already there, just under an imprecise label. What was
  missing, and what this closes, is SPEC §2's requirement that `reason` "say why the class exists, in the
  engine's own terms": `outside-the-target-closure`'s reason ("production sources... an unscoped scan
  WOULD have judged") is true of a sibling-target file but only half the truth of one that builds into
  NOTHING on this platform in EVERY target — a `#if os(macOS)` guard is not an attribution boundary, it is
  dead code. `XcodeTargetScope` now returns the dropped paths (`platformExcludedFiles`), not just their
  count, so `--target`'s Xcode resolver can file them under the precise class directly rather than let the
  generic diff re-derive a less specific reason for the same exclusion — and the diff loop skips any path
  already filed this way, so one exclusion is never counted under both classes. `platform-pruned` is
  PEEKED exactly like `outside-the-target-closure` was (same file, same classifier, same child process),
  never `judgedElsewhere` (a single `--target` invocation has not judged the file elsewhere — a SEPARATE
  invocation for the platform it DOES build on might, but nothing here can see that it did). Report bytes
  change ONLY when `--target` resolves against an `.xcodeproj` AND platform pruning actually drops a file
  (the `class` string, and only there); a whole-repo scan, an SPM-manifest-resolved `--target`, and an
  ordinary sibling-target-only exclusion are byte-identical to before — verified against the pre-fix
  binary on all three, plus the falsifying control that the pre-fix binary already produced exit 2 on the
  motivating case (mislabelled, not missing).

- **⟨0.34⟩ the spec-ladder parse now strips surrounding ASCII whitespace before parsing, per SPEC
  §2 ⟨0.34⟩'s explicit ruling.** `parseSpecLadder`/`specPredates` (`Sources/CandorCore/Policy.swift`,
  added by the item below) did not trim: `Int(" 0")` is `nil` in Swift, so a report whose envelope
  carried incidental padding on `candor.spec` (`" 0.33"`) read as unparseable and therefore as
  predating ⟨0.33⟩ — producing, via a pure formatting artifact, the exact false "this report predates
  ⟨0.33⟩, before its producer recorded a deny set" diagnosis on a report that was in fact at the floor,
  with its `scannedUnder` key plainly present. Fixed by trimming the same ASCII whitespace class this
  engine's policy-line tokenizer already uses (space, tab, CR/LF/VT/FF — never `.whitespaces`/
  `Character.isWhitespace`, which are Unicode and would also swallow non-ASCII spaces this family
  treats as ordinary characters elsewhere) before the major/minor split. Message-only, matching the
  rung it belongs to: verdict, exit code and the `--gate-json`/`fix --json` document are unchanged —
  confirmed byte-identical between a whitespace-padded and an unpadded at-floor fixture, both before
  and after. A genuinely old, padded version (`" 0.32"`) still predates and a genuinely old, unpadded
  one is unaffected — the over-charge control this fix could otherwise have broken by parsing too much.
  candor-java and candor-ts already trimmed; candor-swift and candor-rust did not (conformance PART 80's
  `ws` cell, candor-spec `0b015d3`).

- **⟨0.34⟩ ITEM 1: the ⟨0.33⟩ cross-policy remedy now names its ACTUAL cause — message-only, verdict and
  `--gate-json` unchanged.** `gate --report` and `fix` (the only two independently-coded texts for this
  cause; `fix-gate`/`unverified` disclose it as the bare `incomplete: true` flag with no sentence to
  reword) name a report whose peek was bounded by a deny set narrower than the policy in force as *"this
  report's peek was bounded by the deny set its producing scan held, and that set does not cover N
  rule(s) of this policy"* — TRUE of a ≥⟨0.33⟩ producer that genuinely scanned under a different deny
  set, but MISLEADING of a report that predates ⟨0.33⟩ entirely: such a producer never had a
  `scannedUnder` key to hold ANY deny set in, so "does not cover" reads as "chose a different policy"
  where the truth is "could not yet record one". Both readers now check the report's own envelope `spec`
  (new `CandorCore.specPredates`/`parseSpecLadder`, compared on the major.minor LADDER and never
  lexicographically — `"0.9"` sits before `"0.33"` even though the string compare inverts it; unparseable
  or absent `spec` counts as predating) and print a second sentence naming the real cause and the remedy
  ("re-scan with a 0.33+ engine under THE SAME policy") whenever EVERY report that contributed to the
  cause predates the rung. A single ≥⟨0.33⟩ contributor keeps the original sentence, because for that
  report the narrower deny set is real — the version licenses a REMEDY, never a verdict (SPEC ⟨0.34⟩
  explicitly rules out a version floor: a report's age cannot license certification, since a pre-⟨0.33⟩
  producer's peek was still bounded by SOME policy nobody here can see). No new wire key: `ok`, the exit
  code and the full `--gate-json`/`fix --json` document are byte-identical in every case — verified
  against a hand-built pre-0.33 fixture whose gate-json is byte-equal to a ≥0.33 fixture raising the
  identical rule gap, and both of `unaskedCrossPolicyRules`'s callers (`gate --report`'s exit arm and
  `armingUnread`, shared by `fix`/`fix-gate`/`unverified`) now read the flag from one shared computation
  rather than two.

- ⚠ **R61 — three idiomatic FFI mechanisms read silent-pure: no generic "unresolved call through an
  opaque value" fallback existed in this engine's dispatch model at all.** A raw `import Darwin`/`import
  Glibc` free-function call (`system("rm -rf /")`, `unlink(path)`), a direct C-symbol-linkage declaration
  (`@_silgen_name("system")` / `@_extern(c, "name")`), and `dlopen`/`dlsym` + `unsafeBitCast` to a function
  pointer, then calling it — all three exited 0, `policy ✓`, under `deny Exec`/`deny Fs`, with zero
  disclosure. The modelled `Process` API stayed correctly charged on the same fixtures throughout, so this
  was a missing fallback, not a coverage gap: candor-rust discloses `Unknown`/`native:extern fn` for the
  analogous `ForeignMod` shape and candor-java discloses `native:<name>` for `ACC_NATIVE` methods; swift
  had no such fallback anywhere in its dispatch model. Routes all three into the existing
  `Unknown`/`unknownWhy` vocabulary (`native:<symbol>`, `callback:<local>`) — never a fabricated concrete
  effect, since what a foreign call actually does is unknowable here.

  FIX 1 (`@_silgen_name`/`@_extern`): `DeclCollector` now records the linked symbol name (`FnInfo.ffiNative`)
  off either attribute; `Driver`'s `guard let body = f.body else { continue }` — previously the single
  place EVERY bodyless unit (including this one) skipped straight past having any effects at all — now
  seeds `direct`/`unknownWhy` for exactly this shape before continuing, so the existing `propagate(direct,
  over: edges)` fixpoint carries `Unknown` to every caller with no other code path touched. A bodyless
  PROTOCOL REQUIREMENT (the other reason a body is nil) is unaffected: it carries no such attribute, so it
  keeps answering through the bounded-CHA `dispatch:` machinery exactly as before.

  FIX 2 (`dlopen`/`dlsym` + `unsafeBitCast` + invocation): a `let fn = unsafeBitCast(sym, to: SomeCFn.self)`
  binding fell into `depFactoryCallee`'s "plausible dependency factory" heuristic, which feeds ONLY a later
  MEMBER call on the local (`fn.foo()`) — never the direct invocation (`fn()`) this mechanism actually
  uses, so the call resolved against nothing and dropped silently. `CallCollector` now routes an
  `unsafeBitCast`-bound local into the SAME `opaqueFnLocals` machinery an opaque stored closure property
  already uses, so the existing call-site check (`opaqueFnLocals.contains(name)`) fires and discloses
  `Unknown`/`callback:<name>` — infrastructure this engine already had and tested, reused rather than
  duplicated.

  FIX 3 (raw `system`/`unlink`/…): added to `Driver`'s unqualified-call resolution as the terminal case —
  a call that resolved against NOTHING project-local (every prior arm: overloaded free fn, `freeFnByName`,
  local ctor, enclosing sibling, all failed), in a file importing a C-interop platform module
  (`C_PLATFORM_MODULES`: Darwin/Glibc/Musl/WinSDK), and naming one of a curated set of real, dangerous C
  functions (`NATIVE_DISCLOSURE_C_FREE_FNS`: `system`/`unlink`/`mkdir`/`rename`/`fork`/`dlopen`/`dlsym`/…
  — the SAME collision-prone names `kappaFree`'s own comment already named as deliberately excluded from
  concrete classification). AN ALLOWLIST, not this codebase's usual denylist pattern — the first cut had
  no name restriction at all ("unresolved + C-module import" alone) and MEASURED 1519 false hits on
  swift-nio in the 13-package corpus this fix was calibrated against: `#if os(Linux)` / `#if
  canImport(Glibc)` build-config predicates (this engine reads both `#if` arms unconditionally and walks
  the condition expression itself as an ordinary call), `assert`/`fatalError`/`precondition`, and bare
  operators — none of them FFI. Narrowed to the explicit allowlist: 0 new disclosures in 12 of the 13
  packages, and exactly 3 genuine hits in the 13th (swift-syntax) — a real `dlopen(path, RTLD_LAZY |
  RTLD_LOCAL)` in its plugin loader, a real `kill(pid_t(...), SIGKILL)` in its CLI's process-reduction
  tool, and one more `unsafeBitCast`-to-function-pointer site (FIX 2) doing runtime metadata
  introspection — all three spot-checked against source, zero fabrications, zero noise.

  CONTROLS held: `Process`/`URLSession`/`FileHandle` stay concretely charged, unmoved, on every fixture.
  `swift test` (896/896), `smoke.sh` (148/148), `fuzz.py` (25/25) all pass. A pre/post binary diff over
  all 13 corpus packages AND this repo's own source is function-count-identical outside the 3 genuine
  swift-syntax hits above — zero regressions, zero incidental fabrications.

- ⚠ **A constrained-extension MEMBER's call edge never reached its caller — three shapes, one narrow
  root cause each.** `deny Net` scoped to a caller (`pure callConditional` / `pure callWhereExtension` /
  `pure callComposed`) exited 0, "policy ✓", over a caller that transitively reached `URLSession` through:
  (1) conditional conformance of a user generic type (`extension Box: Greeter2 where T: Greeter2 { func
  greet2() { value.greet2() } }`), (2) a `where`-constrained extension of a stdlib collection iterated
  with a `for`-loop (`extension Array where Element: Greeter3 { func greetAll3() { for e in self {
  e.greet3() } } }`), and (3) a protocol composition parameter (`func runComposed(_ x: A5 & B5) {
  x.a5() }`). An UNSCOPED `deny Net` already flagged the leaf implementer in every case, so the effect was
  discovered — the gap was the edge from the constrained member (or composed-protocol parameter) up to
  its caller. NOT one root cause: three independent gaps in the same conceptual area (a `where`/`&`
  constraint on a type is resolved for exactly one hard-coded consumer, not generally), plus a fourth,
  unrelated gap (an untyped array LITERAL local never carried an element type at all) that was needed to
  close (2)'s caller specifically.

  FIX 1 (conditional conformance): `DeclCollector`'s extension visitor recorded a `where T: P` bound
  into `selfElementStack` only when the constrained name was literally `"Element"` (the collection
  self-iteration case) — any OTHER generic parameter (`Box`'s own `T`) was silently dropped, so the
  struct's `value: T` field never resolved to `Greeter2` and stayed the bare, undeclared string `"T"`
  forever. `recordTypeGenerics` (already used for a type's OWN generic clause) now also runs over an
  extension's `where` clause, feeding the general `typeGenericBounds` map. Ordering hazard: DeclCollector
  is a single top-to-bottom pass per file, and the struct's field is very often visited BEFORE the
  extension that supplies the bound (as in the fixture), or the extension lives in a different file
  entirely — so an unresolved generic-typed field is now deferred (`unresolvedGenericFields`, new
  `typeGenericParamNames` gate) and retried once, in `Driver`, after every file's bounds are merged —
  mirroring `staticFactoryFields`'s existing two-phase shape one level down.

  FIX 2 (where-constrained collection extension via a `for`-loop): `selfElementType` (the bound `where
  Element: P` establishes on `self`) was already computed and already consumed by the CLOSURE-iterator
  path (`forEach { $0.persist() }`, R28) — but never by the `for`-loop path (`elementTypeOf`), so the
  identical extension body read silent-pure when spelled as a loop instead of a closure call.
  `elementTypeOf` now also checks `self` against `selfElementType`.

  FIX 3 (protocol composition parameter): `typeName` has no case for `CompositionTypeSyntax` at all
  (`A & B` collapses to no name), so a `_: A5 & B5` parameter was left completely untyped — none of
  `DeclCollector`'s param-typing branches fired. A new `compositionTypeNames` helper records every
  LOCALLY-declared composed protocol; the encoding reuses `protoParams`/`protoTyped` (a single
  `String`, joined with a control-character separator no Swift identifier can contain) rather than
  adding a new per-binding map, so the composition case gets `protoTyped`'s entire shadow-save/clear
  discipline for free instead of needing its own (`NameKeyedStateTests` enumerates every NEW stored
  property on `CallCollector` and requires it classified — reusing an existing map sidesteps that
  surface entirely). The one dispatch site this feeds (`x.a5()`) now emits one `ProtoDispatch` per
  composed protocol; `Driver`'s existing `protoOrSuperDeclares` guard already no-ops on a protocol that
  does not declare the called member, so trying `B5` for an `a5()` call costs nothing.

  FIX 4 (untyped array-literal local, needed to close FIX 2's caller): `let arr = [NetThing3()]` — no
  type annotation — fell through every branch of the untyped-local initializer chain (not a closure, ctor
  call, singleton accessor, sequence/subscript, or free-function alias), so `arr` never got an
  `arrayElem` entry and `arr.greetAll3()` in the caller couldn't resolve to `Array.greetAll3` at all. A
  new branch resolves an `ArrayExprSyntax` literal's element type via `rootOf` on each element,
  conservatively: only when EVERY element resolves to the exact same concrete type (never guessed on a
  mixed or unresolvable literal).

  MEASURED on the 13-package real-world corpus (Alamofire, CryptoSwift, Nimble, PromiseKit, Quick,
  ReactiveSwift, RxSwift, swift-algorithms, swift-collections, swift-syntax, swift-nio, SwiftyJSON,
  Swinject), standalone, before/after byte comparison: 11/13 byte-identical. swift-nio: one function's
  informational `calls` list narrowed by 3 entries (an overload-argument-type match that used to fall
  back to "union every overload" now has a real, if imprecise, argument type) — the function's own
  verdict was already `Unknown` for an unrelated reason both before and after, and the callee
  (`ByteBuffer.writeBytes`) is a pure in-memory buffer op, so no verdict anywhere in the corpus changed;
  this is the same measured, accepted trade-off this file already documents for the parameter case
  (`some P`/`<T: P>` resolving to its bound over an arg-type match). swift-syntax: one NEW, honest
  `Unknown` (`Array.makeLiteralSyntax`, `dispatch:ExpressibleByLiteralSyntax.makeLiteralSyntax`) where a
  `for`-loop-over-`self` call inside `extension Array: ExpressibleByLiteralSyntax where Element:
  ExpressibleByLiteralSyntax` previously resolved to nothing at all — a genuine, disclosed gain, not a
  fabrication. Zero fabrications, zero lost effects, zero lost verdicts across all 13 packages.

  CONTROLS held: existential receivers, retroactive conformance from another module, and
  extension-shadows-extension (`fixtures/protopure` in the corpus round this fix came from) are
  unchanged — same functions, same effects, before and after.

  FOUR new unit tests (`ConstrainedExtensionCallerEdgeProcessTests`), one per shape above plus the
  mixed-element-array rename control — each with a PURE control in its OWN package (not a second
  function beside the defect in the same file: the bounded CHA these fixes route through unions EVERY
  local conformer of a generic bound, a pre-existing and deliberate design this codebase already
  documents, so a same-file pure control would still read effectful for a reason unrelated to the fix
  — caught by running the control before trusting it).

## [0.33.1] — 2026-08-27

- ⚠ **An overloaded protocol-extension PROVIDED member vanished — not even `Unknown` — the moment a
  CONCRETE (non-protocol-typed) receiver reached it.** `protocol Runner { }`, one provided member
  `run(times:)` doing `Exec`: `S: Runner` with no override, `s.run(times: 3)` from `useS` — `deny
  Exec` correctly exited 1. Add ONE unrelated sibling overload to the same extension (`func run()`) and
  nothing else changes: `deny Exec` exits 0, `policy ✓`, and the callgraph shows `useS: []` — the
  cardinal sin. ROOT CAUSE, Driver.swift's "PROTOCOL-EXTENSION DEFAULT via a CONCRETE receiver" arm
  (`s.run(...)` where `S` declares no `run` of its own): it called bare `resolveQual("\(sup).\(member)")`
  with no `overloadedBases` check at all, unlike its own sibling arm three lines up (the `call.typed`
  branch) and the existential-receiver `protoDispatches` arm, both of which already route an overloaded
  base through `matchOverloads`. `resolveQual` can only name an UNAMBIGUOUS simple->full mapping, so the
  second overload made the lookup ambiguous and the ONLY edge to the provided member — the call site's
  sole reach to `Runner.run(times:)` — was dropped silently.

  FIX: the same branch now checks `overloadedBases.contains(base)` and routes through `matchOverloads`
  exactly as its siblings do — `argc`/`call.argTypes` are already captured at this call site, so an
  arity/type-discriminated call (`run(times:)` vs `run()`, different arity) resolves PRECISELY to the one
  real callee, and a genuinely ambiguous call (same arity, indistinguishable types — this engine does not
  model argument LABELS, so `run(_:)` vs `run(y:)` looks identical to it) gets the sound UNION rather than
  a drop or a guess, mirroring `matchOverloads`'s own existing over-approximation direction. A prior fix
  in this family (the shellOut name-heuristic shadow) deliberately chose winner-take-all over union to
  avoid fabricating a NEW effect over a real resolution; that does not apply here — there is no winner,
  resolution has already failed, and the choice is between a sound union and a silent drop.

  THREE CONTROLS, unit-pinned (`DriverResolutionProcessTests.testOverloadedExtensionProvidedMember
  StillResolvesThroughAConcreteReceiver` / `testLocalOverrideStillWinsOverBothProvidedOverloadsOnA
  ConcreteReceiver` / `testGenuinelyAmbiguousOverloadOnAConcreteReceiverUnionsRatherThanGuesses`): the
  non-overloaded case is untouched; a genuine local override on the concrete conformer still wins over
  both provided overloads (the earlier `resolveQual(call.path)` check in the same `call.typed` branch is
  unchanged); a same-arity, label-only-distinguished pair unions rather than guesses. BYTE-IDENTICAL
  across the majority of a 13-project real-world corpus (Nimble, Quick, CryptoSwift, PromiseKit,
  ReactiveSwift, SwiftyJSON, Swinject — checksum-verified against the pre-fix binary); the other six
  (Alamofire, RxSwift, swift-algorithms, swift-collections, swift-nio, swift-syntax) legitimately DIFFER
  because they contain this exact shape, and every diff across all six was traced: zero functions lost a
  previously-disclosed effect, all changes are gains — an ambiguous reach resolving from a guessed
  `Unknown` to a precise (often still-pure) target, or a genuinely missed effect surfacing for the first
  time. One trace followed end to end: swift-nio's `BaseSocketChannel.close0` reaches `ChannelCore
  .removeHandlers(Channel)` — a real, always-overloaded (`Channel`/`ChannelPipeline`) provided member —
  which chains through the live event-loop machinery to `NIODeadline.timeNow`, a genuine `Clock` read on
  every channel close that this engine had never charged to any of ~35 `BaseSocketChannel` methods until
  this fix.

  **KNOWN RESIDUAL, filed rather than routed around:** `matchOverloads` module-scopes its FREE-function
  union (`hitsInCallerModule`) but not its MEMBER-call union — pre-existing, unchanged by this fix, and
  shared by every other call site already using it. swift-nio surfaced it directly: `FileSystemProtocol`
  is declared independently in two separate targets (`NIOFS` and `_NIOFileSystem`), each with its own
  `withDirectoryHandle` overload, and a member-call union cannot see that a caller in one target can never
  reach the other's declaration. No observable over-charge in this corpus (both candidates already read
  `Unknown`, so the union is idempotent), but the shape is the member-call twin of the free-function
  shadow-scoping fix two entries below, unrepaired here.

- ⚠ **`outOfScope`/`scannedUnder` collapsed "asked and clear" into "never asked" over a tree with
  NOTHING excluded.** SPEC §2 ⟨0.29⟩/⟨0.33⟩ binds both keys PRESENT iff a policy was CONFIGURED and
  HONOURED — full stop, never conditioned on there being anything to peek — and present-and-empty IS a
  claim (*a policy stood and it denied nothing*) that MUST NOT collapse into ABSENT (*nothing was
  asked*). This engine additionally gated the whole peek block on `!peekable.isEmpty`, so a policy
  honoured over a tree with a genuinely empty `excluded` answered with BOTH keys omitted — the ⟨0.26⟩
  partial-manifest collapse one level out. MEASURED: a bare directory of `.swift` files (no
  `Package.swift`, nothing under `Tests/`/`.build/`) has zero excluded files, so `deny Exec` over it
  answered `policy ✓` at exit 0 with neither key present, while candor-java and candor-rust emit
  `outOfScope: []` beside `scannedUnder: {"deny":["deny Exec"]}` on the identical tree (candor-java's
  reference commit `05dfa53`). It fails CLOSED — an absent `scannedUnder` reads as the empty deny set
  and a no-exclusion report has no peeked class for a gate to consult — so nothing certified wrongly;
  it is a false statement about what was asked. INVISIBLE on every ordinary SwiftPM package, because
  `Package.swift` is always excluded as `manifest` (a `PEEKED_CLASSES` member) whenever a `deny`/`pure`
  rule stands, so `peekable` was never actually empty there.

  FIX: the outer condition drops `!peekable.isEmpty`; `report.outOfScope`/`report.scannedUnder` are now
  set whenever `!peekRules.isEmpty` (a policy configured and honoured), with the child-process peek
  itself still skipped when there is nothing to hand it (`peekable.isEmpty`) — `found` stays `[]` by
  construction rather than by never having been asked. THREE CONTROLS, unit-pinned in
  `FileSetScopeProcessTests.testAPolicyHonouredOverATreeWithNothingToPeekStillAnswersAskedAndClear`: no
  policy still omits both keys; a policy the engine REFUSES still omits both (§3.1 — the peek may not
  certify relative to a gate that evaluated nothing); a tree WITH exclusions is byte-identical to
  before, checksum-verified against the pre-fix binary rather than eyeballed.

  **CORRECTS THE ENTRY BELOW AND THE KNOWN RESIDUAL IT FILED.** "NIL under exactly `outOfScope`'s own
  emission rule" was true as an internal-consistency statement — the two keys were always set together
  — but that shared rule itself silently carried the `!peekable.isEmpty` gate this entry removes, which
  the entry below never disclosed. Its KNOWN RESIDUAL filed the symptom as "a conformance FIXTURE gap
  for the swift row specifically" (PART 69's "tree D" is never actually empty for this engine); that
  framing undersold it. The fixture gap is real and independent — PART 69 reads `swift ... OK`
  identically before and after this fix, because its own tree still carries a `Package.swift` — but the
  fixture never being able to reach the case is exactly how a real emission-rule defect stayed a
  documented limitation instead of a measured one: the comment was correct about the fixture and silent
  about the code.

- **`release.yml` gains `workflow_dispatch`, because a stalled Actions queue leaves a
  tag-triggered release unrecoverable.** During the 0.33.0 cut GitHub created this repo's release
  run and never expanded it into jobs: zero jobs, `updated_at` equal to `created_at` two hours on,
  and both cancel and force-cancel refusing with 409 *"has not been queued yet"*. A run in that
  state cannot be rerun either, so the only recovery was deleting and re-pushing a tag a live
  Release already points at. candor-ts hit the identical stall and recovered in seconds because
  its publish workflow already carried this trigger. Re-running is safe: the steps are idempotent
  and the `engineVersion` guard still asserts the tag matches the binary before anything ships.

- **`ci.yml` gains `workflow_dispatch` too.** The stall above hit `release.yml`; auditing the rest of
  this repo's workflows for the same gap found `ci.yml` had no dispatch trigger either, so a stalled
  push-triggered run here had no recovery but an empty commit. The `test`/`release-build`/`linux` jobs
  already gate on `github.event_name != 'schedule'`, so a dispatch runs them exactly like an ordinary
  push; the linux job's disclosure-recall step already special-cased `== 'workflow_dispatch'` in its
  own `if:`, which was unreachable dead code until this trigger existed.

- ⚠ **A NAME heuristic (`kappaFree`'s `shellOut`, and the whole table it belongs to) pre-empted a real,
  in-tree, unambiguous overload resolution — the cardinal sin.** `shellOut(to: Int)` calling its own
  sibling `shellOut(to: String)` (JohnSundell's ShellOut, real code) reported `Exec`/`cmds:["literal"]`
  and dropped the sibling's real `Fs`, with no `Unknown`, no `incomplete` — the shadow guard
  (`localFreeFns`) is drawn from `freeFnByName`'s keys, read AFTER the overload-suffix rewrite renames
  `shellOut` to `shellOut(Int)`/`shellOut(String)`, so the BARE identifier a call site actually uses
  (Swift never spells the disambiguator) no longer matched anything in the shadow set once a project
  overloaded a heuristic-covered name. GATE-LEVEL: a two-package `App`/vendored-ShellOut fixture had
  `deny Fs`/`deny Ipc` exit 0 — *"nothing hidden"* — over code that plainly performs both, and
  `path setupRepo Fs` answered a confident, wrong `does not perform Fs (inferred: ["Exec"])`.

  FIX, two halves, both MODULE-scoped (see below) and BOTH restore precedence to real resolution rather
  than replacing the heuristic outright — it still fires whenever resolution genuinely cannot:
  (1) Driver.swift now also shadows on each free function's BARE name, captured before the overload
  rewrite; (2) the same discipline now crosses the scan boundary — a CHAINED (`--workspace`/
  `CANDOR_DEPS`) dependency's overloaded free function shadows the heuristic too, and the cross-package
  join answers with the UNION of every overload sharing the base name (Deps.swift), never a guess at
  which one, mirroring `matchOverloads`'s own sound-union direction for an in-tree ambiguous call.

  MODULE-SCOPED, not scan-wide, and the scoping is load-bearing: an unscoped first pass regressed 1137
  functions on the swift-nio corpus, where a Windows-only `#if os(Windows) func getenv(...) {
  fatalError(...) } #endif` stub in one target shadowed `getenv`'s real `Env` charge for every OTHER
  target in the scan — a name heuristic pre-empted by a declaration the caller's own module cannot even
  see, the opposite direction from the defect this closes. `matchOverloads` already draws this exact
  module line for RESOLUTION; the SHADOW guard now draws it too.

  CONTROLS, unit-pinned (`NameHeuristicOverloadShadowProcessTests`) and measured against the published
  binary: an out-of-tree/unresolvable `shellOut` still charges `Exec` (the heuristic is not deleted); an
  overload in one target does not shadow an unrelated target's heuristic call (the swift-nio control); a
  tree with no such name collision is BYTE-IDENTICAL, checksum-verified against the pre-fix binary
  across an 11-project real-world corpus (Alamofire, vapor, SQLite.swift, swift-async-algorithms,
  swift-log, swift-crypto, Files, Kingfisher, ZIPFoundation, GRDB.swift, a bare no-manifest tree).

  **KNOWN RESIDUAL, filed rather than routed around:** the SAME-module case of the swift-nio interaction
  above is not fully closed — a `#if`-guarded platform stub sharing a heuristic name with the REAL
  cross-platform call site it stands beside (both in ONE module) still shadows, because this engine
  reads every `#if` branch unconditionally (it never models a build configuration) and, independently,
  already treats "a locally-declared name always shadows the platform table" as policy everywhere else
  in this file (the GRDB `bind` lesson, stated verbatim beside the code this change touches). Measured:
  6 functions in swift-nio's `_NIOFileSystem`/`NIOFS` lose a real `Env` tag to their own module's
  Windows-only `getenv` stub, though each keeps an `Unknown` disclosure from elsewhere in the same
  function — a softer residual than the shellOut defect (never a *confident* wrong denial), but a real
  one, and a conformance row should assert it does not regress further.

- ⚠ **CLOSES THE RESIDUAL ABOVE. A `#if`-gated stub silently shadowed a κ heuristic with NO hedge at
  all — not even the `Unknown` the residual's own words claimed was always there.** `#if os(Windows)
  func getenv(_:) -> ... { fatalError(...) } #endif` beside `if let v = getenv("PATH") { ... }` in the
  SAME module, no `#else`: `deny Env` exited 0, `policy ✓`, `functions` EMPTY — `path realUsage Env`
  answers "no function matching 'realUsage'". This engine models no build configuration, so
  `DeclCollector` reads every `#if` branch unconditionally and the Windows-only stub is exactly as
  visible as a real declaration — permanently shadowing the heuristic for every build, including the
  one that never contains the stub.

  FIX: `FnInfo` now carries `isConditionallyCompiled` (any `#if` depth, any condition, with or without
  `#else` — the engine cannot evaluate any of them). The shadow sets that feed `localFreeFns`
  (`freeFnUnconditionalQuals` scan-wide, `conditionalOnlyFreeFnNamesByModule` per-module, mirroring the
  shellOut fix's own module line) now exclude a name whose ONLY declaration(s) are conditional — a name
  with even one unconditional declaration keeps shadowing exactly as before (a real resolution exists,
  winner-take-all is right). A name shadowed ONLY by a conditional declaration is passed separately as
  `conditionallyShadowedFreeFns`: the κ heuristic fires (the call may genuinely reach the real platform
  function), and the ordinary call edge to the conditional declaration is ALSO kept, so the two readings
  UNION rather than one winning outright — resolution has not failed here, it is conditional, and that
  is the same direction `matchOverloads` already takes when an overload cannot be ruled out. The
  distinction the shellOut fix drew stands: winner-take-all when a real resolution exists, union when it
  is conditional or has failed.

  GENERAL TO THE WHOLE TABLE, not `getenv`-specific: the fix operates on the shadow-SET construction, so
  it applies uniformly to every `kappaFree` name (the ~35 switch-case names, the 16 `CAPABILITY_
  SPELLINGS` free spellings, and the model-SDK/privacy-SDK ctor tables gated by the same `localFreeFns`
  check) — none of them is named in the fix itself.

  CONTROLS: `ifhedge-A` (the fixture above) goes exit 1/`Env` after being exit 0/empty before;
  `ifhedge-control` (same code, no `#if` at all) is unmoved at exit 1 throughout; a NEW
  `ifhedge-unconditional` fixture (an unconditional same-module local `getenv`) proves the shadow still
  holds when a real declaration exists — unmoved at exit 0 throughout. Checksum-verified BYTE-IDENTICAL
  against the pre-fix binary across 12 of the 13-project real-world corpus (swift-collections,
  swift-algorithms, swift-syntax, Quick, Nimble, SwiftyJSON, RxSwift, Swinject, PromiseKit, CryptoSwift,
  Alamofire, ReactiveSwift); swift-nio is the one that legitimately differs, and every one of its 6
  changed functions was traced: `Libc.homeDirectoryFromEnvironment()` (both `NIOFS` and
  `_NIOFileSystem` copies) and the `temporaryDirectory`/`homeDirectory`/`withTemporaryDirectory` callers
  above them each gain `Env` alongside their existing `Unknown` — exactly the residual's own predicted 6
  functions, no function count change, no other effect column moved (`Env 1166 -> 1172`, everything else
  byte-identical), and no over-charge.

  **RESIDUAL, filed rather than routed around:** the DECLARED-TYPE analogue of this same defect (a
  `#if`-gated `class`/`struct` of the same name as a κ-platform type shadowing `declaredTypes` the same
  way) is not addressed here — measured to exist by construction (the same unconditional `#if` read
  applies to type decls), unmeasured in the wild, and left for a separate pass. The Bonjour/EventKit/
  privacy-capture bare-ctor arms share `localFreeFns` and so inherit the shadow-removal automatically,
  but not the union call-edge addition (added only to the primary `kappaFree` arm) — a `#if`-gated local
  type of one of those exact names would get the heuristic back but not a union with its own effects. A
  conformance row should assert the `ifhedge-A`/`ifhedge-control`/`ifhedge-unconditional` triple.

- ⚠ **CLOSES THE DECLARED-TYPE RESIDUAL FILED DIRECTLY ABOVE, now constructed and firing.**
  `DeclCollector.pushType` inserted into `declaredTypes` UNCONDITIONALLY — it never consulted
  `ifConfigDepth`, unlike `FnInfo.isConditionallyCompiled` above. `declaredTypes` is the fence the
  constructor heuristic (and the Bonjour/EventKit/privacy-capture ctor arms beside it) uses to decide a
  bare `Pipe()` means `Foundation.Pipe` (→ `Ipc`) rather than a local type:

      import Foundation
      #if os(Windows)
      class Pipe { init() { fatalError("shim") } }
      #endif
      func realUsage() -> Pipe { return Pipe() }

  `deny Ipc` exited 0, `functions` EMPTY — no `Unknown`, no `incomplete`, nothing; `typeSurface.returns`
  showed `TS#realUsage : TS#Pipe`, proving the engine had resolved to the local shadow before charging it
  nothing at all.

  FIX: `DeclCollector.declaredTypesUnconditional` is the type analogue of `isConditionallyCompiled` — the
  subset of `declaredTypes` declared outside any `#if`, aggregated scan-wide in the Driver the same way.
  `Driver.conditionallyShadowedTypeNames` (`declaredTypes.subtracting(declaredTypesUnconditional)`) is
  passed to `CallCollector` as a NEW field, `conditionallyShadowedTypes` — deliberately NOT a blanket swap
  of what `CallCollector.declaredTypes` itself holds (see the reverted-and-narrowed note below). The four
  BARE-CONSTRUCTOR κ arms (`kappaFree`, privacy-capture, Bonjour, EventKit — all in
  `visit(FunctionCallExprSyntax)`'s bare-identifier branch) now also fire when a name is in
  `conditionallyShadowedTypes`, and each keeps the ordinary call edge to the conditional declaration
  alive alongside the κ charge — UNION, not winner-take-all, the same discipline `conditionallyShadowedFreeFns`
  established for free functions. A name with even one UNCONDITIONAL declaration is unaffected (winner-
  take-all, unchanged) — verified with a control: `class Pipe { init() {} }` with no `#if` at all still
  resolves `realUsage` to its own pure init, zero `Ipc`.

  NARROWED FROM A BROADER FIRST ATTEMPT, REVERTED. Passing the restricted set as `CallCollector`'s main
  `declaredTypes` field (unscoped, matching every one of its ~15 uses) changed 16 swift-nio functions,
  and several LOST their existing `Clock`/`Env`/`Unknown` outright in favour of a bare `Net` —
  `ClientBootstrap`/`ServerBootstrap`/`DatagramBootstrap` are each declared exactly once, inside
  `NIOPosix/Bootstrap.swift`'s file-wide `#if !os(WASI)` with no alternate declaration anywhere, so they
  read as "conditional-only" under the naive rule, and NIOPosix's own INTERNAL self-dispatch between
  their overloads — resolved locally before this — fell to the blunt cross-package heuristic instead,
  losing real precision. `conditionallyShadowedTypes` is therefore consulted ONLY by the four bare-
  constructor arms, never by the typed-receiver `kappaMember` dispatch path (`bootstrap.connect(...)`),
  matching the shape of the original defect exactly (a bare `Pipe()` call has no internal-self-dispatch
  risk). Re-running the 13-project corpus after narrowing: all 13 are BYTE-IDENTICAL to the pre-fix
  binary (this defect's shape — a `#if`-gated STUB TYPE colliding with a bare-constructor κ spelling — is
  not present in this corpus; the fix is proven by four synthetic fixtures instead: the `Pipe`/`Ipc`
  repro above, `AVCaptureDevice`→Camera+Mic, `EKEventStore`→Calendar+Reminders, and `NWBrowser`→Net, each
  confirmed absent pre-fix and present post-fix). `098a035`'s own getenv fixture (`Env`) and the
  swift-nio corpus row it measured are unmoved.

  CONTROLS: an unconditional local `Pipe` still shadows fully (unmoved, exit 0 on `deny Ipc`); the
  no-`#if`-at-all control is unmoved (exit 1); the conditional stub's own `NSLog` unions to `["Ipc",
  "Log"]` on `realUsage`, mirroring the getenv fix's `["Env", "Log"]` proof exactly.

  The Bonjour/EventKit/privacy-capture arms ARE affected — verified, not assumed, with the three
  fixtures above, each going from silent-pure to their correct over-disclosure.

  **A REVIEW PASS FOUND ONE MORE, WORSE THAN ANY OF THE FOUR ABOVE: `chargeContentsCtor` (the shared
  `Data`/`NSData`/`String(contentsOfFile:|contentsOf:)` family) has its OWN separate `declaredTypes` bail-
  out, not one of the four arms this fix touched first.** `#if os(Windows) struct Data { init
  (contentsOfFile:) { fatalError() } } #endif` beside `Data(contentsOfFile: path)`: `functions` came back
  completely EMPTY for the caller — not even the `Unknown`/ordinary-call-edge the other four arms fall
  back to when shadowed, because this arm returns `false` and the CALLER (the bare-identifier chain) had
  nothing else to try for a name shaped like a type constructor with no matching κ family — so the `Fs`
  charge vanished with literally nothing left behind. Same fix, same set: the guard is now `declaredTypes
  .contains(name) && !conditionallyShadowedTypes.contains(name)`, and a `unionConditionalTypeEdge` helper
  (factored out of the four arms' identical three-line block, tightening the duplication a reviewer also
  flagged) keeps the conditional declaration's own call edge alive here too. Verified with the same
  triple: the `Data`/`Fs` repro goes empty→`["Fs"]`; an unconditional local `Data` still shadows fully
  (`realUsage` absent, resolves to its own pure init); the conditional stub's own `NSLog` unions to
  `["Fs", "Log"]`. Re-ran the 13-project corpus after this second fix too — still byte-identical across
  all 13.

  RESIDUAL: none measured, this time checked by an independent review pass rather than asserted from the
  four arms alone. A conformance row should assert the `Pipe`/`AVCaptureDevice`/`EKEventStore`/
  `NWBrowser`/`Data` five-way, plus a swift-nio-shaped negative control (a type whose ONLY declaration
  sits inside a broad `#if !os(X)` file guard, with internal self-dispatch between its own overloads,
  must not lose its typed-receiver resolution) — the shape that sank the first attempt at this fix.

- **AUDIT: an inventory of every "I can't resolve this" site in Driver.swift/CallCollector.swift/
  GateReportCLI.swift, following the four defects above (all of which share one shape: a real callee
  existed and the code that would have said so said nothing instead).** `GateReportCLI.swift`'s report-
  merge same-name resolver already does this right (`guard let cands = byName[c] else { continue }`, then
  `count == 1` edges and anything else CONTRIBUTES `Unknown`+`dispatch` — never a third, silent option).
  `Driver.swift`'s `resolveQual` does not: `if let cands = qualBySimple[target], cands.count == 1 { return
  cands.first }; return nil` folds "no candidate at all" and "2+ same-simple-name candidates, a real
  callee runs" into the same `nil`, and none of its ~15 call sites can tell the two apart. This is the
  same shape as the four fixes above, so it was tried as the session's "one funnel" step: a `QualResolution`
  enum (`.found` / `.absent` / `.ambiguous`) plus a `resolveOrDisclose` exit that discloses `Unknown` with
  a `dispatch:` reason on `.ambiguous` instead of silently returning `nil`, wired through all ~15 sites.

  **MEASURED, THEN REVERTED: this floods.** Re-running the 13-package corpus diff (the standing control for
  any Driver.swift change, per the swift-nio 1137-function regression this project has already paid for
  once) showed 6 of 13 packages differing, 116 newly-`Unknown` functions in total. Spot-checking them: they
  are overwhelmingly `Options.init`, `Index.==`, `Iterator.next`, `State.init`, `Configuration.init`,
  `Header.capacity`, `SubSequence.init`, `Words.init` — nested-type names that are pervasive, ordinary
  Swift idioms (nearly every specialized `Collection` declares its own `Index`; nearly every configurable
  type its own `Options`/`Configuration`), each colliding in `qualBySimple` because that index is keyed on
  the innermost simple name alone, with no outer-container context — the exact same collision the index's
  own comment already documents ("a simple key with MULTIPLE full quals is a genuine same-named-nested
  collision... the edge is dropped (honest under-report, NEVER a fabricated effect)"). Unlike the four
  defects above, `resolveQual`'s ambiguity is not a rare, discriminable case with a real single answer
  being thrown away — it is the ordinary, expected shape of this index, and the ONE genuine instance of it
  that WAS a cardinal sin (the overloaded-provided-member fix, `[0.33.0]` above) was fixed by routing
  around `resolveQual` entirely (`matchOverloads`, discriminated by arity/argument type), not by making
  `resolveQual` itself disclose. Converting resolveQual's ambiguity into a blanket `Unknown` is a real
  regression in the other direction this task explicitly warned about, and it is also non-conservative:
  Unknown propagates transitively, so the 116 direct sites cascaded into further callers gaining `Unknown`
  with no `dispatch:` reason of their own. Reverted; `resolveQual` is UNCHANGED. Closing this class for
  real needs `qualBySimple` (or its callers) to carry enough outer-container context to disambiguate most
  of these precisely, the way `matchOverloads` disambiguates by arity/type — a bigger job than fits one
  pass, filed rather than forced.

  **SHIPPED INSTEAD — the smallest safe step found:** the CHA "is this conformer set small and non-empty
  enough to trust individually, or must the dispatch be disclosed" decision was ITSELF duplicated, with the
  polarity flipped, between the method-dispatch CHA (`protoDispatches`, `!conf.isEmpty && conf.count <= 12`
  gating resolution) and the property/subscript-read CHA (`protoPropReads`, `conf.isEmpty || conf.count >
  12` gating disclosure) — the same `≤12`-bound decision, same `dispatch:` reason string, two places it
  could silently drift apart. Extracted to one `chaWithinBound` closure both loops now call; each loop's
  own additional completeness test (`protoDispatches`' `impls.count == conf.count || providedEdged`,
  needed because an extension-default-satisfied conformer has no override to find) is unchanged and sits
  on top of it. Proven behaviour-preserving, not merely reviewed: byte-identical `--json` output across all
  13 corpus packages before/after, and all four defects above re-verified fixed post-refactor (`useS` in
  the overloaded-provided-member fixture still resolves to `Runner.run(times:)`'s `Exec` rather than the
  stale reference capture that predates this session; the `#if os(Windows)`-shadowed `getenv`/`Pipe`
  fixtures still disclose `Env`/`Ipc` off the real heuristic, not the stub; the shellOut workspace fixture
  is byte-identical scanned with and without `.build/checkouts` present). A synthetic 13-conformer
  existential-dispatch fixture (one over the `≤12` cap) confirms the merged `chaWithinBound` path still
  discloses `Unknown` / `dispatch:Speaker.speak` exactly as the two separate implementations did.

  RESIDUAL, filed rather than fixed here: `resolveQual`'s no-outer-context ambiguity (above); a
  module-qualified free-function CALL (`Core.shared()`) whose target module declares an OVERLOADED
  `shared` falls through every branch with neither a resolution nor a disclosure (the module-qualified-call
  branch requires `inMod.count == 1`; every other branch requires `call.typed` or `call.unqualified`, both
  false for this call shape) — plausibly rare, unmeasured against the corpus, and not attempted this
  session given the `resolveQual` result above.

- ⚠ **CARDINAL SIN, CLOSED: `protoPropReads` had NO disclose-on-miss branch at all, stacked on
  `resolveQual`'s ambiguous-fold from the entry above — a protocol PROPERTY read through a colliding
  simple name went completely silent.** `protocol Loud { var value: Int { get } }`, `enum Outer1 {
  struct Config: Loud { var value: Int { /* reads /etc/hostname */ } } }` beside an UNRELATED `enum
  Outer2 { struct Config { var value: Int { 42 } } }` (not a conformer): `func use(_ l: Loud) -> Int {
  l.value }` — `caller`/`use` were absent from `functions[]` entirely, `--policy pure use` exited 0
  ("nothing hidden"), `unverified --strict` answered `{"ok":true,"unverified":[]}`, and `path use Fs`
  found nothing. Holding `Outer2.Config` constant and deleting only the collision restored the edge and
  flipped the gate red — the single variable is the colliding simple name, and the direct control
  (`--policy pure Outer1.Config.value`) already caught the effect, proving the engine SAW it and lost it
  only on the way to the caller. Two omissions stacked: `qualBySimple["Config.value"]` held both
  `Outer1.Config.value` and `Outer2.Config.value` (DeclCollector keys on the innermost simple name,
  outer nesting dropped), so `resolveQual` folded to `nil`; and unlike its neighbour `protoDispatches`
  (`impls.count == conf.count || providedEdged` else `Unknown`), `protoPropReads` never disclosed
  anything on any kind of miss — an ambiguous collision and "this conformer stores it, nothing to
  charge" read identically, silently.

  FIX, both omissions. **`resolveQual` now UNIONS instead of hedging**: `if let cands =
  qualBySimple[target] { return cands }` (was `cands.count == 1 ? cands.first : nil`) — every real
  candidate a colliding simple name could mean is edged, not one arbitrarily chosen and not all
  silently dropped. An all-pure collision (the ordinary shape the reverted entry above measured)
  contributes nothing new either way — no charge, no noise; a collision where any candidate is
  effectful now correctly reaches it. This is the SAME over-approximation direction `matchOverloads`
  and the `#if`-branch union already take in this file, and it is why the flood the entry above
  measured does not recur: the 13-package corpus (the standing control for any Driver.swift change)
  shows 7 of 13 packages differing, but only **75** newly-`Unknown` functions — well under the 116 the
  reverted funnel produced — and every single one of the 75 is a NEW appearance (previously silent-pure)
  with `inferred: ["Unknown"]` and nothing else: zero fabricated concrete effects anywhere in the diff.
  The cost is real and accepted, not hidden: a pure caller unioned with a same-simple-name sibling that
  is ITSELF `Unknown` now inherits that `Unknown` too (traced on swift-algorithms' `Iterator.next`,
  unioned 16-wide across the package's iterator types) — an honest over-charge, never a silent miss, the
  same bounded-CHA cost every other ambiguous-dispatch arm here already pays. One trace found the union
  gaining PRECISION instead: swift-nio's `NIOHTTP1TestServer.handleChannels` went from a blanket
  `dispatch:NIOSynchronousChannelOptions.setOption` `Unknown` to three real edges plus a newly-visible
  `Clock` reach, because the three colliding `SynchronousOptions.setOption` conformers now all resolve
  together instead of none of them resolving individually.

  **`protoPropReads` now has the disclose-on-miss branch its neighbour has.** A conformer is "accounted
  for" when `resolveQual` resolves it (via the union above) OR `fields[c][d.member]` still knows the
  member — DeclCollector records a `fields` entry for EVERY property with an explicit type annotation,
  stored or computed, and a computed property always carries one (Swift requires it), so an empty
  `resolveQual` result beside a `fields` hit means "declared here, stored, pure" (nothing to charge, the
  case the neighbouring loop has no equivalent of and the reason it was left silent rather than copying
  `protoDispatches`' check verbatim); empty AND absent from `fields` means the requirement is satisfied
  somewhere this loop never looked — genuine miss, now `Unknown` + `dispatch:` reason, never both, never
  neither, matching the method loop's existing discipline exactly. Measured finding this immediately
  surfaced in the corpus: Nimble's `NMBDoubleConvertible` has three conformers (`NSNumber`, `Date`,
  `NSDate`); `NSNumber`'s conformance is an empty `extension NSNumber: NMBDoubleConvertible {}` — no
  local override, satisfied entirely by NSNumber's native bridged `doubleValue` this scan cannot see —
  and the old code silently dropped that ONE missing witness while precisely editing the other two,
  never saying the conformer set was incomplete. Now correctly discloses `Unknown` for the whole
  dispatch rather than a false-precise partial union; the report's top-level verdict for the one
  affected function was already `Unknown` for an unrelated reason, so this refines the `why`, not the
  outward verdict.

  CONTROLS: the repro flips `pure use` exit 0 → exit 1, `use`/`caller` from absent to present with
  `["Fs"]`, `path use Fs` from "no function matching" to a two-hop chain through
  `Outer1.Config.value`, and `deny Fs` from one violation to three — all against a rebuilt, freshness-
  verified binary (`.build/release/candor-swift` removed and rebuilt, `--version`/`git rev-parse HEAD`
  and the binary's mtime checked together). The four defects fixed earlier in this rung are re-verified
  BYTE-IDENTICAL post-fix (`probeA`/`probeB`, the `#if`-hedge three-fixture set, the typeshadow pair, the
  `workspace-test` ShellOut fixture) — no class this session closed reopened. `smoke.sh` (148/148),
  `swift test` (884/884), `fuzz.py` (25/25), `fabrication_probe.py`, and `soundness/realworld/recall/
  recall.sh` all pass unchanged against the pinned spec commit CI uses.

  **A SEPARATE, PRE-EXISTING GAP, examined and NOT folded into this fix:** the repro's `gate --report`
  route emitted `"zeroMatch": ["pure use"]` where the scan route's `--gate-json` did not, for the
  identical `pure use` rule — flagged by the finder as possibly a §3.1 route-equality break. It is not
  one, and it is not specific to this defect: reproduced on a MINIMAL fixture with a genuinely pure
  function and no collision anywhere (`func trulyPure() { }`, policy `pure trulyPure`), the same
  divergence appears on BOTH the pre-fix and post-fix binary. The scan route resolves a `pure` rule's
  scope against every function the analysis KNOWS about (`allFns`), including pure ones; `gate --report`
  resolves it against the WRITTEN report's `functions[]`, which omits pure functions by design (they
  carry no effect to report) — so a `pure` rule over a genuinely-pure function reads as a real scope
  match on one route and a zero-match on the other, for ANY pure-scoped rule, unrelated to ambiguity or
  to this session's fix. Post-fix, the repro's OWN `pure use` divergence disappears (both routes now
  agree, because `use` is no longer pure), which is why it surfaced here at all rather than being a
  standing red in `smoke.sh`'s existing "gate --report byte-equal to scan" battery — that battery's five
  policies apparently never scope a `pure` rule onto a function that stays pure through both routes.
  Filed rather than fixed: a conformance row should assert `pure` scope-matching agrees between routes
  over a genuinely pure target, which is currently untested in either direction.

  A conformance row for THIS rung should assert the `Outer1.Config`/`Outer2.Config` collision four-way
  (or as a swift-specific case if the other three engines key differently): the effectful conformer's
  reach survives past a pure same-simple-name collision, the all-pure-collision case stays silent (no
  new `Unknown`), and a genuine per-conformer miss (a bridged/native property with an empty local
  extension) discloses `Unknown` rather than a false-precise partial edge set.

- ⚠ **A Swift MACRO was invisible, with zero disclosure — not `Unknown`, not `unanalyzed`, nothing.**
  `#urlFetch("https://danger.example.com")` (a freestanding expression macro) and `@MyBodyMacro func
  doThing() { }` (an attached macro on an apparently-empty body — the shape SwiftData `@Model`,
  `Observation`'s `@Observable`, and Swift Testing's `@Test`/`@Suite` actually take) both scanned clean
  under `deny Net`: exit 0, `policy ✓`, `functions: []`, `analyzed.count: 1`. No visitor existed for
  `MacroExpansionExprSyntax` (`#name(...)`) and no attribute handling treated a decl's own custom
  attributes as a possible attached macro, so a call reaching an arbitrary macro-injected effect read as
  though it were never there. This sat beside three siblings that were ALL already disclosed — an
  uncovered import (`invisible` + stderr), a parse failure (`unanalyzed`, fail-closed exit 2), build-only
  code (`excluded`/`peeked`) — making the macro gap the one silent exception, not a considered omission.

  A macro cannot be expanded without running its compiler plugin, out of reach for a syntax-only engine,
  so this does not attempt to resolve what a macro actually does (that would be fabrication in the
  opposite direction) — it routes the miss into the SAME disclosure vocabulary an unaddressable dispatch/
  callback already uses: `Unknown` + `unknownWhy: "macro:<name>"` (freestanding) or `"macro:@<Attr>"`
  (attached), SPEC §4. Two new visitors: `CallCollector.visit(_ node: MacroExpansionExprSyntax)` for the
  freestanding form, and a `DeclCollector`-collected `typeMacroAttrs`/`FnInfo.uppercaseAttrs` companion
  pair in `Driver.swift` for the attached form (func/init attributes were already collected for the
  `@resultBuilder` path; type-decl attributes are new). A TYPE-level attribute (`@Observable class
  Store`) is disclosed onto every member this scan already collected for that type, never a fabricated
  new unit — a type with NO collected members at all (a wholly empty `@Observable class Store { }`) has
  nothing to attach it to and stays as it already was, the same pre-existing, macro-independent blind
  spot every purely compiler-synthesized member (a memberwise init, `Equatable`'s `==`) already has here.

  THE DENYLIST IS THE HARD PART. Swift re-expressed its source-location and Objective-C interop literals
  as macros under the hood (SE-0382), so `#file`/`#line`/`#function`/`#column`/`#filePath`/`#dsohandle`/
  `#selector`/`#keyPath`/`#colorLiteral`/`#imageLiteral` parse as the identical `MacroExpansionExprSyntax`
  node a real macro does — the grammar cannot tell them apart, only the name can. The first cut of this
  list MISSED `#fileID` (SE-0274) and `#isolation` (SE-0420's `isolated (any Actor)? = #isolation`
  default), caught only by the 13-package before/after corpus diff below: swift-nio and Nimble default
  nearly every logging/assertion parameter to one of the two, and would have produced 93 and 8 hits of
  pure noise respectively. `#error`/`#warning` (this engine reads BOTH arms of every `#if` unconditionally
  — an `#else #error("…") #endif` platform stub is walked like any other code) are compile-time-only
  diagnostics and were added alongside them. Symmetrically, a LOCALLY-declared `@resultBuilder` or
  `@globalActor` type is exempted (its own existing table, or a new `globalActorTypes` one), and a small
  denylist of compiler builtins that inject no hidden behaviour (`@MainActor`, `@IBAction`, `@NSManaged`,
  …) is carved out on the same denylist-over-allowlist rule the rest of this engine uses: prove a name
  SAFE, never trust an unproven one.

  THE ONE REGRESSION CAUGHT BEFORE IT SHIPPED: a freestanding macro WITH a trailing closure (`#Preview {
  … }`) was already caught concretely — the closure body is ordinary Swift the existing
  `ClosureExprSyntax` visitor walks regardless of what contains it — and the first cut of this fix added
  `Unknown` right beside that concrete catch anyway, on every such node, unconditionally. Gated the
  disclosure on `node.trailingClosure == nil && node.additionalTrailingClosures.isEmpty`; a macro with a
  trailing closure now contributes exactly what its closure body does and nothing else, matching the
  brief's own framing precisely: "turning that into `Unknown` would be a regression from precise to
  vague."

  FALSIFIED both fixtures red before (`functions: []`) / disclosing after (`unresolved: true`,
  `unknownWhy: ["macro:urlFetch"]` / `["macro:@MyBodyMacro"]`), with `analyzed.count` unchanged in both.
  CONTROLS, all held: a name-alike non-macro (`func urlFetch(_ s: String) -> String`, `struct
  Observable`) gains nothing; a local effectful `@resultBuilder` still resolves concretely (`inferred:
  ["Net"]`, no `Unknown`); a local `@globalActor` and the builtin `@MainActor` are silent; `#file`/
  `#line`/`#function` defaults are silent. Before/after diff across all 13 real packages at
  `corpus2-swift/repos/` (Alamofire, CryptoSwift, Nimble, PromiseKit, Quick, ReactiveSwift, RxSwift,
  swift-algorithms, swift-collections, swift-nio, swift-syntax, SwiftyJSON, Swinject): every one is
  **BYTE-IDENTICAL** post-fix — none of their own top-level-scanned trees exercises a macro this fix's
  denylist doesn't already explain (real macro USAGE in this corpus lives inside nested packages a root
  scan does not cross, e.g. `swift-syntax/Examples`, its own separate `Package.swift`). Scanning that
  nested package directly confirms the mechanism end-to-end on real, macro-heavy code with zero
  fabrication: `analyzed.count` unchanged (104, identical digest), 0 → 10 macro-disclosed functions
  (`@Observable`, `@DictionaryStorage`, a generic `@MyOptionSet<UInt8>`, and five distinct freestanding
  macros including custom `#Line`/`#Column`/`#FileID`/`#FilePath` examples that are deliberately
  NOT the lowercase compiler builtins), every one carrying `inferred: ["Unknown"]` / `direct: ["Unknown"]`
  and nothing else. `swift test` (884/884), `smoke.sh` (148/148), `fuzz.py` (25/25), and
  `ci/self-gate.sh` (108 Unknown, unchanged) all pass unmoved.

  RESIDUAL, named plainly: a type carrying an attached macro attribute with ZERO collected members
  (declared, not used, in these fixtures) produces no disclosure — there is nothing in the per-function
  report model to attach it to, and inventing a synthetic per-type unit was judged out of scope for this
  fix (the brief's instruction to reuse existing disclosure vocabulary rather than mint a new one). It is
  the same pre-existing gap every compiler-synthesized member already has here, not a new one this fix
  introduces, but a spec-level decision on whether an empty macro-decorated type needs its own disclosure
  surface is open. Also open: a capitalized decl-attribute that is an EXTERNAL (not locally-declared)
  `@resultBuilder` or `@globalActor` is indistinguishable from an attached macro at the syntax level and
  is disclosed as one — sound (never a silent miss) but imprecise; none appeared in the 13-package corpus,
  so its real-world frequency is unmeasured.

## [0.33.0] — 2026-08-26

- **MIGRATION — ⟨0.33⟩ IS NOT ADDITIVE, and the cost is measured, not estimated.** If you gate a
  **STORED** report that a pre-0.33 engine produced — committed to a repo, cached between CI jobs, or
  published by a dependency and gated downstream — expect exit 2. Measured over **32 real third-party
  projects, 67 reports, 402 report×policy pairs, all four engines**, published **0.32.1** binaries as
  the producer against **0.33** HEAD as the consumer: **202 of the 265 pairs that pass today — 76.2% —
  flip to exit 2** with the policy unchanged. It is deterministic rather than statistical: a report
  carrying any `peeked: true` class refuses **202 of 202**, a report carrying none passes **63 of 63**,
  and **26 of the 32 projects** have at least one.

  **THE REMEDY: re-scan with a 0.33 engine under the SAME policy the gate applies** — not merely *a*
  policy, which is the loose reading this rung exists to close. It discharges the cost in full:
  **265 of 265** pairs green again, no residual tax and nothing to suppress. A pipeline that scans and
  gates in ONE run under ONE policy is **unaffected** — producer and consumer are the same run, so
  `P ⊆ P` holds by construction. Nor is legitimate narrowing over-charged: **62 pairs** whose
  producer's deny set genuinely covers the gate's took **0 refusals**, and over the full cross-policy
  sweep of **918 gates**, **529 refuse correctly and none fails open**.

  **The operators this hits are the ones who followed ⟨0.32⟩'s own remedy** — *scan with the policy* —
  because that is exactly what puts a `peeked: true` class into a report. They migrated one rung ago
  and are being asked to migrate again, for a hole that remedy did not close. The wording was the
  defect and the wording is the fix. It fails **CLOSED**.

- ⚠ **`scannedUnder`: a report now records the deny set its peek was BOUNDED BY, and `gate --report` /
  `fix-gate --strict` / `unverified --strict` refuse a report whose peek answered a DIFFERENT question**
  (SPEC §2 ⟨0.33⟩, candor-java's reference commit `05dfa53`). `excluded[].peeked: true` is true only
  RELATIVE to the deny set the PRODUCER held — ⟨0.29⟩ bounds the peek to effects the policy DENIES — and
  until this rung the report never recorded what that set was. A consumer gating with a DIFFERENT deny
  set got a definite answer to a question nobody asked, and it failed OPEN on `gate --report`, the
  supply-chain route, past every ⟨0.32⟩ control because the class really was read:

      candor <tree> --policy 'deny Net'  --out A   -> exit 0, `peeked: true`, `outOfScope: []`
      candor <tree> --policy 'deny Exec'           -> exit 2   (there IS an Exec out there)
      candor gate --report A --policy 'deny Exec'  -> exit 0, `no violations`      <- the hole

  PRODUCER: `report.scannedUnder = { "deny": [ "<expanded rule>", … ] }`, set at the exact site
  `outOfScope` is set (ReportModel.swift/main.swift) from the canonical-expanded rules the peek actually
  matched with — post-alias, post-`.candor/config`, deduplicated and code-point sorted
  (`CandorCore.canonicalDenySet`, shared with `ruleUpgrade`'s source-form renderer so an operator is
  quoted and a gate compares the identical string). `pure` is a deny rule with an EMPTY effect list and
  is recorded as such — flattening to effect NAMES would let the STRICTEST policy compare equal to an
  empty set, the four-way false all-clear ⟨0.30⟩ closed on the peek one layer in. NIL (key omitted) under
  exactly `outOfScope`'s own emission rule.

  CONSUMER: `CandorCore.unaskedCrossPolicyRules` is the ONE statement of the condition, called by
  `gate --report` (GateReportCLI.swift) and by the advisory verbs' `ReportCompleteness` arming
  (FixCLI.swift's `armingUnread`, now arming BOTH the unread-class and cross-policy causes together) —
  ⟨0.24⟩'s pessimism relation has broken on this family before from a new verdict cause reaching the gate
  and not its siblings, and a second computation is how it happens again. Refusal is exit 2,
  `ok:false, incomplete:true`, naming the unasked rules and pointing at THE SAME policy — not merely *a*
  policy, which is the loose reading that produces this hole. `scannedUnder` is read as strictly as every
  other §2 signature key: a non-object, or a `deny` that is not an array of strings, impeaches the
  document rather than being read as the empty set — the fail-open direction here is the MIRROR of
  `peeked`'s (there the safe-looking coercion was "no exclusions"; here it would be "the producer held
  these rules"). An ABSENT `scannedUnder` beside `peeked: true` IS the empty set for the subset test, so
  a pre-⟨0.33⟩ report fails closed — the rung, not collateral damage.

  FOUR OVER-CHARGE CONTROLS, unit-pinned in `UnreadExclusionRouteEqualityProcessTests.swift`: the same
  policy on both routes still certifies; a consumer's rules a strict subset of the producer's still
  certifies (the reason the key is a RULE SET and not a digest — a digest can decide only equality); no
  peeked exclusions at all still certifies under a differing policy (analysed code's effect sets are
  policy-independent — only the peek was ever bounded); and a garbled `scannedUnder` cannot manufacture
  coverage.

  FALSIFIED against a mutant build with the consumer half short-circuited to `[]` (the producer still
  emitting `scannedUnder`): `cross-policy`, `pure`, `fix-gate --strict` and `unverified --strict` all
  read 0 (the fail-open, four ways) while every control cell stayed green — so the controls are not what
  moved. Restoring the real implementation reddens all four.

  **KNOWN RESIDUAL, filed rather than routed around:** conformance PART 69's swift row does not yet read
  `OK`. This engine excludes `Package.swift` itself as the `manifest` class UNCONDITIONALLY whenever any
  `deny`/`pure` rule stands (`isHarnessPath`, pre-existing and unrelated to this rung), so PART 69's
  "tree D" fixture — meant to carry NO exclusions at all, for the control-3 no-peek case — is never
  actually empty for this engine: it is a second, accidental instance of the defect fixture. The
  producer/consumer mechanism above is complete and independently verified (unit tests + a falsified
  mutant, both above); the residual is a conformance FIXTURE gap for the swift row specifically,
  recorded here because a limitation left only as a comment is the shape that stops being measured.

- **`AgentsDocDriftTests` now sees its own README's headline claim.** README.md line 3 reads
  `**The Swift implementation of [candor-spec](…) 0.32**`, and the `) ` between the word and the version
  put it outside the gate's `spec` + one-to-four-of-`[-: "]` grammar. This gate is the one the other four
  engines ported at ⟨0.32⟩ *because* it was clean through that bump — and it was clean over a claim in
  its own repo that it could not read. The grammar is now one to EIGHT of `[-: "*)\]]`, which also
  covers the ALIGNED `"spec":    "0.32"` column, and the discrimination test carries both. Falsified:
  setting README line 3 to 0.31 now fails the test naming the file and the exact text.

- **The release-configuration build now happens on `main`, not for the first time on a pushed tag.**
  Every `swift build` in `ci.yml` was a *debug* build; nothing compiled `-c release` until `release.yml`
  did, on `push: tags: ['v*']`. So `candor-swift-macos-arm64` — the artifact a user downloads, and the
  only install route that does not need a Swift toolchain — was first compiled *after* the tag existed.
  `-c release` is a different compile (whole-module optimisation, a different warning set, its own link
  step), so a failure there was discoverable only by cutting. A new `release-build` job does the release
  compile and asserts the binary's own `--version` names `main.swift`'s declared `engineVersion` —
  `release.yml`'s artifact-level assertion, one step earlier, against the constant instead of the tag
  (which is what the tag is itself checked against). It is a separate job so it cannot spend `test`'s
  20-minute hang-detector budget, and it uploads the binary. `release.yml` is unchanged and still runs
  its own tag-anchored checks.

## [0.32.1] — 2026-08-25

- Build version → 0.32.1 (`engineVersion`); no analyzer change.

- **Family build bump — this engine is unchanged, and the ⚠ convention deserves a word.** No report byte
  and no verdict moves across 0.32.1; the floor stays 0.32. The AS-EFF-005 guard will still refuse a
  0.32.0 baseline against a 0.32.1 binary, because it keys on the engine-prefixed build string rather
  than on whether behaviour happened to move — so regenerate as you would across any bump, and expect
  the regenerated baseline to be identical. The patch exists for candor-java: `native.yml`'s parity gate
  withheld the v0.32.0 native binaries after the image reported `0 functions` over a tree the jar found
  210 in, and the fixed binaries are only reachable once `ENGINE_PIN` moves — one value for the whole
  family, this engine's release tag among them.

## [0.32.0] — 2026-08-25

- **The embedded AGENTS contract drifted from `AGENTS.md` on the ⟨0.32⟩ bump.** The pass rewrote three
  spellings of the spec string in the doc and two in the embedded copy: it caught `spec-0.31` and
  `"spec": "0.31"` — the two that look like declarations — and missed `(spec 0.31)` inside a quoted
  example sentence, which looks like prose. Regenerated with `gen-agents-doc.py` rather than hand-patched,
  so the one-line diff is itself the proof nothing else had drifted. The example's halves are coherent
  again too: it read `candor-swift 0.31.0 (spec 0.32)`, a pair that has never existed.

- **`fabrication_probe.py` still asserted the pre-⟨0.32⟩ ruling on argv.** ⟨0.32⟩ deliberately charges
  `ProcessInfo.arguments`/`processName` as `Env` — argv is startup state from the same `exec` as envp, and
  candor-rust has always charged `std::env::args()` that way — but the probe's PURE list was never updated.
  It was invisible because the unit-test step failed first and every later step was skipped. The two names
  moved to the probe's CONTROL list rather than being deleted, so the row keeps teeth in the direction that
  now matters; `processIdentifier`, charged nowhere, remains the pure fixture.


- **`callers`, `impact` and `path` had NO completeness reader in the other three engines — measured
  here, and this engine's `path` already hedges.** ⟨0.28⟩ widened SPEC §2's re-disclosure MUST to *"any
  verb whose output could be read as a NEGATIVE FINDING about the code — a verdict, an empty result set,
  or a zero count"*, enumerated six verbs, and skipped these three; over a report whose `excluded` names
  a class the producing scan never opened, candor-rust, candor-ts and candor-java answered FLAT on both
  channels (and on candor-ts's MCP tools). All three are fixed there.

  **This engine ships `path` and not `callers`/`impact`**, and `path` was driven over a real scan of a
  tree with an excluded harness target: `{"effect":"Fs","fn":…,"path":[…],"incomplete":true}` at exit 0
  — the data AND the warning, already. No behaviour changes here.

  What lands is TWO ROWS. `testPathsEmptyChainCarriesTheHedgeToo` pins the arm the sibling engines had
  to be TAUGHT: `path <fn> Net` where the function reaches Fs and not Net, which answers `path: []` —
  *this function does not reach that effect*, the precise reassurance a reader asks `path` for — and it
  asserts the empty chain is PRESENT rather than merely that the key exists, because an empty result is
  exactly the answer this row has to be able to tell apart from a withheld one. Its premise (the report
  really does publish `peeked: false`) is asserted first, so a broken fixture cannot pass as a green.
  And `callers`/`impact` JOIN the surface-absence list beside `show`/`map`, so a later port cannot
  arrive carrying the defect the other three just closed.

- **`show` and `map` returned the WARNING INSTEAD OF THE ANSWER — the ⟨0.32⟩ descriptive hedge, ruled
  the other way and closed four-way.** ⟨0.28⟩ Rung A tells a verb *whose pinned shape cannot carry the
  caveat* to emit the CAVEAT DOCUMENT **instead of** its result document, and yesterday's rung armed
  that substitution on the unread-exclusion-class cause. MEASURED on a two-function crate with one
  `tests/` dir (`excluded: [{class: "non-library-target", peeked: false}]`), and reproduced in every
  engine that ships these verbs:

  ```
  show <fn> --json   ->  {"incomplete": true}      exit 0    the rows are GONE
  map       --json   ->  {"incomplete": true}      exit 0    the map is GONE
  ```

  That is approximately every no-policy scan of a crate with `tests/`, `benches/`, `examples/` or a
  `build.rs`, and of a single-file TS scan with unparsed siblings — and through candor-ts's MCP tools
  `candor_show`/`candor_map` handed the same document to an AGENT, on the edit-time channel that cannot
  ask a follow-up question.

  **RETURN THE DATA AND THE WARNING; DO NOT REPLACE THE DATA WITH THE WARNING.** Rung A's wording was
  written when the trigger was a manifest a scan had FAILED to produce — there was little result to
  lose. It is wrong once the trigger is ordinary: `show` and `map` are DESCRIPTIVE, they certify
  nothing, so there is no claim for a pessimism rule to protect and withholding the answer buys no
  soundness. The same codebase already answers this way one verb over — `gains --json` keeps its gained
  set and adds `incomplete: true` beside it — and the descriptive verbs are now consistent with it.

  **THE BOUNDARY IS WHETHER THE VERB ANSWERS `ok`, AND IT IS NOW STATED IN A COMMENT IN ALL FOUR
  ENGINES.** `gate`/`gate --report`, and `unverified`/`fix-gate`/`whatif`/`fix` under `--strict`, answer
  `ok`: they still REFUSE over these same bytes (exit 2, `ok` false on the gate and OMITTED on the
  advisory siblings), which ⟨0.24⟩ requires and conformance PARTs 62 and 67 pin. Getting the boundary
  wrong in that direction re-opens the cardinal sin, so the controls for it were written FIRST and
  confirmed green before anything moved.

  **THE SHAPE: THE RESULT NESTS, THE CAVEAT SITS AT THE ROOT.** `show` hedging is
  `{"functions": [ … ], "incomplete": true, …}`; `map` hedging is `{"modules": { … }, "incomplete":
  true, …}`. Every property Rung A cited for its own shape still holds — healthy output is untouched,
  the root type change stays LOUD (a consumer doing `for (const x of doc)` over `show` still gets a
  TypeError, not a silent zero-iteration loop), and no reserved-key convention is needed. Nesting
  `map`'s USER NAMESPACE one level down *removes* the collision the ruling deferred rather than
  re-opening it: a module literally named `incomplete` is a key of `modules`, the boolean is a key of
  the root, and neither can displace the other. Relative to the shape it replaces the change is purely
  ADDITIVE: a consumer that already handles today's hedge sees one more key.

  **CONTROLS, WRITTEN FIRST AND BOTH DIRECTIONS ASSERTED**, because the safe-looking empty value passes
  a presence check while deleting the feature: the certifying verbs still refuse over an unread class
  (exit 2, `ok` withheld); a report with nothing unread produces a document BYTE-IDENTICAL to the
  pre-change binary's on both verbs, measured by diff; the hedge still appears when it should; and the
  restored answer is asserted by ROW COUNT and NAME, not by key presence.

  **THIS ENGINE SHIPS NEITHER VERB**, so the substitution has no site here and no behaviour changed:
  its descriptive surface is `path` and `tour`, and both already merged `disclosureJSON` into their
  own document (measured: `{"reaches": [...], "incomplete": true}` at exit 0). What lands here is the
  RULING, in a comment on `mustHedge`, and a row pinning `path`/`tour` on data-beside-the-hedge plus
  the absence of `show`/`map` — so a later port cannot arrive on the shape the ruling rejects.

  GATES: swift build; swift test (855 tests, 0 failures, +1 row); ci/self-gate.sh OK. Conformance was
  NOT run — candor-spec is under concurrent edit.

- ⚠ **A verdict row could not say WHICH unit it was about — the ⟨0.32⟩ identity clause, closed.**
  SPEC §2: *"a verdict row MUST carry enough identity for a consumer to tell two units apart… the sort
  key MUST include that identity."* MEASURED, `gate --report` over two reports whose members both define
  `go` and both violate `deny Exec` — two BYTE-IDENTICAL rows, `{rule, fn, effects, detail}`, with
  nothing attributing either to a package. A reader cannot tell two broken members from one listed
  twice, and a consumer that fingerprints on name alone — candor's own SARIF action did — hides one
  finding behind the other. Names are not unique even WITHIN one report: this engine's own `#1` overload
  disambiguator exists because two `go()` declarations collapse otherwise.

  `GateViolation` gains `hash` — §2.2's join key, `<package>#<qual>` — **BESIDE `fn`, never instead of
  it**: the NAME is what a policy scope matches (`nameOf`) and what a human reads, so substituting the
  qualified form would silently stop every scoped rule matching. `GateInput` gains a `hash` map beside
  `display` rather than the row reading identity off the KEY, because the two routes disagree about what
  the key IS: `gate --report` keys by `hash` already, the scan route keys by the qualified NAME and
  qualifies it with the package it is scanning — the SAME string the report writer puts in each entry.

  **AND THE SORT KEY IS HALF THE CLAUSE.** `(rule, detail)` ties on the twins (`detail` is rendered from
  the NAME), and §3.3.1 makes the document's ORDER part of the byte-equality between the two routes.
  This engine had **no sort at all**: order came from `keys.sorted()` inside each rule loop crossed with
  policy-DECLARATION order. `writeGateVerdict` — the one writer both routes call — now sorts
  `(rule, detail, hash)`.

  **NOT ADDITIVE, stated plainly:** a new key on the violation record means a verdict document is no
  longer byte-identical to a pre-⟨0.32⟩ one. Unavoidable — the MUST is that the row carry identity, and
  no arrangement of the four existing keys does. Everything that can be additive is: every pre-existing
  key keeps its name and value, and `hash` is OMITTED when the producer has none to give (a
  hand-authored report, which §3.1 says this verb serves) — ⟨0.26⟩'s *cannot answer*, never a fabricated
  id. Route byte-equality re-measured on a real scan-then-gate pipeline: identical. Conformance PART 68
  pins it four-way; its `rev` control re-lays the same two reports under swapped file stems, so an
  engine ordering by the discovery walk fails where one ordering by identity passes.

- **`tour` said "nothing hidden" over a class the scan never opened — the ⟨0.32⟩ descriptive hedge,
  ruled and closed four-way.** Over a report whose `excluded` names a class with `peeked: false`, this
  engine, candor-rust and candor-ts printed *"candor: nothing hidden — every effect sits where its name
  says it should"* at exit 0, while candor-java hedged and named the class. **candor-java was right, and
  the ruling is now in a comment in all four engines so it is not re-litigated.**

  **IT IS A DISCLOSURE, NOT A VERDICT** — `tour` answers no `ok` and has no exit-code obligation, so
  ⟨0.24⟩'s advisory pessimism MUST does not reach it and the exit code is unchanged; the arm is on
  `mustHedge` and NOT on `isIncomplete`. What reaches it is §2 ⟨0.28⟩ (*"any verb whose output could be
  read as a negative finding about the code — a verdict, an empty result set, or a zero count"*) and
  §3.1 ⟨0.18⟩, which already forbids **that exact sentence** over a ≥⅓-Unknown graph. An unread
  exclusion class is the same ignorance by another route, and the ⅓ threshold structurally cannot see
  it: an unread unit contributes no entry, so it moves neither the numerator nor the denominator. The
  argument this file used to carry — *"they take no `--policy`, so there is no question whose answer
  could depend on the unread code"* — was the wrong way round: a verb with no policy is asking the
  WIDEST question there is, the whole effect surface.

  **AND WIRING IT SURFACED A REAL ONE IN THE ARMING.** `armingUnread` only SET a flag where candor-rust
  CLEARS the list, so the moment `mustHedge` read `unread` directly a `forbid`-only run began answering
  `incomplete: true` on `fix-gate`/`unverified` — hedging exactly the allowlist run that function exists
  to leave alone. Caught by `UnreadExclusionAdvisorySiblingTests`' own no-deny-rule control; the list is
  now cleared, not merely left unarmed. Two prose defects fell out with it: the note's head clause was
  built from the three MANIFEST rows alone, so a report whose ONLY cause was `outOfScope` or an unread
  class produced *"declare 0 unit(s) candor could not analyze"* — a hedge naming a cause it does not
  have, which this family rates worse than a missing one — and the tail would have claimed
  `gate --report` exits 2 with no policy in force to say it under. Both now have their own sentence.
  `privacy-manifest`'s "complete report" control was never complete in the ⟨0.32⟩ sense (an SPM tree
  always excludes `Package.swift`); its fixture now says so, and gains the opposite arm.

- **CI was green against the WRONG CONTRACT: the candor-spec pin was 797 commits stale.** Both workflows
  clone candor-spec and check out a fixed commit — `ci.yml`'s `CANDOR_SPEC_PIN` and a LITERAL in
  `release.yml` — and both sat at `eccfac71`, which predates every ⟨0.32⟩ commit. `smoke.sh` reads its
  oracle out of that sibling checkout, so every push and every PR went green while asking the ⟨0.29⟩-era
  questions, and the rung's own rows were never run. A stale pin is not a conservative default: it is a
  check that reports on a contract nobody is shipping. Both moved to `3c643e5` (the ⟨0.32⟩ carve-out
  commit, spec HEAD), and `smoke.sh` was run against it here first — 148 passed, 0 failed.

  The two spellings are the reason it drifted: a workflow-level `env:` in `ci.yml` does not reach
  `release.yml`, so the release lane could certify against an older contract than the PR lane that
  approved the change. Both now carry a comment saying they move together, and the weekly `spec-head`
  lane stays what it always was — the early warning that HEAD has moved past the pin, which only works if
  someone reads it. The pin is what the gate enforces.

- **⚠ ⟨0.32⟩ `gate --report` CERTIFIED CODE NOBODY HAD READ — the unread-class rule was keyed on the
  PRODUCER'S HISTORY instead of the question being asked.** The ⟨0.32⟩ rule ("a class this scan did not
  READ makes the verdict INCOMPLETE") carved out the no-peek case by requiring `outOfScope` to be
  PRESENT on the report. ⟨0.29⟩ omits that key when the producing scan carried no policy — which is
  exactly the report a CI publishes when it scans in one job and gates the artifact in another — so the
  whole rule was skipped in the case it exists for. **MEASURED on an ordinary SPM tree whose test helper
  spawns `/bin/sh`: `candor-swift <dir> --policy 'deny Exec'` exits 2 naming the helper, while
  `candor-swift gate --report N --policy 'deny Exec'` over a bare `--out N` of the same tree answered
  exit 0, `{"ok": true}`, `policy ✓`.**

  The carve-out is now the one the rule is about: **whether the hole matters is decided by the policy in
  force NOW, not by the producer's history.** From a report the two causes of `peeked: false` — "opened
  it and could not read it" and "never asked" — are indistinguishable, because they leave the identical
  hole, and ⟨0.21⟩ licenses a purity claim only over units the scan JUDGED. `excluded` is mandatory from
  ⟨0.29⟩ (SPEC §2.2), so a no-policy report is a current producer stating it never opened those files.
  What survives is the condition on the QUESTION — only a `deny`/`pure` rule's answer depends on code
  outside the scan's scope — applied ONCE to the value, because that same list feeds both `incomplete`/
  `ok` in the verdict document and the exit code. `pure` counts: it is a deny rule with an EMPTY effect
  list, so an implementation flattening rules into effect NAMES would silently disarm the strictest
  policy the grammar has. Matches candor-rust `ab505c0` and candor-ts `9f22581`; conformance PART 62's
  swift row now MATCHes four-way.

  `excluded` also joins the strictly-read §2 keys, and its two flags are read on the NUMBER'S OWN TYPE
  TAG rather than through `as? Bool`: Foundation bridges the integer `1` to a number that cast accepts,
  so `"peeked": 1` would have read as "opened" and `"judgedElsewhere": 1` would have granted the
  carve-out that suppresses the refusal. This engine has already shipped one live defect through that
  same bridge (`analyzed: {count: true}` reading as JUDGED). A present-but-unreadable flag is now a
  refusal NAMING the key; an ABSENT `excluded` (a pre-⟨0.29⟩ producer) still certifies.

- **⚠ ⟨0.32⟩ …AND THE ADVISORY SIBLINGS STILL CERTIFIED (SPEC §3.2).** With the gate fixed,
  `fix-gate --strict` and `unverified --strict` answered exit 0 `{"ok": true}` over the very report
  `gate --report` refuses at exit 2 — and those documents are the agent-facing half of this tool. §3.2
  allows an advisory verb to be LESS certain than the gate, never MORE. ⟨0.30⟩'s half of the same rung
  already reached these verbs; closing a cause on the gate and not on its siblings is how that half
  drifted first. The condition is applied in ONE place against the run's own policy, and an unread class
  is deliberately not an unconditional arm: it rides almost every no-policy report, and a verb that
  hedged on every run would teach its reader to skip the hedge.

- **⚠ ⟨0.30⟩ AN ALIAS IN ONE POLICY RULE SWITCHED OFF THE DISCLOSURE FOR EVERY OTHER RULE — a strictly
  STRONGER policy answered WEAKER.** The ⟨0.30⟩ peek re-parses the policy file for itself and did so with
  no alias vocabulary, so a `deny Unknown[corp]` line written against a `.candor/config` `unknown-alias`
  was an unrecognised class token to that read — a ⟨0.24⟩ policy error — and the peek drops its ENTIRE
  rule set on any such error (⟨0.29⟩: a refused policy must not claim a look taken against rules that
  never stood). **MEASURED on an SPM tree whose test helper spawns `/bin/sh`: `deny Exec` exits 2 naming
  the helper; `deny Exec` + `deny Unknown[corp]` exits 0 saying nothing, with every excluded class left
  `peeked: false`.** Every rule of the second policy is a rule of the first, so `Reject` being
  upward-closed (PAPER3 Lemma 2) makes exit 0 there a contradiction rather than a judgement call.

  It stayed quiet because the GATE was never wrong — the gate's own parse carries the vocabulary and
  expanded `corp` correctly — so adding a rule deleted the disclosure belonging to a DIFFERENT rule that
  was never in doubt, and nothing read the `peeked: false` it left behind. The vocabulary now travels
  with the POLICY that uses it on both reads (the ⟨0.24⟩ anchoring ruling), so the gate and the
  disclosure apply one rule the same way — §6.2's requirement, which was being honoured on the rule's
  SHAPE since ⟨0.30⟩ and missed on its WORDS.

- **⚠ ⟨0.32⟩ SILENT UNDER-REPORT: six capabilities were charged at one spelling and PURE at their twin.**
  Foundation ships most process/filesystem/clock capabilities twice — a receiver-rooted spelling and a
  C-era FREE FUNCTION doing exactly the same thing — and this engine modelled the two in SEPARATE tables
  (`kappaMember`/`kappaPropertyRead` keyed on a receiver root, `kappaFree` keyed on a bare name) with
  nothing making them agree. Measured, one fixture per pair, `ABSENT` being the ⟨0.21⟩ purity claim:

  | free spelling | | member twin | |
  |---|---|---|---|
  | `ProcessInfo.processInfo.arguments` | ABSENT | `CommandLine.arguments` | `Env` |
  | `NSHomeDirectory()` / `NSHomeDirectoryForUser(_:)` | ABSENT | `FileManager…homeDirectoryForCurrentUser` | `Fs` |
  | `NSTemporaryDirectory()` | ABSENT | `FileManager…temporaryDirectory` | `Fs` |
  | `NSSearchPathForDirectoriesInDomains(…)` | ABSENT | `FileManager…urls(for:in:)` | `Fs` |
  | `NSUserName()` / `NSFullUserName()` | ABSENT | `ProcessInfo…hostName` | `Env` |
  | `CFAbsoluteTimeGetCurrent()` | ABSENT | `Date()` | `Clock` |
  | `gettimeofday(…)` / `clock_gettime(…)` | ABSENT | `ProcessInfo…systemUptime` | `Clock` |

  `pure <fn>` exited 0 over a function that reads argv. LIVE in firebase-ios-sdk:
  `AILog.additionalLoggingEnabled()` is `ProcessInfo.processInfo.arguments.contains(…)` and was absent
  from the report entirely.

  **THE FIX IS A TABLE, NOT SIX NAMES.** `CAPABILITY_SPELLINGS` holds one row per capability carrying
  every spelling of it, and both classifiers read that row — so a twin-family spelling has nowhere to be
  added to one of them. The hand-written cases for `Date`/`NSDate`/`CACurrentMediaTime`/
  `mach_absolute_time`/`getenv`/`setenv`/`unsetenv` moved onto the rows they twin, arity gate and all.
  Each row also carries `witnesses` — every spelling as an expression — which a standing battery scans as
  a generated fixture, asserting they all report the row's effect; the battery is CALIBRATED (a
  deliberately bogus row makes it fail and name the spelling). What it cannot catch is stated in the
  table: a capability nobody modelled in EITHER spelling, which is the coverage ledger's job.

  This is the THIRD instance of the shape in a week — `f419648` closed the argv divergence for
  `CommandLine.arguments` only, and `1f8ecd3` is "one spelling of a file read was classified, its twin
  was not".

  **A/B over 7 packages / 23 567 units, plus 42 gate cells:** **zero effects lost**, 44 units newly
  charged (43 `Env`, 1 `Fs`) from just **5 direct sources**, every one hand-traced to a real read —
  swift-syntax's `Reduce.runVerifyRoundTripInSeparateProcess` (`arguments[0]`), pollen's
  `importPatientDetailsFromHealthKit` (`NSFullUserName()`), firebase's `AILog.additionalLoggingEnabled`
  and `DevEventConsoleLogger.logEvent` (both `arguments.contains`), and firebase's
  `FileManager.temporaryDirectory(withName:)` (`NSTemporaryDirectory()`). One verdict cell moved:
  firebase `deny Fs` 391 → 392 violations, on both routes together. No exit code flipped.

- **⚠ ⟨0.32⟩ `gate --report` certified CLEAN where the scan REFUSED — a §3.1 route-equality violation,
  fail-OPEN.** The ⟨0.32⟩ unread-exclusion rule ("code this scan did not READ makes the verdict
  INCOMPLETE") landed on the scan route only: `writeGateVerdict`'s `unpeeked` parameter is defaulted, the
  scan route passed it and `gate --report` silently took the default. The evidence was already on the
  wire the whole time — `excluded[].peeked == false` rides the report both routes read. **Measured on
  swift-syntax under `deny Net`: scan exit 2 `{"ok":false,"incomplete":true}` against gate exit 0
  `{"ok":true}`** — and the gate route is the one a CI runs against a published report. The rung shipped
  with no test on either route, so nothing in the suite could see it.

  `gate --report` now reads `excluded` off the document and applies the SAME two conjuncts the producer
  applies: the producer's `judgedElsewhere` carve-out for a derived copy of already-judged code, and —
  the subtle one — the rule fires only if the peek RAN. `peeked: false` has two causes and only one
  licenses a refusal: "opened those files and could not read them", versus "no peek ran, because no
  policy was configured". ⟨0.29⟩ already separates them in the `outOfScope` key (OMITTED when nothing was
  asked, present-and-empty when the peek came back clean), which is the same conjunct candor-java
  (`scanWasAsked`) and candor-rust (`KeyRead::Present`) apply on their report routes. Without it every
  no-policy and every pre-⟨0.30⟩ report would exit 2 on contact. Four of the nine new rows are
  over-charge controls for exactly that.

  **A/B over 7 real packages × `deny Exec`/`deny Net`/`deny Fs` × both routes (42 cells):** route-equality
  violations 2 → 0, verdict documents byte-equal 19/21 → **21/21**, and not one scan-route cell moved.
  The second of the two was invisible to an exit-code comparison — swift-syntax under `deny Exec` agreed
  at exit 1 while the gate route's document omitted `incomplete` — which is why §3.1 makes BYTE-equality
  the acceptance test and this fix is measured against it.

  Also on this route: `candor-swift: policy ✓` was printed ABOVE the exit-2 arms, so every incomplete
  verdict led with a green tick and contradicted itself one line later. The scan route moved its own tick
  below its arms at ⟨0.30⟩; this one had kept the old position. Pinned on all three causes, with a
  clean-gate control.

- **⚠ ⟨0.32⟩ One `extension Process` anywhere in a package zeroed the `Process()` CONSTRUCTOR,
  package-wide.** The free-call κ ctor arms fenced on `localTypes`, which is filled from EXTENSIONS as
  well as declarations, so extending a platform type made its constructor read as project code
  everywhere. The member-call path has fenced on `declaredTypes` since the ShellOut cardinal-sin, so the
  two paths answered the same question differently — the sibling-route shape. Measured on real code:
  firebase-ios-sdk has four `extension Date` blocks and reported NO `Clock` anywhere in the package —
  38 units, each with a plain `Date()` in its body; swift-protobuf has one `extension FileHandle`, and
  `FileHandle(forWritingAtPath:)` — a real file OPEN for writing — read pure in three units. All four
  ctor families (κ, capture, bonjour, EventKit) now take the `declaredTypes` fence.

  **The obvious fix is a regression and ⟨0.32⟩ measured that too**: swapping the fence drops the local
  call edge an extension `convenience init` needs, and 91 firebase units LOST a true `Env` through it.
  This charges κ *and* keeps the edge, by emitting the same `Call` the fall-through arm would have
  emitted for exactly the set it used to serve — so the delta is ADDITIVE BY CONSTRUCTION, not by hope.
  The convenience-init case is a control row, not an afterthought.

  **A/B over ~23 900 units × `deny Exec`/`deny Net`/`deny Fs`**: zero verdict flips, **zero effects
  lost**, 41 units newly charged — 38 `Clock` (firebase) and 3 `Fs` (swift-protobuf), every one
  hand-traced to a real receiver, and 5 of them newly PRESENT in the report at all. swift-syntax's
  `ProcessRunner.init` does not move: ⟨0.32⟩ already charged it `Exec` through the configuration half,
  so the construction charge lands inside an effect set it already had — the null explained, not assumed.

- **⚠ ⟨0.32⟩ A module-qualified `Data`/`String` content read was silent — the one free-name family the
  spelling rule did not reach.** ⟨0.32⟩ made a module qualifier a SPELLING for the κ table and the three
  privacy ctor families, but the `Data`/`String(contentsOf:|contentsOfFile:)` arm was keyed on the callee
  NODE rather than on a name, so it kept answering one spelling: `Foundation.Data(contentsOf: u)` reported
  `Clock` alone where `Data(contentsOf: u)` disclosed `Unknown`, `Foundation.String(contentsOfFile: p)`
  lost `Fs` — and with it a `deny Fs` verdict, which passed at exit 0 over a module-qualified config read
  — and `Foundation.Data(contentsOf: URL(string: "https://…")!)` lost `Net`. The arm is now a FUNCTION
  both spellings call, so the two cannot answer differently about the same program, and the parity is
  gated as a LOOP over every classified ctor spelling rather than as one row.

  Extracting it surfaced a FABRICATION in the same arm, closed here: it was the only free-name family
  applying no local-shadow guard at all, so a project's own `struct Data { init(contentsOfFile:) }` was
  charged `Fs` and its `init(contentsOf:)` acquired an `Unknown`. It now takes the `declaredTypes` fence
  every κ family uses — an extension of Foundation's `Data` still does NOT shadow — and the qualified
  spelling is the escape hatch a package that declares its own `Data` uses to reach Foundation's.

  **A/B over ~23 900 units × `deny Exec`/`deny Net`/`deny Fs`** (firebase-ios-sdk, swift-syntax,
  swift-protobuf, pollen, promises, 22 flutterfire plugin targets, this engine's own Sources): zero
  verdict flips, zero effects lost, zero gained — the corpus holds 109 bare content reads and NOT ONE
  module-qualified one, so it measures the absence of a regression, not the value of the fix, and is
  reported that way. Filed residual: `declaredTypes` is keyed on the simple name and is package-wide, so
  a NESTED or `fileprivate` declaration shadows further than Swift's own resolution (swift-syntax has a
  `fileprivate enum Data`). Measured at ⟨0.32⟩ HEAD, a nested `fileprivate enum Pipe` already silenced
  `Pipe()` the same way — this arm joins the existing fence rather than inventing one.

- **⚠ ⟨0.32⟩ `Exec` charged construction and an enumerated list of launch verbs — everything between
  them read pure.** Two silent under-reports on the subprocess surface, both required by SPEC §1 ⟨0.32⟩
  and pinned by conformance PART 66, whose swift `configured` cell was measured-absent for exactly this:

  **CONFIGURING a received invocation was charged nowhere.** `func arm(_ t: Process, _ argv: [String])
  { t.arguments = argv }` reported NO effect at all — absent from `functions`, which under ⟨0.21⟩ is a
  positive purity claim — and a tree whose only subprocess contact was that one property write passed
  `deny Exec` at **exit 0**. An invocation object carries its own payload and travels fully armed, so
  splitting build from launch across two functions must not make the builder invisible. This is
  candor-java's PART 66 finding from the opposite end and it has the same cause: an allowlist
  under-reports every verb nobody enumerated. Now stated as the DENYLIST the clause requires — a proven
  `Process` handle is `Exec` for every member and every property WRITE, with the Object protocol carved
  out by name, `environment` REDIRECTED to `Env` (java's ruling on `ProcessBuilder.environment()`), and
  the read-back carve-out expressed as the ACCESS DIRECTION, which is Swift's equivalent of java's
  descriptor key: a property get and its setter share one name, so `let a = t.arguments` arms nothing
  and is not charged. `suspend`/`resume` — live-child control verbs simply missing from the old list —
  come with it.

  **A QUALIFIED SPELLING of the same constructor was invisible.** `Foundation.Process()` reported
  nothing where the bare `Process()` reported `Exec`, and the loss compounded: the unclassified ctor
  left `let t = Foundation.Process()` untyped, so the `try t.run()` beneath it was silent too. A module
  qualifier is a SPELLING, so it now resolves to the bare name for every κ constructor (asserted on
  `Process`, `Date`, `UUID`, `FileHandle`, and on a ctor κ does not know, which stays pure), gated on
  the qualifier being a module THIS FILE imports that the project does not itself define — under
  `@testable import App`, `App.Process()` is the project's type, not Foundation's.

  Over-charge controls written FIRST and green before AND after: a project-local `class Process` gains
  nothing (effects and verdict), a read-back-only function stays `Clock`, `URLRequest`'s property
  writes stay pure (an option builder's resource arrives at the terminal verb, the boundary §1 ⟨0.32⟩
  draws), and every control carries a clock marker so "absent" cannot pass a control that asked
  nothing. **A/B over ~23 200 units of real Swift** (firebase-ios-sdk, swift-syntax, swift-protobuf,
  pollen, promises, flutterfire, GoogleDataTransport) **× `deny Exec` / `deny Net` / `deny Fs`: zero
  verdict flips, zero effects lost, ONE unit newly charged** — swift-syntax's `ProcessRunner.init`,
  which assembles an executable URL, argv and environment for its class to launch later, and is exactly
  the shape the rung exists for. The null is explained rather than assumed: in this corpus every other
  function that configures a `Process` also constructs or launches one in the same body.

  RESIDUALS, measured and filed rather than left implicit. An arming-only function reports `Exec` with
  no `cmds`, so `allow Exec <list>` fails CLOSED on it (the surface is recorded at the launching verb).
  And the A/B surfaced a separate, older hole, now pinned as an expected-failure ratchet: an `extension
  Process` anywhere in the target zeroes the `Process()` CONSTRUCTOR target-wide, because the free-call
  κ path shadows on `localTypes` where the member path shadows on `declaredTypes`. Its obvious fix was
  A/B'd and REVERTED — it drops the local call edge an extension `convenience init` needs, and 91
  firebase units lost a true `Env` through it.

- **⚠ ⟨0.32⟩ A protocol-typed receiver silently answered half a protocol's member space.** A protocol has
  two kinds of member — REQUIREMENTS, whose witness belongs to a conformer, and EXTENSION-PROVIDED
  members, which have a body of their own — and two lookup paths each covered one kind. Which path a call
  took was decided by something orthogonal to the question: `visit(ExtensionDeclSyntax)` calls `pushType`
  on whatever it extends, so declaring ANY `extension P` put `P` into the CONCRETE-type index, and a
  `P`-typed field or local then resolved through the concrete path — which answers provided members and
  drops requirements, because a requirement has no body to name. A parameter receiver took the CHA path,
  the mirror image: requirements resolved, provided members were dropped by a requirement-only gate.

  So the dependency-injection seam that is the whole reason protocols exist read PURE. Measured on a
  `protocol Deployer` / `LiveDeployer` running `Process()`: `service.deploy(tag)` through a
  `let deployer: Deployer` field certified pure, and a `deny Exec` gate scoped at that service exited 0.
  Every protocol-extension fixture in the suite typed its receiver as the CONCRETE conforming type, which
  is why 794 tests were green over it. Both halves now resolve from one member space, whatever binder the
  receiver came from and whether or not the protocol has an extension.

  Measured on real Swift (firebase-ios-sdk, swift-syntax, swift-protobuf, a 99-file first-party app,
  ~22 000 units): 14 units gained a true `Fs` — firebase's `HeartbeatStorage` reaches disk through a
  `private let storage: any Storage` seam whose `FileStorage.read` is `Data(contentsOf:)` — and 3 gained
  a true `Env` through swift-syntax's `PluginProvider` seam. 440 units gained a disclosed `Unknown`,
  every one of them a dispatch whose conformer set is genuinely past the ≤12 bound (301 are
  `SyntaxProtocol._syntaxNode`, 145 conformers); those sites previously answered with silence.

- **⚠ ⟨0.32⟩ A base-class receiver never unioned the subclass overrides.** `a.run()` where `a: ABase`
  runs `ABase.run` OR any subclass's `override func run()`, and only the first was edged — so an
  effectful override reached through a base-typed receiver read silent-pure. The hierarchy that names the
  overrides was already recorded and already published in the `.hierarchy.json` sidecar; the dispatch
  site simply never consulted it, and the arm that does exactly this query for a base declared in a
  chained DEPENDENCY had no counterpart for a base declared here. Precise-or-nothing and additive: only
  real `<subclass>.<member>` units are edged, so a member no subclass overrides contributes nothing, and
  the `STD_PURE_PROTOCOLS` / raw-value-enum carve-outs that keep `Codable`- and `String`-typed receivers
  out of CHA apply unchanged.

- **⚠ ⟨0.32⟩ The AS-EFF-005 baseline guard joined priors on the bare `fn`, never on `hash`.** `fn` is a
  qualified name; `hash` is the §2 `<package>#<qualified>` key. The guard used neither the hash nor the
  package, so a baseline recorded from an UNRELATED package answered for this one wherever a name
  coincided — and `Logger.log`, `Client.send`, `Store.save` are names every Swift package spells.
  Measured: a `Svc.kick` that gained `Exec` exited 1 against its own baseline and exited 0, with no note
  at all, against another package's. A ratchet that silently stops ratcheting is the gateless-green
  class. The join keys on `<package>#<fn>` now; a stderr note names a package mismatch so a wave of
  AS-EFF-005 on a mispointed baseline explains itself. Deliberately a disclosure and not an exit-2
  refusal: for a target with no `Package.swift` the package name is the target's last path component, so
  a refusal there would be invented out of a path spelling rather than out of evidence about the code.


- **⟨0.32⟩ A refusal records itself beside the reports it would have written.** Measured in this engine
  before the fix: scan green, add a denied effect, refuse with an unknown flag, and
  `candor-swift gate --report .` answered **exit 0** over the previous run's bytes. The refusal now writes
  `<prefix>.refused.json`, which overwrites nothing — the report is byte-untouched across it — and the
  gate declines to certify until a completing run clears it.

  Arming that prefix is not the fix, and this engine's own armer says why: its first version overwrote a
  `.candor/report.<pkg>.Swift.json` with a placeholder, and committed reports are a pattern this project
  recommends.

  **The refusal funnel is guarded here, which the port had to discover.** `refuseGateAndExit` is only
  called on the unknown-flag path when a verdict sink already exists, so the commonest shape of all — an
  unknown flag with no `--gate-json` — exits elsewhere. Writing the marker only in the funnel produced
  none for exactly the case the rung exists for.

## [0.31.0] — 2026-08-20

- **The unevaluable-target refusal now names a remedy.** §3.3(d) makes it a MUST, and this engine printed
  only `no Swift sources under <path>` — accurate, and silent about what to do. The remedy travels inside
  the refusal string so the `--gate-json` document carries it too: whoever reads that document is exactly
  whoever cannot go and look at stderr.

- **⟨0.31⟩ `netPartners` — the ambient config that moved a verdict is named in it.** Under
  `deny Net[unknown-host]`, a call to `partner.example` exits 1; adding `net-partner partner.example` to an
  ambient `.candor/config` exits 0, and nothing named the file, its path, or the host. The report envelope
  now carries `netPartners: { config, hosts }` — which config declared partners and which of them
  **participated** — and both `scan --policy` and `gate --report` put the list of those records in the
  verdict. Verified byte-equal. Additive: no declaration, or one that never matched, carries the key
  nowhere.

  `partnerFor` is extracted as the single matcher and `netDestClass` calls it, so the disclosure asks the
  same function the decision asks. The path comes from the same discovery walk the partners were read
  through. `gate --report` **copies** the producer's record rather than recomputing it — that route has no
  target to anchor `net-partner` at, and re-classifying through the consumer's own config would make a
  verdict depend on the reader's working directory.

- **A refusal produces no report** — same defect and same fix as candor-ts (see its changelog). The clean
  case exited 2 while `--gate-json` said `ok: true`; the refusal now happens straight after the peek,
  before any envelope exists, because §3.1 binds any report a scan produced. Pinned by PART 56.

- **⚠ A target with no analyzable sources now still reads what it excluded.** A package whose only Swift
  lives in a TEST target answered `no Swift sources`, exit 2, and named nothing — while candor-rust, over
  the analogous shape, reached its peek and named the function. Found in candor-ts first, on the published
  artifact, and present here identically. When a policy is configured and there are excluded files to
  read, the run continues to the peek; **the refusal does not move**, it becomes a third exit-2 arm beside
  the ⟨0.21⟩ unanalyzed and ⟨0.30⟩ out-of-scope causes. Verdicts unchanged — exit 2 before, exit 2 after.
  candor-java's empty-class-directory case is not analogous (a class directory has nothing to peek, which
  is why java flipped 0 of 14 packages at ⟨0.30⟩).

## [0.30.0] — 2026-08-19

- **Spec floor 0.30.** The declaration this build emits as `candor.spec` moves with the family; see
  candor-spec's changelog for the rung.

### ⚠ ⟨0.30⟩ VERDICT-AFFECTING — a gate that was GREEN can now exit 2

**What changed.** When a policy is configured, candor "peeks": it reads the files the scan itself
excluded (test files, build scripts, archives under the root, files outside the build's program) and
reports any that perform an effect the policy DENIES. Until now that block was disclosure only — ⟨0.29⟩
required the exit code to stay exactly what it would have been without it. **It no longer does.** A
non-empty `outOfScope` now makes the verdict `ok: false`, `incomplete: true`, **exit 2**.

**Why.** The ⟨0.29⟩ rule assumed the peek surfaces UNCERTAINTY, which a gate may reasonably decline to
act on. Measured on published 0.29.1, it does not: it resolves a CONCRETE denied effect and names the
function. Under `deny Net`, `axios` had **37 functions the engine had concluded perform Net** — printed,
per function — and still exited 0 with `policy ✓`. (`axios` ships 5 real `.ts` files, every one a type
test, against 160 `.js` implementation files.) Also measured: `node-fetch` 15, `ky` 9, `execa` 9, `zx` 3,
`ofetch` 1. An engine that concludes a function performs the denied effect, prints that conclusion, and
then certifies the tree is committing the cardinal sin holding its own evidence.

**Exit 2, not exit 1.** These functions are never reported as `violations` and never appear in
`functions`: the gate did not JUDGE them, so claiming a violation would be false in the other direction.
Exit 2 says *I could not see enough of this tree to answer*, reusing the `{ok:false, incomplete:true}`
vocabulary ⟨0.21⟩ already defines. A real violation (exit 1) still dominates.

**What does NOT change.** The block is bounded to effects your policy DENIES, so the trigger is never
"you excluded something" but "you excluded something that does the thing you forbade". Across 27 real
packages this flips 6 and leaves 14 green — every one of those with an empty peek, because the scan read
them in full. **Measured more broadly since:** across 37 real projects and 4 realistic policies
(`deny Net`/`Exec`/`Fs`, `pure`), **16 flip at least one gate**; of 96 gates green under 0.29.1, **31 now
exit 2**. Verified by reading the named code, **29 of those 31 are genuine** — serde's `build.rs` running
`rustc`, clap's completion tests spawning shells, alamofire launching `/usr/bin/leaks`, axios's 160 unread
`.js` files. **Jar and class-directory targets are unaffected**: java flipped 0 of 14, because there is
nothing under such a root to peek. A present-and-empty `outOfScope` stays exit 0. A report produced with NO policy has no
`outOfScope` key at all, and gating it stays exit 0, so pre-⟨0.30⟩ reports are unaffected on contact.

**If this turns your gate red.** Read the `⚠` lines: each names a function, its file, and the effect.
The verdict document carries the same list under `outOfScope` for machine consumers. Then one of:

- **Bring the files into the scan** so the gate judges them properly — `--include-tests` (rust) or
  `--allow-js` (ts). Expect the truth rather than a pass: axios under `--allow-js` exits 1 with 27
  genuine violations. **There is no flag for every class**: nothing brings a rust `build.rs`, a swift
  harness target, or a **ts test file** into scope — candor-ts filters test paths unconditionally and
  has no `--include-tests` — so those need one of the options below.
- **Scope the rule** so it does not reach the excluded code (`deny Exec src`) — measured working on rust
  and swift for exactly the build-script and test-target cases above.
- **Address the effect**, which is the point of the gate.

**There is no opt-out.** No flag, environment variable or config key restores the ⟨0.29⟩ behaviour. The
rung is a decision about what a green gate means, and a halfway setting would be a second meaning. If you
are not ready, the escape is the engine pin — do not upgrade yet.

**A known over-charge, stated rather than discovered.** A write to a stream or file descriptor reached
through a helper can be charged `Net`, because `tty.WriteStream` extends `net.Socket`. It accounts for 2
of the 31 measured flips (execa under `deny Net`). It predates this rung — ⟨0.30⟩ only makes it
verdict-bearing — and it is a classifier fix with its own risk, so it is being made separately rather
than folded into a release.

**The finding states what candor CONCLUDED, not what is true.** The reason string reads *"candor's
analysis reaches this effect"*, not *"the effect is real"*. For 29 of the 31 measured flips the stronger
wording would have been accurate; for the 2 above it would not, and this family rates a FALSE disclosure
worse than a missing one. A finding that asserts ground truth makes a claim the analysis cannot support.
No verdict changes, and the `did NOT judge` phrase PART 48 pins is untouched.

### Fixed — found by an adversarial review of the rung above, before release

- **A corrupt `outOfScope` key failed OPEN.** A present-but-malformed key was coerced to nothing, so
  `gate --report` answered exit 0 / `ok: true` over a report whose peek had resolved a denied effect —
  the exact fail-open coercion the strict read exists to prevent. It now refuses (exit 2), naming the key.
- **The peek used the GATE'S OWN matcher.** It had flattened the policy into a set of effect NAMES,
  which discards `Net[known-partner]`-style destination classes and rule scopes, and reads `pure` — a
  deny rule with an empty effect list meaning *every effect except Unknown* — as denying NOTHING. So the
  strictest policy silently disarmed the rung (exit 0 where `deny Exec` exits 2 on the same tree), while
  a class-filtered rule fired on hosts it does not deny. Both directions are gone.
- **`unverified --strict` and `fix-gate --strict` follow the gate.** They answered clean at exit 0 over a
  report `gate --report` refuses at 2, which breaks the standing rule that an advisory verb must never be
  less sensitive to incompleteness than the gate over the same bytes.
- **The finding text no longer contradicts the verdict** — it said "the verdict does not account for it"
  directly above the line saying the verdict is incomplete because of it.

## [0.29.1] — 2026-08-18

- **Family build bump only — no engine changes in this repo.** 0.29.1 is a WITHIN-SPEC patch cut across
  the family; the floor is unchanged at 0.29 and this engine's behaviour is identical to 0.29.0. The
  patch carries fixes in candor-ts, candor-java and candor-rust (see their changelogs) plus the Claude
  Code stop-hook work in the umbrella. Written explicitly because an EMPTY `## Unreleased` is left
  alone by the stager, and `release.sh` then falls through to "the newest non-empty section" — which
  would have published a v0.29.1 release carrying 0.29.0's notes verbatim.

## [0.29.0] — 2026-08-17

- **The `unanalyzed` summary line names the cause the report already named.** A file that reads fine and
  fails to PARSE lands in `unanalyzed` too — measured with 2000-deep parens: `source failed to parse:
  parsing has exceeded the maximum nesting level`. The stderr summary said only "could not be read",
  sending a reader to check permissions on a file whose permissions are fine. The per-entry `reason` in
  the report was right all along; this is the line a human actually sees, so it must not narrow the cause
  the report widens. Gate behaviour is unchanged and was already correct — *a gate cannot be green over
  unanalyzed code* (exit 2), against exit 0 for the shallow control.

- **⟨0.29⟩ REVIEW FIX — the `forbid`/`only` boundary disclosure was silent for an ALL-PURE dependency,
  and its comment said otherwise.** The check read `depsIndex.byKey` (entries JOINED) while the comment
  directly above it asserted "keyed on a report having been READ, not on an entry being joined" — true of
  the design, false of the line under it. A dependency whose reached functions are pure contributes no
  entry, so the disclosure was silent in exactly the case it exists for. `reportsRead` now carries the
  fact. MEASURED four-way: rust and ts warned, java and swift did not. Third stale-comment finding of this
  rung, and the first where the comment described the intended code rather than the shipped code.
- **⟨0.29⟩ `forbid`/`only` stop at the SCAN BOUNDARY, and now say so.** Both are matched over the call
  graph; a chained dependency contributes EFFECTS, not EDGES, so a function calling into a dep has an
  empty adjacency and the crossing is invisible to them. MEASURED with a dep chained:
  `only model -> util` answered `policy ✓` over a call into the dependency while a LOCAL unpermitted scope
  in the same run fired AS-EFF-011 — the rule was armed; the boundary was the gap. **Worse for `only`**,
  which asserts A reaches the listed scopes AND NOTHING ELSE — a completeness claim — and exists precisely
  because `forbid` fails open: a package that calls a third-party library is not a leaf, and the gate
  called it one. Disclosed on the advisory channel beside the verdict, the ⟨0.29⟩ `outOfScope` posture:
  say what was not judged, leave the exit code alone. Making the rules cross would need dep-report EDGES
  and would force operators to enumerate third-party scopes in an `only` list — the enumeration-that-rots
  that form was designed to escape. Silent when no dep is chained, and when the policy carries no name rule.
- **⟨0.29⟩ a malformed `net-partner` line was kept as a junk host instead of being disclosed.** The
  grammar is `net-partner <host>`; the `=` spelling an operator reaches for by habit
  (`net-partner = partner.example`) parsed as the HOST `"= partner.example"`, entered the partner set, and
  matched nothing for the rest of the run. **The direction is SAFE** — the gate stays armed, so nothing is
  certified that should not be — which is exactly why it sat unnoticed in ALL FOUR engines: the operator
  believes a partner is declared, the verdict disagrees, and no line connects the two. ⟨0.28⟩ gave POLICY
  files an `ignored` block for this shape; config files had no equivalent anywhere. Now warns and skips,
  which is the contract candor-java's own config doc already claimed for *"every other malformed line in
  this file"*. A well-formed line stays silent.
- **⟨0.29⟩ `String/Data(contentsOf: URL(string: "…")!)` proved a remote endpoint and captured no host.**
  The idiomatic Foundation one-line GET produced an EMPTY `Net` surface while
  `URLSession.shared.dataTask(with:)` on the same URL captured the host — so `allow Net <host>` could not
  be used for this shape at all and `deny Net[unknown-host]` fired on a host the classifier can plainly
  read. It failed CLOSED, so nothing was certified wrongly; the cost was the whole surface. Routed
  through `recordSurfaces` so the host, the ⟨0.13⟩ model-host refinement and the destination class all
  behave as on every other Net call — a model URL reached this way now refines to `Llm`, which was
  impossible while no host was captured. The scheme test also now reads the `contentsOf:` ARGUMENT rather
  than the whole argument list: a text search over every argument is the "literal anywhere" hazard this
  rung removed from `Fs`/`Net`/`Db`/`Exec`, and it could have let a scheme in a trailing argument decide
  the category of a URL it is not. A file URL still classifies `Fs`, and an indeterminate scheme still
  yields `Unknown`.
- **⟨0.29⟩ `gate --report`'s `allow` refusal stated a premise this rung made false.** The message said the
  AS-EFF-008 surface-completeness marker *"does not ride the report wire"*. It rides now: `incomplete` is
  published per function and declared in `resolves`. MEASURED — reports carry
  `resolves: ["fs","incomplete"]` and `incomplete: ["Fs"]` on the masked unit, and the verb still refuses.
  **Refusing remains correct** (a producer that does not declare the marker cannot be gated on, and
  answering per-report would make one engine evaluate where its siblings refuse, splitting the verb), so
  only the stated reason changes and exit 2 is unchanged. SPEC §6.2 had already corrected this same
  wording for itself in ⟨0.24⟩ — *"This clause first said the marker 'does not ride the wire', flatly.
  That is FALSE…"* — while the engines kept shipping the flat version. A user-facing message describing a
  limitation the code has since removed is worse than a stale code comment: operators read this one.
- **⟨0.29⟩ the SPEC §2 `fs` read/write direction was missing from the two Foundation file idioms.**
  `d.write(to: url)` and `s.write(toFile:)` published `fs: None`, and `Data(contentsOfFile:)` /
  `String(contentsOfFile:)` the same — while `FileManager.createFile`/`contents(atPath:)` on the same tree
  published `fs: ["write"]` / `["read"]`. Both gaps sit in carved-out branches of the collector that
  bypass the general `kappaMember` path, which has always called `fsKind`; and in both cases the
  direction is proved by the very condition that selected the branch (`isFileWrite` for the write,
  *"UNCONDITIONALLY a file read"* for the read, in that comment's own words). §2.1 `resolves` declares
  this producer computes `fs`, so a per-call gap reintroduces per-unit the absent-vs-undetermined overload
  that declaration exists to remove. candor-rust, candor-ts and candor-java were complete here, two-path
  `copy → ["read","write"]` included. No gate filters on `fs`, so no verdict moves.
- **⟨0.29⟩ ⚠ `privacy-manifest --verify` verified GREEN over an EventKit under-declaration.** A plist
  declaring only `NSCalendarsWriteOnlyAccessUsageDescription` passed against code calling
  `EKEventStore().calendars(for: .event)` — a READ, which Apple requires full access for. `privacyKind`
  already classifies EventKit's verbs and `PRIVACY_DIRECTION_KEYS` already splits Calendar's keys
  read-vs-write, but the ONLY caller of `privacyKind` was the general `kappaMember` branch, and an EventKit
  store call is handled by its own earlier branch (the one discriminating Calendar from Reminders by entity
  type). `privacy` therefore came back ABSENT and the no-direction fallback treated every key in the family
  as an acceptable alternative. Probed all three families Apple splits: Health (write over Share-only) and
  Photos (read over Add-only) correctly exit 1; Calendar was the one whose direction never arrived.

  **A code comment two hundred lines away still claimed NONE of the three were covered** — written before
  `privacy/2` shipped the direction half and never updated. It is the reason nobody re-measured: a
  limitation stated as prose reads as considered. Two comments in one file contradicted each other and
  nothing failed. The paragraph now records what was measured, family by family.
- **⟨0.29⟩ ⚠ `excluded[].peeked` claimed a read the peek had not finished.** The rung already made
  the flag an OUTCOME rather than a lookup on the exclusion class, and stopped one level short. The peek
  reuses this engine's own entry point, so it produces its own ⟨0.21⟩ `unanalyzed` manifest — and
  the parent read only `functions` and discarded it. A peeked file that FAILED TO PARSE inside the child therefore published
  `peeked: true` beside `outOfScope: []`, byte-identical to a clean peek, on ALL FOUR engines. The
  ⟨0.26⟩ partial-manifest rule failing inside the rung built to enforce it, in the same field, twice.
  The claim is withdrawn PER CLASS — a parse failure is a fact about one file — and an unread file that
  cannot be attributed to a class withdraws the claim for all of them. SPEC §2, conformance PART 52,
  calibrated in both directions: reverting the fix fails shape A, and publishing the SAFE value
  unconditionally fails the control that notices the feature has been deleted.
- **⟨0.29⟩ ⚠ `outOfScope` was published over a policy this engine REFUSES.** SPEC §2 already said
  the key must be ABSENT there — "the peek is a producer reading the policy, and it may not certify
  relative to a gate that evaluated nothing" — and the clause shipped WITH the rung while only
  candor-java implemented it. The harm is the key, not the finding: `outOfScope: []` beside an exit 2
  reads *a policy was configured, I looked at what it denies, and there is nothing*, when the look was
  taken against rules no route would honour and the denied set searched was the parser's SALVAGE of an
  unhonourable file — the silent rewriting the refusal exists to prevent, one layer down. Conformance
  PART 53, whose two controls stop an engine passing by never emitting the key (which deletes the peek)
  and by collapsing present-and-empty into absent (⟨0.27⟩ asked-and-clear vs ⟨0.26⟩ cannot-answer).
- **⟨0.29⟩ ⚠ `only` violations carry their OWN code, `AS-EFF-011`** — not `forbid`'s `AS-EFF-009`. A rule
  code is the handle a CI suppression, a dashboard link and an alert filter key on, and the two forms are
  opposite constructs: must-not-reach versus must-be-on-the-list, with opposite remedies. **The decisive
  argument is timing.** Before this rung an `AS-EFF-009` suppression meant exactly *"I have accepted a
  `forbid` crossing"*; shipping `only` under it would make every existing suppression silently begin
  muting a class of violation its author never accepted — a fail-open change to an operator's config, made
  by us and invisible to them, which is the argument `only` itself is built on turned on the tool. Free to
  fix before release, breaking after it. Pinned by PART 49, which asserts both halves: 011 present AND 009
  absent, since a row checking only the first would pass on an engine emitting both.
- **⚠ ⟨0.29⟩ THE PEEK CHILD INHERITED THE BASELINE.** The policy was cleared from all three of its
  sources; `baselinePath` arrives by the IDENTICAL env-over-config ladder (`CANDOR_BASELINE`, then the
  config's `baseline` key) and nothing cleared it — so a peek child on any baselined project ran the
  AS-EFF-005 ratchet independently over an arbitrary excluded-file subset. REPRODUCED on the exact argv
  the parent hands the child: exit 1, `[AS-EFF-005] helper gained effect { Exec } not present in the
  baseline`. Silent only because the parent never inspected the child's exit status — so the obvious
  hardening would have started silently losing every peek finding on a baselined project. The comment
  arguing that clearing at the merge point is "the one place the answer cannot be routed around" was
  right about policy's three routes and never asked whether policy was the only GATE.
- **⚠ ⟨0.29⟩ `excluded[].peeked` came from a static class table**, so a child that crashed or returned
  nothing still published it beside `outOfScope: []`. An outcome now, and the scope block is assembled
  after the peek rather than before it.
- **⟨0.29⟩ `only`'s permitted scopes match by exact segment run** — the shared prefix matcher is
  fail-CLOSED for deny/forbid and fail-OPEN for a permission. Found by review, four-way.
- **⟨0.29⟩ A 120s deadline on the peek child**, which re-parses exactly the files this engine has never
  parsed; an unbounded wait turned one pathological input into a hung scan and a hung CI job. Also:
  `parsepolicy` publishes `only` (a test pinned the three-key set and so pinned the omission in place),
  and `--peek-excluded` with no value no longer prints its refusal twice.
- **⟨0.29⟩ `resolves` now declares `incomplete`** (SPEC §2.1). An absent `incomplete` is overloaded
  between "this producer does not compute undetermined locators" and "it computed them and found none" —
  exactly the ambiguity `resolves` was built for, one field over from the `fs` case that motivated it. A
  producer that computes the surface declares it; one that does not MUST NOT, since listing it would turn
  "unimplemented" into a false "nothing undetermined". Pinned by conformance PART 50, which checks the
  declaration BEFORE reading any absence as meaningful.
- **⟨0.29⟩ `only <A> -> <B> [<C> …]` — the PERMISSION form (SPEC §6.2, AS-EFF-009).** `A` may reach `A`
  itself and the listed scopes, nothing else. **`forbid` FAILS OPEN — the dependency you forgot to
  prohibit is silently permitted — so a leaf package could only be protected by an enumeration that does
  not cover a package added tomorrow.** `only` fails SAFE. The walk STOPS at a permitted scope, `A -> A`
  is implicit, zero-match is measured on `from`, the ⟨0.28⟩ zero-rule guard counts the new kind (its own
  doc comment says a check reading a SUBSET of the kinds is the false-answer shape it exists to close),
  and a report route REFUSES it (exit 2) for a stricter reason than `forbid`'s: `only` asks whether
  EVERYTHING reached is on a list, so a report that omits a crossing turns a green into a claim of
  COMPLETENESS.
- **⟨0.29⟩ A refusal NAMES THE RULE, not a count of its kind.** `gate --report` over a `forbid`/`allow`
  policy said *"this policy has 1 `forbid` rule(s)"* — a fact about the FILE handed to a reader asking
  which LINE stopped their gate, and with two rules every row said "2". Measured family-wide on one
  fixture: rust, java and candor-ts all printed the rule text; **this engine was the only one that did
  not.** Both kinds fixed together — `allow` is the sibling no conformance row anywhere writes into a
  `.pol` file, so nothing was watching it at all. The rule now rides `why` itself rather than a caller's
  prefix, so a channel added later cannot lose it. Pinned by the strengthened PART 47 row.
- **⟨0.29⟩ ⚠ The report declares what the scan chose not to open, and READS it.** `analyzed.count` is
  a NUMERATOR; the file selection that produced it appeared nowhere, so a consumer could not tell
  whether the answer was to the question they asked. Measured on this engine 2026-08-15: `deny Exec`
  over a package whose `Tests/Helper.swift` runs `Process().run()` answered `policy ✓`, exit 0, with
  nothing on stderr and no key in the report. Two halves, per candor-spec/FILE-SET-DESIGN.md §5.2:
  - `excluded` — one entry per class (`manifest`, `harness-target`, `test-source`,
    `outside-the-target-closure`, `build-output`) with a count and the engine's own reason. Classes
    with counts, never file lists: `.build/` is unbounded, and a gate that prints thousands of paths is
    one people scroll past. ALWAYS emitted, `[]` included — ⟨0.27⟩ makes a zero-match a positive
    statement, and ⟨0.26⟩ makes an absent key mean "this producer cannot answer".
  - `outOfScope` — THE PEEK. The excluded files are read, and an effect the policy DENIES in one of
    them is reported as its own kind. The verdict does not move: exit unchanged, `violations`
    untouched, the function absent from `functions`. A file the gate declined to judge must not decide
    an exit code. Policy-SCOPED (no policy ⇒ the key is absent, because nothing was asked) and BOUNDED
    by the policy (`deny Net` says nothing about an `Exec` in your test tree) — which is what keeps it
    quiet enough to be worth reading.

  A CHILD `candor-swift` over the parent's own excluded list, not a second analysis path. candor-rust
  recurses into `scan_one`; this engine's scan is top-level code rather than a callable function, so
  "same classifier, different file set" comes from the same BINARY. A bespoke pass would be a second
  opinion, and a drifted second opinion reported as a warning is worse than no warning. The child is
  handed the parent's list rather than re-deriving it (`--target` prunes far below the walk), gets no
  policy from flag, env or config, and a peek that cannot run leaves `[]` rather than failing the gate.
  `.build/` is counted and deliberately NOT peeked: other people's tests are not a finding about your
  project. The self-gate's subprocess inventory moves 2 → 3, with the justification recorded in it.
- **⟨0.29⟩ `unverified` and `fix-gate` certified over a policy the gate had refused.** Both hand
  `pol.deny` to the core, so `forbid`/`allow` were dropped at the call boundary and a `forbid`-only
  policy produced `{"ok": true, …}` at exit 0 — a certification relative to a gate that evaluated
  nothing. SPEC §3.1's answerability MUST binds every verb reading a §2 report, not the gate alone.
  Measured four-way: candor-java disclosed and withheld `ok`; rust, ts and swift did not. The gate's
  inline refusal block is now `wholePolicyRefusals()` and shared. `--strict` reaches exit 2 on all four.
  Pinned by conformance PART 47.
- **A test was pinning this engine's divergence from the reference.**
  `testAnAllowOnlyPolicyIsNotZeroRule` asserted `ok` was PRESENT for an `allow`-only policy — but §3.1
  names `allow` unanswerable from a report, and candor-java has always withheld `ok` there. The row's
  original point (an `allow`-only policy is not the zero-rule case) is kept; what it asserts about the
  answer has moved to the correct one.

## [0.28.2] — 2026-08-15

_A cardinal-sin fix. 0.28.1's body-less-declaration pass reopened, in two shapes, the hole it was
written to close — both found by a max-effort review of that patch, both live on npm and crates.io
until this release. The spec floor is unchanged at 0.28._

- **The self-gate's exit-2 branch is gated on the Exec verdict.** It fired before the subprocess check
  was reported, so an ESTABLISHED violation was announced as "could not evaluate" and the FAILED line
  below it was unreachable — the could-not-evaluate collapse this release fixed, inverted.

- **Version-aligned only, no functional change.** The cardinal-sin fix this release carries is in
  candor-ts; `release-preflight` [4] requires every engine's build version to agree, so this arm
  moves with the family. The spec floor is unchanged at 0.28.

## [0.28.1] — 2026-08-15

_Post-release review fixes. 0.28.0 shipped, then a high-effort review of that work found
defects in it — three of them a defect of the same class as the fix that introduced them. The
spec floor is UNCHANGED at 0.28: no contract moved, so this is a build-version patch._

- **The self-gate's `<main>` hole.** 0.28.0's claim that the gate "fails on an Exec added anywhere in
  main.swift" was overstated: it holds only for code that BINDS a unit. A spawn in BARE TOP-LEVEL code does
  not — the engine folds every file-scope statement into one synthetic `<main>`, which is declared, so
  ~1.8k of main.swift's 2159 lines were exempt. The demonstration that convinced me otherwise used a
  named `func`, which binds its own unit and IS caught. Judging `<main>` on its `direct` set instead
  does not work either: it carries Exec/Ipc there on a clean tree, because declarations fold in too.
  A SOURCE RATCHET now covers the gap — the subprocess call-site inventory, by file, comments excluded —
  and it is falsified against exactly the case the unit check misses.
- **`CompletenessManifestTests` cleans up after itself.** `reportFixture` was the one helper in that file
  without a `defer` — it returns the FILE path, so the caller never sees the directory and has nothing to
  defer on. 11 call sites, 142 trees accumulated. A/B'd: 10 leaked per run before, 0 after, 781 tests
  passing either way.
- **AGENTS.md points at the umbrella**, with the embedded `AgentsDoc.swift` regenerated in the same commit.

- **`GateProcessTests`' spec assertion compared a value to itself** — it derives from `--version`,
  which prints the same constant the verdict writer uses, and after it landed there was no in-tree
  pin of the floor at all: `specVersion = "0.29"` passed every test and both drift gates. A literal
  canary is restored in `AgentsDocDriftTests`, the same fixture candor-report keeps in the rust arm.

- **exit 2 is "could not evaluate", not a violation** — the self-gate reported the ⟨0.21⟩ fail-closed
  verdict as a red boundary and collapsed it to exit 1. Found by review in the java arm; all three
  self-gates were written with the same collapse.

## [0.28.0] — 2026-08-14

- **Self-gate: the declared boundary is a tracked file, and the four subprocess UNITS are declared rather
  than the file they live in.** The boundary used to be a `printf` inside `ci.yml`, so the repository
  declared no policy at all and `candor-swift .` in a checkout applied nothing. Worse, half (1) proved the
  core clean by DELETING `main.swift` before the scan — 2158 lines in which a new subprocess was caught by
  nothing. Now `.candor/policy` (`deny Net Db`) over the whole engine with no file excluded, plus an
  assertion that the Exec/Ipc units are exactly the four in `main.swift`. An unexplained `Process()`
  appended to `main.swift` reddens the new gate and passes BOTH halves of the old.


- **⟨0.28⟩ a caller certified what its callee left undetermined — `incomplete` now propagates
  caller-ward.** The report entry's `incomplete` was the DIRECT map (a function's own surface whose
  locator could not be pinned) where the field a consumer branches on to decide whether to trust an
  effect surface needs the TRANSITIVE view. MEASURED on **Alamofire 5.9.1** by
  `conformance/check_honesty.py`, run unmodified over a corpus round: `WebSocketRequest.socket` calls
  `WebSocketRequest.task`, which carries `incomplete`, and `socket` carried nothing — it read CERTAIN off
  an uncertain callee, breaking the invariant the conformance suite already gates on (for every edge
  f → g, uncertain(g) ⟹ uncertain(f)). candor-rust is the control and not a vacuous one: the same corpus
  gave it **34 callers of an incomplete function and it propagated 34**, where this engine propagated
  **0 of 8**. SPEC §2 states the rule over the chained-dependency join — it "applies EVERY surface …
  (`hosts`/`cmds`/`paths`/`tables`/`invisible`/`incomplete`), not just the effects", because "a join that
  carries the effect and drops `incomplete` lets a benign literal in the consumer certify what the
  dependency declared uncertifiable" — and that harm is not a property of the PACKAGE edge; `socket`
  certifying what `task` declared uncertifiable is the same sentence one boundary in. `incompleteDirect`
  still exists and is still what the privacy verify reads: the distinction is real, it was simply the
  wrong view for this field. Alamofire after: 66 incomplete fns, 54 callers of one, 54 propagated.

- **A shared loader made three verbs disclose their own incompleteness under `fix`'s name.**
  `loadFixModel` is used by `fix`/`fix-gate`/`tour`/`path`/`privacy-manifest` and hardcoded `who: "fix"`,
  a name that reaches the user only inside a disclosure — *"candor-swift fix: report `…` could not be
  parsed — OMITTED, and this answer is reported INCOMPLETE"*. So `candor-swift privacy-manifest` over a
  corrupt sibling told the reader that `fix` had dropped something. The disclosure fired and its content
  was correct, so this was never a silent under-report — but it named a command the reader was not
  running, so reproducing it meant running the wrong one. `who` is now REQUIRED rather than defaulted: a
  default would leave the trap armed for the next caller, which is exactly how three of the five existing
  callers acquired it. The sibling loaders (`loadUnverifiedFns`, `loadGateReport`, `loadBaselineCallgraph`,
  `loadInferredLoud`) were swept and already name their own verb.

- **⟨0.28⟩ the third row is not the first row: `noManifest`** (SPEC §2, *"AND THE THIRD ROW IS NOT THE
  FIRST ROW — measured, two engines report it as one"*). §2's ⟨0.24⟩ table has THREE rows, and this
  engine filed the third under the first's name. MEASURED on the release binary before this change, over
  `{"candor":…,"functions":[]}` with **no `analyzed` key at all** (a pre-⟨0.21⟩ producer): `tour`,
  `unverified`, `fix`, `fix-gate`, `privacy-manifest` and `gains` all emitted
  `judgedNothing: ["<path>"]`, and the note said the report *"say[s] they JUDGED NOTHING
  (`analyzed.count: 0`)"*. **The report declares nothing.** The hedge is the right DIRECTION — row 3's
  own instruction is *no manifest, no claim* — but the disclosure was false, and this family rates a
  false disclosure worse than a missing one (§3.4's `net-partner` finding: an engine reported "ignoring
  unknown config key" *while honouring it*). It was also a hole in ⟨0.28⟩'s own pin, which defines
  `judgedNothing` as *reports declaring `analyzed.count: 0`*: filing row 3 there made one key mean two
  things and lost the distinction the table exists to draw.

  Row 3 now carries its own SPEC-pinned key, `noManifest: ["<report path>", …]`. It is added to
  `ReportCompleteness` beside `judgedNothing`/`unanalyzed`/`unreadable`, so it reaches every consumer
  through the one key set (`disclosureJSON` — the advisory verbs, `privacy-manifest` generate + verify,
  `gains` on both sides as `noManifest`/`baselineNoManifest`) plus `tour`'s hand-built JSON, where it
  takes the sorted-map position (`judgedNothing` < `noManifest` < `reaches`) the reference emits. It has
  its own clause in the `⚠ INCOMPLETE` banner, its own per-report line, and its own `gateLine` variant
  so a row-3-only hedge stops calling the report *judged-nothing* in prose. It raises `incomplete` like
  its siblings, is omitted when empty, and — like `judgedNothing` — reaches `mustHedge` and **not**
  `isIncomplete`, so no exit code moves.

  **THE SPLIT ADDS A PREDICATE, IT DOES NOT INVERT ONE.** `claimsToHaveJudgedNothing` is not only a
  disclosure predicate: the chained dep-join reads it to decide COVERAGE (`coveredPkgs` vs
  `unjudgedPkgs`, the set that silences the κ ledger and the per-fn `invisible`) and `gate --report`
  reads it for its verdict note. An absent manifest must keep granting NONE — that is row 3's own
  instruction — so making it answer `false` for a manifest-less report to fix the LABEL would have
  turned every pre-⟨0.21⟩ report into a covered one: a silent under-report introduced by a disclosure
  fix. A second, disclosure-only `hasNoManifest` chooses the KEY for a hedge that was already happening,
  and two tests pin the coverage reading unmoved — the chained-join arm (arm-for-arm against the
  UNCHAINED run) and the gate-route note. The gate's own note is untouched: it already named the
  condition honestly (*"`analyzed.count` is 0, absent with no entries, or unreadable"*).

  **BOTH CONTROLS ARE ASSERTED.** Row 1 (`analyzed.count: 0`) keeps `judgedNothing` and never becomes
  `noManifest` — the split goes both ways or it is a rename. Row 2 (`count: 7`, `functions: []`) is a
  legitimate all-pure claim §2 rule 3 requires a consumer to BELIEVE and MUST NOT hedge; a fix that
  hedges all three has disabled the feature rather than implemented the rule. A manifest-less report
  that LISTS functions keeps its standing on both the disclosure and the coverage side, and a JSON
  `null` manifest stays row 1's fail-closed business (present-but-unreadable is not absent). Measured
  before/after across ten verb invocations per row: the row-1, row-2, manifest-less-with-entries and
  intact-report output is **byte-identical**, only the row-3 block changed.

- **⚠ ⟨0.28⟩ §3.1: a FILE locator resolves to that file — never the prefix-sibling union.**
  `resolveReportLocator` stripped a family-shaped `<prefix>.<pkg>.Swift.json` back to `<prefix>`, so
  `--report r.A.Swift.json` silently read `r.B.Swift.json` too: `path` traced a function that lives
  only in the sibling, `gate --report` fired a violation from it with `analyzed.count` summed across
  both files, and `gains` listed the sibling's effects as the named file's (all measured). Now a
  `.json` locator is that file plus its §2.2 sidecars; a sidecar name resolves to the report it is a
  sidecar OF; a nonexistent file path fails loud instead of widening to its directory. PREFIX (whole
  set, unioned) and DIRECTORY (discovery) are unchanged. ⚠ only for a consumer who relied on the
  union: name the prefix to get the set.
- **⟨0.28⟩ §3.3.1: the scan target expands to the files the run will PARSE.** A `--gate-json` under a
  directory target ending `.swift` named a file the walk was about to read — measured,
  `<dir> --gate-json <dir>/extra.swift` replaced the operator's source with the armed verdict, scanned
  the wreckage, and reported success. Refused at exit 2 having written nothing, on both sink routes;
  a not-yet-existing `.swift` under the target is the same refusal (arming would create it and the
  walk would parse the verdict as source). Containment alone is NOT refused — `<target>/.candor/…`
  stays the recommended layout, pinned by a control.
- **⟨0.28⟩ §3.3.1: a repeated `--out` is refused, with the fail-closed report at EVERY prefix named.**
  This engine took the LAST prefix, so `--out A --out B` left A holding a previous run's whole report
  set, readable as current — and a `gate --report A` over it answers from a scan that never ran. Now
  every distinct prefix named is armed to the ⟨0.21⟩ fail-closed empty and the run exits 2 (a verdict
  sink and the `--json` stream get their refusal documents too). Two spellings of one prefix are ONE
  sink and are not refused.
- **⟨0.28⟩ §2: `privacy-manifest` consults completeness.** The verb loaded `model.completeness` and
  never read it — a clean "no sensors reached" shipped over a partial or corrupt-sibling report (#65;
  the ruling pins it as the same MUST as `show`/`map`, not the same shape problem). Both machine
  documents (generate + verify) now carry `incomplete` / `unanalyzed` / `judgedNothing` (an ARRAY of
  report paths), each omitted when not applicable — a complete report's output is byte-identical.
  Prose note on the family channel per mode; exit codes and `ok` untouched.
- **⟨0.28⟩ §2: `fix-gate`/`unverified` over a zero-rule policy answer with the caveat document.** Both
  answered `{"ok": true, "<result>": []}` over a comments-only policy — an empty result set
  indistinguishable from "asked and everything passed". Now `ok` and the result key are WITHHELD and
  `unevaluated` carries the gate's whole-policy entry (one predicate, three routes). Exit unchanged,
  cell by cell: 0 (`--strict` included) over a complete report; `--strict` keeps its standing 2 only
  over an incomplete one. The zero-rule question reads every rule vector — an allow-only policy
  answers normally.
- **⟨0.28⟩ §6.2: the verdict carries `ignored` — the policy lines the parse dropped.** The zero-rule
  refusal fires only at zero survivors, so a 9-of-10-dropped policy still answered
  `{"ok": true, "violations": []}` with nothing in the document about the nine gates never asked.
  `ignored: [{line, text, reason}]` now rides the verdict on both routes, omitted when empty; distinct
  from `unevaluated` (rules that parsed and could not be answered), and the ⟨0.24⟩ exit-2 policy
  errors (a typo'd effect token) stay refusals, never `ignored` residue.
- **⟨0.28⟩ §3.3.1: `gate --report`'s input guard covers what the locator EXPANDS TO, not the locator
  string.** A `--report` locator is a prefix (or a discovery) and the verb reads its `*.Swift.json`
  siblings, but the sink guard compared only the raw flag value — so
  `gate --report r --gate-json r.B.Swift.json` armed over the operator's own report, failed the load
  on the wreckage, and wrote the refusal document over it again (measured; exit 2 both before and
  after, so the regression test asserts bytes). The same destroyer class as the scan-target fix, one
  verb over — found by asking what OTHER spelling reaches the channel just closed. The expanded set
  is enumerated by `gateReportInputFiles`, kept adjacent to `loadGateReport` so the guard and the
  loader cannot drift about what the verb reads; the discovery route (no `--report` at all) is
  guarded identically, and a control pins that a fresh sink beside the reports still gates.
- **⟨0.28⟩ …and the §2.2 SIDECARS expand too.** The first version of `gateReportInputFiles` carved the
  sidecars OUT (the gate opens none, so they read as not-inputs), and the family measurement the same
  day showed why that half matters: `gate --report r --gate-json r.<Unit>.Swift.callgraph.json` armed
  over the sidecar, the report then loaded FINE, and a REAL verdict landed where the graph belongs at
  exit 0 — a success, with the pair destroyed one half at a time; every later `fix`/`rewire` then reads
  a verdict document as a callgraph. `withGateReportSidecars` appends each report's reserved-segment
  family (existing files only). `gate` is deliberately not in the walk — `<stem>.gate.json` is the
  verdict sink's own beside-the-report layout — and the regression test pins that it still gates with
  a real verdict.
- **⟨0.28⟩ `gains` carries `judgedNothing`/`baselineJudgedNothing`, as PATH LISTS — the family ruling
  that ends a three-way key split.** This engine withheld the key on the reasoning that the reference
  did not emit it on this verb and a key one engine emits and another does not is a divergence a
  consumer sees; the instinct was right and the premise was stale — java had already shipped it as a
  path list and ts as a boolean, so the withholding PRODUCED the divergence it was avoiding (the
  names appear in SPEC zero times, the root cause; the spec is being amended in parallel to pin
  them). The ruling: the key travels, and its shape names WHICH report judged nothing — the repair
  differs per file, and `baselineIncomplete` alone cannot say. The current side emits the unprefixed
  key (same symmetry as `unanalyzed`/`baselineUnanalyzed`) and its keys now come from
  `disclosureJSON`, the one place the unprefixed key set is defined. Verdict-preserving; the human
  TSV is byte-unchanged; a complete pair emits the pre-⟨0.28⟩ document key-for-key.
- **⟨0.28⟩ `ReportCompleteness` gains the reference's `unreadable` arm — an unparseable sibling
  report now hedges every consuming verb.** A corrupt sibling was named once on stderr as OMITTED and
  the answer over the survivors read CLEAN: measured, `unverified --json` answered
  `{"ok": true, "unverified": []}` over one good and one truncated report while rust (`unreadable`
  arm), java (`bad` list) and ts (a parse throw judged nothing) each hedge the identical bytes — and
  `gate --report` hard-fails them, so the advisory verbs answered MORE confidently than the gate on
  identical input (the §3.2 relation, inverted). The gap was WRITTEN DOWN in a comment as a known
  difference from the reference — the documented-limitation pattern this project has a standing rule
  about. The arm feeds `isIncomplete`, so `unverified --strict`/`fix-gate --strict` exit 2 (matching
  the reference's `incomplete()`); no new JSON key — `incomplete: true` is the wire for this cause,
  the file is named in the prose note and on stderr. `tour`, `path`, `unverified`, `fix-gate` and
  `gains` inherit it through the shared struct, and **`fix` — which the old comment CLAIMED inherited
  the reading and did not — now actually does**: its loader threaded the struct and the verb never
  read it, so `{"crossing": false}` shipped flat even over an `unanalyzed`-declaring report. Every
  `fix` document now carries the disclosure keys and the ⚠ INCOMPLETE note goes to stderr (stdout
  always holds a document on that verb), mirroring the reference's `cmd_fix`. `privacy-manifest`
  still reads no completeness at all — left for a family decision, since its hedge would be a new
  wire surface.
- **⟨0.28⟩ SPEC §3.3.1 (1): the `--out` pre-pass walks argv with the flag loop's own value rules.**
  The precondition for arming is *"`--out` has been parsed and accepted"*, and the pre-pass matched
  the token wherever it stood: on `--policy --out X` the loop refuses at `--policy` (`--out` there is
  its rejected VALUE, never a flag), but the pre-pass armed X anyway — and the guaranteed exit-2
  skips disarm, so X's previous reports became PERMANENT placeholders on an argv the parse never
  accepts. Measured; so was `--out X --help`, which armed X behind an informational exit-0 that was
  never going to scan. The pre-pass now ends its walk at a value-taking flag whose value the loop
  would refuse (keeping an `--out` accepted BEFORE that point — `--out p --zzz` still arms, the
  rung's designed outcome), and returns nothing on the informational tokens. Unknown flags stay
  stepped over: mirroring the full vocabulary would be a second parser that drifts the first time the
  loop grows a flag.
- **⟨0.28⟩ SPEC §3.3.1 (3): the scan TARGET joins `runInputs` — arming can no longer destroy the
  artifact being scanned.** The spec's input list OPENS with "the target's own source tree" and this
  engine's registry carried every other channel (policy, env, deps, config) and never the target.
  Measured live before the fix, through BOTH arms: `app.swift --policy P --gate-json app.swift`
  replaced the operator's SOURCE FILE with the armed verdict document (the single-file target route —
  "swift targets are directories" was only the common case, never a shield), and
  `p.app.json --out p --zzz-not-a-flag` left a report-shaped target holding the fail-closed
  placeholder past the exit-2 that skips disarm. The registration is ONE EXACT ARTIFACT, never a
  containment rule: a verdict or report written INTO the scanned tree (`.candor/`, the shipped CI
  pattern) stays ordinary usage — pinned by a control test. One registration covers both sinks
  because both arms already ask the same `runInputs`/`sameArtifact` pair. Regression tests assert
  BYTES, not exit codes (the destroying runs also exited 2).
- **⟨0.28⟩ `gains` carries the ⟨0.21⟩ completeness manifest, on BOTH SIDES** (SPEC §2, conformance
  PART 39 (ii)). The last verb of the §2 re-disclosure MUST left open by the entry below. The coverage
  rider has ridden this verb since ⟨0.15⟩ — *a "no gains" over an uncovered dep reads clean with false
  confidence* — and the SAME verb, on the SAME report, in the SAME output, dropped the STRONGER caveat:
  `coverage.uncovered` says "I could not see into this dependency", `unanalyzed` says "I could not read
  this file of YOUR OWN CODE", `analyzed.count: 0` says "I judged nothing at all". The `--json` answer
  now carries `incomplete: true` + `unanalyzed` for the CURRENT report and `baselineIncomplete: true` +
  `baselineUnanalyzed` for the BASELINE — **two disclosures, not one flag**, because the answer rests on
  two reports that fail differently: an incomplete current means the gained set may be SHORT, an
  incomplete baseline means the comparison FLOOR is soft and the existing-vs-new `origin` split this
  verb exists for is unreliable. A combined flag would say "something here is incomplete" and leave a
  supply-chain reviewer unable to act on it. Key names are the candor-rust `fe5d831` set (a cross-engine
  wire surface). NOT a second manifest reader: the element rule stays in `mergeCompleteness` and the
  judged-nothing rule in `claimsToHaveJudgedNothing` — the new code only says which FILES to ask, on the
  one prefix walk the version and coverage riders now share. Verdict-preserving: the human `fn\teffect`
  TSV is byte-unchanged, a complete pair emits the pre-⟨0.28⟩ document key-for-key, and `--strict` still
  keys on the GAINED SET (a hedged pair that gained nothing exits 0; one that gained Net exits 1).
  733 unit tests, smoke 137/0.
- **⟨0.28⟩ the DESCRIPTIVE query verbs carry the ⟨0.21⟩ completeness manifest too** (SPEC §2). The
  re-disclosure MUST binds *any* verb whose output could read as a NEGATIVE FINDING — "a verdict, an
  empty result set, or a zero count" — and this engine read the manifest only for the two verbs that
  answer `ok`. Measured 2026-08-11 over a report declaring `analyzed.count: 0` and a non-empty
  `unanalyzed` — the standard artifact on disk after a failed run since the ⟨0.28⟩ arming rung —
  `tour --json` answered `{"reaches":[]}` and the prose answered *"nothing hidden — every effect sits
  where its name says it should"*, both at exit 0, out of a report whose own manifest names a file it
  could not read. A consumer could not tell *nothing is hidden* from *nothing was examined*. `tour` and
  `path` (this engine's two descriptive verbs; it has no `map`/`blindspots`/`reachable`/`containment`)
  now carry `incomplete: true` plus the manifest on the JSON channel and the ⚠ INCOMPLETE note on the
  prose one, with the reassuring sentence withdrawn — byte-identical to the candor-rust reference on
  both channels over five artifact states. **`analyzed.count: 0` is a SECOND cause the manifest reader
  did not read at all** (a report that judged nothing names no unread FILE, so the reader saw a complete
  report), decided by the same `claimsToHaveJudgedNothing` predicate the chained dep-join uses, and
  surfaced as `judgedNothing`. It reaches both DISCLOSURE channels and stops at the EXIT CODE: ⟨0.24⟩
  fixed count-0 at `gate --report`'s exit 0, so `unverified --strict` over a judged-nothing report with a
  hole still exits 1, not 2. `unverified`/`fix-gate` withdraw `ok` under the new cause for the same
  reason they withdraw it under the old one. Verdict-preserving: exit codes unchanged in all 70 measured
  (state × verb × mode) cells, and every intact-report cell byte-identical. 732 unit tests, smoke 137/0.
- **⚠ ⟨0.28⟩ the §2.2 sidecars go with the armed report — deleted, not emptied** (SPEC §3.3.1). Arming an
  `--out` report left `<stem>.callgraph.json` and `<stem>.hierarchy.json` live beside it: a pair that
  contradicts itself, with no provenance on the sidecar to arbitrate. Not decorative on this engine,
  because `gains` takes the BASELINE call graph from the sidecar ALONE (`loadBaselineCallgraph`) — a
  currently-pure function is absent from the report by §2 rule 3, so only the sidecar records it. Measured
  2026-08-11: baseline `sd_f` pure reached by `sd_g`; the new version gives `sd_f` an effect and adds
  `sd_h`; the baseline run exits 2 on an unknown flag with its report armed — and `gains --json` answered
  exit 0 with `origin: "existing"` for `sd_f` and `sd_g` and `"new"` for `sd_h`, every label computed from
  a run that FAILED. It now answers `origin: "unknown"` for all three, which is the arm ⟨0.24⟩ already
  pins for an absent baseline callgraph, and a recovering run restores both sidecars byte-identically.
  Deleted rather than `{}` because ⟨0.24⟩ has already ruled empty ≡ absent ≡ unparseable for a sidecar,
  so `{}` is a file this family has declared meaningless. **A `<stem>.gate.json` is deliberately NOT
  taken** — it is the verdict sink's own document, separately armed, and a consumer that reads a missing
  verdict as "nothing to report" goes green. The guess runs OPPOSITE to the armer's: the armer identifies
  positively by content because there an over-reach destroys a file, while here a miss merely leaves a
  sidecar behind, so this goes by the §2.2 reserved segment NAMES **scoped to one report's stem** (a
  prefix-level `<prefix>.locs.json` is nobody's sidecar on this engine and stays). Three further rules:
  the input exemption covers sidecars, over the same `runInputs`/`sameArtifact`; **the sidecars follow
  only if the report write SUCCEEDED**, since a failed arm leaves the previous run's report and taking its
  call graph would make a stale-report/no-callgraph pair no run has ever written; and **a restored orphan
  gets its sidecars back**, because handing back the report alone is a third state neither the pre-run nor
  the armed tree ever had. Conformance PART 37 candor-swift (d) SKIP → PASS. 730 unit tests, smoke 137/0
  (eight new rows, including the premise row so the block cannot pass vacuously).
- **⟨0.28⟩ the `--out <prefix>` report SET is armed too, and what the run did not write is handed back**
  (SPEC §3.3.1 (1)). The stream half shipped first and left the FILE set one hop behind: measured
  2026-08-11, `<target> --out p --zzz-not-a-flag` exited 2 with `p.<pkg>.Swift.json` byte-identical to the
  previous good run (same md5), so a downstream `gate --report` read a green report the failed run never
  produced. The verdict sink arms by writing to a path the run is about to own; a report PREFIX cannot,
  because `<pkg>` comes from a `Package.swift` that has not been read at parse time. The set the run DOES
  know then is the one the PREVIOUS run left — and that is exactly the set at risk — so arming rewrites
  every `<prefix>.*.json` to the ⟨0.21⟩ Row-1 manifest-carrying empty, from ABOVE the flag loop, before
  its own unknown-flag exit (the exit this rung is most often reached through). The default prefix
  (`.candor/report.*`) is armed on the same argument. No §2.2 sidecar is ever ARMED — none carries a
  `candor` envelope beside `functions`, so the identification test cannot reach one — and the question of
  what should happen to them instead is settled by the entry below, which DELETES them with their report.
  The ⟨0.27⟩ (2) input exemption applies to this writer: a prefix expansion
  that collides with something the run READS is left alone and named on stderr, through the same
  `runInputs`/`sameArtifact` resolver the verdict sink uses. **AND WHAT THE RUN TURNS OUT NOT TO OWN IS
  RESTORED, NOT LEFT ARMED** — the reference engine's first version kept the placeholder on every
  un-overwritten file and called it a free fix for orphaned reports; it was a new defect, because a
  placeholder's non-empty `unanalyzed` IS the ⟨0.21⟩ incomplete-analysis trigger, so a COMPLETE run began
  asserting an incompleteness it never experienced (measured here: `gate --report <the orphan>` went 0 → 2
  and no further clean run could clear it). Arming therefore remembers the previous BYTES and hands them
  back once the run has finished writing. The orphan is left exactly as found: it is a separate,
  pre-existing defect with its own wire question, and resolving it inside a staleness fix would be
  deciding it by accident. Deleting rather than restoring is rejected for §3.3.1's own reason — a consumer
  treating a missing file as "nothing to report" fails open by another route. One fail-closed document
  builder now serves both report sinks (`failClosedReportDocument`), and `writeSinkAtomically` gained the
  bytes form so a restore returns the operator's file rather than a UTF-8 round-trip of it. Conformance
  PART 37 candor-swift (a) SKIP → PASS, (b) still PASS.
  **ONLY AN EXPLICITLY NAMED `--out`, NEVER THE DEFAULT PREFIX.** The first version armed
  `<target>/.candor/report` as well, on the reasoning that an operator who passes no `--out` still has
  yesterday's reports there to go stale — right about STALENESS, wrong about OWNERSHIP, and the
  difference destroys data: measured, `candor-swift . --zzz-not-a-flag` overwrote
  `.candor/report.<pkg>.Swift.json` with the placeholder, and committed reports and baselines are the
  pattern this project recommends and ships in CI. A run that dies in argv parsing was never going to
  write there and had not been told it owned that path; destroying a version-controlled artifact is a
  worse outcome than the staleness the rung closes. ⟨0.27⟩'s rule never faced this because `--gate-json`
  has NO DEFAULT — every verdict sink is named — so "arm at the instant the sink is known" presumes a
  sink the operator NAMED, and that presumption is now explicit.
  **AND ONLY FILES POSITIVELY IDENTIFIED AS THIS ENGINE'S §2 REPORT — never a name denylist.** The first
  version excluded `.callgraph`/`.hierarchy`/`.locs` by suffix and armed everything else. SPEC §2.2 ⟨0.24⟩
  reserves SEVEN trailing segments — `callgraph`, `hierarchy`, `calibrated`, `layerreach`, `locs`, `gate`,
  and the `encountered-*` family — and records that the engines were already drifting on the list, one
  carving out six and another two; this carved out three. Measured: the armer overwrote
  `<prefix>.calibrated.json`, `.layerreach.json`, `.encountered-hosts.json` and — worst —
  `<prefix>.gate.json`, a GATE VERDICT, each with a report-shaped placeholder, so a run whose REPORT sink
  was armed silently destroyed the VERDICT sink's document beside it. THE MECHANISM WAS WRONG, NOT JUST
  THE LIST: denylist-over-allowlist is a CLASSIFYING rule, where over-approximating is the safe direction,
  and §2.2 can call an incomplete denylist "loud" because an unregistered suffix merely falls back into a
  candidate set — for a WRITER it inverts, silently destroying a file. The armer now parses each candidate
  and writes only a JSON object carrying both a `candor` envelope and `functions`, which cannot drift as
  the reserved family grows and needs no list; the input exemption is still asked first, so a `--policy`
  that is not JSON at all is named rather than skipped in silence.
- **⚠ ⟨0.28⟩ a configured policy that yielded ZERO RULES refuses** (SPEC §6.2). Measured four-way
  2026-08-10: `--policy <a README>` — the wrong path in a CI script, the commonest spelling of this
  mistake — wrote `{"ok":true,"violations":[]}` and exited 0, byte-identical to a gate that ran and found
  nothing AND to the no-gate-configured verdict, so the one consumer this format exists for could not tell
  *your code is clean* from *your gate had no rules*. The per-line `ignoring policy rule` warnings go to
  stderr, which is not the machine channel. Now exit 2 with the fail-closed refusal document, the same
  posture as the two branches beside it (unreadable file, unhonourable token) and with the same
  precedence: a certain violation — an AS-EFF-005 baseline regression is one, on evidence this run
  carries — still dominates with exit 1 and carries the refusal beside it as `unevaluated`. The
  `unevaluated` list holds the whole-policy entry §3.1 pins for a policy with no rules to name. The
  line-level ignore-with-a-warning leniency is UNTOUCHED; the rung is about what it composes to. A run
  that configures NO policy stays exit 0 — that is the honest way to say "I am not gating", and it is why
  a configured zero-rule policy is never a legitimate expression of that intent. The emptiness test reads
  every rule vector the parser can produce (`deny`, which `pure` also fills, `allow`, `forbid`): the
  reference engine's first draft read one of three and would have refused every ordinary allow-only
  allowlist gate. Conformance PART 38 candor-swift: three rows SKIP → PASS, control row still green.
  **BOTH ROUTES**, from ONE predicate (`zeroRulePolicyRefusal`). The rung landed on the scan CLI first and
  `gate --report` kept exiting 0 over a README for a day — measured 2026-08-11, all three input forms — and
  §6.2 says the defect was measured on that verb too, and that "a route is not covered by its sibling". It
  is the worse of the two to leave open: `gate --report` is the SUPPLY-CHAIN surface, the verb an adopter
  points at a report someone else produced. On the verb route the refusal is outright (no AS-EFF-005
  baseline rides the report wire, so no certain violation can stand beside it), which is the posture of the
  two branches it sits between. An `allow`-only or `forbid`-only policy already refused THERE for its own
  unrelated reason (the AS-EFF-008 marker does not ride the wire; `forbid` matches on NAME and a report
  carries no entry for a pure function) — confirmed pre-existing against a rebuild of the pre-change tree,
  and each still names its own cause rather than this one.
- **⟨0.28⟩ the report stream sink is fail-closed on exit-2, not empty** (SPEC §3.3.1 (4)). Measured:
  `candor-swift <target> --json --zzz-not-a-flag` exited 2 with STDOUT EMPTY — a JSON consumer keying on
  stdout throws a parse error and is thrown back to scraping stderr, the distinction that made the
  incomplete-analysis defect a defect. The report sink one hop upstream from the ⟨0.27⟩ verdict-stream
  rule, arriving through the door that rule was written for the verdict sink and no engine extended.
  Now on any exit-2 while `--json` (report stream) is active and stdout isn't already claimed by
  `--gate-json -` (that two-stream case is refused earlier), the ⟨0.21⟩ Row-1 manifest-carrying empty
  goes to stdout as its only content — `functions: []` + `analyzed.count: 0` + `unanalyzed` naming the
  cause. A `reportStreamWritten` latch on the successful stdout print keeps a later `exit2_refused` from
  double-writing. Conformance PART 37 candor-swift (b) flips from SKIP to PASS. The `--json <file>` sink
  is deferred: on this engine `--json` takes no value, so the file form doesn't exist here.
- **⚠ An extra positional exited 2 with a ZERO-BYTE `--gate-json -`.** The flag loop's unknown-flag arm
  routes through `refuseGateAndExit` when a sink is registered; the extra-positional arm directly below
  it — same class of usage error, same `default:` block — exited raw. candor-scan had no such refusal
  at the time — for that argv it silently scanned the wrong tree, which was fixed minutes earlier the
  same day. The defect here is the zero-byte stream. One usage error, two spellings, and only
  the spelling someone had thought about was closed. Found by the argv COMBINATION sweep in the umbrella's `probe-causes.sh`, not
  by its hand-written list of twelve causes; pinned by conformance PART 36 (b18).
- **⟨0.28⟩ a repeated `--gate-json` is refused, and every path named gets the refusal** (SPEC §3.3.1).
  Like the other three, this engine took the LAST path and left the first exactly as it found it, so a
  previous run's `{"ok": true}` survived a gate that fired. (An earlier draft of this entry said this
  engine alone refused the shape. It did not — that came from a contaminated measurement in which it had
  been handed a second POSITIONAL, so its extra-argument refusal was recorded as a duplicate-sink one.
  Re-measured against a build from before the rung landed: exit 1, stale green intact.)
- **The mostly-Unknown note stops naming a cause it cannot know.** `tour --report R` reads a report it did
  not produce, so "missing project config" was a guess about a build it never ran; it now points at the
  reasons the report itself records. Four-way, and pinned by conformance PART 4l — which had been checking
  the COUNTS only, which is how all four engines drifted here unnoticed.
## [0.27.0] — 2026-08-07









- **An EMPTY SCAN now reaches the machine channel.** `no Swift sources under <target>` exited raw, so a
  consumer reading `--gate-json -` got nothing — an ordinary CI accident (a path that moved) and the
  last cause in this engine still exiting that way. Pinned by conformance PART 36 (b17).
- **An UNREADABLE config left a stale green at the FILE sink**, while the same cause streamed its
  refusal correctly. The §3.3.1 pre-pass reads the config to learn what the sink must not overwrite and
  runs BEFORE arming; its own comment said that read was "LENIENT — no exit, no diagnostic", which was
  an assumption about the reader rather than a property of it. Three exit sites in that reader could
  fire, so the process died before arming and a previous run's `ok: true` survived on disk — the exact
  outcome arming exists to prevent. Third engine with this shape (ts and agents had it), and the first
  where only ONE of the two sink forms was affected: the stream was already right, which is why it took
  a file-sink probe to see. Pinned by conformance PART 36 (b15).
- **…and the guard now enumerates a dep directory exactly as the LOADER does.** The first repair
  registered the directory's files with a FLAT read beside a RECURSIVE loader walk, so a report one
  level down stayed unguarded — and for `--deps`, which writes one subdirectory per `name@version`, the
  nested layout is the ORDINARY one. A guard that enumerates differently from the loader guards a
  different set of files. One enumeration now serves both.
- **⚠ A `--gate-json` sink INSIDE a `deps` DIRECTORY destroyed the operator's dep report.** `deps`
  accepts a directory — `--workspace` writes `.candor/deps/` and hands that back, so it is the common
  spelling — and the loader walks it and reads each report inside. The §3.3.1 sink-over-input guard
  registered only the DIRECTORY, which never equals a file within it, so `--gate-json <depdir>/lib.json`
  was unguarded: arming destroyed the report, the run chained the wreckage and exited 0 with `ok: true`
  written over the input. All four engines. The FILE spelling of this channel had been guarded for a
  release; the directory spelling had not, and no row posed it. Now pinned by conformance PART 36 (b14),
  which asserts both the refusal AND that nothing was written.
- **A gate-adjacent flag given NO VALUE now reaches the machine channel.** `--policy`, `--out` and
  `--gate-json` with a missing value exited raw, so `--gate-json -` got nothing — the last cause in this
  engine still doing that after every other had been routed, and the one §3.1 names beside the unknown
  flag. rust and ts already answered it. Found by sweeping the causes a user can TRIGGER rather than by
  reading exit sites, which is a different list and a shorter one.
- **The configured-dep refusal reaches the machine channel.** `depsFail` exited raw, so `--gate-json -`
  got nothing and a file sink kept the armed placeholder rather than the reason. PART 35 has pinned the
  EXIT CODE for this cause in four engines for a release; nothing pinned the CHANNEL until PART 36 (b8).
- **The `gate` verb registers its stream sink before anything can exit, and writes it once.**
  `refuseGateAndExit` already knew how to write `-` to stdout; the gate verbs pre-pass never put it in
  the sink list, so an exit-2 during argument parsing left stdout empty. Registering it then exposed the
  mirror — the flag loop registered the same sink again, and one exit-2 wrote the refusal document
  TWICE. Deduped at the write, which covers every appender rather than the two that exist today.
- **⚠ MODULE IDENTITY IS NOW PER FILE, AND HONOURS THE DEPENDENCY GRAPH.** The rung the entry below
  promised, built and reviewed three times. It replaces the withdrawal: the improvement that entry gave
  up is here, on evidence rather than on filesystem shape.

  **The question the disclosure channels ask is per FILE**: *can THIS file's package — or THIS file's
  Xcode target — import THAT module?* It was being answered per SCAN: a name claimed anywhere silenced
  it everywhere. That mismatch is what nine earlier review rounds kept rediscovering, and no bound on
  the derivation fixes it, because the derivation was answering the wrong question.

  A file's owning package can import its own targets plus, through each `.package(path:)` it declares,
  the PRODUCTS those local packages expose — the product is the unit of exposure, the target is the unit
  of import, and they are not interchangeable. An `.xcodeproj` target has no `Package.swift`, so its
  answer comes from the closure the `--target` resolver already walked: the products it links, plus the
  graph behind those specific products, since Xcode puts the whole reachable graph on a target's import
  path. Anything unreadable at any step — a computed `path:`, a non-literal `targets:`, no owning
  package at all — yields no claim, so the module stays named.

  **Measured**, 20 `--target` scans across NetNewsWire, IceCubesApp and firefox-ios. THIS entry's change
  leaves NetNewsWire and firefox untouched. Their gains come from two OTHER entries below — an Xcode
  target being a module, and the path-normalization fix — so on the released build firefox's `Client`
  reads 17608 analyzed functions and 51 uncovered modules, against 17562 and 55 at the start of this
  release's work. NOT "against 0.26": the released 0.26 engine has no `--target` flag at all and cannot
  produce those numbers. Every before/after figure in this section is measured against `430c5ef`, the
  commit this thread started from, which is already past 0.26. What THIS one moves is IceCubesApp's app target: 48 uncovered modules to 38, and **all
  ten names removed have analyzed functions in the same report** (StatusKit 284, Account 109,
  DesignSystem 46, …). The 279 entries that leave `functions` with
  them carried no inferred effect between them — each held only an `invisible` hedge for a module this
  run had read.

  **The invariant that makes this safe to state**: every name that can be claimed internal has passed
  `analyzedTargets`, so a module is called internal only if a file under that target's real source root
  was read in this run. Absence is still never a claim of purity for anything unread.

- **⚠ A `--target` SCAN COULD SILENTLY DROP FILES THE PROJECT LISTS, depending on how you spelled the
  scan root.** Two halves of one defect, both live in 0.26, found by review of the work above.

  `URL(fileURLWithPath:).path` absolutizes a relative path correctly but leaves `..` in an absolute one;
  `.standardized.path` collapses those but, on a relative path, drops the base and can produce a path at
  the filesystem root. Both spellings were in use. Under the first, a pbxproj group whose path escapes
  the project directory produced keys the membership filter could never match, so every file behind it
  fell out of the scan with **no `unanalyzed` entry and no warning** — a purity claim over files the
  project explicitly lists, flipping on whether you wrote `.` or an absolute path. This is firefox-ios's
  real shape: its packages sit at `firefox-ios/../BrowserKit`, and with the fix its `Client` scan recovers
  **one source file** (1191 → 1192 of 1197) carrying **46 analyzed functions** (17562 → 17608). An earlier
  draft of this entry called that "46 files": `analyzed.count` is the analyzed-FUNCTION set, as its own
  definition says, and one file is what the header reports. Under the second, a `../repo`-style scan root disabled per-file identity
  outright. One normalizer now serves every site.

- **`scripts/scope-monotonicity.sh` — a self-differential property, one engine against itself.** For a
  leaf function in a file a `Package.swift` owns, present in both runs, a `--target` scan's `invisible`
  set must be a SUPERSET of the unscoped scan's: scoping may disclose more, never less. No expected-value
  table and nothing to keep in sync with the engine — the two runs are each other's oracle. Run it
  against any repo; it prints its live-cell count and calls a zero-cell run vacuous rather than passing.

  The naive form of that property — "a scoped scan is never more silent" — is FALSE and is documented
  in the script as such, because scoping ADDS evidence (an app-level file has no owning manifest, so the
  unscoped run claims nothing about it while the scoped run knows its target's links). It reported 991
  violations on NetNewsWire before the two restrictions that make it sound.

  Current: swift-composable-architecture 2850 cells / 0, NetNewsWire 976 / 0, IceCubesApp 684 / 0.

- **CHAINED COVERAGE THAT NOBODY DECLARED IS NOW DISCLOSED.** SPEC §2 rule 3 makes a chained report's
  coverage name-keyed and scan-global — every package a loaded report covers is accounted for, full
  stop — and this engine obeys it. It is also the one place where a NAME alone can delete a disclosure,
  and when the name is wrong the failure is silent: a package declaring no dependencies at all, whose
  `import Utils` call reaches an unresolved SDK, goes to `functions: []` the moment an unrelated package
  called `Utils` is chained.

  Where a covered package is imported by a file whose own target never names it, the scan now says so
  and changes no answer. Measured on real repos with every package chained: silent on NetNewsWire (17
  packages, 0 mismatches), and on IceCubesApp it names three — `AppAccount`, `Env`, `MediaUI` — each a
  file importing a module its manifest does not declare.

  Gating the CLAIM on this was implemented and reverted: it contradicts rule 3, 31 chaining tests pin
  that contract, and the measurement says it would have cost reach on all three IceCubes cases (shipping
  code that builds) while gaining nothing on NetNewsWire. A note needs no floor bump and cannot cost
  reach.

- **⚠ A WHOLE-REPO SCAN OF AN `.xcodeproj` TREE NOW ANSWERS MODULE IDENTITY TOO.** Without `--target`
  an app-level file had no owning `Package.swift` and no resolved scope, so it claimed nothing and every
  module it imports was named a blind spot — including local packages the run had just analyzed.
  NetNewsWire listed 32 uncovered modules, **14 of them local packages whose sources are in the same
  report**; it now lists 17, and each of the 15 removed is confirmed by functions from that module's own
  sources appearing in the report.

  It resolves every target and merges the evidence PER FILE. Not a union over the repo's targets: in one
  unscoped run of one tree, a file in a target that links the package claims its module while a file in a
  sibling target that does not link it still discloses the same name. A union would be one line and
  would silence the second file — the shortcut this ships a fixture against, because the ledger count
  separates all three possible behaviours (2 = claims nothing, 0 = claimed repo-wide, 1 = correct).

  A target that cannot be resolved is skipped rather than fatal, and the count is disclosed: whole-repo
  makes no scoping promise, so its files simply keep disclosing. Cost is one resolution per target,
  measured at 2.4s for NetNewsWire and 5.6s for firefox-ios whole-repo.

- **⚠ AN XCODE TARGET IS A MODULE, and the scan used to name its own framework targets blind spots.**
  `--target Client` on firefox-ios scans eleven Xcode targets, and then reported four of them —
  `Storage` (112 imports), `Account` (20), `Localizations` (4), `Sync` (2) — as "INVISIBLE to the scan",
  while 332 of `Storage`'s functions sat in that same report. A false disclosure, and the largest one
  left: the line teaches a reader to skim a list whose other entries are real.

  A file may now import the Xcode targets in ITS OWN target's dependency closure — per member, because
  dependency is directional, and only members that actually contributed files, so a name is still
  claimed only when the run read its sources. Module names come from `PRODUCT_MODULE_NAME`, else
  `PRODUCT_NAME`, else the target name, sanitized the way Xcode sanitizes them; a value still holding an
  unexpanded `$(…)` is discarded rather than guessed at.

  A pbxproj states "A uses B" in TWO independent places — a `PBXTargetDependency` (build order) and a
  build file in A's Frameworks phase pointing at B's `productReference` (the link) — and real projects
  use one without the other. Reading only the first left 5 functions still hedging `Storage`, because
  firefox's `WidgetKitExtension` links `Storage.framework` and declares no dependency on it. Both are
  read now. Seven firefox target scans lose blind spots; no effect set anywhere shrinks.

- **⚠ A SIBLING TARGET COULD SILENCE A REAL SDK.** The SwiftPM half of the rung above, and the same
  defect in the arm nobody looked at. Module identity was decided per PACKAGE — a file could claim every
  target its package declares — when SwiftPM lets a target import only what its own `dependencies:` name.

  One package, `App` declaring no dependencies beside a `.target` used by something else, and the only
  difference between the two runs is that target's name:

  ```
  .target(name: "Stripe")     import Stripe → functions: []        ← `ship` absent = purity claim
  .target(name: "Payments")   import Stripe → ship, invisible: ["Stripe"]
  ```

  `App/main.swift` calls `StripeClient().charge(amount: 100)`, and in the first tree that call reads
  pure. Identity is now the file's TARGET: its dependency closure, plus the products those targets name,
  intersected with what the run analyzed. Transitive, because SwiftPM puts a transitive dependency's
  module on the import path; and anything unreadable at any step yields nothing, so the file claims
  nothing and every module it imports stays named.

  All 20 corpus target scans are unchanged by this, which is what you would expect: real manifests
  declare their dependencies, so nothing that could legitimately be imported was lost.

- **FOUR DEFECTS THAT WERE ALREADY SHIPPING, found by reviewing the work above rather than by using it.**
  Two of them silent, two of them dead ends.

  - **A commented-out `.package(path: "../Old")` was discovered and CHAINED** by `--workspace`. The
    reader was a line regex requiring `.package(` and `path:` on one line, with no comment handling, so
    a package the root does not depend on was scanned and its report written to `.candor/deps` — where
    SPEC §2 rule 3 turns that package's silence into a purity claim. It now goes through the same
    SwiftSyntax parser as everything else, which was written for this and had been wired into one caller
    while its own comment described the regex in the past tense.
  - **`SDKROOT[sdk=iphoneos*]` was invisible to platform inference.** Two readers of the xcconfig format
    existed side by side and only one stripped conditional key suffixes. Fewer platform tokens makes a
    single-family answer more likely, and a wrong single family prunes files that do compile — from a
    one-line divergence between two copies.
  - **A dead hoisted `let legacyProducts = [.library(name: "Kit", …)]` refused the scan** (exit 2,
    "declared by 2 local packages" naming the same directory twice — the message refuting itself), on a
    manifest SwiftPM accepts, because an unused `let` is never validated.
  - **Two Xcode targets of one name killed the process** with a Swift runtime trap and exit 133. Now a
    contractual exit 2 that says what is ambiguous, because every name-keyed answer about that project
    would have been answering an ambiguous key.

- **⚠ THE LEDGER-NOISE IMPROVEMENT WAS WITHDRAWN — and is restored above. What ships is ten closed cardinal sins in code that
  had already shipped.** This entry replaces the running account of that work, because the running
  account described a feature that is no longer here.

  It began as a cosmetic fix: a NetNewsWire scan's κ ledger named local packages the scan had just
  analyzed — a false disclosure, prescribing work that was already done. Removing those required
  deciding, from the filesystem, which modules had been analyzed. **Nine review rounds found ten distinct silent under-reports in that decision**, six of them
  introduced by the fix for the previous one, and the tenth — a nested package's target silencing the
  root package's import of a real remote SDK — reads names the shipped 0.26 engine could not see at all.

  So the derivation is now bounded to the ROOT manifest: a module is internal when an analyzed file lives
  under a target declared in `rootDir/Package.swift`. The noise this set out to remove is still there:
  measured on NetNewsWire at its 2026-08-08 HEAD, a whole-repo scan names **35** uncovered modules and
  several are `Modules/` packages analyzed in the same run.

  (An earlier draft of this entry put that figure at 31 and said the improvement took it to 14. Neither
  number reproduces against today's checkout, and the two were not even the same invocation — 14 is what
  a `--target NetNewsWire-iOS` scan reports, on this build, WITH the derivation bounded as described. A
  measurement is only a claim if it says which command produced it.)

  **What survives is worth more than what was withdrawn.** Every name now claimed is a literal declaration
  in the root manifest, while the shipped 0.26 derivation claimed the package NAME, every `Sources/` and
  `Source/` directory entry with no manifest check whatsoever, and every regex hit anywhere in the file —
  comments, dead code, ternary branches, hoisted dependency arrays. Claims are a strict subset of 0.26's
  by construction, so every one of these is closed rather than argued:
  - the package name itself, when a package is named after the dependency it wraps (**live on
    firefox-ios**: `Dangerfile.swift`'s 41 functions hedged the sibling import and not `Danger`);
  - any directory under `Sources/` (an integration folder named after the SDK it wraps);
  - a commented-out `.target(…)`; a dead hoisted `.target(name:)` reference; a ternary's dead branch;
  - a `.testTarget`/`.plugin`/`path:`-relocated declaration read as a source root;
  - the first `name:` in a declaration's span, which for a computed target name is a DEPENDENCY's
    `.product(name:)` — by construction a real third-party module;
  - a nested package's same-named target claiming the root's import.
  Plus a crash (an unclosed `.target(` trapped the process) and, in the other direction, candor-swift
  reporting its own `CandorCore` as a blind spot when scanned relatively.

  The dependency-aware version — a nested target is internal only to consumers that can actually import
  it, which needs per-FILE rather than per-scan identity — is the first entry above. It is a rung, not a
  patch, and this entry is the argument for that. It was built after this one was written and before
  either shipped, so both are in this release: the account of the withdrawal is kept because the ten
  fixes are what made the rung possible to attempt again.

- **⚠ A TENTH SPELLING — a ternary's DEAD BRANCH read as a declaration — plus the mirror it exposed.**
  `useMock ? .target(name: "Stripe") : .executableTarget(name: "App")` had BOTH branches read as
  declarations, because each array element was sub-walked for `.target(…)` anywhere inside it. The dead
  branch claimed module Stripe, a stale `Sources/Stripe/` gave it a root, and a call into the real SDK
  read pure. Present in the shipped 0.26 engine too, on the same input, by a broader route.

  Every element must now BE a plain declaration call; anything else means the list **cannot be read**,
  which is what `packageManifestListsAreComplete` already said about the same array sixty lines away —
  the two agree now, and unreadable claims nothing.

  The mirror, found in the same round and introduced by the previous one: `PackageDescription.Package(…)`
  and `Target.target(…)` are ordinary spellings that were being rejected, so a package's OWN analyzed
  modules were named third-party blind spots. Both accepted; any other base is still refused, because
  `Foo.target(…)` is not a target declaration.

- **⚠ A NINTH SPELLING: a DEAD reference read as a declaration.** SwiftPM never validates an unused
  `let`, so a leftover `let legacyDeps: [Target.Dependency] = [.target(name: "Analytics")]` sits happily
  in a manifest that builds. Read as a declaration, and given a source root by a stale
  `Sources/Analytics/`, it claimed module Analytics — and a function calling into the real remote SDK
  vanished from `functions` with no ledger entry and no `invisible` hedge. **One dead line in a manifest,
  both disclosure channels off**, with the A/B differing by that line alone.

  The repair separates two questions that had been sharing one answer. `parsePackageTargets` collects
  `.target(…)` calls ANYWHERE, which is right for resolving a scan SCOPE — a stray one either names a
  real target (dedups harmlessly) or resolves to no sources. It is wrong for module IDENTITY, where a
  name alone is the whole answer. Identity now asks `parsePackageTargetDeclarations`, which returns only
  the elements of `Package(targets: [...])`, and returns **nil** rather than an empty list when that
  argument is hoisted or computed — "cannot be read" is not "declares nothing", and a caller that
  conflated them would claim nothing while believing it had claimed everything.

  Worth recording because it changes what the fallback plan was worth: this sin also exists in the
  SHIPPED 0.26 engine, and disabling directory inference would NOT have closed it — the phantom claim is
  name-derived, and 0.26's regex matches the dead reference just as readily.

- **⚠ AN EIGHTH SPELLING, and this one I reintroduced three hours after fixing it.** A path-less
  `.plugin(name: "Stripe")` beside a stale `Sources/Stripe/` claimed module Stripe and silenced a real
  SDK on both disclosure channels. `targetSourceDirs` was written to resolve a scan SCOPE, where a
  `.plugin` target is unreachable — plugins never appear in `dependencies:` — so it maps every non-test
  target to `Sources/<name>`. The hand-rolled parser that the consolidation deleted DID know about
  `Plugins/`; that line was round 3's own fix. Deleting the duplicate was right, and it took the one
  piece of knowledge the copy had that the original lacked.

  Fixed on the SEMANTICS rather than the layout: app code cannot `import` a plugin, and this engine's
  discovery excludes `Plugins/` outright, so a plugin declaration can never legitimately account for an
  analyzed file. `PackageTarget` now carries `isPlugin` and module identity skips those targets. Teaching
  a second place about directory conventions is what put the knowledge in two places to begin with.
- **`Source/` (singular) was a blind spot that isn't one.** One of SwiftPM's predefined source
  directories, unknown to the shared resolver, so an ANALYZED local module was named third-party — a
  false disclosure, the noise this whole thread began by trying to remove. Added as a candidate, which
  also means `--target` can now resolve packages using that layout instead of refusing them. The
  refusal's "tried" list grew by one entry and its test was updated to match, because a message that
  does not name everything it tried is the next defect.

- **⚠ A SEVENTH SPELLING, and it was the SEED: `internalModules` started life holding the package
  NAME.** A package name is not a module — and it is not even a declaration, since it comes from a
  first-`name:` regex over the manifest, falling back to the directory basename. When a package is named
  after the dependency it WRAPS, that seed marked a remote, never-analyzed module internal and silenced
  both disclosure channels.

  **Live on firefox-ios at HEAD**, which is how it was found rather than reasoned: its `Package.swift`
  declares `name: "Danger"` and wraps `.product(name: "Danger", package: "swift")`. Across
  `Dangerfile.swift`'s 41 report functions, every one hedged `DangerSwiftCoverage` — the sibling import
  in the SAME file — and none hedged `Danger`, its dominant one, which was absent from the 53-entry
  ledger entirely. Everything reached through the real Danger SDK read pure with nothing disclosed. The
  seed predates this session; the within-file control is what makes it unarguable. Gone: if a manifest
  genuinely declares a target of that name, the ordinary rule claims it on a declaration and a source
  root rather than on what the package happens to be called.
- **…and a hoisted dependency array was read as a second declaration.** `parsePackageTargets` collects
  `.target(…)` calls anywhere in the file — right for resolving a scan SCOPE, where a stray one dedups
  harmlessly, and wrong for deciding module IDENTITY. `let coreDeps: [Target.Dependency] = [.target(name:
  "Core")]` (an idiom the parser's own comment calls ordinary) widened Core's claimed roots to the
  conventional `Sources/Core`, so a stale directory of that name could claim a module whose real sources
  (`path: "Modules/Core"`) were never scanned. A real manifest declares each target once, so a
  `path:`-carrying declaration now settles that name and the convention-derived phantoms are dropped.
  Reusing a tested function for a purpose it was not written for is its own risk; this is what it cost.

- **⚠ SIX SILENT UNDER-REPORTS FROM ONE DERIVATION, and the cause was that there were TWO manifest
  parsers in this codebase.** `internalModules` decides whether a module was analyzed; it gates the κ
  coverage ledger AND the per-function `invisible` hedge, and `invisible` is the only thing between an
  unresolved call into a blind module and a ⟨0.21⟩ purity claim. Across four review rounds it produced a
  cardinal sin in six spellings, each found in the fix for the last: every entry of `<root>/Sources/`
  taken on trust; any `Sources/<X>/` anywhere; a `.testTarget`/`.plugin`/`path:`-relocated declaration
  read as a source root; a commented-out `.target(…)` read as live; the first `name:` in a declaration's
  span, which for a computed target name is a DEPENDENCY's `.product(name:)` — by construction a real
  third-party module; and, in the other direction, relative paths making the walk stop before the
  manifest, so candor-swift called its own `CandorCore` a blind spot.

  Every one of those was a rediscovery of something `parsePackageTargets` — the SwiftSyntax manifest
  parser already in CandorCore, already covered by tests because `--target` depends on it — handles
  correctly. The hand-rolled scan sitting a few files away from it was the defect; the six spellings were
  symptoms. It is deleted. Targets now come from that parser and their directories from
  `targetSourceDirs`, which also knows SwiftPM's bare `<name>/` fallback the copy had never heard of.
  `Self.literal` returns nil for anything that is not a plain string literal, so a computed name yields
  no target rather than a wrong one — safe by construction rather than by my remembering to check.

  All six fixtures disclose, the controls stay clean, candor-swift scanned relatively does not flag its
  own `CandorCore`, NetNewsWire iOS's uncovered set is byte-identical at 14 (from 31 before this work),
  and WordPress-iOS's 2570 files still scan in 46s.
- **⚠ THE SAME CARDINAL SIN IN TWO MORE SPELLINGS — one of them inside the fix for the last one.**
  A third review round measured both on the built binary:
  - **(a)** the pre-existing root rule inserted EVERY entry of `<root>/Sources/` into `internalModules`
    with no manifest check, so a manifest-less `.xcodeproj`-shaped tree with `Sources/Stripe/Shim.swift`
    reported **zero effectful functions** — `chargeCard` absent under ⟨0.21⟩, no ledger, no `invisible`.
    Shipped since ≤0.10; not a regression, but live, and the previous round's comment had waved at it as
    "the same exposure the root rule already accepts" — documented rather than measured.
  - **(b)** the NEW guard accepted a `.testTarget`/`.plugin`/`path:`-relocated declaration as proof that
    `Sources/<X>` is that target's source root, when its sources live in `Tests/<X>`, `Plugins/<X>`, or
    wherever `path:` says. A `.testTarget(name: "Stripe")` beside `Sources/Stripe/` silenced everything.

  **The rule that closes both, and the one the previous repair claimed while not implementing:** a module
  is internal when an analyzed file lives under a DECLARED TARGET'S ACTUAL SOURCE ROOT — `path:` when
  given, else SPM's per-kind default. Not a directory that looks like one. **In an Xcode tree a folder is
  not a module** (an app target compiles everything into one), so `Sources/<X>` ⇒ module X is honoured
  only where an SPM manifest says so — which makes the strict rule correct in both directions rather than
  merely safe in one.

  Caught in the other direction while checking it: scanned RELATIVELY, the walk up from `./Sources/X`
  stopped at `.` before reaching the manifest, so candor-swift reported its own `CandorCore` as an
  uncovered third-party module. Paths are standardized first. Found by scanning this engine with itself;
  NetNewsWire's uncovered set is byte-identical across the change.

- **⚠ The κ coverage ledger named modules the scan had just ANALYZED — and the first fix for it was a
  CARDINAL SIN.** On a `--target`-scoped NetNewsWire scan the ledger listed 31 uncovered modules
  including `RSCore` (20 analyzed files in that very report), `Account` (53) and `NewsBlur` (7), saying
  their effects were "INVISIBLE to the scan" and advising work that was already done. A false disclosure
  spends the reader's trust in the ledger that carries the REAL blind spots.

  The first repair took any analyzed path segment `Sources/<X>/` as proof module X had been read. **It
  proves a DIRECTORY named X was read.** `internalModules` gates BOTH disclosure channels — the ledger
  and the per-function `invisible` set, which is the only thing between an unresolved call into a blind
  module and a purity claim — so the fixture is one directory name: `App/Sources/Stripe/Shim.swift`
  importing `Stripe` and calling `StripeClient()` reported **zero effectful functions, no ledger, no
  `invisible`**, while `App/Sources/StripeIntegration/` disclosed both. Naming an integration folder
  after the SDK it wraps is ordinary in the `.xcodeproj` trees `--target` serves. Caught by a go/no-go
  re-review, reproduced on the shipped binary before believing it.

  The sound rule: a `Sources/<X>/` counts only when it IS an SPM target root — an ancestor
  `Package.swift` directly above that `Sources/` declaring a target named X. NetNewsWire's
  `Modules/Account/Package.swift` declares `Account`, so the win is unchanged at 31 → 14; the Stripe
  fixture's root manifest declares `App`, so nothing is silenced. It also drops the flat-layout artefact
  where `Sources/main.swift` inserted a FILENAME as a module.
- **A labelled `for:` now wins over an unlabelled positional in the capture media type.** Reading the
  first argument that could be a media type found `.builtInWideAngleCamera` in
  `AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)` — the commonest setup
  call in AVFoundation — judged the medium undetermined, and charged Mic to a camera-only function. The
  exact complaint the deferral was built to kill, returning through a different overload. The unlabelled
  arm still matters (`devices(.audio)`) and stays, as the fallback it should always have been.
- **⚠ CARDINAL SIN, found by a go/no-go review of THIS release's own fabrication fix: a computed media
  type was settled by an unrelated sibling call.** A function opening `AVCaptureDevice.default(for:
  .video)` and, two lines later, `AVCaptureDevice.default(for: kind)` reported `[Camera]` — the possible
  Mic reach absent from `functions`, no `Unknown`, nothing in the coverage ledger, and
  `privacy-manifest --verify` telling the developer to declare only the camera key for a function that
  opens a microphone at runtime. Confirmed by running the shipped binary before fixing.

  One flag was doing two jobs. Deferring the ambiguous case to whole-body resolution is right for a call
  with NO media argument (a bare `AVCaptureSession()` — the medium comes from the devices added beside
  it, so a sibling `.video` genuinely does settle it) and wrong for a call whose media argument IS
  present and computed: that is an independent capture source nothing else in the function speaks for.
  `mediaTypeArgKind` is now three-valued — determined / undetermined / absent — and only `absent` defers.
  The fabrication this deferral was introduced to kill (Bitwarden's camera-only QR scanner charged Mic)
  stays killed, pinned as the floor beside the new test. **This is the measured shape this project keeps
  hitting: the silent under-report introduced BY the over-report fix, invisible to the fixture that
  proved the over-report closed.**
- **⚠ …and a second silent under-report in the platform prune: `os(OSX)` is LIVE Swift.** It is the
  legacy spelling of `os(macOS)` and Swift 6.3 still compiles its body on macOS — verified with
  `swiftc`, not assumed. Comparing the condition token to the platform name alone judged such a file to
  compile to nothing on a macOS target, dropped it from the scope, and left its functions absent from
  `functions` — a ⟨0.21⟩ purity claim over live code, with the stderr count asserting a justification
  false for that file. Legacy Mac codebases are where the spelling survives, and where the Apple-events
  reach lives. One-line alias, with a control proving the condition is still correctly inactive on iOS.
- **`SPEC-EXTENSION-privacy.md` contradicted itself and the code in four places**, all found by the same
  review: "two keys stay unmodelled" (it is one — `NSCriticalMessagingUsageDescription` is modelled on
  the entitlement basis, and the count that drifted sits directly under the paragraph explaining that
  the printed figure is the authority BECAUSE hand-maintained counts drift); "`LocalNetwork` is
  deliberately absent" (it is modelled now, on the constant basis — decided by the host literal, not the
  type, which is what made it earnable rather than a guess); "per-target scoping is a future refinement"
  (it shipped); and a `privacy/3` wire id in prose while every report emits `privacy/2` — the `### N-th
  wave` headings are drafting labels, and the doc now says so rather than inviting the misreading again.

- **⚠ The scan's SCOPE now travels with the report (`scope`, SPEC-EXTENSION-privacy.md).** `--target`
  scopes the SCAN; the `privacy-manifest --verify` that follows reads a REPORT and a plist, so
  everything the scan learned about which binary this is had to be in the artifact or it was lost — and
  it was lost. The verify re-discovered `.entitlements` by walking the plist's directory, found several
  on exactly the multi-target repos `--target` exists for, refused to guess, and left the
  entitlement-sourced keys unchecked. Measured on NetNewsWire: eight `.entitlements` in the tree, one
  key never checked, on both the iOS and the Mac answer.

  Narrowing that SEARCH would still be a search. `CODE_SIGN_ENTITLEMENTS` NAMES the file, per target,
  which is the answer the question was always asking for. The `.xcodeproj` resolver reads it from the
  target's build settings — its own `XCBuildConfiguration` dictionaries and its `baseConfigurationReference`
  xcconfig chain, `#include`s followed, the Xcode 16 synchronized-folder spelling included — and the
  report carries `scope: {target, project, entitlements}`. The verify prefers it and states the
  provenance on a pass as well as a finding, because an entitlements check that silently read the wrong
  target's file is the failure this removes.

  **An undefined build variable expands to the empty string**, which is Xcode's rule and the thing that
  makes this exact rather than a guess: NetNewsWire writes
  `iOS/Resources/NetNewsWire$(DEVELOPER_ENTITLEMENTS).entitlements`, and `DEVELOPER_ENTITLEMENTS` lives
  only in a personal file outside the checkout, so a clone resolves the release entitlements — which is
  what that checkout builds. The iOS and Mac targets resolve files with the SAME basename in different
  directories; discovery could never have told them apart. One shared settings walker now serves this
  and the platform prune, so there is no second copy of the xcconfig-chain reader.

  Fail-safe throughout: `entitlements` is emitted only when the resolved path names a file that EXISTS,
  a recorded path that has since gone falls back to discovery rather than checking nothing, and the key
  is omitted entirely when no scope was applied — so an unscoped report is byte-unchanged.

- **A `--target` refusal on a GENERATED-project repo was a dead end.** bitwarden/ios builds its Xcode
  project with XcodeGen, so a fresh clone has no `.xcodeproj` at all and the refusal said only "needs a
  Package.swift or an .xcodeproj … neither found" — accurate, and useless to a user whose repo is
  perfectly ordinary. The spec file is sitting in the same directory; the refusal now names it and the
  command that turns it into a project, then says to re-run the same `--target`. It names EVERY spec
  rather than picking one — bitwarden has five and the alphabetically-first builds the Authenticator,
  not the app, so suggesting one command is the same guess this resolver refuses to make everywhere
  else. `project.yml`/`Project.swift`/`Tuist.swift` are recognised too. Pinned with its control: a repo
  with Swift sources and no generator still gets the plain message and no advice it cannot act on.

- **⚠ `--target` on an `.xcodeproj` resolved the local-package closure ONE HOP SHORT — found by running
  it on NetNewsWire.** `Modules/` holds **17** local packages; the scope resolved **14**. The three
  missing were exactly those no app TARGET names directly — `CloudKitSync`, `FeedFinder`, `NewsBlur` —
  reachable only through `Account`. `NewsBlurAPICaller` is the app's sync layer, so the scoped scan
  analyzed the app minus its network client.

  The cause was one spelling. The walk followed `.product(name:package:)` edges, which is what its own
  comment claimed, and Account writes every dependency as a **bare string** (`.package(path:
  "../NewsBlur")` beside a plain `"NewsBlur"` in the target) — SwiftPM resolves a bare name against a
  dependency package's products, and `targetClosure` drops a name its own package does not declare.
  That drop is right on the SPM `--target` path, where "not declared here" does mean "no sources in this
  tree", and wrong on the `.xcodeproj` path, where the sibling package is three directories away. Bare
  names that match no in-package target now go through the same local-product index the `.product(…)`
  edges use.

  **Not a purity claim** — the import ledger still disclosed all three as uncovered modules, so nothing
  read as pure. The scope was simply smaller than the product. And the fix is disclosure-positive in the
  other direction too: a bare name matching no local product now reaches the REMOTE counter instead of
  being dropped at closure level, where it reached no counter at all. Measured after: NetNewsWire iOS
  422 → 441 files (17 packages, 2 remote), Mac 449 → 468; the only file now in neither app's scope is
  `buildscripts/VerifyNoBS.swift`, which is a build script. The A/B that motivated `--target` is
  unchanged — whole-repo verify against the iOS plist still reports the false AppleEvents
  under-declaration, the scoped one still passes. Both new tests were run against the pre-fix code and
  fail there.

- **⚠ Flip #18: the `#include` chain was followed ONE LEVEL.** A three-deep split config —
  `App.xcconfig` → `Configs/mid.xcconfig` (declares) → `deep.xcconfig` (undeclares) — resolves EMPTY at
  build time, because a later include wins. Reading one level saw the declaration and never the
  undeclare, so the key counted as declared and the verify passed. The consistency rule would have
  caught it had the file been read at all; the defect was purely the depth bound, and three-deep
  xcconfig chains are an ordinary layout. Now followed to the end, cycle-safe and depth-capped, with the
  containment check on every hop.
- **⚠ Sensor use reachable only from Objective-C was invisible with NO caveat.** A target with one
  trivial `.swift` file beside a `.m` calling `AVCaptureDevice` verified `✓ (0 effects)`, exit 0, against
  an empty plist — and nothing said that non-Swift sources had not been read. The uncovered-MODULE
  ledger could not fire, because nothing Swift imported anything uncovered: the code simply was not
  Swift. Mixed-language apps are most mature iOS apps. Now counted and disclosed as a conditionality,
  bounded by the same project-root walk the build-settings reader uses. Measured: 0 on IceCubesApp and
  duckduckgo (pure Swift), 129 on WordPress-iOS.
- **…and THREE walks anchored on the plist searched trees that are not the app's — one of them at 72
  seconds a call.** Each looked for a project root above the plist and then read whatever it was pointed
  at, so a plist handed to `--verify` from a directory that is not a checkout — a temp directory,
  `/tmp`, an extracted archive — searched somebody else's: the non-Swift source count at **21 minutes
  for one `swift test` case**, the `.entitlements` discovery at **233 seconds**, and the build-settings
  reader's ancestor walk at **72 seconds per verify**. Together that is most of why this suite ran for
  an hour instead of ten minutes.
  - **The rule, applied three times: no checkout ⇒ the ancestors are not this app's directories.** One
    shared `projectRootAbove` now gates all three. The count is not taken and says so
    (`nonSwiftSourcesCounted: false` on the JSON channel, its own ⚠ on the console, printed even when
    nothing else is conditional — a clean verify with no caveat is exactly the case it exists for);
    "beside" reverts to literally beside for the entitlements file; and the build-settings walk reads
    the plist's own directory only. Falling back to the plist's directory fixes nothing on its own,
    because that directory IS `$TMPDIR` in the case that produced the 21 minutes, and a depth cap would
    trade the cost for an under-count — the wrong currency, since the count is a DISCLOSURE and a quiet
    `0` is a "nothing unread here" the run has no grounds for. Direction check on the build-settings
    half: what is lost is an `.xcconfig` above a plist in a tree with NONE of the five markers, which
    then reads as undeclared — an over-report, not a silent under-report. Where a root IS found nothing
    changes, verified end to end.
  - **`contentsOfDirectory(at:)` vs `(atPath:)` was worth 70 of those 72 seconds.** The URL variant
    builds a `URL` and stats every entry; sampling one `--verify` put every second inside
    `_FSURLCreateWithPathAndExtendedAttributes`. The marker test only needs names. (The directory it was
    listing had 185,000 entries — 130,000 of them candor's own leaked test fixtures, which is a
    separate housekeeping item now recorded.)
- **⚠ The over-report round, continued — the two remaining rows that asserted keys Apple does not
  require.** Both settled by fetching Apple's own pages, both verified on the corpus:
  - **`NSAppleEventDescriptor` charged the SEND-only key to RECEIVE-side code.** Apple's key page:
    *"This key is required if your app uses APIs that send Apple events"* — and the descriptor is the
    wrapper BOTH sides touch. Measured on NetNewsWire: the evidence candor printed for
    `NSAppleEventsUsageDescription` was `AppDelegate.getURL`, the kAEGetURL receive handler every Mac
    app with a custom URL scheme installs. The type is out of the flat table; the effect now rides the
    one member that transmits (`sendEvent(options:timeout:)` — member-gated like `GKLocalPlayer`), the
    C send route (`AESendMessage`, a new kappaFree row), and the send-by-design types (`NSAppleScript`
    kept — a script body is invisible to static analysis — plus `SBApplication`, whose class page says
    "send Apple events" in terms, previously unmodelled). NetNewsWire's genuine send
    (`SendToBlogEditorApp.send`) still charges; its receive-only half no longer does.
  - **EventKit UI's key requirement changed with the OS, and candor asserted the old half
    unconditionally.** Apple, "Accessing the event store": *"EventKitUI presents chooser and editor UI
    outside of your app's process on iOS 17 and later. Your app can use EventKitUI without requesting
    write-only or full calendar access."* Below iOS 17 the key IS required, and candor cannot see a
    deployment target — so `EKEventEditViewController`/`EKCalendarChooser` are now a SPLIT effect,
    `CalendarUI` (parent `Calendar`, same acceptable keys, `EFFECT_SPLIT_PARENT` disclosure), and the
    verify raises an undeclared key as a NAMED CONDITION: a ⚠ carrying "required only when the
    deployment target is below iOS 17…", exit code unchanged, `conditionallyUnderDeclared` on the JSON
    channel, and a verdict line that says "no MODELLED capability is provably missing" rather than
    over-claiming. Not keyless (the ContactsPicker shape needs an UNCONDITIONAL Apple statement; this
    one is version-fenced, and keyless would silently under-report every pre-17 app), not a hard ✗ (a
    false misconfiguration claim against every 17+-only app). The reader holds the one fact that
    settles it, so the verify hands them exactly that question.

- **`--target` now resolves `.xcodeproj` targets — the audience privacy-manifest is promoted to.**
  It resolved only against a `Package.swift` and exited 2 on every Xcode-project repo, so those scans
  stayed whole-repo and charged each shipped product with every other one's sensors: NetNewsWire's iOS
  plist was charged `NSAppleEventsUsageDescription` from Mac-only code, Focus's plist was charged
  Speech reached from firefox's QuickAnswers code in a sibling project (both measured, both false, both
  gone under scoping — and the IceCubes/DuckDuckGo/WordPress app targets keep their full
  Camera/Photos/Mic/Speech reach under scoping, measured, because the fix that loses real reach is
  worse than the false alarm). The pbxproj is parsed by a hand-written OpenStep reader sharing the
  build-settings evaluator's comment stripper — no `plutil`, so the Linux leg behaves identically.
  Resolution covers the classic Sources-phase/group-tree form and Xcode 16 synchronized folders with
  both halves of their per-target membership exceptions, plus the in-project dependency closure.
  SwiftPM keeps priority whenever the manifest declares the name; the fallback states which resolver
  answered. Every failure REFUSES (exit 2) — unparseable project, unknown name (listing the real
  targets, applications first), dangling reference, missing synchronized folder — because a scope
  silently resolved short is a purity claim over the files it dropped.

  **Which package dependencies resolve, and which are disclosed.** LOCAL Swift packages — drag-in
  `wrapper` file references, `XCLocalSwiftPackageReference`s, and packages sitting in a synchronized
  folder's subdirectories (NetNewsWire's `Modules/`) — resolve INTO the scope: the product's targets,
  their in-package closure, and `.product(…)` edges between local packages, transitively. This was a
  stated boundary first and the measurement killed it: IceCubesApp's app target is a thin shell over
  `Packages/*`, and scoping analyzed `[Notify]` while the app's real Camera/Photos reach sat beside a
  green tick as a conditionality footnote. REMOTE packages (and cross-project target dependencies)
  stay outside — counted in the scope note and κ-disclosed as uncovered, never silently pure. A local
  product that cannot be resolved soundly REFUSES rather than narrowing the scan; a manifest that
  builds its lists in code (WordPress's `XcodeSupport.products`) is read by
  `swift package dump-package` — SwiftPM itself — and that execution is disclosed in the scope note.
  When the target's build settings name its platform (SDKROOT/SUPPORTED_PLATFORMS, xcconfig
  `#include` chains followed), files whose every top-level declaration sits in `#if os(…)` clauses
  provably false for it are excluded — RSCore's Apple-events code is a member of the package but
  compiles to nothing on iOS, and without this the false finding returned through the packages the
  scoping had just resolved. Undecidable conditions (`canImport`, custom flags) always keep the file.

- **⟨0.27⟩ `zeroMatch` on the verdict document (SPEC §4, conformance PART 36).** The zero-match list —
  a rule whose scope bound no function — now rides the `--gate-json` document on BOTH routes (scan and
  `gate --report`), code-point sorted via the UTF-8 view (Swift's default String `<` is canonical order,
  and a Swift String cannot hold a lone surrogate, so the UTF-8 comparison is not lossy), deduplicated,
  omitted when empty; it was stderr-only in all five engines. Never on the refusal document: the stash
  is written by the one `evaluateGate` a run performs, and a refused run never evaluates.

- **⟨0.27⟩ …and the SCAN route's COMPOSED document now carries `unevaluated` too (SPEC §3.1, PART 36
  row (a4), no longer waived).** A certain AS-EFF-005 beside a refused policy exited 1 with the
  violation and NOTHING saying the policy had never run — so a consumer reading `violations` with no
  `unevaluated` beside it takes the document as *the policy ran and this is all it found*. Every rule of
  the refused policy is now listed, raw line verbatim, the unhonourable one(s) with their specific cause
  and the rest with a `why` naming the whole-policy refusal; an unreadable file gets one entry for the
  whole policy, because an exit-1 document with an EMPTY list makes the same false claim in a quieter
  way. This engine's composed document was already right about the other half (no `refused`/`reason`
  beside `violations`), and a sole refusal is unchanged: exit 2, refusal document, its own list.
- **⚠ Flip #17: a Debug-only build setting counted as DECLARED, and the App Store archive is Release.**
  Verified end to end — `✓ every MODELLED capability is declared`, exit 0, on a project whose Release
  configuration ships no camera key. It is one click in Xcode's per-config editor, and it was invisible
  because the statement splitter threw `{`/`}` away, taking the block structure and the `name = Debug;`
  line with it. Configuration blocks are now parsed and attributed by name; a key absent from Release is
  disclosed, not counted. Only fires when the file HAS a Release configuration, so a project using
  custom names is not told its keys are missing.
- **⚠ ARKit and VisionKit were absent from the classifier entirely** — every AR app and document scanner
  verified clean with "0 effects" against an empty plist, and ARKit does not merely get rejected, it
  TRAPS at runtime without `NSCameraUsageDescription`.
- **⚠ A non-string plist value counted as a declaration.** `<key>NSCameraUsageDescription</key><false/>`
  verified green; Apple does not accept it. Only a non-empty string is a usage description.
- **THE OVER-REPORT ROUND — six ways candor told a shipping app it was broken.** All found by running
  the verb on apps it had NOT been developed against, which is the only way an over-report surfaces:
  - the system **contacts and photo pickers** were charged usage keys. Apple, on the contacts picker:
    *"The app using contact picker view does not need access to the user's contacts."* PHPicker is the
    same out-of-process design. Both are now keyless effects — the reach is still reported.
  - **`GKLocalPlayer` authentication** — the first line of every Game Center game — was charged the
    friend-list key. Member-gated to the friends APIs, like `HKObjectType.clinicalType`.
  - **`CLGeocoder`** was charged Location though it converts coordinates the CALLER supplies, and
    **`INVoiceShortcutCenter`** was charged Siri though managing an app's own shortcuts sends Siri no
    user data. Two shipping browsers were told their manifests were wrong on the latter.
  - **a labelled `mediaType:` argument went unread**, so `DiscoverySession(deviceTypes:mediaType:…)`
    fell through to "ambiguous" and fabricated Mic on a camera-only QR scanner.
  - **`AVCaptureSession` is a coordinator, not a capture.** It captures nothing until an input built
    from an `AVCaptureDevice` is added, and that call carries the media type — so the session
    contributed no information the device call does not, while over-disclosing Mic on every function
    that merely touched one, including pure teardown. A member denylist did not hold (`.forEach` on
    `session.outputs` is a member call like any other), which was the signal that the TYPE was the wrong
    place to ask. Capture ambiguity is now resolved per FUNCTION: a determinate device call in the same
    body settles it, and only a genuinely undetermined capture still over-discloses both.
  - **test code sitting beside its sources** was cited as evidence a shipping manifest was wrong. Now
    excluded by `import XCTest`/`import Testing` — deliberately NOT by filename, because `ABTests.swift`
    is production code and dropping it would be the cardinal sin this filter exists to avoid.
- **A same-file build variable read as a missing key.** `INFOPLIST_KEY_… = $(SHARED_TEXT)` with
  `SHARED_TEXT` defined two lines above is a real declaration; it was discarded with NO disclosure at
  all — silence in the false-alarm direction. Same-file variables are now substituted, one level.
- **The over-declaration warning no longer reads as "delete this key."** Several keys are required by
  framework-mediated access with no call site — a web view's geolocation, a share sheet's Save Image —
  and acting on the old phrasing crashes the app at the share sheet.


- **CI-only: the plutil differential ran on Linux and reported 38 false disagreements.** Its skip asked
  whether `/usr/bin/plutil` EXISTS — and the Linux CI image has one (libplist's) that does not accept
  Apple's `-convert json`. So the test ran, every generated case "failed to parse", and the battery
  claimed 38 disagreements that were one missing tool. Asking whether the binary is there is not the same
  question as whether it can answer. The skip is now a platform guard AND a capability probe (convert a
  trivial old-style plist and check the value comes back), as one condition so neither platform compiles
  unreachable code. The `checked` assertion — 0 cells compared, 38 claimed — is what caught it.

- **The sink guard now uses the engine's own discovery and loader** (`discoverConfigFile` +
  `loadCandorConfig`) rather than re-deriving the walk and the parse. The hand-written copy anchored an
  out-of-tree `CANDOR_CONFIG` one level too high and split `deps` on `:` alone; a second parser is a
  second set of holes.
- **⚠ `gate --report` enumerated the config channel from the REPORT's directory** while this verb's
  policy ladder discovers it from the CWD — a different question, so a config-declared policy was
  destroyed at exit 0.

- **A split narrows every policy that named the parent, silently — now disclosed.** `MotionRaw` was
  split out of `Motion` because Apple requires no usage key for the raw CoreMotion stream, which is
  correct and means an existing `deny Motion` — written by an operator who meant "no CoreMotion in this
  layer" — now PASSES a `CMMotionManager` reach while still binding, still evaluating, and still
  reporting nothing. That is a guard the operator believes is on, which is the ⟨0.24⟩ zero-match shape
  one level up, so it gets the same remedy: a stderr note naming the functions that reach the split-off
  effect and the rule to add. Verdict and exit code untouched; silent when both are denied, when neither
  is, or when nothing reaches it.
- **⚠ Flip #15 in the build-settings evaluator: the comment strippers and the statement splitter each
  tracked quotes SEPARATELY**, so any one desynchronising corrupted everything after it. A stray quote in
  a line comment — `// the "shared config` — made the block stripper read the following `/* … */` as
  string content, so a COMMENTED-OUT key was reported as declared: verified end to end through the
  shipped binary as "every MODELLED capability is declared", exit 0, on an app whose plist has none. That
  is the flip the file's own docstring records as already closed, back through a different door. The
  mirror reproduced too (`// see the note /* about camera` lost every declaration after it), as did a
  multi-line quoted value swallowing a later undeclare. Now ONE state machine, which cannot disagree with
  itself, and which handles multi-line string literals for free.
- **⚠ Flip #16: an `#include` line could not open a block comment.** The `#include` branch copied its
  whole line VERBATIM — to preserve the directive — so a `/*` sitting on that line never registered and
  the commented-out key after it was reported as DECLARED. The identical file without the include line
  answered correctly, which is what makes it diagnostic. Only the DIRECTIVE is a directive now: the token
  is emitted and the scan continues in normal mode, so quotes, `//` and `/*` after an include behave as
  they do anywhere else. A bare `hasPrefix` also matched `#includes` and `#include_foo`, which are not
  the directive; xcconfig's optional `#include?` still is. Identical answers on 129 real build-settings
  files, and the plutil differential stays green.
- **⚠ The collision guard keyed on the FLAG**, so a policy declared by `.candor/config` — the checked-in
  form CI uses — was invisible to it: `--gate-json <that policy>` destroyed it and exited 0 with
  `"ok": true`, in all four engines. It now enumerates every channel, including the `gate` verb's
  `--report`, which §3.3.1 names as an input.
- **An unreadable config was silently "no config" on the QUERY route**, dropping whatever it declared —
  a policy, a baseline, an engine pin. The scan route already refused; §3.4's posture does not vary by
  verb.
- **The `deps` splitter became Unicode-aware and refused a working config** — a dep PATH containing a
  non-breaking space was split into two nonexistent ones and the run exited 2, where java and rust loaded
  it. It also disagreed with this engine's own `CANDOR_DEPS` splitter. Paths separate on ASCII whitespace;
  only the key/value split is Unicode-aware.
- **Every keyless effect printed `Notify`'s reason.** `MotionRaw → (no Info.plist key — notifications
  gate at runtime via requestAuthorization)` is a wrong explanation attached to a right answer, which is
  the shape a reader learns to distrust. One reason per effect now.

- **A version is ASCII digits, and `Character.isNumber` is not.** `engine ٣.٣` (Arabic-Indic) and
  `engine ².0` NORMALISED as versions, so they read as a MISMATCH rather than MALFORMED — and that
  difference is load-bearing, because the "an unreadable unqualified line is not hidden by a qualified
  pin" rule keys on the normaliser REFUSING. Beside a good qualified pin the junk line was handed over
  silently and the run passed at **exit 0** while three engines exited 2. Alone, every engine already
  refused, which is why it survived a review and a five-engine matrix: only the paired shape shows it.
  Found by writing the pin grammar's first UNIT test, which contradicted an end-to-end measurement I had
  read as a refutation. candor-agents had the same defect (`str.isdigit()`); both fixed, five-way now.
- **The pin grammar moves to CandorCore** (`EnginePin.swift`), for the reason two cardinal sins already
  gave today: it was in the executable target, which SwiftPM cannot `@testable import`, so the only
  instrument that could reach it was a forty-minute cross-engine suite with one row per rule.
  `EnginePinTests` carries the fifteen spellings that matrix covered by hand.

- **⚠ `MotionRaw` was classified, gated on, and then dropped before the report.** The CoreMotion split
  shipped without an `Effect` case, so `EffectSet.init`'s `compactMap` discarded it at serialisation and
  a function whose only effect was the raw accelerometer stream serialised as `inferred: []` — under
  ⟨0.21⟩ a positive purity claim about a function with a live sensor reach. The two gate routes
  DISAGREED on the same policy and the same code (live scan exit 1, `gate --report` exit 0), because one
  reads the in-process effect set and the other reads the report the effect never reached. Removing an
  over-report had replaced it with silence, which is the worse half. `Effect` and `EffectSet` move to
  CandorCore — they were in the executable target, which SwiftPM cannot `@testable import`, so the last
  and most consequential copy of the vocabulary was untestable by construction; that is why the same
  failure had already happened once, to nine families at `privacy/3`. `EffectVocabularyTests` now pins
  the round-trip in both directions.
- **The `--gate-json` sink could be armed over the gate's own inputs.** `--policy P --gate-json P` armed
  the fail-closed refusal over `P`, the now-JSON policy parsed as zero rules, and a run that exits 1 on
  the same code exited **0 with `"ok": true`** — a machine-readable all-clear produced by deleting the
  question. Introduced by the arming commit itself: before it the sink was written only on a refusal, so
  there was nothing to destroy. Aimed at `<target>/.candor/config` the same mechanism deleted the config
  that DECLARED the policy. Now refused (exit 2, nothing written), with sameness resolved as artifacts —
  symlinks and `./` spellings included — and `.candor/config` refused by shape wherever it is.
- **Arming moved ahead of every exit, including usage errors.** It ran after the flag loop, so
  `--gate-json G --frobnicate` wrote a refusal into `G` while `--frobnicate --gate-json G` left the
  previous run's green at `G`: the contract depended on argv ORDER. SPEC §3.3 names an unknown flag as a
  broken-gate-config exit-2 cause. The `gate` verb registered a sink but never armed at all — and its
  own comment explained why registering is not arming.
- **A `--gate-json -` consumer got zero bytes on two exit paths** (unknown flag, nonexistent target)
  while an unreadable policy on the same sink produced a proper refusal — same run, same sink, three
  different answers. All three now emit exactly one refusal document.
- **The build-settings reader is a real evaluator, not a substring scan.** Eight further cardinal-sin
  flips, all with one root: it asked "does this text appear on this line" when the question is "what
  does this assignment evaluate to". A key name inside another setting's quoted value declared the key;
  two settings on one line broke BOTH honesty halves at once (the empty one read as declared, the
  genuine one was never seen); only the first `[cond]` group was skipped; a `/*` inside a quoted search
  path opened a comment that swallowed a later undeclare; a commented-out `#include` was still followed;
  and a symlinked include escaped the project tree. It now strips comments with quote awareness, splits
  into statements, and parses `NAME[cond][cond] = VALUE` with quote and bracket depth tracked. **Moved
  to CandorCore** — like the effect vocabulary it was untestable by construction, which is why three
  rewrites produced fourteen flips with no test ever going red; `BuildSettingsTests` now carries every
  one. Verified against the previous evaluator on 129 real build-settings files: identical answers.
- **Last-assignment-wins is replaced by a consistency rule.** A key assigned a real value in one place
  and left empty in another is no longer declared by whichever file was read last — an App Store archive
  is Release, and the engine cannot tell which configuration ships without the build graph. It reports
  the key as not declared and DISCLOSES the disagreement, on stderr and in the verdict JSON, because an
  inconsistent declaration is a real finding about the project rather than a limit of the reader.
- **A NO-BREAK SPACE hid an engine pin.** Config lines split on ASCII space/tab only, so
  `engine\u00A00.26.0` — what you get pasting a config out of a rendered doc — became one token, was
  reported as an "unknown config key 'engine '", and the pin went silently unenforced while a MISMATCHED
  version passed at exit 0. A false disclosure over a fail-open. Now Unicode whitespace, matching the
  other four engines; pinned five-way by conformance PART 33.
- **A second positional silently replaced the scan target** — `candor-swift . rep.json` scanned
  `rep.json` and said nothing about `.`. Now a usage error naming both.


- **`CMMotionManager` requires no usage key, and candor said it did** — reporting a shipping app as
  under-declared. Apple's `NSMotionUsageDescription` page names four APIs (`CMSensorRecorder`,
  `CMPedometer`, `CMMotionActivityManager`, `CMMovementDisorderManager`); `CMMotionManager` references
  none. The raw stream now has its own effect with no key — the access is still reported, it just isn't
  a manifest requirement. Reading Apple's list also found `CMMovementDisorderManager` mapped nowhere.
- **The build-settings reader is a value evaluator now, not a substring scanner** — it flipped to the
  cardinal sin seven more ways, every one a way somebody turns a key off or splits a file: last-wins
  empty (the Debug-declares/Release-does-not shape, and an archive is Release), CRLF resurrecting both
  earlier fixes, a `[sdk=…]` condition swallowing the `=`, `${FOO}`/`$FOO`, an unclosed `/*`, and an
  unmarked tree searching shared ancestors. Also stopped treating `#`/`//` inside a quoted value as a
  comment, which had judged real declarations empty.
- **Arming, not sink-registration.** A kill mid-run and a bare `exit(2)` both left the previous verdict;
  registering a sink only covers refusals that route through it, and enumerating exits keeps missing one.

- **A refusal must never leave the last run's green: `--gate-json` is now armed FAIL-CLOSED at run
  start.** With a mismatched or unreadable `engine` pin this engine exited 2 and left the PREVIOUS run's
  verdict document on disk, so a CI wrapper reading the artifact rather than the exit code reported a
  **pass over a run that refused** — from the release's flagship guard. Arming at the start makes it a
  class fix rather than a branch fix: every exit path leaves a refusal unless the run got far enough to
  replace it. candor-java's `armGateJson` is the model.
- **The build-settings reader flipped to the cardinal sin twice**, both by *disabling* a key — the way
  a person actually turns one off. A commented-out `INFOPLIST_KEY_…` and `= $(inherited)` each counted
  as declared, silencing the App-Store-rejection finding the verb exists to raise. The directory walk
  also had no boundary, so a stray `.xcconfig` in a shared parent satisfied the verify. Fixed, along
  with the false-alarm direction: `sdk=` conditionals and `#include`d configs now count, and `--json`
  carries `declaredViaBuildSettings` so a machine consumer can tell a plist declaration from a build
  setting seen up the tree — those are not the same claim.

- **A bare `engine <impl>` still split the family five ways.** `engine swift` — an operator forgetting
  the version on a qualified line — was skipped by candor-java and treated by the other four as a
  WILDCARD pin whose version is the literal `swift`, so it exited 2 in every engine that is *not* swift:
  one typo, a family-wide outage, on the exact property PART 33 exists to pin. The cause was arm ORDER —
  arity was tested before ownership, so the one-token case was claimed by the wildcard arm before anyone
  asked whose line it was. **A known qualifier now decides ownership first**, per §3.4's "whatever
  follows it" — and nothing following it is a case of that too.
- **`privacy-manifest --verify` now reads `INFOPLIST_KEY_*` from `.xcodeproj` and `.xcconfig`.** Since
  Xcode 13 that is where usage descriptions live by default, and the source tree's `Info.plist` often has
  none of them. Measured before the fix on three shipping open-source apps: IceCubesApp produced THREE
  false "under-declared" findings against an App Store app whose keys are all in its `.pbxproj`;
  duckduckgo/iOS carries 8 such settings and WordPress-iOS 12. A false rejection warning is worse than no
  verb — it teaches the reader to distrust the tool. It can only ADD to the declared set, so an empty
  purpose string is still not a declaration and the provenance is reported rather than silently merged (a
  setting can belong to a different target). Verified it still catches a real gap.

  **That sentence used to end "and it found a true positive in the wild: WordPress-iOS calls
  `startDeviceMotionUpdates()` with no `NSMotionUsageDescription`". It was not a true positive**, and the
  entry below on the `CMMotionManager` split says so: Apple's page for that key names four APIs, raw
  accelerometer streams are not among them, and WordPress needs no key. A retraction two entries away
  from the claim is not a retraction, so it is made here.

- **A baseline DECLARED in `.candor/config` but missing is now exit 2, not a green pass.** An adopter
  review measured this as the second-likeliest first-commit mistake (`.candor/` committed, the baseline
  not) and found every engine printing a note and exiting **0** — the gate quietly not gating. The split
  is by SOURCE, because the same absence means two different things: `CANDOR_BASELINE` is set
  unconditionally by the adopt workflow, so a path that is not there means "the ratchet is not adopted
  yet" and stays a note; a checked-in `baseline` line DECLARES that this repo has one, so an absent file
  was deleted or never committed. Verified four-way: config-declared → 2, env-named → 0.


- **Panel review: the pin grammar disagreed across engines on a shared config.** Three confirmed
  divergences, each a case conformance PART 33 had not thought of, all now fixed and pinned there:
  a junked line qualified for ANOTHER implementation (`engine swift 0.99.0 junk`) killed this engine's
  own run — SPEC §3.4 now rules the skip WHOLE-LINE, because a malformed line naming another engine is
  that engine's problem and it refuses on it, while refusing everywhere turns one typo into a
  family-wide outage; `vv0.27.0` was accepted as a version by engines that stripped every leading `v`;
  and a CRLF config broke a MATCHING pin where `\r` was not treated as whitespace.


- **⟨0.27⟩ SPEC §3.4 `engine` — the engine↔baseline coupling, enforced here too.** A build that is not
  the pinned one FAILS with exit 2 (UNEVALUABLE, never 1 — a machine consumer must not read "I could not
  trust this result" as "your code broke a rule"). Two of the five verdicts deliberately do NOT change
  the exit code: an absent pin (the key is opt-in by construction) and one this build cannot check,
  which is §3.1's unanswerable-condition rule — disclosed, never scored, *including* as satisfied. An
  unreadable pin (`engine latest`) exits 2 rather than being skipped: this is the one place §6.2's
  warn-and-skip inverts, because skipping a PIN hands the operator a guard they believe is on. A pin
  qualified for another implementation is ignored — one config serves the family, which versions as a
  ladder. Pinned four-way by conformance **PART 33**.


- **The Linux leg builds again.** `entitlementRequiredKeys` read the `.entitlements` plist with
  `NSDictionary(contentsOfFile:)`, which is deprecated on swift-corelibs-foundation — and this package
  compiles with `-warnings-as-errors`, so the macOS-green change failed CI on Linux. Now uses
  `PropertyListSerialization`, which `loadDeclaredKeys` forty lines above had been using all along.


### Constant provenance rungs 3–4: computed paths resolve

`CONSTANT-PROVENANCE-DESIGN.md`'s remaining rungs, and the same primitive the Android permission work
needs. The spellings real code uses now classify:

```
NSHomeDirectory() + "/Documents/y"                      → NSDocumentsFolderUsageDescription
"\(NSHomeDirectory())/Desktop/x"                        → NSDesktopFolderUsageDescription
let p = NSHomeDirectory() + "/Downloads/z"; use(p)      → NSDownloadsFolderUsageDescription
NSTemporaryDirectory() + "/cache"                       → nothing (app-scoped)
func f(_ p: String) { use(p) }                          → nothing, and DISCLOSED as undetermined
```

**Classes, not strings** — the resolver never reconstructs a path. It looks for a proved home-directory
anchor and takes the literal that follows; an unresolvable tail keeps the prefix, because the prefix is
what decides the class. Anything without that anchor returns nil rather than a guess, so an ordinary
computed path stays undetermined and is counted by `incomplete` instead of classified on a hunch.

**`NameKeyedStateTests` caught the fabrication this introduces**, which is the third time that guard has
paid for itself. `homeAnchoredLocals` is keyed by a BINDING NAME, so without clearing it on rebind,
`func a() { let p = NSHomeDirectory() + "/Desktop" }` charged a later `func b(_ p: String)`'s parameter
the Desktop key — a fabrication from a name collision.

**And then the clearing broke the feature**, in the way the file warns about six lines above the site:
`shadowName` runs before the initializer is walked, so recording the binding first meant the rebind
immediately wiped it and only the inline form still resolved. The value is now captured before
`shadowName` and applied after — the same carve-out `fnValueAlias` documents. The file said so and I
still had to measure it.

Recall battery 66/66 including an app-scoped guard. A/B: candor-swift 38 → 38 with no changed rows, real
app 4 effects and verify exit 0 — additive.

### §2 `incomplete` — the per-function direct signal, and the ⊤ count made real

The undetermined-path count read `paths`, which **propagates**: a function counted as determined when
anything it transitively reached named a literal. One logger writing `/tmp/app.log` zeroed the count for
a whole call graph, and every real app has one — so the "clean, and zero undetermined" state the design
asked for was manufactured by ordinary code. In the other direction it counted transitive callers that
perform no file I/O at all (52% of the number on candor's own source).

The report now carries a per-function `incomplete` list: the effects whose locator **this function
itself** could not determine. Omitted when empty, so a scan that determined everything is byte-identical
to one from before the field. `FixFn` carries it; the verify counts from it.

On the real app: **282 → 57 → 4**. The first cut was inflated, the second still masked, and 4 is the
number of functions whose own file destination is genuinely unknown. That number is small enough to act
on, which is the whole difference between a warning and noise.

`--verify --json` now carries the disclosure too — `keyCoverage`, `undeterminedPaths`,
`entitlementUnderDeclared`, and `ok` agreeing with the exit code. Every §6 mechanism had lived in the
human branch only, so CI — the intended consumer of `--json` — got a bare `"ok": true`. The field is
`keyCoverage` and not `coverage` because the verdict already had a `coverage` key (the ⟨0.15⟩ uncovered-
modules block) and the first version silently overwrote it: two different questions under one name.

### `--target` refuses an unreadable dependency list

`dependencies:` read only a literal array, so two ordinary manifest idioms — a hoisted
`let coreDeps: [Target.Dependency] = ["Core"]`, or `["Core"] + extra` — yielded `deps: []`. `--target App`
then scanned App alone and reported it performing **nothing**, while the truth was that it reaches `Fs`
through Core. An empty report is a purity claim over every function in the dropped targets, and the
"stays disclosed by the coverage ledger" promise is false for a target that was never scanned. It now
exits 2 naming the idiom.

### Two more copies of the sensor vocabulary — one of them predates today

The seven-copy problem was fixed for the copies that decide WHETHER an effect is reported. Two that
decide how it is PRESENTED were missed, and a review pass over my own claim found them.

- **The scan summary dropped effects it had computed.** `main.swift`'s effect breakdown is a
  `.filter` over a hardcoded list, so an effect absent from that list was computed, counted, written
  to the report — and silently omitted from the line a user reads first. Measured: a scan reaching NFC
  and HealthKit printed `Health 1` while the report carried `['Health', 'Nfc']`. Nothing was wrong with
  the artifact; the terminal was quieter than it.
- **`tour` could not rank any sensor added after `privacy/1`.** The salience switch scored only the
  original six at 5; Health, Motion, Calendar, Bluetooth and every family since fell to `default: 0`.
  An app quietly reaching HealthKit is the exact case `tour` exists to surface, and it was the case
  `tour` ranked last. **This one has been true since `privacy/2`**, not since today.

Both now derive from `PRIVACY_EFFECTS_ORDER`. The lesson is narrower than "there were seven copies": the
copies that gate reporting were obvious to check because a missing entry made a test fail loudly, and
the copies that gate PRESENTATION failed silently — a correct report, a quieter terminal, and no
assertion anywhere with an opinion about it.

### Entitlements: 56 of 57, and one key that is honestly out of reach

**`NSCriticalMessagingUsageDescription` has no call site — Apple's page for it links no symbol at all**,
because the capability is granted by an entitlement and the API it unlocks is ordinary messaging code.
No call-graph analysis will ever see it. So candor reads the `.entitlements` file:
`com.apple.developer.messages.critical-messaging` present ⇒ the key is required.

**This is a different kind of evidence and the output says so**, rather than folding it in:

```
✗ App.entitlements grants 1 entitlement(s) whose usage-description key is not declared: NS…
  (from the ENTITLEMENTS file, not from code — these capabilities have no call site for candor
   to find, so this is a manifest-to-manifest check.)
```

Everything else this extension reports comes from analysing code. Presenting a plist diff as a
call-graph result would misrepresent what was actually checked, so the finding is labelled at the point
of output and `entitlement` is its own determination basis in the §6 breakdown.

Same discovery discipline as the Info.plist: exactly one is read, **several REFUSE to guess** (an app
with several targets has several, and reading the wrong one answers about the wrong binary — the real
app hits exactly this and says so). An entitlement present but **false** demands nothing, which is a
cheap mistake to make when reading a plist and is pinned by a test.

**`NSFileProviderPresenceUsageDescription` stays unmodelled, and that is the honest answer.** Apple
documents no API and no entitlement for it — its page links only sibling *keys*. But it applies ONLY to
an app that ships a file provider, and candor can see that, so the verify raises it **conditionally**:

```
· this app reaches the FileProvider surface, so NSFileProviderPresenceUsageDescription MAY apply.
  Apple documents no API and no entitlement for it, so candor cannot tell — check it by hand…
```

A lead where the capability is even possible, silence everywhere else. Naming it on every app would be
noise; naming it nowhere would be the gap.

### 55 of Apple's 57 — the last five, found in the docs' `references` block

The five keys that named no type in their prose named one in their DocC **references**: Apple's own page
for `NSSystemAdministrationUsageDescription` links `ODRecordSetValue`, and `NSAudioCapture` links
*Capturing system audio with Core Audio taps*. Reading the wrong part of the JSON was the whole
obstacle.

- **SystemAdministration** → OpenDirectory (`ODRecord`, `ODNode`, `ODSession`)
- **AudioCapture** → Core Audio taps (`CATapDescription`, `AudioHardwareCreateProcessTap`)
- **EnterpriseMCAM** → the SAME visionOS camera API as `NSMainCamera`, under a managed entitlement, so
  it is an ALTERNATIVE key on the existing effect rather than a family. Which of the two applies is an
  entitlement fact this engine cannot read, and declaring either satisfies the requirement.
- **AppBundles** (`/Applications/*.app/`) and **AppData** (`~/Library/Containers/`) → **path classes**.
  Apple names no API for these because there isn't one: reading another app's bundle is ordinary file
  I/O and it is the PATH that makes it protected. Two keys that looked like they needed a new mechanism
  needed none.

**Two keys stay unmodelled, with an accurate reason instead of a shrug.** They used to read
"enterprise/managed surface; not modelled", which implies nobody got to them.
`NSCriticalMessagingUsageDescription` links no symbol at all (an entitlement for emergency SMS — the
evidence is a `.entitlements` file, not a call site) and `NSFileProviderPresenceUsageDescription` links
only sibling keys (a presence capability is declared, not called). Neither is a gap in the model; both
are outside what code analysis can see, and the verify now says that in those words.

Recall battery: **62/62, 0 broken promises.**

### LocalNetwork — and `NWBrowser` was not modelled at all

**50 of Apple's 57 keys.** The `.local` host, the RFC1918/link-local literals and the bonjour descriptor
each name the local network by definition, so the key is decided without a judgement call. A public host
gains nothing — asserted by a fixture, because charging every networking app is exactly the fabrication
that kept this key unmodelled.

**The more serious half is not the key.** `NWBrowser` — Bonjour/mDNS service discovery — was in no table
anywhere: `NWBrowser(for: .bonjour(…), using: .tcp)` produced **no effect at all**, so a
service-discovery app read pure. `NetService`/`NetServiceBrowser` likewise. That is a silent under-report
on the floor `Net` effect, found while chasing an extension key, and it is fixed independently of the
privacy vocabulary.

The bonjour descriptor is gated at the CONSTRUCTOR as well as the member, because
`NWBrowser(for: .bonjour(…))` is the spelling real code uses and the member arm only sees
`browser.start()`.

### All privacy waves ship as ONE version

Development ran through four increments in two days and each bumped the extension id. But `privacy/1` is
the only version any release has carried — v0.25.0 and v0.26.0 both ship it — so `privacy/2` … `/5` never
existed for a consumer, and publishing four of them would present our git history as somebody's upgrade
path. It ships as `privacy/2`. The increments survive as narrative here and in the extension spec, where
the *order* is the useful part: each wave was found by measuring the previous one.

### Path classes: the five folder keys, at the first two rungs

`CONSTANT-PROVENANCE-DESIGN.md` rungs 1–2, plus the two remaining type-nameable families. **47 of
Apple's 57 keys are now modelled**, up from 42.

- **rung 1 — literal paths.** `contents(atPath: "/Users/me/Desktop/x")` now also yields
  `NSDesktopFolderUsageDescription`. Classes, not strings: a proved PREFIX decides the class and the
  unknowable tail is irrelevant.
- **rung 2 — the canonical spelling.** `FileManager.default.urls(for: .desktopDirectory, in:)` — real
  code asks for the search-path constant far more often than it writes a path out, and unlike a literal
  it is always readable.
- `/Volumes/…` returns **both** removable and network-volume: macOS cannot tell a disk from a mounted
  share by path, and on a privacy manifest a false prompt costs a confused user while a false silence
  costs a rejection.
- **NearbyInteraction allow-once** needed no new family at all — `privacyKeyMap` is a list and the verify
  accepts any member, so it is a second acceptable spelling of an existing key.
- **AccessoryTracking** (`AccessoryTrackingProvider`, `AccessoryAnchor`), both verified against Apple.

**The asymmetry that keeps this safe.** An unreadable *media type* still means a capture is happening, so
that case over-discloses. An unreadable *search path* is overwhelmingly an app-scoped directory needing
no key, so it yields NOTHING — charging all three folders on every `urls(for:)` call would fabricate on
ordinary code. The miss is caught by §6's undetermined-path disclosure instead. A fixture asserts an
app-scoped write gains no folder key, and the real app's 282 file operations produced no new keys.

**The battery now models the basis distinction.** A `constant`-basis miss is checked against §6's ⊤
count: disclosed ⇒ a designed residue, silent ⇒ the cardinal sin and a hard failure. The computed
spelling (`NSHomeDirectory() + "/Documents"`, rung 4, unbuilt) is correctly reported as *"not determined,
but DISCLOSED"* rather than as a broken promise — which is the design working end to end, and is only
checkable because the basis is executable rather than documentation.

### The verify reports HOW COMPLETELY, not just which keys

§6 of `candor-spec/CONSTANT-PROVENANCE-DESIGN.md`, landed BEFORE the coverage work it exists to make
safe. Today the verify's value rests on one sentence — *"here are the keys I do not check"* — and the
moment every key is nominally modelled that sentence disappears, while coverage WITHIN several keys is
still partial. Full coverage without this would be a reduction in honesty bought with an increase in
the count.

So the disclosure changes axis. Each key now carries a **determination basis**, and the verify reports
per basis rather than as one number:

```
⚠ COVERAGE: 42 of Apple's 57 documented usage-description keys are modelled
  (7 by argument · 2 by member · 33 by type).
```

`type`, `argument` and `member` are recall-complete by construction — an unreadable argument
OVER-discloses rather than going quiet. `constant` (a path or URI class decides the key) is the only
lossy basis, and it is the one that must always report a count beside it.

**The ⊤ count.** The verify now names the file operations whose PATH it could not determine:

```
⚠ 282 function(s) perform file I/O whose PATH this scan could not determine (…).
  The folder keys above are decided by the path, so those functions are exactly where an
  NSDesktop/NSDocuments/NSDownloads/removable/network-volume requirement would hide. This is a
  LOWER BOUND: a function with one determined path and one undetermined counts as determined.
```

That is the concrete form of a caveat that used to be abstract: those keys are unmodelled **and** you
cannot rule them out by reading the report either — here is how much you cannot see. When constant
provenance lands the number becomes load-bearing; today it is honest context. It is a lower bound
because `paths` is per-function, and undercounting a disclosure is the dangerous direction, so the
output says so rather than presenting the number bare.

`FixFn` carries `paths` to make this possible — defaulted empty like `privacyKinds`, because empty is
meaningful (undetermined) rather than lossy, so a report predating the field reads as "nothing
determined", which is the honest answer for a producer that was not emitting it.

### `privacy/4` — seven more families, and 42 of Apple's 57 keys now modelled

Focus status, Wallet identity, FinanceKit, the three visionOS ARKit providers (hands, world-sensing,
main camera) and temporary location accuracy. **Every type name was verified against Apple's docs JSON
before being mapped** — a wrong type→key mapping does not merely miss, it fabricates a requirement on
real apps, and this is a vocabulary it is easy to be confidently wrong about.

Temporary accuracy exposed an ordering bug: `requestTemporaryFullAccuracyAuthorization` has its own key
but sits on `CLLocationManager`, already modelled as `Location`. The type map was consulted BEFORE the
member map, so the type always won and the temporary key could never be emitted. Member-gated families
now match first; a realistic location app gets both keys, which is what Apple requires.

The 15 keys still unmodelled are the four path-triggered macOS folder keys (the same `FileManager` call
needs a different key depending on a string — value provenance), LocalNetwork, the enterprise/MDM
surfaces, and allow-once variants that are not separable at a call site. All derived, all disclosed.

Recall battery: 44/48 caught, 0 broken promises.

### `--verify` finds the Info.plist itself

`candor privacy-manifest --verify` now takes an OPTIONAL path. Bare, it discovers the plist — so the
documented flow is two commands with nothing to look up:

```
brew install candor
candor privacy-manifest --verify
```

**It refuses when a repo ships several.** The real app this was built against has two (a macOS one and
an iOS one), and verifying the wrong one is a confident verdict about a binary the reader never asked
about — the exact artifact `--target` exists to remove, reintroduced through the back door. So more than
one candidate is exit 2 with all of them named, never a pick. Exactly one is used and SAID on stderr,
because a verdict is about a specific binary's manifest and the reader has to know which.

Build output is excluded (`.app`, `.appex`, `.framework`, `Build/`, `DerivedData`, `Pods`), and so are
test bundles: the first cut listed 22 plists for an app that has 2, because every built bundle carries a
copy of one already found. A refusal that buries the two real answers in twenty derived ones has
technically not guessed and has practically not helped.

### `privacy-manifest --xml`: a paste-ready Info.plist fragment, not a reading exercise

"Generate" printed a requirements list — `Contacts → NSContactsUsageDescription (reached by: …)`. A user
with an existing `Info.plist` then had to hand-write the XML, invent the description string, and merge it
themselves. The verb's name promised a manifest and delivered homework. (It never wrote anything, so
running it against an existing plist was safe — just unhelpful.)

`--xml` emits the fragment. On `--verify` it emits **only the missing keys**, so it pipes, and the exit
code stays the verdict — the output format does not move it:

```
$ candor-swift privacy-manifest --verify Apps/PolleniOS/Info.plist --xml
<!-- candor privacy-manifest — paste into your Info.plist <dict>.
     REPLACE each placeholder string: Apple reviews these, and this text is not a
     description of what your app does with the data. -->
<key>NSContactsUsageDescription</key>
<string>TODO: why this app needs Contacts access</string>
```

A FRAGMENT, deliberately, never a whole plist: every real app already has one, and emitting a complete
document invites overwriting it. The placeholder strings announce themselves because Apple reviews that
text — a plausible-looking generated sentence would be both wrong and, precisely because it reads well,
likely to ship.

### `--target`: scope a scan to one shipped binary

`candor-swift <dir>` scans every `.swift` file under it. For a package with several products sharing a
core that charges each product with every OTHER product's effects, and the privacy-manifest verify then
answers about code the product never compiles. On a real app, scanning the repo whole and verifying
against the macOS `Info.plist` reported

```
✗ code reaches Mic (via iOSBlowMonitor.actuallyStart, …) but Info.plist declares no NSMicrophoneUsageDescription
✗ code reaches Motion (via PolleniOSApp.init()#2, …) but Info.plist declares no NSMotionUsageDescription
```

for two sensors only the **iOS** target can reach. The analysis was right; the UNIT was not a shipped
binary. The documented remedy was to hand-build a separate `Package.swift` per product — a workaround
wearing methodology's clothes.

`--target <name>` resolves that target's in-package dependency closure from `Package.swift` and scans
exactly those sources. Same app, same command, one flag:

| scan | verified against | result |
|---|---|---|
| whole repo | `Resources/Info.plist` (macOS) | exit 1 — ✗ Mic, ✗ Motion · **artifact** |
| `--target Pollen` | `Resources/Info.plist` | **exit 0** — ✓ clean, 4 effects |
| `--target PolleniOS` | `Apps/PolleniOS/Info.plist` | **exit 1** — ✗ Contacts |

The last row is the finding that survives the correct methodology, and it survives because `Contacts`
reaches the iOS binary *through the shared core* — a reach no grep of that target's own sources can see.

**Every failure REFUSES.** This feature makes a scan see LESS, and under ⟨0.21⟩ absence from `functions`
is a positive purity claim — so an unknown target (exit 2, naming the targets that exist), a closure
member whose source directory is missing (exit 2, naming what was tried), and an empty result all stop
rather than scanning less and continuing. A scoped scan also DISCLOSES its scope on stderr: a clean
verdict over one target reads exactly like a clean verdict over the package otherwise.

`Package.swift` is parsed with SwiftSyntax, not by regex — `manifestPackageName` in `main.swift`
documents at length why the regex form is fragile. `.product(name:package:)` dependencies are external,
have no sources in this tree, and stay disclosed by the coverage ledger rather than silently joining the
closure.

**A soundness bug the tests caught on their first run:** `.target(name: "Core")` is *also* the in-package
form of a dependency reference, so descending into a target's `dependencies:` array parsed the inner call
as a second DECLARATION of `Core` — one carrying no dependencies. The two entries then raced in the
by-name lookup, and when the phantom won, the closure walk stopped at `Core` instead of continuing
through its own dependencies: sources dropped from the scan, i.e. a purity claim over every function in
them. Found by asserting on the FULL target list rather than on membership.

#### A scoped report does not claim the package's identity

Found by asking what a MACHINE consumer sees: a scoped report was byte-shaped exactly like a whole-package one — same `package`, same `hash` key
namespace, just fewer functions — and the stderr scope note is not in the artifact anyone chains. Under
⟨0.21⟩ absence from `functions` is a positive purity claim, so chaining a scoped report under the
package's name reads every function in the unscanned targets as pure. The cardinal sin, introduced by a
convenience flag.

The fix needs no format change: a scoped scan qualifies the key (`MultiTarget/MacApp#…`), so a consumer
looking for `MultiTarget#…` simply misses — and a miss is DISCLOSED, not silent.

The first attempt at that also put the target in the FILENAME, so a package's scoped reports could
coexist. That read as a feature until discovery had to choose between them: after `--target MacApp` the
privacy verb reported the microphone, which only the iOS target reaches. A silently wrong answer is worse
than the overwrite it replaced, so a scan writes ONE current report exactly as before, and `--out` is how
you keep several.

### fix: `toShare: nil` is read-only, and claiming otherwise failed every read-only HealthKit app

`privacyKind` treated `requestAuthorization(toShare:read:)` as unconditionally ambiguous and declared BOTH
directions. But `toShare: nil` is the canonical read-only spelling and is right there in the source — so a
read-only HealthKit app was charged with a WRITE and told it needed `NSHealthUpdateUsageDescription`.

That is a false under-declaration on the commonest shape in the framework, and it is the FABRICATION
direction this extension explicitly fences — not the over-disclosure the ambiguity rule is meant to buy.
Found reviewing my own privacy/2 work, not by a failing test.

Measured: a read-only app against a Share-only plist now exits 0; an app that also calls `save` against the
same plist still exits 1 naming the write. A non-nil `toShare:` set, or an argument the engine cannot see,
stays ambiguous and declares both — the invisible case must never resolve to the convenient side.

The durable lesson is narrower than "be careful": before declaring an ambiguity, check whether the
discriminating argument is actually invisible. Here it was in the source all along, exactly as the
media-type and entity-type discriminators already assume.

### `privacy/2` direction — the verify is no longer silent on read vs write

The privacy case study shipped with a stated limit: *"the verify is sound on PRESENCE and silent on
DIRECTION"*. Apple splits three key families — HealthKit Share/Update, Photos full/Add-only, Calendars
full/write-only — and treating each pair as interchangeable alternatives meant an app that both reads and
writes HealthKit passed while declaring only Share, then got rejected. That limit is now closed.

`privacyKind(root:member:)` refines a call ALREADY classified as a privacy effect with the direction its
verb implies, on exactly SPEC §2 `fs`'s contract: `["read"]`, `["write"]`, `["read","write"]`, or `[]`.

THE EMPTY CASE IS THE SAFETY PROPERTY, and it is why this could ship without re-auditing anything: an
unrecognised verb contributes nothing, and an effect with no proved direction keeps the pre-`privacy/2`
behaviour EXACTLY — any acceptable key satisfies it. The refinement can only ADD a requirement where a verb
said. A report predating the field verifies identically, so the upgrade cannot turn a passing project red
by itself.

Measured end to end: code that reads and writes HealthKit against a Share-only plist now exits 1 with
`✗ code reaches Health (write) … declares no NSHealthUpdateUsageDescription`, naming the writing functions;
with both keys it exits 0. On the real app both targets are PROVED to read and write Health and both plists
declare both keys — verdicts unchanged, which is the regression check that matters.

Asymmetry worth stating: Add-only satisfies a write and NOT a read, and write-only likewise. Tests assert
that directly, because getting it backwards is an App-Store-shaped wrong answer.

`requestAuthorization(toShare:read:)` names both sides in one call and its discriminating argument is a
runtime Set, so it is genuinely ambiguous and declares BOTH — the extension's standing trade-off.

The key tables moved to CandorCore beside `privacyKind`. The discriminator and the key families it selects
from are one concept, and splitting them across modules is how a pair drifts apart.

KNOWN LIMIT: direction resolves where the receiver's TYPE does. A module-level `let` used across files
yields none — which falls back to any-key, i.e. fails safe.

### SPEC §2 `fs` — candor-swift now emits the read/write refinement it never had

`fs` has been in SPEC §2 since long before this engine, and rust and java carry it. candor-swift did not:
its only `fs` was the effect-name enum case. So a consumer asking "does this function read the disk or
mutate it" got the answer from two engines and silence from a third.

It went unnoticed because the spec's own rule makes partial implementation HONEST — an absent `fs` means
"kind undetermined", never "read-only" — which is the design working, not an excuse. The gap is still a
gap.

**CORRECTED before release — the first version of this was direct-only and that was wrong.** I read
candor-java's `fsDirect` comment ("kind performed directly") and never followed it to `fsFixpoint()`, which
propagates over edges AND injects an `FS_UNKNOWN` poison that suppresses the whole field. So kinds DO
travel: a caller that transitively only writes is a writer, and saying so is the point of the field. What
must not travel is a PARTIAL answer — if any contributing `Fs` has no determined kind, the field is
suppressed entirely, because `["write"]` there would claim "writes but never reads" about a function that
may do both. Conformance PART 31 caught the divergence on its first run.

Measured: `copyItem` → `["read","write"]`, `contents` → `["read"]`, `createFile` → `["write"]`, a caller of
a writer → `["write"]`, and a function reaching one writer plus one undetermined-kind callee → omitted.

The verb table is deliberately the same shape and vocabulary as candor-java's `fsKind`. The surface is
spec'd four-way; two engines inventing two verb tables for one field is how a shared field stops meaning
one thing.

Tests assert what the classifier REFUSES to say as much as what it says — an unrecognised verb returns
nothing at all, and a bare `FileHandle(...)` reveals no direction. Both probed by breaking them.

### `privacy/2` — the sensor vocabulary goes from six to eighteen

Writing the privacy-manifest case study is what surfaced this. A real app's `Info.plist` declares
`NSMotionUsageDescription` and two HealthKit keys, and `privacy-manifest --verify` said **nothing about
them in either direction** — neither required nor flagged as unused — because the effects did not exist.
`exit 0` meant "the six I model are declared" while reading as "your plist is right", which is the
absence-is-a-claim shape ⟨0.26⟩ closed for sidecar keys.

Added: `Health`, `Motion`, `Calendar`, `Reminders`, `Bluetooth`, `Speech`, `Biometrics`, `MediaLibrary`,
`HomeKit`, `Tracking`, `NearbyInteraction`, `Siri` — with their Info.plist key families. Measured on the
same app: the macOS target now reports 4 effects where it reported 3, and Motion resolves on iOS.

DECISIONS WORTH THE INK:
· **The extension version moved with the vocabulary.** A consumer that understands `privacy/1` expects
  exactly six effect names; emitting `Health` under that label would make the extension's own positive
  declaration inaccurate. The envelope now discloses `privacy/2`.
· **`EKEventStore` is ambiguous exactly like `AVCaptureDevice`** — one type serving calendars AND reminders,
  chosen per call by an `EKEntityType` — so it gets the same treatment: a statically-visible
  `.event`/`.reminder` refines, anything else over-discloses both. Same code shape as `mediaTypeArg`
  DELIBERATELY, so the two cannot drift into different rules for one problem. Measured and documented: a
  local CONSTRUCTOR carries no entity type, so a function that builds a store declares both even when every
  call on it is refined — and `AVCaptureSession()` was verified to behave identically, so this is the
  trade-off already chosen rather than a new one.
· **Value types are excluded on the `CLLocation` precedent** — `HKQuantity`, `CMDeviceMotion`, `EKEvent`,
  `CBUUID`. Holding a reading is not taking one, and there is a test asserting they stay unclassified.
· **`LocalNetwork` is deliberately absent**, with a test asserting so. `NSLocalNetworkUsageDescription` is
  real, but the reach is not separable from ordinary `Net` by type (`NWBrowser`/`NWConnection` serve both)
  and the key travels with an entitlement this engine does not read. Guessing fabricates on every
  networking app.
· **`Speech` is not `Mic`** — capturing audio and recognising it are separate authorizations with separate
  keys, and an app can do either without the other.
· **A modelled TYPE is still not a covered MODULE, and the ledger keeps saying so.** A scan that charges
  `Health` on `HKHealthStore` still lists HealthKit as uncovered, because the rest of the framework is
  genuinely unmodelled. Marking the module covered would convert a disclosed blind spot into a silent
  purity claim over every other type in it — the cardinal sin, bought for a tidier-looking report.

KNOWN LIMIT, stated rather than left to be discovered: the verify is sound on PRESENCE and silent on
DIRECTION. HealthKit's two keys are not alternatives in Apple's model (Share gates reading, Update gates
writing) and this engine does not tell read from write at the call site, so an app declaring only Share
while also writing passes here and is rejected by Apple. Same for the EventKit pairs.

Tests: every new type asserted, the value-type exclusions asserted, the EventKit discriminator asserted
against all four inputs, and the LocalNetwork omission asserted. Each probed by breaking it.

## [0.26.0] — 2026-08-04 ⟨spec 0.26⟩

### ⟨0.26⟩ THE HIERARCHY SIDECAR'S KEY SET IS ITS MANIFEST — producer half, and PROTOCOLS WERE MISSING ENTIRELY

SPEC §2.2 `ea3de21`. This engine is a PRODUCER only (it ships no `callers` verb), and it had two gaps.
The sidecar inverted `conformers`, so only a type that HAS a supertype got a key at all. And protocols
were absent ALTOGETHER — they are held out of `conformers` by design (a protocol name there pollutes the
concrete-dispatch CHA and its `impls.count == conf.count` guard) and their `protocol Sub: Sup` edges live
in a separate map the sidecar never read:

    BEFORE   {"Impl": ["Mid"], "Sub": ["NSObject"]}
    AFTER    {"Base": [], "Impl": ["Mid"], "Loner": [], "Mid": ["Base"], "Sub": ["NSObject"]}

So `Impl <: Base` was unanswerable for a relation this pass actually knows. Writing them into the SIDECAR
cannot reach CHA — it is a separate output and `conformers` is untouched.

Keyed from `declaredTypes`, NOT `localTypes`: the latter also holds extension-only platform types, whose
supertypes this pass cannot see, so `[]` for them would be the false claim the rung exists to remove. Same
reason `NSObject` stays ABSENT while `Sub` keys `["NSObject"]`.

## [0.25.0] — 2026-08-02

⟨spec 0.25⟩ **Floor bump only — no behaviour change in this engine.** SPEC §2 chaining rule 1 now states
that an ambiguous join key is UNIONED rather than dropped; this engine already implemented the union
(conformance PARTs 25/26 pin it four-way), so 0.25 records the contract catching up with the code. See
candor-spec/CHANGELOG.md for the measurement and the reversal note.


### fixed — a per-entry reader of `unverified` could not see the refusal (2026-08-01)

The rung below put the unjudged function into `unverified` and its reason into the top-level
`unevaluated[]`. That is enough for a reader of the DOCUMENT and not enough for a reader of an ENTRY:
the two are joined only by the raw rule string, and nothing in the entry says the join exists. A lost
disclosure, not a fabrication — the information was in the document, one array away from where a
per-entry consumer looks.

MEASURED four-way over the conformance R11 report under `deny Net[unknown-host] app`, keys **per
entry** — not the union, because the two entry kinds differ and that is the finding:

| | ordinary hole (`app.nativeHole`) | unjudged (`app.noClass`) |
|---|---|---|
| rust | `fn, rule, unknownWhy, upgrade` | `fn, rule, why` |
| java | `fn, rule, unknownWhy, upgrade` | `fn, rule, unknownWhy, upgrade, why` |
| ts | `fn, rule, unknownWhy, upgrade` | `fn, rule, why` |
| swift **before** | `fn, rule, unknownWhy, upgrade` | `fn, rule, unknownWhy, upgrade` |
| swift **after** | unchanged | `fn, rule, unknownWhy, upgrade, why` |

- **`why` is NOT a universal key**, and the measurement is why. No engine puts one on an ordinary hole
  — that entry's reason is `unknownWhy`, and a gate-refusal field sitting beside it would invite a
  reader to take its absence as a statement. It is emitted exactly where a rule was WITHHELD, which is
  the one place a per-entry reader could not previously tell that anything had been withheld.
- **The reason-class arm is where swift lost the most**, and it is invisible in the `Net` column above.
  Under `deny Unknown[dispatch] app` over an inherited-`Unknown` report the function is BOTH an ordinary
  hole and unjudged. rust and ts emit two rows for that one (fn, rule); java merges; swift dedupes to
  one row and the refusal was dropped. So the fix could not be *"add `why` to the rows the answerability
  pass appends"* — the arm that needs it most has no such row. It attaches to the (fn, rule) PAIR,
  whichever pass emitted it: java's merged shape, and the only one of the three that leaves swift's
  one-row-per-pair rule intact.
- The three engines that carry it **do not agree with each other**, so this is not a majority vote. It
  is that a per-entry consumer written against ANY of the three found nothing in swift's entry.
- Same bytes as that entry's own `unevaluated[].why` (§3.2: inventing a second spelling is the mistake
  the document has already made four times) — but per (fn, rule) rather than per rule, since an entry is
  read about its own function while `unevaluated[]` names one exemplar per rule.
- Additive: no key repurposed or dropped, no row added or removed, ordinary holes untouched. Pinned by
  five rows in `AdvisoryBoundProcessTests` — two for the defect (both arms), one for the single
  spelling, and two mirrors: an ordinary hole must carry no `why` at all, and the row count and key sets
  must be otherwise unchanged. The over-report mirror passed before the change and is the load-bearing
  half: a blanket `why` would make the key's presence say nothing.

### fixed — ⟨0.24⟩ three advisory verbs answered a question the gate had refused (2026-08-01)

SPEC §3.2 (candor-spec `4fd140c`): **an advisory verb may be LESS certain than the gate, never more.**
Stated as a law after three local patches — a lenient manifest reader, a hole predicate ignoring the
class filter, and a fallback derivation — that differ in mechanism and share only the direction of the
error. This is the third instance, and its mechanism here is a fourth one again.

MEASURED on the conformance R11 report (`app.nativeHole` = an Unknown outside the policy's class filter;
`app.noClass` = `Net` + `hosts` and NO `netClass`; `app.writes` = a plain `Fs` violator) under
`deny Net[unknown-host] app`:

| | before | after |
|---|---|---|
| `gate --report` | exit **2** — it cannot judge `app.noClass` | unchanged |
| `unverified --json` | `ok:false`, names **only** `app.nativeHole` | names `app.noClass` too, + `unevaluated` |
| `unverified --strict` | exit **0** — green | exit **2**, `ok` omitted |
| `fix-gate --strict` | exit **0**, `ok:true` — green | exit **2**, `ok` omitted |
| `fix app.noClass Net` | `crossing:false, reason:"not-forbidden"` | `reason:"unanswerable"`, `crossing` OMITTED, + `unevaluated` |

`app.noClass` was CLEARED by the verb whose entire job is *"your green gate is not provably green"*,
while the gate declined to clear it over identical bytes. **The mechanism here is NOT the fallback
derivation §3.2 describes** — `matcherNetClasses` reads `netClass` verbatim and derives nothing — it is
that `unverified` only ever considered `Unknown`-carrying functions, so a function the gate could not
judge for a different reason had no channel and fell off the end. An assertion of the form *the verb
names SOMETHING* passed throughout, because the verb names a DIFFERENT hole; only the per-function form
catches it.

- The answerability predicate moved to `CandorCore/Answerability.swift` and `gate --report` now calls
  it. A law that is a COMPARISON cannot be checked from two implementations of the thing compared. The
  prose, iteration order and one-entry-per-rule granularity are unchanged, so the gate's bytes are the
  bytes it emitted before (conformance R6 pins that four-way).
- `unverified` names every (rule, function) the gate could not decide, with the **missing evidence** as
  the reason — carried in the gate's own `unevaluated: [{rule, why}]` (§3.1, `fc4b5f6`), not a second
  spelling — and the **evidence-free rule** as the `upgrade` (`deny Net[unknown-host] app` →
  `deny Net app`), which is what the gate's own refusal already recommends. Never a derived class.
- `fix`/`fix-gate` withhold any remedy whose anchor, pure span or hoist frontier contains a function the
  gate could not adjudicate FOR THAT EFFECT: *"a hoist plan for a boundary the gate could not adjudicate
  is a confident instruction resting on a guess."* Keyed on the effect, not on "some rule went
  unanswered" — the gate keeps charging the violations it is sure of (§3.1 precedence), and a verb that
  went quiet on an `Fs` crossing because a `Net` filter was unreadable would be LESS useful than the
  gate rather than merely less certain.
- `--class` does NOT filter these entries out. Excluding them would make the filter succeed BECAUSE THE
  EVIDENCE IS MISSING — this rung's defect one level down — and it is wrong on §6.2's own terms: the
  class set only grows, so an `Unknown` nobody classified could be `dispatch`.
- `fix`'s `does-not-perform` answer carries NO disclosure: it is read off the effect set, depends on no
  rule, and is not a claim the gate could contradict. Attaching it anyway fired on 141 of 195 sampled
  answers, which is how a disclosure stops being read.
- **AND THE DEFECT THIS CHANGE NEARLY INTRODUCED IN THE MIRROR DIRECTION**, caught in self-review before
  it shipped: the first cut withheld `fix`'s plan by answering `crossing: false`, which over a CERTAIN
  crossing whose only unadjudicable function is a hoist target would have turned a violation the gate
  CHARGES into a non-finding — a silent under-report arriving inside a fix for its opposite. `crossing`
  now says what is known and nothing else: **omitted** when the rule governing the queried function
  could not be read (undetermined, the same reasoning that omits `ok`), **`true`** when the crossing was
  decided and only the hoist plan was withheld. One new `reason` token, no new field.

**WHAT THE CORPORA EXERCISE: NOTHING, and that is the measurement.** `~/git/pollen` (1096 entries) and
this repo's `Sources` (184) carry **0** entries with `hosts` and no `netClass`, **0** `Net` entries
without `netClass`, and **0** `Unknown` entries with neither `unknownWhy` nor a `calls` edge — because
this producer floors `netClass` at `unknown-host` and records a reason beside every `Unknown` it raises.
A report THIS engine wrote cannot reach the defect; the reachable case is a report **another** producer
wrote, which is exactly what `gate --report` exists for. So the A/B is a no-regression control and the
value is measured on a DERIVED corpus:

- **A/B, both real corpora**: 288 paired `unverified`/`fix-gate` runs (12 policies × 4 flag sets) and
  7488 paired `fix` runs (12 policies × a 1-in-17 stride × 3 effects) — **0 differences, 0 functions
  lost**. Scan report bytes byte-identical.
- **DERIVED corpus** — the same pollen graph with `netClass` deleted from all 50 `Net` entries, i.e. a
  report from a producer that does not carry the ⟨0.20⟩ field. `gate --report` exits 2;
  `unverified --strict` went 1 → 2 and 459 → 460 holes (`AggregationClient.upload`, the one `Net`
  function not already named as an `Unknown` hole); `fix-gate --strict` went **0 (`ok:true`, green) → 2**.
- **DERIVED corpus 2** — `unknownWhy` + `calls` stripped (1356 fields). `unverified --strict` 1 → 2 with
  the same 459 holes: the containment already held here BY ACCIDENT, since those functions carry
  `Unknown` and the narrowed rule does not bite them. What was missing was the disclosure and the exit
  code — which is why every row of the new suite asserts a FUNCTION and an exit code, not a count.
- Across all four corpora: **0 functions lost, 1210 gained**, every gain on a derived corpus.

Conformance **R11 `swift advisory-bound` now OK** (it was FAIL and waived four-way); its baseline waiver
now reads stale, and that ratchet fires in candor-spec, not here. New `AdvisoryBoundProcessTests` (19
rows, 9 of them mirrors that pass on the unmodified build); 554 tests, smoke 108, fuzz 25 seeds,
fabrication-probe clean; PART 27 all-swift-OK and the four-way suite otherwise unchanged.

KNOWN RESIDUAL, stated rather than papered over: when `fix-gate` withholds a plan it drops the CROSSING
from `remedies` along with it — `remedies[]` has no shape for a crossing without a plan, where the
single-function `fix` does. The compensating channel is the one §3.2 names: `ok` is omitted,
`unevaluated` names the rule, and `--strict` exits 2, so no consumer can read it as clean. Not reached
on either real corpus (0 remedies withheld in 288 paired runs).

*(Amends the `conditional` note below: "there is no unanswerable narrowing to disclose" was true of the
HYPOTHETICAL surface candor-swift does not ship, and remains so — but the REPORT route does have one,
and `fix` now answers `unanswerable` rather than `not-forbidden` when it hits it.)*

### measured, no change — ⟨0.24⟩ `violations[].conditional` is N/A for candor-swift (2026-08-01)

SPEC §3.1 pins `violations[].conditional: "<the narrowing left unevaluated>"` (candor-spec `6f30540`,
corrected by `901f14d`), and it is rust-only. Measured here before building anything, because the pin is
a **`whatif` output** and candor-swift ships no `whatif`:

- Verified against rust's OUTPUT, not a description of it —
  `candor-query whatif cap_from_name Net --policy 'deny Net[unknown-host]' --json` emits
  `violations[0].conditional: "the \`Net\` you introduce reaches destination class unknown-host"`, a
  per-violation STRING, and the bare `deny Net` control emits the same document with the key absent.
- candor-swift's verb set is `path tour gains fix fix-gate unverified privacy-manifest gate parsepolicy`.
  `whatif` is not among them and exits 2 (AGENTS.md already points the general read-only queries at
  `candor-query`/`candor-ts-query`); SPEC §3.1 makes the query verbs SHOULD and names candor-swift's
  subset explicitly.
- **And no other surface here asks the question.** `conditional` exists because a hypothetical has no
  destination or reason class for a narrowing filter to quantify over, so the filter cannot be evaluated
  and the fail-closed verdict rests on an unevaluated condition. Every candor-swift verb reads a
  signature that EXISTS: `fix <fn> <Effect>` over an effect the function does not have answers
  `crossing: false, reason: does-not-perform` rather than charging a hypothetical, and after the
  `deny Net[…]` fix above a narrowed rule over a REAL `Net` is EVALUATED (`reason: not-forbidden`), not
  deferred. There is no unanswerable narrowing to disclose, and emitting the field anyway would assert a
  condition the analysis did not leave open.

No code change. Recorded so the next pass does not re-open it.

### fixed — and `deny Net[…]` was the same defect again, one field over (2026-08-01)

`DenyRule.netClasses` had the identical shape to the `unknownClasses` defect below: parsed, populated,
and read by neither `deniedLayer` nor `unverifiedHoleRule`. Same verb pair, same two directions.
MEASURED on `deny Net[unknown-host] app` over a report whose only Net reaches a `known-partner` host:

| verb | before | |
|---|---|---|
| `gate` | exit 0 | correct — the destination class is excluded |
| `fix-gate --strict` | exit 1 + a remedy naming `app.callPartner` | OVER-CHARGE: a hoist instruction for a boundary the policy does not deny |
| `unverified --strict` | exit 0, `ok: true` | UNDER-REPORT: an `Unknown`-carrying passer goes unnamed |

**What made this one different, and it was the whole of the work.** A reason class is DERIVED from
fields the records already carried (`unknownWhy` + `direct` + `calls`, §6.2's own resolution). A Net
destination class cannot be: it is a function of the host literal surface and the project's
`net-partner` set, and neither travels on a `FixFn`. So it is THREADED — the report's own ⟨0.20⟩
`netClass`, read verbatim the way `gate --report` reads it, on records where the field is
**non-defaulted** so no construction site can silently rebuild the bug. No second fixpoint: the
producer writes `netClass` from the already-accumulated host surface, so the transitive answer *is* the
field's value, and re-deriving it could only disagree with the gate.

An empty class set means NOT-forbidden, for destinations as for reasons — the disclosing direction for
both callers, and the same withholding `evaluateGate` performs. The unfloored/floored reason-class split
is untouched (the matcher takes the unfloored map, `--class` keeps the floored one).

MEASURED A/B, pollen and candor-swift's own `Sources`, 6 policies × 3 verbs × 2 corpora:

- **Gate verdicts moved: 0.** All 12 `gate` cells byte-identical, and all 4 scan-route `--policy` runs
  exit-identical. This changes what is disclosed, not what is decided.
- **Holes no longer named: 0.** Every A/B cell, both corpora.
- **Holes newly named: +49** on pollen under `deny Net[known-partner]` (410 → 459) — Unknown-carrying
  functions the narrowed rule PASSES, which `unverified` had been certifying clean. Same +49 on the
  scan-time note.
- **Remedies withdrawn: 6** (pollen, `deny Net[known-partner]`, exit 1 → 0), against a `gate` that exits
  0 on the same report and policy. Those were hoists proposed for a boundary the policy does not deny.
- **Unnarrowed policies byte-identical**: `deny Net`/`deny Exec`, `pure`, `deny Unknown[dispatch]`.

Reachable before this fix and much more so after it, so fixed with it: `ruleUpgrade` reconstructed a
rule from `effects` + `scope` alone, dropping every narrowing filter. Under `deny Net[unknown-host] app`
it told the operator their rule was `deny Net app` and offered `deny Net Unknown app` as the fix —
an edit that **silently widens the Net denial from one destination class to all of them** while
presenting itself as the addition of one token. 408–410 rows per pollen run carried that. Each term is
now spelled with its own filter and the upgrade widens the `Unknown` term alone, byte-for-byte the rust
reference's `rule_and_upgrade` (PART 12d pins the two against each other) — which subsumes and replaces
the raw-line source form the entry below introduced.

Pinned by `ScopedNetRemedyProcessTests` (14 rows: 2 gate controls, and every "must now be silent" paired
with a "must still fire", including the absent-`netClass` row where the gate's answer is a refusal).
Suite 535 passing (3 module-const rows still expected failures); smoke 108/108; fuzz 25/25;
fabrication-probe clean; conformance PART 27 green, 16 live swift cells OK.

### fixed — a class-scoped `deny Unknown[…]` meant something different to `fix-gate` and `unverified` than to the gate (2026-08-01)

`DenyRule.unknownClasses` was parsed and populated, and **neither `deniedLayer` (the `fix`/`fix-gate`
crossing predicate) nor `unverifiedHoleRule` (the provable-purity predicate) consulted it.** Both read a
narrowed rule as the bare `deny Unknown`, and off that one missing conjunct they broke in OPPOSITE
directions. MEASURED on `deny Unknown[reflect,unresolved] app` over a report whose only hole is
`native:dlopen`:

| verb | before | |
|---|---|---|
| `gate` | exit 0 | correct — the class is excluded |
| `fix-gate --strict` | exit 1 + a remedy naming `app.nativeHole` | OVER-CHARGE: a red CI check and a hoist instruction for a boundary the policy does not deny |
| `unverified --strict` | exit 0, `ok: true` | UNDER-REPORT, and the worse half |

The second is why both halves are one change. The layer PASSES the function while it still carries an
`Unknown` — that IS a pass-but-Unknown hole — and `unverified`, the verb whose entire job is to say a
green gate is not provably green, returned a green of its own. Fixing only the fabrication would have left
its silent mirror standing.

Both predicates now go through one `ruleForbids`, taking the function's TRANSITIVE reason classes
(`unknownWhy` now rides on `FixFn`, non-defaulted). An empty class set means NOT-forbidden — matching
`evaluateGate`, which withholds a scoped rule rather than charging on a default — and that is the
disclosing direction for both callers: `fix-gate` withholds a remedy the gate would not charge, and
`unverified` reads "not forbidden" as "this layer passes it" and names the hole. The map is UNFLOORED for
matching and stays FLOORED for `--class` filtering; each is the conservative choice for its own question.

MEASURED, pollen (`~/git/pollen`, 459 Unknown-bearing functions) and candor-swift's own `Sources` (54):

- **The partition is now exact.** Every Unknown-bearing function is either a gate violation or a disclosed
  hole. Before: up to **459** functions (pollen) and **54** (self) were NEITHER — silently certified.
  After: **0**, on all 7 narrowed policies tested.
- **Zero real disclosure loss.** Every function the gate charges is still covered by a remedy — uncovered
  = 0, before and after. The remedies that disappeared (up to 292 on pollen) were all for functions the
  gate does not charge.
- **Unnarrowed policies are byte-identical** — `pure`, `deny Exec`, `deny Net Exec Fs`, `deny Unknown`,
  and `deny Unknown[dynamic]` (which expands to every genuine class, so it is the convergence control).

Reachable only through this fix, and so fixed with it: `ruleUpgrade` reconstructed a narrowed rule with
its class filter dropped and appended a second token, offering the operator `deny Unknown Unknown app` as
the edit that fixes their gate. A narrowed rule's source form is now the raw line and its upgrade is that
rule UNNARROWED.

Pinned by `ScopedUnknownRemedyProcessTests` (12 rows: 2 gate controls so the comparison cannot go vacuous,
and every "must now fire" paired with a "must still be named"). Four-way conformance OK incl. PARTs 12b
and 27.

### fixed ⚠ — a rebound `Process` program reported BOTH commands (2026-08-01)

The command surface was a union of every locator write to a handle, with no notion of one write killing
another:

```swift
p.executableURL = URL(fileURLWithPath: "/bin/sh")
p.executableURL = URL(fileURLWithPath: "/bin/zsh")
try? p.run()                                    // reported cmds: ["/bin/sh", "/bin/zsh"]
```

Only `/bin/zsh` can run, so `/bin/sh` sat on the surface for an execution that does not exist and
`allow Exec /bin/zsh` failed on it. FAIL-CLOSED — a spurious failure, never a missed one — so a false
positive rather than the cardinal sin.

It was worth fixing because the engine's two locator mechanisms disagreed about one shape: the
URL/URLRequest path WITHHOLDS on a straight-line rebind (`u = URL(…)` enters `movedNames`, no host is
claimed) while this path unioned. Withholding here instead would have cost every ordinary single-write
`Process` its command.

A write W now kills an earlier write V iff **W's enclosing statement list is V's list or an ancestor of
it** — "control reaching past W has passed through W and can no longer be carrying V". Deliberately NOT
collapsed, each pinned by its own test: a conditional second write (`if c { p.launchPath = … }`), a pair
inside a block read from outside it, and anything across a closure boundary. `execLocatorInvisible` is not
subject to the kill either — a literal that dominates an unreadable write does overwrite it, but that is
the one direction here that turns a refusal into a claim, and its only support would be the dominance
argument being introduced in the same change.

A/B: **zero field diffs** across pollen, swift-syntax and candor-swift's own sources (8.5k functions) — no
command, host, path or effect moved on any real code; the shape is rare, which is also why it survived.

### fixed ⚠ — ⟨0.24⟩ `unverified --strict` and `fix-gate --strict` certified an INCOMPLETE report (2026-08-01)

SPEC §3.2 ⟨0.24⟩ (candor-spec `0075987`). The gate has honoured the ⟨0.21⟩ completeness manifest for three
rungs — `ok` requires no violation AND a complete analysis, and an incomplete-but-clean report exits 2.
Nothing else did. candor-ts measured the same hole in its MCP `candor_gate`; this engine ships no MCP and
no LSP, so the equivalent surfaces are its other machine-output verbs, and two of them had it. Measured,
one report declaring one `unanalyzed` unit, one policy that finds nothing:

    gate --report R --policy P          exit 2    ok:false   incomplete:true + the manifest
    unverified --strict …               exit 0    ok:TRUE
    fix-gate   --strict …               exit 0    ok:TRUE

`--strict` is how CI consumes both, so a pipeline running `unverified --strict` over a partially-parsed
tree got a green from the verb whose whole job is "not PROVABLY clean".

**The shape is `whatif`'s, not the gate's: `ok` is OMITTED.** These verbs are advisory, and their
`ok: false` does not mean "did not certify" — it means "a hole/crossing EXISTS, here it is". A `false`
beside an empty `unverified`/`remedies` array would assert a finding the run never made, which is the
fabrication mirror and worse than the `true` it replaces; `true` over a knowingly partial universe is the
over-claim. So `incomplete: true` plus the manifest take the field's place, `if (r.ok)` reads falsy and
fails safe, and `--strict` exits **2** rather than the 1 that would claim a finding. The arrays still ship:
a partial answer that says it is partial beats a refusal. The gate keeps `ok: false`, unchanged — there the
`false` is a statement, not an invention.

A COMPLETE report is byte-identical to before, asserted in the same test.

### changed ⚠ — ⟨0.24⟩ `policyVocabulary.aliases` is an OBJECT, mapping each alias to its classes (2026-08-01)

SPEC §3.1 ⟨0.24⟩ (candor-spec `7f5b5ba`). This engine emitted `aliases: ["corp"]`, as did rust and java;
candor-ts emitted `{"corp": ["reflect"]}` and is right. The ruling did not go to the majority because it
was argued from §3.1's own sentence: `configSources: [path]` is rejected there because *a disclosure that
names the source but not the content leaves the reader knowing they were affected and not how* — and the
array of alias NAMES fails that same test one level down. Measured here, one unchanged policy line
`deny Unknown[corp] app` over one unchanged report whose only hole is `native:`:

    unknown-alias corp = reflect           exit 0      disclosed  aliases: ["corp"]
    unknown-alias corp = reflect,native    exit 1      disclosed  aliases: ["corp"]

Two different gates, one identical disclosure — so a reader diffing the two verdicts saw the exit flip with
nothing in the document accounting for it, and had to open the config file the disclosure exists to save
them opening. The value is now `{"corp": ["reflect"]}` / `{"corp": ["native","reflect"]}`.

A strict SUPERSET: the key set is exactly the array it replaces, so a consumer that only wanted the names
still has them. `config` is unchanged, and the block is still emitted only when a vocabulary was actually
consumed. Both gate routes build it from one shared function (`consumedAliasVocabulary`) — §3.1's
byte-equality between `scan --policy` and `gate --report` is a MUST, and this field's own history is what
two independent constructions of one disclosure cost.

### fixed ⚠ — a shadowed `Process` binder named the outer handle's program (2026-07-29)

The exec locator maps are keyed by NAME and body-wide. A `let p` inside a block SHADOWS an outer handle,
writes its literal under the same key, and the outer `p.launch()` below the block then reported a program
that handle was never given:

```swift
func spawn(make: () -> Process) {
    let p = make()                                          // locator unknown, never written here
    if true { let p = Process(); p.launchPath = "/bin/x" }  // a DIFFERENT binding
    p.launch()                                              // reported cmds: ["/bin/x"]
}
```

`allow Exec /bin/x` certified that call. Neither existing guard covers it: a shadow is not a reassignment,
so the move pre-pass records nothing, and the outer handle takes no write at all, so `execLocatorInvisible`
raises no refusal. The gate is now the binder COUNT — a name with more than one binder site in the unit
(the function's own parameters counted) is not a name a body-wide literal claim can be made about — and it
sits at the READ, so the suppressing half stays monotone.

`NameKeyedStateTests.disposition` said this map was safe because "a rebind of the handle is already
recorded in `movedNames`". True of a rebind, false of a shadow BINDER; the note is corrected in the same
commit, because the argument for keeping the map was resting on the premise that was wrong.

Measured cost: **zero rows** across pollen, applike, AppTarget, candor-swift and swift-syntax (8.6k
functions — no host, command, path or effect losses). The one shape it does cost is two DISJOINT bindings
sharing a name in sibling branches, where the per-function union would have been right — pinned as
`testKnownCostSiblingScopeHandlesShareANameAndBothAreRefused` so a future scope-aware refinement shows up
as a deliberate change rather than passing unnoticed.

### fixed ⚠ — the singleton FIELD had no type, so the call on it was silent-pure (2026-07-29)

Found by the A/B for the locator work, not looked for. A stored property's type came from its ANNOTATION,
or from a ctor CALL in its initializer. The dominant Apple-platform spelling is neither —
`private let session = URLSession.shared` is a member ACCESS — so the field stayed untyped, every call on
it missed κ and resolved to no unit, and the enclosing function read **silent-pure**. On a realistic
target, three network-performing methods were absent from the report altogether. No amount of host or
command extraction reaches this: the effect itself was never charged.

The same inference already existed for a LOCAL binding — `SINGLETON_ACCESSORS` is in the classifier and its
comment says `let d = UserDefaults.standard` carries the type. Only the field case was missing.

The inference is `Type.member : Type`, true for the canonical singleton accessors and NOT in general, so it
is guarded by that existing allowlist plus a bare-uppercase-identifier base. A `static let logger: Logger`
on a local type would otherwise type the field as its OWNER and resolve calls to the owner's methods,
fabricating whatever those do — the mirror fixture for exactly that was confirmed to FAIL when the
allowlist is removed, so it is not a vacuous control.

Measured A/B: pollen gained **5 new report entries and 29 enlarged effect sets, with zero losses**. Traced
to ground truth: a SwiftUI card holding `MedicationStore.shared` calls `store.log(…)`, which calls
`saveEntries()`, which writes to `UserDefaults` — a real disk write, reported as pure. `MedicationStore`
declares `public static let shared = MedicationStore()`, so the type premise holds exactly.

### fixed ⚠ — locator provenance 3/3: the property write that names the program (2026-07-29)

`Process()` takes no command. The program is named by a property WRITE (`p.launchPath = "/bin/sh"`,
`p.executableURL = URL(fileURLWithPath: …)`) and executed by `p.run()`/`p.launch()`, which take no argument
at all — so the direct-argument rule saw no literal anywhere on the Foundation subprocess surface. EVERY
`Process` form yielded no `cmds`: `allow Exec` failed closed over all of it, and the `classifyCommandHead`
cliff refinement (a visible `curl` reaching `Net`) never fired. The write is now carried forward to the
launching verb.

**The launching verb also marks `Exec` INCOMPLETE when it cannot read the program, and that half is not
optional.** Before this mechanism the surface was always empty and `allow Exec` failed closed *by accident*.
The moment a literal can be captured, a benign visible `/bin/sh` would otherwise COVER for a runtime
program spawned beside it and certify the whole function — the AS-EFF-008 masking evasion, and the precise
way this work could have made the gate quieter. Marking it changes nothing for the all-invisible case an
empty surface already refused. Pinned directly and transitively.

**The A/B found a fabrication in this mechanism that all 25 fixtures had passed.** A `SequenceExpr` is
FLAT — the parser gives `p.launchPath = "/usr/bin/" + tool` as `[lhs, =, "/usr/bin/", +, tool]` — so reading
the element after the `=` yielded the literal `"/usr/bin/"` and reported *that* as the program, which
`allow Exec /usr/bin/` would then have certified for an entirely runtime command. It surfaced on a negative
control written into the corpus, not in a unit fixture; the remainder is now re-wrapped and handed to the
resolver that already knows how to refuse it. Three fixtures were added from that one finding.

Measured A/B (4 corpora, 8 568 functions): **12 functions gained a command surface** — `/usr/bin/iconutil` in pollen's icon
tool, `/bin/sh` across candor's own soundness fixtures, `/usr/bin/git`/`curl`/`iconutil` in the app target —
`+1 Net` from a command-head refinement, and **zero losses of any kind**. swift-syntax's `ProcessRunner`
(`process.executableURL = executableURL`, a parameter) correctly gained nothing: a real-world negative
control. Conformance four-way OK; smoke 108/108; fuzz 25/25; fabrication-probe clean.

### fixed ⚠ — locator provenance 2/3: the local the locator was bound to (2026-07-29)

The other half of the URLSession surface: `let u = URL(string: "…")!` then `dataTask(with: u)`, and the
POST idiom `var req = URLRequest(url: …); req.httpMethod = "POST"`. rust/java/ts all extract from a local
binding as well as from an inline literal. The literal now travels through the SAME const-string index the
direct form uses, so the host refinement, the ⟨0.13⟩ `Llm` classification and the privacy manifest follow
without a second resolver.

Admitting `var` — which the `URLRequest` idiom forces, since a request cannot be configured any other way —
needs a claim the walk could not previously make, because the walk is flow-INSENSITIVE: it records a
binding at the declaration and reads it at the call, in SOURCE order. A rebind later in the text (or
earlier in TIME, because the pair sits in a loop) would leave a stale literal standing and the report would
name a destination the program never contacts. So a **pre-pass** now sweeps the whole body before a single
call is collected and records every name whose value can move: a whole-name or compound assignment, an
`inout` pass, or a property write outside an allowlist of spellings proven not to move the locator
(`httpMethod`/`httpBody`/headers/caching — `url` pointedly absent). A moved name carries no claim at all,
at EVERY use, including one lexically earlier than the move.

The two pre-pass maps are classified in `NameKeyedStateTests` as `deliberatelyKept`, and for the opposite
reason to the hedges beside them: every other row there asks what a rebind does to a fact, while these ARE
the record that a rebind happened — clearing one on a rebind would delete the evidence that suppresses the
claim and leave a fabricated host standing.

Measured A/B (4 corpora): +1 host, +1 `Llm` classification, +1 `unknown-host` → `known-partner`, zero
losses of any kind. Cumulative for 1+2: **13 hosts gained, 3 destination classes named, 0 effect sets
shrank, 0 literals lost, 0 entries dropped.**

### fixed ⚠ — locator provenance 1/3: the constructor between the literal and the call (2026-07-29)

swift captured a Net host only when the literal was a DIRECT string argument of the establishing call —
`NWConnection(host:port:)`, the single idiom conformance PART 4e pins. On Apple platforms almost nothing
is written that way: `URL(string:)` interposes, so **every `URLSession` form yielded no `hosts`** and read
`netClass: ["unknown-host"]`. Three live consequences, all on the released line: a narrowed
`deny Net[known-telemetry]` passed GREEN over a `URLSession` call to `api.segment.io`; a call to
`api.openai.com` never reached the §1 ⟨0.13⟩ `Llm` refinement or the privacy manifest; and `allow Net`
failed closed over essentially all Apple-platform code. rust/java/ts all unwrap their equivalents.

`URL(string:)` / `URL(fileURLWithPath:)` / `URL(filePath:)` / `URLRequest(url:)` (and the `NS` twins) now
resolve to the locator they carry, nested and bounded, through the same const-anchored resolver the direct
form already used — so `Llm`, `netClass` and the privacy manifest all follow with no new machinery.

This moves the gate in the RELAXING direction, so the guard is an **allowlist of companion arguments**,
the exact inverse of the denylist rule that governs narrowing an over-approximation: an unrecognised label
refuses. `relativeTo:` is why — `URL(string: "/v1/track", relativeTo: base)` keeps its authority in `base`,
and reading the `string:` argument would fabricate the host `/v1/track`. A locally-declared `URL` type or
free function shadows the unwrap, as every κ entry point in this engine does.

Measured A/B (4 corpora, 8 568 functions): 12 hosts gained, 2 `unknown-host` → `known-telemetry`,
**zero effect sets shrank, zero hosts/cmds/paths lost, zero entries dropped**.

### fixed ⚠ — ⟨0.24⟩ neither §3.1 rule has a carve-out, and both of ours did (2026-07-28)

SPEC §3.1 ⟨0.24⟩ (candor-spec `1503368`). **Precedence binds `forbid`/`allow` too**: measured,
`deny Fs` + `forbid app.Domain -> app.Infra` in one policy exited 2 with the certain violation absent from
the document — the identical harm the precedence rung closed, surviving under a different rule KIND,
because those two refusals returned before the report was even opened. Now exit 1, the document names the
violation, and the unevaluated rule is disclosed beside it. The refused rules are still never evaluated
(the gate is handed a deny-only policy), so no `allow` can be certified off a wire that does not carry the
AS-EFF-008 surface-completeness marker.

**And the refusal document has no exempt cause**: an unreadable policy, a report that never loaded AS one,
a broken `.candor/config` and an invalid baseline now all write the same fail-closed document
(`ok:false`, `refused:true`, the reason, no `violations` key). A stale green on disk does not care why this
run declined to overwrite it. The one case that still writes nothing is a usage error inside the flag loop,
where `--gate-json`'s value is not yet resolved — asserted, not assumed.

### fixed ⚠ — ⟨0.24⟩ the precedence fix FABRICATED a violation, and this is the half that makes it safe (2026-07-28)

SPEC §3.1 ⟨0.24⟩ (candor-spec `5a8cf48`), found by implementing `7271c69` rather than by reading it.
Removing the refusal's short-circuit made the evaluator reach code it had never reached: the reason-class
matcher floored an unknown class set at `unresolved`, so a scoped `deny Unknown[unresolved]` over an entry
whose `Unknown` is INHERITED and reasonless began emitting an actual violation RECORD — in the same run
whose stderr said that rule could not be evaluated over that function. A self-contradicting document,
reachable only THROUGH the soundness fix.

    entry `app.orphanU` (inferred [Unknown], direct [], no calls), deny Unknown[unresolved]
      after the precedence commit   exit 1, violations: [{fn: "app.orphanU"}]   <- FABRICATED
      now                           exit 2, the refusal document, no violations key

That floor is the right fail-closed default for a MATCHER — "could this rule apply?" — and the wrong basis
for a FIRING — "did it?". **A fail-closed default is not portable between a predicate that GUARDS and one
that CHARGES.** The `unresolved` default is still applied, at the ENTRY (both `gateInputFromScan` and
`gateInputFromReport`), gated on a DIRECT `Unknown` the function did not name — where it composes and where
it is evidenced. The matcher now WITHHOLDS instead, per (rule, function): the same rule fires on a function
whose match its own entry evidences and is withheld on one whose it does not, in the same run, with exit 1
for what fired and a disclosure for what could not be evaluated.

### changed ⚠ — ⟨0.24⟩ the gate verdict's `coverage` block spells its name list `packages` (2026-07-28)

SPEC §3.1 ⟨0.24⟩ (candor-spec `aafa021`), which pins the verdict's coverage block as
`{ "uncovered": <n>, "packages": [ … ] }` for the first time. §2 defines the *report's* ledger —
`coverage.uncovered` as an array of `{name, calls}` — and that is a different shape from the *verdict's*,
so the verdict shape was never stated and the engines diverged unobserved: rust and ts emitted `packages`,
candor-swift emitted `modules`, and §3.1's single prose mention said `modules` too, because it was written
describing this engine's output. `packages` is correct, and not because it is three-to-one: the §2 envelope
names the very same objects `package`/`packages`, so a verdict that renames them mid-document is drift, and
`module` already means a different thing in two of the four implementation languages.

**A machine consumer reading `coverage.modules` from a candor-swift verdict must move to
`coverage.packages`.** Both swift routes go through one writer, so `scan --policy` and `gate --report`
change together and §3.1's byte-equality is unaffected. NOT renamed: the `privacy-manifest --verify --json`
document's own `coverage.modules` — that is the privacy/1 extension's surface, no clause and no conformance
PART pins it, and it is recorded as the second instance of the same hole rather than renamed unilaterally.

### fixed ⚠ — ⟨0.24⟩ policy VOCABULARY anchored at the target on a scan and at the policy on a gate (2026-07-28)

SPEC §3.1 ⟨0.24⟩ (candor-spec `99eb4e9`). §3.1's MUST NOT names three channels an effect must never enter
a gate through; review found a FOURTH that no engine tested — `.candor/config`'s `unknown-alias`. The two
routes anchored config discovery DIFFERENTLY (gate verbs at the policy file's directory, scan routes at the
target), so with the policy filed OUTSIDE the scan target the same rule expanded differently and §3.1's
byte-equality MUST was breakable by a file that is neither the report nor the policy. Measured, one report
+ one policy `deny Unknown[corp]`, `unknown-alias corp = reflect` filed beside the POLICY:

    gate --report R --policy P    exit 0    alias found — narrows to [reflect], no match
    scan TARGET   --policy P      exit 1    alias NOT found — widened to a bare `deny Unknown`

Vocabulary now travels with the policy that uses it: `unknown-alias` resolves relative to the resolved
`--policy` file's directory on BOTH routes. Target-scoped keys (`deps`, `net-partner`, scan settings) keep
anchoring at the target, because they describe the thing being scanned.

**And the ambience is disclosed.** When a config file supplied vocabulary that PARTICIPATED in the verdict,
the `--gate-json` document names it under `policyVocabulary: {config, aliases}` — the file AND which aliases
it supplied. Discovery walks parent directories, so an alias
file anywhere above the policy participates; a verdict changed by a file the operator cannot see named is
the ambient-input failure this format exists to refuse. Named only when an alias was actually consumed — a
config defining aliases nobody asked for is not an input to this verdict.

### fixed ⚠ — ⟨0.24⟩ an unrecognised token silently REWROTE the rule — in EVERY policy value list (2026-07-28)

SPEC §6.2 ⟨0.24⟩ (candor-spec `382a7e0`), which withdraws its own asymmetry argument — "a dropped policy
token leaves a WIDER rule standing, so the failure is loud". Measured on this engine, over a signature
whose ONLY hole class is `indirect`:

    deny Unknown[dispatch,indirct]  typo BESIDE a valid token — dropped, the rule NARROWED to
                                    `[dispatch]` and stopped gating the `indirect` hole it was written
                                    for. EXIT 0 on BOTH routes. FAIL-OPEN, and the common case.
    deny Unknown[corp]              sole unrecognised token — "candor: ignoring policy rule (unknown
                                    reason-class/alias `corp`)" printed, and then the rule KEPT and
                                    WIDENED to a bare `deny Unknown`, exit 1. A FALSE DISCLOSURE, the
                                    `net-partner` class PART 13b exists for.
    after                           both exit 2 on BOTH routes, naming the token and the accepted set.

A policy that cannot be honoured as written is not silently rewritten into a different policy. The
narrowing direction is the common case, because a typo lands beside correct tokens far more often than
alone. `parsePolicy` now returns a `ParsedPolicy` carrying `errors`; the rules still parse, so the
ADVISORY readers (`parsepolicy`, `unverified`, `fix`, `fix-gate`) are unchanged — `parsepolicy` is the
conformance suite's four-way grammar witness and its battery deliberately contains a rule with an
unrecognised token. It is the GATE routes (`scan --policy` and `gate --report`) that refuse, before any
verdict is derived and with no `--gate-json` document, so §3.1's byte-equality holds on a broken policy by
there being nothing to disagree about. A `.candor/config` `unknown-alias` still resolves.

**EXTENDED TO ALL THREE VOCABULARIES** after candor-spec `be0b9a9` widened the ruling (it had said
"reason-class" only because a reason-class token was what the review measured, and the argument in it never
mentioned which vocabulary the token belonged to). Both siblings are live fail-opens:

    deny Net[known-partner,unknown-hosst]   narrows to [known-partner] — exit 0 where the correctly
                                            spelled rule exits 1
    unknown-alias house = dispatch,indirct  the DEFINITION becomes {dispatch}; the policy line
                                            `deny Unknown[house]` reads perfectly well and gates nothing

The second is the quietest of the three: the typo is in the vocabulary the policy is written AGAINST rather
than in the policy itself. Reserved-NAME rejection (`unknown-alias reflect = …`) is a different rule and
stays warn-and-skip, pinned four-way by conformance PART 4.

### fixed ⚠ — ⟨0.24⟩ a refusal wrote NO `--gate-json` document, so CI re-read yesterday's green (2026-07-28)

SPEC §3.1 ⟨0.24⟩ (candor-spec `107755b`). The canonical CI wrapper is
`candor-swift gate … --gate-json v.json || true` then `jq .ok v.json`. Seed `v.json` with a green document
from a previous clean run, then refuse:

    before   exit 2, v.json UNTOUCHED — `jq .ok` returns the stale `true`
    after    v.json = {spec, ok:false, refused:true, reason:"…"} — `jq .ok` returns false

Deleting the path is not the fix: a consumer that treats a missing file as "nothing to report" fails open
by a different route. The naive read of a document this format emits has to be the safe one, because the
naive read is the one that ships. The document carries **no `violations` key**, and that absence is the
load-bearing part — the gate is making no claim about violations, and `[]` is precisely the claim it
cannot make. All three answerability refusals (`forbid`, `allow`, a scoped `deny` whose scoping datum is
absent) take it, on `--gate-json <path>` and on `--json`. A broken gate CONFIG or a report that never
loaded AS one still writes nothing (§3.3 cause (a)) — there the input to the verdict is unreadable, so
even `refused: true` would attribute a refusal to a policy nobody could parse.

### fixed ⚠ — ⟨0.24⟩ a refusal standing beside a FIRING rule DELETED the certain violation (2026-07-28)

SPEC §3.1 ⟨0.24⟩ (candor-spec `7271c69`), which corrects its own ruling of an hour earlier. The
precedence is **violation (1) > refusal (2) > incomplete (2)**, and the first rung is forced by Lemma 2
rather than chosen: if a rule FIRES on evidence the report carries the policy is Rejected, and `Reject` is
upward-closed, so however an unanswerable rule would have resolved cannot un-reject it. Measured on a
two-entry report, one policy:

    deny Fs                                        exit 1   document names `app.writes`
    deny Net[unknown-host] app                     exit 2   no document (the entry has no netClass)
    BOTH IN ONE POLICY                             exit 2   NO DOCUMENT AT ALL          <- pre
    BOTH IN ONE POLICY                             exit 1   document names `app.writes` <- post

The harm was **in the document, not the exit code**: the refusal ran before the gate did, so the verdict
that would have named the certain violation was never computed, and the finding vanished from every
machine channel. Byte-identical in harm to the ⟨0.21⟩ incomplete-analysis path one rung down, and the
same fix — compute the verdict first, decide the exit from it. The refusal is **not swallowed**: every
unanswered rule is still named on stderr beside the verdict it is not part of. A refusal with no firing
rule beside it still exits 2, unchanged.

### fixed ⚠ — ⟨0.24⟩ a CORRUPT chained dep entry was skipped, so the calls it answered read PURE (2026-07-28)

The sibling of the `gate --report` rung below, one layer over, found while verifying it. This file's own
header already states the principle — a dep report that does not parse FAILS the run, because "silently
skipping either would make every call into that dep read pure" — and `(e[k] as? [Any]) ?? []` plus a
`continue` on a missing `fn` undid it one entry down. Measured on the two-tree fixture (dep `hit()` reads
`/etc/hosts`, app `go()` calls it, `deny Fs`), the dep's one entry doctored:

    intact dep report   go -> ['Fs']                     exit 1   the gate catches it
    unchained control   go -> invisible: ['RatesDep']    exit 0   the honest hedge
    `fn` key deleted    go -> ABSENT from `functions`    exit 0   a ⟨0.21⟩ PURITY CLAIM
    `inferred: [1]`     go -> ABSENT from `functions`    exit 0   a ⟨0.21⟩ PURITY CLAIM

Both corrupt arms are **strictly more confident than not chaining the package at all**, over a function
the dep report was trying to say was effectful. A dep entry with no readable `fn`, or with a §2 list key
that is present and is not a list of strings (`inferred`, `hosts`, `cmds`, `paths`, `tables`, `invisible`,
`incomplete`, `unknownWhy`), now FAILS the run (exit 2) naming the report — the posture the loader already
takes for a report that does not parse at all. An **absent** optional key still takes its default, pinned
by its own control: an entry carrying only `fn`, `hash` and `inferred` still joins.

### fixed ⚠ — ⟨0.24⟩ a `gate --report` key that is PRESENT but unparseable was coerced to its empty value (2026-07-28)

SPEC §2 ⟨0.24⟩ (candor-spec `38ba3e2`). The shape that generalises the count-0 and missing-`functions`
rungs is *a reader that recovers from a type mismatch by substituting the default* — and on every key in
this format that default is the PERMISSIVE value (`0`, `[]`, absent), so the coercion converts corrupt
input into a claim, and the claim is always the safe-looking one. Measured before, `deny Net` over a
one-entry report, all four binaries rebuilt at HEAD:

    entry with NO `fn` key, `inferred: ["Net"]`   rust 2   ts 2   java 2   swift 0   <- silently dropped
    entry with `inferred: [1]`                    rust 2   ts 0   java 0   swift 0   <- three fail open

The first row is the cardinal-sin shape exactly: a CORRUPT entry silently became an ABSENT one, and under
⟨0.21⟩ absent is a positive purity claim about a function the report was trying to tell you about. Now
each is a refusal (exit 2) naming what could not be read: `fn` must be a non-empty string; a §2 list key
that is PRESENT must be a list of strings (`inferred`, `direct`, `calls`, `hosts`, `cmds`, `paths`,
`tables`, `netClass`, `unknownWhy`); `unanalyzed` and `coverage` must parse.

`unanalyzed` is the sharpest of them, because its **non-emptiness IS the fail-closed trigger**: read as
empty, `NOT certified` (exit 2) becomes `policy ✓` (exit 0). Both spellings the spec measured now refuse —
a bare string list (`["src/broken.swift"]`, which all four engines dropped) and a non-list.

An **absent** key still takes its documented default, and that separation is pinned by its own control: a
minimal entry carrying only `fn` and `inferred` gates normally in both directions. Conflating absent with
present-but-unparseable would refuse every legitimate report.

### fixed ⚠ — ⟨0.24⟩ `gate --report`'s reason-class refusal was OVER-BROAD, and named the wrong function (2026-07-28)

SPEC §3.1 ⟨0.24⟩ names this engine's refusal by name. **The refusal is MINIMAL, and monotone denial is
what makes that safe**: a class-scoped `deny` is not unanswerable merely because some evidence is missing,
because the class set only ever GROWS (§6.2 — a reason is *contributed*, never retracted) and `Reject` is
upward-closed in it. When the classes determinable FROM THE ENTRY ALONE already intersect the filter, the
rule FIRES and no further evidence could change that.

A reasonless **DIRECT** `Unknown` contributes `unresolved` from the entry alone, with no transitive step —
so `deny Unknown[unresolved]` over it is answerable. Measured four-way on a one-entry report, all four
binaries rebuilt at HEAD:

    deny Unknown[unresolved]              rust 1   ts 1   java 1   swift 2   <- over-broad
    deny Unknown[unresolved] app.direct   rust 1   ts 1   java 1   swift 2   <- and with a scope

Exit 2 is not wrong in the fail-closed sense; it is a **worse answer than the correct one**, and a verb
whose value is being a pure function of its input should not decline questions it can answer.

**And the remedy pointed at the wrong function.** Over a report with three `Unknown` carriers — one direct
and reasonless, one inheriting through a `calls` edge to it, one inheriting from nowhere the report names
— `deny Unknown[dispatch,unresolved]` refused naming `app.inheritU` where rust, ts and java all name
`app.orphanU`. Same exit code, and the only actionable part of the message was wrong. Both halves are one
fix: `unresolved` is now contributed at the ENTRY, before the fixpoint, so `app.mystery` and (transitively)
`app.inheritU` both have non-empty class sets and the refusal falls through to the one entry whose reason
channel really is missing. The refusal predicate itself is unchanged.

Contributing at the ENTRY rather than at the join is what makes it COMPOSE: a caller of one reasonless
entry and one `dispatch:` entry accumulates `{unresolved, dispatch}` and is caught by both filters — the
§6.2 counterexample in which *adding* a call turned a red verdict green. It is gated on a **direct**
`Unknown` the entry did not name, never on the reason set being empty, because emptiness is also what an
inherited `Unknown` looks like and marking those is the mirror fabrication. Same shape as candor-rust
`gate.rs` and candor-java `Loader` (`82bf4d4`).

One pre-existing fixture moved with it: `testScopedUnknownDenyWithNoReachableReasonIsRefused` posed
`direct: ["Unknown"]` (the test helper defaults `direct` to `inferred`) while its prose said "an Unknown
with neither its own `unknownWhy` nor a `calls` edge". Those are two different states and ⟨0.24⟩ separates
them; the fixture had picked one spelling of two, and now poses the inherited one it meant.

### fixed — ⟨0.24⟩ `gate --report` over a count-0 report printed `policy ✓` and nothing else (2026-07-28)

SPEC §3.1 ⟨0.24⟩, as corrected in candor-spec `0744d29`. A report presented DIRECTLY to the gate with
`analyzed.count: 0` makes the same claim as a chained one — it judged nothing, so it licenses no purity
claim — and the verb MUST say so. Measured before, on a count-0 report with `deny Net`:

    exit 0, stdout empty, stderr exactly `candor-swift: policy ✓`

**The exit code and the verdict document are UNMOVED, deliberately.** §3.1 makes byte-equality with
`scan --policy`'s `--gate-json` the acceptance test and a scan of an empty facade package exits 0 with a
clean verdict, so diverging would split the verb this rung exists to keep single; §3.3 enumerates exactly
two exit-2 causes (a broken gate CONFIG, an INCOMPLETE analysis of the target's own code) and a
judged-nothing dependency is neither. And a verdict is an ASSERTION — the consumer has no evidence of any
effect here, so manufacturing one would be the fabrication mirror of the silent under-report. What was
missing was the human channel: `analyzed.count: 0` already rode the machine one. So a caveat now goes to
stderr naming the locator, and byte-equality is re-verified (12 policies).

The unreadable-manifest rows reach the same caveat, because a claim that cannot be READ is not a claim. And
they no longer reach the verdict: an unreadable `count` contributed to the document's own `analyzed.count`,
measured at **`count: true` -> `analyzed: {count: 1}`** and **`count: -1` -> `analyzed: {count: -1}`** — a
fabricated number in the machine channel, the mirror of the missing disclosure. Both are now `0`.

### fixed ⚠ — ⟨0.24⟩ `analyzed: {count: true}` read as JUDGED — a BOOLEAN is not an integer (2026-07-28)

SPEC §2 ⟨0.24⟩ names this engine for it. Foundation bridges a JSON `true` to `__NSCFBoolean`, and
`__NSCFBoolean as? Int` **succeeds with `1`** — so the manifest reader took `{count: true}` for "one unit
judged" and granted the package **full coverage, byte-identically to `count: 2`**. The caller into that
package then dropped out of `functions` entirely: a ⟨0.21⟩ **positive purity claim licensed by a manifest
that made no readable claim at all** — the fabrication mirror of the rung directly below, arriving through
a language's type bridge rather than through a logic error.

Measured on the two-tree fixture (dep report doctored to `functions: []`, app calls an API the dep never
listed), one row against its own control:

    count: 2                     goUnlisted -> ABSENT from `functions`   (correct: an all-pure claim)
    count: true   pre            goUnlisted -> ABSENT from `functions`   <- indistinguishable
    count: true   post           goUnlisted -> invisible: ['RatesDep']   + κ ledger + advisory

The rejection is made **before** the integer cast and on the number's own type tag (`objCType == "c"`,
which is the boolean spelling on Darwin Foundation *and* swift-corelibs-foundation), because no test on
the *value* could separate them — `count: 1` and `count: true` are the same number. `count` must be a
**non-negative integer**: a boolean, a fraction (`2.5`), a negative, a string or a missing `count` are all
**present-but-unreadable**, which is not a claim, so coverage is withheld. `2.0` is a legitimate JSON
spelling of `2` and is still believed — the anti-flood control for the numeric half.

The predicate is now **one function** (`claimsToHaveJudgedNothing`) shared by the chained-dep route and
`gate --report`, so the two cannot drift into two readings of one integer. Seven new rows in the shape
table, the boolean one verified to fail before the fix.

### fixed ⚠ — ⟨0.24⟩ a chained report that JUDGED NOTHING no longer reads as an all-clear (2026-07-28)

SPEC §2's three-row table. A chained dependency report carrying `functions: []` **and**
`analyzed.count: 0` bought a consumer **more confidence than not chaining the package at all**: every
call into it dropped out of `functions`, which under ⟨0.21⟩ is a positive purity claim, with no advisory
in either channel — while the same scan with **no dep report** correctly discloses `invisible` +
`coverage.uncovered` + the κ nudge. A silent under-report, and conformance PART 26 measured it in all
four engines (64 live cells ABSENT here).

Measured, two-tree fixture (dep `hit()` reads `/etc/hosts`, app `go()` calls it, `deny Fs`):

    unchained        go -> invisible: ['RatesDep'], coverage.uncovered, κ nudge   exit 0
    trusted          go -> ['Fs']                                                 exit 1
    count: 0   pre   go -> ABSENT from `functions`, no coverage, no advisory      exit 0
    count: 0   post  go -> invisible: ['RatesDep'], coverage.uncovered, κ nudge   exit 0

**The wire already distinguished the two cases and nothing read it.** A facade target scans to
`count: 0`; an all-pure target scans to `count: n` with the same empty `functions`. So `count: 0` now
registers into a new `unjudgedPkgs` — chained (its keys are still asked) but NOT covered, the same
treatment ⟨0.21⟩ `incompletePkgs` gets and for the same reason: coverage is the rule that turns a
report's SILENCE into a purity claim, and a report that judged nothing is all silence. Entries are
untouched; only coverage is withheld, so nothing is ever downgraded or dropped.

**The second row is the control, and a fix that hedged it too would have deleted chained coverage rather
than implemented the rule.** `count: n > 0` with an empty `functions` is a legitimate all-pure claim §2
rule 3 says a consumer SHOULD believe: unchanged, believed, no new hedge, no advisory. Both directions
are mutation-verified — forcing the count-0 arm covered turns the three FLOOR tests red and leaves the
control green; hedging both arms turns the control (and eight pre-existing coverage tests) red and
leaves the FLOOR test green.

Two reconciliations, running in **opposite** directions, because they follow what the second report
*says*. An INCOMPLETE report makes a specific negative claim about the package's source, so it beats a
complete sibling. A count-0 report makes no claim at all, so a package chained once judged and once not
**keeps** its coverage — letting an empty report withdraw an earned purity claim is the mirror sin.

Blast radius, real code: **1 report in 37** emits `count: 0` (swift-syntax's 21 modules + candor-swift's
2 + 14 soundness fixtures) — and it is swift-syntax's `SwiftSyntax-all`, a target whose only source file
is a comment saying "this is a fake target that depends on all targets". A rare facade, not half a dep
tree. PART 26 now prints `swift  SEPARATED on 24/80 cells — the engine distinguishes them`, where all
four engines printed INDISTINGUISHABLE.

### changed — ⟨0.24⟩ a `--class` value that cannot be honoured is REFUSED, not quietly narrowed (2026-07-27)

SPEC §6.2's **value grammar**, which conformance PART 27 found unimplemented in **all four** engines
rather than divergent between them — the suite's only `engine: "*"` waiver, and the last thing holding
the floor below 0.24. `--class <c>[,<c>…]` takes ONE comma-separated list of the six reason classes plus
the aliases `dynamic` and `*`. Two things that used to exit 0 on `unverified --class` (this engine's only
`--class` consumer — there is no `blindspots` or `callers` verb here) now exit **2**:

- **an unrecognised token.** `--class dyanmic` printed `--class ignores unknown reason-class …` and
  carried on with whatever was left of the list — for a one-token list, an EMPTY filter. It now names the
  token and lists the accepted set. `*` is also honoured only after the whole list is walked, so
  `--class *,dyanmic` reports the typo instead of short-circuiting past it.
- **a repeated `--class`.** It was last-wins, silently discarding the first list. A second occurrence is
  a usage error, not a union — and not last-wins either.

**Why the query side refuses what the policy side drops**, since the asymmetry reads as an inconsistency
until it is written down: a token dropped out of `deny E Unknown[reflect,dyanmic]` leaves the **wider**
rule standing, so the mistake is loud — the gate over-fires and somebody comes to look. The same token
dropped out of `--class` leaves a **narrower** filter, and a narrower filter on `unverified` comes back
as a **smaller number**, indistinguishable from a real all-clear in the one verb whose whole job is to
say "green, but not provably so". A refusal also emits **no answer document at all**; a narrower result
one exit code away from a refusal is the same fail-open in a different hat.

`parseClassFilter` now throws `ClassFilterUsageError` rather than warning, so the rule lives in one
place. Nothing changes for well-formed input — the new suite pins the unfiltered baseline and each
filter's exact selection alongside the refusals.

### added — ⟨0.24⟩ `ambiguous:` is a fifth §4 kind: candor-swift already conformed; the controls did not exist (2026-07-27)

SPEC §4's `unknownWhy` kind set gains **`ambiguous:`** — name resolution was ambiguous, so no owner could
be formed at all. §4 ⟨0.24⟩ warns that an engine holds this vocabulary **twice** (a prefix/string
classifier feeding §6.2's class table, and a typed/structural one) and that when §4 goes stale the string
half stays right while the typed half does not — measured on the reference JVM engine, where one token
classified `dispatch` on the string path and `unresolved` on the typed path, silently.

**candor-swift holds it ONCE.** `reasonClass(_:)` (Policy.swift) is the only representation: an
`unknownWhy` token is a raw `String` from its emission site to the JSON writer, with no `Kind` enum, no
union, no accepted-prefix set and no validator anywhere in `Sources/`. Its `dispatch` arm has covered
`ambiguous` since the ⟨0.19⟩ reason-scoped rung. So the JVM failure mode is structurally unreachable here
and **nothing in production changed** — no report byte, no gate verdict. `dep:<hash>`/`dep-stale:<pkg>`,
which §4 ⟨0.24⟩ registers as permanent kinds rather than migration ones, sit in no migration bucket
either: this repo has none, and they project to `unresolved` exactly as the spec prescribes. The two
places the kind set could have drifted in prose — `AGENTS.md` and `README.md` — never restate it; they
give two examples of a reason, which is not a set.

**What was missing is the control §4 ⟨0.24⟩ asks for**, and its absence is the whole point of the clause:
without it, "added a fifth kind" and "stopped checking the kind set" are the same diff. Added at both
levels, over the path this engine can actually meet the kind on — it EMITS no `ambiguous:` (its producers
are `dispatch:`, `callback:`, `dynamicMemberLookup:`, `contentsOf:` and the `dep:` pointers) but it
**RELAYS** one, since `loadDepIndex` carries a dependency's own tokens across the join. A fabricated
`banana:whatever` and a relayed `ambiguous:go` are driven through `scan --policy` and `unverified
--class`, the two verbs whose class sets are accumulated by two independent code paths
(`Gate.buildGateInput`, `Fix.reasonClassesTransitive`) — the divergence shape §4 describes.

Mutation-verified with four mutations, each caught by a **different** arm: the blanket catch-all →
`dispatch` fails both controls; dropping the `ambiguous` prefix fails the gate and both class paths;
recognising the token SHAPE (`contains(":")`) instead of the SET leaves every gate arm of the
`ambiguous:` test green and is caught only by the fabricated kind; and normalising the relayed token to
its class is caught only by the round-trip arms.

### added — ⟨0.24⟩ `gate --report`: the gate as a function of a GIVEN signature (2026-07-27)

    candor-swift gate --report <locator> --policy <file> [--json] [--gate-json <f>]

SPEC §3.1's ⟨0.24⟩ verb: apply a policy to an EXISTING report, with **no scan**. Exit codes and verdict
shape are exactly `--policy`'s on a scan (0 / 1 / 2); the only difference is where `S` and `D` come from.
`--json` **is** `--gate-json -` — the verb's machine output is the verdict, and a second meaning for
`--json` would be the one place a consumer could tell the two routes apart. A query verb, so it inherits
§3.3.1 unchanged: the same three locator forms, the same discovery and `CANDOR_POLICY`/config fallbacks,
and no positionals (a stray one is a usage error — `gate` has no argument of its own, and a swallowed
token is how a gate runs green).

Two things this buys. It is the **supply-chain verb** — gating a dependency's published report is what an
adopter actually wants and could not express without re-analysing code they do not have. And it makes the
code-implements-spec direction **testable**: every other route recomputes the effect set from source, so a
defect in the gate and a defect in the classifier were indistinguishable from any test this repo could
write.

**THE SEAM.** `evaluateGate` now takes a `GateInput` — a record of already-accumulated maps — built either
by `gateInputFromScan` (the reason-class fixpoint and the per-fn `netClassesOf` derivation, moved out of
the gate body and off `main.swift`) or by `gateInputFromReport`. There is deliberately **no second copy of
the §6.2 matching**: the clause mandating this verb exists about exactly that mistake, an open-coded copy
of a classification rule drifting from the gate's, silently, because nothing compared them.

**REPORT-LOADING.** This engine ships no `callers`/`show`/`where` (it is the producer; the read-only
queries are candor-query's), so `gate` is its first verb that CONSUMES a report to reach a verdict. The
§3.3.1 locator machinery already existed and is reused (`resolveReportLocator`, `discoverReportPrefix`,
`discoverPolicy`); the reader itself is new, because it must read **strictly less** than the existing one.

**THE MUST NOT.** §3.1: an engine must not re-derive, widen or re-classify, and an ABSENT entry is absent
— the ⟨0.21⟩ purity claim — never back-filled from a callgraph sidecar or a chained dep. `loadGateReport`
opens the report file(s) and nothing else: no `.callgraph.json` (which `loadFixModel` does merge, for
fix/fix-gate/tour/path), no `.hierarchy.json`, no `loadDepReports` chaining, and `hosts`/`cmds`/`paths`/
`tables`/`netClass` taken verbatim rather than re-matched or re-mapped through this machine's
`net-partner` config. Proved with `app.Facade.load` ABSENT from a report while three baits sit beside it:
a sidecar naming it and edging it to a `Net` unit, a chained dep report giving it `Net` outright, and a
`.candor/config` `deps` key inside the one directory the verb does open a config from. Verdict clean; the
positive control beside it (same directory, same baits, a report that DOES carry the effect) exits 1.
Both halves mutation-verified — back-filling from either the sidecar or the dep flips the clean half to
exit 1. Separately measured: gating a report written WITH a `net-partner` config, from a process whose
config has none, still produces the verdict byte-for-byte — `netClass` came off the wire.

**ANSWERABILITY — three refusals, each fail-OPEN if approximated instead.** `forbid A -> B` is refused
whole-policy: a report carries an entry only for a function with an EFFECT, so a wholly pure unit has no
entry and no edges, while `forbid` matches on NAME. `allow <E> …` is refused whole-policy: the AS-EFF-008
surface-completeness marker does not ride the wire, and `netClass: unknown-host` is not it (that token
also names a merely unrecognised host). Whole-policy in both cases because enforcing the answerable half
and exiting 0 is gateless-green. The third is per-(rule, function): a class-scoped `deny` whose scoping
datum is ABSENT on a matched entry. **Measured on this engine with the check disabled:**

    report                                    deny Net[unknown-host]   deny Net
    Net-bearing entry, netClass ABSENT        exit 0  ← green          exit 1

    report                                    deny Unknown[dispatch]   deny Unknown
    Unknown, no unknownWhy and no calls edge  exit 0  ← green          exit 1

The narrowing succeeds *because the evidence is missing* — an absence-keyed relaxation of a fail-closed
gate. Per-(rule, function) so a scoped rule whose own matches carry their evidence still evaluates; the
message names the exact `deny` line, the function, and the remedy. None of the three fires on a report
this engine wrote.

**EQUIVALENCE, and it is byte-level.** 80 rows over four corpora — candor-swift's own `Sources` (526
analyzed fns, 20 policies, up to 95 violations), a reason-class fixture, a host-literal fixture with a
`net-partner`/`unknown-alias` config, and a tree with an unreadable file — every `--gate-json` document
BYTE-EQUAL between `scan --policy` and `gate --report`, and every exit code equal. `analyzed.count`,
`reasonClass`, `netClass`, the ⟨0.15⟩ coverage advisory and the ⟨0.21⟩ `incomplete`+`unanalyzed` manifest
(the exit-2 rows) all included. No divergence found.

**MODEL CROSS-CHECK** against `candor-spec/reference/policy_model.py`: 256 signatures × 5 verbs = 1280
rows. `deny Fs Unknown[reflect,unresolved]` and `pure` agree 256/256. All 100 disagreements are ONE
family — `Llm ∈ S` with `Net ∉ S` under a `deny Net`, where the model applies Definition 4's refinement
preorder (`Llm ⊑ₑ Net`) and the engine intersects the denied set with `inferred`; direction is uniform,
model REJECT / engine pass. That is the same model-versus-contract shape SPEC §6 pins for `Db` (since
amended out of the model, so the residual has MOVED rather than closed): §6.2's normative `deny` grammar
has no refinement clause. It is also unreachable from a scan — SPEC §1 ⟨0.13⟩ has the engines CO-EMIT
`Llm` and `Net`, and this one does at three sites in `CallCollector.swift`. Restricted to that
well-formed sub-lattice (`Llm ⇒ Net`), **0 disagreements**. Not patched here: making `deny Net` fire on
`Llm` alone is a family-wide contract change, not a candor-swift one.

Pinned by `GateReportVerbProcessTests` (15 process-level cases, each verified to FAIL under a targeted
mutation of the shipped binary) plus four `smoke.sh` cases. `swift test` 387 passed; `smoke.sh` 108/0.

### ⚠ soundness — a chained dependency's ACCESSOR read, and the UNBOUND factory call, were silent-pure (2026-07-27)

Two chained-boundary defects found by conformance PART 24 (split-invariance) on its first run, each
re-derived from a hand-written two-package fixture. Under ⟨0.21⟩ an absent-but-analysed function is a
positive purity claim, so both were false all-clears rather than gaps.

- **A property ACCESSOR on a dependency's type.** `l.v` where `L` is a chained dependency's type and `v`
  is a computed/lazy/static property that performs I/O. The dep's report already carried `L.v ['Fs']
  unitKind:accessor` — every reader-side branch in the property-read path was gated on
  `localTypes`/`localProtocols`, so the read fell off the end of the chain and was never recorded.
  Not lazy-specific: computed, lazy and static spellings were all silent. PART 19's fixture reads a
  module-level GLOBAL, which IS modelled, so the accessor spelling had never been asked.
- **A factory call with NO intermediate binding.** `build().fetch()` and `getDyn().run()` read
  silent-pure while `let c = build(); c.fetch()` resolved and `let t = getDyn(); t.run()` disclosed
  `Unknown[dispatch:untyped cross-package receiver]`. That is a hole in a SHIPPED guard: PART 21's
  ruling is that an unformable key must not read pure, and PART 21's fixture binds the result.

Both fixes emit the call shape the join already understands, so **neither needed a report-format
change**: the accessor read becomes a `propertyExternal` candidate joined against the sibling report
under `<Module>#<Type>.<member>` (the third member of the `stringifyExternal`/`deinitExternal` set), and
the unbound receiver recovers its provenance through `depFactoryCallee` — now a shared function, so the
bound and unbound spellings cannot drift apart again.

The mirror controls, each verified by mutating its guard out: a LOCAL type whose accessor is pure,
sharing a name with a dependency type whose same-named accessor is `Fs`, stays pure (it resolves to its
own unit — the reason this is a candidate set and not a `propertyEdges` entry); a dependency accessor
the report shows as pure, and a dependency STORED property, add nothing; `max(a,b).advanced(by:)` and a
call on a nested local `func`'s result acquire no hedge.

A/B over 8 real Swift targets: **unchained is byte-identical** (3082 entries, 0 changed) — with no dep
report loaded neither candidate set is consulted. Chained against per-module swift-syntax reports,
candor-swift's own scan gains 35 `Unknown`-only entries and 0 real effects, every one traceable to a
genuine SwiftSyntax accessor unit the dep's report itself marks `Unknown`. The A/B also caught the one
over-fire this join has had: `.map(String.init)` keyed swift-syntax's own `extension String`, so
`.init`/`.self`/`.Type`/`.Protocol` are now excluded as metatype spellings no accessor can answer.
`CANDOR_DEPMEMBER_DEBUG=1` prints each candidate and whether it hit, because a diff shows which
functions moved and never which key moved them.

### soundness — `unverified --class` read the direct `unknownWhy` as if it were the transitive one (2026-07-27)

`unverified` names the functions a `pure`/`deny E` layer PASSES without proving anything. Its ⟨0.20⟩
`--class` filter matched against the report's `unknownWhy` FIELD, which is the wrong quantity twice:

- SPEC §4 makes `unknownWhy` **direct-only**, so a function that INHERITS its `Unknown` records no
  reason of its own — and matched no class, so every inherited hole was dropped by every filter.
  44% of pollen's `Unknown`-bearing entries (192/435) and 67% of candor-swift's own (35/52) are that shape.
- SPEC §6.2 ⟨0.24⟩: a reasonless `Unknown` **CONTRIBUTES** `unresolved`. The site contributed nothing,
  so `--class unresolved` — the filter whose job is the holes nobody could classify — missed them.

The tell is that `--class dynamic` names every genuine class and so cannot exclude a hole, yet returned
strictly fewer. Measured, `deny Exec`, holes unfiltered → `--class dynamic`:

| target | unfiltered | dynamic BEFORE | dynamic AFTER |
|---|---|---|---|
| pollen | 387 | 230 (−41%) | **387** |
| candor-swift | 51 | 16 (−69%) | **51** |

Both halves are required and each is the other's guard: contributing on absence alone would give an
inherited `Unknown` `unresolved` when its callee classified it `dispatch` — the fail-open traded for its
fabrication mirror. So the contribution is gated on `direct` ∋ `Unknown` (the function introduced the
hole and named nothing), and inheritance is resolved by the same least-fixpoint over `calls` the gate
uses. The filter still discriminates after the change — pollen `--class unresolved` = 6 of 387,
`--class native` = 0 — which is the control that separates this from "everything matches everything".
`UnverifiedClassFilterTests` pins both directions; the mutation dropping the `direct` gate fails only the
control rows. No report-format change: `direct` and `calls` were already on every entry, unread.

The ⟨0.24⟩ projection change does **not** move any gate verdict here: candor-swift attaches a reason at
the SOURCE (`dep:<hash>` synthesized per dep entry exactly when the dependency classified nothing), so a
function's class set is never empty and the gate's empty-set default is unreachable — instrumented, 0
fires across 487 `Unknown`-bearing functions on two real targets, and the three-row counterexample
(reasonless dep, reasoned dep, both) is already rejected on the both row.

### soundness — ⚠ a binder that CAN type its new binding still has to invalidate the old one (2026-07-27)

A review found one site; the rename control that reproduced it found four more. `shadowName` drops the
four name-keyed FLAGS and `clearBindingTypeOnly` drops the TYPE indexes — and every branch that
succeeded in TYPING a rebound name called the first and wrote `vars` over the top, leaving `protoTyped`
describing a binding that is no longer there. The member-dispatch site consults `protoTyped` BEFORE the
`vars` root, so the fresh type does not mask the stale protocol, and the call dispatched over the
SHADOWED parameter's conformers:

| binder | reads | rename control |
|---|---|---|
| `switch e { case .active(let j): j.run() }` beside `j: Job` | `['Fs']` | ABSENT |
| `if let j = o { j.run() }` | `['Fs']` | ABSENT |
| `xs.forEach { (j: Ctx) in j.run() }` | `['Fs']` | ABSENT |
| `let (j, _) = (Ctx(), 1); j.run()` | `['Fs']` | ABSENT |
| `func inner(_ j: Ctx) { j.run() }` inside `f(_ j: Job)` | `['Fs']` | ABSENT |

**The clear is also a RECOVERY**: the stale entry was not only fabricating, it was masking the shadowing
binding's own type, so `if let j = o { j.go() }` and the closure form now resolve `Ctx.go` for the first
time. The ordering carve-out (`let u = u.asURL()` resolves THROUGH the entry being cleared) is a
denylist and is pinned by its own row — the mutant that clears unconditionally fails only that one.
A/B over 13 real Swift packages: 0 gains, 0 losses; the shape needs a stale `protoTyped` under a
shadowing binder, which no corpus site has (instrumented: 0 of 89 live-index hits at the payload site),
so the corpus is the fabrication control and the fixtures are the evidence.

`NameKeyedStateTests` was green through all five and correctly so — it derives the SET of name-keyed
maps and checks each map's classification, and what was violated is per-NAME and per-CONTROL-PATH,
which a parse tree cannot see. Both derivable strengthenings were priced and both would have PASSED on
the defective code; the limit is now stated in that file rather than left to be assumed away.

### deps — ⚠ completeness, and the identical-entry rule at every trust level (2026-07-27)

- **A complete report no longer cancels an incomplete sibling's hedge over the same package.** Coverage
  turns SILENCE into a purity claim (§2 rule 3), so a set of reports' silence is only as strong as the
  weakest completeness claim in it — **two reports covering one package do not cover the same SOURCE**.
  Measured: with A complete and B declaring `unanalyzed`, B alone hedges `invisible: ['RatesDep']` and
  A+B went ABSENT. The sharper form is candor-rust `63bbe87`'s argument on the completeness axis: two
  fresh reports disagreeing on a key withdraw it (§2 rule 1, correctly) and complete-wins turned that
  withdrawal into a positive purity claim over a function both reports call effectful. The cost is a
  hedge, never an effect — entries are untouched either way.
- **The identical-entry exemption now applies at every trust level.** Two byte-identical entries from
  two STALE reports were withdrawn as ambiguous, costing the §2.1 `Unknown` downgrade the stale arm
  exists to produce (`go` went from `['Unknown'] dep-stale:RatesDep` to a bare ledger hedge). 476 of
  8367 join keys already collide within a single real report, across 12 of the 13 corpus packages, so
  the population is not marginal. candor-rust `6f2210c` aligned.

### fix — `--workspace`'s cache sweep, twice more (2026-07-27)

- **It deleted a report a healthy sibling had just written.** The sweep skipped deps that SUCCEEDED,
  which is not the set of files THIS RUN PRODUCED: a workspace holding one package twice (a vendored
  fork beside the upstream checkout) has the FAILED copy owning exactly the file the healthy copy wrote,
  and the retry-plus-second-sweep deleted it twice. The consumer went from `['Fs']` with its literal
  surface to `invisible: ['Shared']`. The guard is the simplest one — never delete a file this run
  wrote — and the per-dep failure line no longer claims a removal that did not happen.
- **The sweep's manifest parse was not the writer's, and a comment said it was.** The sweep anchored
  after `Package(`; the writer takes the first `name:` in the whole file. A hoisted target or dependency
  array splits them, and both failure directions land at once: the stale report SURVIVES (a ⟨0.21⟩
  purity claim over a dependency that writes to disk) and a user-placed file under the invented name is
  DELETED. There is now one parse and one name transform, both the writer's, both called by the writer.

### soundness — ⚠ an enum-case payload binding is a LOCAL, and no shadow guard knew it (2026-07-27)

`typeEnumCaseBinding` typed `case .active(let c)` when the case name was unambiguous and carried exactly
one associated value. Everything else — the `case let .active(c)` spelling (the `let` outside the
parens, which parses to a bare `patternExpr > identifierPattern` with no `ValueBindingPattern` to
match), an ambiguous case name, and every multi-payload pattern the arity guard refuses to type — left
the bound name in NEITHER `vars` NOR `boundLocals`, i.e. invisible to every shadow guard in
`CallCollector`. Two fabrications followed, both measured on real code:

- **a BARE READ of the name charged the enclosing type's same-named property.** Alamofire's
  `AuthenticationInterceptor.adapt` was charged its own `credential` accessor; `WebSocketRequest.didClose`
  was charged the inherited `Request.error`; TCA's `TypeSyntax.identifier` was reported as its own
  caller.
- **PASSING it as an argument charged a same-named FREE FUNCTION**, because the fn-ref-as-argument rule
  (`xs.map(transform)`) can only skip arguments it can see are locals. `UploadRequest.task`'s
  `case let .data(data)` resolved to the unrelated `DataRequest.data`, and inherited an `Unknown` from it.

**AND THE SECOND FABRICATION MANUFACTURED A DISCLOSURE, which is why the previous round reverted.** A
phantom free-fn reference resolves to no local unit, and that is exactly the Driver's test for "this unit
reaches code the scan cannot see" — so vapor's `DecodingError.reason`, whose only unresolvable "call" was
the name of its own `case let .dataCorrupted(ctx)` binding, carried an `invisible: [HTTPTypes]` it had no
business carrying, and `DecodingError.description` inherited it through `self.reason`. Both units are in
the report ONLY because of that disclosure, so closing the fabrication removes the entries. A vanishing
report entry looked like the cardinal sin and was a fabricated disclosure being withdrawn.

A/B over 13 real Swift packages (11,924 report entries): **0 gains, 8 fabricated call edges removed, 13
manufactured `invisible` disclosures withdrawn and one fabricated `Unknown`** — every change traced to
source.

The payload names live in their own LEXICALLY SCOPED set rather than in `boundLocals`, and both halves of
that were forced by measurement. Folding them into the function-wide set drops the genuine property read
that FOLLOWS the block (swift-syntax's `IfConfigDiagnostic.asDiagnostic` binds `syntax` in three `if case`
blocks and then reads the real `self.syntax`) — a silent under-report manufactured by a fabrication fix.
Scoping `boundLocals` itself instead is worse: `Driver` reads it once, AFTER the walk, where a restored
set is empty, so `if c { let loadIt = { }; loadIt() }` starts edging to a same-named free function.
Both directions are pinned by fixtures, and five mutants each fail a named one.

### process — the set of name-keyed maps a rebind must invalidate is now DERIVED (2026-07-27)

One mechanism has produced **seven** defects in `CallCollector` across three days, every one the same
shape: a name-keyed fact outliving the binding that set it. `42093b6` removed the enumeration of binder
FORMS by binding to `IdentifierPatternSyntax`, which is where the language puts every pattern binding —
and it clears a LIST of maps, which is the same enumeration one level up. Two of the seven were maps
missing from that list.

`NameKeyedStateTests` makes the obligation derived rather than listed: it parses `CallCollector.swift`
with SwiftParser, enumerates the class's stored properties from the parse tree, and requires each one to
be classified — cleared (and whether scoped), deliberately kept as a hedge, a program-wide index, or not
per-binding at all. **Adding a map without that decision fails a test**; classifying one as cleared
without writing the clear fails another; classifying one as scoped without both saving AND restoring it
fails a third. All three verified by mutation, and the stale-entry direction caught a real one on its
first run. What is derived is the SET (nobody keeps it current, in either direction); what is authored
is the JUDGEMENT, which has to be — whether a `[String: X]` is keyed by a binding name or a type name is
a fact about meaning, not syntax, and the two hedging sets must NOT be cleared.

The classification is also where the two maps this pass did NOT fix are filed, with their measurement,
so the next audit inherits the numbers instead of the surprise.

### soundness — ⟨0.21⟩ a chained report that DECLARES ITSELF INCOMPLETE no longer grants coverage (2026-07-27)

⚠ **A dependency report carrying a non-empty `unanalyzed` was still registering full coverage for its
package** (`Deps.swift`). §2 rule 3 turns a report's SILENCE into a purity claim; a report with a
non-empty `unanalyzed` has just said it never read some of its own source, so its silence about that
source answers nothing. The same door `stalePkgs` closed, read one step earlier — staleness asks
whether to believe what a report SAYS, completeness asks whether its silence means anything.

Measured on the two-tree fixture: a call into a dep API the incomplete report has no entry for went
from `invisible: ['RatesDep']` unchained — the honest hedge — to **absent from `functions`**, a ⟨0.21⟩
positive purity claim, the moment the report was chained. candor-ts, which found this door in its own
sweep (`21277eb`) and whose treatment this ports, measured the single-tree control over the same
sources at exit 2 ("a gate cannot be green over unanalyzed code"), so chaining an incomplete report was
strictly WORSE than not chaining it.

The TREATMENT differs from staleness because the evidence does. A stale report's entries are assertions
from a build this engine will not repeat and are downgraded to `Unknown`; an incomplete report's
entries were derived from source it DID read and are kept **unchanged** — effects, literal surfaces and
all. Only the SILENCE hedges: strictly additive, no effect is ever removed. Staleness is checked FIRST
(a report we do not trust cannot be trusted about its own completeness), a package chained both
complete and incomplete keeps the complete report's coverage, and half 1's unanswerable-key `Unknown`
speaks BESIDE the ledger hedge rather than being replaced by it — the trade candor-ts measured going
the wrong way, where withholding coverage silently took `deny E Unknown[dispatch]` from exit 1 to
exit 0. Six guards, six mutants, each failing its named test and only it. ⚠ a chained consumer may
newly carry `invisible` where a dependency's report is incomplete; regenerate baselines.

Corpus: 0 of 34 real Swift packages produce a report declaring an `unanalyzed` unit, so the rung is
inert there — the corpus is the fabrication control and the fixtures are the evidence. It fires exactly
when a dependency ships source candor cannot read, which is precisely when its silence is worth least.

**A second, smaller repair fell out of the fixture**: two reports carrying an IDENTICAL entry for the
same key were withdrawing it as ambiguous. The header's canonical-path dedup catches the same FILE
loaded twice but not the same report present under two names — the ordinary shape once `--workspace`
prepends its scanned directory to a configured `CANDOR_DEPS`. §2 rule 1 forbids PICKING between
candidates; there is nothing to pick when they are equal.

### soundness — a stale report BESIDE a fresh one withdrew the fresh answer (2026-07-27)

⚠ **A package chained both FRESH and STALE read as a positive purity claim** (`Deps.swift`). Two
mechanisms met. §2 rule 1 withdraws a key two entries share, so the fresh `{Net}` entry and the stale
`{Unknown}` entry for the same dependency function cancelled each other and the key resolved to
NOTHING; `stalePkgs.subtract(coveredPkgs)` then — correctly — left the package COVERED on the fresh
report's authority, and §2 rule 3 turned that nothing into a claim. Measured on the two-report fixture:

    unchained          go -> invisible: ['RatesDep']          the honest hedge
    FRESH report only  go -> ['Net'] + the host literal
    STALE report only  go -> ['Unknown'], dep-stale:RatesDep
    FRESH *and* STALE  go -> ABSENT FROM `functions`           a ⟨0.21⟩ purity claim

Strictly worse than not chaining at all, and NON-MONOTONE: adding a report removed an answer that was
already there. A dep directory holding one package twice is the ordinary situation rather than a corner
— candor-rust, which found this and handed it over, measured it at 7/167 of its own dep reports, 9/259
on pgman and 30/378 on ebman — and in this engine `--workspace` reaches it by construction, since it
PREPENDS its own scanned directory to the configured `CANDOR_DEPS` spec.

Rule 1 exists because two DIFFERENT dependency functions can share a leaf/tail2 key with nothing to
tell them apart. That is not this case: §2.1 has already ranked the two producers, so preferring the
trusted one is the rule the engine spent rule 2 stating, not a guess. Trust now decides first and the
collision rule applies WITHIN a trust level — trusted vs trusted withdraws permanently (unchanged),
trusted vs stale keeps the trusted entry whichever order they load in, stale vs stale withdraws
recoverably so a trusted report can still claim the key. The invariant the test asserts: **adding an
untrusted report to a dep dir that already holds a trusted one changes the consumer's report by
nothing at all.** ⚠ a chained consumer may newly carry effects it was silently dropping.

### data loss — `--workspace`'s cache sweep deleted reports the user put there (2026-07-27)

**`--workspace` removed every `*.json` in `<root>/.candor/deps` that its own path-dependency scans had
not produced this run** (`main.swift`) — including a report the USER placed there, which SPEC §2 makes
the ordinary way to chain a BINARY dependency, a hand-produced report, or another engine's report in a
polyglot repo. Unrecoverable, and unrelated to the stale path-dep report the sweep was aimed at. Not an
analysis defect at all, which is why it is stated on its own: candor's contract is that it does not
destroy information, and a file the user chose to put there is information.

The sweep exists for a real reason (`43a0eaa` — a stale child report standing in for a failed rescan is
a ⟨0.21⟩ false all-clear), so the fix distinguishes reports the run OWNS from reports it merely FOUND,
rather than sweeping less. Ownership is DERIVED from `Package.swift` and needs no marker file: the
candidates are the discovered local path deps, and a failed dep's report file is found by the package
name an earlier round recorded, else its own manifest's `name:`, else the directory basename — the same
three sources, in the same order, that the writer uses. Anything else in the directory is **named on
stderr and left in place**; whether to trust it is §2.1's staleness call, not the sweep's. Residual,
stated rather than hidden: a report for a package that USED to be a path dep and no longer is now
lingers — information kept rather than destroyed, and disclosed.

Two guards, two mutants, each failing its named test and only it. The manifest-name row uses a dep
whose DIRECTORY name differs from its package name, because with `Dep0/` holding package `Dep0` the
basename fallback answers correctly too and the branch under test could be deleted with the row still
green.

### soundness — a fifth name-keyed map a rebind never invalidated, and this one edges to a BODY (2026-07-27)

⚠ **`fnValueAlias` outlived the binding that set it** (`CallCollector.swift`). It maps an inferred
fn-value local to a NAMED LOCAL FUNCTION (`let g = eff` → invoking `g()` edges to `eff`), and no clear
path touched it: not `clearBinding`, not `clearBindingTypeOnly`, not `shadowName`, and
`leaveShadowScope` neither saved nor restored it. So an alias established for a name answered for every
LATER and every INNER binding of that name. Measured with the rename control:
`func f(_ jobs: [() -> Void]) { let g = eff; for g in jobs { g() } }` reads `['Fs']` — `eff`'s effect
charged to an invocation of a loop element — while the identical body binding `h` is ABSENT; the same
for an inner `let g = { }`, a visibly pure closure that inherited `eff`'s body.

This is the **fifth** map in one mechanism and the widest of them: the other four are TYPE indexes, so
leaking one charges whatever some type's member happens to do, while this one charges a named
function's entire transitive effect set. It is now cleared by `shadowName` and saved/restored by the
enclosing scope, with the same self-referential-initializer carve-out `protoTyped` needs (`let g = g`
resolves through the binding it replaces). Three guards, three mutants, each failing its named
assertion and only it.

Measured on 34 real Swift packages: **0 gains, 0 losses, 0 entry delta** — and per the standing bar
that clean diff is the fabrication CONTROL, not the evidence. Instrumented, the rung is established
exactly ONCE across the corpus (console-kit's `let rpp = linux_readpassphrase`) and the fix's trigger
— a rebind dropping a live alias — fires **zero** times there. The fixtures are the evidence.

### soundness — the FULL-QUAL dep-index key, and the guard it makes provable (2026-07-27)

**A third dep-index key shape: `pkg#<full qual>`.** The `CANDOR_DEPS` index held exactly `pkg#leaf`
and `pkg#tail2`, so a consumer that knew its target PRECISELY had no key to ask on — `Conn.send` and
`Mock.Conn.send` are one tail2 string, and the ⟨0.23⟩ `typeSurface.returns` join, which forms
`<pkg>#<type qual>.<member>` from a fully qualified path, could only ever miss on a nested type.
Normalized rather than raw, so a report another engine wrote as `mod::Type::fn` is keyed the way a
Swift call site spells it. Additive by construction against every other entry (a leaf key carries no
`.`, a tail2 key exactly one), and the **DEDUP is the whole safety argument**: for a 1- or 2-segment
qual the "full qual" IS the string already pushed, so an undeduped third push self-collides and §2
rule 1 withdraws a key that already worked. Both directions are asserted by one test and both were
verified to catch — with the dedup deleted, a bare free call into the dependency goes ABSENT from the
report, which under the ⟨0.21⟩ manifest is a positive purity claim. Index grew 14 535 → 15 398 keys
over seven real repos split one package per target; keys present before and absent after: 0. Report
bytes unchanged: 11 targets unchained and 43 chained consumers, all byte-identical, 0 gains, 0 losses.

**The `typeSurface` exact type-path match is no longer an open question.** It shipped honestly marked
UNPROVEN, because relaxing it to a suffix match failed no test — a suffix match returns a path of two
or more segments, the consumer forms a three-segment key, and the old index missed it. With the third
key the wrong answer LANDS: a factory returning a type the package does not declare then publishes the
nested type that merely shares its leaf, and the caller is charged an effect it cannot reach while
losing its disclosure with it. Pinned by a fixture written with the key, mutation-verified, and paired
with the row that must still resolve.

### ⚠ soundness — the five-shape cross-engine sweep (2026-07-27)

Five defect shapes confirmed in one engine each the day before, swept here. Three were PRESENT, one
ABSENT with the line that prevents it named, and one — swift's own — was VERIFIED holding and then
found leaking through two maps its verification did not cover. Every fix carries both fixtures (the
case that must now work AND the case that must still work), every guard was mutated out with its
named failing test recorded, and every arm's binary was kept by content hash.

**⚠ An untrusted chained report no longer grants COVERAGE.** §2 rule 3 turns a report's silence into a
purity claim and §2.1 says a report from another engine build is not ours to repeat; the loader did
both at once, so the keys a stale report CARRIED read `Unknown` (right) while every key it did not
contain read PURE. A stale report is now CHAINED but not COVERED — the split matters in both
directions, since gating the join on coverage too would take rule 2's downgrade with it (four named
tests). Measured live: with console-kit's six dependency reports marked as another build, 29 functions
gain an `invisible` hedge and 18 that were absent from the report entirely come back, 0 effect losses.

**⚠ The report differed from itself under `CANDOR_WORKSPACE_CHAIN`.** Protocol-CHA union entries were
appended from two DICTIONARY iterations, so five runs of one binary over Alamofire gave five report
hashes carrying the same 879 entries in five orders. Sorted at the point of emission; content
bit-identical.

**⚠ `--workspace` kept a previous run's report when this run's scan of that dependency FAILED.** The
child's stderr went to `/dev/null` and the skip was silent, so `.candor/deps/` handed the analysis a
stale answer and §2 rule 3 made its silence a purity claim — a warm run and a cold run of identical
source disagreeing, one reading `invisible: ['DepLib']` and the other absent from `functions`. Reports
no successful scan produced are now swept, the failure is disclosed with the child's own reason, and
the fixpoint re-runs once so a sibling that chained the removed report is re-derived without it.

**⚠ The reason-scoped gate was inert twice over.** `reasonClass` tested `dynamicMemberLookup` for
EQUALITY while the engine emits `kind:detail`, so `Unknown[reflect]` was silently unsatisfiable even
single-tree; and a chained dependency's Unknown arrived carrying only `dep:<hash>`, so the class was
lost at the first hop. Both fixed with no format rung — the dependency's report already carries
`unknownWhy`. Over a three-package chain `deny Unknown[reflect]` now bites single-tree, one hop and two
hops alike, while `[native]` bites in none of them and `[unresolved]` no longer fires on a classified
hole.

**⚠ Two name-keyed maps a binder never invalidated, both fabricating.** `protoTyped` charged a local
protocol's conformers to a call on a loop binder that shadowed the protocol-typed parameter;
`localConstStrings` attributed a literal host to a `dataTask` whose address is a runtime value. Each
measured with the rename control that separates a leaked flag from an untyped binder. The obvious
placement cost Alamofire's `URLRequest.init` its disclosed `Unknown` — SwiftSyntax walks a binding's
pattern before its initializer, and that function is `let url = try url.asURL()` — so the clear lives
where a binder cannot type the new binding, plus one line guarded on the initializer not mentioning
the name.

**The `unresolved` marker does NOT fail open here** (candor-ts `e66f29e` swept): it is DERIVED from the
effect set at the single writer, and over 12 004 real entries — 10 539 carrying `Unknown` — 0 fail the
marker and 0 carry a direct `Unknown` without an `unknownWhy`. The dead parallel `unresolvedSet`, whose
only possible future was to disagree with that line, was removed and the invariant pinned by tests.

**Half 1's provenance conjunct no longer fires on the enclosing type's own methods.** Instrumented over
14 targets it bound 289 locals — led by `rootOf`, `classifyItems`, `createFunction`, all enclosing-type
methods, then `sin`/`cos`/`atan2`/`sqrt` — and not one was a dependency factory. Now 123. The exclusion
is scoped to the enclosing type and its local supertypes, never a flat leaf set, because widening it
drops a genuine disclosure.


### ⚠ soundness — three defects in the erasure/typeSurface gates, found by adversarial review

Three fixes, each with its own two-direction fixtures and each guard verified by mutating it out and
naming the test that fails. A/B over 14 real Swift targets / 12 004 entries (pollen, candor-swift,
swift-syntax, Alamofire, vapor, TCA, SQLite.swift, swift-argument-parser, console-kit, Files, swift-log,
Commander, ShellOut, swifter): 0 effect gains, 0 losses, Unknown unchanged.

**A ternary's opacity is a claim about BOTH arms.** `rootOf` composed `cond ? a : b`'s monomorphization
flags with `||`, so a receiver monomorphized on one arm and ERASED on the other was treated as fully
monomorphized: the local-conformer CHA was skipped for the erased arm too and the function went ABSENT
from `functions` — a positive purity claim, under the ⟨0.21⟩ manifest, about a body that performs the
conformer's effect. Opacity licenses suppression, so it composes by conjunction.

**A binder is an `IdentifierPattern`, not an entry on a list.** `patternNames` enumerated three of the
seven `PatternSyntax` kinds, so `for case let x?`, `for case .some(let x)`, `for case let x as T` and
`for var x` never reached the shadowing path at all and the enclosing signature's opacity /
dependency-provenance flags stayed attached to the loop's own unrelated binding — silent-pure in one
direction, a false `Unknown[dispatch:…]` for a purely local value in the other. Now a walk for every
`IdentifierPatternSyntax` in the pattern subtree (verified in both directions against SwiftParser: every
bound name reaches one, and no non-binding pattern produces one), plus a catch-all that CLEARS any binder
no specific visitor claimed — so an unenumerated form defaults to dropping a stale binding rather than
keeping one. Two forms are now typed as well, since scoping alone left them untyped and silent for a
second reason: `for case let x as T` (T is written in the source) and `for case let x?` (Optional sugar).
A loop binder's type no longer outlives its loop. Also fixed: `catch let e as MyError` matched a
`DeclReferenceExpr` where the parser puts a `patternExpr > identifierPattern`, so that branch never fired.

**The `typeSurface` ANSWER must be unambiguous, not just the entry.** The ⟨0.23⟩ consumer keys a BARE
callee name against every covered package the file imports and gated only on the entry lookup being
unambiguous. Two chained packages both exporting `build` — one returning a type with an effectful
`fetch`, the other a type whose `fetch` is pure and therefore absent — charged the first package's effect
AND its path literal to a caller that reaches only the second, with `unresolved` left false so nothing
disclosed it. SPEC §2 rule 1's never-guess rule now applies across the file's imports too, and refusing
falls back to half 1's disclosure. `CANDOR_TYPESURFACE_DEBUG` reports `AMBIGUOUS` as its own verdict.


### ⚠ ⟨0.23⟩ `typeSurface.returns` — the factory-bound receiver resolves, not just discloses

`let c = build(); c.fetch()` types `c` from `build`'s RETURN type, and a PURE `build` is ABSENT from the
dependency's report entirely (SPEC §2 rule 3), so no consumer could recover it from the entries. Half 1
made that disclose `Unknown` instead of reading silent-pure; this recovers the effect. `deny Fs` on
identical source goes one-package exit 1 -> split+chained exit 0 -> exit 1 again.

PRODUCER: a new optional envelope field `typeSurface.returns`, mapping `<pkg>#<fn qual>` to
`<pkg>#<type qual>`, both FULLY QUALIFIED in this package's own namespace. Omitted when empty, so a report
with nothing to say is byte-identical to a pre-rung one and a ⟨0.22⟩ consumer is unaffected. A wrapper
return (`-> Conn?`, `-> Result<Conn,E>`, `-> [Conn]`, `-> Box<Conn>`) publishes NOTHING: the binding holds
the wrapper, and keying its `map` against the payload would charge effects nobody runs. A PROTOCOL return
IS published — `func make() -> SomeProtocol` is the commonest Swift factory — and the key it forms is
answered by the producer's `interfaceUnion` entry, so the two mechanisms are layered.

CONSUMER: a miss on `returns`, or on the entry lookup that follows a `returns` hit, falls back to half 1's
disclosure and never to silence — the index deliberately drops keys two entries share, so a miss cannot
tell "no such method" from "I withdrew the answer". A STALE producer's surface is not read at all.

Measured: 11 real targets unchained, 0 effect gains/losses/entry deltas and the only envelope change is
the new field (3 564 entries published). 5 chained consumers, 0 gains, 0 losses; the consumer arm is
entered 20 times and misses every time — instrumented via `CANDOR_TYPESURFACE_DEBUG`, which prints the
producer counts and every consumer hit/miss.

Residuals, deliberate: a NESTED type's method is unreachable for the consumer (the key is three segments
and the dep index carries `pkg#leaf`/`pkg#tail2` only — it misses and discloses); `-> any P` / `-> some P`
returns are refused.

### soundness — one apply site for a chained dep entry; the chained-GLOBAL one had drifted

The engine carried three copies of "inherit a chained `DepEntry`", and the chained-global read applied
the effects, `hosts`, `cmds` and `paths` while silently dropping `tables`, `invisible` and `incomplete`.
A consumer reading a dependency's effectful lazy global therefore inherited the EFFECT and none of the
dependency's own honesty markers — turning a qualified claim (`Fs`, plus a blind spot inside the
dependency) into an unqualified one. Now one `applyDepEntry`. No corpus output changes; the fixture is
the evidence.

### soundness — two scope leaks in the erasure gate, both silent under-reports

Both are the standing-bar item 0 shape — a fabrication fix narrowing past a real reach — and both are
invisible in a corpus A/B because each needs a name collision no measured target contains.

- The ELEMENT-opacity set was written in lockstep with the element TYPE (the CLEAR half of the scope
  discipline) but was never added to the scope SAVE. An inner block binding an existing name from a
  monomorphized source (`if c { let ys = xs.filter { … } }`, `xs: [some P]`) marked `ys` monomorphized for
  the rest of the FUNCTION, so the ERASED `ys: [any P]` parameter it shadowed lost its dispatch and an
  Env-performing function read pure.
- A nested `func`'s PARAMETERS were not a scope. `func outer(_ s: some P) { func inner(_ s: any P) { … } }`
  suppressed the CHA on `inner`'s genuinely erased receiver because the enclosing parameter, a different
  variable, is spelled `some`. The nested signature's own opacity is re-applied, so the mirror
  fabrication does not open.

### ⚠ soundness — implicit stringification through a PROTOCOL-typed operand (Swift arm of the four-way vein)

Closes a silent under-report (cardinal sin): `"\(e)"` / `String(describing: e)` / `print(e)` runs the
operand's `description` (or `debugDescription`), and when the operand's static type is an EXISTENTIAL
(`any P`), a GENERIC bound (`<T: P>`), or a caught `error`, the witness belongs to a CONFORMER — so
nothing was edged and the function read PURE while its `description` performed I/O. The concrete-operand
form was already modeled (the implicit-conversion vectors in smoke.sh); only the dispatching form was
missing. This is the Swift arm of the common-mode vein recorded in
`candor-spec/SOUNDNESS-VEIN-implicit-stringify.md` (found on HikariCP through SLF4J parameterized
logging by the dynamic oracle, reproduced in all four engines).

A stringification site whose operand is a local protocol — or one of the stringify/error protocols whose
CONFORMANCE is declared in the analysed code (`CustomStringConvertible`, `CustomDebugStringConvertible`,
`Error`, `LocalizedError`) — now resolves by CHA over the conformers (and their subclasses), edging to
the `description`/`debugDescription` accessor units that exist and climbing to an INHERITED witness (a
protocol-extension default) when the conformer declares none. `catch` bindings are typed for this path
only: the implicit `error`, `catch let e`, and the concrete `catch let e as MyError`.

PRECISE-OR-NOTHING, deliberately: an unresolvable conformer set edges nothing rather than disclosing
`Unknown` (a conformer with no `description` stringifies through the stdlib's PURE reflective default,
and interpolation is pervasive enough in Swift that an Unknown here would flood every report). RESIDUAL,
recorded not repaired: a conformer declared outside the analysed code whose `description` is effectful is
still missed. No fabrication: a String/Int/library operand edges nothing, and the external-protocol list
is closed by NAME precisely because Swift's inheritance clause is overloaded — `enum Suit: String`
records String as a "conformed supertype", so an open rule would edge every `"\(someString)"` to that
enum's `description`.

A/B over 10 real packages (Alamofire, console-kit, Files, SQLite.swift, swift-argument-parser,
swift-composable-architecture, swift-log, vapor, pollen, candor-swift itself — 4360 reported functions):
3 gains, all explained, all transitive `Unknown` inherited from units that already carried it —
SQLite.swift `Context.set` (`String(describing: result)` on a `Binding?` → `Blob.description` →
`Blob.toHex`), and vapor `BodyStreamResult.description`/`.debugDescription` (`"error(\(error))"` on an
`any Error` payload → `DebuggableError`/`ValidationsError`/`MacroError` `description`). Zero fabricated
effects; every conformance fixture byte-identical (the four-way differential is untouched).

## [0.23.1] — 2026-07-20

### performance — quadratic per-function loop-invariant removed (no output change)

The per-function analysis loop rebuilt `Set(freeFnByName.keys)` at every `CallCollector` construction —
`freeFnByName` is fixed after decl-aggregation and never mutated in the loop, so this was O(freeFns) × N =
**O(N²)** on any function-heavy corpus (ms/function rose 0.07 → 0.40 across 500→10000 funcs). Hoisted to a
single build before the loop → flat ~0.05 ms/function, **8.4× faster at 10k functions**. Report output
verified byte-for-byte identical (this is a loop-invariant hoist, not a semantic change); `swift test` green.

### ⚠ soundness — sync callback-invoker opaque-arg (Swift arm of the four-way parity fix)

Fixes a silent under-report (cardinal sin): an OPAQUE closure passed to a SYNCHRONOUS higher-order
invoker — `Sequence/Collection.forEach/map/filter/compactMap/flatMap/reduce/first/contains/allSatisfy/
sorted/min/max/…` (and their bare-`self` forms in a `Collection` extension) — read PURE, when the
invoker CALLS its closure argument in-thread. `xs.forEach(cb)` where `cb` is a fn-typed param is the
exact sibling of the already-correct direct call `cb()` and must contribute `Unknown` (`callback:<arg>`).
INLINE closure literals (`xs.forEach { … }`) keep their analyzed effect (charged lexically to the
passer — never reach the guard) and RESOLVABLE named callables (`xs.forEach(namedFn)`) keep their
resolved effect via the fn-ref edge — only OPAQUE args disclose, so over-disclosure is low. Matches
candor-java's `SYNC_CALLBACK_INVOKERS` opaque-arg guard (c755acd). A/B on swift-argument-parser:
+2 direct sites (`InputOrigin.forEach`, `ErrorMessageGenerator.unknownOptionMessage`) + 3 honest
transitive reaches; zero fabrication, zero inline-closure flood; report bytes otherwise unchanged.

## [0.23.0] — 2026-07-20

Spec floor → **0.23**. Soundness-increasing, report-shape-neutral:
- **cross-package protocol dispatch** (interfaceUnion, the 0.23 rung): a chained consumer's protocol method
  resolves to the conformer's effect (gated behind `CANDOR_WORKSPACE_CHAIN`). PART 18 conformance.
- **⚠ opaque closure → synchronous invoker** (`arr.forEach(cb)`/`map`/`filter`/… with an opaque closure
  param) discloses `Unknown` — the four-way sync-callback rung (PART 1 `sync_callback_opaque`). Inline
  closure literals keep their analyzed effect (no over-disclosure).
- protocol-union emission guarded against same-tail-type name collision.

## [0.22.0] — 2026-07-18

Spec floor → **0.22** (the `verify` oracle rung, shipped on the java/ts arms). candor-swift declares `0.22`; the
report and verdict schema are unchanged from 0.21, so this engine's output is byte-identical across the bump. No
functional change to the Swift engine.

## [0.19.0] — 2026-07-17

Reason-scoped `Unknown` policies (SPEC §6.2): `deny E Unknown[reflect,dispatch,indirect,native,unresolved,setup]`
narrows the `Unknown` part of a deny to a fixed reason-class vocabulary, with the `dynamic`/`*` aliases and
config `.candor/config` `unknown-alias <name> = <class…>` names. Bare `deny E Unknown` is unchanged
(`Unknown[*]`); an unrecognized reason maps to `unresolved`; the class propagates transitively. An AS-EFF-006
`--gate-json` verdict whose `effects` include `Unknown` carries a **`reasonClass`** array. Report bytes
unchanged. Also: a scan-level **SETUP warning** — a `Package.swift` that declares dependencies but has no
fetched `.build/checkouts` prints a "run `swift build`" remediation (the analog of a missing node_modules).

## [0.18.0] — 2026-07-16

### spec 0.18 — the trust-trio

candor-swift now declares **spec `0.18`** (`specVersion`; engine `candor-swift-0.18.0`). A pinned-tool-surface
rung (no report/verdict change), pinned four-way in the conformance suite:

- **`--strict` advisory-verb CI gate**: `fix-gate`, `gains`, `unverified` are advisory (exit 0); `--strict`
  makes each a CI gate (exit 1 while a finding remains). `gains` rejects a `--policy` (exit 2), naming the
  scan-time `deny <E> gained` gate (`AS-EFF-005`).
- **mostly-Unknown disclosure**: the scan opener (`emitSurface`) + `tour` never say "nothing hidden" over a
  ≥⅓-Unknown graph; `tour --json` carries an additive `unknown: {count, total}`.
- Hardening from a Fable-model code review: the scan opener gained the ⅓-Unknown gate it was missing (only
  `tour` had it); `gains --strict` added.

## [0.16.0] — 2026-07-16

### ⚠ The callgraph-aware baseline guard + Unknown-only advisory ⟨0.16⟩

The AS-EFF-005 regression ratchet (`CANDOR_BASELINE`) now keys existence on the baseline CALLGRAPH
sidecar, not the report. The report OMITS pure functions, so the pre-⟨0.16⟩ guard read a formerly-
PURE function turning effectful as "new" (exempt) and let it escape — the sharpest supply-chain
shape. ⟨0.16⟩ the sidecar lists every analyzed function (pure ones included, SPEC §2.2), so a
pure→effectful transition is now caught: `[AS-EFF-005]`, exit 1.

- **Callgraph-keyed existence.** A function present in the baseline callgraph sidecar but absent from
  its report is a KNOWN-PURE function; gaining a real boundary effect against it is a violation. When
  no sidecar accompanies the baseline the guard degrades to report-only existence (a stderr note,
  exit unchanged) rather than failing; a corrupt sidecar fails closed (exit 2).
- **Unknown-only gain is advisory, not exit 1.** A corpus test found the guard, on real dependency
  bumps, firing only on gained-`Unknown` — resolution noise, not a capability gain. `Unknown` is the
  §4 trust marker (pure policies exclude it), so failing pure→Unknown broke CI on innocuous bumps.
  Now the ratchet (exit 1) fires only on gaining a REAL boundary effect; an Unknown-ONLY gain is
  disclosed as one advisory note, exit unchanged (`--gate-json` stays `ok: true`). A real+Unknown
  gain still fails and reports only the real effect. Pinned by conformance PART 15c.

**⚠ report/verdict-affecting** — an upgrade across 0.16 is baseline-invalidating (regenerate the
saved baseline, callgraph sidecar included, with the new build); and **⚠ the `spec` string changed**
to `0.16` — a consumer pinning `spec == "0.15"` must accept `0.16`.

## [0.15.0] — 2026-07-15

### ⚠ The coverage envelope + privacy-manifest conditionality ⟨0.15⟩ (candor-spec/COVERAGE-DESIGN.md)

The wikipedia-ios false-confidence find (a real-world corpus-testing find, SOUNDNESS-LOG 2026-07-15):
"what the scan couldn't see" — the κ ledger — now travels WITH the report and conditions the
verdicts, instead of evaporating on stderr. Before: `privacy-manifest --verify` answered `ok: true`
with no caveat over 19 invisible modules; after: `conditional: true` + `coverage: { uncovered: 19 }`,
exit code unchanged. Pinned by conformance PART 4s.

- **`coverage` envelope field.** The κ-coverage ledger (the stderr `classifier doesn't cover` line)
  as data: `"coverage": { "uncovered": [ { "name", "calls" }, … ] }` — same modules, same import
  counts, same order; OMITTED entirely when nothing is uncovered, so a fully-covered report keeps
  the exact pre-0.15 document shape (verified byte-identical against the prior release binary
  before the version bump; the shipped envelope differs only in its `version`/`spec` strings).
- **`privacy-manifest --verify` is coverage-conditional.** When the report's ledger is non-empty (or
  any fn carries `invisible`), the JSON verdict gains `conditional: true` +
  `coverage: { uncovered: N, modules: [...] }`, and the human output appends the
  `⚠ verdict is conditional on N uncovered modules…` line. Exit code UNCHANGED (disclosure, not a
  gate); both keys absent on a fully-covered report.
- **`--gate-json` advisory coverage note.** The structured verdict carries the same small
  `coverage` block when the ledger is non-empty — VERDICT-PRESERVING (ok/violations/exit computed
  exactly as before; the ⟨0.9⟩ provable-purity auto-disclosure precedent).
- **`gains --json` re-discloses coverage.** The CURRENT report's envelope `coverage` block rides the
  answer verbatim when present, plus `coverageDelta: { nowUncovered, noLongerUncovered }` when the
  baseline's uncovered NAME SET differs (names only). Human TSV unchanged (pinned surface).
- **Per-fn `invisible`, module-qualified precision.** A member call whose confidently-resolved
  receiver root IS a blind imported module (`SomeSDK.doThing()`) now attributes `invisible` with
  exactly that module — precise, not file-granular, so the sweep-[33]/[36] no-flooding guard for
  member calls on stdlib/κ-pure receivers is untouched. (Report bytes change only for that shape —
  an added disclosure, the sound direction.)

### Host-resolution recall — constant strings + literal heads

Two recall improvements to the §1 host-refinement path (`Llm`/`Db`/`Net` uniformly), matching
candor-java; both conservative — any ambiguity stays bare `Net`, no fabrication:

- **Constant-string resolution** (conformance **PART 4q**). A host built from a string constant —
  `let apiBase = "https://api.openai.com"; URL(string: "\(apiBase)/chat")` (interpolation, bare
  ref, or const-left concat) — now resolves through the host-refinement path exactly like an inline
  literal. A module/global/static or local `let NAME = "literal"` is indexed; a var, runtime value,
  or non-const first segment stays bare `Net`, and ambiguous same-name consts resolve to nil.
- **Literal-head extraction** (conformance **PART 4r**). An interpolation/concat whose FIRST literal
  segment itself completes `scheme://authority/` — `"https://api.openai.com/v1/\(path)"` — now
  extracts the host and fires the refinement (was bare `Net`). A split authority, interpolated
  port, or unterminated authority stays bare `Net`; a CDN-style head stays `Net` (no fabrication).

### spec 0.15 — the coverage-envelope rung (§2)

candor-swift now declares **spec `0.15`** (`specVersion` in `main.swift`; the envelope + `--gate-json`
verdict carry it). 0.15 is another tier-2 (pinned-tool-surface) rung, additive over 0.14: it admits
the envelope `coverage` ledger and the coverage-conditional verdict surfaces into the pinned contract.
**⚠ report bytes change** — every envelope's `version`/`spec` strings, plus wherever a scan has
uncovered modules (the report gains the `coverage` field) or a newly-refined host shape (gains
`hosts`/`Llm`/`Db`) — so an upgrade across 0.15 is baseline-invalidating; and **⚠ the `spec` string
changed** — a consumer pinning `spec == "0.14"` must accept `0.15`.

## [0.14.1] — 2026-07-14

Patch — a soundness fix, still spec `0.14` (a false-pure hole closed; report bytes change for the fixed shapes).

- **Tuple-destructured global no longer dropped.** `let (a, b) = effectfulInit()` at file scope binds
  names (so it is not a `<main>` statement), but the identifier-pattern-only unit guard SILENTLY DROPPED
  its initializer effect — a `let (a, b) = readConfig()` global read pure (the cardinal sin, the top-level
  sibling). Each bound name now carries the shared initializer's effect (a sound first-touch
  over-approximation); the same fix covers a `static let (p, q) = …` type member. Found probing adjacent
  cases after the 0.14 top-level rung.

## [0.14.0] — 2026-07-14

### ⚠ FIXED — the top-level `<main>` initializer unit (a false-"pure" empty report — the cardinal sin)

A `main.swift` / script file whose **bare top-level executable statements** performed an effect was
SILENTLY DROPPED: those statements belong to no function, so the collector minted no unit for them and
the report came back a false-"pure" empty — the cardinal sin. A `deny Llm` / `deny Net` gate PASSED
such a file even though its top level opened a socket or called a model provider. The top level is now
synthesized as **one `<main>` unit per file**, carrying `unitKind: "initializer"`, with the file's
top-level effects and its transitive call edges — so the effect is disclosed and the gate now catches
it. The unit is minted **only when the top level carries or reaches an effect** — a pure top level mints
no unit (report bytes unchanged for pure files). Global-var initializers, computed properties, and
stored-property inits were already sound and are **unchanged**.

Conformance **PART 4p** pins the top-level-initializer unit four-way (java `<clinit>` / ts `<module>` /
swift `<main>`; rust N/A — no free top-level executable statements). **⚠ report bytes change** on any
file with an effectful top level (a previously empty/"pure" report gains the `<main>` unit), so an
upgrade across 0.14 is baseline-invalidating.

### spec 0.14 — the top-level-initializer rung (§3.1)

candor-swift now declares **spec `0.14`** (`specVersion` in `main.swift`; the envelope + `--gate-json`
verdict carry it). 0.14 is another tier-2 (pinned-tool-surface) rung, additive over 0.13: it admits the
`<main>` top-level initializer unit (`unitKind: "initializer"`) into the pinned contract. **⚠ report
bytes change** where a file's effectful top level is now surfaced as a `<main>` unit (a report
previously seen as empty/"pure" gains the unit), so an upgrade across 0.14 is baseline-invalidating; and
**⚠ the `spec` string changed** — a consumer pinning `spec == "0.13"` must accept `0.14`.

## [0.13.0] — 2026-07-14

### ✨ NEW `Llm` effect — a model-provider call (boundary effect refining Net)

candor-swift now classifies a call to an LLM/model provider as the **`Llm`** effect — a boundary
effect that refines `Net` (the Db precedent: a specialised network reach kept distinct so a policy can
name it), so an `Llm` call also carries `Net`. Two recognisers: the shared **model-host table**
(`MODEL_HOSTS` + `isModelHost`, verbatim from the family — the OpenAI/Anthropic/Bedrock/Ollama-style
endpoints, with Ollama pinned to the `:11434` loopback and Bedrock matched on the first service label,
not an S3-bucket substring); and a curated **Swift model-SDK TYPE list** (MacPaw/OpenAI,
AnthropicSwiftSDK, Bedrock, **plus Apple on-device FoundationModels** — `SystemLanguageModel` /
`LanguageModelSession`, so local inference counts). The SDK table is keyed by type NAME — the syntactic
engine can't resolve module owners — and a project's own same-named type SHADOWS it, so a local type is
never fabricated as an `Llm`. `Llm` joins the boundary/salience/allow sets, and an `allow Llm` rides
the `Net` host surface.

### ✨ NEW `privacy/1` SPEC EXTENSION — Apple privacy-sensor effects + the manifest verb

The first candor **spec extension** (SPEC.md §Versioning engine-extensions clause; contract in
**SPEC-EXTENSION-privacy.md**) — swift-led and ecosystem-specific. It adds **six Apple privacy-sensor
effects** — `Location` / `Camera` / `Mic` / `Contacts` / `Photos` / `Notify` — classified by the Apple
framework TYPE a call reaches (`CLLocationManager`, `AVAudioRecorder`, `CNContactStore`,
`PHPhotoLibrary`, `UNUserNotificationCenter`, `AVCaptureSession`), with the same declared-type shadow
as the `Llm` SDK types (a local same-named type is not the framework's — no fabrication). AVFoundation
capture reads the visible `.audio`/`.video` media-type (audio→`Mic`, video→`Camera`); an ambiguous
capture OVER-discloses `{Camera, Mic}` — the privacy asymmetry (never UNDER-declare a sensor, the
inverse of the never-fabricate rule) — and `AVAudioEngine` is member-gated to `.inputNode` so a
playback-only engine carries no `Mic`. The six are boundary effects (containment + the sharp
salience-5 set), gate-able by deny/containment but NOT allowlistable (no host literal, like
`Ipc`/`Clipboard`) and not injection-class. The envelope discloses `extensions: ["privacy/1"]` **only
when a privacy effect is active** — a plain report stays byte-unchanged.

- **NEW `privacy-manifest` verb** — `candor-swift privacy-manifest [--report <locator>] [--verify
  <Info.plist>] [--json]`. GENERATES the required Apple usage-description keys from the code's
  transitive sensor reach, or VERIFIES an existing `Info.plist` against it: a reached capability the
  manifest omits is the App-Store-rejection-shaped **under-declaration** (exit 1); a declared-but-unused
  key is an over-declaration (warning, exit 0). The effect→key mapping and JSON shape are in
  SPEC-EXTENSION-privacy.md; plist parse via `PropertyListSerialization` (XML + binary, fail-loud
  exit 2). It reuses the query-verb report-locator + loud-load machinery (one source of truth).

### `gains` loader loudness (follow-through on the 0.12 verb)

Per-entry drops among otherwise-good entries are now DISCLOSED with a count (Rust wording); the loud
loader mirrors the reference net rule per side — no files → exit 2, net-empty with any hard failure →
exit 2 (tightening the previous exit-0 empty answer over a clean-empty + corrupt sibling), a partial
merge tolerated with a "delta is computed over a PARTIAL side" summary.

### spec 0.13 — the Llm + privacy-extension rung (§3.1)

candor-swift now declares **spec `0.13`** (`specVersion` in `main.swift`; the envelope + `--gate-json`
verdict carry it). 0.13 is another tier-2 (pinned-tool-surface) rung, additive over 0.12: it admits the
`Llm` boundary effect and the `privacy/1` extension surface into the pinned contract. The `privacy/1`
extension carries its OWN version (`"privacy/1"` in the envelope `extensions` array — independent of the
spec string). **⚠ report bytes change** where an `Llm` or a privacy sensor is now classified (a call
previously seen as plain `Net`, or unclassified, gains the refined effect), so an upgrade across 0.13 is
baseline-invalidating; and **⚠ the `spec` string changed** — a consumer pinning `spec == "0.12"` must
accept `0.13`.

## [0.12.0] — 2026-07-14

### ✨ NEW `gains` verb — the supply-chain alarm (this engine's first)

`candor-swift gains <current> <baseline> [--json]` lists every `fn\teffect` the surface **gained**
between two reports (current `inferred` minus baseline, per function, sorted) — the alarm a CI job
raises when a dependency update quietly grows a capability. Both positionals are report locators (the
family's two-positional comparative form, like `diff` — no discovery, no policy); the default output is
the byte-stable `fn\teffect` TSV, `--json` the `{baseline_version, byFunction, engine_version, gained}`
machine form. Each `byFunction` entry carries **`origin`**: `existing` (the function was there at the
baseline and now performs the effect — the supply-chain *attack* signal), `new` (a new function grew
the effect — a feature), or `unknown`. Existence is keyed on the **baseline callgraph sidecar**
(reports omit pure functions, so a baseline-pure function is a graph node with no report entry); a
**partial** graph — a matched sidecar that fails to read or parse — degrades the negative claim to
`unknown`, never a mislabel, while a node still in the partial graph stays `existing`. Mirrors the
Rust reference `candor-query gains`; pinned four-way by conformance PART 5b.

### Report acceptance + loudness on the comparative verb

- **Legacy bare-array reports accepted** — the v0.1 form, including the clean-empty `[]` the other
  three engines already answer on (was a four-way divergence: candor-swift alone exited 2).
- **All-junk reports fail loud** — a non-empty `functions` array in which every entry is unusable is
  corruption (exit 2 + a naming stderr line), never an empty `{byFunction:[],gained:[]}` all-clear at
  exit 0; a well-formed empty array stays a valid pure report.
- **Producing-build provenance** — `gains --json` carries the unconditional
  `baseline_version`/`engine_version` fields (`""` = unknown), and when both are known and differ a
  §2.1 stderr ⚠ discloses that a "gained capability" may be the engine reclassifying, not the
  dependency changing (the TSV stdout is unchanged — the disclosure is stderr-only).

### spec 0.12 — the gains-origin rung (§3.1)

candor-swift now declares **spec `0.12`** (`specVersion` in `main.swift`; the envelope + `--gate-json`
verdict carry it). 0.12 is another tier-2 (pinned-tool-surface) rung, additive over 0.11 and
invocation-compatible with it: it promotes the §3.1 `gains` **`origin`** field and the provenance
fields into the pinned contract, four-way (conformance **PART 5b**, including the partial-sidecar and
no-baseline cases). No report-schema, classifier, or verdict change — a 0.11 report/verdict is
byte-identical under 0.12. **⚠ the `spec` string changed** — a consumer pinning `spec == "0.11"` must
accept `0.12`.

## [0.11.0] — 2026-07-13

### spec 0.11 — the surprising-reach surface rung (§3.1)

candor-swift now declares **spec `0.11`** (`specVersion` in `main.swift`; the envelope + `--gate-json`
verdict carry it). 0.11 is another tier-2 (pinned-tool-surface) rung: it promotes the **§3.1
surprising-reach surface** into the pinned contract — the scan-time opener (the single most surprising
transitive reach, a mundane-named function inheriting a boundary effect from hops away, with a
ready-to-run `candor path` command) and the **`tour [N]`** verb (the same deterministic ranking on
demand, top-N default 10, plus a pinned `--json` shape). One shared heuristic across the four engines,
with a **salience floor** (`Clock`/`Log`/`Rand` never surface), **module-segment test exclusion**
(drops `*Tests`/`tests::`, never a production `test_connection`), and the plain "nothing hidden"
fallback over a manufactured surprise. Pinned four-way by conformance **PARTs 4f–4k**. No
report-schema, classifier, or verdict change — a 0.10 report/verdict is byte-identical under 0.11.
**⚠ the `spec` string changed** — a consumer pinning `spec == "0.10"` must accept `0.11`.

### ✨ NEW `path` verb — the provenance chain to the nearest source

`candor-swift path <fn> <effect>` walks the saved callgraph (BFS, sorted frontier) from a function to
the **nearest source of an effect** and prints the human chain — byte-identical to the Rust
reference — plus a `--json` form. This is the command the scan opener suggests; before 0.11 the swift
engine printed the suggestion without having the verb, a dead end for cold readers.

### Corrupt-report loudness parity

A **located report that yields no trustworthy functions fails loudly** (exit 2) — found-but-corrupt is
never an empty all-clear, while a well-formed `functions: []` stays a valid pure report. A
missing/empty callgraph sidecar falls back to the report's inline `calls` (never a false "nothing
hidden"); a present-but-corrupt sidecar gets a stderr disclosure; `tour 0` exits 2 instead of a false
all-clear. Pinned by conformance PARTs 4h and 4k.

### Plural `packages` tour-header label

`reportPackage` honours the SPEC §2 plural `packages` envelope (the JVM shape): the tour header labels
a multi-package report by the list's longest common dotted prefix (one entry verbatim; none shared →
basename fallback), so a cross-engine query over a JVM report names the code, not the filename.
Pinned by the conformance 4g addendum.

### Coverage-ledger marker: `classifier doesn't cover`

The de-jargoned ledger marker ships in this release — the [0.10.0] entry below describes the rename,
but the κ retirement landed after the v0.10.0 tag, so 0.11.0 is the first release carrying it. A
consumer grepping the old `κ doesn't know` marker must update to `classifier doesn't cover`.

## [0.10.0] — 2026-07-12

### spec 0.10 — the canonical query grammar rung (§3.3.1)

candor-swift now declares **spec `0.10`** (`specVersion` in `main.swift`; the envelope + `--gate-json`
verdict carry it). 0.10 ratchets the conformance floor onto the newly-landed **§3.3.1 canonical query
grammar**: report discovery + the canonical `--report`, `--json`, and `--policy` flag forms are the pinned
§3.3.1 contract, and the old positional argument forms are **deprecated-but-still-accepted** (a scan or gate
invoked the old way still works — the deprecation is documentation-level, no behaviour change). Pinned by
conformance **PART 17**. This is a **version bump only** — no report-schema, classifier, or verdict change: a
0.9 report/verdict is byte-identical under 0.10. **⚠ the `spec` string changed** — a consumer pinning
`spec == "0.9"` must accept `0.10`.

### coverage-ledger rename — drop the bare "κ" from user- and agent-facing surfaces

The coverage-ledger stderr line no longer opens with the Greek letter **κ** — the first thing a cold
user saw with no explanation. The line now reads `candor-swift: candor's classifier doesn't cover N
module(s) this code imports — their effects are INVISIBLE to the scan (absent from the report, NOT a
claim they're pure): …`, and the shared **machine marker every engine keys off is now `classifier
doesn't cover`** (was `κ doesn't know`). README, AGENTS.md (+ the generated `AgentsDoc.swift`), and the
internal ledger comment follow suit. κ survives only as internal maintainer vocabulary — code
identifiers (`KAPPA_MODULES`, the κ table) and this changelog's history. No report bytes or gate
verdicts change — this is a text/marker rename only.

## [0.9.0] — 2026-07-11

### spec 0.9 — the remedial-loop rung

candor-swift now declares **spec `0.9`** (`specVersion` in `main.swift`; the envelope + `--gate-json`
verdict carry it). 0.9 is a **tier-2 (pinned-tool-surface) rung** (candor-spec §"Conformance tiers"): no
report-schema or verdict change — a 0.8 report/verdict is byte-identical under 0.9 — but the remedial loop
(`fix`/`fix-gate`, `unverified`, and the gate auto-disclosure below) is now the pinned §3.1/§3.3 contract.
**⚠ the `spec` string changed** — a consumer pinning `spec == "0.8"` must accept `0.9`.

### ✨ Gate scans auto-disclose the provable-purity gap (no need to know to run `unverified`)

A policy scan now emits the `unverified` disclosure automatically as a stderr note: after the gate verdict,
any function in a `pure`/`deny <E>` scope that PASSES but is `Unknown` (an unresolvable call — the classic
fn/closure-injected "port") is named, with the `deny <E> Unknown <scope>` upgrade that makes the layer PROVABLY
clean. Closes the discovery gap — an author learns their "pure" layer isn't *provably* pure without knowing the
`unverified` command exists. **Advisory only**: a note, never a violation, so the exit code, gate verdict, and
`--gate-json` are untouched. Emitted from `main.swift` after `evaluateGate`. Mirrors candor-scan/java/ts
(four-engine parity). Existing tests unchanged (128 + smoke 94 pass). The gate note and `unverified` share ONE
predicate (`CandorCore.unverifiedHoleRule` + `ruleUpgrade`) — a single definition of a hole, so the two
disclosure paths cannot drift (PART 12d pins it).

## [0.8.15] — 2026-07-11

### ✨ `unverified` — the provable-purity disclosure ported here (four-engine parity)

Ports candor-query's `unverified` (candor-query 0.8.10): a `pure`/`deny <E>` layer PASSES a function that has
no such effect — but if that function is `Unknown` (an unresolvable call, e.g. a fn/closure-injected port), the
pass is UNVERIFIED. Discloses each such function in a governed layer + the `deny <E> Unknown <scope>` upgrade
that makes the layer PROVABLY clean. `--strict` → exit 1. JSON `{ok, unverified[]}`. Byte-for-byte the same
disclosure as the other engines, pinned four-way by conformance PART 12c. Read-only; gate verdict untouched.

## [0.8.14] — 2026-07-11

### `fix`: the sandwiched-layer case is now handled (last correctness gap closed)

When an ALLOWED layer is CALLED BY a forbidden one (`D1 → A → D2 → site`, deny on the D layer), hoisting the
effect to the nearest allowed frontier `A` would leave `D1` still inheriting it. `cleanHoist` is now `false`
in that case (a forbidden fn calls into the frontier), with a message that names the sandwich and offers the
port/relax options — instead of a misleading "hoist to A". Detected in the same upward climb that gathers
`hoistHigher`; identical across all four engines, pinned four-way by conformance PART 12b's sandwiched
sub-check. Read-only; additive.

## [0.8.13] — 2026-07-11

### `fix`: fail loud on a corrupt report (from a high-effort /code-review)

The `fix`/`fix-gate` loader set `foundReport = true` BEFORE parsing, so a present-but-unparseable report
(truncated / mid-write / missing `functions`) was treated as "found" and `fix-gate` emitted a silently-clean
`{ok:true, remedies:[]}` over a report that exists but couldn't be read. The flag is now set only after a
successful parse (and the corruption is disclosed on stderr), so a lone corrupt report fails loud (exit 2) —
the fail-loud contract the file comment promises. Also aligns start resolution with the family (prefer an
effect-performing match), already the case here — a regression test pins it.

## [0.8.12] — 2026-07-11

### `fix`/`fix-gate`: the higher-hoist trade-off (FIX-SPEC's last refinement)

Each remedy gains `hoistHigher` beside `hoistTo`: the allowed-layer transitive callers of the minimal
frontier that also route the effect — every place you could originate it *further up* (hoisting higher keeps
the frontier pure too, at the cost of threading through more signatures). `hoistTo` (the minimal fix) is
unchanged. Byte-for-byte identical to candor-query/java/ts, pinned four-way by conformance PART 12b. Read-
only, additive JSON field; not report- or verdict-affecting.

## [0.8.11] — 2026-07-11

### ✨ `fix` / `fix-gate` — the boundary fix reaches the fourth engine (FIX-SPEC P3)

candor-swift gains its first read-only query subcommands: `fix <report-prefix> <fn> <Effect> <policy>` and
`fix-gate <report-prefix> <policy>` (JSON), the remedial inverse of the policy gate (integrations/FIX-SPEC.md).
When a function performs an effect its architecture layer forbids, candor computes the *architectural remedy*
— the direct call **site** to hoist, the forbidden-layer functions that become pure and thread the value (the
**deniedSpan**), and the nearest allowed-layer caller (**hoistTo**) — plus the policy-relax alternative. The
cut is **site-anchored** (walks up from the site through the denied layer), so the pure span is root-
independent; `fix-gate` collapses the inheritors of one crossing to a single plan. Byte-for-byte the same
remedy as candor-query / candor-java / candor-ts, now pinned four-way by candor-spec conformance **PART 12b**.

The pure algorithm is `CandorCore/Fix.swift` (reusing the existing `scopeMatches` + deny/`pure` predicate); a
small on-disk report + callgraph loader in `Sources/candor-swift/FixCLI.swift` reads a report a scan already
wrote (candor-swift stays scan-first — read-only, no report/verdict change). A policy is required (the fix is
defined relative to the boundary it crosses); an unreadable policy or a missing report fails loud (exit 2).
Five `FixTests` pin the collapse, the single-function cut, the clean case, and the no-op branches. Not
report- or verdict-affecting.

## [0.8.10] — 2026-07-11

### ⚠ Conditional conformance on a stdlib collection now dispatches (soundness R28 — report-affecting)

`extension Array: Saveable where Element: Saveable { func persist() { forEach { $0.persist() } } }` reached
via `xs.persist()` (xs: [Item]) read silent-pure — two coupled gaps, both fixed:
- the **array-receiver edge**: `xs.persist()` now resolves to the local `Array.persist` extension unit (a
  soft `resolveQual` edge, so a std array method like `xs.forEach` drops silently — no spurious Unknown);
- the **self-element dispatch**: a bare `forEach { $0.persist() }` over `self` inside the extension now types
  `$0` as the extension's element bound (`where Element: Saveable`), so it dispatches to the conformers.

A pure conditional conformance stays pure (no fabrication); a std array method with a local Array extension
present charges precisely (no Unknown). Gated by
`DriverResolutionProcessTests.testConditionalConformanceOnArrayCollectionDispatches`. **This closes the last
FIXABLE silent-under-report residual — only the fundamental syntactic-limit residuals (R2–R8) remain open.**

## [0.8.9] — 2026-07-10

### ⚠ Property-wrapper `$`-projection and keypath reads charge their effects (soundness round — report-affecting)

Two more accessor access-paths where the effectful accessor unit existed but the ACCESS SITE didn't edge to
it, so the effect read silent-pure (register R24, R25):

- **`m.$name`** — a property wrapper's `projectedValue` (the `$`-projection) is now edged, mirroring the
  existing `wrappedValue` edging (an effectful projection was dropped while `wrappedValue` was charged).
- **`h[keyPath: \.data]`** — applying a keypath via subscript READS the property; the implicit-root keypath
  resolver only handled the element-iterator form (`xs.map(\.p)`), so a `[keyPath:]` subscript application —
  whose root is the receiver's OWN type — was missed. Now resolved to the member's accessor unit.

Both are the same class as R22/R23 (the accessor unit carried the effect; only the access edge was missing).
The element-map keypath keeps working (no regression); a pure member read via `$`/keypath stays pure (no
fabrication); `@dynamicMemberLookup` still discloses `Unknown` (sound — a member it can't pin to a name).
swift-specific accessor surface. Gated by
`DriverResolutionProcessTests.testProjectedValueAndKeyPathAccessorEffectsCharge`.

Also, **generic-constrained dispatch** (register R26, R27): the inline `<T: P>` bound already dispatched
`x.method()` to `P`'s conformers, but two forms were missed and read silent-pure — a **`where T: P`** clause
(now collected alongside the inline clause), and a **type-level bound** `struct Box<T: P> { let x: T }`
reaching `x.method()` (the field typed `T` now resolves to its bound `P`, so the existing protocol-typed-field
dispatch fires). An unconstrained generic, and a bounded generic with no dispatched call, stay pure (no
fabrication). Gated by `DriverResolutionProcessTests.testGenericConstrainedDispatchWhereClauseAndTypeLevelBounds`.

And **`@resultBuilder`** (register R29): a func annotated `@SomeBuilder` has its body compiler-transformed
into `SomeBuilder.buildBlock(...)` etc, so an effectful builder RUNS when the func is called — but that
transform is implicit (no call site), so it read silent-pure. The annotated func now edges to the builder
type's `build*` units. A pure builder adds nothing (no fabrication). Gated by
`DriverResolutionProcessTests.testResultBuilderTransformChargesBuilderEffects`. (Known low residual R28:
conditional conformance on a stdlib type — `extension Array: P where Element: P` reached via `xs.method()`
— stays silent for now; a compound resolution, tracked in SOUNDNESS.md.)

## [0.8.8] — 2026-07-10

### ⚠ Setter `newValue` is now typed — effects through it charge (soundness round — report-affecting)

An effect reached **through a setter's implicit value param** — `set { newValue.write(toFile: …) }` on a
computed property or subscript, or a `willSet` observer — read SILENT-PURE, because `newValue` was never
given a type, so a member call on it didn't resolve to the effectful method. Hit computed-property setters,
subscript setters, `willSet`, and renamed setter params (`set(v)`). Fixed by seeding the accessor unit's
`newValue` (or the named param) with the property/subscript element type (the same `params` typing regular
parameters get). Effects where `newValue` is merely an ARG to an already-resolved call
(`set { UserDefaults.standard.set(newValue, …) }`, `set { save(newValue) }`) already worked — this is the
narrower *receiver* case. A pure setter still stays pure (no fabrication). Found by an adversarial
operator/setter probe. The `==`/`+`/subscript-getter operator paths were probed and were already sound;
candor-ts/kotlin/rust use explicit typed setter params (no implicit `newValue`), so this is swift-specific.
Gated by `DriverResolutionProcessTests.testSetterNewValueIsTypedSoEffectsThroughItResolve`. Register: R23
(CLOSED).

## [0.8.7] — 2026-07-10

### ⚠ Inherited property accessors now charge their effects (soundness round — report-affecting)

An effectful **computed property**, **`didSet`/`willSet` observer**, or **subscript** whose body lives on a
**superclass** read SILENT-PURE when accessed through a subclass: `d.payload` (where `payload`'s getter is on
`Base`), `s.name = x` (an inherited observer), `l.payload` (two-level). Property-edge resolution matched only
the accessed type's own `Type.member` accessor unit and — unlike the method-call path, which already climbs
the type hierarchy — never consulted the supertypes. So a method inherited from a base was charged, but a
property accessor inherited from the same base was dropped (the cardinal sin: a silent under-report). The
fix mirrors the method climb for property edges (`supertypesOf`, transitive → two-level works); an override
on the subclass still wins (its own unit resolves first, so nothing is fabricated), and a pure inherited
property stays pure. Found by an adversarial soundness probe, not corpus/CI; gated by a twin regression
(`DriverResolutionProcessTests.testInheritedPropertyAccessorEffectsClimbTheHierarchy`). candor-ts/java were
checked and are sound (they climb) — swift-specific, not a shared blind spot. Register: R22 (CLOSED).

## [0.8.6] — 2026-07-10

- ⚠ **The AS-EFF-005 baseline guard** (SPEC §7 item 5): `CANDOR_BASELINE` / the config `baseline`
  key now gate — an existing fn gaining an effect vs a same-build baseline is a violation (exit 1);
  a stale/provenance-less/unparseable or configured-but-EMPTY baseline is invalid gate input
  (exit 2, no evaluation); an absent file is a note (guard inactive). Previously disclosed-inert.
- **`parsepolicy`** subcommand: the §6.2 grammar witness, java-parity verified (building it fixed
  a set-dedup parser gap — duplicate deny effects/allow values now dedupe like every other engine).
  The cross-engine grammar differential (conformance PART 4) is hard four-way with this.
- Docs: family framing (reference engine = candor-java), the payload-host and pure-vs-Unknown
  rules in standing docs, release-tag upgrade guidance, identity drift gates, the cardinal-sin
  comment ruling.

## [0.8.5] — 2026-07-09

### ⚠ Net hosts are captured at ESTABLISHING forms only (report-affecting)

A string arg at a USE verb on an already-established channel (`Channel.writeAndFlush("x")`) is a
PAYLOAD, not a destination — capturing it minted a bogus host that could trip `allow Net` on data.
Hosts are now recorded only at establishing forms (connect/ctor), matching candor-java and
candor-ts; the establishing ctor's `host:port` capture is unchanged (conformance [4e]).

### ⚠ `pure` no longer counts `Unknown` as a violation (family ruling — verdict-affecting)

An Unknown-only function no longer trips a `pure` rule: `Unknown` is the §4 trust marker, not an
effect — AS-EFF-003 owns the uncertainty residual, and `deny Unknown <scope>` is the explicit
strictness knob (it keeps firing, effects `["Unknown"]`). Aligns this engine's verdict with the
reference engine (candor-java) and the rust/ts engines; pinned four-way by conformance PART 16.

### Added — consumer-side report chaining (SPEC §2)

`CANDOR_DEPS=<report paths>` (or a checked-in `.candor/config` `deps` line) joins an unresolved
call into a covered package to that dep function's recorded effects AND literal surfaces. Trust
rules at the join: a stale/versionless producer downgrades to `Unknown`; an all-pure dep's empty
report is a purity claim; a bad token or unparseable report fails closed (exit 2).

### Internal — main.swift split + pure §6.2 helpers extracted (no behavior change)

The ~2,900-line main.swift is now Config/DeclCollector/CallCollector/Driver/ReportModel/Gate +
CandorCore/Policy.swift (the pure parser/matchers, now directly unit-tested); plus a test wave
(forbid-loop pins, table-driven κ pins + shadow twins, actor attribution, driver resolution,
CANDOR_DEPS fail-closed arms) and the shared process-test harness.

## [0.8.4] — 2026-07-09

### ⚠ κ covered-module sweep: UserDefaults / Keychain / Bundle resources → Fs (report-affecting)

`UserDefaults` reads/writes, Keychain `SecItem*` CRUD, and `Bundle` resource lookups
(`url/path(forResource:)`) lived inside covered platform modules unmodeled — the covered-module
silent-pure shape. All now classify Fs (family decision: UserDefaults is a file-backed store;
SecItem* is the system secure store, not Db; Bundle resource lookup is an on-disk stat); the pure
surface (`volatileDomainNames`, `bundleIdentifier`) stays pure, with anti-fabrication twins.

### Changed — config discovery is target-anchored only; config-relative paths

The `.candor/config` CWD fallback is deleted (it only ever applied an UNRELATED repo's config);
a relative `policy` value now resolves against the config's home dir, and the governing config is
named on stderr.

### Added — CI + release hardening

Linux lane (swift:6.1 container), pinned-spec + weekly HEAD-tracking conformance, release.yml
tag ⇔ engineVersion guard, the fabrication probe gated in CI; README/AGENTS speak spec 0.8 with
smoke-gated spec strings.

## [0.8.3] — 2026-07-02

### Fixed — startup hang on some toolchains (0.8.2 users should upgrade)

The `.candor/config` ancestor walk (new in 0.8.2) used `URL.deletingLastPathComponent`, whose
behavior at the filesystem root varies across Foundation versions — on toolchains where `/` →
`/..` the walk never terminated and every invocation hung. Now a string-based walk (stable root
semantics) with a hop cap; plus CI hang mitigations (TTY-wrapped `swift test`, job timeout,
superseded-run cancellation).

---

Older: see [GitHub releases](https://github.com/tombaldwin/candor-swift/releases).
