'''dfm2form: Delphi text .dfm files to the platform's .form syntax.

  python dfm2form.py <file.dfm | folder> [--out <folder>] [--report <file.json>]

One direction only (dfm -> form). What it does to each file:
  - #NNNN escapes and 'a' + 'b' pieces become one "text"; multi-line text a
    """ block
  - PixelsPerInch, TextHeight, Explicit* and DesignInfo go (the platform
    measures in DIPs and keeps no designer state)
  - Left/Top/Width/Height become one Bounds = (x, y, w, h); the ones an
    Align decides are left out
  - TabOrder goes when it equals the component's place among its siblings
  - sets [a, b], collections <item .. end> -> [ { .. } ], string lists
    ( 'a' 'b' ) -> a text block, binary { hex } -> a file beside the form,
    referenced as file("..."), events and references as names
  - object -> Name: Type { }, inherited -> inherited Name { }, inline -> Name: Type { }
  - Font.* is kept and reported: a candidate for the form's style sheet
  - menus take the platform's shape: a TMenuItem tree becomes Items = [ { .. } ] of its TPopupMenu, or of a
    TMenuBar in place of a TMainMenu; an item's component name stays as its Name (the unit's fields for the
    items go: reported)

The report (--report) lists per file what was dropped, extracted and what a
person should look at. Exit code 1 when a file could not be read.
'''

import json
import re
import sys
from pathlib import Path

DROPPED = {'PixelsPerInch', 'TextHeight', 'DesignInfo', 'DesignSize', 'OldCreateOrder'}
BOUNDS = ['Left', 'Top', 'Width', 'Height']
LAYOUT = {
    'alClient': {'Left', 'Top', 'Width', 'Height'},
    'alTop': {'Left', 'Top', 'Width'},
    'alBottom': {'Left', 'Top', 'Width'},
    'alLeft': {'Left', 'Top', 'Height'},
    'alRight': {'Left', 'Top', 'Height'},
}


class Node:
    def __init__(self, kind, name, type_name):
        self.kind = kind            # object / inherited / inline
        self.name = name
        self.type_name = type_name
        self.props = []             # (name, value)
        self.children = []


class Lexer:
    """Tokens of the text .dfm: names, numbers, strings (with #NNNN and
    concatenation), symbols."""

    def __init__(self, text):
        self.text = text
        self.pos = 0
        self.line = 1

    def peek_char(self):
        return self.text[self.pos] if self.pos < len(self.text) else ''

    def skip_blank(self):
        while self.pos < len(self.text) and self.text[self.pos] in ' \t\r\n':
            if self.text[self.pos] == '\n':
                self.line += 1
            self.pos += 1

    def next(self):
        self.skip_blank()
        if self.pos >= len(self.text):
            return ('end', '')
        ch = self.text[self.pos]
        if ch.isalpha() or ch == '_':
            start = self.pos
            while self.pos < len(self.text) and (self.text[self.pos].isalnum() or self.text[self.pos] in '_.'):
                self.pos += 1
            return ('name', self.text[start:self.pos])
        if ch.isdigit() or (ch in '-+' and self.pos + 1 < len(self.text) and self.text[self.pos + 1].isdigit()) or ch == '$':
            start = self.pos
            self.pos += 1
            while self.pos < len(self.text) and (self.text[self.pos].isalnum() or self.text[self.pos] in '.$'):
                self.pos += 1
            return ('number', self.text[start:self.pos])
        if ch in "'#":
            return ('string', self.read_string())
        self.pos += 1
        return ('symbol', ch)

    def read_string(self):
        """'abc'#13#10'def' and 'a' + 'b' (over lines) as one text"""
        parts = []
        # pieces join when they touch ('a'#13'b') or across a + ('a' +
        # 'b'); whitespace alone separates items (a string list)
        while True:
            ch = self.peek_char()
            if ch in ' \t\r\n':
                save_pos, save_line = self.pos, self.line
                self.skip_blank()
                if self.peek_char() != '+':
                    self.pos, self.line = save_pos, save_line
                    break
                ch = '+'
            if ch == "'":
                self.pos += 1
                start = self.pos
                piece = []
                while self.pos < len(self.text):
                    if self.text[self.pos] == "'":
                        if self.pos + 1 < len(self.text) and self.text[self.pos + 1] == "'":
                            piece.append("'")
                            self.pos += 2
                            continue
                        break
                    piece.append(self.text[self.pos])
                    self.pos += 1
                self.pos += 1
                parts.append(''.join(piece))
            elif ch == '#':
                self.pos += 1
                start = self.pos
                while self.pos < len(self.text) and (self.text[self.pos].isalnum() or self.text[self.pos] == '$'):
                    self.pos += 1
                code = self.text[start:self.pos]
                parts.append(chr(int(code[1:], 16) if code.startswith('$') else int(code)))
            elif ch == '+':
                # concatenation across lines: 'a' +
                save = self.pos
                self.pos += 1
                self.skip_blank()
                if self.peek_char() in "'#":
                    continue
                self.pos = save
                break
            else:
                break
        return ''.join(parts)


# Delphi's TShortCut: a virtual key in the low byte, Shift $2000, Ctrl $4000, Alt $8000
KEY_NAMES = {8: 'BkSp', 9: 'Tab', 13: 'Enter', 27: 'Esc', 32: 'Space', 33: 'PgUp', 34: 'PgDn', 35: 'End', 36: 'Home',
             37: 'Left', 38: 'Up', 39: 'Right', 40: 'Down', 45: 'Ins', 46: 'Del', 106: 'Num *', 107: 'Num +',
             109: 'Num -', 111: 'Num /', 187: '+', 188: ',', 189: '-', 190: '.', 191: '/'}
# a TMenuItem's properties the platform's menu item has by the same name
ITEM_PROPS = {'Action', 'Caption', 'Checked', 'Default', 'Enabled', 'GroupIndex', 'Hint', 'RadioItem', 'Tag',
              'Visible', 'OnClick'}


def shortcut_text(code):
    key = code & 0xFF
    name = KEY_NAMES.get(key, '')
    if 48 <= key <= 57 or 65 <= key <= 90:
        name = chr(key)
    elif 112 <= key <= 135:
        name = f'F{key - 111}'
    elif 96 <= key <= 105:
        name = f'Num {key - 96}'
    if not name:
        return ''
    return ('Shift+' if code & 0x2000 else '') + ('Ctrl+' if code & 0x4000 else '') + \
        ('Alt+' if code & 0x8000 else '') + name


SIGNATURES = [(b'\x89PNG\r\n\x1a\n', 'png'), (b'BM', 'bmp'), (b'\xff\xd8\xff', 'jpg'), (b'GIF8', 'gif'),
              (b'\x00\x00\x01\x00', 'ico')]


def picture_payload(raw):
    '''The picture file inside a .dfm binary block and its extension, or
    (raw, None): the file itself; a TBitmap's (4-byte size, then BM); a
    TPicture's (its graphic's class name as a short string, then that).'''
    def plain(data):
        for signature, extension in SIGNATURES:
            if data.startswith(signature):
                return extension
        return None
    extension = plain(raw)
    if extension:
        return raw, extension
    if len(raw) > 8 and plain(raw[4:]) and int.from_bytes(raw[:4], 'little') <= len(raw) - 4:
        return raw[4:], plain(raw[4:])
    if raw and 0 < raw[0] < 64 and len(raw) > raw[0] + 1:
        class_name = raw[1:1 + raw[0]]
        if class_name.isascii() and class_name[:1] == b'T':
            return picture_payload(raw[1 + raw[0]:])
    return raw, None


class Converter:
    def __init__(self, path, out_dir):
        self.path = path
        self.out_dir = out_dir
        self.notes = {'dropped': 0, 'extracted': [], 'font': 0, 'review': []}

    # ---- parsing ----

    def parse(self, text):
        self.lexer = Lexer(text)
        self.token = self.lexer.next()
        return self.parse_object()

    def advance(self):
        self.token = self.lexer.next()

    def parse_object(self):
        kind = self.token[1].lower()
        if kind not in ('object', 'inherited', 'inline'):
            raise ValueError(f'line {self.lexer.line}: expected object, found {self.token[1]!r}')
        self.advance()
        name = self.token[1]
        self.advance()
        type_name = ''
        if self.token == ('symbol', ':'):
            self.advance()
            type_name = self.token[1]
            self.advance()
        if self.token == ('symbol', '['):
            # [index] of an inherited/inline frame child
            while self.token != ('symbol', ']'):
                self.advance()
            self.advance()
        node = Node(kind, name, type_name)
        while True:
            if self.token[0] == 'end':
                raise ValueError(f'{name}: no "end"')
            if self.token[0] == 'name' and self.token[1].lower() == 'end':
                self.advance()
                return node
            if self.token[0] == 'name' and self.token[1].lower() in ('object', 'inherited', 'inline'):
                node.children.append(self.parse_object())
                continue
            prop = self.token[1]
            self.advance()
            if self.token != ('symbol', '='):
                raise ValueError(f'line {self.lexer.line}: expected "=" after {prop}')
            self.advance()
            node.props.append((prop, self.parse_value()))

    def parse_value(self):
        kind, text = self.token
        if kind == 'string':
            self.advance()
            return ('text', text)
        if kind == 'number':
            self.advance()
            return ('number', text)
        if kind == 'name':
            self.advance()
            return ('name', text)
        if text == '[':
            items = []
            self.advance()
            while self.token != ('symbol', ']'):
                if self.token != ('symbol', ','):
                    items.append(self.token[1])
                self.advance()
            self.advance()
            return ('set', items)
        if text == '(':
            items = []
            self.advance()
            while self.token != ('symbol', ')'):
                items.append(self.parse_value())
            self.advance()
            return ('list', items)
        if text == '<':
            items = []
            self.advance()
            while self.token != ('symbol', '>'):
                # item Prop = value ... end
                if self.token[0] == 'name' and self.token[1].lower() == 'item':
                    self.advance()
                    props = []
                    while not (self.token[0] == 'name' and self.token[1].lower() == 'end'):
                        prop = self.token[1]
                        self.advance()
                        self.advance()   # =
                        props.append((prop, self.parse_value()))
                    self.advance()
                    items.append(props)
                else:
                    self.advance()
            self.advance()
            return ('collection', items)
        if text == '{':
            # binary: hex digits up to }
            start = self.lexer.pos
            end = self.lexer.text.index('}', start)
            hex_text = re.sub(r'\s+', '', self.lexer.text[start:end])
            self.lexer.line += self.lexer.text[start:end].count('\n')
            self.lexer.pos = end + 1
            self.advance()
            return ('binary', hex_text)
        raise ValueError(f'line {self.lexer.line}: unexpected {text!r}')

    # ---- writing ----

    @staticmethod
    def quote(text):
        out = ['"']
        for ch in text:
            if ch == '"':
                out.append('\\"')
            elif ch == '\\':
                out.append('\\\\')
            elif ch == '\t':
                out.append('\\t')
            elif ch == '\r':
                continue
            elif ch == '\n':
                out.append('\\n')
            elif ord(ch) < 32:
                out.append('\\u{%04X}' % ord(ch))
            else:
                out.append(ch)
        out.append('"')
        return ''.join(out)

    def text_value(self, text, indent):
        if '\n' in text:
            pad = '  ' * (indent + 1)
            lines = text.replace('\r', '').split('\n')
            return '"""\n' + '\n'.join(pad + line for line in lines) + '\n' + pad + '"""'
        return self.quote(text)

    def value(self, node, prop, value, indent):
        kind, data = value
        if kind == 'text':
            return self.text_value(data, indent)
        if kind == 'number':
            return data
        if kind == 'name':
            return {'True': 'true', 'False': 'false'}.get(data, data)
        if kind == 'set':
            return '[' + ', '.join(data) + ']'
        if kind == 'list':
            # a string list: one line each
            if all(k == 'text' for k, _ in data):
                return self.text_value('\n'.join(t for _, t in data), indent)
            self.notes['review'].append(f'{node.name}.{prop}: a ( .. ) list that is not text')
            return '(' + ', '.join(self.value(node, prop, v, indent) for v in data) + ')'
        if kind == 'collection':
            pad = '  ' * (indent + 1)
            inner = '  ' * (indent + 2)
            parts = ['[']
            for item in data:
                parts.append(pad + '{')
                for item_prop, item_value in item:
                    parts.append(f'{inner}{item_prop} = {self.value(node, item_prop, item_value, indent + 2)}')
                parts.append(pad + '}')
            parts.append('  ' * indent + ']')
            return '\n'.join(parts)
        if kind == 'binary':
            raw = bytes.fromhex(data)
            payload, extension = picture_payload(raw)
            if extension is None:
                payload, extension = raw, 'bin'
                self.notes['review'].append(f'{node.name}.{prop}: binary data that is not a picture (kept as .bin)')
            name = f'{self.path.stem}.{node.name}.{prop.removesuffix(".Data")}.{extension}'
            if self.out_dir:
                (self.out_dir / name).write_bytes(payload)
            self.notes['extracted'].append(name)
            return f'file("{name}")'
        return str(data)

    # ---- menus ----

    def menu_item(self, item):
        """A TMenuItem and what is under it as the platform's item: its properties and Items."""
        props = []
        for prop, value in item.props:
            if prop in ITEM_PROPS:
                props.append((prop, value))
            elif prop == 'ShortCut' and value[0] == 'number':
                text = shortcut_text(int(value[1]))
                if text:
                    props.append(('Shortcut', ('text', text)))
                elif int(value[1]):
                    self.notes['review'].append(f'{item.name}.ShortCut = {value[1]}: a key with no name, dropped')
            else:
                self.notes['review'].append(f'{item.name}.{prop}: the menu item has no such property, dropped')
        if item.name:
            props.append(('Name', ('text', item.name)))
            self.notes['review'].append(f'{item.name}: now an item of its menu - remove its field from the unit')
        children = [self.menu_item(child) for child in item.children if child.type_name == 'TMenuItem']
        if children:
            props.append(('Items', ('collection', children)))
        return props

    def convert_menus(self, node, is_root=False):
        """TPopupMenu and TMainMenu with their TMenuItem components as the platform's menus."""
        if node.type_name in ('TPopupMenu', 'TMainMenu') and not is_root:
            items = [self.menu_item(child) for child in node.children if child.type_name == 'TMenuItem']
            node.children = [child for child in node.children if child.type_name != 'TMenuItem']
            kept = []
            for prop, value in node.props:
                if prop == 'OnPopup' or (node.type_name == 'TPopupMenu' and prop in ('Left', 'Top')):
                    kept.append((prop, value))
                elif prop in ('Left', 'Top'):
                    self.notes['dropped'] += 1
                else:
                    self.notes['review'].append(f'{node.name}.{prop}: the menu has no such property, dropped')
            if items:
                kept.append(('Items', ('collection', items)))
            if node.type_name == 'TMainMenu':
                # a menu bar is a control on the form, not a component the form names in Menu
                node.type_name = 'TMenuBar'
                kept.insert(0, ('Align', ('name', 'alTop')))
                self.notes['review'].append(f'{node.name}: a TMenuBar now - the unit\'s field is a TMenuBar')
            node.props = kept
        for child in node.children:
            self.convert_menus(child)

    def form_props(self, node_props):
        """The root's size and place as the platform's forms name them: Width and Height are the client area
        (Delphi's ClientWidth, ClientHeight - they win over Delphi's outer Width, Height), StartPosition is
        Delphi's Position."""
        names = {name for name, _ in node_props}
        result = []
        sized = 'ClientWidth' in names or 'ClientHeight' in names
        for prop, value in node_props:
            # (0, 0) is the default: not joined with the size into Bounds
            if sized and prop in ('Left', 'Top') and value == ('number', '0'):
                self.notes['dropped'] += 1
            elif (prop == 'Width' and 'ClientWidth' in names) or (prop == 'Height' and 'ClientHeight' in names):
                self.notes['dropped'] += 1
            elif prop == 'ClientWidth':
                result.append(('Width', value))
            elif prop == 'ClientHeight':
                result.append(('Height', value))
            elif prop == 'Position':
                if value[1] in ('poScreenCenter', 'poDesktopCenter', 'poMainFormCenter', 'poOwnerFormCenter'):
                    if value[1] != 'poScreenCenter':
                        self.notes['review'].append(f'Position = {value[1]}: centered on the screen instead')
                    result.append(('StartPosition', ('name', 'spScreenCenter')))
                else:
                    self.notes['dropped'] += 1
            else:
                result.append((prop, value))
        return result

    def write_node(self, node, indent, out, is_root=False):
        pad = '  ' * indent
        props = dict(node.props)
        align = props.get('Align', ('name', ''))[1]
        layout = LAYOUT.get(align, set())
        lines = []
        bounds_written = False
        source = node.props
        if is_root:
            source = self.form_props(node.props)
            props = dict(source)
        for prop, value in source:
            if prop in DROPPED or prop.startswith('Explicit'):
                self.notes['dropped'] += 1
                continue
            if is_root and prop == 'Menu':
                self.notes['dropped'] += 1
                continue
            if prop.startswith('Font.'):
                self.notes['font'] += 1
            if prop in layout:
                self.notes['dropped'] += 1
                continue
            # a lone Left/Top of 0 (a form or frame whose size is ClientWidth/Height) is the default
            if prop in ('Left', 'Top') and value == ('number', '0') and not all(b in props for b in BOUNDS):
                self.notes['dropped'] += 1
                continue
            if prop in BOUNDS and not layout and all(b in props for b in BOUNDS):
                if not bounds_written:
                    nums = ', '.join(props[b][1] for b in BOUNDS)
                    lines.append(f'{pad}  Bounds = ({nums})')
                    bounds_written = True
                continue
            # Glyph.Data / Picture.Data = { picture } -> Glyph = file("..."): the
            # platform's TPicture takes the file; Lines.Strings = ( .. ) -> Lines = text
            written = prop
            # SC's own menu property: the platform's controls take that menu in PopupMenu (SC showed it first)
            if prop == 'ContextMenu':
                written = 'PopupMenu'
            elif prop == 'PopupMenu' and 'ContextMenu' in props:
                self.notes['review'].append(f'{node.name}.PopupMenu: dropped, SC showed ContextMenu instead')
                continue
            if value[0] == 'binary' and prop.endswith('.Data') and picture_payload(bytes.fromhex(value[1]))[1]:
                written = prop.removesuffix('.Data')
            elif value[0] == 'list' and prop.endswith('.Strings'):
                written = prop.removesuffix('.Strings')
            lines.append(f'{pad}  {written} = {self.value(node, prop, value, indent + 1)}')
        if is_root:
            out.append(f'form {node.name}: {node.type_name} {{')
        elif node.kind == 'inherited' and not node.type_name:
            out.append(f'{pad}inherited {node.name} {{')
        else:
            out.append(f'{pad}{node.name}: {node.type_name} {{')
        out.extend(lines)
        # TabOrder: drop it where it is the sibling's place
        tab_index = 0
        for child in node.children:
            child_props = dict(child.props)
            if 'TabOrder' in child_props:
                if child_props['TabOrder'] == ('number', str(tab_index)):
                    child.props = [(p, v) for p, v in child.props if p != 'TabOrder']
                    self.notes['dropped'] += 1
                tab_index += 1
            self.write_node(child, indent + 1, out)
        out.append(f'{pad}}}')

    def convert(self, text):
        root = self.parse(text)
        self.convert_menus(root, is_root=True)
        out = ['format 1', '']
        if root.kind == 'inherited':
            self.notes['review'].append('an inherited form: name its base with "extends"')
        self.write_node(root, 0, out, is_root=True)
        return '\n'.join(out) + '\n'


def read_dfm(path):
    raw = path.read_bytes()
    if raw[:6] == b'TPF0\x00' or raw[:4] == b'TPF0':
        raise ValueError('binary .dfm (convert it to text in Delphi first)')
    for encoding in ('utf-8-sig', 'cp949', 'latin-1'):
        try:
            return raw.decode(encoding)
        except UnicodeDecodeError:
            continue
    return raw.decode('latin-1')


def main(argv):
    args = argv[1:]
    out_dir = None
    report_path = None
    if '--out' in args:
        out_dir = Path(args[args.index('--out') + 1])
        out_dir.mkdir(parents=True, exist_ok=True)
    if '--report' in args:
        report_path = Path(args[args.index('--report') + 1])
    sources = [a for i, a in enumerate(args) if not a.startswith('--') and (i == 0 or not args[i - 1].startswith('--'))]
    files = []
    for source in sources:
        p = Path(source)
        files.extend((q, p) for q in sorted(p.rglob('*.dfm'))) if p.is_dir() else files.append((p, p.parent))
    report = {'files': len(files), 'converted': 0, 'failed': [], 'per_file': {}}
    for path, base in files:
        # the folders under the source are kept: two forms may share a name
        target_dir = out_dir / path.parent.relative_to(base) if out_dir else None
        if target_dir:
            target_dir.mkdir(parents=True, exist_ok=True)
        converter = Converter(path, target_dir)
        try:
            form = converter.convert(read_dfm(path))
        except Exception as error:          # one bad file must not stop the rest
            report['failed'].append({'file': str(path), 'error': str(error)})
            continue
        report['converted'] += 1
        report['per_file'][str(path)] = converter.notes
        if target_dir:
            (target_dir / (path.stem + '.form')).write_text(form, encoding='utf-8', newline='\n')
        elif len(files) == 1:
            sys.stdout.write(form)
    totals = {
        'dropped': sum(n['dropped'] for n in report['per_file'].values()),
        'extracted': sum(len(n['extracted']) for n in report['per_file'].values()),
        'font_lines': sum(n['font'] for n in report['per_file'].values()),
        'review': sum(len(n['review']) for n in report['per_file'].values()),
    }
    report['totals'] = totals
    if report_path:
        report_path.write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding='utf-8')
    print(f"dfm2form: {report['converted']}/{report['files']} converted, failed {len(report['failed'])}, "
          f"dropped {totals['dropped']} lines, extracted {totals['extracted']} binaries, "
          f"Font.* {totals['font_lines']} lines to move to styles, {totals['review']} to review", file=sys.stderr)
    return 1 if report['failed'] else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
