"""The compiler's warnings, hints and notes for Project Options > Hints and Warnings.

Reads the toolchain's English message file (errore.msg: name=NNNNN_K_text) and writes
source/ide/data/compiler-messages.json: [{"id": 5024, "kind": "hint", "text": "..."}], sorted by number.
Run again when the toolchain's messages change:

    python source/ide/tools/gen-compiler-messages.py [path\\to\\errore.msg]
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
DEFAULT_MSG = ROOT.parent / 'MoonCompiler' / 'toolchain' / 'ide' / 'msg' / 'errore.msg'
KINDS = {'W': 'warning', 'H': 'hint', 'N': 'note'}


def main():
    source = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_MSG
    messages = {}
    for line in source.read_text(encoding='utf-8', errors='replace').splitlines():
        found = re.match(r'^[a-z0-9_]+=(\d{5})_([A-Z]+)_(.*)$', line)
        if not found:
            continue
        number, flags, text = int(found.group(1)), found.group(2), found.group(3)
        kind = next((KINDS[flag] for flag in flags if flag in KINDS), None)
        if kind is None:
            continue
        messages[number] = {'id': number, 'kind': kind, 'text': text.strip()}
    target = ROOT / 'source' / 'ide' / 'data' / 'compiler-messages.json'
    items = [messages[number] for number in sorted(messages)]
    target.write_text(json.dumps(items, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'{len(items)} messages -> {target}')


if __name__ == '__main__':
    main()
