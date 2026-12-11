r"""Drop a unit named twice in a uses clause (SC's SCBase and Delphi's Vcl.Controls are one unit on the platform).
One unit per line, as SC writes its uses clauses: the later line goes; if it ended the clause, the line before it
does.

  python -I tools\chartport\dedupe_uses.py <files>
"""
import re
import sys

ITEM = re.compile(r'^(\s*)([A-Za-z_][\w.]*)\s*([,;])(.*)$')


def dedupe(text):
    lines = text.split('\n')
    out = []
    in_uses = False
    seen = set()
    changed = False
    for line in lines:
        bare = line.strip()
        if re.match(r'uses\b', bare, re.I) and not in_uses:
            in_uses = True
            seen = set()
            out.append(line)
            continue
        if in_uses:
            m = ITEM.match(line)
            if m:
                name = m.group(2).lower()
                if name in seen:
                    changed = True
                    if m.group(3) == ';':
                        # the clause ends here: the last kept item ends it
                        for k in range(len(out) - 1, -1, -1):
                            km = ITEM.match(out[k])
                            if km:
                                out[k] = km.group(1) + km.group(2) + ';' + km.group(4)
                                break
                        in_uses = False
                    continue
                seen.add(name)
                if m.group(3) == ';':
                    in_uses = False
        out.append(line)
    return '\n'.join(out), changed


for path in sys.argv[1:]:
    raw = open(path, 'rb').read()
    bom = raw.startswith(b'\xef\xbb\xbf')
    text = raw.decode('utf-8-sig')
    nl = '\r\n' if '\r\n' in text else '\n'
    new, changed = dedupe(text.replace('\r\n', '\n'))
    if changed:
        open(path, 'wb').write((b'\xef\xbb\xbf' if bom else b'') + new.replace('\n', nl).encode('utf-8'))
        print('deduped', path)
