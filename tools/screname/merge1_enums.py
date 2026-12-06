"""TSC merge step 1 (2026-12-06): enums that are Delphi's under another name, TSCColor's name,
the border line styles."""
import re
from merge_lib import *

# ---- declarations that go: the Delphi type takes their place
drop_decl('Vcl.Canvas', 'TSCFontStyles')
drop_decl('Vcl.Canvas', 'TSCFontStyle')
drop_decl('Vcl.Canvas', 'TSCTextAlign')
drop_decl('Vcl.Bevel', 'TSCBevelStyle')
drop_decl('Vcl.RangeControls', 'TSCScrollBarKind')
drop_decl('Vcl.Ime', 'TSCImeMode')
drop_decl('Vcl.ControlBase', 'TBorderLineStyle')

# ---- TBorder.LineStyle: the [Deprecated] mirror of Style, used nowhere
p = unit('Vcl.ControlBase')
t, bom = read(p)
for pat in (r'^    function  GetLineStyle: TBorderLineStyle;\r?\n',
            r'^    procedure SetLineStyle\(const AValue: TBorderLineStyle\);\r?\n',
            r'^    /// <summary>\r?\n    ///   \[Deprecated\] Style 로 대체됨\.[^\n]*\r?\n[^\n]*\r?\n    /// </summary>\r?\n    property LineStyle:[^\n]*\r?\n',
            r'^function TBorder\.GetLineStyle: TBorderLineStyle;.*?^end;\r?\n\r?\n',
            r'^procedure TBorder\.SetLineStyle\(const AValue: TBorderLineStyle\);.*?^end;\r?\n\r?\n'):
    t, n = re.subn(pat, '', t, count=1, flags=re.M | re.S)
    assert n == 1, pat
write(p, t, bom)

# ---- the svg anchors were indexed by the old order (left, center, right); TAlignment is (left, right, center)
edit('Vcl.Svg', [('ANCHORS: array[TSCTextAlign] of TSvgTextAnchor = (taStart, taMiddle, taEnd);',
                  'ANCHORS: array[TAlignment] of TSvgTextAnchor = (taStart, taEnd, taMiddle);')])
edit('Vcl.Canvas', [('그래서 <c>TSCTextAlign</c>(가로)과 <b>짝</b>이 되는 이름을 골랐다.',
                     '그래서 가로 정렬 <c>TAlignment</c> 과 <b>짝</b>이 되는 이름을 골랐다.')])

# ---- Vcl.Ime: Delphi's TImeMode (Vcl.Controls); the language-named modes fold onto native/alpha
edit('Vcl.Ime', [
    ('''///   다른 로케일의 Windows 에서 뜻이 달라진다. 여기서는 <c>imeNative</c> 로 부른다.</para>''',
     '''///   다른 로케일의 Windows 에서 뜻이 달라진다. 그래서 델파이의 <c>TImeMode</c> 를 받되
///   언어 이름이 붙은 값(<c>imHira</c>·<c>imHanguel</c> ...)과 <c>imOpen</c> 은 모두 활성 입력기의
///   <b>모국어 모드</b>로, <c>imClose</c>·<c>imSAlpha</c>·<c>imAlpha</c> 는 영문 모드로 다룬다.</para>'''),
    ('''  System.Types,
  Winapi.Windows,
  Winapi.Imm;''', '''  System.Types,
  Winapi.Windows,
  Winapi.Imm,
  Vcl.Controls;'''),
    ('''  TImeModeHelper = record helper for TSCImeMode''', '''  TImeModeHelper = record helper for TImeMode'''),
    ('''    /// <summary>입력기 모드의 열거형 이름을 반환한다. 정의되지 않은 값은 <c>imeDefault</c>로 반환한다.</summary>''',
     '''    /// <summary>입력기 모드의 열거형 이름을 반환한다.</summary>'''),
])
p = unit('Vcl.Ime')
t, bom = read(p)
t, n = re.subn(r'function TImeModeHelper\.ToString: string;\r?\nbegin.*?^end;',
               'function TImeModeHelper.ToString: string;\nbegin\n  Result := GetEnumName(TypeInfo(TImeMode), Ord(Self));\nend;',
               t, count=1, flags=re.M | re.S)
assert n == 1
t, n = re.subn(r'(\r?\n)    imeAlpha:(\r?\n)', r'\1    imClose, imSAlpha, imAlpha:\2', t, count=1)
assert n == 1
t, n = re.subn(r'(\r?\n)    imeNative:(\r?\n)', r'\1    imOpen, imHira, imSKata, imKata, imChinese, imSHanguel, imHanguel:\2', t, count=1)
assert n == 1
t, n = re.subn(r'^implementation\r?\n', 'implementation\n\nuses\n  System.TypInfo;\n', t, count=1, flags=re.M)
assert n == 1
write(p, t, bom)

add_uses('Vcl.Bevel', 'Vcl.Controls', 'Vcl.ExtCtrls')

# ---- color constants of TSCColor: argb prefix (cla is System.UIConsts' TAlphaColor)
p = unit('Vcl.Canvas')
t, bom = read(p)
consts = sorted(set(re.findall(r'^\s*(scl[A-Z]\w*)\s*:\s*TSCColor\s*=', t, re.M)))
assert consts

renames = {
    'TSCFontStyles': 'TFontStyles', 'TSCFontStyle': 'TFontStyle',
    'sfsBold': 'fsBold', 'sfsItalic': 'fsItalic', 'sfsUnderline': 'fsUnderline', 'sfsStrikeOut': 'fsStrikeOut',
    'TSCTextAlign': 'TAlignment', 'staLeft': 'taLeftJustify', 'staCenter': 'taCenter', 'staRight': 'taRightJustify',
    'TSCBevelStyle': 'TBevelStyle', 'bvsLowered': 'bsLowered', 'bvsRaised': 'bsRaised',
    'TSCScrollBarKind': 'TScrollBarKind', 'sbkHorizontal': 'sbHorizontal', 'sbkVertical': 'sbVertical',
    'TSCImeMode': 'TImeMode', 'imeDefault': 'imDontCare', 'imeDisabled': 'imDisable', 'imeAlpha': 'imSAlpha', 'imeNative': 'imOpen',
    'TSCColor': 'TColorArgb',
    'TSCBorderStyle': 'TBorderLineStyle',
}
for v in ('None', 'Solid', 'Dashed', 'Dotted', 'Double', 'Groove', 'Inset', 'Underline', 'FocusAccent', 'Shadow', 'AccentBar'):
    renames['sbs' + v] = 'bls' + v
for c in consts:
    renames[c] = 'argb' + c[3:]
print('renamed', rename_words(renames), 'color constants', len(consts))
