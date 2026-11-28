program StylesApp;

{ UI.Styles from code: the states a control reports (:checked, :selected),
  custom properties read by code (StyleVariable), the style listener. One line
  per check, "ok" or "FAIL"; exit code 1 when one fails. }

{$APPTYPE CONSOLE}

uses
  SysUtils, UI.Styles;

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
    'Item:pressed { background-color: #00ff00; }' + LineEnding;

begin
  AddStyleListener(CountChange);
  SetAppStyleText(Sheet, 'test.css');
  Check(Notified = 1, 'listener: a new sheet notifies', IntToStr(Notified));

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

  RemoveStyleListener(CountChange);
  StylesChanged;
  Check(Notified = 3, 'listener: removed, not notified', IntToStr(Notified));
  ExitCode := if Failed > 0 then 1 else 0;
end.