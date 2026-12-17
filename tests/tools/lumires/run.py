"""lumires against the toolchain's fpcres: the same resources (type, name, language, data) from the platform's own
scripts, then lumires's own cases (UTF-8 text, the preprocessor, string tables, errors).

  python -I tests\\tools\\lumires\\run.py [path\\to\\lumires.exe]
"""
import struct, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
LUMIRES = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'bin' / 'lumires.exe'
FPCRES = ROOT.parent / 'MoonCompiler' / 'toolchain' / 'bin' / 'x86_64-win64' / 'fpcres.exe'


def parse(path):
    data = Path(path).read_bytes()
    pos, entries = 0, {}
    def ident(p):
        if struct.unpack_from('<H', data, p)[0] == 0xFFFF:
            return struct.unpack_from('<H', data, p + 2)[0], p + 4
        q = p
        while struct.unpack_from('<H', data, q)[0]:
            q += 2
        return data[p:q].decode('utf-16-le'), q + 2
    while pos < len(data):
        size, head = struct.unpack_from('<II', data, pos)
        if size or head != 32:
            typ, p = ident(pos + 8)
            name, p = ident(p)
            p = (p + 3) & ~3
            lang = struct.unpack_from('<H', data, p + 6)[0]
            entries[(typ, name, lang)] = data[pos + head:pos + head + size]
        pos = (pos + head + size + 3) & ~3
    return entries


def run(*args):
    return subprocess.run([str(a) for a in args], capture_output=True, text=True, encoding='utf-8', errors='replace')


failures = 0
def check(name, ok, detail=''):
    global failures
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else ' ' + detail))
    if not ok:
        failures += 1


with tempfile.TemporaryDirectory(dir=ROOT / 'out') as tmp:
    tmp = Path(tmp)
    # the platform's scripts: lumitool.rc and lumiStudio.rc (ASCII: fpcres reads them right), the rest only lumires
    for rc in ('tools/common/lumitool.rc', 'source/ide/lumiStudio.rc'):
        mine, theirs = tmp / 'a.res', tmp / 'b.res'
        r1 = run(LUMIRES, ROOT / rc, '-o', mine)
        r2 = run(FPCRES, ROOT / rc, '-of', 'res', '-o', theirs)
        if r1.returncode or r2.returncode:
            check(rc, False, r1.stderr + r2.stderr)
            continue
        a, b = parse(mine), parse(theirs)
        check(rc + ' (same resources)', a == b, 'only lumires: %s only fpcres: %s differ: %s' % (
            [k for k in a if k not in b], [k for k in b if k not in a], [k for k in a if k in b and a[k] != b[k]]))
    for rc in sorted((ROOT / 'source' / 'vcl').glob('*.rc')) + sorted((ROOT / 'source' / 'ide' / 'controls').glob('*.rc')):
        out = tmp / 'v.res'
        r = run(LUMIRES, rc, '-o', out)
        ok = r.returncode == 0 and out.exists() and (16, 1, 0x0409) in parse(out)
        check(rc.name + ' compiles, has its version information', ok, r.stderr)
    # version information: the Korean text is Korean (fpcres writes '?')
    res = tmp / 'k.res'
    run(LUMIRES, ROOT / 'source' / 'vcl' / 'dclvcl.rc', '-o', res)
    version = parse(res)[(16, 1, 0x0409)]
    check('UTF-8 text is read as UTF-8', '화면 라이브러리'.encode('utf-16-le') in version)

    def case(name, script, ok=True, files=None, expect=None, args=()):
        d = tmp / ''.join(c if c.isalnum() else '_' for c in name)
        d.mkdir()
        for n, content in (files or {}).items():
            (d / n).write_bytes(content)
        (d / 't.rc').write_text(script, encoding='utf-8')
        r = run(LUMIRES, d / 't.rc', '-o', d / 't.res', *args)
        if ok:
            check(name, r.returncode == 0 and (expect is None or expect(parse(d / 't.res'))), r.stderr)
        else:
            check(name, r.returncode == 1 and 'error LUMIRES' in r.stderr and 't.rc(' in r.stderr, r.stderr)

    case('rcdata inline', '1 RCDATA\nBEGIN\n 1, 2L, "ab", L"c"\nEND\n',
         expect=lambda e: e[(10, 1, 0x409)] == b'\x01\x00\x02\x00\x00\x00ab' + 'c'.encode('utf-16-le'))
    case('named rcdata from a file', 'Name RCDATA "x.bin"\n', files={'x.bin': b'hello'},
         expect=lambda e: e[(10, 'NAME', 0x409)] == b'hello')
    case('define, ifdef, if', '#define A 2\n#ifdef A\n1 RCDATA { 1 }\n#endif\n#if A == 3\n2 RCDATA { 1 }\n#else\n3 RCDATA { A }\n#endif\n',
         expect=lambda e: (10, 1, 0x409) in e and (10, 2, 0x409) not in e and e[(10, 3, 0x409)] == b'\x02\x00')
    case('-D', '#ifdef FLAG\n1 RCDATA { 7 }\n#endif\n', args=('-D', 'FLAG'), expect=lambda e: (10, 1, 0x409) in e)
    case('include', '#include "h.h"\n1 RCDATA { VALUE }\n', files={'h.h': b'#define VALUE 9\n'},
         expect=lambda e: e[(10, 1, 0x409)] == b'\x09\x00')
    case('string table (UTF-8 text)', 'STRINGTABLE\nBEGIN\n 64000, "한글"\n 64001, "b" "c"\nEND\n',
         expect=lambda e: e[(6, 4001, 0x409)].startswith(b'\x02\x00' + '한글'.encode('utf-16-le')) and (6, 4001, 0x409) in e)
    case('language', 'LANGUAGE 0x12, 1\n1 RCDATA { 1 }\n', expect=lambda e: (10, 1, 0x412) in e)
    case('manifest by number', '1 24 "m.xml"\n', files={'m.xml': b'<a/>'}, expect=lambda e: e[(24, 1, 0x409)] == b'<a/>')
    ico = struct.pack('<HHH', 0, 1, 2) + struct.pack('<BBBBHHII', 16, 16, 0, 0, 1, 32, 4, 38) + \
        struct.pack('<BBBBHHII', 0, 0, 0, 0, 1, 32, 4, 42) + b'AAAA' + b'BBBB'
    case('icon: images and group', 'MAINICON ICON "i.ico"\n', files={'i.ico': ico},
         expect=lambda e: e[(3, 1, 0x409)] == b'AAAA' and e[(3, 2, 0x409)] == b'BBBB' and len(e[(14, 'MAINICON', 0x409)]) == 6 + 2 * 14)
    case('missing file', '1 ICON "none.ico"\n', ok=False)
    case('unclosed string', '1 RCDATA { "abc }\n', ok=False)
    case('twice', '1 RCDATA { 1 }\n1 RCDATA { 2 }\n', ok=False)
    case('unknown name', '1 RCDATA { WHAT }\n', ok=False)
    case('macro with arguments', '#define F(x) x\n', ok=False)

print('%d failure(s)' % failures)
sys.exit(1 if failures else 0)
