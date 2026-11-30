import Foundation
protocol P { func m() }
extension P { func m() { print("default") } }
struct A: P { init() {} }
#if os(Linux)
extension A { func m() { try? "x".write(toFile: "/tmp/inv1", atomically: true, encoding: .utf8) } }
#endif
public func invShared() { A().m() }
func helper(_ x: Any) { print("any") }
#if os(Linux)
func helper(_ x: Int) { try? "y".write(toFile: "/tmp/inv2", atomically: true, encoding: .utf8) }
#endif
public func invShared2() { helper(1) }
class Base { func k() { print("b") } }
#if os(Linux)
class Sub: Base { override func k() { try? "z".write(toFile: "/tmp/inv3", atomically: true, encoding: .utf8) } }
func make() -> Base { Sub() }
#else
func make() -> Base { Base() }
#endif
public func invShared3() { make().k() }
public func p2invControl() { print("c") }
