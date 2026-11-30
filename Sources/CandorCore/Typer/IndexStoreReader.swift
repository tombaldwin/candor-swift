import CIndexStore
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// THE SWIFT libIndexStore READER (typer lane T1b, DESIGN §1.2). It must equal the Python reader the differential and the
// T2b checker use (candor umbrella `bin/swift_indexstore.py`): same unit selection, same record attribution, same
// de-duplication, same occurrence fields. `tools/typer/reader_equal.py` compares the two on every store it is given.
//
// Unit selection (Fable review 2026-11-28, change 8): EVERY unit is read, and the occurrence set is the UNION over all of
// their records. A record is attributed to the module of the FIRST unit (units in name order) that lists it, exactly as
// the Python reader does. Records are content-addressed, so one file compiled in two configurations has two records and
// neither is dropped.
//
// The library is the operator's toolchain copy, opened with dlopen; nothing of the scanned tree is loaded.

public let indexStoreRoleNames = ["decl", "def", "ref", "read", "write", "call", "dynamic", "addressof", "implicit", "childOf",
                                  "baseOf", "overrideOf", "receivedBy", "calledBy", "extendedBy", "accessorOf", "containedBy",
                                  "ibTypeOf", "specializationOf"]

public func indexStoreRoles(_ bits: UInt64) -> [String] {
    indexStoreRoleNames.enumerated().compactMap { (i, n) in bits >> UInt64(i) & 1 == 1 ? n : nil }
}

public struct IndexRelation: Codable, Equatable, Hashable, Sendable {
    public var roles: [String]
    public var usr: String
    public var name: String
}

public struct IndexOccurrence: Codable, Equatable, Sendable {
    public var file: String
    public var module: String
    public var line: Int
    public var col: Int
    public var usr: String
    public var name: String
    public var kind: Int
    public var sub: Int
    public var roles: [String]
    public var rel: [IndexRelation]
    /// The record this occurrence came from (not in the Python schema; never part of the comparison).
    public var record: String = ""

    enum CodingKeys: String, CodingKey { case file, module, line, col, usr, name, kind, sub, roles, rel }

    public func has(_ role: String) -> Bool { roles.contains(role) }
    public func relations(_ role: String) -> [IndexRelation] { rel.filter { $0.roles.contains(role) } }
}

public struct IndexStoreUnit: Sendable {
    public var name: String
    public var module: String
    public var mainFile: String
    public var outputFile: String
    public var modificationTime: Double
    public var records: [(record: String, file: String)]
}

public struct IndexStoreStats: Codable, Sendable {
    public var units: Int
    public var records: Int
    public var files: Int
    public var multiRecordFiles: Int
    public var occurrences: Int
    public var staleFiles: [String]
}

public enum IndexStoreError: Error, CustomStringConvertible {
    case noLibrary(String)
    case missingSymbol(String)
    case cannotOpen(String)
    public var description: String {
        switch self {
        case .noLibrary(let s): return "libIndexStore not found (\(s))"
        case .missingSymbol(let s): return "libIndexStore lacks \(s)"
        case .cannotOpen(let s): return s
        }
    }
}

/// The library's entry points, bound by name.
final class IndexStoreLib {
    let handle: UnsafeMutableRawPointer
    let storeCreate: candor_fn_store_create
    let storeDispose: candor_fn_store_dispose
    let errorDescription: candor_fn_error_get_description
    let unitCreate: candor_fn_unit_reader_create
    let unitDispose: candor_fn_unit_reader_dispose
    let unitMainFile: candor_fn_unit_reader_get_string
    let unitModuleName: candor_fn_unit_reader_get_string
    let unitOutputFile: candor_fn_unit_reader_get_string
    let unitModTime: candor_fn_unit_reader_get_modification_time
    let unitDepsApply: candor_fn_unit_reader_dependencies_apply_f
    let depKind: candor_fn_unit_dependency_get_kind
    let depFilePath: candor_fn_unit_dependency_get_string
    let depName: candor_fn_unit_dependency_get_string
    let recordCreate: candor_fn_record_reader_create
    let recordDispose: candor_fn_record_reader_dispose
    let recordOccApply: candor_fn_record_reader_occurrences_apply_f
    let occSymbol: candor_fn_occurrence_get_symbol
    let occRoles: candor_fn_occurrence_get_roles
    let occLineCol: candor_fn_occurrence_get_line_col
    let occRelApply: candor_fn_occurrence_relations_apply_f
    let relRoles: candor_fn_symbol_relation_get_roles
    let relSymbol: candor_fn_symbol_relation_get_symbol
    let symUSR: candor_fn_symbol_get_string
    let symName: candor_fn_symbol_get_string
    let symKind: candor_fn_symbol_get_int
    let symSubkind: candor_fn_symbol_get_int

    init(path: String) throws {
        guard let h = dlopen(path, RTLD_NOW | RTLD_LOCAL) else {
            throw IndexStoreError.noLibrary("dlopen \(path): \(String(cString: dlerror()))")
        }
        handle = h
        func sym<T>(_ n: String, _: T.Type) throws -> T {
            guard let p = dlsym(h, n) else { throw IndexStoreError.missingSymbol(n) }
            return unsafeBitCast(p, to: T.self)
        }
        storeCreate = try sym("indexstore_store_create", candor_fn_store_create.self)
        storeDispose = try sym("indexstore_store_dispose", candor_fn_store_dispose.self)
        errorDescription = try sym("indexstore_error_get_description", candor_fn_error_get_description.self)
        unitCreate = try sym("indexstore_unit_reader_create", candor_fn_unit_reader_create.self)
        unitDispose = try sym("indexstore_unit_reader_dispose", candor_fn_unit_reader_dispose.self)
        unitMainFile = try sym("indexstore_unit_reader_get_main_file", candor_fn_unit_reader_get_string.self)
        unitModuleName = try sym("indexstore_unit_reader_get_module_name", candor_fn_unit_reader_get_string.self)
        unitOutputFile = try sym("indexstore_unit_reader_get_output_file", candor_fn_unit_reader_get_string.self)
        unitModTime = try sym("indexstore_unit_reader_get_modification_time", candor_fn_unit_reader_get_modification_time.self)
        unitDepsApply = try sym("indexstore_unit_reader_dependencies_apply_f", candor_fn_unit_reader_dependencies_apply_f.self)
        depKind = try sym("indexstore_unit_dependency_get_kind", candor_fn_unit_dependency_get_kind.self)
        depFilePath = try sym("indexstore_unit_dependency_get_filepath", candor_fn_unit_dependency_get_string.self)
        depName = try sym("indexstore_unit_dependency_get_name", candor_fn_unit_dependency_get_string.self)
        recordCreate = try sym("indexstore_record_reader_create", candor_fn_record_reader_create.self)
        recordDispose = try sym("indexstore_record_reader_dispose", candor_fn_record_reader_dispose.self)
        recordOccApply = try sym("indexstore_record_reader_occurrences_apply_f", candor_fn_record_reader_occurrences_apply_f.self)
        occSymbol = try sym("indexstore_occurrence_get_symbol", candor_fn_occurrence_get_symbol.self)
        occRoles = try sym("indexstore_occurrence_get_roles", candor_fn_occurrence_get_roles.self)
        occLineCol = try sym("indexstore_occurrence_get_line_col", candor_fn_occurrence_get_line_col.self)
        occRelApply = try sym("indexstore_occurrence_relations_apply_f", candor_fn_occurrence_relations_apply_f.self)
        relRoles = try sym("indexstore_symbol_relation_get_roles", candor_fn_symbol_relation_get_roles.self)
        relSymbol = try sym("indexstore_symbol_relation_get_symbol", candor_fn_symbol_relation_get_symbol.self)
        symUSR = try sym("indexstore_symbol_get_usr", candor_fn_symbol_get_string.self)
        symName = try sym("indexstore_symbol_get_name", candor_fn_symbol_get_string.self)
        symKind = try sym("indexstore_symbol_get_kind", candor_fn_symbol_get_int.self)
        symSubkind = try sym("indexstore_symbol_get_subkind", candor_fn_symbol_get_int.self)
    }
}

/// `$SWIFT_INDEXSTORE_LIB` (operator), else next to the operator's `swiftc` (`<toolchain>/usr/lib`), else Xcode's default.
public func findIndexStoreLibrary(toolchainRoot: String?) -> String? {
    var cands: [String] = []
    if let e = Env.operatorValue("SWIFT_INDEXSTORE_LIB"), !e.isEmpty { cands.append(e) }
    if let r = toolchainRoot { cands += ["\(r)/usr/lib/libIndexStore.dylib", "\(r)/usr/lib/libIndexStore.so"] }
    cands.append("/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/libIndexStore.dylib")
    cands.append("/usr/lib/libIndexStore.so")
    return cands.first { FileManager.default.fileExists(atPath: $0) }
}

private func indexStoreString(_ r: candor_indexstore_string_ref_t) -> String {
    guard let d = r.data, r.length > 0 else { return "" }
    let buf = UnsafeRawBufferPointer(start: d, count: r.length)
    return String(decoding: buf, as: UTF8.self)
}

/// A context box for the C appliers (a `@convention(c)` closure cannot capture, generics included).
private final class Sink { let f: (UnsafeMutableRawPointer) -> Void; init(_ f: @escaping (UnsafeMutableRawPointer) -> Void) { self.f = f } }

private let sinkApplier: candor_indexstore_applier_t = { c, item in
    guard let c, let item else { return true }
    Unmanaged<Sink>.fromOpaque(c).takeUnretainedValue().f(item)
    return true
}

private func indexStoreApply<T>(_ call: (UnsafeMutableRawPointer, candor_indexstore_applier_t) -> Bool, _ each: @escaping (UnsafeMutableRawPointer) -> T?) -> [T] {
    var items: [T] = []
    let sink = Sink { if let v = each($0) { items.append(v) } }
    withExtendedLifetime(sink) { _ = call(Unmanaged.passUnretained(sink).toOpaque(), sinkApplier) }
    return items
}

public struct IndexStoreReadResult: Sendable {
    public var occurrences: [IndexOccurrence]
    public var units: [IndexStoreUnit]
    public var stats: IndexStoreStats
}

/// Read every unit and record of `store`. `srcPrefix` keeps only files under that directory (the Python reader's
/// `--src-prefix`).
public func readIndexStore(_ store: String, srcPrefix: String? = nil, library: String) throws -> IndexStoreReadResult {
    let L = try IndexStoreLib(path: library)
    var err: candor_indexstore_error_t? = nil
    guard let st = L.storeCreate(store, &err) else {
        let why = err.flatMap { L.errorDescription($0).map { String(cString: $0) } } ?? "unknown error"
        throw IndexStoreError.cannotOpen("cannot open store \(store): \(why)")
    }
    defer { L.storeDispose(st) }
    let udir = (store as NSString).appendingPathComponent("v5/units")
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: udir, isDirectory: &isDir), isDir.boolValue else {
        throw IndexStoreError.cannotOpen("\(store) has no v5/units — not an index store")
    }
    let pref = srcPrefix.map { realPath($0) ?? $0 }
    func own(_ fp: String) -> Bool {
        guard let pref else { return true }
        return (realPath(fp) ?? fp).hasPrefix(pref + "/")
    }
    // Python's sorted(os.listdir()) orders by code point; Swift's `<` on String is by Unicode scalar for ASCII names.
    let unitNames = ((try? FileManager.default.contentsOfDirectory(atPath: udir)) ?? []).sorted { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) }
    var records: [String: (file: String, module: String)] = [:]
    var fileRecords: [String: Set<String>] = [:]
    var stale = Set<String>()
    var units: [IndexStoreUnit] = []
    for un in unitNames {
        guard let ur = L.unitCreate(st, un, &err) else { continue }
        let mod = indexStoreString(L.unitModuleName(ur))
        var sec: Int64 = 0, nsec: Int64 = 0
        L.unitModTime(ur, &sec, &nsec)
        let utime = Double(sec) + Double(nsec) / 1e9
        let deps: [(Int32, String, String)] = indexStoreApply({ L.unitDepsApply(ur, $0, $1) }) { d in
            let k = L.depKind(d)
            guard k == 2 || k == 3 else { return nil }                 // record, file
            return (k, indexStoreString(L.depName(d)), indexStoreString(L.depFilePath(d)))
        }
        let unit = IndexStoreUnit(name: un, module: mod, mainFile: indexStoreString(L.unitMainFile(ur)), outputFile: indexStoreString(L.unitOutputFile(ur)),
                                  modificationTime: utime, records: deps.filter { $0.0 == 2 }.map { (record: $0.1, file: $0.2) })
        L.unitDispose(ur)
        units.append(unit)
        for (k, rn, fp) in deps {
            guard !fp.isEmpty, own(fp) else { continue }
            if let a = try? FileManager.default.attributesOfItem(atPath: fp), let m = a[.modificationDate] as? Date,
               m.timeIntervalSince1970 > utime + 1e-3 { stale.insert(fp) }
            if k == 2 {
                if records[rn] == nil { records[rn] = (fp, mod) }
                fileRecords[fp, default: []].insert(rn)
            }
        }
    }
    var occ: [IndexOccurrence] = []
    for rn in records.keys.sorted(by: { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) }) {
        let (fp, mod) = records[rn]!
        guard let rr = L.recordCreate(st, rn, &err) else { continue }
        let these: [IndexOccurrence] = indexStoreApply({ L.recordOccApply(rr, $0, $1) }) { o in
            var line: UInt32 = 0, col: UInt32 = 0
            L.occLineCol(o, &line, &col)
            guard let sp = L.occSymbol(o) else { return nil }
            let rel: [IndexRelation] = indexStoreApply({ L.occRelApply(o, $0, $1) }) { r in
                guard let rs = L.relSymbol(r) else { return nil }
                return IndexRelation(roles: indexStoreRoles(L.relRoles(r)), usr: indexStoreString(L.symUSR(rs)), name: indexStoreString(L.symName(rs)))
            }
            return IndexOccurrence(file: fp, module: mod, line: Int(line), col: Int(col), usr: indexStoreString(L.symUSR(sp)), name: indexStoreString(L.symName(sp)),
                                   kind: Int(L.symKind(sp)), sub: Int(L.symSubkind(sp)), roles: indexStoreRoles(L.occRoles(o)), rel: rel,
                                   record: rn)
        }
        L.recordDispose(rr)
        occ += these
    }
    struct Key: Hashable { let file: String; let line: Int; let col: Int; let usr: String; let roles: [String]; let relUSRs: [String] }
    var seen = Set<Key>(), uniq: [IndexOccurrence] = []
    uniq.reserveCapacity(occ.count)
    for o in occ where seen.insert(Key(file: o.file, line: o.line, col: o.col, usr: o.usr, roles: o.roles, relUSRs: o.rel.map { $0.usr })).inserted {
        uniq.append(o)
    }
    let stats = IndexStoreStats(units: units.count, records: records.count, files: fileRecords.count,
                                multiRecordFiles: fileRecords.values.filter { $0.count > 1 }.count, occurrences: uniq.count,
                                staleFiles: stale.sorted())
    return IndexStoreReadResult(occurrences: uniq, units: units, stats: stats)
}

// MARK: - the Python reader's JSON line format, byte for byte (`json.dumps(o, separators=(',', ':'))`, ensure_ascii)

public func pythonJSONString(_ s: String) -> String {
    var out = "\""
    for u in s.utf16 {
        switch u {
        case 0x22: out += "\\\""
        case 0x5C: out += "\\\\"
        case 0x0A: out += "\\n"
        case 0x0D: out += "\\r"
        case 0x09: out += "\\t"
        case 0x08: out += "\\b"
        case 0x0C: out += "\\f"
        case 0x20...0x7E: out.unicodeScalars.append(Unicode.Scalar(UInt8(u)))
        default: out += String(format: "\\u%04x", u)
        }
    }
    return out + "\""
}

public func pythonJSONLine(_ o: IndexOccurrence) -> String {
    let rel = o.rel.map { r in "[[" + r.roles.map(pythonJSONString).joined(separator: ",") + "]," + pythonJSONString(r.usr) + "," + pythonJSONString(r.name) + "]" }
    return "{\"file\":\(pythonJSONString(o.file)),\"module\":\(pythonJSONString(o.module)),\"line\":\(o.line),\"col\":\(o.col)," +
        "\"usr\":\(pythonJSONString(o.usr)),\"name\":\(pythonJSONString(o.name)),\"kind\":\(o.kind),\"sub\":\(o.sub)," +
        "\"roles\":[\(o.roles.map(pythonJSONString).joined(separator: ","))],\"rel\":[\(rel.joined(separator: ","))]}"
}
