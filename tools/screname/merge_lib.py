"""Helpers for the TSC -> Delphi merges (2026-12-06): word renames over the tree,
declaration removal and exact edits. Used by the merge-*.py steps."""
import re
from pathlib import Path

ROOT = Path(r'E:/ide/platform')
EXT = ('.pas', '.pp', '.inc', '.dpr', '.dpk', '.dfm', '.lang', '.json', '.css', '.py', '.ps1', '.md', '.txt')
SKIP_PARTS = ('out', '__pycache__', 'win32', 'node_modules', '.git')


def read(p):
    raw = p.read_bytes()
    bom = raw[:3] == b'\xef\xbb\xbf'
    return raw[3 if bom else 0:].decode('utf-8'), bom


def write(p, text, bom):
    p.write_bytes((b'\xef\xbb\xbf' if bom else b'') + text.encode('utf-8'))


def tree_files():
    for d in ('source', 'samples', 'tests', 'tools'):
        for p in (ROOT / d).rglob('*'):
            if not p.is_file() or p.suffix.lower() not in EXT:
                continue
            if any(x in p.parts for x in SKIP_PARTS) or p.name.startswith(('rename-', 'merge')):
                continue
            yield p


def rename_words(mapping):
    """whole-word, case-insensitive renames over the tree; returns (files, places)"""
    low = {k.lower(): v for k, v in mapping.items()}
    word = re.compile(r'\b(' + '|'.join(re.escape(k) for k in sorted(mapping, key=len, reverse=True)) + r')\b', re.I)
    nf = nh = 0
    for p in tree_files():
        try:
            t, bom = read(p)
        except UnicodeDecodeError:
            continue
        count = [0]

        def sub(m):
            count[0] += 1
            return low[m.group(1).lower()]
        t2 = word.sub(sub, t)
        if count[0]:
            write(p, t2, bom)
            nf += 1
            nh += count[0]
    return nf, nh


def unit(name):
    hits = [p for p in (ROOT / 'source').rglob(name + '.pas') if 'win32' not in p.parts]
    assert len(hits) == 1, (name, hits)
    return hits[0]


def drop_decl(unit_name, type_name):
    """removes '  TName = ( ... );' or '  TName = record/class ... end;' with the /// lines above it"""
    p = unit(unit_name)
    t, bom = read(p)
    m = re.search(r'((?:^  ///[^\n]*\r?\n)*)^  ' + re.escape(type_name) + r'\s*=\s*', t, re.M)
    assert m, (unit_name, type_name)
    rest = t[m.end():]
    if rest.startswith('('):
        end = rest.index(');') + 2
    elif re.match(r'(set of|class of)\b', rest) or re.match(r'[\w.]+;', rest):
        end = rest.index(';') + 1
    else:
        e = re.search(r'^  end;', rest, re.M)
        end = e.end()
    stop = m.end() + end
    for _ in range(2):  # the line's end and one blank line after it
        nl = re.match(r'[ \t]*\r?\n', t[stop:])
        if nl:
            stop += nl.end()
    write(p, t[:m.start()] + t[stop:], bom)


def edit(rel_or_unit, pairs, count=1):
    p = unit(rel_or_unit) if '/' not in rel_or_unit else ROOT / rel_or_unit
    t, bom = read(p)
    nl = '\r\n' if '\r\n' in t else '\n'
    t = t.replace('\r\n', '\n')
    for a, b in pairs:
        n = t.count(a)
        assert n == count or (count is None and n), (str(p), a[:60], n)
        t = t.replace(a, b)
    write(p, t.replace('\n', nl), bom)


def add_uses(unit_name, after, new):
    """adds 'new,' to the interface uses after the line holding 'after'"""
    p = unit(unit_name)
    t, bom = read(p)
    if re.search(r'^\s*' + re.escape(new) + r'\s*[,;]', t, re.M):
        return
    nl = '\r\n' if '\r\n' in t else '\n'
    m = re.search(r'^(\s*)' + re.escape(after) + r'([,;])', t, re.M)
    assert m, (unit_name, after)
    if m.group(2) == ',':
        ins = m.group(0) + nl + m.group(1) + new + ','
    else:
        ins = m.group(1) + after + ',' + nl + m.group(1) + new + ';'
    write(p, t[:m.start()] + ins + t[m.end():], bom)
