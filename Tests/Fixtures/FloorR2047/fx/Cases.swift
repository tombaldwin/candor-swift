// ---- L1: literal-typed receiver (lead 1: Bool.databaseValue -> (self ? 1 : 0).databaseValue)
extension Int {
    var litLoud: Int { mark("L1_callee"); return self }
    var litQuiet: Int { return self }
}
extension Bool {
    var litCallerLoud: Int { (self ? 1 : 0).litLoud }
    var litCallerTwin: Int { (self ? 1 : 0).litQuiet }
}

// ---- L2/L13: key path used as a function: a.map(\.prop)
protocol KPExpr { var kpExpr: String { get } }
struct KPLoud: KPExpr { var kpExpr: String { mark("L2_dyn_callee"); return "x" } }
struct KPQuiet: KPExpr { var kpExpr: String { return "x" } }
func kpCallerDyn(_ a: [any KPExpr]) -> [String] { a.map(\.kpExpr) }
struct KPBox { var kpVal: String { mark("L13_conc_callee"); return "v" } }
struct KPBoxQ { var kpValQ: String { return "v" } }
func kpCallerConc(_ a: [KPBox]) -> [String] { a.map(\.kpVal) }
func kpTwinConc(_ a: [KPBoxQ]) -> [String] { a.map(\.kpValQ) }
// the lead-13 shape: a method on a struct that maps and joins
struct KPCfg { var cacheDesc: String { mark("L13b_callee"); return "c" } }
struct KPOwner {
    var cfgs = [KPCfg()]
    var ownerDesc: String { cfgs.sorted { $0.cacheDesc < $1.cacheDesc }.map(\.cacheDesc).joined(separator: "\n") }
}

// ---- L3/L6: member read on a pattern-bound variable (enum associated value)
struct PBPayload {
    var desc: String { mark("L3_desc_callee"); return "p" }
    var description: String { mark("L3_description_callee"); return "p" }
    var expandedSQL: String { mark("L3_expanded_callee"); return "p" }
    var errorDescription: String? { mark("L6_errdesc_callee"); return "p" }
}
enum PBEv { case a(PBPayload), b(PBPayload, Double) }
extension PBEv {
    var evDesc: String { switch self { case let .a(p): return p.desc; case let .b(p, _): return p.desc } }
    var description: String { switch self { case let .a(p): return p.description; case let .b(p, d): return "\(d) \(p.description)" } }
    var evExpanded: String { switch self { case let .a(p): return p.expandedSQL; case let .b(p, _): return p.expandedSQL } }
    var errorDescription: String? { switch self { case .a(let r): return r.errorDescription; case .b(let r, _): return r.errorDescription } }
}
struct PBQuiet { var qdesc: String { return "q" } }
enum PBEvQ { case a(PBQuiet) }
extension PBEvQ { var evQDesc: String { switch self { case let .a(p): return p.qdesc } } }
// if-case / guard-case spellings
extension PBEv { var evIfCase: String { if case let .a(p) = self { return p.desc }; return "" } }

// ---- L4: subscript overloads sharing one key; one forwards to the other
protocol SubSel {}
struct SubComp: SubSel {}
class SubBase {
    subscript(_ s: some SubSel) -> String { mark("L4_callee"); return "s" }
}
final class SubAlias: SubBase {
    subscript<T: SubSel>(dynamicMember k: KeyPath<SubCompSet, T>) -> String { self[SubCompSet.shared[keyPath: k]] }
}
struct SubCompSet { var one = SubComp(); static let shared = SubCompSet() }
class SubQBase { subscript(_ s: some SubSel) -> String { return "s" } }
final class SubQAlias: SubQBase {
    subscript<T: SubSel>(dynamicMember k: KeyPath<SubCompSet, T>) -> String { self[SubCompSet.shared[keyPath: k]] }
}

// ---- L7: super.init into a pure base init (expected NON-finding)
class SIBase { var n: Int; init(n: Int) { self.n = n } }
final class SICold: SIBase { override init(n: Int) { super.init(n: n) } }
final class SIHot: SIBase { override init(n: Int) { super.init(n: n); mark("L7_hot_init") } }

// ---- L8: protocol-extension method with a label, called via a stored `source`
protocol ObsT { associatedtype E; func asObs() -> ObsC<E> }
class ObsC<E>: ObsT {
    func asObs() -> ObsC<E> { self }
    func subscribe(_ s: Int) -> Int { fatalError("abstract") }
}
extension ObsT { func subscribe(on s: Int) -> ObsC<E> { mark("L8_callee"); return asObs() } }
struct PSeq<E> { let source: ObsC<E>
    func subscribe(on s: Int) -> PSeq<E> { PSeq(source: source.subscribe(on: s)) } }
extension PSeq { init(raw: ObsC<E>) { self.source = raw } }
protocol ObsTQ { associatedtype E; func asObsQ() -> ObsCQ<E> }
class ObsCQ<E>: ObsTQ { func asObsQ() -> ObsCQ<E> { self }; func subscribe(_ s: Int) -> Int { fatalError("abstract") } }
extension ObsTQ { func subscribe(on s: Int) -> ObsCQ<E> { return asObsQ() } }
struct PSeqQ<E> { let source: ObsCQ<E>
    func subscribeQ(on s: Int) -> PSeqQ<E> { PSeqQ(source: source.subscribe(on: s)) } }

// ---- L9/L10: tuple-element receiver after optional binding
final class NProm { func fail(_ e: Error) { mark("L9_fail_callee") }; func succeed() { mark("L10_succeed_callee") } }
typealias NFiller = (NProm, Error?)
struct NMgr {
    func fulfill(_ promise: NFiller?) {
        if let promise = promise, let error = promise.1 { promise.0.fail(error) }
        else if let promise = promise { promise.0.succeed() }
    }
}
final class NProm2 { func fail2(_ e: Error) { }; func succeed2() { } }
typealias NFiller2 = (NProm2, Error?)
struct NMgr2 {
    func fulfill2(_ promise: NFiller2?) {
        if let promise = promise, let error = promise.1 { promise.0.fail2(error) }
        else if let promise = promise { promise.0.succeed2() }
    }
}

// ---- L11: generic delegate property, protocol requirement call
protocol DDel { mutating func recv(_ b: [UInt8]) }
struct DLoud: DDel { mutating func recv(_ b: [UInt8]) { mark("L11_conformer") } }
struct DQuiet: DDel { mutating func recv(_ b: [UInt8]) { } }
struct DParser<D: DDel> {
    var delegate: D
    private mutating func didReceiveBodyData(_ b: [UInt8]) { self.delegate.recv(b) }
    mutating func feed(_ b: [UInt8]) { didReceiveBodyData(b) }
}
protocol DDelQ { mutating func recvQ(_ b: [UInt8]) }
struct DQuiet2: DDelQ { mutating func recvQ(_ b: [UInt8]) { } }
struct DParserQ<D: DDelQ> {
    var delegate: D
    private mutating func didReceiveBodyDataQ(_ b: [UInt8]) { self.delegate.recvQ(b) }
}

// ---- L12: Optional extension, switch-bound `existing`, member chain
final class FProm { let fut = FFut() }
final class FFut { func cascade(to p: FProm) { mark("L12_cascade_callee") } }
extension Optional where Wrapped == FProm {
    mutating func setOrCascade(to promise: FProm?) {
        guard let promise = promise else { return }
        switch self {
        case .none: self = .some(promise)
        case .some(let existing): existing.fut.cascade(to: promise)
        }
    }
}
final class FProm2 { let fut = FFut2() }
final class FFut2 { func cascade2(to p: FProm2) { } }
extension Optional where Wrapped == FProm2 {
    mutating func setOrCascade2(to promise: FProm2?) {
        guard let promise = promise else { return }
        switch self {
        case .none: self = .some(promise)
        case .some(let existing): existing.fut.cascade2(to: promise)
        }
    }
}
