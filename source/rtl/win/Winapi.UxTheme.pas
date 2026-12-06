unit Winapi.UxTheme;

{ the platform's mode, written here: the RTL's units (in their own modes) are built with these units }
{$mode unleashed}

{ Delphi's Winapi.UxTheme: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Visual styles: OpenThemeData, DrawThemeBackground, MARGINS. }

interface

uses
  Winapi.Windows,
  export Win32.UI.Controls,
  export Win32.Delphi;

type
  { Delphi's (not made in Win32.Delphi: Vcl.WinControls has a TMargins class) }
  TMargins = MARGINS;
  PMargins = ^MARGINS;

implementation

end.
