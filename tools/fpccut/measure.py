r"""Measure what our code takes from FPC's Windows bindings that Win32.* does not declare.

Names declared by FPC's windows/messages/winunits-base (from source\rtl\fpc\manifest.txt), minus the names
Win32.* declares, intersected with the identifiers our sources use (comments and strings stripped).
Prints the missing names by use count, grouped by kind (function, type, const), and writes a JSON report.

  python tools/fpccut/measure.py [--json out/fpccut/missing.json]
"""
import json, re, sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'source'
FPC = SRC / 'rtl' / 'fpc'
FPC_UNITS = {'windows', 'messages', 'activex', 'comconst', 'commctrl', 'commdlg', 'comobj', 'dwmapi', 'multimon',
             'ole2', 'shellapi', 'shlobj', 'tlhelp32', 'uxtheme', 'winspool', 'acclctrl', 'accctrl', 'aclapi',
             'iphlpapi', 'iptypes', 'winsock2', 'mmsystem', 'imagehlp', 'psapi', 'richedit', 'wininet', 'shfolder',
             'urlmon', 'jwawintype', 'windirs', 'wincrypt', 'winver', 'oleserver', 'shlwapi', 'activexcontainer'}
OUR_DIRS = ['ui', 'sc', 'ide', 'design', 'vclcompat', 'idectrls', 'insight', 'net', 'testing', 'ToolsAPI', 'dbrtl',
            'rtl/winapi']

DECL = re.compile(r'^\s*(?:(function|procedure)\s+([A-Za-z_]\w*)|([A-Za-z_]\w*)\s*(?:=|:\s*[A-Za-z_]\w*\s*=))', re.M)
IDENT = re.compile(r'[A-Za-z_]\w*')
COMMENTS = re.compile(r'\{[^}]*\}|\(\*.*?\*\)|//[^\n]*', re.S)
STRINGS = re.compile(r"'(?:[^'\n]|'')*'")
KEYWORDS = set('''and array as asm begin case class const constructor destructor div do downto else end except exports
file finalization finally for function goto if implementation in inherited initialization inline interface is label
library mod nil not object of or out packed procedure program property raise record repeat resourcestring set shl shr
string then threadvar to try type unit until uses var while with xor result true false self exit break continue
external stdcall cdecl overload name index default read write absolute'''.split())


def strip(text):
    return STRINGS.sub("''", COMMENTS.sub(' ', text))


def kind_of(match):
    if match.group(1):
        return 'routine'
    return 'name'


def declared(paths):
    names = {}
    for path in paths:
        try:
            text = strip(path.read_text(encoding='utf-8', errors='replace'))
        except OSError:
            continue
        for match in DECL.finditer(text):
            name = (match.group(2) or match.group(3)).lower()
            if name in KEYWORDS:
                continue
            names.setdefault(name, kind_of(match))
    return names


def fpc_files():
    files = []
    for line in (FPC / 'manifest.txt').read_text(encoding='utf-8').splitlines():
        parts = line.split('\t')
        if len(parts) >= 3 and parts[0].lower() in FPC_UNITS:
            files += [FPC / part for part in parts[2].split()]
    return files


def main():
    out = Path(sys.argv[sys.argv.index('--json') + 1]) if '--json' in sys.argv else ROOT / 'out' / 'fpccut' / 'missing.json'
    fpc = declared(fpc_files())
    win32 = declared(sorted((SRC / 'rtl' / 'win32').glob('*.pas')))
    # declared elsewhere too (System, Types, Math, sharedtypes, the RTL's other units, our own code, Winapi.*'s own):
    # those stay whatever Winapi.* is made of
    windows_family = set(fpc_files())
    elsewhere_files = [path for path in FPC.rglob('*') if path.suffix.lower() in ('.pp', '.pas', '.inc')
                       and path not in windows_family]
    elsewhere_files += [path for path in (SRC / 'rtl').glob('*.pas')]
    for folder in OUR_DIRS:
        elsewhere_files += [path for path in (SRC / folder).rglob('*') if path.suffix.lower() in ('.pas', '.inc', '.pp')]
    elsewhere = declared(elsewhere_files)
    only_fpc = {name: kind for name, kind in fpc.items() if name not in win32 and name not in elsewhere}

    uses = Counter()
    where = defaultdict(set)
    for folder in OUR_DIRS:
        for path in (SRC / folder).rglob('*'):
            if path.suffix.lower() not in ('.pas', '.inc', '.dpr', '.pp'):
                continue
            for ident in IDENT.findall(strip(path.read_text(encoding='utf-8', errors='replace'))):
                low = ident.lower()
                if low in only_fpc:
                    uses[low] += 1
                    where[low].add(str(path.relative_to(SRC)).replace(chr(92), '/'))

    groups = defaultdict(list)
    for name, count in uses.most_common():
        group = only_fpc[name]
        if name.startswith(('wm_', 'cm_', 'cn_', 'em_', 'lb_', 'cb_', 'bm_', 'tvm_', 'lvm_', 'tcm_', 'hdm_', 'sb_')):
            group = 'message const'
        elif re.match(r'^[a-z]+_[a-z0-9_]+$', name):
            group = 'const'
        elif name.startswith(('t', 'p')) and only_fpc[name] == 'name':
            group = 'type (T/P)'
        groups[group].append({'name': name, 'uses': count, 'files': len(where[name]),
                              'where': sorted(where[name])[:6]})

    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(groups, indent=1), encoding='utf-8')
    print(f'FPC Windows names {len(fpc)}, Win32.* names {len(win32)}, only in FPC {len(only_fpc)}')
    print(f'used by our sources: {len(uses)} names, {sum(uses.values())} uses')
    for group, items in sorted(groups.items(), key=lambda kv: -sum(i["uses"] for i in kv[1])):
        top = ', '.join(f'{i["name"]}({i["uses"]})' for i in items[:14])
        print(f'  {group}: {len(items)} names, {sum(i["uses"] for i in items)} uses - {top}')
    print(f'report: {out}')


if __name__ == '__main__':
    main()
