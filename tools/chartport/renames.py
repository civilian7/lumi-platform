r"""The names SC's units took on the platform, read off the sources: each SC unit the chart uses beside the platform
unit it became (tools\chartport\port.py OTHER_UNITS), aligned token by token - where one identifier stands for
another, that is its new name (TSCColor -> TColorArgb, sclRed -> argbRed, staLeft -> ...).

  python -I tools\chartport\renames.py        the pairs, and the ones that disagree

Why: dropping "SC" from a name finds a platform name that may be another type (TSCColor -> TColor is System.UITypes'
colour, not the ARGB record).
"""
import difflib
import io
import os
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import port  # noqa: E402

SC = Path(os.environ.get('SC_SOURCE', 'SmartWorks')) / 'Component'   # SC_SOURCE: SC's checkout
TOKEN = re.compile(r"[A-Za-z_]\w*|'(?:[^']|'')*'|\S")


def find_sc(unit):
    for base in ('controls/src', 'core/src', 'script/src', 'graphics/src'):
        p = SC / base / f'{unit}.pas'
        if p.exists():
            return p
    return None


def find_platform(unit):
    for p in (port.SOURCE).rglob(f'{unit}.pas'):
        return p
    return None


def tokens(path):
    text = io.open(path, encoding='utf-8-sig', errors='replace').read()
    text = re.sub(r'//[^\n]*|\{[^}]*\}|\(\*.*?\*\)', ' ', text, flags=re.S)
    return [t for t in TOKEN.findall(text)]


def pairs():
    votes = defaultdict(Counter)
    for sc_unit, platform_unit in port.OTHER_UNITS.items():
        a, b = find_sc(sc_unit), find_platform(platform_unit)
        if not a or not b:
            continue
        ta, tb = tokens(a), tokens(b)
        matcher = difflib.SequenceMatcher(None, ta, tb, autojunk=False)
        for op, i1, i2, j1, j2 in matcher.get_opcodes():
            if op == 'replace' and i2 - i1 == j2 - j1:
                for x, y in zip(ta[i1:i2], tb[j1:j2]):
                    if re.match(r'[A-Za-z_]\w*$', x) and re.match(r'[A-Za-z_]\w*$', y) and x != y:
                        votes[x][y] += 1
    return {old: c.most_common(1)[0][0] for old, c in votes.items()}, votes


if __name__ == '__main__':
    result, votes = pairs()
    for old in sorted(result):
        others = '' if len(votes[old]) == 1 else f'   (also {dict(votes[old])})'
        print(f'{old:40} {result[old]}{others}')
