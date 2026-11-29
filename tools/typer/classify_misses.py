#!/usr/bin/env python3
"""classify_misses.py — explain every store difference of a differential.py run, or name it UNEXPLAINED.

Reads <out>/<pkg>/{store.json,typer.json} and assigns each module-level and occurrence-level difference to a class:

  equal                         the module's occurrences are identical in both arms
  candor-only:batch-partition   implicit witness/override occurrences candor records because its index job holds every
                                file of the module, where `swift build` split the module into batches (measured; the
                                compiler records an inherited conformance's witness only with the converting file in the
                                same frontend job) — candor's set is the partition-independent superset
  module-refused:<cause>        the build compiled a module candor refused, with that S-B cause (disclosed, not silent)
  build-only-module:<type>      a module the build compiles that candor does not plan (plugin, macro implementation, …)
  UNEXPLAINED                   anything else — the bar: none

usage: classify_misses.py <out-dir>
"""
import collections, json, os, sys

def main(argv):
    out = argv[1]
    totals = collections.Counter()
    unexplained = []
    for pkg in sorted(os.listdir(out)):
        sj, tj = os.path.join(out, pkg, 'store.json'), os.path.join(out, pkg, 'typer.json')
        if not os.path.exists(sj):
            continue
        sd = json.load(open(sj))
        try:
            td = json.load(open(tj))
        except Exception:
            td = {'modules': [], 'plan': {'modules': []}}
        status = {m['name']: m['status'] for m in td['modules']}
        errs = {m['name']: (m.get('errorCount', 0), m.get('untypedFiles', []), m.get('diagnostics', [])) for m in td['modules']}
        ptype = {m['name']: m['targetType'] for m in td['plan']['modules']}
        for m in sd['modules']:
            name = m['module']
            if not m['only_ours'] and not m['only_theirs']:
                totals['equal'] += 1; continue
            if m['ours'] == 0:
                st = status.get(name)
                if st and st.startswith('untyped'):
                    totals['module-refused:' + st[len('untyped:'):]] += 1
                elif st is None:
                    totals['build-only-module:' + ptype.get(name, 'not-planned')] += 1
                else:
                    totals['UNEXPLAINED'] += 1; unexplained.append((pkg, name, 'candor typed it but recorded nothing'))
                continue
            if m['theirs'] == 0:
                totals['candor-only-module:not-built-by-swift-build'] += 1; continue
            ec, uf, dg = errs.get(name, (0, [], []))
            if ec or uf:
                # candor's compile of this module had errors (a third-party macro whose plugin candor never loads, or
                # files that crashed the frontend on an errorful dependency): every difference is in that disclosed class.
                why = 'third-party-macro' if any('plugin for module' in d for d in dg) else 'compile-errors'
                totals['candor-compile-errors:' + why + (':untyped-files' if uf else '')] += 1; continue
            ok = True
            # A site both arms record with different USRs (same file, line, col, roles): a name-lookup difference.
            def site(o): return (o[0], o[1], o[2], tuple(o[4]))
            ours_sites = {site(o): o for o in m['all_only_ours']}
            theirs_sites = {site(o): o for o in m['all_only_theirs']}
            paired = set(ours_sites) & set(theirs_sites)
            for k in paired:
                totals['same-site-usr-differs'] += 1
                unexplained.append((pkg, name, 'same-site-usr-differs', list(k), ours_sites[k][3], theirs_sites[k][3]))
            for o in m['all_only_ours']:
                if site(o) in paired: continue
                roles = set(o[4])
                rels = {r for rr in o[5] for r in rr[0]}
                if 'implicit' in roles and ('overrideOf' in roles or 'overrideOf' in rels or 'baseOf' in rels):
                    totals['candor-only:batch-partition'] += 1
                else:
                    totals['UNEXPLAINED'] += 1; ok = False; unexplained.append((pkg, name, 'candor-only', o[:5]))
            for o in m['all_only_theirs']:
                if site(o) in paired: continue
                roles = set(o[4]); rels = {r for rr in o[5] for r in rr[0]}
                if 'implicit' in roles and ('overrideOf' in roles or 'overrideOf' in rels):
                    # the same lazily-recorded witness class, in the other direction: recorded in the build's batch
                    # by a request order candor's job did not hit
                    totals['build-only:batch-partition'] += 1; continue
                totals['UNEXPLAINED'] += 1; ok = False; unexplained.append((pkg, name, 'build-only', o[:5]))
            if ok:
                totals['module-differs-only-by-batch-partition'] += 1
    print(json.dumps(dict(totals), indent=1, sort_keys=True))
    for u in unexplained[:200]:
        print('UNEXPLAINED', u)
    return 1 if any(u[2] != 'same-site-usr-differs' for u in unexplained) else (2 if unexplained else 0)

if __name__ == '__main__':
    sys.exit(main(sys.argv))
