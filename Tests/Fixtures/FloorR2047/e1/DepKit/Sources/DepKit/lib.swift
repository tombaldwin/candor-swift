import Foundation
// the dependency's Kit WRITES; the scan declares its own, pure, Kit in a target that B does not import
public final class Kit { public init() {}
    public func m(_ p: String) { FileManager.default.createFile(atPath: p, contents: nil) } }
// reverse direction: the dependency's Kit2 is PURE; the scan's own Kit2 writes
public final class Kit2 { public init() {}
    public func m2(_ p: String) -> Int { p.count } }
public enum Outer { public final class View { public init() {}
    public func run(_ p: String) { FileManager.default.createFile(atPath: p, contents: nil) } } }
