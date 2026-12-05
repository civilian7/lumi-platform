r"""Checks of plan.py's table before anything moves:
- an interface uses cycle the merges would make (unit A's interface reaches B's and B's reaches A's: an error);
- which package each merged unit's sources are in now (a merged unit lives in one package).

    python -I tools\vclport\check.py
"""
import re, sys
from collections import defaultdict
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import plan

SOURCE = plan.SOURCE


def strip(t):
    return re.sub(r'\{[^}]*\}|\(\*.*?\*\)|//[^\n]*|\'[^\'\n]*\'', ' ', t, flags=re.S)


def uses_of(path):
    t = strip(path.read_text(encoding='utf-8', errors='replace'))
    m = re.search(r'\bimplementation\b', t, re.I)
    head, body = (t[:m.start()], t[m.end():]) if m else (t, '')
    def names(part):
        out = []
        for c in re.finditer(r'\buses\b(.*?);', part, re.S | re.I):
            for item in c.group(1).split(','):
                w = item.split()
                if w:
                    out.append(w[-1] if w[0].lower() == 'export' else w[0])
        return out
    return names(head), names(body)


def packages():
    owner = {}
    for dpk in SOURCE.rglob('*.dpk'):
        t = strip(dpk.read_text(encoding='utf-8', errors='replace'))
        m = re.search(r'\bcontains\b(.*?);', t, re.S | re.I)
        if m:
            for item in m.group(1).split(','):
                w = item.split()
                if w:
                    owner[w[0].lower()] = dpk.stem
    return owner


units, result = plan.plan()
if '--only' in sys.argv:
    only = set(sys.argv[sys.argv.index('--only') + 1].split(','))
    kept = {}
    for t, ms in result.items():
        if t in only:
            kept[t] = ms
        else:
            for m in ms:
                kept[m] = [m]
    result = kept
target = {}
for t, ms in result.items():
    for m in ms:
        target[m.lower()] = t
# the compiler's aliases (source/vcl/vcl.cfg: -UaVcl.Controls=SCPlatformControls ...)
ALIASES = {}
for line in (SOURCE / 'vcl' / 'vcl.cfg').read_text(encoding='utf-8').splitlines():
    if line.startswith('-Ua') and '=' in line:
        alias, real = line[3:].split('=')
        ALIASES[alias.strip().lower()] = real.strip().lower()
_uses_of = uses_of


def uses_of(path):
    intf, impl = _uses_of(path)
    return [ALIASES.get(u.lower(), u) for u in intf], [ALIASES.get(u.lower(), u) for u in impl]


graph = defaultdict(set)      # interface edges between targets
for name, path in units.items():
    intf, _ = uses_of(path)
    a = target[name.lower()]
    for u in intf:
        b = target.get(u.lower())
        if b and b != a:
            graph[a].add(b)

# cycles in the interface graph (Tarjan)
index, low, stack, on, sccs, counter = {}, {}, [], set(), [], [0]
sys.setrecursionlimit(10000)
def visit(v):
    index[v] = low[v] = counter[0]; counter[0] += 1; stack.append(v); on.add(v)
    for w in graph[v]:
        if w not in index:
            visit(w); low[v] = min(low[v], low[w])
        elif w in on:
            low[v] = min(low[v], index[w])
    if low[v] == index[v]:
        comp = []
        while True:
            w = stack.pop(); on.discard(w); comp.append(w)
            if w == v:
                break
        if len(comp) > 1:
            sccs.append(comp)
for v in list(graph):
    if v not in index:
        visit(v)
print('interface cycles after the merges:', len(sccs))
for c in sccs:
    print('  ', ' '.join(sorted(c)))
    # the edges inside, with the source units that make them
    for name, path in units.items():
        a = target[name.lower()]
        if a in c:
            for u in uses_of(path)[0]:
                b = target.get(u.lower())
                if b in c and b != a:
                    print('      %s (%s) -> %s (%s)' % (a, name, b, u))

owner = packages()
print('merged units over several packages:')
for t, ms in sorted(result.items()):
    pk = sorted({owner.get(m.lower(), '?') for m in ms})
    if len(pk) > 1:
        print('  %-24s %s' % (t, ', '.join('%s:%s' % (p, ' '.join(m for m in ms if owner.get(m.lower(), '?') == p)) for p in pk)))
