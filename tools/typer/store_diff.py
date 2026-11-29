#!/usr/bin/env python3
"""store_diff.py — the STORE half of the T1a planner differential (an INSTRUMENT, never the product).

Compares the index store candor-swift's zero-execution compile wrote (`candor-swift typer-index`) against the store a
real `swift build` wrote for the same package at the same dependency revisions, per module, on
(file, line, col, USR, roles, rel). `swift build` runs the manifest and plugins, so it runs only on a THROWAWAY copy or an
ephemeral CI runner.

Files are keyed package-relative so the two trees can live anywhere: the root package's files as `<root>/<rel>`, a
dependency's as `<identity>/<rel>` (candor's cache `<identity>@<rev>/…`, SwiftPM's `.build/checkouts/<name>/…`). Only
`.swift` sources of the packages are compared; anything else (C bodies clang indexes, SwiftPM's DerivedSources such as
`resource_bundle_accessor.swift`, SDK files) is counted under `excluded` with its class.

The reader is the umbrella's `bin/swift_indexstore.py` (libIndexStore through ctypes); pass its directory with
--reader-dir or set $CANDOR_UMBRELLA.

usage:
  store_diff.py --ours S1 --theirs S2 --ours-root R1 --theirs-root R2 [--cache C] [--json OUT]
  store_diff.py --selftest --reader-dir DIR
"""
import collections, json, os, re, sys

def reader(argv):
    d = argv[argv.index('--reader-dir') + 1] if '--reader-dir' in argv else os.path.join(os.environ.get('CANDOR_UMBRELLA', ''), 'bin')
    sys.path.insert(0, d)
    import swift_indexstore
    return swift_indexstore

def canon(path, root, cache):
    rp = os.path.realpath(path)
    # Build-system-generated sources only: SwiftPM's DerivedSources and the resource accessor candor writes from the
    # same fixed template. NOT any directory merely NAMED `generated` (swift-syntax keeps checked-in sources there; an
    # earlier version of this test excluded them on one side only and reported ~130k phantom differences).
    if '/DerivedSources' in rp or os.path.basename(rp) == 'resource_bundle_accessor.swift':
        return None, 'generated'
    rr = os.path.realpath(root)
    co = os.path.join(rr, '.build', 'checkouts') + os.sep
    if rp.startswith(co):
        name, _, rel = rp[len(co):].partition(os.sep)
        return name.lower() + '/' + rel, None
    if cache:
        cr = os.path.realpath(cache) + os.sep
        if rp.startswith(cr):
            head, _, rel = rp[len(cr):].partition(os.sep)
            return head.split('@')[0] + '/' + rel, None
    m = re.search(r'/([^/]+)@[0-9a-f]{40}/(.*)$', rp)
    if m:
        return m.group(1) + '/' + m.group(2), None
    if rp.startswith(rr + os.sep):
        return '<root>/' + rp[len(rr) + 1:], None
    return None, 'outside'

def key(o, f):
    rel = tuple(sorted((tuple(sorted(r[0])), r[1]) for r in (o.get('rel') or [])))
    return (f, o['line'], o['col'], o['usr'], tuple(sorted(o['roles'])), rel)

def load(IS, store, root, cache):
    occ, stats = IS.read_store(store, src_prefix=None)
    per = collections.defaultdict(set)
    excluded = collections.Counter()
    for o in occ:
        f = o['file']
        if not f.endswith('.swift'):
            excluded['non-swift (C bodies, headers)'] += 1; continue
        c, why = canon(f, root, cache)
        if c is None:
            excluded[why] += 1; continue
        per[o.get('module') or '?'].add(key(o, c))
    return per, excluded, stats

def compare(ours, theirs):
    rows = []
    for m in sorted(set(ours) | set(theirs)):
        a, b = ours.get(m, set()), theirs.get(m, set())
        rows.append(dict(module=m, ours=len(a), theirs=len(b), only_ours=len(a - b), only_theirs=len(b - a),
                         sample_only_ours=[list(x[:4]) for x in sorted(a - b)[:3]],
                         sample_only_theirs=[list(x[:4]) for x in sorted(b - a)[:3]],
                         # every difference, for the miss classification (capped so a whole-module miss stays small)
                         all_only_ours=[list(x) for x in sorted(a - b)[:5000]],
                         all_only_theirs=[list(x) for x in sorted(b - a)[:5000]]))
    return rows

def selftest(argv):
    base = {'M': {('<root>/a.swift', 1, 1, 's:1M1fyyF', ('call', 'ref'), ((('calledBy',), 's:1M1gyyF'),))}}
    assert all(r['only_ours'] == 0 and r['only_theirs'] == 0 for r in compare(base, base))
    seeds = [
        {'M': {('<root>/a.swift', 1, 2, 's:1M1fyyF', ('call', 'ref'), ((('calledBy',), 's:1M1gyyF'),))}},
        {'M': {('<root>/a.swift', 1, 1, 's:1M1hyyF', ('call', 'ref'), ((('calledBy',), 's:1M1gyyF'),))}},
        {'M': {('<root>/a.swift', 1, 1, 's:1M1fyyF', ('ref',), ((('calledBy',), 's:1M1gyyF'),))}},
        {'M': {('<root>/a.swift', 1, 1, 's:1M1fyyF', ('call', 'ref'), ((('calledBy',), 's:1M1xyyF'),))}},
        {'N': base['M']},
        {'M': set()},
    ]
    for i, s in enumerate(seeds):
        if all(r['only_ours'] == 0 and r['only_theirs'] == 0 for r in compare(s, base)):
            print('SELFTEST FAIL: seed %d not reported' % i); return 1
    # canon seed: a dependency's checked-in `generated/` source must key identically on both sides (the R2084-class
    # comparator asymmetry), and only build-system output is excluded.
    a = canon('/r/.build/checkouts/Dep/Sources/generated/a.swift', '/r', None)
    b = canon('/c/dep@' + 'a' * 40 + '/Sources/generated/a.swift', '/r2', '/nonexistent-cache')
    if a != ('dep/Sources/generated/a.swift', None) or a != b:
        print('SELFTEST FAIL: canon asymmetry %r %r' % (a, b)); return 1
    if canon('/r/.build/x/DerivedSources/resource_bundle_accessor.swift', '/r', None)[0] is not None:
        print('SELFTEST FAIL: DerivedSources not excluded'); return 1
    print('store_diff selftest: OK (%d seeds, each reported; canon symmetric)' % len(seeds))
    return 0

def main(argv):
    if '--selftest' in argv:
        return selftest(argv)
    IS = reader(argv)
    g = lambda k: argv[argv.index(k) + 1] if k in argv else None
    ours, ex1, s1 = load(IS, g('--ours'), g('--ours-root'), g('--cache'))
    theirs, ex2, s2 = load(IS, g('--theirs'), g('--theirs-root'), None)
    rows = compare(ours, theirs)
    out = dict(modules=rows, excluded_ours=dict(ex1), excluded_theirs=dict(ex2),
               stale_ours=s1.get('stale_files', []), stale_theirs=s2.get('stale_files', []))
    if g('--json'):
        json.dump(out, open(g('--json'), 'w'), indent=1)
    bad = 0
    for r in rows:
        flag = 'EQUAL' if r['only_ours'] == 0 and r['only_theirs'] == 0 else 'DIFFER'
        bad += flag != 'EQUAL'
        print('%-40s %-6s ours %6d  build %6d  only-ours %5d  only-build %5d' % (r['module'], flag, r['ours'], r['theirs'], r['only_ours'], r['only_theirs']))
        for s in r['sample_only_ours']:
            print('      only candor: %s' % (s,))
        for s in r['sample_only_theirs']:
            print('      only build:  %s' % (s,))
    print('excluded (candor):', dict(ex1)); print('excluded (build):', dict(ex2))
    return 1 if bad else 0

if __name__ == '__main__':
    sys.exit(main(sys.argv))
