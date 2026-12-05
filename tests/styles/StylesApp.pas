program StylesApp;

{ Vcl.Styles from code: the states a control reports (:checked, :selected),
  custom properties read by code (StyleVariable), the style listener. One line
  per check, "ok" or "FAIL"; exit code 1 when one fails. }

{$APPTYPE CONSOLE}

uses
  SysUtils, Classes, Vcl.Styles, Vcl.Base.Controls;

type
  { a control that is :checked when On }
  TSwatch = class(TControl)
  public
    On: Boolean;
    function StyleStates: TStyleStates; override;
  end;

function TSwatch.StyleStates: TStyleStates;
begin
  Result := inherited StyleStates;
  if On then
    Include(Result, ssChecked);
end;

var
  FakeNow: QWord;

function FakeClock: QWord;
begin
  Result := FakeNow;
end;

var
  Failed: Integer;
  Notified: Integer;

procedure Check(AOk: Boolean; const AName, ADetail: string);
begin
  WriteLn(if AOk then 'ok   ' else 'FAIL ', AName, ': ', ADetail);
  if not AOk then
    Inc(Failed);
end;

procedure CountChange;
begin
  Inc(Notified);
end;

function NodeOf(const AType: string; AStates: TStyleStates): TStyleNode;
begin
  Result := Default(TStyleNode);
  Result.Types := [AType, 'Control'];
  Result.States := AStates;
end;

function BackgroundOf(const AType: string; AStates: TStyleStates): Cardinal;
begin
  Result := ComputeStyle([NodeOf(AType, AStates)], '', nil).Background.Rgb;
end;

const
  Sheet =
    ':root { --brand: #112233; --brand-2: var(--brand); --paper: light-dark(#ffffff, #000000); }' + LineEnding +
    'Toggle { background-color: #eeeeee; }' + LineEnding +
    'Toggle:checked { background-color: #ff0000; }' + LineEnding +
    'Toggle:checked:hover { background-color: #aa0000; }' + LineEnding +
    'Item:selected { background-color: #0000ff; }' + LineEnding +
    'Item:pressed { background-color: #00ff00; }' + LineEnding +
    'Swatch { background-color: #000000; transition: background-color 100ms, color 0.2s ease-in; }' + LineEnding +
    'Swatch:checked { background-color: #ffffff; }' + LineEnding +
    'Framed { border: 1px solid var(--paper); }' + LineEnding +
    'Plain { transition: fast; }' + LineEnding;

begin
  AddStyleListener(CountChange);
  SetAppStyleText(Sheet, 'test.css');
  Check(Notified = 1, 'listener: a new sheet notifies', IntToStr(Notified));
  { the border shorthand with a color function in it (spaces inside the parentheses) }
  var Framed := ComputeStyle([NodeOf('Framed', [])], '', nil);
  Check((Framed.BorderWidth = 1) and (Framed.BorderColor.A > 0) and (Framed.BorderColor.Rgb = $FFFFFF),
    'border: light-dark() through a variable', Format('%g #%s', [Framed.BorderWidth, IntToHex(Framed.BorderColor.Rgb, 6)]));

  Check(BackgroundOf('Toggle', []) = $EEEEEE, ':checked: not when off', IntToHex(BackgroundOf('Toggle', []), 6));
  Check(BackgroundOf('Toggle', [ssChecked]) = $FF0000, ':checked: when on', IntToHex(BackgroundOf('Toggle', [ssChecked]), 6));
  Check(BackgroundOf('Toggle', [ssChecked, ssHover]) = $AA0000, ':checked:hover is more specific',
    IntToHex(BackgroundOf('Toggle', [ssChecked, ssHover]), 6));
  Check(BackgroundOf('Item', [ssSelected]) = $0000FF, ':selected', IntToHex(BackgroundOf('Item', [ssSelected]), 6));
  Check(BackgroundOf('Item', [ssActive]) = $00FF00, ':pressed is :active', IntToHex(BackgroundOf('Item', [ssActive]), 6));

  Check(StyleVariable('--brand') = '#112233', 'variable: as written', StyleVariable('--brand'));
  var Color: TStyleColor;
  var Resolved := TryStyleVariableColor('--brand-2', Color);
  Check(Resolved and (Color.Rgb = $112233), 'variable: var() resolved, as a color',
    IntToHex(Color.Rgb, 6));
  Check((StyleVariable('--nope') = '') and not TryStyleVariableColor('--nope', Color), 'variable: undefined is empty', '');

  SetColorScheme(csLight);
  var Light := if TryStyleVariableColor('--paper', Color) then Color.Rgb else $123456;
  SetColorScheme(csDark);
  var Dark := if TryStyleVariableColor('--paper', Color) then Color.Rgb else $123456;
  Check((Light = $FFFFFF) and (Dark = $000000), 'variable: light-dark() follows the scheme',
    IntToHex(Light, 6) + ' ' + IntToHex(Dark, 6));
  Check(Notified = 3, 'listener: scheme changes notify', IntToStr(Notified));

  { transitions: the first style at once, then blended in over the time;
    turned back mid-way, from what is shown }
  var Parsed := ComputeStyle([NodeOf('Swatch', [])], '', nil);
  Check((Abs(Parsed.TransitionBackground - 0.1) < 0.0001) and (Abs(Parsed.TransitionColor - 0.2) < 0.0001) and
    (Parsed.TransitionBorder = 0), 'transition: durations per property', FloatToStr(Parsed.TransitionBackground));
  Check(ComputeStyle([NodeOf('Plain', [])], '', nil).TransitionBackground = 0, 'transition: an invalid value is dropped', '');
  StyleClock := FakeClock;
  FakeNow := 1000;
  var Swatch := TSwatch.Create(nil);
  var Start := Swatch.ComputedStyle.Background.Rgb;
  Swatch.On := True;
  var AtSwitch := Swatch.ComputedStyle.Background.Rgb;
  FakeNow := 1050;
  var Half := Swatch.ComputedStyle.Background.Rgb;
  FakeNow := 1100;
  var Done := Swatch.ComputedStyle.Background.Rgb;
  Check((Start = 0) and (AtSwitch = 0) and (Half and $FF in [$7F, $80]) and (Done = $FFFFFF), 'transition: blended over 100 ms',
    Format('%.6x %.6x %.6x %.6x', [Start, AtSwitch, Half, Done]));
  FakeNow := 1120;
  Swatch.On := False;
  Swatch.ComputedStyle;
  FakeNow := 1170;
  var Back := Swatch.ComputedStyle.Background.Rgb;
  FakeNow := 1300;
  var Rest := Swatch.ComputedStyle.Background.Rgb;
  Check((Back and $FF in [$7F, $80]) and (Rest = 0), 'transition: turned back from what is shown', Format('%.6x %.6x', [Back, Rest]));
  Swatch.Free;

  RemoveStyleListener(CountChange);
  StylesChanged;
  Check(Notified = 3, 'listener: removed, not notified', IntToStr(Notified));
  { another library's rules: given in its own syntax, variables and colors resolved;
    the build check leaves their names alone but wants one compound }
  RegisterForeignStyleTypes('XY');
  SetColorScheme(csLight);
  SetAppStyleText(':root { --ink: light-dark(#ffffff, #000000); }' + LineEnding +
    'XYButton.big:active { background-color: var(--ink); padding-left: 3px; }' + LineEnding +
    'XYButton::bar { bg: color-mix(in srgb, #ff0000 50%, #0000ff); }' + LineEnding +
    'Panel XYButton { color: red; }' + LineEnding, 'foreign.css');
  var Foreign := ForeignStyleText('XY');
  Check(Foreign = 'TXYButton.big:pressed { background-color: #FFFFFF; padding-left: 3px; }' + LineEnding +
    'TXYButton::bar { bg: #800080; }' + LineEnding, 'foreign: its syntax, variables and colors resolved', Foreign.Replace(LineEnding, ' / '));
  SetColorScheme(csDark);
  Check(Pos('background-color: #000000', ForeignStyleText('XY')) > 0, 'foreign: follows the scheme', '');
  var Codes := '';
  for var Diag in CheckStyles(nil, nil) do
    Codes := Codes + Diag.Code + '@' + IntToStr(Diag.Line) + ' ';
  Check(Trim(Codes) = 'LUMI2008@4', 'foreign: the check wants one compound, takes its property names', Codes);
  ExitCode := if Failed > 0 then 1 else 0;
end.