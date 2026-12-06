"""Lists the TSC/ISC/ESC names left and whether dropping 'SC' collides with a name declared in the tree."""
import re
from collections import Counter
from merge_lib import *

NAME = re.compile(r'\b([TIE])SC([A-Z]\w*)')
DECL = re.compile(r'^\s*([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*=\s*(?:class|record|interface|\(|set of|reference|procedure|function|type|packed|[A-Za-z_][\w.]*\s*;)', re.M)
skip = ('Vcl.Style.pas',)

uses = Counter()
declared = set()
for p in tree_files():
    if p.suffix.lower() not in ('.pas', '.inc', '.dpr', '.pp'):
        continue
    t, _ = read(p)
    for m in DECL.finditer(t):
        declared.add(m.group(1).lower())
    if any(s in p.name for s in skip) or 'win32' in p.parts:
        continue
    for m in NAME.finditer(t):
        if m.group(0).startswith('ESCAPE'):
            continue
        uses[m.group(0)] += 1

for name, n in uses.most_common():
    new = name[0] + name[3:]
    clash = new.lower() in declared
    print(f'{n:4} {name} -> {new}{"  CLASH" if clash else ""}')
