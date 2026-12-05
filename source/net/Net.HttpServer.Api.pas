/// <summary>
///   sc_httpserver.dll import — civetweb 기반 HTTP/SSE/WebSocket 서버
/// </summary>
{ 로드 지연(delayed): 디자인타임 패키지가 이 유닛을 참조할 때, DLL 이 없으면 로드타임
  링크는 BPL 자체를 못 올리게 만든다(빌드로는 드러나지 않는 실패). delayed 로 두면
  BPL 은 정상 로드되고 첫 호출 시점에 사람이 읽을 수 있는 예외가 난다. }
unit Net.HttpServer.Api;

{ delayed 는 Windows 전용 지시어라 W1002(SYMBOL_PLATFORM)가 <b>선언마다</b> 뜬다(여기서는 60여 건).
  이 유닛은 <b>Windows 전용 DLL 바인딩</b> 자체이므로 경고에 뜻이 없다 —
  유닛 범위로만 끈다(전역 억제 아님). 같은 그룹의 Net.Http.Api 와 같은 처리. }
{$WARN SYMBOL_PLATFORM OFF}

interface

const
  SCHttpServerDll = 'sc_httpserver.dll';

{ ---------- Callback Types ---------- }

type
  /// <summary>
  ///   HTTP 요청 콜백 (워커 스레드에서 호출)
  /// </summary>
  TSCHSRequestCallback = procedure(
    AReqId: Integer;
    AMethod: PWideChar;
    APath: PWideChar;
    APathParams: PWideChar;
    AQuery: PWideChar;
    AHeaders: PWideChar;
    ABody: PWideChar;
    ABodyLen: Integer;
    AUserData: Pointer
  ); stdcall;

  /// <summary>
  ///   SSE 연결 콜백
  /// </summary>
  TSCHSSSEConnectCallback = procedure(
    AConnId: Integer;
    APath: PWideChar;
    APathParams: PWideChar;
    AQuery: PWideChar;
    AHeaders: PWideChar;
    AUserData: Pointer
  ); stdcall;

  /// <summary>
  ///   SSE 연결 해제 콜백
  /// </summary>
  TSCHSSSEDisconnectCallback = procedure(
    AConnId: Integer;
    AUserData: Pointer
  ); stdcall;

  /// <summary>
  ///   WebSocket 콜백 (msgType: 0=open, 1=text, 2=binary, 3=close)
  /// </summary>
  TSCHSWSCallback = procedure(
    AConnId: Integer;
    AData: PWideChar;
    ADataLen: Integer;
    AMsgType: Integer;
    AUserData: Pointer
  ); stdcall;

{ ---------- Lifecycle ---------- }

/// <summary>
///   원시 요청 본문 바이트. <c>ABuf=nil</c> 이면 필요한 바이트 수만 돌려준다.
///   <c>-1</c> 은 모르는 요청 번호(이미 응답했거나 틀린 번호).
/// </summary>
/// <remarks>
///   주의: <b>라우트 핸들러 안에서만 뜻이 있다</b> — 응답을 보내면 그 요청은 사라진다.
///   <para>주의: <b>왜 필요한가</b>: 콜백으로 오는 <c>ABody</c> 는 네이티브가
///   <c>MultiByteToWideChar(CP_UTF8)</c> 로 바꾼 것이라, 유효한 UTF-8 이 아닌 바이트열이
///   전부 U+FFFD 로 뭉개진다 — multipart 로 올린 사진·zip 이 핸들러에 닿기 전에 이미
///   깨져 있다. 글자만 다루는 동안에는 드러나지 않아 더 위험하다.</para>
///   <para>주의: <b>낡은 DLL 에는 이 함수가 없다</b> — 그런 DLL 을 쓰는 컴퓨터가 있으므로
///   <c>SCHttpHasRequestBody</c> 로 먼저 확인하고 부른다.</para>
/// </remarks>
function SCHS_GetRequestBody(AReqId: Integer; ABuf: Pointer; ACap: Integer): Integer; stdcall;

/// <summary>
///   서버 인스턴스 생성
/// </summary>
/// <returns>
///   서버 핸들 (>0) 또는 0 (실패)
/// </returns>
function SCHS_Create: Integer; stdcall;

/// <summary>
///   서버 인스턴스 파괴
/// </summary>
procedure SCHS_Destroy(AHandle: Integer); stdcall;

{ ---------- Configuration ---------- }

/// <summary>
///   리스닝 포트 설정 (기본: 8080)
/// </summary>
procedure SCHS_SetPort(AHandle: Integer; APort: Integer); stdcall;

/// <summary>
///   바인드 주소 설정 (기본: '127.0.0.1', 전체 허용: '0.0.0.0')
/// </summary>
procedure SCHS_SetBindAddress(AHandle: Integer; AAddress: PWideChar); stdcall;

/// <summary>
///   TLS 인증서 설정 (OpenSSL 필요)
/// </summary>
procedure SCHS_SetTLS(AHandle: Integer; ACertPath, AKeyPath: PWideChar); stdcall;

/// <summary>
///   정적 파일 디렉토리 설정
/// </summary>
procedure SCHS_SetStaticDir(AHandle: Integer; AUrlPrefix, ALocalPath: PWideChar); stdcall;

/// <summary>
///   요청 타임아웃 설정 (밀리초, 기본: 30000)
/// </summary>
procedure SCHS_SetTimeout(AHandle: Integer; AMilliseconds: Integer); stdcall;

/// <summary>
///   워커 스레드 수 설정 (기본: 10)
/// </summary>
procedure SCHS_SetThreads(AHandle: Integer; ACount: Integer); stdcall;

/// <summary>
///   CORS 허용 오리진 설정 ('*' 또는 특정 도메인)
/// </summary>
procedure SCHS_SetCORS(AHandle: Integer; AAllowOrigin: PWideChar); stdcall;

/// <summary>
///   자동 압축 설정 (Brotli/gzip, AMinSize: 최소 바이트, 0=비활성)
/// </summary>
procedure SCHS_SetCompression(AHandle: Integer; AMinSize: Integer); stdcall;

{ ---------- Router ---------- }

/// <summary>
///   HTTP 라우트 등록
/// </summary>
/// <param name="AMethod">
///   "GET","POST","PUT","PATCH","DELETE","*"
/// </param>
/// <param name="APattern">
///   "/api/users/:id" 형식
/// </param>
/// <returns>
///   라우트 ID (>0) 또는 0 (실패)
/// </returns>
function SCHS_Route(AHandle: Integer; AMethod, APattern: PWideChar;
  ACallback: TSCHSRequestCallback; AUserData: Pointer): Integer; stdcall;

/// <summary>
///   SSE 라우트 등록
/// </summary>
function SCHS_RouteSSE(AHandle: Integer; APattern: PWideChar;
  AOnConnect: TSCHSSSEConnectCallback; AOnDisconnect: TSCHSSSEDisconnectCallback;
  AUserData: Pointer): Integer; stdcall;

/// <summary>
///   WebSocket 라우트 등록
/// </summary>
function SCHS_RouteWS(AHandle: Integer; APattern: PWideChar;
  ACallback: TSCHSWSCallback; AUserData: Pointer): Integer; stdcall;

{ ---------- Server Control ---------- }

/// <summary>
///   서버 시작 (1=성공, 0=실패)
/// </summary>
function SCHS_Start(AHandle: Integer): Integer; stdcall;

/// <summary>
///   서버 중지
/// </summary>
procedure SCHS_Stop(AHandle: Integer); stdcall;

/// <summary>
///   Graceful 중지: 진행중 요청 완료 대기 (1=완료, 0=타임아웃)
/// </summary>
function SCHS_StopGraceful(AHandle: Integer; ATimeoutMs: Integer): Integer; stdcall;

/// <summary>
///   서버 실행 중 여부 (1=실행중, 0=중지)
/// </summary>
function SCHS_IsRunning(AHandle: Integer): Integer; stdcall;

/// <summary>
///   마지막 에러 메시지 (nil이면 에러 없음)
/// </summary>
function SCHS_GetLastError(AHandle: Integer): PWideChar; stdcall;

{ ---------- HTTP Response ---------- }

/// <summary>
///   HTTP 응답 전송
/// </summary>
procedure SCHS_Respond(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders, ABody: PWideChar); stdcall;

/// <summary>
///   바이너리 HTTP 응답 전송
/// </summary>
procedure SCHS_RespondBinary(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders: PWideChar; AData: Pointer; ADataLen: Integer); stdcall;

{ ---------- Streamable HTTP (SSE as response body) ---------- }

/// <summary>
///   SSE 스트리밍 응답 시작 (연결 유지)
/// </summary>
procedure SCHS_RespondSSEStart(AReqId: Integer; AHeaders: PWideChar); stdcall;

/// <summary>
///   SSE 이벤트 전송 (스트리밍 응답)
/// </summary>
procedure SCHS_RespondSSESend(AReqId: Integer; AEvent, AData, AId: PWideChar); stdcall;

/// <summary>
///   SSE 스트리밍 응답 종료
/// </summary>
procedure SCHS_RespondSSEEnd(AReqId: Integer); stdcall;

{ ---------- SSE ---------- }

/// <summary>
///   SSE 이벤트 전송
/// </summary>
procedure SCHS_SSESend(AConnId: Integer; AEvent, AData: PWideChar); stdcall;

/// <summary>
///   SSE 이벤트 전송 (ID 포함, Last-Event-ID 지원)
/// </summary>
procedure SCHS_SSESendEx(AConnId: Integer; AEvent, AData, AId: PWideChar); stdcall;

/// <summary>
///   SSE 연결 종료
/// </summary>
procedure SCHS_SSEClose(AConnId: Integer); stdcall;

{ ---------- WebSocket ---------- }

/// <summary>
///   WebSocket 텍스트 메시지 전송
/// </summary>
procedure SCHS_WSSend(AConnId: Integer; AMessage: PWideChar); stdcall;

/// <summary>
///   WebSocket 바이너리 메시지 전송
/// </summary>
procedure SCHS_WSSendBinary(AConnId: Integer; AData: Pointer; ADataLen: Integer); stdcall;

/// <summary>
///   WebSocket 연결 종료
/// </summary>
procedure SCHS_WSClose(AConnId: Integer); stdcall;

/// <summary>WebSocket 연결의 상대 주소(<c>192.168.0.7</c>).</summary>
/// <remarks>
///   주의: 연결이 <b>살아 있는 동안만</b> 유효한 포인터다 — 쓰려면 곧바로 <c>string</c> 으로
///   복사한다. 연결이 없으면 <c>nil</c>.
/// </remarks>
function SCHS_WSGetRemoteAddr(AConnId: Integer): PWideChar; stdcall;

/// <summary>WebSocket 연결의 상대 포트. 연결이 없으면 <c>0</c>.</summary>
function SCHS_WSGetRemotePort(AConnId: Integer): Integer; stdcall;

/// <summary>보통 HTTP 요청의 상대 주소(<c>192.168.0.7</c>).</summary>
/// <remarks>
///   주의: <b>처리 중에만</b> 유효한 포인터다 — 응답을 보낸 뒤에는 <c>nil</c> 이다.
///   쓰려면 곧바로 <c>string</c> 으로 복사한다.
///   <para>HTTP 쪽에서 상대를 아는 유일한 통로다(IP 허용·차단 목록에 쓴다).</para>
///   <para>주의: <b>낡은 DLL 에는 이 함수가 없다.</b> <c>delayed</c> 임포트 실패는 SEH 라
///   <c>try..except</c> 를 그냥 통과해 프로세스를 죽인다 — 부르는 쪽이
///   <c>GetProcAddress</c> 로 <b>먼저 확인</b>한다(<c>TSCHttpRequest.RemoteAddr</c> 가
///   그렇게 한다).</para>
/// </remarks>
function SCHS_GetRemoteAddr(AReqId: Integer): PWideChar; stdcall;

implementation

uses
  System.DllLoader,
  System.SysUtils;

{ [platform] the DLL's routines found when first called (as the delayed imports were): a package
  cannot use delayed imports - their helper is in the program's start-up code only }
function LoadLibraryW(AName: PWideChar): THandle; stdcall; external 'kernel32.dll';
function GetProcAddress(AModule: THandle; AName: PAnsiChar): Pointer; stdcall; external 'kernel32.dll';

var
  GModule: THandle;

function Bound(const ADll, AName: string): Pointer;
begin
  if GModule = 0 then
  begin
    GModule := LoadLibraryW(PWideChar(UnicodeString(ADll)));
    if GModule = 0 then
      raise Exception.CreateFmt('%s could not be loaded', [ADll]);
  end;
  Result := GetProcAddress(GModule, PAnsiChar(AnsiString(AName)));
  if Result = nil then
    raise Exception.CreateFmt('%s has no %s', [ADll, AName]);
end;

type
  TSCHS_GetRequestBodyProc = function(AReqId: Integer; ABuf: Pointer; ACap: Integer): Integer; stdcall;

function SCHS_GetRequestBody(AReqId: Integer; ABuf: Pointer; ACap: Integer): Integer; stdcall;
begin
  Result := TSCHS_GetRequestBodyProc(Bound(SCHttpServerDll, 'SCHS_GetRequestBody'))(AReqId, ABuf, ACap);
end;

type
  TSCHS_CreateProc = function: Integer; stdcall;

function SCHS_Create: Integer; stdcall;
begin
  Result := TSCHS_CreateProc(Bound(SCHttpServerDll, 'SCHS_Create'))();
end;

type
  TSCHS_DestroyProc = procedure(AHandle: Integer); stdcall;

procedure SCHS_Destroy(AHandle: Integer); stdcall;
begin
  TSCHS_DestroyProc(Bound(SCHttpServerDll, 'SCHS_Destroy'))(AHandle);
end;

type
  TSCHS_SetPortProc = procedure(AHandle: Integer; APort: Integer); stdcall;

procedure SCHS_SetPort(AHandle: Integer; APort: Integer); stdcall;
begin
  TSCHS_SetPortProc(Bound(SCHttpServerDll, 'SCHS_SetPort'))(AHandle, APort);
end;

type
  TSCHS_SetBindAddressProc = procedure(AHandle: Integer; AAddress: PWideChar); stdcall;

procedure SCHS_SetBindAddress(AHandle: Integer; AAddress: PWideChar); stdcall;
begin
  TSCHS_SetBindAddressProc(Bound(SCHttpServerDll, 'SCHS_SetBindAddress'))(AHandle, AAddress);
end;

type
  TSCHS_SetTLSProc = procedure(AHandle: Integer; ACertPath, AKeyPath: PWideChar); stdcall;

procedure SCHS_SetTLS(AHandle: Integer; ACertPath, AKeyPath: PWideChar); stdcall;
begin
  TSCHS_SetTLSProc(Bound(SCHttpServerDll, 'SCHS_SetTLS'))(AHandle, ACertPath, AKeyPath);
end;

type
  TSCHS_SetStaticDirProc = procedure(AHandle: Integer; AUrlPrefix, ALocalPath: PWideChar); stdcall;

procedure SCHS_SetStaticDir(AHandle: Integer; AUrlPrefix, ALocalPath: PWideChar); stdcall;
begin
  TSCHS_SetStaticDirProc(Bound(SCHttpServerDll, 'SCHS_SetStaticDir'))(AHandle, AUrlPrefix, ALocalPath);
end;

type
  TSCHS_SetTimeoutProc = procedure(AHandle: Integer; AMilliseconds: Integer); stdcall;

procedure SCHS_SetTimeout(AHandle: Integer; AMilliseconds: Integer); stdcall;
begin
  TSCHS_SetTimeoutProc(Bound(SCHttpServerDll, 'SCHS_SetTimeout'))(AHandle, AMilliseconds);
end;

type
  TSCHS_SetThreadsProc = procedure(AHandle: Integer; ACount: Integer); stdcall;

procedure SCHS_SetThreads(AHandle: Integer; ACount: Integer); stdcall;
begin
  TSCHS_SetThreadsProc(Bound(SCHttpServerDll, 'SCHS_SetThreads'))(AHandle, ACount);
end;

type
  TSCHS_SetCORSProc = procedure(AHandle: Integer; AAllowOrigin: PWideChar); stdcall;

procedure SCHS_SetCORS(AHandle: Integer; AAllowOrigin: PWideChar); stdcall;
begin
  TSCHS_SetCORSProc(Bound(SCHttpServerDll, 'SCHS_SetCORS'))(AHandle, AAllowOrigin);
end;

type
  TSCHS_SetCompressionProc = procedure(AHandle: Integer; AMinSize: Integer); stdcall;

procedure SCHS_SetCompression(AHandle: Integer; AMinSize: Integer); stdcall;
begin
  TSCHS_SetCompressionProc(Bound(SCHttpServerDll, 'SCHS_SetCompression'))(AHandle, AMinSize);
end;

type
  TSCHS_RouteProc = function(AHandle: Integer; AMethod, APattern: PWideChar;
  ACallback: TSCHSRequestCallback; AUserData: Pointer): Integer; stdcall;

function SCHS_Route(AHandle: Integer; AMethod, APattern: PWideChar;
  ACallback: TSCHSRequestCallback; AUserData: Pointer): Integer; stdcall;
begin
  Result := TSCHS_RouteProc(Bound(SCHttpServerDll, 'SCHS_Route'))(AHandle, AMethod, APattern, ACallback, AUserData);
end;

type
  TSCHS_RouteSSEProc = function(AHandle: Integer; APattern: PWideChar;
  AOnConnect: TSCHSSSEConnectCallback; AOnDisconnect: TSCHSSSEDisconnectCallback;
  AUserData: Pointer): Integer; stdcall;

function SCHS_RouteSSE(AHandle: Integer; APattern: PWideChar;
  AOnConnect: TSCHSSSEConnectCallback; AOnDisconnect: TSCHSSSEDisconnectCallback;
  AUserData: Pointer): Integer; stdcall;
begin
  Result := TSCHS_RouteSSEProc(Bound(SCHttpServerDll, 'SCHS_RouteSSE'))(AHandle, APattern, AOnConnect, AOnDisconnect, AUserData);
end;

type
  TSCHS_RouteWSProc = function(AHandle: Integer; APattern: PWideChar;
  ACallback: TSCHSWSCallback; AUserData: Pointer): Integer; stdcall;

function SCHS_RouteWS(AHandle: Integer; APattern: PWideChar;
  ACallback: TSCHSWSCallback; AUserData: Pointer): Integer; stdcall;
begin
  Result := TSCHS_RouteWSProc(Bound(SCHttpServerDll, 'SCHS_RouteWS'))(AHandle, APattern, ACallback, AUserData);
end;

type
  TSCHS_StartProc = function(AHandle: Integer): Integer; stdcall;

function SCHS_Start(AHandle: Integer): Integer; stdcall;
begin
  Result := TSCHS_StartProc(Bound(SCHttpServerDll, 'SCHS_Start'))(AHandle);
end;

type
  TSCHS_StopProc = procedure(AHandle: Integer); stdcall;

procedure SCHS_Stop(AHandle: Integer); stdcall;
begin
  TSCHS_StopProc(Bound(SCHttpServerDll, 'SCHS_Stop'))(AHandle);
end;

type
  TSCHS_StopGracefulProc = function(AHandle: Integer; ATimeoutMs: Integer): Integer; stdcall;

function SCHS_StopGraceful(AHandle: Integer; ATimeoutMs: Integer): Integer; stdcall;
begin
  Result := TSCHS_StopGracefulProc(Bound(SCHttpServerDll, 'SCHS_StopGraceful'))(AHandle, ATimeoutMs);
end;

type
  TSCHS_IsRunningProc = function(AHandle: Integer): Integer; stdcall;

function SCHS_IsRunning(AHandle: Integer): Integer; stdcall;
begin
  Result := TSCHS_IsRunningProc(Bound(SCHttpServerDll, 'SCHS_IsRunning'))(AHandle);
end;

type
  TSCHS_GetLastErrorProc = function(AHandle: Integer): PWideChar; stdcall;

function SCHS_GetLastError(AHandle: Integer): PWideChar; stdcall;
begin
  Result := TSCHS_GetLastErrorProc(Bound(SCHttpServerDll, 'SCHS_GetLastError'))(AHandle);
end;

type
  TSCHS_RespondProc = procedure(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders, ABody: PWideChar); stdcall;

procedure SCHS_Respond(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders, ABody: PWideChar); stdcall;
begin
  TSCHS_RespondProc(Bound(SCHttpServerDll, 'SCHS_Respond'))(AReqId, AStatusCode, AContentType, AHeaders, ABody);
end;

type
  TSCHS_RespondBinaryProc = procedure(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders: PWideChar; AData: Pointer; ADataLen: Integer); stdcall;

procedure SCHS_RespondBinary(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders: PWideChar; AData: Pointer; ADataLen: Integer); stdcall;
begin
  TSCHS_RespondBinaryProc(Bound(SCHttpServerDll, 'SCHS_RespondBinary'))(AReqId, AStatusCode, AContentType, AHeaders, AData, ADataLen);
end;

type
  TSCHS_RespondSSEStartProc = procedure(AReqId: Integer; AHeaders: PWideChar); stdcall;

procedure SCHS_RespondSSEStart(AReqId: Integer; AHeaders: PWideChar); stdcall;
begin
  TSCHS_RespondSSEStartProc(Bound(SCHttpServerDll, 'SCHS_RespondSSEStart'))(AReqId, AHeaders);
end;

type
  TSCHS_RespondSSESendProc = procedure(AReqId: Integer; AEvent, AData, AId: PWideChar); stdcall;

procedure SCHS_RespondSSESend(AReqId: Integer; AEvent, AData, AId: PWideChar); stdcall;
begin
  TSCHS_RespondSSESendProc(Bound(SCHttpServerDll, 'SCHS_RespondSSESend'))(AReqId, AEvent, AData, AId);
end;

type
  TSCHS_RespondSSEEndProc = procedure(AReqId: Integer); stdcall;

procedure SCHS_RespondSSEEnd(AReqId: Integer); stdcall;
begin
  TSCHS_RespondSSEEndProc(Bound(SCHttpServerDll, 'SCHS_RespondSSEEnd'))(AReqId);
end;

type
  TSCHS_SSESendProc = procedure(AConnId: Integer; AEvent, AData: PWideChar); stdcall;

procedure SCHS_SSESend(AConnId: Integer; AEvent, AData: PWideChar); stdcall;
begin
  TSCHS_SSESendProc(Bound(SCHttpServerDll, 'SCHS_SSESend'))(AConnId, AEvent, AData);
end;

type
  TSCHS_SSESendExProc = procedure(AConnId: Integer; AEvent, AData, AId: PWideChar); stdcall;

procedure SCHS_SSESendEx(AConnId: Integer; AEvent, AData, AId: PWideChar); stdcall;
begin
  TSCHS_SSESendExProc(Bound(SCHttpServerDll, 'SCHS_SSESendEx'))(AConnId, AEvent, AData, AId);
end;

type
  TSCHS_SSECloseProc = procedure(AConnId: Integer); stdcall;

procedure SCHS_SSEClose(AConnId: Integer); stdcall;
begin
  TSCHS_SSECloseProc(Bound(SCHttpServerDll, 'SCHS_SSEClose'))(AConnId);
end;

type
  TSCHS_WSSendProc = procedure(AConnId: Integer; AMessage: PWideChar); stdcall;

procedure SCHS_WSSend(AConnId: Integer; AMessage: PWideChar); stdcall;
begin
  TSCHS_WSSendProc(Bound(SCHttpServerDll, 'SCHS_WSSend'))(AConnId, AMessage);
end;

type
  TSCHS_WSSendBinaryProc = procedure(AConnId: Integer; AData: Pointer; ADataLen: Integer); stdcall;

procedure SCHS_WSSendBinary(AConnId: Integer; AData: Pointer; ADataLen: Integer); stdcall;
begin
  TSCHS_WSSendBinaryProc(Bound(SCHttpServerDll, 'SCHS_WSSendBinary'))(AConnId, AData, ADataLen);
end;

type
  TSCHS_WSCloseProc = procedure(AConnId: Integer); stdcall;

procedure SCHS_WSClose(AConnId: Integer); stdcall;
begin
  TSCHS_WSCloseProc(Bound(SCHttpServerDll, 'SCHS_WSClose'))(AConnId);
end;

type
  TSCHS_WSGetRemoteAddrProc = function(AConnId: Integer): PWideChar; stdcall;

function SCHS_WSGetRemoteAddr(AConnId: Integer): PWideChar; stdcall;
begin
  Result := TSCHS_WSGetRemoteAddrProc(Bound(SCHttpServerDll, 'SCHS_WSGetRemoteAddr'))(AConnId);
end;

type
  TSCHS_WSGetRemotePortProc = function(AConnId: Integer): Integer; stdcall;

function SCHS_WSGetRemotePort(AConnId: Integer): Integer; stdcall;
begin
  Result := TSCHS_WSGetRemotePortProc(Bound(SCHttpServerDll, 'SCHS_WSGetRemotePort'))(AConnId);
end;

type
  TSCHS_GetRemoteAddrProc = function(AReqId: Integer): PWideChar; stdcall;

function SCHS_GetRemoteAddr(AReqId: Integer): PWideChar; stdcall;
begin
  Result := TSCHS_GetRemoteAddrProc(Bound(SCHttpServerDll, 'SCHS_GetRemoteAddr'))(AReqId);
end;
end.
