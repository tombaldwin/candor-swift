import Foundation
#if canImport(Darwin)
import Darwin
#endif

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
    /// The child's resident memory passed the caller's limit and it was terminated (DESIGN §2.3: a per-job timeout AND a
    /// memory limit, then `notCompiled(.moduleFailed)`).
    public var memoryExceeded: Bool = false
}

/// The child's current memory footprint in bytes, or nil where it cannot be read. Darwin: `ri_phys_footprint`
/// (what Activity Monitor and jetsam count); Linux: `VmRSS`.
func childFootprintBytes(_ pid: Int32) -> UInt64? {
    #if canImport(Darwin)
    var info = rusage_info_v4()
    let rc = withUnsafeMutablePointer(to: &info) { p in
        p.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
    }
    return rc == 0 ? info.ri_phys_footprint : nil
    #else
    guard let t = try? String(contentsOfFile: "/proc/\(pid)/status", encoding: .utf8),
          let line = t.split(separator: "\n").first(where: { $0.hasPrefix("VmRSS:") }),
          let kb = UInt64(line.split(separator: " ").dropFirst().first ?? "") else { return nil }
    return kb * 1024
    #endif
}

/// The default memory ceiling for one frontend job: 6 GiB, or `CANDOR_TYPER_JOB_MEMORY_MB` set by the OPERATOR.
public func typerJobMemoryLimitBytes() -> UInt64 {
    if let v = Env.operatorValue("CANDOR_TYPER_JOB_MEMORY_MB"), let mb = UInt64(v), mb > 0 { return mb * 1024 * 1024 }
    return 6 * 1024 * 1024 * 1024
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
                         cwd: String, forbiddenRoots: [String] = [], timeout: TimeInterval = 600,
                         memoryLimitBytes: UInt64? = nil) throws -> ToolResult {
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
    Env.applyRestrictedChildEnvironment(p, keys: inheritKeys, adding: extraEnv)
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
    var timedOut = false, memoryExceeded = false, tick = 0
    while p.isRunning {
        if Date() > deadline { p.terminate(); timedOut = true; break }
        tick += 1
        if let lim = memoryLimitBytes, tick % 10 == 0, let fp = childFootprintBytes(p.processIdentifier), fp > lim {
            p.terminate(); memoryExceeded = true; break
        }
        Thread.sleep(forTimeInterval: 0.01)
    }
    p.waitUntilExit()
    try? outH.close(); try? errH.close()
    let out = (try? String(contentsOf: outURL, encoding: .utf8)) ?? ""
    let err = (try? String(contentsOf: errURL, encoding: .utf8)) ?? ""
    return ToolResult(status: p.terminationStatus, stdout: out, stderr: err, timedOut: timedOut, memoryExceeded: memoryExceeded)
}
