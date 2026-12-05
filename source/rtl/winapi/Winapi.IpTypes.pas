unit Winapi.IpTypes;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.IpTypes: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. IP helper types: the adapter address lists. }

interface

uses
  Winapi.Windows,
  export Win32.NetworkManagement.IpHelper,
  export Win32.Networking.WinSock,
  export Win32.Delphi;

type
  { the SDK's unsuffixed names: the Vista (LH) layout }
  IP_ADAPTER_ADDRESSES = IP_ADAPTER_ADDRESSES_LH;
  PIP_ADAPTER_ADDRESSES = ^IP_ADAPTER_ADDRESSES_LH;
  IP_ADAPTER_UNICAST_ADDRESS = IP_ADAPTER_UNICAST_ADDRESS_LH;
  PIP_ADAPTER_UNICAST_ADDRESS = ^IP_ADAPTER_UNICAST_ADDRESS_LH;
  IP_ADAPTER_GATEWAY_ADDRESS = IP_ADAPTER_GATEWAY_ADDRESS_LH;
  PIP_ADAPTER_GATEWAY_ADDRESS = ^IP_ADAPTER_GATEWAY_ADDRESS_LH;

implementation

end.
