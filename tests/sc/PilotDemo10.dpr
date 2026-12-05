program PilotDemo10;

{ Port pilot P10: SC's theme follows the platform's style sheets
  (fpc\Vcl.Themes). Light / dark, the accent, the application's own
  --sc-<token> variables; one change gives SC one or two notifications, not
  one per token.

  PilotDemo10 <file.bmp>   checks (one line each, "ok" or "FAIL"), paints the
                           form in the dark scheme into the file and quits }

uses
  SysUtils, Classes, Vcl.Styles, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.Buttons, Vcl.Base.Controls, Vcl.Graphics,
  Vcl.ControlBase, Vcl.Bevel, Vcl.Themes, Vcl.Style;

type
  TCounter = class(TInterfacedObject, IThemeObserver)
    Count: Integer;
    procedure ThemeChanged;
  end;

procedure TCounter.ThemeChanged;
begin
  Inc(Count);
end;

var
  Failed: Integer;

procedure Check(AOk: Boolean; const AName, ADetail: string);
begin
  WriteLn(if AOk then 'ok   ' else 'FAIL ', AName, ': ', ADetail);
  if not AOk then
    Inc(Failed);
end;

{ a platform variable as a VCL TColor ($00BBGGRR) }
function PlatformColor(const AVariable: string): TColor;
begin
  var Color: TStyleColor;
  if not TryStyleVariableColor(AVariable, Color) then
    Exit(TColor(-1));
  Result := TColor(((Color.Rgb and $FF) shl 16) or (Color.Rgb and $FF00) or ((Color.Rgb shr 16) and $FF));
end;

function Hex(AColor: TColor): string;
begin
  Result := '$' + IntToHex(Cardinal(AColor) and $FFFFFF, 6);
end;

begin
  Application.Initialize;
  var Form := TForm.Create(Application);
  Form.Caption := 'SC theme follows the platform';
  Form.SetBounds(100, 100, 420, 220);
  var Bevel := TBevel.Create(Form);
  Bevel.Parent := Form;
  Bevel.SetBounds(16, 16, 380, 120);
  var Button := TButton.Create(Form);
  Button.Parent := Form;
  Button.Caption := 'Platform button';
  Button.SetBounds(16, 150, 160, 30);

  Check(Theme('accent') = PlatformColor('--accent'), 'start: SC accent is the platform''s',
    Hex(Theme('accent')) + ' ' + Hex(PlatformColor('--accent')));

  var Counter := TCounter.Create;
  var Observer: IThemeObserver := Counter;
  TThemeManager.Instance.RegisterObserver(Observer);

  SetColorScheme(csDark);
  Check(TThemeManager.Instance.IsDark and (Theme('bg') = PlatformColor('--window')) and
    (Theme('text') = PlatformColor('--text')) and (Theme('panel.bg') = PlatformColor('--face')),
    'dark: SC is dark, bg / text / panel.bg are the platform''s',
    Format('dark=%s bg=%s/%s text=%s/%s', [BoolToStr(TThemeManager.Instance.IsDark, True), Hex(Theme('bg')),
      Hex(PlatformColor('--window')), Hex(Theme('text')), Hex(PlatformColor('--text'))]));
  Check((Counter.Count >= 1) and (Counter.Count <= 2), 'dark: one switch, not one notification per token',
    IntToStr(Counter.Count) + ' notifications');

  SetColorScheme(csLight);
  Check(not TThemeManager.Instance.IsDark and (Theme('bg') = PlatformColor('--window')) and (Theme('bg') = TColor($FFFFFF)),
    'light: back to light', Hex(Theme('bg')));

  Counter.Count := 0;
  SetAppStyleText(':root { --accent: #c42b1c; --sc-tab-active: #123456; }', 'pilot.css');
  Check((Theme('accent') = TColor($1C2BC4)) and (Theme('border.focus') = TColor($1C2BC4)),
    'app CSS: --accent reaches SC accent and border.focus', Hex(Theme('accent')));
  Check(Theme('tab.active') = TColor($563412), 'app CSS: --sc-tab-active sets that token', Hex(Theme('tab.active')));
  var Hover := Theme('accent.hover');
  Check((Hover <> Theme('accent')) and ((Cardinal(Hover) and $FF) < $C4), 'app CSS: accent.hover is a darker accent', Hex(Hover));
  Check(Counter.Count = 1, 'app CSS: one notification', IntToStr(Counter.Count));

  Counter.Count := 0;
  StylesChanged;
  Check(Counter.Count = 0, 'no change: no notification', IntToStr(Counter.Count));

  { SC controls styled in the application's CSS: Vcl.Style gets the rules, the
    platform's variables and light-dark() resolved, again when the scheme changes }
  SetColorScheme(csLight);
  SetAppStyleText(':root { --chip: light-dark(#eeeeee, #111111); --accent: #c42b1c; }' + LineEnding +
    'Bevel { background-color: var(--chip); }' + LineEnding +
    'Bevel.hot:hover { border-color: color-mix(in srgb, var(--accent) 50%, black); }' + LineEnding, 'pilot.css');
  var LightBg := TStyleManager.Instance.Resolve(TBevel, '', ssNormal).Bg;
  var HotBorder := TStyleManager.Instance.Resolve(TBevel, 'hot', Vcl.Style.ssHover).BorderColor;
  SetColorScheme(csDark);
  var DarkBg := TStyleManager.Instance.Resolve(TBevel, '', ssNormal).Bg;
  Check((LightBg = TColor($EEEEEE)) and (DarkBg = TColor($111111)), 'SC rules in app CSS: light-dark() per scheme',
    Hex(LightBg) + ' ' + Hex(DarkBg));
  Check(HotBorder = TColor($0E1662), 'SC rules in app CSS: class, state, color-mix of a variable', Hex(HotBorder));

  TThemeManager.Instance.UnregisterObserver(Observer);
  SetColorScheme(csDark);
  if ParamCount >= 1 then
  begin
    Form.Show;
    Application.ProcessMessages;
    Form.SaveScreenshot(ParamStr(1));
  end;
  ExitCode := if Failed > 0 then 1 else 0;
end.