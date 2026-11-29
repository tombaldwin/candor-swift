import Foundation
public func opt() { _ = try? "opt".write(toFile: "/tmp/candor-typer-seed-opt", atomically: true, encoding: .utf8) }
