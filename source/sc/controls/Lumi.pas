unit Lumi;

{ The platform in one name: `uses Lumi;` (or lumi.json "uses": ["Lumi"],
  which gives it to every unit of a project) brings forms, controls, styles,
  settings, the command line and data windows. The units stay reachable by
  their own names (UI.Forms.TForm) and can be used one by one as well.

  Internal units (UI.Automation, Vcl.Rtti, the Windows API) are not passed on:
  name them when you need them. }

interface

uses export
  UI.Styles,
  UI.Graphics,
  UI.Controls,
  UI.Forms,
  UI.StdCtrls,
  UI.Grids,
  { the standard controls (SC's, the controls package): Label, Edit, Memo, Button, CheckBox, RadioButton,
    GroupBox, Panel, ListBox, ComboBox, Grid }
  SCLabels,
  SCEdit,
  SCMemo,
  SCButtons,
  SCCheckControls,
  SCPanel,
  SCListBox,
  SCComboBox,
  SCGrid,
  Vcl.FormFile,
  UI.Settings,
  Vcl.CommandLine,
  Data.Window;

implementation

end.
