"""TSC merge step 5a (2026-12-06): one image list. Vcl.ImgList had two: the SVG/Direct2D TSCImageList and a
Windows image list (HIMAGELIST) TCustomImageList/TImageList that nothing drew with (the text editor's
Marks.Images only held it). The Windows one goes; TSCImageList -> TImageList."""
import re
from merge_lib import *

p = unit('Vcl.ImgList')
t, bom = read(p)
t, n = re.subn(r"\{ merged \(tools.vclport.merge_units\.py\): SCImageList, Vcl\.ImgList \}\r?\n\{ Delphi's Vcl\.ImgList.*?TCustomImageList\. \}\r?\n",
               '', t, count=1, flags=re.S)
assert n == 1
t, n = re.subn(r"\{ ---- SCImageList ---- \}\r?\n\r?\n\r?\ntype\r?\n  TImageIndex = System\.UITypes\.TImageIndex;\r?\n\r?\n  TCustomImageList = class\(TComponent\).*?  TImageList = class\(TCustomImageList\);\r?\n",
               'type\n  TImageIndex = System.UITypes.TImageIndex;\n', t, count=1, flags=re.S)
assert n == 1
t, n = re.subn(r"\{ ---- Vcl\.ImgList ---- \}\r?\n\r?\n\r?\nconstructor TCustomImageList\.Create.*?(\r?\n\r?\nend\.)", r'\1', t, count=1, flags=re.S)
assert n == 1
write(p, t, bom)

print(rename_words({'TSCImageList': 'TImageList'}))
edit('source/vcl/TextEditor/Core/Vcl.TextEditor.LeftMargin.Marks.pas', [('TCustomImageList', 'TImageList')], count=None)
