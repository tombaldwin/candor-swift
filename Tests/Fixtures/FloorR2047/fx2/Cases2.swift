import Foundation
struct V2P { var vtag: String { mark("V_payload"); return "p" }; var sameName: String { mark("V_same_callee"); return "s" } }
struct V2Q { var vtagQ: String { return "p" } }
// S1: same-name member through typed stored property
struct V2Own { var p = V2P(); var sameName: String { p.sameName } }
// S2: same-name through keypath map, generic element (lead 13 shape)
protocol V2Cfg { var cfgDesc: String { get } }
struct V2Rx<Parent>: V2Cfg { var cfgDesc: String { mark("V_rx_callee"); return "r" } }
struct V2Cfgs { var items = [V2Rx<Int>](); var cfgDesc: String { items.sorted { $0.cfgDesc < $1.cfgDesc }.map(\.cfgDesc).joined(separator: "\n") } }
struct V2CfgsQ { var items = [V2Rx<Int>](); var cfgDescOther: String { items.map(\.cfgDesc).joined(separator: "\n") } }
// S3 binder variants
enum V2E { case a(V2P) }
func v2Switch(_ e: V2E) -> String { switch e { case let .a(p): return p.vtag } }
func v2IfCase(_ e: V2E) -> String { if case let .a(p) = e { return p.vtag }; return "" }
func v2GuardCase(_ e: V2E) -> String { guard case let .a(p) = e else { return "" }; return p.vtag }
func v2ForIn(_ a: [V2P]) -> String { var s = ""; for p in a { s += p.vtag }; return s }
func v2Closure(_ a: [V2P]) -> [String] { a.map { $0.vtag } }
func v2LetCtl(_ p: V2P) -> String { let x = p; return x.vtag }
func v2Param(_ p: V2P) -> String { p.vtag }
func v2Opt(_ p: V2P?) -> String { if let q = p { return q.vtag }; return "" }
func v2Tuple(_ t: (V2P, Int)) -> String { t.0.vtag }
func v2TupleBind(_ t: (V2P, Int)) -> String { let (a, _) = t; return a.vtag }
func v2TwinSwitch(_ e: V2EQ) -> String { switch e { case let .a(p): return p.vtagQ } }
enum V2EQ { case a(V2Q) }
// S5 literal receivers
extension Int { var vLit: Int { mark("V_lit"); return self } }
func v2Lit1() -> Int { (1).vLit }
func v2Lit2(_ b: Bool) -> Int { (b ? 1 : 0).vLit }
func v2Lit3() -> Int { let n = 1; return n.vLit }
func v2Lit4() -> Int { 1.vLit }
extension String { var vLitS: Int { mark("V_lit_s"); return 1 } }
func v2Lit5() -> Int { "abc".vLitS }
func v2Lit6(_ b: Bool) -> Int { (b ? "a" : "b").vLitS }
// S7 existential
protocol V2Ex { var exProp: String { get } }
struct V2ExL: V2Ex { var exProp: String { mark("V_ex"); return "e" } }
func v2ExMapClosure(_ a: [any V2Ex]) -> [String] { a.map { $0.exProp } }
func v2ExMapKP(_ a: [any V2Ex]) -> [String] { a.map(\.exProp) }
func v2ExDirect(_ a: any V2Ex) -> String { a.exProp }
protocol V2ExQ { var exPropQ: String { get } }
struct V2ExQL: V2ExQ { var exPropQ: String { "e" } }
func v2ExMapKPQ(_ a: [any V2ExQ]) -> [String] { a.map(\.exPropQ) }
// S8 tuple typealias optional binding
final class V2Pr { func vfail(_ e: Error) { mark("V_fail") } }
typealias V2F = (V2Pr, Error?)
func v2Fulfill(_ f: V2F?) { if let f = f, let e = f.1 { f.0.vfail(e) } }
func v2Fulfill2(_ f: V2F?) { if let f = f { f.0.vfail(NSError(domain: "x", code: 1)) } }
func v2Fulfill3(_ f: V2F) { f.0.vfail(NSError(domain: "x", code: 1)) }
// S9 Optional-extension: self-switch bound
final class V2Fut { func vcasc() { mark("V_casc") } }
final class V2Pm { let fut = V2Fut() }
extension Optional where Wrapped == V2Pm {
    mutating func v2Set(_ p: V2Pm?) { switch self { case .none: break; case .some(let ex): ex.fut.vcasc() } }
    mutating func v2Set2(_ p: V2Pm?) { if let ex = self { ex.fut.vcasc() } }
}
