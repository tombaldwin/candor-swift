import Foundation

func mark(_ name: String) {
    let dir = ProcessInfo.processInfo.environment["MARKDIR"] ?? "/tmp"
    _ = FileManager.default.createFile(atPath: dir + "/" + name, contents: Data())
}
