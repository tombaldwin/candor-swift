import CandorCore
import Foundation

// EXPERIMENTAL subcommands of the zero-execution typer planner (lane T1a). None of them writes a candor report; the
// scan's output is unchanged by their existence.
//
//   typer-manifest <pkg-dir>...      evaluate each Package.swift as DATA; print the model JSON or the refusal
//   typer-plan <pkg-dir> [--offline] [--cache DIR] [--json]
//                                    plan every module (versions from Package.resolved / checkouts only)
//   typer-index <pkg-dir> --store S [--offline] [--cache DIR] [--jobs N]
//                                    plan, then type-check and index every planned module through the driver

/// The typer's subcommands, matched EXACTLY by main.swift (SOUNDNESS R2093).
let typerSubcommands: Set<String> = ["typer-manifest", "typer-plan", "typer-index", "typer-read", "typer-oracle", "typer-usrmap", "typer-tier0"]

func typerUsage() -> Never {
    FileHandle.standardError.write(Data("""
    usage: candor-swift typer-manifest <package-dir>...
           candor-swift typer-plan <package-dir> [--offline] [--cache DIR]
           candor-swift typer-index <package-dir> --store DIR [--offline] [--cache DIR] [--jobs N]
           candor-swift typer-read <store-dir> [--src-prefix DIR] [--out FILE.jsonl]
           candor-swift typer-oracle <typer-index.json> [--out FILE.json] [--sites FILE.tsv]
           candor-swift typer-usrmap <typer-index.json> --keys IDK.txt --root DIR [--out FILE.json]
           candor-swift typer-tier0 <dir-or-file>... --work DIR [--jobs N]

    """.utf8))
    exit(2)
}

func typerScratch() -> String {
    let d = (NSTemporaryDirectory() as NSString).appendingPathComponent("candor-typer-\(getpid())")
    try? FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    return d
}

func runTyperCLI(_ argv: [String]) -> Never {
    let sub = argv[1]
    var positional: [String] = []
    var opts: [String: String] = [:]
    var flags: Set<String> = []
    var i = 2
    while i < argv.count {
        let a = argv[i]
        if ["--cache", "--store", "--jobs", "--work", "--out", "--src-prefix", "--sites", "--keys", "--root"].contains(a), i + 1 < argv.count {
            opts[a] = argv[i + 1]; i += 2; continue
        }
        if a.hasPrefix("--") { flags.insert(a); i += 1; continue }
        positional.append(a); i += 1
    }
    guard !positional.isEmpty else { typerUsage() }
    if sub == "typer-read" { runTyperReadCLI(store: positional[0], opts: opts) }
    let scratch = typerScratch()
    defer { try? FileManager.default.removeItem(atPath: scratch) }
    let tc: TyperToolchain
    do { tc = try discoverTyperToolchain(scratch: scratch) } catch {
        FileHandle.standardError.write(Data("candor-swift \(sub): \(error)\n".utf8)); exit(2)
    }
    let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    switch sub {
    case "typer-manifest":
        var rc: Int32 = 0
        let cfg = ManifestTargetConfig(os: tc.os, arch: tc.arch, compilerVersion: tc.compilerVersion, canImportModules: tc.canImportModules)
        for dir in positional {
            do {
                let pkg = try evaluatePackageManifest(packageDir: dir, config: cfg)
                if flags.contains("--summary") { print("\(dir)\tIN-SUBSET\t\(pkg.manifestFile)") }
                else { print(String(data: try enc.encode(pkg), encoding: .utf8)!) }
            } catch let r as ManifestRefusal {
                print("\(dir)\tOUTSIDE-SUBSET\t\(r)"); rc = 3
            } catch { print("\(dir)\tERROR\t\(error)"); rc = 2 }
        }
        exit(rc)
    case "typer-oracle":
        runTyperOracleCLI(indexJSON: positional[0], opts: opts, toolchain: tc)
    case "typer-usrmap":
        runTyperUSRMapCLI(indexJSON: positional[0], opts: opts, toolchain: tc)
    case "typer-tier0":
        runTyperTier0CLI(paths: positional, opts: opts, toolchain: tc, scratch: scratch)
    default:
        runTyperPlanCLI(sub: sub, dir: positional[0], opts: opts, flags: flags, toolchain: tc, scratch: scratch)
    }
}

func runTyperPlanCLI(sub: String, dir: String, opts: [String: String], flags: Set<String>, toolchain: TyperToolchain, scratch: String) -> Never {
    let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    let home = Env.operatorValue("HOME") ?? NSTemporaryDirectory()
    let cache = opts["--cache"] ?? (home as NSString).appendingPathComponent(".cache/candor/swift-typer/sources")
    let work = opts["--work"] ?? (scratch as NSString).appendingPathComponent("work")
    var po = TyperPlanOptions(cacheDir: cache, generatedDir: (work as NSString).appendingPathComponent("generated"))
    po.offline = flags.contains("--offline")
    po.includeTests = !flags.contains("--no-tests")
    let root = (dir as NSString).standardizingPath.hasPrefix("/") ? (dir as NSString).standardizingPath
        : ((FileManager.default.currentDirectoryPath as NSString).appendingPathComponent(dir) as NSString).standardizingPath
    let plan = TyperPlanner(root: root, toolchain: toolchain, options: po).plan()
    switch sub {
    case "typer-plan":
        print(String(data: try! enc.encode(plan), encoding: .utf8)!)
        exit(plan.modules.allSatisfy { $0.status == "planned" } && plan.packages.allSatisfy { $0.status == "planned" } ? 0 : 3)
    case "typer-index":
        guard let store = opts["--store"] else { typerUsage() }
        let c = TyperCompiler(plan: plan, toolchain: toolchain, store: store, work: work, jobs: Int(opts["--jobs"] ?? "4") ?? 4)
        let mods = c.compileAll()
        let res = TyperIndexResult(store: store, plan: plan, modules: mods)
        print(String(data: try! enc.encode(res), encoding: .utf8)!)
        exit(mods.allSatisfy { $0.status == "typed" || $0.status == "clang-module-map" } ? 0 : 3)
    default:
        typerUsage()
    }
}
