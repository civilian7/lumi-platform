unit Winapi.IpHlpApi;

{ Delphi's Winapi.IpHlpApi for MoonCompiler (FPC): FPC's IpHlpApi passed on,
  with GetAdaptersAddresses taking the Vista+ adapter record of Winapi.IpTypes. }

interface

uses
  Windows, export IpHlpApi, Winapi.IpTypes;

function GetAdaptersAddresses(Family: ULONG; Flags: ULONG; Reserved: Pointer;
  AdapterAddresses: PIP_ADAPTER_ADDRESSES; SizePointer: PULONG): ULONG; stdcall;
  external 'iphlpapi.dll' name 'GetAdaptersAddresses';

implementation

end.
