r"""Step 1 of the UI unification (docs\design\vcl-unification.md): every unit whose plan (plan.py) is one source
unit under a new name gets that name - its file (and the files named after it: .dfm, .inc, .res, .rc) and
every text that names it: sources, packages, language files, tools, tests, samples. Merged units wait for
step 2.

A name with SC or UI. at its head is replaced wherever it stands as a whole dotted name (as spelled, case
kept: scValue is an enum's member, not the unit SCValue); TextEditor.* is a word of its own too (variables,
the folder TextEditor), so only in Pascal's unit headers, uses and contains lists and string literals, in
language keys and as a file name (TextEditor.Types.pas).

    python -I tools\vclport\rename_units.py            what would change
    python -I tools\vclport\rename_units.py --apply    change the files and rename them (git mv)
"""
import io, os, re, subprocess, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import plan

ROOT = plan.SOURCE.parent
TEXT = ('.pas', '.pp', '.inc', '.dpr', '.dpk', '.lpr', '.dfm', '.form', '.lang', '.json', '.css', '.py', '.ps1',
        '.cfg', '.txt', '.rc', '.md')
SKIP_DIRS = {'docs', 'vclport', 'screname', 'out', 'lib', 'bin', 'third_party', '.git', 'fpc', 'node_modules', '__pycache__'}
TOKEN = re.compile(r'(?<![\w.])[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*')


def mapping():
    units, result = plan.plan()
    return units, {ms[0]: t for t, ms in result.items() if len(ms) == 1 and ms[0] != t}


def read(path):
    with io.open(path, 'rb') as f:
        bom = f.read(3) == bytes([0xEF, 0xBB, 0xBF])
    # utf-8-sig only where the file has a BOM: writing back would add one to every other file
    for enc in (('utf-8-sig',) if bom else ('utf-8',)) + ('cp949', 'latin-1'):
        try:
            with io.open(path, encoding=enc, newline='') as f:
                return f.read(), enc
        except UnicodeDecodeError:
            pass
    return None, None


def swap_token(token, names, free):
    """the longest head of a dotted name that is a unit in names -> its new name; free: SC/UI names only"""
    parts = token.split('.')
    for n in range(len(parts), 0, -1):
        head = '.'.join(parts[:n])
        new = names.get(head)
        if new and (free or not head.startswith('TextEditor')):
            return new + token[len(head):]
    return None


def convert(path, text, names):
    count = [0]
    low = path.lower()

    def everywhere(m, free=False):
        new = swap_token(m.group(0), names, free)
        if new is None:
            return m.group(0)
        count[0] += 1
        return new

    text = TOKEN.sub(everywhere, text)
    if low.endswith(('.pas', '.pp', '.inc', '.dpr', '.dpk', '.lpr')):
        def in_list(m):
            return m.group(1) + TOKEN.sub(lambda t: everywhere(t, True), m.group(2))
        text = re.sub(r'(\b(?:unit|uses|contains)\b)([^;]*;)', in_list, text, flags=re.I)
        text = re.sub(r"'([\w.]+)'", lambda m: "'%s'" % (swap_token(m.group(1), names, True) or m.group(1))
                      if m.group(1) in names or '.' in m.group(1) else m.group(0), text)
    if low.endswith('.lang'):
        text = re.sub(r'^([\w.]+)(?==)', lambda m: everywhere(m, True), text, flags=re.M)
    # a file name: TextEditor.Types.pas, TextEditor.Consts in a path
    text = re.sub(r'(?<![\w.])(TextEditor(?:\.\w+)*)(?=\.(?:pas|dfm|res|rc|inc)\b)',
                  lambda m: everywhere(m, True), text)
    return text, count[0]


def files():
    for base, dirs, names in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d.lower() not in SKIP_DIRS and not d.startswith('.')]
        for f in names:
            if f.lower().endswith(TEXT):
                yield os.path.join(base, f)


def main():
    apply = '--apply' in sys.argv
    units, names = mapping()
    changed = hits = 0
    for path in files():
        text, enc = read(path)
        if text is None:
            continue
        result, count = convert(path, text, names)
        if result != text:
            changed += 1
            hits += count
            if apply:
                with io.open(path, 'w', encoding=enc, newline='') as f:
                    f.write(result)
    moves = []
    for folder in ['vcl', 'system', 'net', 'data']:
        for p in sorted((plan.SOURCE / folder).rglob('*')):
            if p.is_file():
                stem = p.name
                for ext in ('.pas', '.dfm', '.res', '.rc', '.inc'):
                    if stem.endswith(ext):
                        new = swap_token(stem[:-len(ext)], names, True)
                        if new and new != stem[:-len(ext)]:
                            moves.append((p, p.with_name(new + ext)))
    print('units %d, files changed %d, replacements %d, files renamed %d%s' % (len(names), changed, hits, len(moves),
          '' if apply else ' (dry run)'))
    if apply:
        for old, new in moves:
            subprocess.run(['git', 'mv', str(old), str(new)], cwd=ROOT, check=True)


if __name__ == '__main__':
    main()
