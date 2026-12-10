{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Copyright (c) 2017 WiNDDRiVER(soulawing@gmail.com)                     }
{                                                                              }
{       Homepage: https://github.com/winddriver/Delphi-Cross-Socket            }
{                                                                              }
{******************************************************************************}
unit Net.Socket;

interface

uses
  Net.Socket.Base,
  Net.Socket.Iocp;

type
  // Windows 전용 - IOCP 백엔드만 사용
  TListen = TIocpListen;

  TConnection = TIocpConnection;

  TNetSocket = TIocpSocket;

implementation

end.

