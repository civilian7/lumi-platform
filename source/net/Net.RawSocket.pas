unit Net.RawSocket;

interface

uses
  System.SysUtils,
  Net.SocketAPI,
  Winapi.Windows,
  Net.Winsock2,
  Net.Wship6;

type
  /// <summary>
  ///   간단한 소켓 조작 클래스
  /// </summary>
  TRawSocket = class
  private
    FPeerAddr: string;
    FPeerPort: Word;
    FSockAddr: TRawSockAddrIn;
    FSocket: THandle;
  public
    /// <summary>
    ///   Socket 닫기
    /// </summary>
    procedure Close;
    /// <summary>
    ///   호스트에 연결, IPv6 지원
    /// </summary>
    function Connect(const AHost: string; APort: Word): Integer;
    /// <summary>
    ///   Socket을 지정한 주소와 포트에 바인딩, IPv6 지원
    /// </summary>
    function Bind(const Addr: string; APort: Word): Integer;
    /// <summary>
    ///   리스닝 시작
    /// </summary>
    function Listen(backlog: Integer = SOMAXCONN): Integer;
    /// <summary>
    ///   연결 요청 하나를 수락하고 Socket을 할당
    /// </summary>
    function Accept(Addr: PSockAddr; AddrLen: PInteger): THandle;
    /// <summary>
    ///   데이터 수신
    /// </summary>
    function Recv(var Buf; len: Integer; flags: Integer = 0): Integer;
    /// <summary>
    ///   데이터 전송
    /// </summary>
    function Send(const Buf; len: Integer; flags: Integer = 0): Integer;
    /// <summary>
    ///    지정한 주소/포트로부터 데이터 수신(UDP용)
    /// </summary>
    function RecvFrom(const Addr: PSockAddr; var AddrLen: Integer; var Buf; len: Integer; flags: Integer = 0): Integer;
    /// <summary>
    ///    지정한 주소/포트로 데이터 전송(UDP용)
    /// </summary>
    function SendTo(const Addr: PSockAddr; AddrLen: Integer; const Buf; len: Integer; flags: Integer = 0): Integer;
    /// <summary>
    ///    소켓이 유효한지 판단
    /// </summary>
    function IsValid: Boolean;

    /// <summary>원격 피어의 IP 주소 문자열. 연결 시 채워진다.</summary>
    property PeerAddr: string read FPeerAddr;
    /// <summary>원격 피어의 포트 번호. 연결 시 채워진다.</summary>
    property PeerPort: Word read FPeerPort;
    /// <summary>
    ///    소켓 주소 정보
    ///    원격에 Connect한 소켓이면 이 주소에는 원격 주소 정보가 저장됨
    ///    로컬에 Bind한 소켓이면 이 주소에는 로컬 주소 정보가 저장됨
    /// </summary>
    property SockAddr: TRawSockAddrIn read FSockAddr;
    /// <summary>
    ///    소켓 핸들
    /// </summary>
    property Socket: THandle read FSocket;
  end;

implementation

{ TRawSocket }

procedure TRawSocket.Close;
begin
  if (FSocket = INVALID_HANDLE_VALUE) then
    Exit;

  TSocketAPI.CloseSocket(FSocket);
  FSocket := INVALID_HANDLE_VALUE;
end;

function TRawSocket.Connect(const AHost: string; APort: Word): Integer;
var
  LHints: TRawAddrInfo;
  LAddrInfo: PRawAddrInfo;
begin
  FillChar(LHints, SizeOf(TRawAddrInfo), 0);
  LHints.ai_family := AF_UNSPEC;
  LHints.ai_socktype := SOCK_STREAM;
  LHints.ai_protocol := IPPROTO_TCP;
  LAddrInfo := TSocketAPI.GetAddrInfo(AHost, APort.ToString, LHints);

  if (LAddrInfo = nil) then
    Exit(-1);

  try
    FSocket := TSocketAPI.NewSocket(LAddrInfo.ai_family, LAddrInfo.ai_socktype, LAddrInfo.ai_protocol);
    if (FSocket = INVALID_HANDLE_VALUE) then
      Exit(-1);

    FSockAddr.AddrLen := LAddrInfo.ai_addrlen;
    Move(LAddrInfo.ai_addr^, FSockAddr.Addr, LAddrInfo.ai_addrlen);
    TSocketAPI.ExtractAddrInfo(@FSockAddr.Addr, FSockAddr.AddrLen, FPeerAddr, FPeerPort);

    // 엔진 소켓(TSocketBase.KeepAliveIdle/Interval 기본값)과 같은 값을 쓴다
    TSocketAPI.SetKeepAlive(FSocket, KEEPALIVE_IDLE_DEFAULT, KEEPALIVE_INTERVAL_DEFAULT, KEEPALIVE_COUNT_DEFAULT);
    Result := TSocketAPI.Connect(FSocket, @FSockAddr.Addr, FSockAddr.AddrLen);
  finally
    TSocketAPI.FreeAddrInfo(LAddrInfo);
  end;
end;

function TRawSocket.Bind(const Addr: string; APort: Word): Integer;
var
  LHints: TRawAddrInfo;
  LAddrInfo: PRawAddrInfo;
begin
  FillChar(LHints, SizeOf(TRawAddrInfo), 0);
  LHints.ai_family := AF_UNSPEC;
  LHints.ai_socktype := SOCK_STREAM;
  LHints.ai_protocol := IPPROTO_TCP;
  LAddrInfo := TSocketAPI.GetAddrInfo(Addr, APort.ToString, LHints);
  if (LAddrInfo = nil) then
    Exit(-1);

  FSockAddr.AddrLen := LAddrInfo.ai_addrlen;
  Move(LAddrInfo.ai_addr^, FSockAddr.Addr, LAddrInfo.ai_addrlen);
  TSocketAPI.FreeAddrInfo(LAddrInfo);
  TSocketAPI.ExtractAddrInfo(@FSockAddr.Addr, FSockAddr.AddrLen, FPeerAddr, FPeerPort);
  Result := TSocketAPI.Bind(FSocket, @FSockAddr.Addr, FSockAddr.AddrLen);
end;

function TRawSocket.Listen(backlog: Integer): Integer;
begin
  Result := TSocketAPI.Listen(FSocket, backlog);
end;

function TRawSocket.Accept(Addr: PSockAddr; AddrLen: PInteger): THandle;
begin
  Result := TSocketAPI.Accept(FSocket, Addr, AddrLen);
end;

function TRawSocket.Recv(var Buf; len, flags: Integer): Integer;
begin
  Result := TSocketAPI.Recv(FSocket, Buf, len, flags);
end;

function TRawSocket.Send(const Buf; len, flags: Integer): Integer;
begin
  Result := TSocketAPI.Send(FSocket, Buf, len, flags);
end;

function TRawSocket.RecvFrom(const Addr: PSockAddr; var AddrLen: Integer; var Buf; len, flags: Integer): Integer;
begin
  Result := TSocketAPI.RecvFrom(FSocket, Addr, AddrLen, Buf, len, flags);
end;

function TRawSocket.SendTo(const Addr: PSockAddr; AddrLen: Integer; const Buf; len: Integer; flags: Integer): Integer;
begin
  Result := TSocketAPI.SendTo(FSocket, Addr, AddrLen, Buf, len, flags);
end;

function TRawSocket.IsValid: Boolean;
begin
  Result := TSocketAPI.IsValidSocket(FSocket);
end;

end.
