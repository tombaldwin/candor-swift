import Foundation
// module B (does not import A): its own Kit2 WRITES; its own H has an IUO field `k: Kit2!` -- same owner simple name `H`, same field name `k`
public struct Kit2 { public init() {}
    public func m(_ p: String) { FileManager.default.createFile(atPath: p, contents: nil) }
    public func n(_ p: String) { FileManager.default.createFile(atPath: p, contents: nil) } }
public final class H {
    public var k: Kit2! = Kit2()
    public var kb: Kit2! = Kit2()
    public init() {}
    public func goB(_ p: String) { k.m(p) }             // WRITES (same member name as A's Kit.m)
    public func goBSelf(_ p: String) { self.k.m(p) }    // WRITES
    public func goBn(_ p: String) { k.n(p) }            // WRITES (member name A's Kit lacks)
    public func goBc(_ p: String) { kb.m(p) }           // WRITES (control: field name unique to this module)
}
