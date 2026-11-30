unit UI.Icons;

{ The platform components' palette icons: SVG files in source\design\icons (24 units, one colour -
  currentColor - so a palette draws them in its own), compiled in and registered with the
  component classes (UI.FormFile.RegisterFormClassIcon). Delphi keeps such pictures as small
  bitmaps in .dcr files; these are vectors and stay sharp at any size and DPI. Design-time, like
  the .dcr: in the design package dclui and in the IDE. }

interface

implementation

uses
  SysUtils, UI.FormFile, UI.Forms, UI.StdCtrls, UI.ExtCtrls, UI.Grids, UI.Timers;

{$embedstr LabelIcon 'icons\Label.svg'}
{$embedstr EditIcon 'icons\Edit.svg'}
{$embedstr ButtonIcon 'icons\Button.svg'}
{$embedstr CheckBoxIcon 'icons\CheckBox.svg'}
{$embedstr RadioButtonIcon 'icons\RadioButton.svg'}
{$embedstr GroupBoxIcon 'icons\GroupBox.svg'}
{$embedstr PanelIcon 'icons\Panel.svg'}
{$embedstr ImageIcon 'icons\Image.svg'}
{$embedstr GridIcon 'icons\Grid.svg'}
{$embedstr TitleBarIcon 'icons\TitleBar.svg'}
{$embedstr TimerIcon 'icons\Timer.svg'}

{ $embedstr gives the file's bytes, one character each: the text is their UTF-8 }
function Utf8Text(const AEmbedded: string): string;
begin
  var Bytes: TBytes;
  SetLength(Bytes, Length(AEmbedded));
  for var Index := 1 to Length(AEmbedded) do
    Bytes[Index - 1] := Byte(Ord(AEmbedded[Index]));
  Result := TEncoding.UTF8.GetString(Bytes);
end;

initialization
  RegisterFormClassIcon(TLabel, Utf8Text(LabelIcon));
  RegisterFormClassIcon(TEdit, Utf8Text(EditIcon));
  RegisterFormClassIcon(TButton, Utf8Text(ButtonIcon));
  RegisterFormClassIcon(TCheckBox, Utf8Text(CheckBoxIcon));
  RegisterFormClassIcon(TRadioButton, Utf8Text(RadioButtonIcon));
  RegisterFormClassIcon(TGroupBox, Utf8Text(GroupBoxIcon));
  RegisterFormClassIcon(TPanel, Utf8Text(PanelIcon));
  RegisterFormClassIcon(TImage, Utf8Text(ImageIcon));
  RegisterFormClassIcon(TGrid, Utf8Text(GridIcon));
  RegisterFormClassIcon(TTitleBar, Utf8Text(TitleBarIcon));
  RegisterFormClassIcon(TTimer, Utf8Text(TimerIcon));

end.
