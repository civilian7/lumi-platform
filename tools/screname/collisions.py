r"""SC's names with 'SC' dropped against the names already taken: the platform's (rtl, ui, vclcompat, Win32.*)
and SC's own (TSCFoo and a plain TFoo both in SC). What has to be settled before the rename.

  python tools\screname\collisions.py
"""
import io, os, re, collections
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
DECL = re.compile(r'^\s*([TIE]\w+)\s*=\s*(?:packed\s+)?(class|interface|record|\(|set\b|type\b|array|procedure|function|reference|\^|[\w.]+\s*;)', re.I | re.M)


def declared(folder):
    names = collections.defaultdict(set)
    for base, dirs, files in os.walk(folder):
        dirs[:] = [d for d in dirs if d.lower() not in ('lang', 'highlighters', 'res')]
        for f in files:
            if f.lower().endswith(('.pas', '.pp', '.inc')):
                try:
                    text = io.open(os.path.join(base, f), encoding='utf-8', errors='replace').read()
                except OSError:
                    continue
                for m in DECL.finditer(text):
                    names[m.group(1).lower()].add(os.path.relpath(os.path.join(base, f), ROOT))
    return names


sc = declared(os.path.join(ROOT, 'source', 'sc'))
platform = collections.defaultdict(set)
for part in ('rtl', 'ui', 'vclcompat', 'data', 'net', 'design', 'ToolsAPI'):
    for k, v in declared(os.path.join(ROOT, 'source', part)).items():
        platform[k] |= v
renamed = {k: k[0] + k[3:] for k in sc if re.match(r'^[tie]sc[a-z0-9]', k)}
inside, outside = [], []
for old, new in sorted(renamed.items()):
    if new in sc:
        inside.append((old, new, sorted(sc[new])[:2]))
    if new in platform:
        outside.append((old, new, sorted(platform[new])[:3]))
print('renamed=%d  clash-with-SC=%d  clash-with-platform=%d' % (len(renamed), len(inside), len(outside)))
print('\n-- with the platform')
for o, n, w in outside:
    print('%-32s %-28s %s' % (o, n, ' '.join(w)))
print('\n-- inside SC')
for o, n, w in inside:
    print('%-32s %-28s %s' % (o, n, ' '.join(w)))
