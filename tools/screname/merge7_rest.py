"""TSC merge step 7 (2026-12-06): the SC prefix off the names that are left (pivot, barcode, update,
Excel links, comments naming old classes). Where dropping 'SC' would collide: the caption bar's button
-> TCaptionBarButton(Kind) (Vcl.Base.Forms has TCaptionButton), the update shell's package services
-> IAppPackageServices (Ide.ToolsApi has IPackageServices). TSCStyle/TSCStyleState wait for the style merge."""
import re
from merge_lib import *

KEEP = {'TSCStyle', 'TSCStyleState'}
OVERRIDE = {'TSCCaptionButton': 'TCaptionBarButton', 'TSCCaptionButtonKind': 'TCaptionBarButtonKind',
            'ISCPackageServices': 'IAppPackageServices'}
NAME = re.compile(r'(?<![A-Za-z0-9_])([TIE])SC([A-Z][A-Za-z0-9_]*)')

nf = nh = 0
for p in tree_files():
    if 'win32' in p.parts or 'tools' in p.relative_to(ROOT).parts[:1]:
        continue
    try:
        t, bom = read(p)
    except UnicodeDecodeError:
        continue
    count = [0]

    def sub(m):
        name = m.group(0)
        if name in KEEP or name.startswith('ESCAPE'):
            return name
        count[0] += 1
        return OVERRIDE.get(name, m.group(1) + m.group(2))
    t2 = NAME.sub(sub, t)
    if count[0]:
        write(p, t2, bom)
        nf += 1
        nh += count[0]
print(nf, nh)
