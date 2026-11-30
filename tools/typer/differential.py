#!/usr/bin/env python3
"""differential.py — drive the T1a planner differential over a pool of SwiftPM packages (an INSTRUMENT).

For each package it makes TWO throwaway copies of the pinned source:
  * the BUILD copy, where the instrument runs SwiftPM: `swift package dump-package` (plan half), and — only when the
    package commits no Package.resolved but has dependencies — `swift package resolve` to write the lock a user would
    be told to generate, then `swift build` with an index store (store half). SwiftPM compiles and RUNS the manifest
    and any plugins there; that is why this copy is throwaway and this script is never part of the product;
  * the CANDOR copy, which receives only the sources plus the same Package.resolved, and on which candor-swift runs
    `typer-manifest` and `typer-index` (zero execution: candor fetches the pinned dependency sources itself, anonymously
    over https, into its own cache).
The dependency revisions are therefore held constant across the two arms; the build copy's own `.build/checkouts`
revisions are checked against the lock and any disagreement is reported (it would not be a measurement).

usage: differential.py --candor BIN --pool DIR --out DIR [--reader-dir UMBRELLA/bin] [--jobs N] [--keep]
                       [--build-flags "-Xswiftc -disable-batch-mode"] [pkg ...]
--build-flags adds words to the BUILD arm's `swift build` only (the R2082 batch-partition control, T1b).
Writes <out>/<pkg>/{plan.txt,store.txt,store.json,typer.json,build.log} and <out>/SUMMARY.tsv.
"""
import json, os, shutil, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))

def sh(cmd, cwd, log, env=None, timeout=3600):
    t0 = time.time()
    with open(log, 'a') as f:
        f.write('\n$ %s   (cwd %s)\n' % (' '.join(cmd), cwd)); f.flush()
        try:
            r = subprocess.run(cmd, cwd=cwd, stdout=f, stderr=subprocess.STDOUT, env=env, timeout=timeout)
            rc = r.returncode
        except subprocess.TimeoutExpired:
            rc = 124
    return rc, time.time() - t0

def scrubbed_env():
    return {'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'HOME': os.environ.get('HOME', '/tmp'),
            'TMPDIR': os.environ.get('TMPDIR', '/tmp'), 'DEVELOPER_DIR': os.environ.get('DEVELOPER_DIR', '')}

def find_store(root):
    for base in ('.build/out', '.build/debug/index/store', '.build/arm64-apple-macosx/debug/index/store', '.build/x86_64-unknown-linux-gnu/debug/index/store'):
        p = os.path.join(root, base)
        if os.path.isdir(os.path.join(p, 'v5', 'units')) or os.path.isdir(os.path.join(p, 'v5')):
            return p
    for dp, dn, fn in os.walk(os.path.join(root, '.build')):
        if os.path.basename(dp) == 'v5' and 'units' in dn:
            return os.path.dirname(dp)
    return None

def copy_src(src, dst):
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.copytree(src, dst, symlinks=True, ignore=shutil.ignore_patterns('.build', '.swiftpm', '.git'))

def main(argv):
    g = lambda k, d=None: argv[argv.index(k) + 1] if k in argv else d
    cand, pool, out = os.path.abspath(g('--candor')), os.path.abspath(g('--pool')), os.path.abspath(g('--out'))
    reader = g('--reader-dir', os.path.join(os.environ.get('CANDOR_UMBRELLA', ''), 'bin'))
    jobs = g('--jobs', '4')
    keep = '--keep' in argv
    build_flags = (g('--build-flags', '') or '').split()
    flagged = {g(k) for k in ('--candor', '--pool', '--out', '--reader-dir', '--jobs', '--build-flags')}
    names = [a for a in argv[1:] if not a.startswith('--') and a not in flagged] or sorted(
        n for n in os.listdir(pool) if os.path.isfile(os.path.join(pool, n, 'Package.swift')))
    os.makedirs(out, exist_ok=True)
    summ = open(os.path.join(out, 'SUMMARY.tsv'), 'a')
    cache = os.path.join(out, '_cache')
    for n in names:
        d = os.path.join(out, n)
        if os.path.exists(d): shutil.rmtree(d)
        os.makedirs(d)
        log = os.path.join(d, 'build.log')
        bcopy, ccopy = os.path.join(d, 'build-copy'), os.path.join(d, 'candor-copy')
        copy_src(os.path.join(pool, n), bcopy)
        copy_src(os.path.join(pool, n), ccopy)
        env = scrubbed_env()
        # plan half
        dr = subprocess.run(['swift', 'package', 'dump-package'], cwd=bcopy, env=env, capture_output=True, text=True, timeout=600)
        rc_dump, js = dr.returncode, dr.stdout
        open(os.path.join(d, 'dump.err'), 'w').write(dr.stderr)
        dumps = os.path.join(d, 'dumps'); os.makedirs(dumps, exist_ok=True)
        if rc_dump == 0 and js:
            open(os.path.join(dumps, 'build-copy.json'), 'w').write(js)
        pr = subprocess.run([sys.executable, '-I', os.path.join(HERE, 'plan_diff.py'), '--candor', cand, '--copies', d, '--dumps', dumps, 'build-copy'],
                            capture_output=True, text=True)
        open(os.path.join(d, 'plan.txt'), 'w').write(pr.stdout + pr.stderr)
        plan_verdict = 'EQUAL' if 'EQUAL' in pr.stdout else ('REFUSED' if 'REFUSED' in pr.stdout else 'DIFFER')
        # lock: committed, or generated by the instrument (the user's remedy), then given to the candor copy
        lock = os.path.join(bcopy, 'Package.resolved')
        lock_origin = 'committed' if os.path.exists(lock) else 'none'
        has_deps = rc_dump == 0 and js and json.loads(js).get('dependencies')
        if not os.path.exists(lock) and has_deps:
            sh(['swift', 'package', 'resolve'], bcopy, log, env=env, timeout=1800)
            lock_origin = 'generated-by-instrument' if os.path.exists(lock) else 'resolve-failed'
        if os.path.exists(lock):
            shutil.copy(lock, os.path.join(ccopy, 'Package.resolved'))
        rc_b, tb = sh(['swift', 'build', '-j', jobs] + build_flags, bcopy, log, env=env, timeout=5400)
        bstore = find_store(bcopy)
        # candor arm
        cstore, cwork = os.path.join(d, 'candor-store'), os.path.join(d, 'candor-work')
        for p in (cstore, cwork):
            if os.path.exists(p): shutil.rmtree(p)
        t0 = time.time()
        r = subprocess.run([cand, 'typer-index', ccopy, '--store', cstore, '--work', cwork, '--cache', cache, '--no-tests', '--jobs', jobs],
                           capture_output=True, text=True)
        tc = time.time() - t0
        open(os.path.join(d, 'typer.json'), 'w').write(r.stdout)
        open(os.path.join(d, 'typer.err'), 'w').write(r.stderr)
        try:
            res = json.loads(r.stdout)
            mods = res['modules']
        except Exception:
            res, mods = None, []
        typed = sum(1 for m in mods if m['status'].startswith('typed'))
        untyped = [m for m in mods if m['status'].startswith('untyped')]
        # pin check on the build copy's checkouts
        pin_note = ''
        if res and os.path.exists(lock):
            for p in res['plan']['packages'][1:]:
                if p.get('revision'):
                    co = os.path.join(bcopy, '.build', 'checkouts')
                    for nm in os.listdir(co) if os.path.isdir(co) else []:
                        if nm.lower() == p['identity']:
                            h = subprocess.run(['git', '-C', os.path.join(co, nm), 'rev-parse', 'HEAD'], capture_output=True, text=True).stdout.strip()
                            if h and h != p['revision']:
                                pin_note += ' build-checkout %s at %s != pin %s;' % (nm, h[:10], p['revision'][:10])
        store_verdict, sd = 'NO-BUILD-STORE', None
        if bstore and os.path.isdir(cstore):
            sr = subprocess.run([sys.executable, '-I', os.path.join(HERE, 'store_diff.py'), '--reader-dir', reader, '--ours', cstore, '--ours-root', ccopy,
                                 '--cache', cache, '--theirs', bstore, '--theirs-root', bcopy, '--json', os.path.join(d, 'store.json')],
                                capture_output=True, text=True)
            open(os.path.join(d, 'store.txt'), 'w').write(sr.stdout + sr.stderr)
            try:
                sd = json.load(open(os.path.join(d, 'store.json')))
                both = [m for m in sd['modules'] if m['ours'] and m['theirs']]
                eq = [m for m in both if not m['only_ours'] and not m['only_theirs']]
                store_verdict = '%d/%d modules equal (both arms), %d build-only, %d candor-only' % (
                    len(eq), len(both), sum(1 for m in sd['modules'] if not m['ours']), sum(1 for m in sd['modules'] if not m['theirs']))
            except Exception as e:
                store_verdict = 'STORE-DIFF-ERROR %s' % e
        row = [n, plan_verdict, 'lock=' + lock_origin, 'build_rc=%d' % rc_b, 'build_s=%.0f' % tb, 'candor_s=%.0f' % tc,
               'typed=%d' % typed, 'untyped=%d' % len(untyped), store_verdict, pin_note.strip()]
        summ.write('\t'.join(row) + '\n'); summ.flush()
        print('\t'.join(row), flush=True)
        if not keep:
            for p in (os.path.join(bcopy, '.build'), cwork):
                if os.path.exists(p): shutil.rmtree(p, ignore_errors=True)
    return 0

if __name__ == '__main__':
    sys.exit(main(sys.argv))
