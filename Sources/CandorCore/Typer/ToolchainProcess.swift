import Foundation

// THE ONE PLACE THE TYPER STARTS A PROCESS (ci/self-gate.sh declares this unit, and its source ratchet counts this
// file's single `Process()`). Everything the typer runs is the TOOLCHAIN's — `xcrun`, `swiftc`/`swift-frontend` — or
// `git` under the anonymous, hook-free fetch configuration of TyperFetch. Nothing from the scanned tree is ever an
// executable here: callers pass an absolute path they resolved from the operator's toolchain, never a path from the
// plan, and `runToolchain` refuses a relative argv[0] or one inside the scanned tree.
//
// The child's environment is built, not inherited: the operator's PATH/HOME/TMPDIR/DEVELOPER_DIR/TOOLCHAINS (which
// select the operator's toolchain, an operator input under S-G) plus what the caller adds. The working directory is
// never the scanned tree, so a cwd-sensitive proxy (a toolchain manager reading `.swift-version`) cannot be steered by
// the tree.

public struct ToolResult: Sendable {
    public let status: Int32
    public let stdout: String
    public let stderr: String
    public let timedOut: Bool
}

public enum ToolchainProcessError: Error, CustomStringConvertible {
    case notAbsolute(String)
    case insideScannedTree(String)
    case launchFailed(String, String)
    public var description: String {
        switch self {
        case .notAbsolute(let p): return "refusing to run a non-absolute executable \(p)"
        case .insideScannedTree(let p): return "refusing to run \(p): it resolves inside the scanned tree"
        case .launchFailed(let p, let e): return "could not start \(p): \(e)"
        }
    }
}

public let operatorEnvironmentKeys = ["PATH", "HOME", "TMPDIR", "DEVELOPER_DIR", "TOOLCHAINS", "SDKROOT", "LANG", "USER"]

public func runToolchain(_ argv: [String], extraEnv: [String: String] = [:], inheritKeys: [String] = operatorEnvironmentKeys,
                         cwd: String, forbiddenRoots: [String] = [], timeout: TimeInterval = 600) throws -> ToolResult {
    guard let exe = argv.first, exe.hasPrefix("/") else { throw ToolchainProcessError.notAbsolute(argv.first ?? "") }
    let realExe = (realPath(exe) ?? exe)
    for r in forbiddenRoots {
        let rr = (realPath(r) ?? r)
        if realExe == rr || realExe.hasPrefix(rr + "/") || exe.hasPrefix(r + "/") { throw ToolchainProcessError.insideScannedTree(exe) }
        let cwdReal = (realPath(cwd) ?? cwd)
        if cwdReal == rr || cwdReal.hasPrefix(rr + "/") { throw ToolchainProcessError.insideScannedTree("cwd \(cwd)") }
    }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: exe)
    p.arguments = Array(argv.dropFirst())
    p.currentDirectoryURL = URL(fileURLWithPath: cwd)
    let host = ProcessInfo.processInfo.environment
    var env: [String: String] = [:]
    for k in inheritKeys { if let v = host[k] { env[k] = v } }
    for (k, v) in extraEnv { env[k] = v }
    p.environment = env
    let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("candor-typer-\(UUID().uuidString).out")
    let errURL = FileManager.default.temporaryDirectory.appendingPathComponent("candor-typer-\(UUID().uuidString).err")
    _ = FileManager.default.createFile(atPath: outURL.path, contents: nil)
    _ = FileManager.default.createFile(atPath: errURL.path, contents: nil)
    defer { try? FileManager.default.removeItem(at: outURL); try? FileManager.default.removeItem(at: errURL) }
    guard let outH = try? FileHandle(forWritingTo: outURL), let errH = try? FileHandle(forWritingTo: errURL) else {
        throw ToolchainProcessError.launchFailed(exe, "temporary output files")
    }
    p.standardOutput = outH
    p.standardError = errH
    p.standardInput = FileHandle.nullDevice
    do { try p.run() } catch { throw ToolchainProcessError.launchFailed(exe, "\(error)") }
    let deadline = Date().addingTimeInterval(timeout)
    var timedOut = false
    while p.isRunning {
        if Date() > deadline { p.terminate(); timedOut = true; break }
        Thread.sleep(forTimeInterval: 0.01)
    }
    p.waitUntilExit()
    try? outH.close(); try? errH.close()
    let out = (try? String(contentsOf: outURL, encoding: .utf8)) ?? ""
    let err = (try? String(contentsOf: errURL, encoding: .utf8)) ?? ""
    return ToolResult(status: p.terminationStatus, stdout: out, stderr: err, timedOut: timedOut)
}
