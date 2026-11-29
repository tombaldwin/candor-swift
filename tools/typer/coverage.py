#!/usr/bin/env python3
"""coverage.py — subset coverage of candor-swift's Package.swift evaluator over EVERY manifest file under the given
roots: each `Package.swift` and each `Package@swift-*.swift` variant evaluated on its own, plus every manifest in a
`.build/checkouts` or candor cache directory found below a root. Prints one line per manifest and the totals.

usage: coverage.py --candor BIN <root>...
"""
import os, re, shutil, subprocess, sys, tempfile

def manifests(root):
    for dp, dn, fn in os.walk(root):
        dn[:] = [d for d in dn if d not in ('.git', 'node_modules', 'Tests', 'Fixtures', 'build-copy') and not d.startswith('.build') or d in ('.build', 'checkouts')]
        if '/.build/' in dp + '/' and '/checkouts' not in dp:
            dn[:] = [d for d in dn if d == 'checkouts']
        for f in sorted(fn):
            if re.match(r'^Package(@swift-[\d.]+)?\.swift$', f):
                yield os.path.join(dp, f)

def main(argv):
    cand = argv[argv.index('--candor') + 1]
    roots = [a for a in argv[1:] if a not in ('--candor', cand)]
    seen, tot, ok = set(), 0, 0
    reasons = {}
    for r in roots:
        for m in manifests(r):
            key = os.path.realpath(m)
            if key in seen:
                continue
            seen.add(key)
            tot += 1
            with tempfile.TemporaryDirectory() as t:
                # Evaluate this manifest file ALONE: copy it in as Package.swift (selection is tested separately).
                shutil.copy(m, os.path.join(t, 'Package.swift'))
                p = subprocess.run([cand, 'typer-manifest', '--summary', t], capture_output=True, text=True)
            line = p.stdout.strip().split('\t')
            if len(line) > 1 and line[1] == 'IN-SUBSET':
                ok += 1
                print('IN-SUBSET\t%s' % m)
            else:
                why = line[-1] if line else p.stderr.strip()
                why = re.sub(r' \(line \d+\)$', '', why)
                reasons[why] = reasons.get(why, 0) + 1
                print('OUTSIDE\t%s\t%s' % (m, why))
    print('REASONS', reasons)
    print('TOTAL %d manifests, %d in the subset (%.1f%%)' % (tot, ok, 100.0 * ok / max(tot, 1)))
    return 0

if __name__ == '__main__':
    sys.exit(main(sys.argv))
