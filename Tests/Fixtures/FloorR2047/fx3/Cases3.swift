import Foundation
struct W3 { var w3: String { mark("W_callee"); return "w" } }
protocol W3P { var w3p: String { get } }
struct W3G<T>: W3P { var w3p: String { mark("W_gen_callee"); return "g" } }
// stored property type from initializer vs annotation
struct A1 { var items = [W3](); var a1: [String] { items.map(\.w3) } }
struct A2 { var items: [W3] = []; var a2: [String] { items.map(\.w3) } }
struct A3 { var items = [W3](); var a3: [String] { items.map { $0.w3 } } }
struct A4 { var items = [W3](); var a4: String { items.first!.w3 } }
struct A5 { var items = [W3G<Int>](); var a5: [String] { items.map(\.w3p) } }
struct A6 { var items: [W3G<Int>] = []; var a6: [String] { items.map(\.w3p) } }
struct A7 { var items: [W3G<Int>] = []; var a7: [String] { items.map { $0.w3p } } }
struct A8 { var items: [W3G<Int>] = []; var a8: String { items[0].w3p } }
struct A9 { var item = W3(); var a9: String { item.w3 } }
func b1(_ a: [W3]) -> [String] { a.map(\.w3) }
func b2(_ a: [W3G<Int>]) -> [String] { a.map(\.w3p) }
func b3(_ g: W3G<Int>) -> String { g.w3p }
// typealias'd tuple vs inline tuple
final class W3Pr { func wf() { mark("W_tuple") } }
typealias W3T = (W3Pr, Int)
func c1(_ t: W3T) { t.0.wf() }
func c2(_ t: (W3Pr, Int)) { t.0.wf() }
func c3(_ t: W3T) { let (p, _) = t; p.wf() }
func c4(_ t: W3T?) { if let t = t { t.0.wf() } }
func c5(_ t: (W3Pr, Int)?) { if let t = t { t.0.wf() } }
// Optional extension
final class W3Pm { func wc() { mark("W_opt") } }
extension Optional where Wrapped == W3Pm {
    func d1() { if let x = self { x.wc() } }
    func d2() { self?.wc() }
    func d3() { switch self { case .some(let x): x.wc(); case .none: break } }
}
func d4(_ o: W3Pm?) { switch o { case .some(let x): x.wc(); case .none: break } }
func d5(_ o: W3Pm?) { o?.wc() }
// enum assoc: payload type spelled / nested enum
enum W3E { case a(W3), b(Int) }
func e1(_ e: W3E) -> String { switch e { case .a(let p): return p.w3; case .b: return "" } }
func e2(_ e: W3E) -> String { switch e { case let .a(p): return p.w3; case .b: return "" } }
func e3(_ e: W3E) -> String { if case .a(let p) = e { return p.w3 }; return "" }
func e4(_ e: W3E) -> String { if case let .a(p) = e { return String(describing: p.w3) }; return "" }
func e5(_ e: W3E) -> String { switch e { case .a(let p): let q = p; return q.w3; case .b: return "" } }
func e6(_ e: W3E) -> String { switch e { case .a(let p): return W3Helper.use(p); case .b: return "" } }
enum W3Helper { static func use(_ p: W3) -> String { p.w3 } }
func e7(_ e: W3E) -> String { switch e { case .a(let p): return p.w3.uppercased(); case .b: return "" } }
func e8(_ e: W3E) -> String { switch e { case .a(let p): return p.w3Loud(); case .b: return "" } }
extension W3 { func w3Loud() -> String { mark("W_method"); return "m" } }
func e9(_ e: W3E) -> String { switch e { case .a(let p): return w3Free(p); case .b: return "" } }
func w3Free(_ p: W3) -> String { mark("W_free"); return "f" }
