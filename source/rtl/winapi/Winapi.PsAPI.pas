unit Winapi.PsAPI;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.PsAPI: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Process status: GetModuleFileNameEx, GetProcessMemoryInfo. }

interface

uses
  Winapi.Windows,
  export Win32.System.ProcessStatus,
  export Win32.Delphi;

implementation

end.
