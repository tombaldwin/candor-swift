import Foundation
public func speak() {
    #if Loud
    loud()
    #else
    quiet()
    #endif
}
func loud() { _ = try? "loud".write(toFile: "/tmp/candor-typer-seed-loud", atomically: true, encoding: .utf8) }
func quiet() {}
