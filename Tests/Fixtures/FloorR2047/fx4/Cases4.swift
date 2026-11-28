import Foundation
// ---- IUO existential delegate (lead 11)
protocol X4Del { mutating func x4recv(_ b: [UInt8]) }
struct X4Loud: X4Del { mutating func x4recv(_ b: [UInt8]) { mark("X_iuo_conformer") } }
final class X4Parser { var delegate: X4Del! = nil
    func x4body(_ b: [UInt8]) { self.delegate.x4recv(b) } }
final class X4Parser2 { var delegate: X4Del? = nil
    func x4body2(_ b: [UInt8]) { self.delegate?.x4recv(b) } }
final class X4Parser3 { var delegate: X4Del
    init(d: X4Del) { delegate = d }
    func x4body3(_ b: [UInt8]) { self.delegate.x4recv(b) } }
final class X4Parser4 { var delegate: X4Del! = nil
    func x4body4(_ b: [UInt8]) { delegate.x4recv(b) } }
protocol X4DelQ { mutating func x4recvQ(_ b: [UInt8]) }
struct X4Quiet: X4DelQ { mutating func x4recvQ(_ b: [UInt8]) { } }
final class X4ParserQ { var delegate: X4DelQ! = nil
    func x4bodyQ(_ b: [UInt8]) { self.delegate.x4recvQ(b) } }

// ---- nested reason enums sharing a member name (field shape)
enum X4Err {
    enum ReqReason { case a; var x4errDesc: String? { mark("X_req_callee"); return "r" } }
    enum RespReason { case b; var x4errDesc: String? { return "q" } }
    case request(ReqReason), response(RespReason)
}
extension X4Err {
    var x4errDesc: String? {
        switch self {
        case .request(let reason): return reason.x4errDesc
        case .response(let reason): return reason.x4errDesc
        }
    }
}
// single-owner variant
enum X5Err {
    enum ReqReason { case a; var x5desc: String? { mark("X_req5_callee"); return "r" } }
    case request(ReqReason)
}
extension X5Err {
    var x5outer: String? { switch self { case .request(let reason): return reason.x5desc } }
    var x5desc: String? { switch self { case .request(let reason): return reason.x5desc } }
}

// ---- subscript shape (lead 4)
protocol X4Sel {}
struct X4C: X4Sel {}
struct X4Comps { var one = X4C(); static let shared = X4Comps() }
class X4Base { subscript(_ s: some X4Sel) -> String { mark("X_sub_callee"); return "s" } }
final class X4Alias: X4Base {
    subscript<T: X4Sel>(dynamicMember k: KeyPath<X4Comps, T>) -> String { self[X4Comps.shared[keyPath: k]] }
}
final class X4Alias2: X4Base {
    func viaMethod() -> String { self[X4C()] }
}
final class X4Alias3: X4Base {
    func viaKP() -> String { self[X4Comps.shared[keyPath: \.one]] }
}
final class X4Alias4: X4Base {
    subscript<T: X4Sel>(dynamicMember k: KeyPath<X4Comps, T>) -> String { let c = X4Comps.shared[keyPath: k]; return self[c] }
}

// ---- PrimitiveSequence shape (lead 8)
struct X4Sch {}
class X4O<E> { func x4subscribe(_ s: Int) -> Int { fatalError("abstract") } }
protocol X4OT { associatedtype E; func x4as() -> X4O<E> }
extension X4O: X4OT { func x4as() -> X4O<E> { self } }
extension X4OT { func x4sub(on s: X4Sch) -> X4O<E> { mark("X_ps_callee"); return x4as() } }
struct X4PS<E> { let source: X4O<E>
    func x4sub(on s: X4Sch) -> X4PS<E> { X4PS(source: source.x4sub(on: s)) } }
struct X4PS2<E> { let source: X4O<E>
    func x4other(on s: X4Sch) -> X4PS2<E> { X4PS2(source: source.x4sub(on: s)) } }
struct X4PS3<E> { let source: X4O<E>
    func x4third(on s: X4Sch) -> X4O<E> { source.x4sub(on: s) } }
