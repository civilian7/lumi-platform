r"""unifdef for Pascal: the conditional branches whose condition is known (the platform's one target: Win64,
x86-64, this compiler) resolved in place; a condition that depends on anything else is left as it is.

    python -I tools\unifdef\unifdef.py tools\unifdef\win64.defines <file or folder>... [--check]

win64.defines: the symbols the compiler defines for the platform (one a line): the final state of the "Macro
defined/undefined" lines ppcx64 -va prints compiling an empty unit with source\rtl\rtl.cfg. Known undefined: the other targets' symbols below and
the FPC_DOTTEDUNITS build. A symbol some source {$DEFINE}s or {$UNDEF}s, the mode macros and FPC_HAS_FEATURE_*
are unknown. {$IF} understands defined(), not, and, or, parentheses and FPC_FULLVERSION comparisons.
--check: report only (no file written). A file whose conditionals do not balance is left alone (reported).
"""
import re, sys
from pathlib import Path

UNDEFINED = set('''FPC_DOTTEDUNITS CPUWASM CPUWASM32 WASI WASM UNIX LINUX DARWIN BSD FREEBSD NETBSD OPENBSD DRAGONFLY
ANDROID IOS IPHONESIM MACOS MACOSX MACOSCLASSIC HAIKU BEOS SOLARIS SUNOS AIX OS2 EMX GO32V2 MSDOS WATCOM WINCE WIN32 WIN16
NETWARE NETWLIBC AMIGA AMIGAOS AMIGAOS4 MORPHOS AROS ATARI PALMOS EMBEDDED NATIVENT WII NDS GBA SYMBIAN FREERTOS ZXSPECTRUM
MSXDOS AMSTRADCPC SINCLAIRQL HASAMIGA HASUNIX UNIX98 QNX GENERIC_CPU CPUI386 CPU386 CPU32 CPUI8086 CPU8086 CPU16 CPUARM
CPUARMEL CPUARMHF CPUAARCH64 CPUARM64 CPUPOWERPC CPUPOWERPC32 CPUPOWERPC64 CPUPPC CPUPPC64 CPUSPARC CPUSPARC32 CPUSPARC64
CPUM68K CPU68K CPUMIPS CPUMIPS32 CPUMIPS64 CPUMIPSEL CPUAVR CPURISCV CPURISCV32 CPURISCV64 CPUXTENSA CPULOONGARCH64 CPUZ80
CPUJVM JVM CPUIA64 CPUALPHA ENDIAN_BIG FPC_BIG_ENDIAN FPUNONE FPUSOFT FPUARM2 FPUVFPV3 VER1 VER2 VER2_0 VER2_2 VER2_4
VER2_6 VER2_7 VER3_0 VER3_1 VER3_2 VER3_0_0 VER3_0_2 VER3_0_4 VER3_2_0 VER3_2_2 VER3_2_3 VER3_3_0 FPC_DISABLE_MONITOR
CPUX86 CPU8BITALU CPU16BITALU CPU32BITALU CPU32BITADDR CPU16BITADDR CPU8BITADDR'''.split())
# the application type and the modes set these per unit
UNKNOWN_ALWAYS = {'CONSOLE', 'FPC_OBJFPC', 'FPC_DELPHI', 'FPC_TP', 'FPC_GPC', 'FPC_MACPAS', 'FPC_ISO',
                  'FPC_EXTENDEDPASCAL', 'FPC_DELPHIUNICODE', 'FPC_UNICODESTRINGS',
                  # static program or package: per build
                  'FPC_LINK_STATIC', 'FPC_LINK_DYNAMIC', 'FPC_LINK_SMART', 'FPC_PIC'}
FULLVERSION = 30301

DIRECTIVE = re.compile(r'\{\$(IFDEF|IFNDEF|IFOPT|IF|ELSEIF|ELSE|ENDIF|IFEND)\b([^}]*)\}', re.I)


def lex_directives(text):
    """(start, end, kind, arg) of each conditional directive outside strings and comments"""
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "'":
            j = text.find("'", i + 1)
            while j != -1 and j + 1 < n and text[j + 1] == "'":
                j = text.find("'", j + 2)
            if j == -1 or '\n' in text[i:j]:
                i += 1   # not a string (an apostrophe in an odd place): move on
                continue
            i = j + 1
        elif text.startswith('//', i):
            j = text.find('\n', i)
            i = n if j == -1 else j
        elif text.startswith('(*', i):
            j = text.find('*)', i + 2)
            i = n if j == -1 else j + 2
        elif c == '{':
            macro = re.match(r'\{\$define\s+\w+\s*:=', text[i:i + 200], re.I)
            if text.startswith('{$', i) and not macro:
                j = text.find('}', i + 1)
                if j == -1:
                    break
                m = DIRECTIVE.match(text, i)
                if m and m.end() == j + 1:
                    out.append((i, j + 1, m.group(1).upper(), m.group(2).strip()))
                i = j + 1
                continue
            # a comment (FPC's modes nest them) or a macro's body (its directives are the macro's): to the
            # matching brace
            depth, j = 0, i
            while j < n:
                if text[j] == '{':
                    depth += 1
                elif text[j] == '}':
                    depth -= 1
                    if depth == 0:
                        break
                j += 1
            i = j + 1
        else:
            i += 1
    return out


class Eval:
    def __init__(self, defined, unknown):
        self.defined, self.unknown = defined, unknown

    def symbol(self, name):
        u = name.upper()
        if u in self.unknown or u.startswith('FPC_HAS_FEATURE_') and u != 'FPC_HAS_FEATURE_SUPPORT':
            return None
        if u in self.defined:
            return True
        if u in UNDEFINED:
            return False
        return None

    def expr(self, text):
        tokens = re.findall(r'<>|<=|>=|[()=<>]|[A-Za-z_][\w.]*|\d+|\S', text)
        pos = [0]

        def peek():
            return tokens[pos[0]].lower() if pos[0] < len(tokens) else None

        def take():
            pos[0] += 1
            return tokens[pos[0] - 1]

        def primary():
            t = peek()
            if t is None:
                raise ValueError
            if t == '(':
                take()
                v = orx()
                if peek() != ')':
                    raise ValueError
                take()
                return v
            if t == 'not':
                take()
                v = primary()
                return None if v is None else not v
            if t == 'defined':
                take()
                if peek() != '(':
                    raise ValueError
                take()
                name = take()
                if peek() != ')':
                    raise ValueError
                take()
                return self.symbol(name)
            if t == 'fpc_fullversion':
                take()
                op = take()
                num = take()
                if not num.isdigit() or op not in ('=', '<>', '<', '>', '<=', '>='):
                    raise ValueError
                a, b = FULLVERSION, int(num)
                return {'=': a == b, '<>': a != b, '<': a < b, '>': a > b, '<=': a <= b, '>=': a >= b}[op]
            raise ValueError

        def andx():
            v = primary()
            while peek() == 'and':
                take()
                w = primary()
                v = False if (v is False or w is False) else (None if v is None or w is None else True)
            return v

        def orx():
            v = andx()
            while peek() == 'or':
                take()
                w = andx()
                v = True if (v is True or w is True) else (None if v is None or w is None else False)
            return v

        try:
            v = orx()
            if pos[0] != len(tokens):
                return None
            return v
        except (ValueError, IndexError):
            return None

    def cond(self, kind, arg):
        if kind == 'IFDEF':
            return self.symbol(arg.split()[0]) if arg else None
        if kind == 'IFNDEF':
            v = self.symbol(arg.split()[0]) if arg else None
            return None if v is None else not v
        if kind in ('IF', 'ELSEIF'):
            return self.expr(arg)
        if kind == 'ELSE':
            return True
        return None   # IFOPT


def parse(text, dirs):
    """the text as a tree: a list of str and chains; a chain: {'branches': [(kind, arg, directive, body)], 'end':
    directive}; directive: (start, end)"""
    root, stack = [], []
    cur = root
    last = 0
    for start, end, kind, arg in dirs:
        cur.append(text[last:start])
        last = end
        if kind in ('IFDEF', 'IFNDEF', 'IF', 'IFOPT'):
            chain = {'branches': [[kind, arg, (start, end), []]], 'end': None}
            cur.append(chain)
            stack.append((chain, cur))
            cur = chain['branches'][0][3]
        elif kind in ('ELSEIF', 'ELSE'):
            if not stack:
                raise ValueError('%s without IF at %d' % (kind, start))
            chain = stack[-1][0]
            chain['branches'].append([kind, arg, (start, end), []])
            cur = chain['branches'][-1][3]
        else:
            if not stack:
                raise ValueError('%s without IF at %d' % (kind, start))
            chain, parent = stack.pop()
            chain['end'] = (start, end)
            cur = parent
    if stack:
        raise ValueError('IF not closed')
    cur.append(text[last:])
    return root


def emit(node, text, ev, stats):
    out = []
    for item in node:
        if isinstance(item, str):
            out.append(item)
            continue
        kept = []   # (kind, arg, directive text, body)
        for kind, arg, (s, e), body in item['branches']:
            v = ev.cond(kind, arg)
            if v is False:
                stats['dropped'] += 1
                continue
            if v is True:
                if not kept:
                    out.append(('UNWRAP',))
                    out.append(emit(body, text, ev, stats))
                    out.append(('UNWRAP',))
                    stats['resolved'] += 1
                    kept = None
                else:
                    kept.append(('ELSE', '', text[s:e] if kind == 'ELSE' else '{$ELSE}', body))
                    stats['dropped'] += 1
                break
            kept.append((kind, arg, text[s:e], body))
        if kept is None:
            continue
        if not kept:
            stats['resolved'] += 1
            out.append(('UNWRAP',))
            continue
        for index, (kind, arg, original, body) in enumerate(kept):
            if index == 0 and kind == 'ELSEIF':
                original = '{$IF ' + arg + '}'
            elif index == 0 and kind == 'ELSE':
                raise AssertionError
            out.append(('DIR', original))
            out.append(emit(body, text, ev, stats))
        s, e = item['end']
        out.append(('DIR', text[s:e]))
    return out


def flatten(parts):
    """the text, a removed directive's line gone with it when it stood alone on the line"""
    pieces = []

    def walk(p):
        for x in p:
            if isinstance(x, list):
                walk(x)
            else:
                pieces.append(x)
    walk(parts)
    result = ''
    for x in pieces:
        if isinstance(x, str):
            result += x
        elif x[0] == 'DIR':
            result += x[1]
        else:   # UNWRAP: a directive removed here
            line_start = result.rfind('\n') + 1
            if result[line_start:].strip() == '':
                result = result[:line_start]
                result += '\x00'   # the rest of this line goes too, when it is blank
            # else: the directive sat beside code: nothing more to do
    # a removed directive alone on its line: drop the line's remainder up to and with its newline
    return re.sub(r'\x00[ \t]*\r?\n?', '', result)


def process(path, ev, check):
    raw = path.read_bytes()
    bom = raw.startswith(b'\xef\xbb\xbf')
    try:
        text = raw[3:].decode('utf-8') if bom else raw.decode('utf-8')
        enc = 'utf-8'
    except UnicodeDecodeError:
        text = raw.decode('latin-1')
        enc = 'latin-1'
    dirs = lex_directives(text)
    if not dirs:
        return None
    try:
        tree = parse(text, dirs)
    except ValueError as error:
        return 'unbalanced: %s' % error
    stats = {'resolved': 0, 'dropped': 0}
    new = flatten(emit(tree, text, ev, stats))
    if '\x00' in new:
        return 'internal: marker left'
    if new != text and not check:
        data = new.encode(enc)
        path.write_bytes((b'\xef\xbb\xbf' if bom else b'') + data)
    return stats if new != text else None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    check = '--check' in sys.argv
    defined = {l.strip().upper() for l in Path(args[0]).read_text().splitlines() if l.strip()}
    files = []
    for a in args[1:]:
        p = Path(a)
        files += [p] if p.is_file() else [f for f in p.rglob('*') if f.suffix.lower() in ('.pas', '.pp', '.inc')]
    # symbols the sources set themselves: unknown
    # symbols the sources set themselves: unknown when that can change them (a define of one not defined, an
    # undef of one defined)
    own = set()
    for f in files:
        for m in re.finditer(r'\{\$(DEFINE|UNDEF)\s+([\w]+)', f.read_text(encoding='utf-8', errors='replace'), re.I):
            name = m.group(2).upper()
            if (m.group(1).upper() == 'DEFINE') != (name in defined):
                own.add(name)
    ev = Eval(defined - own - UNKNOWN_ALWAYS, own | UNKNOWN_ALWAYS)
    total = {'resolved': 0, 'dropped': 0, 'files': 0}
    for f in sorted(files):
        r = process(f, ev, check)
        if isinstance(r, str):
            print('SKIP', f, r)
        elif r:
            total['files'] += 1
            total['resolved'] += r['resolved']
            total['dropped'] += r['dropped']
    print('files changed %(files)d, conditionals resolved %(resolved)d, branches dropped %(dropped)d' % total)
    print('own symbols left unknown:', ' '.join(sorted(own & (defined | UNDEFINED))))


if __name__ == '__main__':
    main()
