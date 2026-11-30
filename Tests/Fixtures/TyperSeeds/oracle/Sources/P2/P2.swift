import Foundation
public struct A { public init() {}; public func m() { print("a") } }
public struct B { public init() {}; public func m() { try? "x".write(toFile: "/tmp/p2b", atomically: true, encoding: .utf8) } }
#if os(macOS)
typealias Impl = A
#else
typealias Impl = B
#endif
public func shared() { Impl().m() }
#if os(macOS)
func helper() { print("h") }
#else
func helper() { try? "y".write(toFile: "/tmp/p2h", atomically: true, encoding: .utf8) }
#endif
public func shared2() { helper() }
#if canImport(UIKit)
extension A { public func n() { try? "z".write(toFile: "/tmp/p2n", atomically: true, encoding: .utf8) } }
#else
extension A { public func n() {} }
#endif
public func shared3() { A().n() }
public func p2control() { print("c") }
