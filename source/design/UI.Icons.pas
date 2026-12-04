unit UI.Icons;

{ The palette: the pages of the platform's components and their icons. The icons: SVG files in
  source\design\icons (24 units, one colour - currentColor - so a palette draws them in its own),
  compiled in and registered with the component classes (UI.FormFile.RegisterFormClassIcon). Delphi
  keeps such pictures as small bitmaps in .dcr files; these are vectors and stay sharp at any size and
  DPI. Design-time, like the .dcr: in the design package dclui and in the IDE. }

interface

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  UI.FormFile, UI.Forms, UI.StdCtrls, UI.Timers,
  SCLabels, SCEdit, SCMemo, SCButtons, SCCheckControls, SCListBox, SCComboBox, SCRadioGroup, SCPanel, SCMaskEdit,
  SCScrollBox, SCSpinEdit, SCPageControl, SCTreeView, SCDateTimePicker, SCStatusBar, SCGrid;
{$ENDREGION}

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
  { the palette's pages, as Delphi's: the standard controls are SC's (the controls package), the picture box,
    the title bar and the timer the platform's (UI.*) }
  RegisterFormClasses([TLabel, TEdit, TMemo, TButton, TCheckBox, TRadioButton, TListBox, TComboBox, TGroupBox,
    TRadioGroup, TPanel], 'Standard');
  RegisterFormClasses([TMaskEdit, TImage, TScrollBox, TSpinEdit], 'Additional');
  RegisterFormClasses([TPageControl, TTreeView, TDateTimePicker, TStatusBar], 'Win32');
  RegisterFormClasses([TGrid], 'Data Controls');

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
