unit Winapi.TlHelp32;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.TlHelp32: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Process and module snapshots. }

interface

uses
  Winapi.Windows,
  export Win32.System.Diagnostics.ToolHelp,
  export Win32.Delphi;

implementation

end.
