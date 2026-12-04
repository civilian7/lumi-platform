"""Write source\\sc\\{sc,sceditor,scextra}.dpk from split.json: every unit named (none implicit)."""
import json, os, re, sys
W = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'source')
plan = json.load(open(os.path.join(W, 'split.json')))['plan']
names = {}
for dp, dn, fn in os.walk(ROOT):
    for f in fn:
        if f.lower().endswith('.pas'):
            names.setdefault(f[:-4].lower(), f[:-4])
PKG = ['sc', 'sceditor', 'scextra']
HEAD = {
    'sc': """{ The SC components' base and their VCL compatibility layer (source\\vclcompat), as a run-time package
  for lumiStudio on packages, with sceditor and scextra. SC does not fit one package: a Windows image
  exports at most 65535 symbols (the compiler rejects more, LUMI/FPC 09226), so the units are split in
  their dependency order (tools/splitsc) - each package requires only the ones before it. Every unit is
  named here: one left out would be linked into each module that uses it. Built like ui/data: the units
  in one compiler run, then the packages. }""",
    'sceditor': """{ The SC components, second part (see sc.dpk): mostly the code editor (TextEditor) and the controls
  built on it. }""",
    'scextra': """{ The SC components, third part (see sc.dpk): the remaining controls (grid, calendars, viewers,
  inspector, export). }""",
}
for i, p in enumerate(plan):
    name = PKG[i]
    requires = ['rtlwin', 'rtl', 'ui'] + (['dbrtl'] if name == 'sc' else []) + [PKG[r] for r in p['requires']]
    units = sorted((names.get(u, u) for u in p['units']), key=str.lower)
    text = 'package %s;\n\n%s\n\n{$I package.inc}\n\nrequires\n%s;\n\ncontains\n%s;\n\nend.\n' % (
        name, HEAD[name], ',\n'.join('  ' + r for r in requires), ',\n'.join('  ' + u for u in units))
    open(os.path.join(ROOT, 'sc', name + '.dpk'), 'w', encoding='utf-8', newline='\r\n').write(text)
    print(name, len(units), requires)
