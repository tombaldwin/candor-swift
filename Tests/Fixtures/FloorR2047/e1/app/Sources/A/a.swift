import Foundation
// the scan's OWN Kit: pure
public struct Kit { public init() {}; public func m(_ p: String) -> Int { p.count } }
// the scan's OWN Kit2: WRITES
public struct Kit2 { public init() {}; public func m2(_ p: String) { FileManager.default.createFile(atPath: p, contents: nil) } }
// the scan's OWN top-level View: pure (the dependency's is nested: DepKit.Outer.View)
public struct View { public init() {}; public func run(_ p: String) -> Int { p.count } }
