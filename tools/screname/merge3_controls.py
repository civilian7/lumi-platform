"""TSC merge step 3 (2026-12-06): the control classes, as Delphi has them.
Unit Vcl.Controls (the VCL window layer: Handle, WndProc, CreateParams, Action) -> Vcl.WinControls, its
TCustomControl -> TCustomWinControl (Delphi's TWinControl role), THintWindow -> TCustomHintWindow.
Unit Vcl.ControlBase -> Vcl.Controls, re-exporting Vcl.WinControls: TSCCustomControl -> TCustomControl,
TSCGraphicControl -> TGraphicControl, and Vcl.HintWindow's TSCHintWindow -> THintWindow.
Pure renames: nothing changes its behaviour."""
from merge_lib import *

compat = {'TCustomControl': 'TCustomWinControl', 'TGraphicControl': 'TCustomWinControl', 'THintWindow': 'TCustomHintWindow'}
sc = {'TSCCustomControl': 'TCustomControl', 'TSCGraphicControl': 'TGraphicControl', 'TSCHintWindow': 'THintWindow'}
print('renamed', rename_units_and_idents(
    {'Vcl.Controls': 'Vcl.WinControls', 'Vcl.ControlBase': 'Vcl.Controls'},
    {**compat, **sc},
    {'Vcl.Controls': compat, 'Vcl.ControlBase': sc},
    skip=('tools/screname/',)))

git_mv('source/vcl/Vcl.Controls.pas', 'source/vcl/Vcl.WinControls.pas')
git_mv('source/vcl/Vcl.ControlBase.pas', 'source/vcl/Vcl.Controls.pas')

# the alias TGraphicControl = TCustomControl became nonsense; its users are TCustomWinControl now
p = ROOT / 'source/vcl/Vcl.WinControls.pas'
t, bom = read(p)
t, n = re.subn(r'^[ \t]*TCustomWinControl = TCustomWinControl;[ \t]*\r?\n', '', t, count=1, flags=re.M)
assert n == 1
write(p, t, bom)

# Vcl.Controls is what Delphi code uses: it brings the window layer along
p = ROOT / 'source/vcl/Vcl.Controls.pas'
t, bom = read(p)
t, n = re.subn(r'^(\s*)Vcl\.WinControls\s*,', r'\1export Vcl.WinControls,', t, count=1, flags=re.M)
assert n == 1
write(p, t, bom)
