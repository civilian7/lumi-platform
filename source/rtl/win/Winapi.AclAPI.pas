unit Winapi.AclAPI;

{ the platform's mode, written here: the RTL's units (in their own modes) are built with these units }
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
