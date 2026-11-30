import Foundation

// Dependency versions AS DATA (SPEC §2.3 ⟨0.45⟩ S-A, DRAFT): from the root's `Package.resolved` only — lock-pinned,
// no semver guessing (§2 ⟨0.42⟩ owner ruling). Nothing here resolves a version the lock does not pin, by any route:
// no `git ls-remote`, no newest tag, no `swift package resolve`. A checkout already on disk counts only when its
// revision, read from its git metadata AS FILES (never by running git inside it: a checkout's own `.git/config` can
// name an `core.fsmonitor` or other command git would run), equals the pin; any other revision is
// `dependency-mismatched`.

public struct TyperPin: Codable, Equatable, Sendable {
    public let identity: String
    public let location: String
    public let revision: String
    public let version: String?
    public let branch: String?
}

public enum PinsError: Error, CustomStringConvertible {
    case unreadable(String)
    public var description: String { switch self { case .unreadable(let s): return s } }
}

/// Parse `Package.resolved` versions 1, 2 and 3.
public func readPackageResolved(_ path: String) throws -> [String: TyperPin] {
    guard let data = FileManager.default.contents(atPath: path) else { return [:] }
    guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw PinsError.unreadable("Package.resolved is not JSON")
    }
    let version = j["version"] as? Int ?? 0
    var pinsRaw: [[String: Any]] = []
    if version == 1, let o = j["object"] as? [String: Any], let p = o["pins"] as? [[String: Any]] { pinsRaw = p }
    else if version == 2 || version == 3, let p = j["pins"] as? [[String: Any]] { pinsRaw = p }
    else { throw PinsError.unreadable("Package.resolved version \(version) is not modelled") }
    var out: [String: TyperPin] = [:]
    for p in pinsRaw {
        let state = p["state"] as? [String: Any] ?? [:]
        guard let rev = state["revision"] as? String else { continue }
        let loc = (p["location"] as? String) ?? (p["repositoryURL"] as? String) ?? ""
        if let kind = p["kind"] as? String, kind != "remoteSourceControl" && kind != "localSourceControl" { continue }
        let ident = (p["identity"] as? String) ?? swiftPMIdentity(loc)
        out[ident] = TyperPin(identity: ident, location: loc, revision: rev, version: state["version"] as? String,
                              branch: state["branch"] as? String)
    }
    return out
}

/// The HEAD revision of a git checkout, read from its metadata files. Nil when it cannot be read as data (a packed
/// or unusual layout): the caller then treats the checkout as not matching, which is the safe direction.
public func checkoutRevisionAsData(_ dir: String) -> String? {
    let fm = FileManager.default
    var gitDir = (dir as NSString).appendingPathComponent(".git")
    var isDir: ObjCBool = false
    guard fm.fileExists(atPath: gitDir, isDirectory: &isDir) else { return nil }
    if !isDir.boolValue {
        // A `gitdir: <path>` file (worktree / submodule layout).
        guard let t = try? String(contentsOfFile: gitDir, encoding: .utf8), t.hasPrefix("gitdir:") else { return nil }
        var p = t.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespacesAndNewlines)
        if !p.hasPrefix("/") { p = (dir as NSString).appendingPathComponent(p) }
        gitDir = p
    }
    guard let head = try? String(contentsOfFile: gitDir + "/HEAD", encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
    if isHexSha(head) { return head }
    guard head.hasPrefix("ref: ") else { return nil }
    let ref = String(head.dropFirst(5))
    if ref.contains("..") { return nil }
    var common = gitDir
    if let c = try? String(contentsOfFile: gitDir + "/commondir", encoding: .utf8) {
        let cd = c.trimmingCharacters(in: .whitespacesAndNewlines)
        common = cd.hasPrefix("/") ? cd : (gitDir as NSString).appendingPathComponent(cd)
    }
    for base in [gitDir, common] {
        if let r = try? String(contentsOfFile: base + "/" + ref, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines), isHexSha(r) { return r }
    }
    if let packed = try? String(contentsOfFile: common + "/packed-refs", encoding: .utf8) {
        for line in packed.split(separator: "\n") {
            let parts = line.split(separator: " ")
            if parts.count == 2, parts[1] == ref, isHexSha(String(parts[0])) { return String(parts[0]) }
        }
    }
    return nil
}

func isHexSha(_ s: String) -> Bool { s.count == 40 && s.allSatisfy { $0.isHexDigit } }

/// A name safe to use as ONE path component: `[a-z0-9._-]+`, and not `.` or `..`.
public func isPlainPathComponent(_ s: String) -> Bool {
    !s.isEmpty && s != "." && s != ".." && s.unicodeScalars.allSatisfy {
        ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "." || $0 == "_" || $0 == "-"
    }
}

// MARK: - anonymous, hook-free fetch at the pin (S-G fifth rule)

/// Why a source could not be obtained. Each maps to an S-B cause.
public enum SourceFailure: Error, Equatable, Sendable {
    case unpinned                    // dependency-unpinned
    case mismatched(String)          // dependency-mismatched: a checkout on disk at another revision
    case unfetchable(String)         // dependency-unfetchable
    public var cause: String {
        switch self {
        case .unpinned: return "dependency-unpinned"
        case .mismatched: return "dependency-mismatched"
        case .unfetchable: return "dependency-unfetchable"
        }
    }
    public var detail: String {
        switch self {
        case .unpinned: return "the lock pins no revision for it (remedy: generate the lock, then rescan)"
        case .mismatched(let s), .unfetchable(let s): return s
        }
    }
}

public struct ObtainedSource: Sendable {
    public let dir: String
    public let origin: String        // "checkout" | "pin"
    public let revision: String
}

/// Only `https://` locations are fetched. `ext::` runs a command, `file:`/local paths reach the host, ssh offers the
/// operator's agent and keys; all are refused here before git ever sees the URL.
public func admissibleFetchURL(_ u: String) -> String? {
    let l = u.lowercased()
    guard l.hasPrefix("https://") else {
        if l.hasPrefix("ext::") { return "the location uses git's ext:: transport, which executes a command" }
        return "only anonymous https:// is fetched (location \(u))"
    }
    if u.contains("::") || u.contains(" ") || u.hasPrefix("-") { return "malformed location \(u)" }
    if let at = u.dropFirst("https://".count).split(separator: "/").first, at.contains("@") {
        return "the location embeds credentials"
    }
    return nil
}

/// The fixed, hook-free, credential-free git configuration every fetch runs under. It is passed on the command line
/// and in the environment so that neither the operator's global config (credential helpers, `insteadOf` rewrites to
/// ssh) nor anything in a fetched repository can change it.
public func anonymousGitArgs() -> [String] {
    [
        "-c", "credential.helper=", "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false",
        "-c", "protocol.allow=never", "-c", "protocol.https.allow=always", "-c", "submodule.recurse=false",
        "-c", "filter.lfs.smudge=", "-c", "filter.lfs.process=", "-c", "filter.lfs.required=false",
        "-c", "core.askPass=", "-c", "http.followRedirects=false", "-c", "advice.detachedHead=false",
    ]
}

public func anonymousGitEnv() -> [String: String] {
    [
        "GIT_ALLOW_PROTOCOL": "https", "GIT_TERMINAL_PROMPT": "0", "GIT_LFS_SKIP_SMUDGE": "1",
        "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_ASKPASS": "/usr/bin/false",
        "SSH_ASKPASS": "/usr/bin/false", "GIT_SSH_COMMAND": "/usr/bin/false",
    ]
}

/// Locate or fetch the source for one pinned dependency. `checkoutsDir` is the tree's own `.build/checkouts` (read as
/// data); `cacheDir` is candor's private cache (mode 0700). Never runs anything inside the scanned tree.
public func obtainSource(pin: TyperPin?, location: String, checkoutsDir: String?, cacheDir: String, offline: Bool,
                         gitPath: String = "/usr/bin/git", scratch: String, forbiddenRoots: [String] = []) -> Result<ObtainedSource, SourceFailure> {
    guard let pin else { return .failure(.unpinned) }
    let fm = FileManager.default
    // The lock's `identity` and the location's last component become PATH COMPONENTS below (a checkout name, the cache
    // entry). Both come from the tree: `..` or a `/` would name a sibling of the cache or of `.build/checkouts`.
    guard isPlainPathComponent(pin.identity) else {
        return .failure(.unfetchable("the lock's identity \(pin.identity) is not a plain name ([a-z0-9._-], not . or ..)"))
    }
    // 1. A checkout on disk, matched against the pin by revision.
    if let co = checkoutsDir {
        var base = (pin.location as NSString).lastPathComponent
        if base.hasSuffix(".git") { base.removeLast(4) }
        for name in [base, pin.identity] where isPlainPathComponent(name.lowercased()) {
            let d = (co as NSString).appendingPathComponent(name)
            guard fm.fileExists(atPath: d + "/Package.swift") || fm.fileExists(atPath: d + "/.git") else { continue }
            guard let rev = checkoutRevisionAsData(d) else {
                return .failure(.mismatched("the checkout \(name) has no revision readable as data"))
            }
            if rev.lowercased() != pin.revision.lowercased() {
                return .failure(.mismatched("the checkout \(name) is at \(rev.prefix(12)), the lock pins \(pin.revision.prefix(12))"))
            }
            return .success(ObtainedSource(dir: d, origin: "checkout", revision: rev))
        }
    }
    // 2. candor's own cache, keyed by identity and revision.
    let dest = (cacheDir as NSString).appendingPathComponent("\(pin.identity)@\(pin.revision)")
    if checkoutRevisionAsData(dest)?.lowercased() == pin.revision.lowercased() {
        return .success(ObtainedSource(dir: dest, origin: "pin", revision: pin.revision))
    }
    if offline { return .failure(.unfetchable("offline, and no checkout at the pinned revision")) }
    if let why = admissibleFetchURL(pin.location) { return .failure(.unfetchable(why)) }
    if !isHexSha(pin.revision) { return .failure(.unfetchable("the pin's revision is not a full sha")) }
    try? fm.createDirectory(atPath: cacheDir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let tmp = dest + ".partial-\(UUID().uuidString.prefix(8))"
    let g = anonymousGitArgs(), env = anonymousGitEnv()
    func git(_ args: [String], in cwd: String) -> ToolResult? {
        // `forbiddenRoots` = the scanned tree (Fable T1a A.3): a `--cache` the operator points INSIDE the tree gives git a
        // working directory there, and the same guard every toolchain job runs under then refuses it.
        try? runToolchain([gitPath] + g + args, extraEnv: env, inheritKeys: ["PATH", "HOME", "TMPDIR", "LANG"], cwd: cwd,
                          forbiddenRoots: forbiddenRoots, timeout: 600)
    }
    defer { try? fm.removeItem(atPath: tmp) }
    guard let r1 = git(["init", "--quiet", "--template=", tmp], in: cacheDir), r1.status == 0,
          let r2 = git(["-C", tmp, "fetch", "--quiet", "--depth=1", "--no-tags", "--no-recurse-submodules", pin.location, pin.revision], in: cacheDir), r2.status == 0,
          let r3 = git(["-C", tmp, "-c", "core.autocrlf=false", "checkout", "--quiet", "--detach", "FETCH_HEAD"], in: cacheDir), r3.status == 0 else {
        return .failure(.unfetchable("anonymous https fetch of \(pin.location) at \(pin.revision.prefix(12)) failed"))
    }
    // Verify: the checked-out revision must be exactly the pin.
    guard checkoutRevisionAsData(tmp)?.lowercased() == pin.revision.lowercased() else {
        return .failure(.unfetchable("the fetched revision does not equal the pin"))
    }
    try? fm.removeItem(atPath: dest)
    do { try fm.moveItem(atPath: tmp, toPath: dest) } catch { return .failure(.unfetchable("cache write failed")) }
    _ = scratch
    return .success(ObtainedSource(dir: dest, origin: "pin", revision: pin.revision))
}
