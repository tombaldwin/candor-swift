import Foundation
// module A: its own Kit is PURE; its own H has an IUO field `k: Kit!`
public struct Kit { public init() {}; public func m(_ p: String) -> Int { p.count } }
public final class H {
    public var k: Kit! = Kit()
    public var ka: Kit! = Kit()
    public init() {}
    public func goA(_ p: String) -> Int { k.m(p) }           // PURE
    public func goASelf(_ p: String) -> Int { self.k.m(p) }  // PURE
    public func goAc(_ p: String) -> Int { ka.m(p) }         // PURE (control: field name unique to this module)
}
