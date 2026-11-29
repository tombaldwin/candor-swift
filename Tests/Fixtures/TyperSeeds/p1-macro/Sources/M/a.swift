import Foundation
import Observation
public struct Loud { public func go() { try? "x".write(toFile: "/tmp/p1", atomically: true, encoding: .utf8) } }
@Observable public final class Model { public var n = 0; public func bump() { n += 1; Loud().go() } }
public func top() { Model().bump(); for _ in [1] { Loud().go() } }
