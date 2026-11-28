import Foundation
import CandorCore

// SOUNDNESS R1938 (type-identity lanes L0/L1) — the TYPE-IDENTITY PROBE. An env-gated trace of every place the engine records or
// re-resolves a type NAME for a receiver, written to STDERR one tab-separated record per line:
//
//   IDT file  module  package     a file's manifest target (SwiftPM) — or `xcode` records' module list
//   IDD file  swiftModuleOf  declared-paths  local-paths  imports  aliases  generic-params     one per file
//   IDG / IDF / IDL / IDR / IDS    binder records: globals, fields, locals, scoped returns, simple returns
//   IDU file  enclosing-path  spelled  answer  local?    every `canonicalTypeRef` answer at a USE site
//   IDM / IDX / IDMS               L1: the module-identity comparison (ModuleIdentityProbe.swift)
//
// `tools/ident_census.py` and `tools/kappa_shadow.py` read these. OFF BY DEFAULT: with `CANDOR_IDENT_PROBE` unset the guard below
// returns before the record's text is built (the argument is an autoclosure), nothing is written, and no report byte changes —
// the final tier compares reports with the probe ON against reports with it OFF and requires them byte-equal (only stderr differs).
//
// It is a measurement instrument, not a switch: it never feeds a decision, so it is not in `switches` and cannot move a result.
let identProbeOn = Env.trace("CANDOR_IDENT_PROBE")   // a TRACE, not a switch: Env.swift is the one place the environment is read
final class IdentProbeSink: @unchecked Sendable {
    let lock = NSLock(); var seen = Set<String>()
    static let shared = IdentProbeSink()
}
/// SOUNDNESS R2047 — the floor arm RE-ASKS a receiver's type at every member site (`CallCollector.noteFloorSiteR2047`); that
/// re-ask is not a use-site answer the census should count twice, so it runs with this thread's probe muted.
let identProbeMuteKey = "candor.identProbeMute.R2047"
func identProbe(_ line: @autoclosure () -> String) {
    guard identProbeOn, Thread.current.threadDictionary[identProbeMuteKey] == nil else { return }
    let l = line(); let s = IdentProbeSink.shared
    s.lock.lock(); defer { s.lock.unlock() }
    if s.seen.insert(l).inserted { FileHandle.standardError.write((l + "\n").data(using: .utf8)!) }
}

// SOUNDNESS R1938 (lane LS) — the narrow platform-name shadow's own trace, so the pool census of its MOVED sites does not need the
// whole identity probe (whose IDU stream is every `canonicalTypeRef` answer). Records, on stderr, deduplicated like the above:
//   IDLS   file  unit  call|bind:<kind>  name  spelling      a node collected "as if undeclared"
//   IDLSC  unit  name  path  leaf  typed=  unq=             a call that node emitted (the Driver keeps it off the scan type)
//   IDLSR  file  unit  name  reason                          a refusal, where the unit's body spells the name
// Also on whenever `CANDOR_IDENT_PROBE` is.
let lsProbeOnR1938 = Env.trace("CANDOR_TYPE_ID_SHADOW_PROBE") || identProbeOn
func lsProbeR1938(_ line: @autoclosure () -> String) {
    guard lsProbeOnR1938 else { return }
    let l = line(); let s = IdentProbeSink.shared
    s.lock.lock(); defer { s.lock.unlock() }
    if s.seen.insert(l).inserted { FileHandle.standardError.write((l + "\n").data(using: .utf8)!) }
}
