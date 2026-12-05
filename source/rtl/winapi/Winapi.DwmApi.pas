unit Winapi.DwmApi;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.DwmApi: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. The desktop window manager. }

interface

uses
  Winapi.Windows,
  export Win32.Graphics.Dwm,
  export Win32.UI.Controls,
  export Win32.Delphi;

implementation

end.
