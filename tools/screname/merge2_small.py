"""TSC merge step 2 (2026-12-06): small classes.
- TSCPersistent folds into TProperty (its only descendant); System.Persistent goes.
- TSCPadding goes: GroupBox/PageControl ContentPadding are Delphi's TPadding.
- TSCFieldDataLink's scan-echo filter moves into Vcl.DBCtrls.TFieldDataLink.
- TSCOpenDialog/TSCSaveDialog: their themed IFileDialog path is TOpenDialog/TSaveDialog.Execute.
- TSCOwnedCollection (RTL's TOwnedCollection can't see controls) -> TControlOwnedCollection."""
import re
from merge_lib import *

# ---------------------------------------------------------------- TSCPersistent -> TProperty
edit('Vcl.PropertyTypes', [
    ('''///   TSCPersistent(변경 알림·배치)에 다음을 특화한다:''',
     '''///   변경 알림·배치(BeginUpdate/EndUpdate·OnChanged)에 더해 다음을 준다:'''),
    ('''///       신설하지 않고 TSCPersistent 의 OnChanged 를 그대로 쓰되, 소유 컨트롤 핸들러가''',
     '''///       신설하지 않고 OnChanged 를 그대로 쓰되, 소유 컨트롤 핸들러가'''),
    ('''uses
  System.Classes,
  System.Persistent;''', '''uses
  System.Classes;'''),
    ('''  TProperty = class(TSCPersistent)
  strict private
    FLastChange: TPropertyChange;
    FOwner: TPersistent;
  protected
''', '''  TProperty = class(TPersistent)
  strict private
    FLastChange: TPropertyChange;
    FOwner: TPersistent;
    FUpdateCount: Integer;
    { 일괄 변경 중에 Changed 가 불렸는지 — 없었으면 EndUpdate 가 알리지 않는다. }
    FChangedPending: Boolean;
    FOnChanged: TNotifyEvent;
  protected
    /// <summary>변경 알림을 발동합니다. BeginUpdate 중이면 지연됩니다.</summary>
    procedure Changed; virtual;
'''),
    ('''    procedure ChangeScale(M, D: Integer); virtual;
''', '''    procedure ChangeScale(M, D: Integer); virtual;
    /// <summary>일괄 변경을 시작합니다. EndUpdate 호출 시까지 Changed 지연.</summary>
    procedure BeginUpdate; virtual;
    /// <summary>일괄 변경을 종료하고, 그동안 바뀐 것이 있으면 Changed 를 발동합니다.</summary>
    procedure EndUpdate; virtual;
'''),
    ('''    property Owner: TPersistent read FOwner;
  end;''', '''    property Owner: TPersistent read FOwner;
    /// <summary>변경 시 호출되는 이벤트.</summary>
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
  end;'''),
    ('''  Changed;   // TSCPersistent.Changed → OnChanged 발화(배치 중이면 지연)''',
     '''  Changed;   // OnChanged 발화(배치 중이면 지연)'''),
    ('''procedure TProperty.ChangeScale(M, D: Integer);''', '''procedure TProperty.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TProperty.Changed;
begin
  if FUpdateCount > 0 then
  begin
    FChangedPending := True;
    Exit;
  end;

  if Assigned(FOnChanged) then
  begin
    FOnChanged(Self);
  end;
end;

procedure TProperty.EndUpdate;
begin
  { 균형이 깨져도 음수로 내려가지 않도록 방어 — 짝 없는 EndUpdate 는 아무것도 알리지 않는다. }
  if FUpdateCount = 0 then
  begin
    Exit;
  end;

  Dec(FUpdateCount);

  { 주의: 묶는 동안 실제로 바뀐 것이 있을 때만 알린다 — 바뀐 것 없는 Begin/End 짝에도 알리면 쓸데없는 다시 그리기·
    다시 읽기와 「수정됨」 표시가 생겼다. }
  if (FUpdateCount = 0) and FChangedPending then
  begin
    FChangedPending := False;
    Changed;
  end;
end;

procedure TProperty.ChangeScale(M, D: Integer);'''),
])
(ROOT / 'source/system/System.Persistent.pas').unlink()
edit('source/vcl/vcl.dpk', [('  System.Persistent,\n', '')])
edit('Vcl.Grid', [('  System.Persistent,\n', '')])

# ---------------------------------------------------------------- TSCPadding -> TPadding
drop_decl('Vcl.PropertyTypes', 'TSCPadding')
p = unit('Vcl.PropertyTypes')
t, bom = read(p)
t, n = re.subn(r"\{\$REGION 'TSCPadding'\}.*?\{\$ENDREGION\}\r?\n(\r?\n)?", '', t, count=1, flags=re.S)
assert n == 1
write(p, t, bom)

edit('Vcl.CheckControls', [
    ('''  Vcl.PropertyTypes,     { TSCPadding — ContentPadding 그룹 프로퍼티 }\n''', ''),
    ('''  FContentPadding := TSCPadding.Create(Self, 10);
  FContentPadding.OnChanged := ContentPaddingChanged;''', '''  FContentPadding := TGroupBoxPadding.Create(Self);
  FContentPadding.OnChange := ContentPaddingChanged;'''),
    ('''    개별 값이 −1 이면 ContentPadding. }''', '''    값은 ContentPadding. }'''),
    ('''  { Effective 가 −1(변별 미지정)을 균일값으로 풀어 준다. 값은 96DPI 논리라 여기서 스케일. }
  Result := MulDiv(FContentPadding.Effective[AIndex], FCurrentPPI, 96);''',
     '''  { 값은 96DPI 논리라 여기서 스케일. }
  var LValue := case AIndex of
    0: FContentPadding.Left;
    1: FContentPadding.Top;
    2: FContentPadding.Right;
    else FContentPadding.Bottom;
  Result := MulDiv(LValue, FCurrentPPI, 96);'''),
])
p = unit('Vcl.CheckControls')
t, bom = read(p)
t = re.sub(r'\bTSCPadding\b', 'TPadding', t)
# the group box's own padding: Delphi's way of another default (like TextEditor's hint padding)
m = re.search(r'^(  ///[^\n]*\r?\n)*^  TGroupBox = class\(', t, re.M)
assert m
nl = '\r\n' if '\r\n' in t else '\n'
decl = nl.join([
    '  /// <summary>그룹 상자의 안쪽 여백 — 기본 10(96DPI 논리 px). 6 이하면 테두리에 붙어 보인다.</summary>',
    '  TGroupBoxPadding = class(TPadding)',
    '  protected',
    '    class procedure InitDefaults(Margins: TMargins); override;',
    '  published',
    '    property Left default 10;',
    '    property Top default 10;',
    '    property Right default 10;',
    '    property Bottom default 10;',
    '  end;', '', ''])
t = t[:m.start()] + decl + t[m.start():]
m = re.search(r'^\{\$REGION \'TGroupBox\'\}', t, re.M) or re.search(r'^constructor TGroupBox\.Create', t, re.M)
assert m
impl = nl.join([
    'class procedure TGroupBoxPadding.InitDefaults(Margins: TMargins);',
    'begin',
    '  Margins.SetBounds(10, 10, 10, 10);',
    'end;', '', ''])
t = t[:m.start()] + impl + t[m.start():]
write(p, t, bom)

edit('Vcl.PageControl', [
    ('''  FContentPadding := TSCPadding.Create(Self, 0);
  FContentPadding.OnChanged := ContentPaddingChanged;''', '''  FContentPadding := TPadding.Create(Self);
  FContentPadding.OnChange := ContentPaddingChanged;'''),
    ('''  FContentPadding.OnChanged := nil;''', '''  FContentPadding.OnChange := nil;'''),
    ('''  Inc(ARect.Left, Sc(FContentPadding.Effective[0]));
  Inc(ARect.Top, Sc(FContentPadding.Effective[1]));
  Dec(ARect.Right, Sc(FContentPadding.Effective[2]));
  Dec(ARect.Bottom, Sc(FContentPadding.Effective[3]));''', '''  Inc(ARect.Left, Sc(FContentPadding.Left));
  Inc(ARect.Top, Sc(FContentPadding.Top));
  Dec(ARect.Right, Sc(FContentPadding.Right));
  Dec(ARect.Bottom, Sc(FContentPadding.Bottom));'''),
])
p = unit('Vcl.PageControl')
t, bom = read(p)
write(p, re.sub(r'\bTSCPadding\b', 'TPadding', t), bom)

# ---------------------------------------------------------------- TSCFieldDataLink -> TFieldDataLink
edit('Vcl.DBCtrls', [
    ('''  protected
    procedure ActiveChanged; override;
    procedure EditingChanged; override;''', '''  protected
    procedure ActiveChanged; override;
    { a grid drawing its rows moves the data set through them (SCIsScanEcho): not a change of this field's record }
    procedure DataSetChanged; override;
    procedure EditingChanged; override;'''),
    ('''implementation

procedure TFieldDataLink.SetFieldName''', '''implementation

uses
  Vcl.DataSetBinding;

procedure TFieldDataLink.DataSetChanged;
begin
  if SCIsScanEcho(DataSet) then
    Exit;
  inherited;
end;

procedure TFieldDataLink.SetFieldName'''),
])
p = unit('Vcl.DbFieldLink')
t, bom = read(p)
t, n = re.subn(r'type\r?\n  \{ 필드 하나에 묶인 컨트롤의 링크\..*?^procedure TSCFieldDataLink\.DataSetChanged;.*?^end;\r?\n\r?\n', '', t, count=1, flags=re.S | re.M)
assert n == 1
t = re.sub(r'\bTSCFieldDataLink\b', 'TFieldDataLink', t)
write(p, t, bom)

# ---------------------------------------------------------------- file dialogs
p = unit('Vcl.CommonDialogs')
t, bom = read(p)
t, n = re.subn(r'(\r?\n)type\r?\n(  ///[^\n]*\r?\n)*  TSCOpenDialog = class\(TOpenDialog\).*?^  end;\r?\n\r?\n(  ///[^\n]*\r?\n)*  TSCSaveDialog = class\(TSCOpenDialog\).*?^  end;\r?\n',
               r'''\1/// <summary>
///   <c>TOpenDialog</c>·<c>TSaveDialog</c> 의 <c>Execute</c>: OS 파일 대화상자(IFileDialog)를 현재 테마의 밝기에 맞춰 띄운다.
/// </summary>
function RunThemedFileDialog(ADialog: TOpenDialog; ASave: Boolean): Boolean;
''', t, count=1, flags=re.S | re.M)
assert n == 1
t, n = re.subn(r"\{\$REGION 'TSCOpenDialog'\}.*?\{\$REGION 'TSCSaveDialog'\}.*?\{\$ENDREGION\}\r?\n",
               '''function RunThemedFileDialog(ADialog: TOpenDialog; ASave: Boolean): Boolean;
begin
  { 주의: 파일 대화상자는 칠하지 않는다(ATint=False) — 셸 뷰가 우리 색을 못 받아
    한 창 안에서 색이 갈라진다. 여기서는 밝게/어둡게까지가 상한이다. }
  SCBeginNativeDialogTheming(False);
  try
    Result := RunNativeFileDialog(ADialog, ASave);
  finally
    SCEndNativeDialogTheming;
  end;
end;
''', t, count=1, flags=re.S)
assert n == 1
# Win10+ only: IFileDialog is always there, no fallback (it was the only use)
t, n = re.subn(r'\{ 우리가 IFileDialog 로 끼어들어도 되는 상황인가\..*?^function SCFileDialogTakeover: Boolean;\r?\nbegin.*?^end;\r?\n\r?\n', '', t, count=1, flags=re.S | re.M)
assert n == 1
t, n = re.subn(r'\{ 주의: <b>이 함수는 물러설 줄 모른다.*?\}\r?\nfunction RunNativeFileDialog\(ADialog: TSCOpenDialog;',
               'function RunNativeFileDialog(ADialog: TOpenDialog;', t, count=1, flags=re.S)
assert n == 1
write(p, t, bom)
assert 'SCFileDialogTakeover' not in read(p)[0], 'SCFileDialogTakeover still used'

edit('Vcl.Dialogs', [
    ('''function TOpenDialog.TaskModalDialog(DialogFunc: Pointer; var DialogData): Bool;
begin
  Result := inherited Execute(FParentWnd);''', '''function TOpenDialog.TaskModalDialog(DialogFunc: Pointer; var DialogData): Bool;
begin
  SCApplyAppMode;
  Result := inherited Execute(FParentWnd);'''),
    ('''function TOpenDialog.Execute(ParentWnd: HWND): Boolean;
begin
  Result := DoExecute(@Winapi.CommDlg.GetOpenFileNameW, ParentWnd);''', '''function TOpenDialog.Execute(ParentWnd: HWND): Boolean;
begin
  Result := RunThemedFileDialog(Self, False);'''),
    ('''function TSaveDialog.Execute(ParentWnd: Winapi.Windows.HWND): Boolean;
begin
  Result := DoExecute(@Winapi.CommDlg.GetSaveFileNameW, ParentWnd);''', '''function TSaveDialog.Execute(ParentWnd: Winapi.Windows.HWND): Boolean;
begin
  Result := RunThemedFileDialog(Self, True);'''),
    ('''uses
  Winapi.CommDlg, Win32.System.Com, Win32.Macros;''', '''uses
  Winapi.CommDlg, Win32.System.Com, Win32.Macros, Vcl.CommonDialogs;'''),
])

# ---------------------------------------------------------------- names
print('renamed', rename_words({'TSCOpenDialog': 'TOpenDialog', 'TSCSaveDialog': 'TSaveDialog',
                               'TSCOwnedCollection': 'TControlOwnedCollection'}))
