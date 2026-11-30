#!/usr/bin/env bash
# candor-swift self-gate (SPEC §7.12): candor-swift analyzes ITSELF and holds its own declared
# boundary. An effect-gate vendor whose own gate is red has no business gating anyone else.
#
# TWO HALVES, because a policy file cannot say "deny Exec everywhere except main.swift":
#   (1) the WHOLE engine under .candor/policy — `deny Net Db`, no file excluded;
#   (2) the Exec/Ipc-performing units are EXACTLY the declared self-invocation list below.
#
# WHY THIS REPLACED THE PREVIOUS ARRANGEMENT. The old half (1) proved the analysis CORE clean by
# COPYING Sources to a temp dir and DELETING main.swift — carving out the Exec/Ipc surface a whole
# FILE at a time. That left 2158 lines in which a new subprocess was caught by nothing: half (2) only
# asked about Net/Db. Declaring the UNITS instead keeps every line inside the gate for anything that
# BINDS a unit; bare top-level statements fold into `<main>` and are covered by the source ratchet
# at the end of this script, not by the unit check.
# candor-ts's ci/self-gate.sh is the same shape, for the same reason.
#
# Half (2) is a CARVE-OUT OF PROVEN-SAFE UNITS, not an allowlist of exempt files: Exec or Ipc
# appearing anywhere else fails, and so does a DECLARED entry that STOPS performing them — a stale
# exemption is a gate that has quietly stopped asserting anything.
#
# EVERY WRITE GOES TO A TEMP DIR — nothing under the working tree is touched (candor-rust's self-gate
# learned this the hard way: it deleted eight tracked report files and got caught in a `git add -A`).
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="${CANDOR_SWIFT_BIN:-$ROOT/.build/debug/candor-swift}"
[ -x "$BIN" ] || { echo "self-gate: no candor-swift binary at $BIN (run \`swift build\` first)"; exit 2; }
WS="$(mktemp -d "${TMPDIR:-/tmp}/candor-swift-self-gate.XXXXXX")"
trap 'rm -rf "$WS"' EXIT

# The subprocess sites, by unit. Both are in main.swift and both are "run this engine again": the
# `--workspace` chain (`runRounds`) spawns candor-swift itself on each dependency and reads the report
# back through a Pipe (Exec + Ipc), and the ⟨0.29⟩ peek (bare top-level code, so `<main>`) does the same
# over the excluded file set. Both name the binary through `candorSelfExecutableURL`, never a bare argv[0].
#
# SOUNDNESS R2065 removed the third: `dumpSwiftPackageJSON` ran `swift package dump-package`, which
# compiles and RUNS the scanned tree's manifest, and was reached through `makeXcodeScopeFS` (so also
# `scopeToXcodeTarget`) and the `--target` platform read. candor executes nothing from the scanned
# tree, so those three declarations went stale and were dropped, and the call-site count fell 3 -> 2.
#
# `<main>` is the top-level entry, which inherits every declared unit's effects transitively — the same
# file, not an extra site. `<main>` IS declared, and the reason is a limit worth stating rather than
# papering over. The engine folds every bare top-level statement in main.swift into that one synthetic
# unit — ~1.8k of its 2159 lines — so declaring it exempts all of them, and NOT declaring it fails on a
# clean tree (`<main>` carries Exec/Ipc even in `direct`, because file-scope declarations fold in too).
# Measured both ways. A unit-level check therefore cannot see a subprocess spawned by unbound top-level
# code, and the earlier claim that this gate "fails on an Exec added anywhere in main.swift" was FALSE:
# the demonstration behind it used a named `func`, which binds its own unit and IS caught.
#
# The SOURCE RATCHET below is what covers that gap. It is cruder than the unit check — it counts call
# sites rather than reasoning about reachability — but it is the only thing here that can see a
# `Process()` inside a bare `if` at file scope.
#
# The ZERO-EXECUTION TYPER (lane T1a, SPEC §2.3 ⟨0.45⟩ DRAFT; experimental `typer-*` subcommands only, never the scan)
# adds ONE spawn site, `runToolchain` in Sources/CandorCore/Typer/ToolchainProcess.swift, and every unit below reaches it.
# What it runs is the OPERATOR's toolchain (`xcrun`, `swiftc`, the driver's `swift-frontend` jobs, each verified so that
# every loadable resolves inside the toolchain or SDK) and `git` for the anonymous https fetch of a dependency at its
# lock pin (hook-free, credential-free, ext::/ssh/file refused before git sees the URL). Nothing from the scanned tree is
# ever an executable, and no tool runs with the tree as its working directory. That fetch is the engine's one route to
# the network: `deny Net` below holds because it is a subprocess, so it is declared here rather than hidden by that.
DECLARED_SPAWN="<main>
runRounds
runToolchain
discoverTyperToolchain
obtainSource
TyperPlanner.loadGraph
TyperPlanner.plan
TyperCompiler.compileAll
TyperCompiler.driverJobs
TyperCompiler.runJobs
runTyperCLI
runTyperPlanCLI
runTyperTier0CLI"

"$BIN" "$ROOT/Sources" --out "$WS/self" --policy "$ROOT/.candor/policy" > "$WS/scan.log" 2>&1
gate_rc=$?
# Trim the per-function Unknown advisory — it buries the verdict in CI. The COUNT stays on the summary
# line, so the advisory is still visible as a number; violations are never filtered.
grep -v '^    `' "$WS/scan.log"
RPT="$(ls "$WS"/self*.Swift.json 2>/dev/null | grep -vE 'callgraph|hierarchy|locs' | head -1)"
[ -n "$RPT" ] && [ -s "$RPT" ] || { echo "self-gate: candor-swift produced no report"; exit 2; }

DECLARED="$DECLARED_SPAWN" python3 - "$RPT" <<'PY'
import json, os, sys
declared = {l.strip() for l in os.environ["DECLARED"].splitlines() if l.strip()}
fns = json.load(open(sys.argv[1])).get("functions", [])
found = {e["fn"] for e in fns if {"Exec", "Ipc"} & set(e.get("inferred", []))}
new, stale = sorted(found - declared), sorted(declared - found)
for f in new:
    print(f"  AS-EFF-006  {f} performs Exec/Ipc — not a declared subprocess site.")
    print( "              candor-swift spawns a process in main.swift only, and says so in .candor/policy.")
    print( "              If this one is legitimate, add it there AND to ci/self-gate.sh's list.")
for f in stale:
    # An overload turns a bare unit name into arity-qualified keys (`runRounds` -> `runRounds()`,
    # `runRounds(Int)`), which surfaces as this entry going stale AND new ones appearing. Saying "drop
    # it" there is exactly backwards, so name the likelier cause when the shape matches.
    kin = sorted(k for k in found if k.startswith(f + "("))
    if kin:
        print(f"  RENAMED     {f} is now arity-qualified as {kin} — the engine did that, not you.")
        print( "              UPDATE the declared name; do NOT drop it, or the exemption silently widens.")
    else:
        print(f"  STALE       {f} is declared Exec/Ipc-exempt but no longer performs either — drop it.")
        print( "              An exemption nothing exercises is a gate that has stopped asserting.")
sys.exit(1 if (new or stale) else 0)
PY
spawn_rc=$?

# ── the SOURCE RATCHET — the half the unit check is blind to ────────────────────────────────────────
# Every subprocess CONSTRUCTION in the engine, by file, comments excluded. The unit check cannot see a
# spawn in bare top-level code (it folds into `<main>`, which is declared), so this counts the call
# sites directly. A new `Process()` anywhere — including inside a top-level `if` — moves a count and
# fails, and so does one REMOVED, because a ratchet that only tightens stops describing the code.
# Deliberately crude: it does not know reachability. It knows how many places can start a process.
# ⟨0.29⟩ 2 → 3: THE PEEK spawns this same binary over the file set the scan excluded (main.swift, above
# the envelope write). Justified, and the justification is the rung's own design constraint — the peek
# must reach an effect through the SAME classifier as the gate, and this engine's scan is top-level code
# rather than a callable function, so the only way to reuse it is to reuse the BINARY. A hand-written
# second pass over Tests/ would need no spawn at all and would be a second opinion, which is exactly what
# rung 2 forbids. This ratchet is the reason that trade got stated instead of assumed.
# R2065: 3 -> 2. `dumpSwiftPackageJSON` (the `swift package dump-package` spawn) is gone.
# T1a: 2 -> 3. `runToolchain` (Sources/CandorCore/Typer/ToolchainProcess.swift) is the typer's single spawn helper.
EXPECTED_SPAWN_SITES="Sources/CandorCore/Typer/ToolchainProcess.swift:1
Sources/candor-swift/main.swift:2"
# Comment TAILS, not just comment lines: `case "Exec": … // path arg (Process() ctor` in Classifier.swift
# is a documentation reference on a code line, and a leading-`//` filter counted it as a spawn site.
actual_sites="$(grep -rn 'Process()' "$ROOT/Sources" 2>/dev/null \
  | sed 's|//.*||' | grep 'Process()' | sed "s|^$ROOT/||" | cut -d: -f1 | sort | uniq -c \
  | awk '{printf "%s:%s\n", $2, $1}' | sort)"
src_rc=0
if [ "$actual_sites" != "$(printf '%s' "$EXPECTED_SPAWN_SITES" | sort)" ]; then
  src_rc=1
  echo "  AS-EFF-006  the subprocess call-site inventory moved."
  echo "              expected: $(printf '%s' "$EXPECTED_SPAWN_SITES" | tr '\n' ' ')"
  echo "              actual:   $(printf '%s' "$actual_sites" | tr '\n' ' ')"
  echo "              A spawn in BARE TOP-LEVEL code folds into <main> and no unit check here can see"
  echo "              it — this inventory is the only thing that can. Justify it, then update the list."
fi

# ── THE TYPER STAYS OFF THE SCAN PATH (Fable's T1a merge review §B; typer lanes T1a/T1b) ────────────────────────────────
# Until T2a decides who launches the typer (with rust's), the scan path must acquire NO call into Sources/CandorCore/Typer/.
# Every top-level name declared there, or in the typer's own CLI files (Sources/candor-swift/Typer*.swift), may be
# referenced only from those files — and from main.swift's one dispatch line (`typerSubcommands` / `runTyperCLI`). Comments
# and string literals are stripped first. Shown able to fail: a `TyperPlanner(` added to Driver.swift trips it.
python3 - "$ROOT" <<'PY'
import glob, os, re, sys
root = sys.argv[1]
def strip(t):
    t = re.sub(r'"""[\s\S]*?"""', '""', t)
    t = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', t)
    return re.sub(r'//[^\n]*', '', t)
typer_files = glob.glob(os.path.join(root, 'Sources/CandorCore/Typer/*.swift')) + glob.glob(os.path.join(root, 'Sources/candor-swift/Typer*.swift'))
decl = re.compile(r'^(?:@\w+\s+)*(?:public |open |internal |fileprivate |private |final )*(?:func|struct|class|enum|let|var|protocol|typealias|actor)\s+([A-Za-z_][A-Za-z0-9_]*)', re.M)
names = set()
for f in typer_files:
    names |= set(decl.findall(strip(open(f).read())))
allowed_main = {'typerSubcommands', 'runTyperCLI'}
bad = []
for f in glob.glob(os.path.join(root, 'Sources/**/*.swift'), recursive=True):
    if f in typer_files:
        continue
    t = strip(open(f).read())
    for n in sorted(names):
        if f.endswith('/candor-swift/main.swift') and n in allowed_main:
            continue
        for m in re.finditer(r'(?<![A-Za-z0-9_.])%s\b' % re.escape(n), t):
            bad.append('%s:%d %s' % (os.path.relpath(f, root), t[:m.start()].count('\n') + 1, n))
for b in bad:
    print('  AS-TYPER-001  %s — the scan path references the typer (Sources/CandorCore/Typer/ or its CLI).' % b)
if bad:
    print('                The typer stays off the scan path until T2a records who launches it.')
print('self-gate: typer isolation — %d typer name(s), %d scan-path reference(s)' % (len(names), len(bad)))
sys.exit(1 if bad or not names else 0)
PY
typer_rc=$?

if [ "$gate_rc" -eq 0 ] && [ "$spawn_rc" -eq 0 ] && [ "$src_rc" -eq 0 ] && [ "$typer_rc" -eq 0 ]; then
  echo "self-gate: OK — candor-swift reaches no Net/Db directly, and spawns a process only where it declares it does"
  exit 0
fi
# Exit 2 is NOT a violation — it is the ⟨0.21⟩ fail-closed "could not evaluate" verdict (unanalyzable sources),
# and this project treats that distinction as load-bearing everywhere else. Reporting it as "the
# boundary is red" sends the reader hunting for a subprocess that does not exist, and collapsing it to
# exit 1 tells CI a violation was ESTABLISHED. Preserved as 2. (Found by review in the java arm first;
# all three self-gates were written with the same collapse.)
# …and ONLY when half (2) is clean. This branch used to fire regardless, so an ESTABLISHED
# AS-EFF-006 violation was announced as "not a violation, the boundary was never judged" and
# the FAILED line below became unreachable — the could-not-evaluate collapse INVERTED, by the
# change that fixed it in the other direction.
if [ "$gate_rc" -eq 2 ] && [ "$spawn_rc" -eq 0 ] && [ "$typer_rc" -eq 0 ]; then
  echo "self-gate: COULD NOT EVALUATE — candor-swift exited 2 over its own sources (the boundary was never"
  echo "  judged, so this is not a clean result and not a violation). Fix the input, then re-run."
  exit 2
fi
[ "$gate_rc" -ne 0 ] && echo "self-gate: FAILED — the declared boundary in .candor/policy is red (exit $gate_rc)"
[ "$spawn_rc" -ne 0 ] && echo "self-gate: FAILED — the Exec/Ipc set does not match the declared subprocess list"
[ "$src_rc" -ne 0 ] && echo "self-gate: FAILED — the subprocess call-site inventory moved"
[ "$typer_rc" -ne 0 ] && echo "self-gate: FAILED — the scan path references the typer"
exit 1
