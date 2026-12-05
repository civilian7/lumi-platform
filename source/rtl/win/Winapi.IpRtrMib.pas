unit Winapi.IpRtrMib;

{ the platform's mode, written here: the RTL's units (in their own modes) are built with these units }
{$mode unleashed}

{ Delphi's Winapi.IpRtrMib: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. The MIB tables (MIB_IFROW, MIB_IFTABLE). }

interface

uses
  Winapi.Windows,
  export Win32.NetworkManagement.IpHelper,
  export Win32.Delphi;

implementation

end.
