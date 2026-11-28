// N7: an implicit member expression inside an enum case pattern: `case .v(.nLoudStatic)` evaluates the static
// member (and ~=) at match time (field shape: `case .databaseValue(.null)`)
struct NVal: Equatable { var k = 0; static var nLoudStatic: NVal { mark("N7_pattern_static"); return NVal() }
    static var nQuietStatic: NVal { return NVal(k: 1) } }
enum NE { case v(NVal), w }
func nPatSwitch(_ e: NE) -> Bool { switch e { case .v(.nLoudStatic): return true; default: return false } }
func nPatQ(_ e: NE) -> Bool { switch e { case .v(.nQuietStatic): return true; default: return false } }
func nPatExplicit(_ e: NE) -> Bool { switch e { case .v(NVal.nLoudStatic): return true; default: return false } }
func nPatIf(_ e: NE) -> Bool { if case .v(.nLoudStatic) = e { return true }; return false }
