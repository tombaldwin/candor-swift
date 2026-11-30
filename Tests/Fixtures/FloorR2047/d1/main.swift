import Foundation
// R2094 — one unit holding TWO floor sites of the same leaf `dval`: a member of a LITERAL receiver (R2031) and an implicit member
// in a case PATTERN (R2045). They share the reason (`dispatch:<untyped>.dval`) and ask DIFFERENT targets: the pattern can only be
// a STATIC member (here the pure `DQuiet.dval`), the literal's member is the effectful `Bool.dval` below.
// Executed: `dMix(.w)` evaluates `false.dval`, which writes the marker file.
func mark(_ s: String) { try? s.write(toFile: "exec-d1-\(s).txt", atomically: true, encoding: .utf8) }
extension Bool { var dval: Int { mark("dval"); return 1 } }
struct DQuiet: Equatable { var k = 0; static var dval: DQuiet { return DQuiet(k: 1) } }
enum DE { case v(DQuiet), w }
func dMix(_ e: DE) -> Bool {
    let n = false.dval
    if case .v(.dval) = e { return n > 0 }
    return false
}
// pure twin: the same shape, the literal's member and the static member both pure
extension Int { var tval: Int { return 1 } }
struct TQuiet: Equatable { var k = 0; static var tval: TQuiet { return TQuiet(k: 1) } }
enum TE { case v(TQuiet), w }
func tMix(_ e: TE) -> Bool {
    let n = 5.tval
    if case .v(.tval) = e { return n > 0 }
    return false
}
_ = dMix(.w)
