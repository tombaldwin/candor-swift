// N1: a subscript call on a SUBCLASS instance whose class declares its own (different) subscript; the call binds the
// INHERITED base subscript (field shape: a query-builder's `alias[column]` on a generic alias subclass)
struct NComps { var one = 1 }
class NBase { subscript(_ c: String) -> String { mark("N1_base_sub"); return c } }
final class NSub<R>: NBase { subscript<T>(dynamicMember k: KeyPath<R, T>) -> String { "q" } }
func nSubDirect(_ a: NSub<NComps>) -> String { a["x"] }
func nSubMap(_ a: NSub<NComps>, _ cs: [String]) -> [String] { cs.map { a[$0] } }
// non-generic subclass
final class NSub2: NBase { subscript(dynamicMember k: KeyPath<NComps, Int>) -> String { "q" } }
func nSub2Direct(_ a: NSub2) -> String { a["y"] }
// control: subclass with NO subscript of its own
final class NSub3: NBase {}
func nSub3Direct(_ a: NSub3) -> String { a["z"] }
// pure twin: same shape over a quiet base
class NBaseQ { subscript(_ c: String) -> String { return c } }
final class NSubQ<R>: NBaseQ { subscript<T>(dynamicMember k: KeyPath<R, T>) -> String { "q" } }
func nSubQDirect(_ a: NSubQ<NComps>) -> String { a["x"] }

// N2: a type's own stored/computed property shadowed by a protocol-extension default of the same name
protocol NProv { var nProvider: String { get } }
extension NProv { var nProvider: String { return "default" } }
struct NHandler: NProv {
    var nProvider: String { mark("N2_own_prop"); return "own" }
    func nUse() -> String { self.nProvider }
    func nUseBare() -> String { nProvider }
}
struct NHandlerQ: NProv {
    var nProvider: String { return "own" }
    func nUseQ() -> String { self.nProvider }
}
