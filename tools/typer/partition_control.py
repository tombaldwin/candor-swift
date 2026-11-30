#!/usr/bin/env python3
"""partition_control.py — SOUNDNESS R2082's control (Fable's T1a merge review §C.2): where do the build-only implicit
witness occurrences go when the BUILD arm's batch partition changes?

Reads several differential.py output directories, one per build-arm partition (default batch mode, `-disable-batch-mode`,
`-driver-batch-count 1`), all with the same candor arm, and for every implicit `overrideOf` occurrence that is build-only or
candor-only in ANY arm prints, per arm, whether the build store holds it. An occurrence whose presence does not move with the
partition is not a partition effect. It also groups each occurrence by (file, USR) so a witness that is recorded in every arm
but at a DIFFERENT conformance (request order) shows as one USR at several sites.

usage: partition_control.py LABEL=DIR [LABEL=DIR ...]
"""
import collections, json, os, sys

def implicit_witness(o):
    roles = set(o[4]); rels = {r for rr in o[5] for r in rr[0]}
    return 'implicit' in roles and ('overrideOf' in roles or 'overrideOf' in rels or 'baseOf' in rels)

def key(o):
    return (o[0], o[1], o[2], o[3], tuple(o[4]), tuple(sorted((tuple(r[0]), r[1]) for r in o[5])))

def main(argv):
    arms = [a.split('=', 1) for a in argv[1:]]
    theirs = {}   # label -> pkg/module -> set(keys) build-only
    ours = {}
    for label, d in arms:
        theirs[label], ours[label] = {}, {}
        for pkg in sorted(os.listdir(d)):
            sj = os.path.join(d, pkg, 'store.json')
            if not os.path.exists(sj): continue
            for m in json.load(open(sj))['modules']:
                if not m['ours'] or not m['theirs']: continue
                k = '%s/%s' % (pkg, m['module'])
                theirs[label][k] = {key(o) for o in m['all_only_theirs'] if implicit_witness(o)}
                ours[label][k] = {key(o) for o in m['all_only_ours'] if implicit_witness(o)}
    labels = [a[0] for a in arms]
    mods = sorted(set().union(*[set(theirs[l]) for l in labels]))
    totals = collections.Counter()
    for k in mods:
        allk = set().union(*[theirs[l].get(k, set()) | ours[l].get(k, set()) for l in labels])
        for o in sorted(allk):
            cells = []
            for l in labels:
                if o in theirs[l].get(k, set()): cells.append('%s:build-only' % l)
                elif o in ours[l].get(k, set()): cells.append('%s:candor-only' % l)
                else: cells.append('%s:agree' % l)   # in neither only-set: the two arms agree on it
            sig = ' '.join(c.split(':')[1] for c in cells)
            totals[sig] += 1
            print('%s\t%s:%d:%d\t%s\t%s' % (k, os.path.basename(o[0]), o[1], o[2], o[3], '  '.join(cells)))
    print('PATTERNS (%s; agree = present in both arms, or in neither, for that partition):' % ' '.join(labels))
    for sig, n in totals.most_common():
        print('  %5d  %s' % (n, sig))
    return 0

if __name__ == '__main__':
    sys.exit(main(sys.argv))
