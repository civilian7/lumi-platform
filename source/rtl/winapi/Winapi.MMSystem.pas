unit Winapi.MMSystem;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.MMSystem: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Multimedia: waveOut, timeBeginPeriod, PlaySound. }

interface

uses
  Winapi.Windows,
  export Win32.Media,
  export Win32.Media.Audio,
  export Win32.Delphi;

implementation

end.
