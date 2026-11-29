import Foundation
public func data() -> String? {
    guard let u = Bundle.module.url(forResource: "data", withExtension: "txt") else { return nil }
    return try? String(contentsOf: u, encoding: .utf8)
}
