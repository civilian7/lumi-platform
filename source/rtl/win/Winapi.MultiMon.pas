unit Winapi.MultiMon;

{ the platform's mode, written here: the RTL's units (in their own modes) are built with these units }
{$mode unleashed}

{ Delphi's Winapi.MultiMon: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Monitors: in Winapi.Windows already (MonitorFromRect, GetMonitorInfo). }

interface

uses
  Winapi.Windows,
  export Win32.Graphics.Gdi,
  export Win32.Delphi;

implementation

end.
