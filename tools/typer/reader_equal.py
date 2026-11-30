#!/usr/bin/env python3
"""reader_equal.py — the T1b acceptance check "the Swift reader equals the Python reader" (an INSTRUMENT).

For every index store given, it reads the store twice — with candor-swift's `typer-read` (Sources/CandorCore/Typer/
IndexStoreReader.swift, libIndexStore through dlopen) and with the umbrella's `bin/swift_indexstore.py` (ctypes) — and
compares the two JSON-line outputs BYTE FOR BYTE (same occurrences, same fields, same order) and their stats. Neither
reader runs anything from the tree that produced the store.

  --selftest   proves the comparison can fail: it perturbs one output four ways (a dropped line, a changed role, a changed
               relation USR, a reordered pair) and requires each to be reported as a difference.

usage: reader_equal.py --candor BIN --reader-dir UMBRELLA/bin [--selftest] STORE...
"""
import json, os, subprocess, sys, tempfile

def run_pair(cand, reader_dir, store, tmp):
    sw, py = os.path.join(tmp, 'sw.jsonl'), os.path.join(tmp, 'py.jsonl')
    r1 = subprocess.run([cand, 'typer-read', store, '--out', sw], capture_output=True, text=True)
    r2 = subprocess.run([sys.executable, '-I', os.path.join(reader_dir, 'swift_indexstore.py'), store, '--out', py], capture_output=True, text=True)
    if r1.returncode or r2.returncode:
        return None, 'reader failed: swift rc=%d %s | python rc=%d %s' % (r1.returncode, r1.stderr[-200:], r2.returncode, r2.stderr[-200:])
    s1 = json.loads(r1.stderr.strip().splitlines()[-1]); s2 = json.loads(r2.stdout.strip().splitlines()[-1] if r2.stdout.strip() else r2.stderr.strip().splitlines()[-1])
    return (open(sw, 'rb').read(), open(py, 'rb').read(), s1, s2), None

def differ(a, b):
    if a == b:
        return None
    la, lb = a.split(b'\n'), b.split(b'\n')
    for i, (x, y) in enumerate(zip(la, lb)):
        if x != y:
            return 'first difference at line %d:\n  swift  %s\n  python %s' % (i + 1, x[:300], y[:300])
    return 'line counts differ: swift %d, python %d' % (len(la), len(lb))

def stats_differ(s1, s2):
    m = {'units': 'units', 'records': 'records', 'files': 'files', 'multiRecordFiles': 'multi_record_files', 'occurrences': 'occurrences'}
    bad = ['%s %s!=%s' % (k, s1.get(k), s2.get(v)) for k, v in m.items() if s1.get(k) != s2.get(v)]
    if len(s1.get('staleFiles', [])) != s2.get('stale_files'):
        bad.append('stale %d!=%s' % (len(s1.get('staleFiles', [])), s2.get('stale_files')))
    return bad

def selftest(py_bytes):
    lines = py_bytes.split(b'\n')
    if len([l for l in lines if l]) < 3:
        print('selftest: need a store with at least 3 occurrences'); return 2
    def perturb(kind):
        L = list(lines)
        if kind == 'drop': del L[1]
        elif kind == 'role':
            o = json.loads(L[0]); o['roles'] = o['roles'] + ['dynamic']; L[0] = json.dumps(o, separators=(',', ':')).encode()
        elif kind == 'rel':
            i = next(i for i, l in enumerate(L) if l and json.loads(l)['rel'])
            o = json.loads(L[i]); o['rel'][0][1] += 'X'; L[i] = json.dumps(o, separators=(',', ':')).encode()
        elif kind == 'order': L[0], L[1] = L[1], L[0]
        return b'\n'.join(L)
    for k in ('drop', 'role', 'rel', 'order'):
        if differ(perturb(k), py_bytes) is None:
            print('selftest: FAILED — the %s perturbation was not detected' % k); return 1
    print('selftest: OK — all 4 seeded perturbations are reported')
    return 0

def main(argv):
    g = lambda k: argv[argv.index(k) + 1]
    cand, reader_dir = g('--candor'), g('--reader-dir')
    flagged = {cand, reader_dir}
    stores = [a for a in argv[1:] if not a.startswith('--') and a not in flagged]
    equal = bad = 0
    total_occ = 0
    with tempfile.TemporaryDirectory() as tmp:
        for i, st in enumerate(stores):
            res, err = run_pair(cand, reader_dir, st, tmp)
            if err:
                bad += 1; print('ERROR\t%s\t%s' % (st, err)); continue
            a, b, s1, s2 = res
            if i == 0 and '--selftest' in argv:
                rc = selftest(b)
                if rc: return rc
            d, sd = differ(a, b), stats_differ(s1, s2)
            total_occ += s1.get('occurrences', 0)
            if d or sd:
                bad += 1; print('DIFFER\t%s\t%s %s' % (st, d or '', ' '.join(sd)))
            else:
                equal += 1; print('EQUAL\t%s\tunits=%d records=%d occurrences=%d multiRecordFiles=%d' % (
                    st, s1['units'], s1['records'], s1['occurrences'], s1['multiRecordFiles']))
    print('reader_equal: %d store(s) byte-identical, %d differ or failed, %d occurrences compared' % (equal, bad, total_occ))
    return 1 if bad or not equal else 0

if __name__ == '__main__':
    sys.exit(main(sys.argv))
