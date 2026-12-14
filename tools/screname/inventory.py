"""The SC classes against Delphi's VCL: where each goes once 'SC' is dropped (Delphi's unit for the same
name, or a unit of its own), and for those with a Delphi namesake the published properties and events
that differ. Only names are read from the VCL sources (the interface: class headings, published
property names); nothing of them is copied.

  python tools\\screname\\inventory.py [--vcl <Delphi source\\vcl>] [--out <file.md>] [--json <file.json>]
"""
import argparse, io, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
SC = os.path.join(ROOT, 'source', 'sc')
VCL = os.environ.get('DELPHI_VCL_SOURCE', 'missing-DELPHI_VCL_SOURCE')   # Delphi's source\vcl folder

# the parent list may go on over several lines (class(TCustomControl, IFoo, / IBar)): only its first name is read
CLASS_RE = re.compile(r'^\s*(T\w+)\s*=\s*class\s*(?:\(\s*([\w.]+))?(?!\s*of)(?!\s*;)', re.I | re.M)
SECTION_RE = re.compile(r'^\s*(published|public|protected|private|strict\s+private|strict\s+protected)\b', re.I)
PROP_RE = re.compile(r'^\s*property\s+(\w+)', re.I)


def strip_comments(text):
    text = re.sub(r'\{[^}]*\}', lambda m: '\n' * m.group(0).count('\n'), text)
    text = re.sub(r'\(\*.*?\*\)', lambda m: '\n' * m.group(0).count('\n'), text, flags=re.S)
    return re.sub(r'//[^\n]*', '', text)


def read(path):
    for enc in ('utf-8-sig', 'latin-1'):
        try:
            return io.open(path, encoding=enc).read()
        except UnicodeDecodeError:
            pass


def parse_unit(path):
    """classes of a unit's interface: name -> {parent, published, unit}"""
    text = strip_comments(read(path))
    m = re.search(r'^\s*implementation\b', text, re.I | re.M)
    if m:
        text = text[:m.start()]
    unit = os.path.splitext(os.path.basename(path))[0]
    classes = {}
    lines = text.split('\n')
    current = None
    section = None
    for line in lines:
        cm = CLASS_RE.match(line)
        if cm:
            entry = {'name': cm.group(1), 'parent': (cm.group(2) or 'TObject').split('.')[-1],
                     'published': [], 'unit': unit, 'indent': len(line) - len(line.lstrip())}
            classes.setdefault(cm.group(1).lower(), entry)
            # TFoo = class(TBar); - a class without a body of its own
            if not re.search(r'\)\s*;\s*$', line) and not line.rstrip().endswith(';'):
                current = entry
                section = 'published'  # default visibility of a component class
            continue
        if current is None:
            continue
        # the class's own end: at the indentation of its heading (a nested record's end is deeper)
        em = re.match(r'^(\s*)end\s*;', line)
        if em and len(em.group(1)) <= current['indent']:
            current = None
            continue
        sm = SECTION_RE.match(line)
        if sm:
            section = sm.group(1).lower()
            continue
        pm = PROP_RE.match(line)
        if pm and section == 'published':
            current['published'].append(pm.group(1))
    return classes


def parse_tree(folder, pattern=r'\.pas$'):
    classes = {}
    for base, dirs, files in os.walk(folder):
        dirs[:] = [d for d in dirs if d.lower() not in ('lang', 'highlighters', 'res')]
        for f in files:
            if re.search(pattern, f, re.I):
                for k, v in parse_unit(os.path.join(base, f)).items():
                    v['path'] = os.path.join(base, f)
                    classes.setdefault(k, v)
    return classes


def all_published_dict(classes, key, seen=None):
    seen = set() if seen is None else seen
    c = classes.get(key)
    if c is None or key in seen:
        return {}
    seen.add(key)
    result = all_published_dict(classes, c['parent'].lower(), seen)
    for p in c['published']:
        result[p.lower()] = p
    return result


# Delphi's published properties the platform leaves out on purpose (Win10+ only, no legacy: docs\design,
# no-legacy-modern-windows): 3D borders and bevels of Windows 95, right-to-left (later, as one feature),
# VCL styles (the platform's are CSS), docking of the VCL kind, the IME's name, double buffering (Direct2D),
# touch gestures of Windows 7
LEGACY = re.compile(r'^(Parent)?(Ctl3D|BiDiMode|DoubleBuffered(Mode)?)$|^Bevel|^StyleElements$|^StyleName$|'
                    r'^ImeName$|^OEMConvert$|^Touch$|^OnGesture$|^(On)?(Start|End)Dock$|^DockSite$|^DragKind$|'
                    r'^On(Dock|UnDock|GetSiteInfo)|^GlassFrame$|^Ctl3D$|^UseDockManager$|^DefaultMonitor$')


def legacy(name):
    return bool(LEGACY.search(name))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--vcl', default=VCL)
    ap.add_argument('--out', default=os.path.join(ROOT, 'docs', 'design', 'standard-controls-map.md'))
    ap.add_argument('--json', default=os.path.join(HERE, 'inventory.json'))
    args = ap.parse_args()
    vcl = parse_tree(args.vcl, r'^Vcl\.[\w.]+\.pas$')
    sc = parse_tree(SC)
    # what SC's classes inherit from: the compatibility layer and the platform's base (TForm's published
    # properties are UI.Forms')
    for folder in ('vclcompat', 'ui'):
        for k, v in parse_tree(os.path.join(ROOT, 'source', folder)).items():
            sc.setdefault(k, v)
    rows = []
    for key, c in sorted(sc.items()):
        name = c['name']
        if not name.startswith('T') or not c['path'].startswith(SC):
            continue
        # before the rename (tools/screname/rename.py) the names were TSCFoo; after it most are TFoo already
        plain = 'T' + name[3:] if re.match(r'^TS[Cc][A-Z0-9]', name) else name
        d = vcl.get(plain.lower())
        row = {'sc': name, 'name': plain, 'scUnit': c['unit'], 'path': c['path'], 'parent': c['parent'],
               'delphiUnit': d['unit'] if d else None}
        if d:
            mine = all_published_dict(sc, key)
            theirs = all_published_dict(vcl, plain.lower())
            row['missing'] = sorted(v for k, v in theirs.items() if k not in mine and not legacy(v))
            row['legacy'] = sorted(v for k, v in theirs.items() if k not in mine and legacy(v))
            row['extra'] = sorted(v for k, v in mine.items() if k not in theirs)
        rows.append(row)
    json.dump(rows, io.open(args.json, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    matched = [r for r in rows if r['delphiUnit']]
    out = io.StringIO()
    out.write('# SC 클래스 → 표준 이름 대응표 (자동 생성: tools\\screname\\inventory.py)\n\n')
    out.write('SC 클래스 %d개, 이 중 델파이 VCL 에 같은 이름(SC 를 뗀)이 있는 것 %d개.\n\n' % (len(rows), len(matched)))
    out.write('## 델파이에 같은 이름이 있는 클래스\n\n')
    out.write('빠진 것 = 델파이에 published 로 있고 SC 에 없는 속성·이벤트. 더 있는 것 = SC 에만 있는 것.\n\n')
    out.write('| SC 클래스 | 표준 이름 | 델파이 유닛 | SC 유닛 | 빠진 속성·이벤트 | 더 있는 것 |\n|---|---|---|---|---|---|\n')
    for r in sorted(matched, key=lambda r: (r['delphiUnit'], r['name'])):
        out.write('| %s | %s | %s | %s | %d: %s | %d |\n' % (r['sc'], r['name'], r['delphiUnit'], r['scUnit'],
                  len(r['missing']), ', '.join(r['missing']), len(r['extra'])))
    out.write('\n## 델파이에 없는 클래스 (SC 고유)\n\n| SC 클래스 | 표준 이름 | SC 유닛 |\n|---|---|---|\n')
    for r in rows:
        if not r['delphiUnit']:
            out.write('| %s | %s | %s |\n' % (r['sc'], r['name'], r['scUnit']))
    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    io.open(args.out, 'w', encoding='utf-8').write(out.getvalue())
    print('classes=%d delphi-namesakes=%d -> %s' % (len(rows), len(matched), args.out))


if __name__ == '__main__':
    main()
