r"""Drop 'SC' from the names of the SC controls (docs\design\standard-controls.md): T + SC + ButtonGroup -> TButtonGroup,
ESCFoo -> EFoo, for every type declared in source\sc\controls whose new name is free - not declared by the
platform (rtl, ui, vclcompat, data, net, design, ToolsAPI) nor elsewhere in SC. The rest keep 'SC' for now:
the platform's own controls of the same name (UI.StdCtrls' TButton...) go when SC's controls move onto
UI.Controls, the form classes merge with the base then, and the utilities that duplicate the RTL are
merged with it (listed by collisions.py). Interfaces (ISC*) keep their names (IAccessible is MSAA's).

Every text file of the platform that names them changes with them: sources, form files, language files,
style sheets, tests, samples, tools. Whole words only, any case (Pascal), the new spelling as declared.

  python tools\screname\rename.py            what would change (counts, the map in tools\screname\rename-map.txt)
  python tools\screname\rename.py --apply    change the files
  python tools\screname\rename.py --only TSCMenuItem,TSCPopupMenu [--apply]
      just these, even where the new name is taken (decided for them: Vcl.Menus' TMenuItem and TPopupMenu
      were removed since - the menus are Vcl.Bar's); the map file is left as it is
"""
import argparse, io, os, re, collections, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
SRC = os.path.join(ROOT, 'source')
DECL = re.compile(r'^\s*([TIEP]\w+)\s*(?:<[^>]*>)?\s*=\s*(?:packed\s+)?'
                  r'(class|interface|record|\(|set\b|type\b|array|procedure|function|reference|\^|[\w.<>, ]+\s*;)',
                  re.I | re.M)
TEXT = ('.pas', '.pp', '.inc', '.dpr', '.dpk', '.lpr', '.dfm', '.form', '.lang', '.json', '.css', '.py', '.ps1',
        '.cfg', '.txt')
# tools\screname: this tool and its map, which name both spellings
SKIP_DIRS = {'screname', 'out', 'lib', 'bin', 'third_party', '.git', 'fpc', 'win32', 'node_modules', '__pycache__'}
# Delphi's own form and frame classes are the base's; SC's merge with them when the base moves
KEEP = {'tscform', 'tsccustomform', 'tscformclass', 'tscframe'}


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


def declared(folder):
    names = collections.defaultdict(set)
    for base, dirs, files in os.walk(folder):
        dirs[:] = [d for d in dirs if d.lower() not in ('lang', 'highlighters', 'res')]
        for f in files:
            if f.lower().endswith(('.pas', '.pp', '.inc')):
                text, _ = read(os.path.join(base, f))
                for m in DECL.finditer(text or ''):
                    names[m.group(1).lower()].add(m.group(1))
    return names


def build_map(only=None):
    if only:
        return {old.lower(): old[0] + old[3:] for old in only}, []
    # 2026-12-06: every type of the platform's source (the folders now: vcl, system, net, data, ide, ToolsAPI ...),
    # T/E/I/P, but the Windows bindings' (source\rtl\win32: SCACTION ... are the SDK's names)
    controls = collections.defaultdict(set)
    taken = collections.defaultdict(set)
    bindings = os.path.normcase(os.path.join(SRC, 'rtl', 'win32'))
    for base, dirs, names in os.walk(SRC):
        dirs[:] = [d for d in dirs if d.lower() not in ('lang', 'highlighters', 'res')]
        in_bindings = os.path.normcase(base).startswith(bindings)
        for f in names:
            if f.lower().endswith(('.pas', '.pp', '.inc')):
                text, _ = read(os.path.join(base, f))
                for m in DECL.finditer(text or ''):
                    (taken if in_bindings else controls)[m.group(1).lower()].add(m.group(1))
    sc_all = controls
    mapping, kept = {}, []
    for low, spellings in sorted(controls.items()):
        # the prefix as spelled: TSCFoo or TScFoo (TScMermaid...) - not TScrollBar, TScheduler or an enum's tsCard
        # (case-blind, a first run took those for prefixed: TScrollViewportAccess became TrollViewportAccess)
        old = sorted(spellings)[0]
        if not re.match(r'^[TEIP]S[Cc][A-Z0-9]', old) or low in KEEP or low in taken:
            continue
        new = old[0] + old[3:]
        if new.lower() in taken or new.lower() in sc_all:
            kept.append((old, new))
            continue
        mapping[low] = new
    # two old names onto one new
    seen = collections.Counter(v.lower() for v in mapping.values())
    for low in [k for k, v in mapping.items() if seen[v.lower()] > 1]:
        kept.append((low, mapping.pop(low)))
    return mapping, kept


def files():
    for base, dirs, names in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d.lower() not in SKIP_DIRS and not d.startswith('.')]
        for f in names:
            if f.lower().endswith(TEXT) and f != 'rename-map.txt':
                yield os.path.join(base, f)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--apply', action='store_true')
    ap.add_argument('--only', default='', help='comma-separated old names: just these')
    args = ap.parse_args()
    only = [name.strip() for name in args.only.split(',') if name.strip()]
    mapping, kept = build_map(only)
    if not only:
        with io.open(os.path.join(HERE, 'rename-map.txt'), 'w', encoding='utf-8') as out:
            out.write('# old -> new (tools\\screname\\rename.py)\n')
            for low in sorted(mapping):
                out.write('%s\t%s\n' % (low, mapping[low]))
            out.write('# kept (the new name is taken)\n')
            for old, new in kept:
                out.write('# %s\t%s\n' % (old, new))
    word = re.compile(r'\b([TEIP]SC\w+)\b', re.I)
    changed, hits = 0, 0
    for path in files():
        text, enc = read(path)
        if text is None or not word.search(text):
            continue
        count = [0]

        def swap(m):
            new = mapping.get(m.group(1).lower())
            if new is None:
                return m.group(1)
            count[0] += 1
            return new
        result = word.sub(swap, text)
        # a style sheet's type selectors are class names without the T (SCBevel { ... } -> Bevel { ... })
        if path.lower().endswith('.css'):
            def swap_selector(m):
                new = mapping.get('t' + m.group(1).lower())
                if new is None:
                    return m.group(0)
                count[0] += 1
                return new[1:]
            result = re.sub(r'(SC\w+)', swap_selector, result)
        if count[0]:
            changed += 1
            hits += count[0]
            if args.apply:
                with io.open(path, 'w', encoding=enc, newline='') as f:
                    f.write(result)
    print('map=%d kept=%d files=%d replacements=%d%s' % (len(mapping), len(kept), changed, hits,
                                                           '' if args.apply else ' (dry run)'))


if __name__ == '__main__':
    main()
