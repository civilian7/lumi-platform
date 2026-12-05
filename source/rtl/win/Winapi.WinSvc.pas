unit Winapi.WinSvc;

{ the platform's mode, written here: the RTL's units (in their own modes) are built with these units }
{$mode unleashed}

{ Delphi's Winapi.WinSvc: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. The service control manager. }

interface

uses
  Winapi.Windows,
  export Win32.System.Services,
  export Win32.Delphi;

implementation

end.
