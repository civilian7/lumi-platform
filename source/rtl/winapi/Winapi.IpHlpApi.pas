unit Winapi.IpHlpApi;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.IpHlpApi: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. The IP helper functions (GetAdaptersAddresses, GetIfTable). }

interface

uses
  Winapi.Windows,
  export Winapi.IpTypes,
  export Win32.NetworkManagement.IpHelper,
  export Win32.Delphi;

implementation

end.
