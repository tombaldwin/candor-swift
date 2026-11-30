import Foundation
public struct Loud { public init() {}; public func go() { try? "x".write(toFile: "/tmp/q", atomically: true, encoding: .utf8) } }
func run(_ f: () -> Void) { f() }
func pair(_ a: Int, _ b: Int) -> Int { a + b }
public func fnSibling() { let x: Int = "s"; Loud().go() }
public func closureSibling() { run { let x: Int = "s"; Loud().go() } }
public func nestedClean() { run { let y: Int = "s"; run { Loud().go() } } }
public func argSibling() -> Int { pair(undefinedThing, { Loud().go(); return 1 }()) }
public func ifSibling(_ b: Bool) { if b { let x: Int = "s" }; Loud().go() }
public func control() { Loud().go() }
