unit CustomerSelfTest;

{ Headless check of the customers screen against a running server:

    CustomersApp --selftest <result.json> --url <base url> [--shot <file.bmp>]

  Drives the screen through real window messages (mouse and keyboard), not
  through method calls, then checks the server's data with a separate data
  window. Writes one JSON object per check and sets ExitCode (0 = all pass). }

interface

function RunSelfTest: Boolean;

implementation

uses
  SysUtils, Classes, Win32.Foundation, Win32.UI.WindowsAndMessaging, Win32.UI.Input.KeyboardAndMouse,
  Win32.UI.HiDpi, Win32.System.SystemServices, Win32.System.Threading, Win32.Graphics.Gdi, Win32.Macros, Vcl.Base.Controls, Vcl.Base.Forms,
  Vcl.Styles, Vcl.Base.StdCtrls, Vcl.Edit, Vcl.Grids, Vcl.DataWindow, CustomerForm,
  Vcl.Automation, System.JsonDataObjects;

function Arg(const AName: string): string;
var
  I: Integer;
begin
  for I := 1 to ParamCount - 1 do
    if ParamStr(I) = AName then
      Exit(ParamStr(I + 1));
  Result := '';
end;

type
  TChecks = class
    Lines: TStringList;
    Failed: Integer;
    procedure Check(AOk: Boolean; const AName, ADetail: string);
  end;

function JsonStr(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(S, '\', '\\', [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"';
end;

{ Every keyboard, character, IME and button message the form's thread takes
  from its queue, with the check it preceded: a failed check comes with the
  input that led to it (out\selftest.json.trace.txt). Messages the test posts
  have lParam 0 or 1; hardware input carries a scan code. }
var
  GTrace: TStringList;
  GHook, GSentHook: HHOOK;

{ activation messages sent to the form (not queued): who takes the foreground }
function TraceSent(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
var
  M: ^CWPSTRUCT;
begin
  if (ACode >= 0) and Assigned(GTrace) then
  begin
    M := Pointer(ALParam);
    if (M^.message = WM_ACTIVATE) or (M^.message = WM_NCACTIVATE) or (M^.message = WM_ACTIVATEAPP) or
      (M^.message = WM_SETFOCUS) then
      GTrace.Add(Format('  sent msg=$%.4x w=$%x l=$%x hwnd=$%x foreground=$%x', [M^.message, M^.wParam, M^.lParam,
        M^.hwnd, GetForegroundWindow]));
  end;
  Result := CallNextHookEx(GSentHook, ACode, AWParam, ALParam);
end;

function TraceInput(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
var
  M: PMSG;
begin
  if (ACode >= 0) and (AWParam = PM_REMOVE) and Assigned(GTrace) then
  begin
    M := PMSG(ALParam);
    if ((M^.message >= WM_KEYFIRST) and (M^.message <= WM_KEYLAST)) or (M^.message = WM_IME_CHAR) or
      (M^.message = WM_LBUTTONDOWN) or (M^.message = WM_LBUTTONUP) or (M^.message = WM_LBUTTONDBLCLK) then
      GTrace.Add(Format('  t=%d msg=$%.4x w=$%x l=$%x hwnd=$%x', [M^.time, M^.message, M^.wParam, M^.lParam, M^.hwnd]));
  end;
  Result := CallNextHookEx(GHook, ACode, AWParam, ALParam);
end;

procedure TChecks.Check(AOk: Boolean; const AName, ADetail: string);
begin
  if Assigned(GTrace) then
    GTrace.Add(Format('%s %s [%s] foreground=%s', [BoolToStr(AOk, 'ok  ', 'FAIL'), AName, ADetail,
      BoolToStr(GetForegroundWindow = CustomerFormInstance.Handle, True)]));
  if not AOk then Inc(Failed);
  Lines.Add(Format('{"check":%s,"pass":%s,"detail":%s}',
    [JsonStr(AName), BoolToStr(AOk, 'true', 'false'), JsonStr(ADetail)]));
end;

{ Input through the window, at a control's position (DIP -> pixels). }
procedure Click(AControl: TControl; AX, AY: Single; ADouble: Boolean = False);
var
  F: TForm;
  OX, OY, S: Single;
  P: LPARAM;
begin
  F := GetParentForm(AControl);
  AControl.FormOrigin(OX, OY);
  S := GetDpiForWindow(F.Handle) / 96;
  P := MAKELPARAM(Round((OX + AX) * S), Round((OY + AY) * S));
  if ADouble then
    PostMessageW(F.Handle, WM_LBUTTONDBLCLK, MK_LBUTTON, P)
  else
  begin
    PostMessageW(F.Handle, WM_LBUTTONDOWN, MK_LBUTTON, P);
    PostMessageW(F.Handle, WM_LBUTTONUP, 0, P);
  end;
  Application.ProcessMessages;
end;

procedure TypeText(AForm: TForm; const AText: string);
var
  C: Char;
begin
  for C in AText do
    PostMessageW(AForm.Handle, WM_CHAR, Ord(C), 0);
  Application.ProcessMessages;
end;

procedure PressKey(AForm: TForm; AKey: Word);
begin
  PostMessageW(AForm.Handle, WM_KEYDOWN, AKey, 0);
  Application.ProcessMessages;
end;

function Pick(ACond: Boolean; const AYes, ANo: string): string;
begin
  if ACond then Result := AYes else Result := ANo;
end;

{ Dark pixels (text) inside a control, from a screenshot of its form: whether
  something is actually drawn there, not only held in a property. }
function InkIn(AForm: TForm; AControl: TControl; const AFile: string): Integer;
var
  S: TFileStream;
  W, H, X, Y, X0, Y0, X1, Y1: Integer;
  Px: array of Cardinal;
  OX, OY, Sc: Single;
  C: Cardinal;
begin
  Result := 0;
  AForm.SaveScreenshot(AFile);
  S := TFileStream.Create(AFile, fmOpenRead);
  try
    S.Position := 18;
    S.ReadBuffer(W, 4);
    S.ReadBuffer(H, 4);
    SetLength(Px, W * H);
    S.Position := 14 + 40;
    S.ReadBuffer(Px[0], W * H * 4);
  finally
    S.Free;
  end;
  Sc := AForm.Scale;
  AControl.FormOrigin(OX, OY);
  { inside the border, rows bottom-up }
  X0 := Round((OX + 3) * Sc); X1 := Round((OX + AControl.Width - 3) * Sc);
  Y0 := Round((OY + 3) * Sc); Y1 := Round((OY + AControl.Height - 3) * Sc);
  for Y := Y0 to Y1 - 1 do
    for X := X0 to X1 - 1 do
      if (X >= 0) and (X < W) and (Y >= 0) and (Y < H) then
      begin
        C := Px[(H - 1 - Y) * W + X];
        if ((C and $FF) + ((C shr 8) and $FF) + ((C shr 16) and $FF)) < 300 then
          Inc(Result);
      end;
end;

{ The color drawn at a point of the form (DIP), from a screenshot. }
function PixelAt(AForm: TForm; X, Y: Single; const AFile: string): Cardinal;
var
  S: TFileStream;
  W, H, PX, PY: Integer;
  C: Cardinal;
begin
  AForm.SaveScreenshot(AFile);
  S := TFileStream.Create(AFile, fmOpenRead);
  try
    S.Position := 18;
    S.ReadBuffer(W, 4);
    S.ReadBuffer(H, 4);
    PX := Round(X * AForm.Scale);
    PY := Round(Y * AForm.Scale);
    S.Position := 14 + 40 + ((H - 1 - PY) * W + PX) * 4;
    S.ReadBuffer(C, 4);
  finally
    S.Free;
  end;
  Result := C and $FFFFFF;
end;

procedure MoveMouse(AForm: TForm; X, Y: Single);
begin
  PostMessageW(AForm.Handle, WM_MOUSEMOVE, 0, MAKELPARAM(Round(X * AForm.Scale), Round(Y * AForm.Scale)));
  Application.ProcessMessages;
end;

function Hex(C: Cardinal): string;
begin
  Result := '#' + SysUtils.LowerCase(SysUtils.IntToHex(C and $FFFFFF, 6));
end;

{ Every CSS color form against known values (the CSS Color 4 examples:
  the oklch/oklab/lab/lch forms of sRGB red). Each entry: text, $RRGGBB,
  alpha, tolerance per channel. }
function ColorChecks(out ADetail: string): Boolean;
type
  TCase = record Text: string; Rgb: Cardinal; A: Single; Tol: Integer; end;
const
  Cases: array[0..22] of TCase = (
    (Text: '#0067c0'; Rgb: $0067C0; A: 1; Tol: 0),
    (Text: '#06c'; Rgb: $0066CC; A: 1; Tol: 0),
    (Text: '#0067c080'; Rgb: $0067C0; A: 128 / 255; Tol: 0),
    (Text: '#f008'; Rgb: $FF0000; A: 136 / 255; Tol: 0),
    (Text: 'rgb(0 103 192)'; Rgb: $0067C0; A: 1; Tol: 0),
    (Text: 'rgb(0 103 192 / 50%)'; Rgb: $0067C0; A: 0.5; Tol: 0),
    (Text: 'rgba(0, 103, 192, 0.25)'; Rgb: $0067C0; A: 0.25; Tol: 0),
    (Text: 'rgb(100% 50% 0%)'; Rgb: $FF8000; A: 1; Tol: 1),
    (Text: 'hsl(210 100% 50%)'; Rgb: $0080FF; A: 1; Tol: 1),
    (Text: 'hsl(0.5turn 100% 50%)'; Rgb: $00FFFF; A: 1; Tol: 0),
    (Text: 'hsla(120, 100%, 25%, 0.5)'; Rgb: $008000; A: 0.5; Tol: 1),
    (Text: 'hwb(210 0% 0%)'; Rgb: $0080FF; A: 1; Tol: 1),
    (Text: 'hwb(0 100% 100%)'; Rgb: $808080; A: 1; Tol: 1),
    (Text: 'oklch(62.8% 0.2577 29.23)'; Rgb: $FF0000; A: 1; Tol: 2),
    (Text: 'oklab(0.628 0.2249 0.1258)'; Rgb: $FF0000; A: 1; Tol: 2),
    (Text: 'lab(54.29% 80.8 69.89)'; Rgb: $FF0000; A: 1; Tol: 2),
    (Text: 'lch(54.29% 106.84 40.85)'; Rgb: $FF0000; A: 1; Tol: 2),
    (Text: 'oklch(1 0 0)'; Rgb: $FFFFFF; A: 1; Tol: 1),
    (Text: 'rebeccapurple'; Rgb: $663399; A: 1; Tol: 0),
    (Text: 'transparent'; Rgb: 0; A: 0; Tol: 0),
    (Text: 'color-mix(in srgb, red 50%, blue)'; Rgb: $800080; A: 1; Tol: 1),
    (Text: 'color-mix(in srgb, white 25%, black)'; Rgb: $404040; A: 1; Tol: 1),
    (Text: 'color-mix(in oklab, white, white)'; Rgb: $FFFFFF; A: 1; Tol: 1));
var
  K: TCase;
  C: TStyleColor;
  Bad: string;

  function Near(X, Y: Cardinal; ATol: Integer): Boolean;
  var
    S: Integer;
  begin
    for S in [0, 8, 16] do
      if Abs(Integer((X shr S) and $FF) - Integer((Y shr S) and $FF)) > ATol then
        Exit(False);
    Result := True;
  end;

begin
  Bad := '';
  for K in Cases do
    try
      C := CssColor(K.Text);
      if not Near(C.Rgb, K.Rgb, K.Tol) or (Abs(C.A - K.A) > 0.01) then
        Bad := Bad + Format('%s -> %s/%.2f; ', [K.Text, Hex(C.Rgb), C.A]);
    except
      on E: Exception do Bad := Bad + K.Text + ': ' + E.Message + '; ';
    end;
  { not a color }
  try
    CssColor('rgb(1 2)');
    Bad := Bad + 'rgb(1 2) accepted; ';
  except
  end;
  ADetail := Bad;
  if Bad = '' then ADetail := Format('%d forms', [Length(Cases)]);
  Result := Bad = '';
end;

{ CSS: the cascade (default < application < form < inline), parts,
  inheritance, :hover from a real mouse move, what is drawn, a theme. }
procedure CssChecks(T: TChecks; F: TCustomerForm; const AShot: string);
var
  S: TStyle;
  X, Y: Single;
  Px: Cardinal;
  Detail: string;
begin
  T.Check(ColorChecks(Detail), 'css: color syntax (hex, rgb, hsl, hwb, oklch, oklab, lab, lch, color-mix, names)', Detail);
  S := F.SaveButton.ComputedStyle;
  T.Check((S.Background.Rgb = $0067C0) and (S.Color.Rgb = $FFFFFF), 'css: form sheet (#SaveButton, var(--accent) from app.css)',
    Hex(S.Background.Rgb) + ' on ' + Hex(S.Color.Rgb));
  S := F.RetrieveButton.ComputedStyle;
  T.Check((S.BorderRadius = 6) and (S.Background.Rgb = $FDFDFD), 'css: app sheet over the default (Button radius), default background',
    Format('radius %g, %s', [S.BorderRadius, Hex(S.Background.Rgb)]));
  S := F.AddButton.ComputedStyle;
  T.Check(S.BorderRadius = 0, 'css: the control''s own Style comes last', Format('radius %g', [S.BorderRadius]));
  S := F.Title.ComputedStyle;
  T.Check((S.FontSize = 20) and (S.FontWeight = 600) and (S.FontFamily = 'Segoe UI'), 'css: #Title font, family inherited from :root',
    Format('%g px, %d, %s', [S.FontSize, S.FontWeight, S.FontFamily]));
  S := F.Grid.ComputedStyle('header');
  T.Check((S.FontWeight = 700) and (S.Background.Rgb = $F5F5F5), 'css: Grid::header part', Format('%d, %s', [S.FontWeight, Hex(S.Background.Rgb)]));
  T.Check(F.SearchLabel.ComputedStyle.TextAlign = txEnd, 'css: text-align right', '');
  { :hover through a real mouse message }
  F.RetrieveButton.FormOrigin(X, Y);
  MoveMouse(F, X + 10, Y + 10);
  S := F.RetrieveButton.ComputedStyle;
  T.Check(S.Background.Rgb = $F0F6FC, 'css: :hover after a mouse move', Hex(S.Background.Rgb));
  F.Title.FormOrigin(X, Y);
  MoveMouse(F, X + 2, Y + 2);
  T.Check(F.RetrieveButton.ComputedStyle.Background.Rgb = $FDFDFD, 'css: :hover ends when the mouse leaves',
    Hex(F.RetrieveButton.ComputedStyle.Background.Rgb));
  { drawn: inside the save button, away from its text and border }
  F.SaveButton.FormOrigin(X, Y);
  F.RequestPaint;
  Application.ProcessMessages;
  Px := PixelAt(F, X + 8, Y + F.SaveButton.Height / 2, AShot + '.css.bmp');
  T.Check(Px = $0067C0, 'css: the save button is drawn in the accent color', Hex(Px));
  { a theme at run time: the application's sheet replaced }
  SetAppStyleText(':root { --accent: #c42b1c; } Button { border-radius: 6px; }', 'theme.css');
  F.RequestPaint;
  Application.ProcessMessages;
  Px := PixelAt(F, X + 8, Y + F.SaveButton.Height / 2, AShot + '.css.bmp');
  T.Check(Px = $C42B1C, 'css: a new application sheet at run time (accent changed)', Hex(Px));
  SetAppStyleText(':root { --accent: #0067c0; } Button { border-radius: 6px; }', 'app.css');
  F.RequestPaint;
  Application.ProcessMessages;
end;

{ What Windows hears from WM_NCHITTEST at a point of the form (DIP). }
{ light and dark: light-dark() in the default sheet, @media in the
  application's, the theme button cycling system -> light -> dark }
procedure ThemeChecks(T: TChecks; F: TCustomerForm; const AShot: string);
const
  Sheet = ':root { --accent: #0067c0; } ' +
    '@media (prefers-color-scheme: dark) { :root { --accent: #4ca0e0; } } ' +
    'Button { border-radius: 6px; }';
var
  X, Y, SaveX, SaveY: Single;

  function Background: Cardinal;
  begin
    F.RequestPaint;
    Application.ProcessMessages;
    { the form's own background, right of the buttons }
    Result := PixelAt(F, F.Width - 20, F.SaveButton.Top + 10, AShot + '.theme.bmp');
  end;

  function SaveFill: Cardinal;
  begin
    Result := PixelAt(F, SaveX + 8, SaveY + F.SaveButton.Height / 2, AShot + '.theme.bmp');
  end;

begin
  SetAppStyleText(Sheet, 'app.css');
  F.SaveButton.FormOrigin(SaveX, SaveY);
  Application.ColorScheme := csLight;
  var LightBack := Background;
  var LightSave := SaveFill;
  T.Check((LightBack = $F3F3F3) and (LightSave = $0067C0), 'theme: light background and accent',
    Hex(LightBack) + ' ' + Hex(LightSave));
  Application.ColorScheme := csDark;
  var DarkBack := Background;
  var DarkSave := SaveFill;
  T.Check(DarkBack = $202020, 'theme: dark background (light-dark in the default sheet)', Hex(DarkBack));
  T.Check(F.Title.ComputedStyle.Color.Rgb = $F3F3F3, 'theme: light text on dark',
    Hex(F.Title.ComputedStyle.Color.Rgb));
  T.Check(DarkSave = $4CA0E0, 'theme: @media (prefers-color-scheme: dark) in the application sheet', Hex(DarkSave));
  T.Check(F.Grid.ComputedStyle('header').Background.Rgb = $262626, 'theme: grid header part in dark',
    Hex(F.Grid.ComputedStyle('header').Background.Rgb));
  { the button in the title bar: dark -> system -> light }
  F.ThemeButton.FormOrigin(X, Y);
  Click(F.ThemeButton, 10, 10);
  var AfterOne := F.ThemeButton.Caption;
  Click(F.ThemeButton, 10, 10);
  T.Check((AfterOne = '시스템') and (F.ThemeButton.Caption = '라이트') and (Application.ColorScheme = csLight) and
    (Background = $F3F3F3), 'theme: the title bar button cycles system, light, dark',
    $'{AfterOne} -> {F.ThemeButton.Caption}');
  Application.ColorScheme := csLight;
end;

function NcHit(AForm: TForm; X, Y: Single): LRESULT;
var
  P: TPoint;
begin
  P := Point(Round(X * AForm.Scale), Round(Y * AForm.Scale));
  ClientToScreen(AForm.Handle, P);
  Result := SendMessageW(AForm.Handle, WM_NCHITTEST, 0, LPARAM(Cardinal(Word(SmallInt(P.Y))) shl 16 or Word(SmallInt(P.X))));
end;

{ The form's own title bar: the client area takes the window, Windows gets
  caption / client / button answers, CSS paints the buttons' states. }
procedure TitleBarChecks(T: TChecks; F: TCustomerForm; const AShot: string);
var
  TB: TTitleBar;
  R: TRect;
  P: TPoint;
  X, Y: Single;
  Hits: string;
  Ok: Boolean;
  Px: Cardinal;
  Close: TCaptionButton;

  procedure Expect(const AWhat: string; AX, AY: Single; AWant: LRESULT);
  var
    H: LRESULT;
  begin
    H := NcHit(F, AX, AY);
    Hits := Hits + Format('%s=%d ', [AWhat, H]);
    if H <> AWant then Ok := False;
  end;

begin
  TB := F.TitleBar;
  T.Check(Assigned(TB), 'titlebar: the form has its own title bar', '');
  if not Assigned(TB) then
    Exit;
  { the client area starts at the top of the window }
  GetWindowRect(F.Handle, R);
  P := Point(0, 0);
  ClientToScreen(F.Handle, P);
  T.Check(P.Y = R.Top, 'titlebar: the client area takes the top of the window', Format('client top %d, window top %d', [P.Y, R.Top]));
  { hit tests }
  Ok := True;
  Hits := '';
  Expect('caption', 200, 16, HTCAPTION);
  F.SearchLabel.FormOrigin(X, Y);
  Expect('label', X + 5, Y + 10, HTCAPTION);
  F.SearchEdit.FormOrigin(X, Y);
  Expect('edit', X + 10, Y + 10, HTCLIENT);
  TB.Button(cbMinimize).FormOrigin(X, Y);
  Expect('min', X + 20, Y + 16, HTMINBUTTON);
  TB.Button(cbMaximize).FormOrigin(X, Y);
  Expect('max', X + 20, Y + 16, HTMAXBUTTON);
  TB.Button(cbClose).FormOrigin(X, Y);
  Expect('close', X + 20, Y + 16, HTCLOSE);
  Expect('top edge', 200, 1, HTTOP);
  F.Grid.FormOrigin(X, Y);
  Expect('grid', X + 50, Y + 50, HTCLIENT);
  T.Check(Ok, 'titlebar: hit tests (caption, label, edit, buttons, top edge, content)', SysUtils.Trim(Hits));
  { the close button's :hover, from a non-client mouse move }
  Close := TB.Button(cbClose);
  Close.FormOrigin(X, Y);
  P := Point(Round((X + 20) * F.Scale), Round((Y + 16) * F.Scale));
  ClientToScreen(F.Handle, P);
  { sent, and checked before the queue runs: the real cursor is not over this
    off-screen window, so the WM_NCMOUSELEAVE that mouse tracking posts comes
    right after }
  SendMessageW(F.Handle, WM_NCMOUSEMOVE, HTCLOSE, LPARAM(Cardinal(Word(SmallInt(P.Y))) shl 16 or Word(SmallInt(P.X))));
  Px := PixelAt(F, X + 4, Y + 4, AShot + '.titlebar.bmp');
  T.Check((Close.ComputedStyle.Background.Rgb = $C42B1C) and (Px = $C42B1C), 'titlebar: CaptionButton.close:hover (CSS and drawn)',
    Hex(Close.ComputedStyle.Background.Rgb) + ' drawn ' + Hex(Px));
  Application.ProcessMessages;
  T.Check(Close.ComputedStyle.Background.A = 0, 'titlebar: hover ends when the mouse leaves', '');
  { the caption and the icons are drawn }
  T.Check(InkIn(F, TB, AShot + '.titlebar.bmp') > 60, 'titlebar: caption and window buttons drawn',
    IntToStr(InkIn(F, TB, AShot + '.titlebar.bmp')) + ' dark pixels');
end;

{ Random keys into an edit, as posted messages, against a model of the text
  and the caret. Fixed seed: a failure is reproducible. False with the first
  difference in ADetail. }
function RandomEditing(AForm: TForm; AEdit: TEdit; ACount: Integer; out ADetail: string): Boolean;
const
  Chars = 'abcXYZ019 -가나다박지호';
var
  Model: string;
  Caret, I, Op: Integer;
  C: Char;
  Desc: string;
begin
  RandSeed := 20261127;
  AEdit.Text := '';
  PressKey(AForm, VK_HOME);
  Model := '';
  Caret := 0;
  for I := 1 to ACount do
  begin
    Op := Random(10);
    case Op of
      0..4:
        begin
          C := Chars[Random(Length(Chars)) + 1];
          PostMessageW(AForm.Handle, WM_CHAR, Ord(C), 0);
          Insert(C, Model, Caret + 1);
          Inc(Caret);
          Desc := 'char ' + C;
        end;
      5:
        begin
          PostMessageW(AForm.Handle, WM_KEYDOWN, VK_BACK, 0);
          if Caret > 0 then begin Delete(Model, Caret, 1); Dec(Caret); end;
          Desc := 'backspace';
        end;
      6:
        begin
          PostMessageW(AForm.Handle, WM_KEYDOWN, VK_DELETE, 0);
          if Caret < Length(Model) then Delete(Model, Caret + 1, 1);
          Desc := 'delete';
        end;
      7:
        begin
          PostMessageW(AForm.Handle, WM_KEYDOWN, VK_LEFT, 0);
          if Caret > 0 then Dec(Caret);
          Desc := 'left';
        end;
      8:
        begin
          PostMessageW(AForm.Handle, WM_KEYDOWN, VK_RIGHT, 0);
          if Caret < Length(Model) then Inc(Caret);
          Desc := 'right';
        end;
    else
      if Random(2) = 0 then
      begin
        PostMessageW(AForm.Handle, WM_KEYDOWN, VK_HOME, 0);
        Caret := 0;
        Desc := 'home';
      end
      else
      begin
        PostMessageW(AForm.Handle, WM_KEYDOWN, VK_END, 0);
        Caret := Length(Model);
        Desc := 'end';
      end;
    end;
    Application.ProcessMessages;
    if (AEdit.Text <> Model) or (AEdit.SelStart <> Caret) then
    begin
      ADetail := Format('key %d (%s): text "%s" caret %d, expected "%s" caret %d',
        [I, Desc, AEdit.Text, AEdit.SelStart, Model, Caret]);
      Exit(False);
    end;
  end;
  ADetail := Format('%d keys, final "%s"', [ACount, Model]);
  Result := True;
end;

{ Run the UI Automation client (tools\uia\uia.ps1) against the form from
  another process, pumping messages meanwhile: UIA asks the window for its
  element and the actions run on this thread. Returns its JSON report. }
function RunUia(const AScript: string; AWnd: HWND; const AOut: string; const ASteps: array of string): string;
var
  Cmd: UnicodeString;
  SI: STARTUPINFOW;
  PI: PROCESS_INFORMATION;
  S: string;
  L: TStringList;
begin
  Cmd := $'powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{AScript}" -Hwnd {NativeUInt(AWnd)} -Out "{AOut}"';
  for S in ASteps do
    Cmd := Cmd + ' "' + S + '"';
  DeleteFile(AOut);
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  if not CreateProcessW(nil, PWideChar(Cmd), nil, nil, False, CREATE_NO_WINDOW, nil, nil, SI, PI) then
    Exit('{"ok":false,"steps":[{"step":"start powershell","ok":false}]}');
  try
    Application.PumpUntil(function: Boolean begin Result := WaitForSingleObject(PI.hProcess, 0) = WAIT_OBJECT_0 end, 90000);
  finally
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread);
  end;
  if not FileExists(AOut) then
    Exit('{"ok":false,"steps":[{"step":"report","ok":false,"error":"no report"}]}');
  L := TStringList.Create;
  try
    L.LoadFromFile(AOut, TEncoding.UTF8);
    Result := L.Text;
  finally
    L.Free;
  end;
end;

{ The element with this AutomationId in a "tree" step's list, or nil. }
function UiaElement(ATree: TJsonArray; const AId: string): TJsonObject;
begin
  for var Index := 0 to ATree.Count - 1 do
    if (ATree.Types[Index] = jdtObject) and (ATree.O[Index].S['id'] = AId) then
      Exit(ATree.O[Index]);
  Result := nil;
end;

procedure UiaChecks(T: TChecks; F: TCustomerForm; const AScript, AOut: string);
var
  Tree: TJsonArray;

  function Kind(const AId: string): string;
  begin
    var X := UiaElement(Tree, AId);
    Result := if X = nil then 'missing' else X.S['type'];
  end;

begin
  var Report := ParseJsonObject(RunUia(AScript, F.Handle, AOut,
    ['tree', 'patterns:RetrieveButton', 'patterns:SearchEdit', 'patterns:Title',
     'set:SearchEdit=한지민', 'wait:SearchEdit.value=한지민', 'wait:Status.name=한지민: 6번째 행',
     'invoke:RetrieveButton', 'wait:Status.name=6건 조회했습니다.',
     'get:SearchEdit']));
  if Report = nil then
    Report := TJsonObject.Create;
  try
    var Steps := Report.A['steps'];
    T.Check(Steps.Count > 0, 'uia client ran', $'WM_GETOBJECT={AutomationRequests} roots={AutomationRootsServed} SetFocus={AutomationFocusCalls} last lParam={AutomationLastObjectId}');
    { every step of the client succeeded }
    Tree := nil;
    for var I := 0 to Steps.Count - 1 do
    begin
      var Step := Steps.O[I];
      var Name := Step.S['step'];
      var Detail := Step.S['error'] + Step.S['got'];
      if Name = 'tree' then
        Tree := Step.A['elements']
      else if Copy(Name, 1, 9) = 'patterns:' then
        Detail := if Step.Types['patterns'] = jdtArray then Step.A['patterns'].ToJSON(True) else Step.O['patterns'].ToJSON(True);
      T.Check(Step.B['ok'], 'uia ' + Name, Detail);
    end;
    if Tree = nil then
      Exit;
    { what the tree shows }
    T.Check((Kind('TitleBar') = 'TitleBar') and (Kind('MinimizeButton') = 'Button') and (Kind('MaximizeButton') = 'Button') and
      (Kind('CloseButton') = 'Button'), 'uia: title bar and its window buttons',
      $'TitleBar={Kind('TitleBar')} Minimize={Kind('MinimizeButton')} Maximize={Kind('MaximizeButton')} Close={Kind('CloseButton')}');
    T.Check((Kind('RetrieveButton') = 'Button') and (Kind('SearchEdit') = 'Edit') and (Kind('Title') = 'Text') and
      (Kind('Grid') = 'DataGrid'), 'uia: controls by form-file name and kind',
      $'RetrieveButton={Kind('RetrieveButton')} SearchEdit={Kind('SearchEdit')} Title={Kind('Title')} Grid={Kind('Grid')}');
    var E := UiaElement(Tree, 'SaveButton');
    if E = nil then
      T.Check(False, 'uia: SaveButton in the tree', 'missing')
    else
    begin
      T.Check((E.S['name'] = '저장') and (E.S['framework'] = 'Lumi'), 'uia: button name and framework', E.ToJSON(True));
      T.Check((E.A['bounds'].Count = 4) and (E.A['bounds'].F[2] > 0), 'uia: bounding rectangle', E.A['bounds'].ToJSON(True));
    end;
    T.Check(F.SearchEdit.Text = '한지민', 'uia: the value set by the client reached the edit', F.SearchEdit.Text);
    { the last step read the edit: its focus as UIA reports it is the form's }
    var Last := if Steps.Count > 0 then Steps.O[Steps.Count - 1].O['element'] else nil;
    T.Check(Assigned(Last) and (Last.Count > 0) and (Last.B['focused'] = F.SearchEdit.Focused), 'uia: keyboard focus as the form has it',
      (if Assigned(Last) then Last.ToJSON(True) else '-') + $' form={F.SearchEdit.Focused}');
  finally
    Report.Free;
  end;
end;

function RunSelfTest: Boolean;
var
  T: TChecks;
  F: TCustomerForm;
  Url, Shot, OutFile: string;
  Probe: TDataWindow;
  Row, N, I: Integer;
  NewPhone, Detail: string;
  Workers: array[0..3] of TThread;
begin
  OutFile := Arg('--selftest');
  Result := OutFile <> '';
  if not Result then
    Exit;
  Url := Arg('--url');
  Shot := Arg('--shot');
  T := TChecks.Create;
  T.Lines := TStringList.Create;
  GTrace := TStringList.Create;
  GHook := SetWindowsHookExW(WH_GETMESSAGE, TraceInput, 0, GetCurrentThreadId);
  GSentHook := SetWindowsHookExW(WH_CALLWNDPROC, TraceSent, 0, GetCurrentThreadId);
  try
    try
      F := CustomerFormInstance;
      { the window must not take the user's focus or receive the user's typing }
      Application.Unattended := True;
      { the colors the checks expect are the light ones, whatever Windows uses }
      Application.ColorScheme := csLight;
      if Url <> '' then
        F.Customers.Url := Url + '/customers';
      F.Show;
      Application.ProcessMessages;
      T.Check(F.Handle <> 0, 'form window created', '');
      F.RequestPaint;
      Application.ProcessMessages;
      T.Check(Application.LastError = '', 'first paint', Application.LastError);
      T.Check(F.Caption = '고객 관리', 'caption from the form file', F.Caption);

      { 1. retrieve: click the button, the UI keeps pumping while the worker loads }
      Click(F.RetrieveButton, 10, 10);
      T.Check(Application.PumpUntil(function: Boolean begin Result := (not F.Customers.Busy) and (F.Customers.RowCount > 0) end, 10000),
        'retrieve through the button (async)', $'rows={F.Customers.RowCount} busy={F.Customers.Busy} status={F.Status.Caption} error={F.Customers.LastError} url={F.Customers.Url}');
      if F.Customers.RowCount = 0 then
        raise Exception.Create('no rows - the remaining checks need data');
      T.Check(F.Customers.RowCount = 5, 'five customers', IntToStr(F.Customers.RowCount));
      F.RequestPaint;
      Application.ProcessMessages;
      T.Check(Application.LastError = '', 'paint with rows', Application.LastError);
      T.Check(F.Customers.GetValue(0, 'name') = '김민준', 'Korean text survives the round trip', F.Customers.GetValue(0, 'name'));
      T.Check(Pos('5건', F.Status.Caption) > 0, 'status set by OnRetrieved (main thread)', F.Status.Caption);

      { 1b. typing Korean into the edit: real WM_CHAR messages }
      Click(F.SearchEdit, 10, 10);
      T.Check(F.SearchEdit.Focused, 'click focuses the edit', '');
      TypeText(F, '박지호');
      T.Check(F.SearchEdit.Text = '박지호', 'Korean typed into the edit', F.SearchEdit.Text);
      T.Check(F.SearchEdit.SelStart = 3, 'caret after the typed text', IntToStr(F.SearchEdit.SelStart));
      T.Check(F.Status.Caption = '박지호: 3번째 행', 'OnChange finds the row', F.Status.Caption);
      PressKey(F, VK_BACK);
      T.Check(F.SearchEdit.Text = '박지', 'backspace', F.SearchEdit.Text);
      PressKey(F, VK_HOME);
      TypeText(F, 'X');
      T.Check(F.SearchEdit.Text = 'X박지', 'home then type', F.SearchEdit.Text);
      { 1c. the IME path: a Korean IME delivers each completed syllable as
        WM_IME_CHAR, which Windows turns into WM_CHAR for the window }
      PressKey(F, VK_END);
      PostMessageW(F.Handle, WM_IME_CHAR, Ord('호'), 1);
      Application.ProcessMessages;
      T.Check(F.SearchEdit.Text = 'X박지호', 'completed IME syllable (WM_IME_CHAR) reaches the edit', F.SearchEdit.Text);

      { 1d. 300 random editing keys, compared with a model after every key }
      T.Check(RandomEditing(F, F.SearchEdit, 300, Detail), 'random editing matches the model (300 keys)', Detail);
      { a long text scrolled to its end is still visible (the grid has drawn
        right-aligned numbers before: measuring must not inherit that) }
      F.RequestPaint;
      Application.ProcessMessages;
      N := InkIn(F, F.SearchEdit, OutFile + '.edit.bmp');
      T.Check(N > 30, 'the edit shows its scrolled text', $'{N} dark pixels');
      F.SearchEdit.Text := '';

      { 2. edit the second customer's phone through the grid: double-click, type, Enter }
      NewPhone := '010-9999-' + FormatDateTime('nnss', Now);
      Click(F.Grid, 22 + 60 + 150 + 20, F.Grid.HeaderHeight + F.Grid.DefaultRowHeight * 1 + F.Grid.DefaultRowHeight div 2, True);
      T.Check(F.Grid.EditorMode, 'double-click starts editing', $'row={F.Grid.Row} col={F.Grid.Col}');
      for I := 1 to 20 do PressKey(F, VK_BACK);
      TypeText(F, NewPhone);
      PressKey(F, VK_RETURN);
      T.Check(F.Customers.GetValue(1, 'phone') = NewPhone, 'edited value in the data window', F.Customers.GetValue(1, 'phone'));
      T.Check(F.Customers.ModifiedCount = 1, 'one row marked modified', IntToStr(F.Customers.ModifiedCount));

      { 3. add a row from a worker thread: control and data properties from any thread }
      Click(F.AddButton, 10, 10);
      Row := F.Customers.RowCount - 1;
      T.Check(F.Customers.RowCount = 6, 'add button inserts a row',
        $'rows={F.Customers.RowCount} status={F.Status.Caption} add.left={F.AddButton.Left:0} retrieve.left={F.RetrieveButton.Left:0}');
      async begin
        F.Customers.SetValue(Row, 'name', '한지민');
        F.Customers.SetValue(Row, 'phone', '010-1111-2222');
        F.Customers.SetValue(Row, 'email', 'jimin@example.com');
        F.Status.Caption := '작업 스레드에서 입력함';
      end;
      T.Check(Application.PumpUntil(function: Boolean begin Result := F.Customers.GetValue(Row, 'email') <> '' end, 5000),
        'new row filled from a worker thread', F.Customers.GetValue(Row, 'name'));

      { 4. many threads hammer one label while the UI paints }
      for I := 0 to High(Workers) do
      begin
        Workers[I] := TThread.CreateAnonymousThread(procedure
          var K: Integer;
          begin
            for K := 1 to 500 do
              F.Status.Caption := 'thread write ' + IntToStr(K);
          end);
        Workers[I].FreeOnTerminate := False;
        Workers[I].Start;
      end;
      Application.PumpUntil(function: Boolean
        var J: Integer;
        begin
          Result := True;
          for J := 0 to High(Workers) do
            Result := Result and Workers[J].Finished;
        end, 10000);
      for I := 0 to High(Workers) do
      begin
        Workers[I].WaitFor;
        Workers[I].Free;
      end;
      T.Check(F.Status.Caption = 'thread write 500', '4 threads x 500 writes, UI alive', F.Status.Caption);

      { 5. save through the button: one PUT and one POST }
      Click(F.SaveButton, 10, 10);
      T.Check(Application.PumpUntil(function: Boolean begin Result := (not F.Customers.Busy) and (F.Customers.ModifiedCount = 0) end, 10000),
        'save through the button (async)', $'modified={F.Customers.ModifiedCount} error={F.Customers.LastError}');
      T.Check(F.Status.Caption = '저장했습니다.', 'status set by OnUpdated', F.Status.Caption);

      { 6. the server has it: read back with an independent data window }
      Probe := TDataWindow.Create(nil);
      try
        Probe.Url := F.Customers.Url;
        Probe.Columns := 'id; name; phone; email';
        Probe.RetrieveSync;
        T.Check(Probe.RowCount = 6, 'server has six customers', IntToStr(Probe.RowCount));
        N := Probe.FindRow('phone', NewPhone);
        T.Check(N = 1, 'server stored the edited phone', IntToStr(N));
        N := Probe.FindRow('name', '한지민');
        T.Check((N >= 0) and (Probe.GetValue(N, 'id') = '6'), 'server assigned id 6 to the new customer',
          Pick(N >= 0, Probe.GetValue(N, 'id'), 'missing'));
      finally
        Probe.Free;
      end;
      T.Check(F.Customers.GetValue(Row, 'id') = '6', 'new id shown in the grid after save', F.Customers.GetValue(Row, 'id'));

      { 6b. CSS }
      CssChecks(T, F, OutFile);

      { 6c. the own title bar }
      TitleBarChecks(T, F, OutFile);

      { 6d. light and dark }
      ThemeChecks(T, F, OutFile);

      { 7. UI Automation from another process: what screen readers and RPA tools see and do }
      if Arg('--uia') <> '' then
        UiaChecks(T, F, Arg('--uia'), OutFile + '.uia.json');

      T.Check(Application.LastError = '', 'no exception in the UI thread before the screenshot', Application.LastError);
      if Shot <> '' then
      begin
        F.Status.Caption := '저장했습니다.';
        Application.ProcessMessages;
        F.SaveScreenshot(Shot);
        T.Check(FileExists(Shot), 'screenshot written', Shot);
      end;
      T.Check(Application.LastError = '', 'no exception in the UI thread', Application.LastError);
      T.Check(GetForegroundWindow <> F.Handle, 'the test window never took the foreground',
        $'device input ignored: {Application.IgnoredInput}; {UnattendedDiagnostics}');
    except
      on E: Exception do
        T.Check(False, 'self-test raised', string(E.ClassName) + ': ' + E.Message);
    end;
    T.Lines.Insert(0, '[');
    for I := 1 to T.Lines.Count - 2 do
      T.Lines[I] := T.Lines[I] + ',';
    T.Lines.Add(']');
    T.Lines.WriteBOM := False;
    T.Lines.SaveToFile(OutFile, TEncoding.UTF8);
    UnhookWindowsHookEx(GHook);
    UnhookWindowsHookEx(GSentHook);
    GTrace.WriteBOM := False;
    GTrace.SaveToFile(OutFile + '.trace.txt', TEncoding.UTF8);
    FreeAndNil(GTrace);
    if T.Failed = 0 then ExitCode := 0 else ExitCode := 1;
  finally
    T.Lines.Free;
    T.Free;
  end;
end;

end.
