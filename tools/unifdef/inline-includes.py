r"""Put the include files of source\rtl that one place includes into that place: a unit is one file, as Delphi's
are. An include file several places include (or one place several times) is a template - the same code for
AnsiString, UnicodeString, WideString ... under other macros - and stays. win32 (generated) is left alone.

    python -I tools\unifdef\inline-includes.py [--check]

--check: list what would be put where, change nothing. Files are read and written as bytes (some are not
UTF-8); an inlined file's {%MainUnit ...} line is dropped, its line ends follow the file it goes into. git rm
the inlined files afterwards (the script prints them).
"""
import re, sys
from collections import defaultdict
from pathlib import Path

RTL = Path(__file__).resolve().parents[2] / 'source' / 'rtl'
CHECK = '--check' in sys.argv
DIRECTIVE = re.compile(rb'\{\$(?:i|include)\s+([A-Za-z0-9_.\\/]+)\s*\}', re.I)


def include_name(raw):
    name = re.split(rb'[\\/]', raw)[-1].decode('ascii').lower()
    return name if name.endswith('.inc') else name + '.inc'


sources = [p for p in RTL.rglob('*') if p.suffix.lower() in ('.pas', '.inc') and 'win32' not in p.relative_to(RTL).parts]
incs = {p.name.lower(): p for p in sources if p.suffix.lower() == '.inc'}
uses = defaultdict(int)
for p in sources:
    for m in DIRECTIVE.finditer(p.read_bytes()):
        uses[include_name(m.group(1))] += 1
single = {n for n, c in uses.items() if c == 1 and n in incs}


def expand(data, nl, seen):
    def put(m):
        name = include_name(m.group(1))
        if name not in single or name in seen:
            return m.group(0)
        body = incs[name].read_bytes().replace(b'\r\n', b'\n')
        body = re.sub(rb'^\{%MainUnit[^}]*\}[ \t]*\n', b'', body, flags=re.I)
        body = expand(body, b'\n', seen | {name}).rstrip(b'\n')
        inlined.add(name)
        return body.replace(b'\n', nl)
    return DIRECTIVE.sub(put, data)


inlined = set()
targets = [p for p in sources if p.suffix.lower() == '.pas' or p.name.lower() not in single]
for p in targets:
    data = p.read_bytes()
    nl = b'\r\n' if b'\r\n' in data else b'\n'
    new = expand(data, nl, frozenset())
    if new != data:
        print('%s <- %d' % (p.relative_to(RTL), new.count(nl) - data.count(nl)))
        if not CHECK:
            p.write_bytes(new)
print('inlined %d of %d include files; templates kept: %s' % (len(inlined), len(incs),
      ', '.join(sorted(n for n in incs if n not in single))))
for name in sorted(inlined):
    print('INLINED', incs[name].relative_to(RTL))
