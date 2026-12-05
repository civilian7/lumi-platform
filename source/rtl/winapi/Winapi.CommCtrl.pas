unit Winapi.CommCtrl;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.CommCtrl: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. The common controls: image lists, list views, tree views. }

interface

uses
  Winapi.Windows,
  export Win32.UI.Controls,
  { the window subclass helpers (SetWindowSubclass, DefSubclassProc: comctl32, the metadata puts them in Shell) }
  export Win32.UI.Shell,
  export Win32.Delphi;

implementation

end.
