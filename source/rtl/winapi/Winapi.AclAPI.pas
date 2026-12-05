unit Winapi.AclAPI;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.AclAPI: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Security descriptors of named objects (GetNamedSecurityInfo). }

interface

uses
  Winapi.Windows,
  export Win32.Security.Authorization,
  export Win32.Delphi;

type
  PPSID = ^PSID;
  PPACL = ^PACL;

implementation

end.
