"""Split the SC units into run-time packages under the PE export limit (65535; the compiler rejects more,
error 09226).

  1. in a work folder: every SC unit compiled through a driver unit sc_all.pas that uses each unit of
     source\\vcl\\sc*.dpk, and the objdump -p text of a one-package build of them (SC_EXPORTS, or a
     sc100.fpl in the folder): it gives the exported names;
  2. python splitsc.py <work> [limit]   -> <work>\\split.json, the plan on stderr;
  3. python writedpk.py <work>          -> source\\vcl\\sc.dpk, sceditor.dpk, scextra.dpk.

The units: everything sc_all reaches in the work folder (a .ppu there). Edges: every "Uses unit" of a ppu
(interface and implementation, ppudump -Vhim). Cycles stay together (strongly connected components); the
components in dependency order are cut greedily into packages of at most LIMIT exports each (counted for
the unit whose object file defines the name), so a package requires only earlier ones."""
import json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

WORK = sys.argv[1]
LIMIT = int(sys.argv[2]) if len(sys.argv) > 2 else 58000
BIN = os.path.join(os.environ.get('LUMI_TOOLCHAIN') or os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'MoonCompiler', 'toolchain'), 'bin', 'x86_64-win64')
ppus = {f[:-4].lower(): os.path.join(WORK, f) for f in os.listdir(WORK) if f.lower().endswith('.ppu')}


def uses_of(name):
    out = subprocess.run([os.path.join(BIN, 'ppudump.exe'), '-Vhim', ppus[name]], capture_output=True, text=True, errors='replace').stdout
    return [u.lower() for u in re.findall(r'^Uses unit: (\S+)', out, re.M)]


def globals_of(name):
    obj = ppus[name][:-4] + '.o'
    if not os.path.exists(obj):
        return 0
    out = subprocess.run([os.path.join(BIN, 'nm.exe'), '-g', '--defined-only', obj], capture_output=True, text=True, errors='replace').stdout
    return sum(1 for line in out.splitlines() if line.strip())


# reach from the driver
graph = {}
todo = [os.environ.get('SC_DRIVER', 'sc_all')]
with ThreadPoolExecutor(16) as pool:
    while todo:
        batch = [n for n in dict.fromkeys(todo) if n not in graph and n in ppus]
        todo = []
        for name, deps in zip(batch, pool.map(uses_of, batch)):
            graph[name] = [d for d in deps if d in ppus and d != name]
            todo += graph[name]
graph.pop(os.environ.get('SC_DRIVER', 'sc_all'))
for k in graph:
    graph[k] = [d for d in graph[k] if d != os.environ.get('SC_DRIVER', 'sc_all')]
# the package's exports (its name table), each counted for the unit whose object file defines it
DUMP = os.environ.get('SC_EXPORTS')  # objdump -p of a one-package sc build, when the folder has none
dump = open(DUMP, encoding='utf-8', errors='replace').read() if DUMP else subprocess.run(
    [os.path.join(BIN, 'objdump.exe'), '-p', os.path.join(WORK, 'sc100.fpl')], capture_output=True, text=True, errors='replace').stdout
part = dump[dump.index('[Ordinal/Name Pointer] Table'):]
exported = set(re.findall(r'^\s*\[\s*\d+\]\s+(\S+)', part, re.M))


def exports_of(name):
    obj = ppus[name][:-4] + '.o'
    if not os.path.exists(obj):
        return 0
    out = subprocess.run([os.path.join(BIN, 'nm.exe'), '-g', '--defined-only', obj], capture_output=True, text=True, errors='replace').stdout
    return sum(1 for line in out.splitlines() if line.split() and line.split()[-1] in exported)


with ThreadPoolExecutor(16) as pool:
    size = dict(zip(graph, pool.map(exports_of, list(graph))))
print('exports', len(exported), 'placed', sum(size.values()), file=sys.stderr)

# Tarjan, iterative
index = {}
low = {}
on = set()
stack = []
sccs = []
counter = [0]
for root in graph:
    if root in index:
        continue
    work = [(root, iter(graph[root]))]
    index[root] = low[root] = counter[0]; counter[0] += 1
    stack.append(root); on.add(root)
    while work:
        node, it = work[-1]
        advanced = False
        for nxt in it:
            if nxt not in index:
                index[nxt] = low[nxt] = counter[0]; counter[0] += 1
                stack.append(nxt); on.add(nxt)
                work.append((nxt, iter(graph[nxt])))
                advanced = True
                break
            elif nxt in on:
                low[node] = min(low[node], index[nxt])
        if advanced:
            continue
        work.pop()
        if work:
            low[work[-1][0]] = min(low[work[-1][0]], low[node])
        if low[node] == index[node]:
            comp = []
            while True:
                w = stack.pop(); on.discard(w); comp.append(w)
                if w == node:
                    break
            sccs.append(comp)
# Tarjan emits components in reverse topological order of the "uses" edges: dependencies first
total = sum(size.values())
big = max(sccs, key=lambda c: sum(size[u] for u in c))
print('units', len(graph), 'globals', total, 'components', len(sccs), 'largest component', len(big), sum(size[u] for u in big),
      file=sys.stderr)
packages = []
current, current_size = [], 0
for comp in sccs:
    s = sum(size[u] for u in comp)
    if current and current_size + s > LIMIT:
        packages.append(current)
        current, current_size = [], 0
    current += comp
    current_size += s
if current:
    packages.append(current)
plan = []
owner = {}
for i, p in enumerate(packages):
    for u in p:
        owner[u] = i
for i, p in enumerate(packages):
    needs = sorted({owner[d] for u in p for d in graph[u] if owner[d] != i})
    plan.append({'index': i, 'units': p, 'globals': sum(size[u] for u in p), 'requires': needs})
    print('package', i, 'units', len(p), 'globals', sum(size[u] for u in p), 'requires', needs, file=sys.stderr)
json.dump({'plan': plan, 'graph': graph, 'size': size}, open(os.path.join(WORK, 'split.json'), 'w'))
