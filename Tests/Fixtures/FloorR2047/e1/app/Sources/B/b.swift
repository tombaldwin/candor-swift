import DepKit
// target B does not depend on A, so every `Kit` here is DepKit.Kit (swiftc), every `Kit2` DepKit.Kit2
public final class H {
    public var k: Kit! = Kit()
    public var kq: DepKit.Kit! = DepKit.Kit()
    public var k2: Kit2! = Kit2()
    public var v: Outer.View! = Outer.View()
    public var vq: DepKit.Outer.View! = DepKit.Outer.View()
    public init() {}
    public func e1bare(_ p: String) { k.m(p) }            // WRITES (DepKit.Kit.m)
    public func e1self(_ p: String) { self.k.m(p) }       // WRITES
    public func e1bareQ(_ p: String) { kq.m(p) }          // WRITES
    public func e1selfQ(_ p: String) { self.kq.m(p) }     // WRITES
    public func e1rev(_ p: String) -> Int { k2.m2(p) }    // PURE (DepKit.Kit2.m2); the scan's own Kit2.m2 writes
    public func e1revSelf(_ p: String) -> Int { self.k2.m2(p) }  // PURE
    public func e2bare(_ p: String) { v.run(p) }          // WRITES (DepKit.Outer.View.run)
    public func e2self(_ p: String) { self.v.run(p) }     // WRITES
    public func e2bareQ(_ p: String) { vq.run(p) }        // WRITES
    public func e2selfQ(_ p: String) { self.vq.run(p) }   // WRITES
}
