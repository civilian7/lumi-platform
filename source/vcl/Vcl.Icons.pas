unit Vcl.Icons;

{ The palette: the pages of the platform's components and their icons. The icons: SVG files in
  source\vcl\icons (24 units, one colour - currentColor - so a palette draws them in its own),
  compiled in and registered with the component classes (Vcl.FormFile.RegisterFormClassIcon). Delphi
  keeps such pictures as small bitmaps in .dcr files; these are vectors and stay sharp at any size and
  DPI. Design-time, like the .dcr: in the design package dclvcl and in the IDE. }

interface

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.FormFile, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.Timers,
  Vcl.Labels, Vcl.Edit, Vcl.Memo, Vcl.Buttons, Vcl.CheckControls, Vcl.ListBox, Vcl.ComboBox, Vcl.RadioGroup, Vcl.Panel, Vcl.Mask,
  Vcl.ScrollBox, Vcl.Samples.Spin, Vcl.PageControl, Vcl.TreeView, Vcl.DateTimePicker, Vcl.StatusBar, Vcl.Grid, Vcl.RangeControls,
  Vcl.Shape, Vcl.Bevel, Vcl.Splitter, Vcl.FlowPanel, Vcl.GridPanel, Vcl.ValEdit, Vcl.PaintBox, Vcl.TabControl, Vcl.UpDown,
  Vcl.MonthCalendar, Vcl.ListView, Vcl.Bar, Vcl.WinXCtrls, Vcl.PrintDialog, Vcl.TaskDialog, Vcl.ActionList,
  Data.DB, Data.MemDS, Vcl.DataControls, Vcl.DBGrids, Vcl.DbLookupCombo, Vcl.DbNavigator, Vcl.MemTable;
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
{$embedstr MenuBarIcon 'icons\MenuBar.svg'}
{$embedstr PopupMenuIcon 'icons\PopupMenu.svg'}
{$embedstr ActionListIcon 'icons\ActionList.svg'}
{$embedstr DataSourceIcon 'icons\DataSource.svg'}
{$embedstr RatingIcon 'icons\Rating.svg'}
{$embedstr MemDataSetIcon 'icons\MemDataSet.svg'}
{$embedstr DbNavigatorIcon 'icons\DbNavigator.svg'}
{$embedstr MemoIcon 'icons\Memo.svg'}
{$embedstr ListBoxIcon 'icons\ListBox.svg'}
{$embedstr ComboBoxIcon 'icons\ComboBox.svg'}
{$embedstr ScrollBarIcon 'icons\ScrollBar.svg'}
{$embedstr RadioGroupIcon 'icons\RadioGroup.svg'}
{$embedstr SpeedButtonIcon 'icons\SpeedButton.svg'}
{$embedstr MaskEditIcon 'icons\MaskEdit.svg'}
{$embedstr ShapeIcon 'icons\Shape.svg'}
{$embedstr BevelIcon 'icons\Bevel.svg'}
{$embedstr ScrollBoxIcon 'icons\ScrollBox.svg'}
{$embedstr SplitterIcon 'icons\Splitter.svg'}
{$embedstr FlowPanelIcon 'icons\FlowPanel.svg'}
{$embedstr GridPanelIcon 'icons\GridPanel.svg'}
{$embedstr ValueListEditorIcon 'icons\ValueListEditor.svg'}
{$embedstr LinkLabelIcon 'icons\LinkLabel.svg'}
{$embedstr SpinEditIcon 'icons\SpinEdit.svg'}
{$embedstr PaintBoxIcon 'icons\PaintBox.svg'}
{$embedstr TabControlIcon 'icons\TabControl.svg'}
{$embedstr PageControlIcon 'icons\PageControl.svg'}
{$embedstr SliderIcon 'icons\Slider.svg'}
{$embedstr ProgressBarIcon 'icons\ProgressBar.svg'}
{$embedstr UpDownIcon 'icons\UpDown.svg'}
{$embedstr DateTimePickerIcon 'icons\DateTimePicker.svg'}
{$embedstr MonthCalendarIcon 'icons\MonthCalendar.svg'}
{$embedstr TreeViewIcon 'icons\TreeView.svg'}
{$embedstr ListViewIcon 'icons\ListView.svg'}
{$embedstr StatusBarIcon 'icons\StatusBar.svg'}
{$embedstr ToolBarIcon 'icons\ToolBar.svg'}
{$embedstr SwitchIcon 'icons\Switch.svg'}
{$embedstr SearchBoxIcon 'icons\SearchBox.svg'}
{$embedstr PrintDialogIcon 'icons\PrintDialog.svg'}
{$embedstr TaskDialogIcon 'icons\TaskDialog.svg'}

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
  RegisterFormClasses([TMenuBar, TPopupMenu, TLabel, TEdit, TMemo, TButton, TCheckBox, TRadioButton, TListBox,
    TComboBox, TScrollBar, TGroupBox, TRadioGroup, TPanel, TActionList], 'Standard');
  RegisterFormClasses([TSpeedButton, TMaskEdit, TImage, TShape, TBevel, TScrollBox, TSplitter, TFlowPanel, TGridPanel,
    TValueListEditor, TLinkLabel, TSpinEdit, TPaintBox], 'Additional');
  RegisterFormClasses([TTabControl, TPageControl, TSlider, TProgressBar, TUpDown, TDateTimePicker, TMonthCalendar,
    TTreeView, TListView, TStatusBar, TToolBar], 'Win32');
  RegisterFormClasses([TSwitch, TSearchBox], 'Windows 10');
  RegisterFormClasses([TPrintDialog, TTaskDialog], 'Dialogs');
  { Delphi's StringGrid place }
  RegisterFormClasses([TGrid], 'Additional');
  { the in-memory table: its rows text in the form file (FireDAC's TFDMemTable place) }
  RegisterFormClasses([TDataSource, TMemTable], 'Data Access');
  { Delphi's order (DBGrid, DBNavigator, DBText, DBEdit, DBMemo, DBImage, DBListBox, DBComboBox, DBCheckBox, DBRadioGroup,
    DBLookupComboBox), then SC's own }
  RegisterFormClasses([TDbGrid, TDbNavigator, TDbText, TDbEdit, TDbMemo, TDbImage, TDbListBox, TDbComboBox, TDbCheckBox, TDbRadioGroup,
    TDbLookupCombo, TDbMaskEdit, TDbButtonEdit, TDbComboEdit, TDbSpinEdit, TDbDateTimePicker, TDbMonthCalendar,
    TDbSwitch, TDbSlider, TDbRating, TDbColorButton], 'Data Controls');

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
  RegisterFormClassIcon(TMenuBar, Utf8Text(MenuBarIcon));
  RegisterFormClassIcon(TPopupMenu, Utf8Text(PopupMenuIcon));
  RegisterFormClassIcon(TActionList, Utf8Text(ActionListIcon));
  RegisterFormClassIcon(TDataSource, Utf8Text(DataSourceIcon));
  RegisterFormClassIcon(TMemTable, Utf8Text(MemDataSetIcon));
  { a data control: its control's picture }
  RegisterFormClassIcon(TDbGrid, Utf8Text(GridIcon));
  RegisterFormClassIcon(TDbNavigator, Utf8Text(DbNavigatorIcon));
  RegisterFormClassIcon(TDbText, Utf8Text(LabelIcon));
  RegisterFormClassIcon(TDbEdit, Utf8Text(EditIcon));
  RegisterFormClassIcon(TDbMemo, Utf8Text(MemoIcon));
  RegisterFormClassIcon(TDbImage, Utf8Text(ImageIcon));
  RegisterFormClassIcon(TDbListBox, Utf8Text(ListBoxIcon));
  RegisterFormClassIcon(TDbComboBox, Utf8Text(ComboBoxIcon));
  RegisterFormClassIcon(TDbCheckBox, Utf8Text(CheckBoxIcon));
  RegisterFormClassIcon(TDbRadioGroup, Utf8Text(RadioGroupIcon));
  RegisterFormClassIcon(TDbLookupCombo, Utf8Text(ComboBoxIcon));
  RegisterFormClassIcon(TDbMaskEdit, Utf8Text(MaskEditIcon));
  RegisterFormClassIcon(TDbButtonEdit, Utf8Text(EditIcon));
  RegisterFormClassIcon(TDbComboEdit, Utf8Text(ComboBoxIcon));
  RegisterFormClassIcon(TDbSpinEdit, Utf8Text(SpinEditIcon));
  RegisterFormClassIcon(TDbDateTimePicker, Utf8Text(DateTimePickerIcon));
  RegisterFormClassIcon(TDbMonthCalendar, Utf8Text(MonthCalendarIcon));
  RegisterFormClassIcon(TDbSwitch, Utf8Text(SwitchIcon));
  RegisterFormClassIcon(TDbSlider, Utf8Text(SliderIcon));
  RegisterFormClassIcon(TDbRating, Utf8Text(RatingIcon));
  RegisterFormClassIcon(TDbColorButton, Utf8Text(ButtonIcon));
  RegisterFormClassIcon(TMemo, Utf8Text(MemoIcon));
  RegisterFormClassIcon(TListBox, Utf8Text(ListBoxIcon));
  RegisterFormClassIcon(TComboBox, Utf8Text(ComboBoxIcon));
  RegisterFormClassIcon(TScrollBar, Utf8Text(ScrollBarIcon));
  RegisterFormClassIcon(TRadioGroup, Utf8Text(RadioGroupIcon));
  RegisterFormClassIcon(TSpeedButton, Utf8Text(SpeedButtonIcon));
  RegisterFormClassIcon(TMaskEdit, Utf8Text(MaskEditIcon));
  RegisterFormClassIcon(TShape, Utf8Text(ShapeIcon));
  RegisterFormClassIcon(TBevel, Utf8Text(BevelIcon));
  RegisterFormClassIcon(TScrollBox, Utf8Text(ScrollBoxIcon));
  RegisterFormClassIcon(TSplitter, Utf8Text(SplitterIcon));
  RegisterFormClassIcon(TFlowPanel, Utf8Text(FlowPanelIcon));
  RegisterFormClassIcon(TGridPanel, Utf8Text(GridPanelIcon));
  RegisterFormClassIcon(TValueListEditor, Utf8Text(ValueListEditorIcon));
  RegisterFormClassIcon(TLinkLabel, Utf8Text(LinkLabelIcon));
  RegisterFormClassIcon(TSpinEdit, Utf8Text(SpinEditIcon));
  RegisterFormClassIcon(TPaintBox, Utf8Text(PaintBoxIcon));
  RegisterFormClassIcon(TTabControl, Utf8Text(TabControlIcon));
  RegisterFormClassIcon(TPageControl, Utf8Text(PageControlIcon));
  RegisterFormClassIcon(TSlider, Utf8Text(SliderIcon));
  RegisterFormClassIcon(TProgressBar, Utf8Text(ProgressBarIcon));
  RegisterFormClassIcon(TUpDown, Utf8Text(UpDownIcon));
  RegisterFormClassIcon(TDateTimePicker, Utf8Text(DateTimePickerIcon));
  RegisterFormClassIcon(TMonthCalendar, Utf8Text(MonthCalendarIcon));
  RegisterFormClassIcon(TTreeView, Utf8Text(TreeViewIcon));
  RegisterFormClassIcon(TListView, Utf8Text(ListViewIcon));
  RegisterFormClassIcon(TStatusBar, Utf8Text(StatusBarIcon));
  RegisterFormClassIcon(TToolBar, Utf8Text(ToolBarIcon));
  RegisterFormClassIcon(TSwitch, Utf8Text(SwitchIcon));
  RegisterFormClassIcon(TSearchBox, Utf8Text(SearchBoxIcon));
  RegisterFormClassIcon(TPrintDialog, Utf8Text(PrintDialogIcon));
  RegisterFormClassIcon(TTaskDialog, Utf8Text(TaskDialogIcon));

end.
