unit Winapi.AccCtrl;

{ the platform's mode, written here: the RTL's units (in their own modes) are built with these units }
{$mode unleashed}

{ Delphi's Winapi.AccCtrl: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Access control types (SE_OBJECT_TYPE, EXPLICIT_ACCESS). }

interface

uses
  Winapi.Windows,
  export Win32.Security.Authorization,
  export Win32.Delphi;

implementation

end.
