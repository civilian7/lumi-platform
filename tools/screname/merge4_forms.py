"""TSC merge step 4 (2026-12-06): the forms, as Delphi has them (like step 3 for the controls).
Unit Vcl.Forms (the VCL layer over the platform's form: TCustomForm, TForm, TFrame, TScreen ...) -> Vcl.WinForms,
its TCustomForm -> TCustomWinForm, TForm -> TWinForm, TFrame -> TWinFrame (+ the class references).
Unit Vcl.Form -> Vcl.Forms, re-exporting Vcl.WinForms: TSCCustomForm -> TCustomForm, TSCForm -> TForm.
Vcl.Frame's TSCFrame -> TFrame. TSCDataModule -> TLinkDataModule (System.Classes has the TDataModule).
A bare TForm/TFrame in a file that names neither unit is the platform's own (Vcl.Base.Forms/ExtCtrls) and
stays. Pure renames: nothing changes its behaviour."""
from merge_lib import *

compat = {'TCustomForm': 'TCustomWinForm', 'TForm': 'TWinForm', 'TFormClass': 'TWinFormClass',
          'TCustomFormClass': 'TCustomWinFormClass', 'TFrame': 'TWinFrame'}
sc = {'TSCCustomForm': 'TCustomForm', 'TSCForm': 'TForm', 'TSCFormClass': 'TFormClass', 'TSCFrame': 'TFrame',
      'TSCDataModule': 'TLinkDataModule', 'TSCDataModuleClass': 'TLinkDataModuleClass'}
units = {'vcl.forms': 'Vcl.WinForms', 'vcl.form': 'Vcl.Forms'}
scoped = {'vcl.forms': {k.lower(): v for k, v in compat.items()}, 'vcl.form': {k.lower(): v for k, v in sc.items()}}
compat_low = {k.lower(): v for k, v in compat.items()}
sc_low = {k.lower(): v for k, v in sc.items()}


def renamer(names_forms):
    def ident(name):
        low = name.lower()
        if low in sc_low:
            return sc_low[low]
        if names_forms and low in compat_low:
            return compat_low[low]
        return name

    def sub(m):
        parts = m.group(0).split('.')
        for n in range(len(parts), 0, -1):
            head = '.'.join(parts[:n]).lower()
            if head in units:
                rest = parts[n:]
                if rest:
                    rest[0] = scoped[head].get(rest[0].lower(), rest[0])
                return '.'.join([units[head]] + rest)
        parts[0] = ident(parts[0])
        if len(parts) > 1 and parts[-1].lower() in sc_low:
            parts[-1] = sc_low[parts[-1].lower()]
        return '.'.join(parts)
    return sub


nf = 0
for p in list(tree_files()) + list(ROOT.glob('*.ps1')):
    if 'tools/screname/' in p.as_posix():
        continue
    try:
        t, bom = read(p)
    except UnicodeDecodeError:
        continue
    base_layer = p.name.startswith('Vcl.Base.')
    names_forms = not base_layer and any(tok.lower() in units for tok in DOTTED.findall(t))
    t2 = DOTTED.sub(renamer(names_forms), t)
    if t2 != t:
        write(p, t2, bom)
        nf += 1
print('files', nf)

git_mv('source/vcl/Vcl.Forms.pas', 'source/vcl/Vcl.WinForms.pas')
git_mv('source/vcl/Vcl.Form.pas', 'source/vcl/Vcl.Forms.pas')

p = ROOT / 'source/vcl/Vcl.Forms.pas'
t, bom = read(p)
t, n = re.subn(r'^(\s*)Vcl\.WinForms\s*,', r'\1export Vcl.WinForms,', t, count=1, flags=re.M)
assert n == 1
write(p, t, bom)

# Vcl.FormContainer had a second "class of" the form: Vcl.Forms has it
p = ROOT / 'source/ide/vclx/Vcl.FormContainer.pas'
t, bom = read(p)
t, n = re.subn(r'^(  ///[^\n]*\r?\n)*  TFormClass = class of TForm;\r?\n', '', t, count=1, flags=re.M)
assert n == 1, n
write(p, t, bom)
