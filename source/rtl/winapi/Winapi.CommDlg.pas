unit Winapi.CommDlg;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.CommDlg: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. The common dialogs: GetOpenFileName, ChooseColor, PrintDlg. }

interface

uses
  Winapi.Windows,
  export Win32.UI.Controls.Dialogs,
  export Win32.Delphi;

implementation

end.
