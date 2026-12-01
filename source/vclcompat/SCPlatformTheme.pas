unit SCPlatformTheme;

{ SC's theme follows the platform's style sheets.

  On the platform the application's CSS is where colors are decided (UI.Styles):
  light or dark (prefers-color-scheme, light-dark()), Windows' accent color
  (AccentColor), the application's own variables. SC draws with its own
  tokens (SCTheme: 'bg', 'text', 'accent', ...). This unit keeps the two the
  same, so platform controls and SC controls look like one application:

  - the SC theme is Dark or Light as the platform's scheme is;
  - the SC tokens that mean what a platform variable means take its value
    (accent <- --accent, text <- --text, bg <- --window, ...);
  - any SC token can be set from CSS: --sc-<token, dots as dashes>
    (--sc-tab-active: #fafafa);
  - SC controls are styled in the application's CSS too: a rule for an SC type
    (a rule for SCButton:hover with var(--accent), say) goes to SCStyle's
    application sheet, with the platform's variables, light-dark(), color-mix()
    and AccentColor resolved (UI.Styles.ForeignStyleText);
  - again whenever the styles change (a sheet, the scheme, Windows' theme or
    accent color): UI.Styles' style listener.

  SCFollowPlatformTheme := False leaves the SC theme to the application. }

interface

var
  SCFollowPlatformTheme: Boolean = True;

{ Apply the platform's styles to the SC theme now (done at start and on every
  style change). }
procedure ApplyPlatformTheme;

implementation

uses
  SysUtils, Classes, System.UITypes, UI.Styles, SCTheme, SCStyle, SCDirect2D;

{ SCStyleTypeNames: generated from SC's sources (tools\screname\styletypes.py) }
{$I SCStyleTypes.inc}

type
  TTokenSource = record
    Token, Variable: string;
  end;

const
  { SC token <- the platform variable that means the same }
  SharedTokens: array[0..20] of TTokenSource = (
    (Token: 'accent';         Variable: '--accent'),
    (Token: 'border.focus';   Variable: '--accent'),
    (Token: 'button.primary'; Variable: '--accent'),
    (Token: 'text';           Variable: '--text'),
    (Token: 'control.text';   Variable: '--text'),
    (Token: 'selection.text'; Variable: '--text'),
    (Token: 'text.disabled';  Variable: '--muted'),
    (Token: 'bg';             Variable: '--window'),
    (Token: 'bg.card';        Variable: '--window'),
    (Token: 'bg.input';       Variable: '--window'),
    (Token: 'tab.active';     Variable: '--window'),
    (Token: 'bg.secondary';   Variable: '--face'),
    (Token: 'panel.bg';       Variable: '--face'),
    (Token: 'caption.bg';     Variable: '--face'),
    (Token: 'tab.bar';        Variable: '--face'),
    (Token: 'border';         Variable: '--border'),
    (Token: 'control.bg';     Variable: '--control'),
    (Token: 'button.bg';      Variable: '--control'),
    (Token: 'button.hover';   Variable: '--control-hover'),
    (Token: 'tab.hover';      Variable: '--control-hover'),
    (Token: 'button.pressed'; Variable: '--control-active'));

  { SC tokens derived from the accent, as CSS }
  AccentShades: array[0..2] of TTokenSource = (
    (Token: 'accent.hover';   Variable: 'color-mix(in oklch, %s 85%%, black)'),
    (Token: 'accent.pressed'; Variable: 'color-mix(in oklch, %s 70%%, black)'),
    (Token: 'accent.subtle';  Variable: 'color-mix(in srgb, %s 22%%, %s)'));

var
  GLastApplied: string;
  { the SC rules last given to SCStyle (none: SCStyle's sheet is left alone) }
  GLastRules: string;

{ $RRGGBB (CSS) to a VCL TColor ($00BBGGRR) }
function ToTColor(const AColor: TStyleColor): TColor;
begin
  var Rgb := AColor.Rgb;
  Result := TColor(((Rgb and $FF) shl 16) or (Rgb and $FF00) or ((Rgb shr 16) and $FF));
end;

procedure ApplyPlatformTheme;
begin
  if not SCFollowPlatformTheme then
    Exit;
  var Manager := TThemeManager.Instance;
  if Manager = nil then
    Exit;
  { an SC program calls InitTheme at start; on the platform this is that start }
  if Manager.GetCurrentName = '' then
    Manager.Initialize;
  var Wanted := if DarkScheme then 'Dark' else 'Light';
  { the scheme first: then the tokens are the ones that theme has }
  if Manager.GetCurrentName <> Wanted then
    Manager.SetByName(Wanted);
  var Values := TStringList.Create;
  try
    var Color: TStyleColor;
    for var Source in SharedTokens do
      if TryStyleVariableColor(Source.Variable, Color) then
        Values.Values[Source.Token] := IntToStr(ToTColor(Color));
    var Accent := StyleVariable('--accent');
    var Window := StyleVariable('--window');
    if (Accent <> '') and (Window <> '') then
      for var Shade in AccentShades do
        try
          Values.Values[Shade.Token] := IntToStr(ToTColor(CssColor(Format(Shade.Variable, [Accent, Window]))));
        except
          on EConvertError do
            ;
        end;
    { the application's own: --sc-<token> }
    for var Key in Manager.ColorKeys do
      if TryStyleVariableColor('--sc-' + Key.Replace('.', '-'), Color) then
        Values.Values[Key] := IntToStr(ToTColor(Color));
    { the application's metrics: --sc-radius-sm|md|lg (a flat look: 0) - the corners SC's controls round }
    var Metrics := TStringList.Create;
    for var MetricKey in ['radius.sm', 'radius.md', 'radius.lg'] do
    begin
      var MetricText := Trim(StyleVariable('--sc-' + MetricKey.Replace('.', '-')));
      if MetricText.EndsWith('px') then
        MetricText := Trim(Copy(MetricText, 1, Length(MetricText) - 2));
      var MetricValue: Integer;
      if (MetricText <> '') and TryStrToInt(MetricText, MetricValue) then
        Metrics.Values[MetricKey] := IntToStr(MetricValue);
    end;
    { the application's rules for SC types }
    var Rules := ForeignStyleText('SC');
    { nothing to do when the values are what was set last }
    var Signature := Manager.GetCurrentName + '|' + Values.CommaText + '|' + Metrics.CommaText + '|' + Rules;
    if Signature = GLastApplied then
    begin
      Metrics.Free;
      Exit;
    end;
    GLastApplied := Signature;
    { into the theme's colors, then one notification: SetColor would notify
      (and repaint) once per token }
    var Current := Manager.GetCurrent;
    if Current = nil then
    begin
      Metrics.Free;
      Exit;
    end;
    for var Index := 0 to Values.Count - 1 do
      Current.Colors.AddOrSetValue(Values.Names[Index], TColor(StrToInt(Values.ValueFromIndex[Index])));
    for var Index := 0 to Metrics.Count - 1 do
      Current.Metrics.AddOrSetValue(Metrics.Names[Index], Metrics.ValueFromIndex[Index]);
    { a flat look (the controls' radius 0): every rounded rectangle SC draws gets square corners, also the ones
      with their own numbers }
    GD2DSquareCorners := Metrics.Values['radius.md'] = '0';
    Metrics.Free;
    if Rules <> GLastRules then
    begin
      GLastRules := Rules;
      TStyleManager.Instance.LoadFromText(Rules);
    end;
    Manager.NotifyChanged;
  finally
    Values.Free;
  end;end;

initialization
  { SC types in the application's CSS are SCStyle's: the build check leaves them to it }
  RegisterForeignStyleTypes('SC');
  { and by name: with 'SC' dropped from most names (TBevel) a prefix no longer tells them apart }
  RegisterForeignStyleTypeNames('SC', SCStyleTypeNames);
  AddStyleListener(ApplyPlatformTheme);
  ApplyPlatformTheme;

finalization
  RemoveStyleListener(ApplyPlatformTheme);

end.
