#!/usr/bin/env python3
"""plan_diff.py — the PLAN half of the T1a planner differential (an INSTRUMENT, never the product).

Compares candor-swift's zero-execution reading of a Package.swift (`candor-swift typer-manifest <dir>`, which evaluates
the manifest text as data) against SwiftPM's own `swift package dump-package` on the same package. dump-package COMPILES
AND RUNS the manifest, so this script runs it only on a THROWAWAY COPY (or on an ephemeral CI runner), with a scrubbed
environment (`env -i PATH HOME`) so the instrument evaluates under the same empty environment candor assumes.

usage:
  plan_diff.py --candor BIN --copies DIR [--dumps DIR] [pkg ...]
      DIR holds one throwaway copy per package (a sub-directory each). Every package is compared field by field, per
      target. Exit 0 when every IN-SUBSET plan equals dump-package; 1 when any differs; a package candor refuses is
      reported as a refusal (subset coverage), never compared.
  plan_diff.py --selftest
      proves the comparator can fail: a seeded difference in each compared field must be reported.
"""
import json, os, subprocess, sys

def cond_dump(c):
    if not c:
        return None
    out = {}
    if c.get('platformNames'):
        out['platforms'] = sorted(c['platformNames'])
    if c.get('config'):
        cf = c['config']
        out['configuration'] = cf.get('config') if isinstance(cf, dict) else cf
    if c.get('traits'):
        out['traits'] = sorted(c['traits'])
    return out or None

def cond_ours(c):
    if not c:
        return None
    out = {}
    if c.get('platforms'):
        out['platforms'] = sorted(c['platforms'])
    if c.get('configuration'):
        out['configuration'] = c['configuration']
    if c.get('traits'):
        out['traits'] = sorted(c['traits'])
    return out or None

def flat(v):
    if isinstance(v, dict):
        return [x for k in sorted(v) for x in flat(v[k])]
    if isinstance(v, list):
        return [x for e in v for x in flat(e)]
    if v is None:
        return []
    return [str(v)]

def dep_dump(d):
    (k, v), = d.items()
    if k == 'product':
        return ('product', v[0], v[1], json.dumps(cond_dump(v[3]), sort_keys=True))
    return (k, v[0], None, json.dumps(cond_dump(v[1]), sort_keys=True))

def dep_ours(d):
    return (d['kind'], d['name'], d.get('package'), json.dumps(cond_ours(d.get('condition')), sort_keys=True))

def setting_dump(s):
    (k, v), = s['kind'].items()
    vals = flat(v)
    if k == 'swiftLanguageMode':
        vals = [x.lstrip('v') for x in vals]
    if k == 'interoperabilityMode':
        vals = vals[:1]
    return (s['tool'], k, tuple(vals), json.dumps(cond_dump(s.get('condition')), sort_keys=True))

def setting_ours(s):
    return (s['tool'], s['kind'], tuple(s['values']), json.dumps(cond_ours(s.get('condition')), sort_keys=True))

def res_dump(r):
    (k, v), = r['rule'].items()
    return (k, r['path'], (v or {}).get('localization'))

def target_dump(t):
    return {
        'type': t['type'],
        'dependencies': sorted(dep_dump(d) for d in t['dependencies']),
        'path': t.get('path'),
        'exclude': sorted(t.get('exclude') or []),
        'sources': sorted(t['sources']) if t.get('sources') is not None else None,
        'resources': sorted(res_dump(r) for r in t.get('resources') or []),
        'publicHeadersPath': t.get('publicHeadersPath'),
        # Order of settings is not significant to the compile (a define set, a feature set); compare as a multiset.
        'settings': sorted(setting_dump(s) for s in t.get('settings') or []),
        'plugins': sorted((list(p.values())[0][0], list(p.values())[0][1]) for p in t.get('pluginUsages') or []),
        'packageAccess': t.get('packageAccess', True),
        'url': t.get('url'), 'checksum': t.get('checksum'), 'pkgConfig': t.get('pkgConfig'),
    }

def target_ours(t):
    return {
        'type': t['type'],
        'dependencies': sorted(dep_ours(d) for d in t['dependencies']),
        'path': t.get('path'),
        'exclude': sorted(t.get('exclude') or []),
        'sources': sorted(t['sources']) if t.get('sources') is not None else None,
        'resources': sorted((r['rule'], r['path'], r.get('localization')) for r in t.get('resources') or []),
        'publicHeadersPath': t.get('publicHeadersPath'),
        'settings': sorted(setting_ours(s) for s in t.get('settings') or []),
        'plugins': sorted((p['name'], p.get('package')) for p in t.get('plugins') or []),
        'packageAccess': t.get('packageAccess', True),
        'url': t.get('url'), 'checksum': t.get('checksum'), 'pkgConfig': t.get('pkgConfig'),
    }

def req_dump(r):
    if not r:
        return None
    (k, v), = r.items()
    if k == 'range':
        return 'range %s..<%s' % (v[0]['lowerBound'], v[0]['upperBound'])
    return '%s %s' % (k, flat(v)[0] if flat(v) else '')

def semver_upper(v, minor):
    p = [int(x) for x in v.split('-')[0].split('.')] + [0, 0]
    return ('%d.%d.0' % (p[0], p[1] + 1)) if minor else ('%d.0.0' % (p[0] + 1))

def req_ours(r):
    if not r:
        return None
    k, _, v = r.partition(' ')
    if k == 'from' or k == 'upToNextMajor':
        return 'range %s..<%s' % (v, semver_upper(v, False))
    if k == 'upToNextMinor':
        return 'range %s..<%s' % (v, semver_upper(v, True))
    if '..<' in r:
        a, b = r.split('..<')
        return 'range %s..<%s' % (a, b)
    if '...' in r:
        a, b = r.split('...')
        return 'closedrange %s...%s' % (a, b)
    return r

def pkg_dump(d):
    deps = []
    for x in d['dependencies']:
        (k, v), = x.items()
        v = v[0]
        loc = v.get('location', {})
        url = loc.get('remote', [{}])[0].get('urlString') if 'remote' in loc else (loc.get('local', [None])[0] if 'local' in loc else v.get('path'))
        deps.append((v['identity'], url, req_dump(v.get('requirement'))))
    return {
        'name': d['name'],
        'toolsVersion': d['toolsVersion']['_version'],
        'platforms': sorted((p['platformName'].lower(), p['version']) for p in d['platforms']),
        'products': sorted((p['name'], tuple(sorted(p['targets'])), json.dumps(p['type'], sort_keys=True)) for p in d['products']),
        'dependencies': sorted(deps, key=lambda t: t[0]),
        'swiftLanguageModes': [m.lstrip('v') for m in flat(d.get('swiftLanguageVersions'))] if d.get('swiftLanguageVersions') else None,
        'traits': sorted((t['name'], tuple(sorted(t.get('enabledTraits') or []))) for t in d.get('traits') or []),
    }

def ptype_ours(t):
    if t.startswith('library-'):
        return json.dumps({'library': [t[len('library-'):]]}, sort_keys=True)
    return json.dumps({t: None}, sort_keys=True)

def pkg_ours(p):
    return {
        'name': p['name'],
        'toolsVersion': p['toolsVersion'],
        'platforms': sorted((x['name'], x['version']) for x in p['platforms']),
        'products': sorted((x['name'], tuple(sorted(x['targets'])), ptype_ours(x['type'])) for x in p['products']),
        'dependencies': sorted(((x['identity'], x['location'], req_ours(x.get('requirement'))) for x in p['dependencies']), key=lambda t: t[0]),
        'swiftLanguageModes': p.get('swiftLanguageModes'),
        'traits': sorted((t['name'], tuple(t['enabledTraits'])) for t in p.get('traits') or []),
    }

def compare(ours, dump):
    """Return a list of human-readable differences (empty = equal)."""
    diffs = []
    po, pd = pkg_ours(ours), pkg_dump(dump)
    for k in po:
        if po[k] != pd[k]:
            diffs.append('package.%s: candor=%r dump-package=%r' % (k, po[k], pd[k]))
    to = {t['name']: target_ours(t) for t in ours['targets']}
    td = {t['name']: target_dump(t) for t in dump['targets']}
    for n in sorted(set(to) | set(td)):
        if n not in to:
            diffs.append('target %s: only in dump-package' % n); continue
        if n not in td:
            diffs.append('target %s: only in candor' % n); continue
        for k in to[n]:
            if to[n][k] != td[n][k]:
                diffs.append('target %s.%s: candor=%r dump-package=%r' % (n, k, to[n][k], td[n][k]))
    return diffs

def run_dump(copy):
    env = {'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'HOME': os.environ.get('HOME', '/tmp')}
    r = subprocess.run(['swift', 'package', 'dump-package'], cwd=copy, env=env, capture_output=True, text=True)
    if r.returncode != 0:
        return None, r.stderr.strip().splitlines()[-1] if r.stderr.strip() else 'rc %d' % r.returncode
    return json.loads(r.stdout), None

def selftest():
    ours = {'name': 'P', 'toolsVersion': '6.0.0', 'platforms': [], 'products': [], 'dependencies': [],
            'swiftLanguageModes': None, 'traits': [],
            'targets': [{'name': 'A', 'type': 'regular', 'dependencies': [], 'exclude': [], 'settings': [], 'packageAccess': True}]}
    dump = {'name': 'P', 'toolsVersion': {'_version': '6.0.0'}, 'platforms': [], 'products': [], 'dependencies': [],
            'swiftLanguageVersions': None, 'traits': [],
            'targets': [{'name': 'A', 'type': 'regular', 'dependencies': [], 'exclude': [], 'settings': [], 'resources': [], 'packageAccess': True}]}
    assert compare(ours, dump) == [], compare(ours, dump)
    seeds = [
        lambda o, d: d['targets'][0]['settings'].append({'tool': 'swift', 'kind': {'define': {'_0': 'X'}}}),
        lambda o, d: d['targets'][0]['exclude'].append('x'),
        lambda o, d: d['targets'][0]['dependencies'].append({'byName': ['B', None]}),
        lambda o, d: d['targets'].append({'name': 'B', 'type': 'test', 'dependencies': [], 'settings': []}),
        lambda o, d: d.__setitem__('toolsVersion', {'_version': '5.9.0'}),
        lambda o, d: d['targets'][0].__setitem__('path', 'Elsewhere'),
        lambda o, d: d['targets'][0]['settings'].append({'tool': 'swift', 'kind': {'define': {'_0': 'X'}}, 'condition': {'platformNames': ['linux']}}) or o['targets'][0]['settings'].append({'tool': 'swift', 'kind': 'define', 'values': ['X'], 'condition': {'platforms': ['macos']}}),
    ]
    import copy as C
    for i, s in enumerate(seeds):
        o, d = C.deepcopy(ours), C.deepcopy(dump)
        s(o, d)
        if not compare(o, d):
            print('SELFTEST FAIL: seed %d produced no difference' % i); return 1
    print('plan_diff selftest: OK (%d seeds, each reported)' % len(seeds))
    return 0

def main(argv):
    if '--selftest' in argv:
        return selftest()
    cand = argv[argv.index('--candor') + 1]
    copies = argv[argv.index('--copies') + 1]
    dumps = argv[argv.index('--dumps') + 1] if '--dumps' in argv else None
    names = [a for a in argv[1:] if not a.startswith('--') and a not in (cand, copies, dumps)]
    names = names or sorted(n for n in os.listdir(copies) if os.path.isdir(os.path.join(copies, n)))
    tot = dict(packages=0, insubset=0, equal=0, differ=0, refused=0, dumpfail=0, targets_equal=0, targets=0)
    rc = 0
    for n in names:
        tot['packages'] += 1
        copy = os.path.join(copies, n)
        r = subprocess.run([cand, 'typer-manifest', copy], capture_output=True, text=True)
        if r.returncode == 3 or 'OUTSIDE-SUBSET' in r.stdout:
            tot['refused'] += 1
            print('%-32s REFUSED  %s' % (n, r.stdout.strip().split('\t')[-1])); continue
        if r.returncode != 0:
            print('%-32s ERROR    %s' % (n, (r.stdout + r.stderr).strip()[:200])); rc = 1; continue
        ours = json.loads(r.stdout)
        tot['insubset'] += 1
        if dumps and os.path.exists(os.path.join(dumps, n + '.json')):
            dump = json.load(open(os.path.join(dumps, n + '.json'))); err = None
        else:
            dump, err = run_dump(copy)
        if dump is None:
            tot['dumpfail'] += 1
            print('%-32s DUMP-FAILED %s (candor accepted it: an over-acceptance unless SwiftPM fails for a reason outside the manifest)' % (n, err)); rc = 1; continue
        diffs = compare(ours, dump)
        nt = len(dump['targets']); tot['targets'] += nt
        bad = {d.split(':')[0].split('.')[0] for d in diffs if d.startswith('target ')}
        tot['targets_equal'] += nt - len({b for b in bad})
        if diffs:
            tot['differ'] += 1; rc = 1
            print('%-32s DIFFER   %d difference(s)' % (n, len(diffs)))
            for d in diffs:
                print('    ' + d[:400])
        else:
            tot['equal'] += 1
            print('%-32s EQUAL    %d target(s), manifest %s' % (n, nt, ours['manifestFile']))
    print('TOTAL', json.dumps(tot))
    return rc

if __name__ == '__main__':
    sys.exit(main(sys.argv))
