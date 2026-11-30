#!/usr/bin/env python3
"""tier0_harvest.py — collect the Swift programs candor's own harnesses feed the engine, one directory per program, so
`candor-swift typer-tier0` can say how many of them type-check under tier 0 (DESIGN §4.1; T1b acceptance item).

It READS sources and writes only under OUT. It runs no engine and no suite. Sources:
  smoke        candor-swift smoke.sh: every `cat > "$W/…swift" <<'TAG'` heredoc and `printf '…' > "$W/….swift"` line
  conformance  candor-spec conformance/run.sh: the same two literal forms (generator-built cases are NOT harvested — the
               `gen_*.py` parts build their sources at run time; their count is printed as not measured)
  conf-files   candor-swift conformance/Cases.swift and candor-spec conformance/*/swift/*.swift on disk
  fuzz         candor-swift fuzz.py's generator, seeds 0..N-1 (the program only; nothing is scanned)
  fixtures     candor-swift Tests/Fixtures: every directory holding .swift files (flat)
  soundness    candor-swift soundness/realworld/*: each case directory

A heredoc or printf whose target path uses a shell variable other than the work dir, or a printf with `%s` arguments,
is skipped and counted (a literal it cannot render exactly is not harvested by guess).

usage: tier0_harvest.py --swift REPO --spec REPO --out DIR [--fuzz N]
"""
import importlib.util, os, re, shutil, sys

HEREDOC = re.compile(r'''cat > "?\$W/([A-Za-z0-9_./-]+\.swift)"? <<'?([A-Z_]+)'?\n(.*?)\n\2\n''', re.S)
PRINTF = re.compile(r'''printf '((?:[^'\\]|\\.)*)' > "?\$W/([A-Za-z0-9_./-]+\.swift)"?''')

def printf_render(fmt):
    if re.search(r'%[^%]', fmt.replace('%%', '')):
        return None
    out, i = [], 0
    while i < len(fmt):
        c = fmt[i]
        if c == '\\' and i + 1 < len(fmt):
            n = fmt[i + 1]
            out.append({'n': '\n', 't': '\t', '\\': '\\', "'": "'", '"': '"'}.get(n, '\\' + n)); i += 2; continue
        if c == '%' and fmt[i:i + 2] == '%%':
            out.append('%'); i += 2; continue
        out.append(c); i += 1
    return ''.join(out)

def harvest_shell(text, label, out, counts):
    n = 0
    for m in HEREDOC.finditer(text):
        rel, body = m.group(1), m.group(3)
        d = os.path.join(out, '%s-%04d' % (label, n)); os.makedirs(d)
        open(os.path.join(d, os.path.basename(rel)), 'w').write(body + '\n'); n += 1
    for m in PRINTF.finditer(text):
        body = printf_render(m.group(1))
        if body is None:
            counts[label + ':skipped-printf-args'] = counts.get(label + ':skipped-printf-args', 0) + 1; continue
        d = os.path.join(out, '%s-%04d' % (label, n)); os.makedirs(d)
        open(os.path.join(d, os.path.basename(m.group(2))), 'w').write(body); n += 1
    counts[label] = n

def copy_dir_swift(src, dst):
    os.makedirs(dst)
    for f in sorted(os.listdir(src)):
        if f.endswith('.swift') and os.path.isfile(os.path.join(src, f)):
            shutil.copy(os.path.join(src, f), dst)

def main(argv):
    g = lambda k, d=None: argv[argv.index(k) + 1] if k in argv else d
    sw, spec, out, nfuzz = g('--swift'), g('--spec'), g('--out'), int(g('--fuzz', '50'))
    if os.path.exists(out): shutil.rmtree(out)
    os.makedirs(out)
    counts = {}
    harvest_shell(open(os.path.join(sw, 'smoke.sh')).read(), 'smoke', out, counts)
    harvest_shell(open(os.path.join(spec, 'conformance/run.sh')).read(), 'conformance', out, counts)
    counts['conformance:generator-parts-not-harvested'] = len([f for f in os.listdir(os.path.join(spec, 'conformance')) if f.startswith('gen_') and f.endswith('.py')])
    n = 0
    for p in [os.path.join(sw, 'conformance')] + [os.path.join(spec, 'conformance', d, 'swift') for d in sorted(os.listdir(os.path.join(spec, 'conformance')))]:
        if os.path.isdir(p) and any(f.endswith('.swift') for f in os.listdir(p)):
            copy_dir_swift(p, os.path.join(out, 'conf-files-%04d' % n)); n += 1
    counts['conf-files'] = n
    spec_ = importlib.util.spec_from_file_location('candor_fuzz', os.path.join(sw, 'fuzz.py'))
    fz = importlib.util.module_from_spec(spec_); spec_.loader.exec_module(fz)
    for s in range(nfuzz):
        d = os.path.join(out, 'fuzz-%04d' % s); os.makedirs(d)
        open(os.path.join(d, 'm.swift'), 'w').write(fz.gen(s)[0])
    counts['fuzz'] = nfuzz
    n = 0
    for dp, dn, fn in sorted(os.walk(os.path.join(sw, 'Tests/Fixtures'))):
        if any(f.endswith('.swift') and f != 'Package.swift' for f in fn):
            os.makedirs(os.path.join(out, 'fixtures-%04d' % n))
            for f in sorted(fn):
                if f.endswith('.swift') and f != 'Package.swift': shutil.copy(os.path.join(dp, f), os.path.join(out, 'fixtures-%04d' % n))
            open(os.path.join(out, 'fixtures-%04d' % n, '.origin'), 'w').write(os.path.relpath(dp, sw))
            n += 1
    counts['fixtures'] = n
    n = 0
    rw = os.path.join(sw, 'soundness/realworld')
    for c in sorted(os.listdir(rw)):
        src = os.path.join(rw, c)
        files = [os.path.join(dp, f) for dp, _, fs in os.walk(src) for f in fs if f.endswith('.swift') and f != 'Package.swift']
        if files:
            d = os.path.join(out, 'soundness-%04d' % n); os.makedirs(d)
            for f in files: shutil.copy(f, d)
            n += 1
    counts['soundness'] = n
    for k in sorted(counts): print('%s\t%d' % (k, counts[k]))
    return 0

if __name__ == '__main__':
    sys.exit(main(sys.argv))
