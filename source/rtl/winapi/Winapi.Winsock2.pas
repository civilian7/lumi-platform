unit Winapi.Winsock2;

{ Delphi's Winapi.Winsock2 for MoonCompiler (FPC): FPC's WinSock2 passed on,
  plus Delphi's names and parameter forms (sendto / recvfrom with a
  PSockAddr, the multicast request records, _FD_SET). }

interface

uses
  Windows, export WinSock2;

type
  in6_addr = TIn6Addr;

  ip_mreq = record
    imr_multiaddr: TInAddr;
    imr_interface: TInAddr;
  end;
  TIPMReq = ip_mreq;

  ipv6_mreq = record
    ipv6mr_multiaddr: TIn6Addr;
    ipv6mr_interface: Cardinal;
  end;
  TIPv6MReq = ipv6_mreq;

function sendto(s: TSocket; const Buf; len, flags: Integer; toaddr: PSockAddr; tolen: Integer): Integer; overload; stdcall;
  external 'ws2_32.dll' name 'sendto';
function recvfrom(s: TSocket; var Buf; len, flags: Integer; from: PSockAddr; fromlen: PInteger): Integer; overload; stdcall;
  external 'ws2_32.dll' name 'recvfrom';
function recvfrom(s: TSocket; var Buf; len, flags: Integer; var from: TSockAddr; var fromlen: Integer): Integer; overload; stdcall;
  external 'ws2_32.dll' name 'recvfrom';

procedure _FD_SET(Socket: TSocket; var FDSet: TFDSet); inline;

implementation

procedure _FD_SET(Socket: TSocket; var FDSet: TFDSet);
begin
  FD_SET(Socket, FDSet);
end;

end.
