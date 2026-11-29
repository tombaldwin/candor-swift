import Foundation

// The toolchain and SDK the typer compiles with. They come from the OPERATOR (DEVELOPER_DIR / TOOLCHAINS / xcode-select,
// or `CANDOR_SWIFTC`), never from the tree: a `.swift-version` or `.xcode-version` in the scanned tree is read as data
// and reported as ignored (S-G third rule), and no tool runs with the tree as its working directory.

public struct TyperToolchain: Sendable {
    public let swiftc: String              // absolute path of the real driver binary
    public let toolchainRoot: String       // …/XcodeDefault.xctoolchain (or the Linux toolchain's prefix)
    public let compilerVersionText: String
    public let compilerVersion: [Int]
    public let sdk: String?                // absolute SDK path (Darwin)
    public let sdkName: String?            // e.g. MacOSX27.2.sdk
    public let platformDir: String?        // …/Platforms/MacOSX.platform
    public let os: String                  // PackageDescription platform name of the plan's target: macOS, linux
    public let arch: String
    public let targetTriple: String        // e.g. arm64-apple-macosx (deployment version is per package)
    public let canImportModules: Set<String>

    /// The roots every loadable on a command line must resolve inside (S-G: toolchain or SDK only).
    public var loadableRoots: [String] {
        var r = [toolchainRoot]
        if let platformDir { r.append(platformDir) }
        if let sdk { r.append(sdk) }
        return r.map { realPath($0) ?? $0 }
    }
}

public enum TyperToolchainError: Error, CustomStringConvertible {
    case notFound(String)
    public var description: String { switch self { case .notFound(let s): return "typer-unavailable: \(s)" } }
}

func firstExisting(_ ps: [String]) -> String? { ps.first { FileManager.default.isExecutableFile(atPath: $0) } }

public func discoverTyperToolchain(scratch: String) throws -> TyperToolchain {
    let env = ProcessInfo.processInfo.environment
    var swiftc: String
    #if os(macOS)
    if let o = env["CANDOR_SWIFTC"], o.hasPrefix("/") { swiftc = o } else {
        let r = try runToolchain(["/usr/bin/xcrun", "--find", "swiftc"], cwd: scratch)
        guard r.status == 0 else { throw TyperToolchainError.notFound("xcrun --find swiftc failed: \(r.stderr)") }
        swiftc = r.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    #else
    if let o = env["CANDOR_SWIFTC"], o.hasPrefix("/") { swiftc = o } else {
        let path = (env["PATH"] ?? "/usr/bin").split(separator: ":").map { "\($0)/swiftc" }
        guard let f = firstExisting(path) else { throw TyperToolchainError.notFound("no swiftc on PATH") }
        swiftc = f
    }
    #endif
    // NOT symlink-resolved: in a toolchain `swiftc` is a symlink to `swift-frontend`, which picks its mode from argv[0].
    swiftc = (swiftc as NSString).standardizingPath
    let binDir = (swiftc as NSString).deletingLastPathComponent
    let toolchainRoot = ((binDir as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent
    let vr = try runToolchain([swiftc, "-version"], cwd: scratch)
    let vtext = (vr.stdout + vr.stderr).split(separator: "\n").first.map(String.init) ?? ""
    guard let m = vtext.range(of: #"Swift version ([0-9]+(\.[0-9]+)*)"#, options: .regularExpression) else {
        throw TyperToolchainError.notFound("cannot read the compiler version from `\(vtext)`")
    }
    let verStr = vtext[m].replacingOccurrences(of: "Swift version ", with: "")
    var ver = verStr.split(separator: ".").compactMap { Int($0) }
    while ver.count < 3 { ver.append(0) }

    var sdk: String?, sdkName: String?, platformDir: String?
    var os = "linux", arch = "x86_64", triple = "x86_64-unknown-linux-gnu"
    #if os(macOS)
    let sr = try runToolchain(["/usr/bin/xcrun", "--sdk", "macosx", "--show-sdk-path"], cwd: scratch)
    guard sr.status == 0 else { throw TyperToolchainError.notFound("no macOS SDK: \(sr.stderr)") }
    let s = { let t = sr.stdout.trimmingCharacters(in: .whitespacesAndNewlines); return realPath(t) ?? t }()
    sdk = s; sdkName = (s as NSString).lastPathComponent
    platformDir = (((s as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent
    os = "macOS"
    #endif
    let ti = try runToolchain([swiftc, "-print-target-info"] + (sdk.map { ["-sdk", $0] } ?? []), cwd: scratch)
    if let d = ti.stdout.data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
       let t = j["target"] as? [String: Any] {
        arch = (t["arch"] as? String) ?? arch
        triple = (t["unversionedTriple"] as? String) ?? triple
    }
    return TyperToolchain(swiftc: swiftc, toolchainRoot: toolchainRoot, compilerVersionText: vtext, compilerVersion: ver,
                          sdk: sdk, sdkName: sdkName, platformDir: platformDir, os: os, arch: arch, targetTriple: triple,
                          canImportModules: sdkModuleNames(sdk: sdk, toolchainRoot: toolchainRoot, os: os))
}

/// Module names importable on the plan's TARGET: the SDK's Swift modules and frameworks, plus the toolchain's own
/// resource-dir modules for that platform. Read from the filesystem of the SDK/toolchain (data), never by compiling.
public func sdkModuleNames(sdk: String?, toolchainRoot: String, os: String) -> Set<String> {
    let fm = FileManager.default
    var out: Set<String> = ["Swift"]
    func add(dir: String, suffix: String) {
        for n in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] where n.hasSuffix(suffix) {
            out.insert(String(n.dropLast(suffix.count)))
        }
    }
    if let sdk {
        add(dir: sdk + "/usr/lib/swift", suffix: ".swiftmodule")
        for fw in (try? fm.contentsOfDirectory(atPath: sdk + "/System/Library/Frameworks")) ?? [] where fw.hasSuffix(".framework") {
            let base = sdk + "/System/Library/Frameworks/" + fw
            if fm.fileExists(atPath: base + "/Modules") || fm.fileExists(atPath: base + "/Versions/A/Modules") {
                out.insert(String(fw.dropLast(".framework".count)))
            }
        }
        // Clang modules the SDK's top-level module maps declare (Darwin's C libraries: zlib, sqlite3, …).
        for mm in ["/usr/include/module.modulemap"] {
            if let text = try? String(contentsOfFile: sdk + mm, encoding: .utf8) {
                for line in text.split(separator: "\n") {
                    let t = line.trimmingCharacters(in: .whitespaces)
                    for prefix in ["module ", "explicit module ", "framework module "] where t.hasPrefix(prefix) {
                        if let name = t.dropFirst(prefix.count).split(whereSeparator: { $0 == " " || $0 == "{" || $0 == "[" }).first {
                            out.insert(String(name))
                        }
                    }
                }
            }
        }
    }
    let plat = os == "macOS" ? "macosx" : "linux"
    add(dir: toolchainRoot + "/usr/lib/swift/\(plat)", suffix: ".swiftmodule")
    add(dir: toolchainRoot + "/usr/lib/swift_static/\(plat)", suffix: ".swiftmodule")
    return out
}
