r"""Step 2 of the UI unification (docs\design\vcl-unification.md): the units plan.py puts under one name become
that one unit.

The merged unit: the members in the order of their uses (a member before the ones that use it), one interface
(the members' interface uses together, less the members; then each member's interface part), one
implementation (likewise), the initialization and finalization parts in the same order. It stands where the
member of the target's name was, or else the first member. Every other text naming a member names the target
instead: uses lists (a name once per list, and not again in the implementation's if the interface has it),
qualified names (SCSvg.TSvgDocument), language keys (SCSvg.SFoo=), packages, tools, tests.

    python -I tools\vclport\merge_units.py Vcl.Svg Vcl.Mask ...           what would happen
    python -I tools\vclport\merge_units.py --apply Vcl.Svg Vcl.Mask ...   do it (git mv / git rm)
"""
import io, os, re, subprocess, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import plan
import rename_units

ROOT = plan.SOURCE.parent


def scan(text):
    """(kind, start, end) of the code tokens outside comments and strings: words, and ';' '.' ','"""
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == '{':
            j = text.find('}', i)
            i = n if j < 0 else j + 1
        elif text.startswith('(*', i):
            j = text.find('*)', i + 2)
            i = n if j < 0 else j + 2
        elif text.startswith('//', i):
            j = text.find('\n', i)
            i = n if j < 0 else j
        elif c == "'":
            j = i + 1
            while j < n:
                if text[j] == "'":
                    if j + 1 < n and text[j + 1] == "'":
                        j += 2
                        continue
                    break
                j += 1
            i = j + 1
        elif c.isalpha() or c == '_':
            j = i
            while j < n and (text[j].isalnum() or text[j] == '_' or
                             (text[j] == '.' and j + 1 < n and (text[j + 1].isalpha() or text[j + 1] == '_'))):
                j += 1
            yield 'word', i, j
            i = j
        elif c in ';,.':
            yield c, i, i + 1
            i += 1
        else:
            i += 1


def parse(text):
    """the parts of a unit: head (up to interface), intf_uses, intf, impl_uses, impl, init, fin"""
    words = [(k, s, e, text[s:e].lower()) for k, s, e in scan(text)]
    pos = {}
    for idx, (k, s, e, w) in enumerate(words):
        if k == 'word' and w in ('interface', 'implementation', 'initialization', 'finalization') and w not in pos:
            if w == 'interface' and idx > 0 and words[idx - 1][0] == 'word' and words[idx - 1][3] != 'unit' \
                    and text[words[idx - 1][2]:s].strip() == '=':
                continue
            pos[w] = (idx, s, e)
    end = max(s for k, s, e, w in words if w == 'end')
    if 'interface' not in pos or 'implementation' not in pos:
        raise ValueError('not a unit')

    def uses_after(idx, stop):
        """the uses list right after word idx: (items as text, the offset where the rest starts)"""
        k, s, e, w = words[idx + 1] if idx + 1 < len(words) else (None, 0, 0, '')
        start = words[idx][2]
        if w != 'uses':
            return [], start
        items, j, item_start = [], idx + 2, e
        while j < len(words) and words[j][0] != ';':
            if words[j][0] == ',':
                items.append(text[item_start:words[j][1]])
                item_start = words[j][2]
            j += 1
        items.append(text[item_start:words[j][1]])
        return [x.strip() for x in items if x.strip()], words[j][2]

    i_idx = pos['interface'][0]
    m_idx = pos['implementation'][0]
    intf_uses, intf_start = uses_after(i_idx, m_idx)
    impl_uses, impl_start = uses_after(m_idx, None)
    impl_end = min([pos[k][1] for k in ('initialization', 'finalization') if k in pos] + [end])
    init = fin = ''
    if 'initialization' in pos:
        init = text[pos['initialization'][2]:pos['finalization'][1] if 'finalization' in pos else end]
    if 'finalization' in pos:
        fin = text[pos['finalization'][2]:end]
    unit_word = next(i for i, x in enumerate(words) if x[3] == 'unit')
    head_end = words[unit_word + 2][2]           # after 'unit X;'
    return {
        'pre': text[:words[unit_word][1]],      # comments before 'unit'
        'head': text[head_end:pos['interface'][1]],
        'intf_uses': intf_uses, 'intf': text[intf_start:pos['implementation'][1]],
        'impl_uses': impl_uses, 'impl': text[impl_start:impl_end],
        'init': init, 'fin': fin,
    }


def uses_name(item):
    """the unit a uses item names, as the compiler finds it: Windows and Winapi.Windows are one (platform.cfg's
    -FN Winapi, System.Win, System, Data)"""
    w = re.sub(r'\{[^}]*\}|\(\*.*?\*\)|//[^\n]*', ' ', item, flags=re.S).split()
    if not w:
        return ''
    name = (w[1] if w[0].lower() == 'export' and len(w) > 1 else w[0]).lower()
    if '.' in name:
        return name
    # a bare name: the unit the default namespaces find, in their order (Winapi.WinRT and System.Win.WinRT are two)
    for space in ('winapi.', 'system.win.', 'system.', 'data.'):
        if space + name in unit_names():
            return space + name
    return name


_UNITS = set()


def unit_names():
    if not _UNITS:
        _UNITS.update(p.stem.lower() for p in plan.SOURCE.rglob('*.pas'))
        _UNITS.update(p.stem.lower() for p in plan.SOURCE.rglob('*.pp'))
    return _UNITS


def order(members, parts):
    """the members, a used one before its users (interface uses first, then all)"""
    low = {m.lower(): m for m in members}
    deps = {m: {low[uses_name(u)] for u in parts[m]['intf_uses'] + parts[m]['impl_uses']
                if uses_name(u) in low and low[uses_name(u)] != m} for m in members}
    strict = {m: {low[uses_name(u)] for u in parts[m]['intf_uses'] if uses_name(u) in low} for m in members}
    done, out = set(), []
    while len(out) < len(members):
        ready = [m for m in members if m not in done and deps[m] <= done] or \
                [m for m in members if m not in done and strict[m] <= done]
        if not ready:
            raise ValueError('interface cycle among ' + ' '.join(members))
        out.append(ready[0])
        done.add(ready[0])
    return out


def union(lists, skip):
    seen, out = set(skip), []
    for items in lists:
        for item in items:
            name = uses_name(item)
            if name and name not in seen:
                seen.add(name)
                out.append(item)
    return out


def uses_text(items):
    if not items:
        return ''
    return "\n{$REGION 'uses'}\nuses\n  " + ',\n  '.join(items) + ';\n{$ENDREGION}\n'


def unregion(text, at_end):
    """a member's own {$REGION 'uses'} (at the end of what comes before its uses) or {$ENDREGION} (right after)"""
    if at_end:
        return re.sub(r"\{\$REGION\s+'uses'\}\s*$", '', text, flags=re.I)
    return re.sub(r"^\s*\{\$ENDREGION\}", '', text, flags=re.I)


def merge(target, members, units):
    texts = {m: rename_units.read(str(units[m]))[0] for m in members}
    parts = {m: parse(texts[m]) for m in members}
    for p in parts.values():
        p['head'] = unregion(p['head'], True)
        p['intf'] = unregion(unregion(p['intf'], False), True)     # the implementation's region opens at its end
        p['impl'] = unregion(p['impl'], False)
    members = order(members, parts)
    skip = {m.lower() for m in members} | {target.lower()}
    intf_uses = union([parts[m]['intf_uses'] for m in members], skip)
    impl_uses = union([parts[m]['impl_uses'] for m in members], skip | {uses_name(u) for u in intf_uses})
    first = parts[members[0]]
    out = [first['pre'].rstrip() + '\n' if first['pre'].strip() else '',
           'unit %s;\n' % target,
           '\n{ merged (tools\\vclport\\merge_units.py): %s }\n' % ', '.join(members)]
    heads = []
    for m in members:
        h = parts[m]['head'].strip()
        if h and h not in heads:
            heads.append(h)
    out.append('\n'.join(heads) + '\n\ninterface\n' + uses_text(intf_uses))
    for m in members:
        out.append('\n{ ---- %s ---- }\n%s' % (m, parts[m]['intf'].strip('\n') + '\n'))
    out.append('\nimplementation\n' + uses_text(impl_uses))
    for m in members:
        out.append('\n{ ---- %s ---- }\n%s' % (m, parts[m]['impl'].strip('\n') + '\n'))
    inits = [(m, parts[m]['init']) for m in members if parts[m]['init'].strip()]
    fins = [(m, parts[m]['fin']) for m in members if parts[m]['fin'].strip()]
    if inits or fins:
        out.append('\ninitialization\n')
        for m, body in inits:
            out.append('  { %s }\n%s\n' % (m, body.strip('\n')))
    if fins:
        out.append('\nfinalization\n')
        # the reverse order: what came up last goes down first
        for m, body in reversed(fins):
            out.append('  { %s }\n%s\n' % (m, body.strip('\n')))
    out.append('\nend.\n')
    return ''.join(out), members


def fix_uses(text, names, package=False):
    """a uses list: members -> target, each name once, and not in the implementation's if the interface has it"""
    # the code's own tokens (scan skips comments, directives and strings: {$REGION 'uses'} is not a list)
    tokens = list(scan(text))
    edits, seen_intf, in_impl, i = [], set(), False, 0
    while i < len(tokens):
        kind, s, e = tokens[i]
        word = text[s:e].lower() if kind == 'word' else ''
        if word == 'implementation':
            in_impl = True
        # a list: uses (not .Uses), contains in a package (not .Contains(...))
        after_dot = i > 0 and tokens[i - 1][0] == '.' and tokens[i - 1][2] == s
        if word not in ('uses', 'contains') or after_dot or (word == 'contains' and not package):
            i += 1
            continue
        items, item_start, j = [], e, i + 1
        while j < len(tokens) and tokens[j][0] != ';':
            if tokens[j][0] == ',':
                items.append(text[item_start:tokens[j][1]])
                item_start = tokens[j][2]
            j += 1
        if j >= len(tokens):
            break
        items.append(text[item_start:tokens[j][1]])
        out, seen = [], set()
        for item in items:
            name = uses_name(item)
            if name and (name in seen or (in_impl and name in seen_intf)):
                continue
            seen.add(name)
            out.append(item)
        if not in_impl:
            seen_intf.update(seen)
        if len(out) != len(items):
            edits.append((s, tokens[j][2], (text[s:e] + ','.join(out) + ';') if out else ''))
        i = j + 1
    for s, e, new in reversed(edits):
        text = text[:s] + new + text[e:]
    return text


def restore_markers(home, target, ordered):
    """the renaming above made the members' names in the merged unit's own comments the target's: back"""
    text, enc = rename_units.read(str(home))
    text = re.sub(r'\{ merged \(tools\\vclport\\merge_units\.py\): [^}]*\}',
                  lambda m: '{ merged (tools\\vclport\\merge_units.py): %s }' % ', '.join(ordered), text, count=1)
    for section in ('intf', 'impl'):
        names = iter(ordered)
        text = re.sub(r'\{ ---- ' + re.escape(target) + r' ---- \}',
                      lambda m: '{ ---- %s ---- }' % next(names, target), text, count=len(ordered))
    with io.open(home, 'w', encoding=enc, newline='') as f:
        f.write(text)


def main():
    apply = '--apply' in sys.argv
    targets = [a for a in sys.argv[1:] if not a.startswith('--')]
    units, result = plan.plan()
    names = {}
    merged = {}
    for target in targets:
        members = result[target]
        if len(members) < 2:
            print(target, 'has one unit')
            continue
        text, ordered = merge(target, members, units)
        home = units[target] if target in members else units[ordered[0]].with_name(target + '.pas')
        merged[target] = (text, ordered, home)
        for m in members:
            if m != target:
                names[m] = target
        print('%-22s <- %s  (%s, %d lines)' % (target, ' '.join(ordered), home.relative_to(ROOT), text.count('\n')))
    if not apply:
        return
    for target, (text, ordered, home) in merged.items():
        enc = rename_units.read(str(units[ordered[0]]))[1]
        for m in ordered:
            if units[m] != home:
                subprocess.run(['git', 'rm', '-q', str(units[m])], cwd=ROOT, check=True)
        with io.open(home, 'w', encoding=enc, newline='') as f:
            f.write(text)
        subprocess.run(['git', 'add', str(home)], cwd=ROOT, check=True)
    # every other text: member -> target (rename_units' rules), then the uses lists once each
    changed = 0
    for path in rename_units.files():
        text, enc = rename_units.read(path)
        if text is None:
            continue
        result_text, count = rename_units.convert(path, text, names)
        if path.lower().endswith(('.pas', '.pp', '.inc', '.dpr', '.dpk', '.lpr')) and result_text != text:
            result_text = fix_uses(result_text, names, path.lower().endswith('.dpk'))
        if result_text != text:
            changed += 1
            with io.open(path, 'w', encoding=enc, newline='') as f:
                f.write(result_text)
    print('files changed', changed)
    for target, (text, ordered, home) in merged.items():
        restore_markers(home, target, ordered)
    # a merged unit is in one package: the lowest that names it
    layers = ['ui', 'sc', 'controls', 'data', 'sceditor', 'scextra']
    dpks = sorted(plan.SOURCE.rglob('*.dpk'), key=lambda d: layers.index(d.stem) if d.stem in layers else 99)
    targets_low = {t.lower() for t in merged}
    placed = set()

    def keep_first(m):
        keep = []
        for item in m.group(2)[:-1].split(','):
            name = uses_name(item)
            if name in targets_low:
                if name in placed:
                    continue
                placed.add(name)
            keep.append(item)
        return m.group(1) + ','.join(keep) + ';'
    for dpk in dpks:
        text, enc = rename_units.read(str(dpk))
        new = re.sub(r'(\bcontains\b)([^;]*;)', keep_first, text, flags=re.I)
        if new != text:
            with io.open(dpk, 'w', encoding=enc, newline='') as f:
                f.write(new)


if __name__ == '__main__':
    main()
