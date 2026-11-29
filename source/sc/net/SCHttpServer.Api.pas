/// <summary>
///   sc_httpserver.dll import — civetweb 기반 HTTP/SSE/WebSocket 서버
/// </summary>
{ 로드 지연(delayed): 디자인타임 패키지가 이 유닛을 참조할 때, DLL 이 없으면 로드타임
  링크는 BPL 자체를 못 올리게 만든다(빌드로는 드러나지 않는 실패). delayed 로 두면
  BPL 은 정상 로드되고 첫 호출 시점에 사람이 읽을 수 있는 예외가 난다. }
unit SCHttpServer.Api;

{ delayed 는 Windows 전용 지시어라 W1002(SYMBOL_PLATFORM)가 <b>선언마다</b> 뜬다(여기서는 60여 건).
  이 유닛은 <b>Windows 전용 DLL 바인딩</b> 자체이므로 경고에 뜻이 없다 —
  유닛 범위로만 끈다(전역 억제 아님). 같은 그룹의 SCHttp.Api 와 같은 처리. }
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
  external SCHttpServerDll delayed;

/// <summary>
///   서버 인스턴스 생성
/// </summary>
/// <returns>
///   서버 핸들 (>0) 또는 0 (실패)
/// </returns>
function SCHS_Create: Integer; stdcall; external SCHttpServerDll delayed;

/// <summary>
///   서버 인스턴스 파괴
/// </summary>
procedure SCHS_Destroy(AHandle: Integer); stdcall; external SCHttpServerDll delayed;

{ ---------- Configuration ---------- }

/// <summary>
///   리스닝 포트 설정 (기본: 8080)
/// </summary>
procedure SCHS_SetPort(AHandle: Integer; APort: Integer); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   바인드 주소 설정 (기본: '127.0.0.1', 전체 허용: '0.0.0.0')
/// </summary>
procedure SCHS_SetBindAddress(AHandle: Integer; AAddress: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   TLS 인증서 설정 (OpenSSL 필요)
/// </summary>
procedure SCHS_SetTLS(AHandle: Integer; ACertPath, AKeyPath: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   정적 파일 디렉토리 설정
/// </summary>
procedure SCHS_SetStaticDir(AHandle: Integer; AUrlPrefix, ALocalPath: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   요청 타임아웃 설정 (밀리초, 기본: 30000)
/// </summary>
procedure SCHS_SetTimeout(AHandle: Integer; AMilliseconds: Integer); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   워커 스레드 수 설정 (기본: 10)
/// </summary>
procedure SCHS_SetThreads(AHandle: Integer; ACount: Integer); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   CORS 허용 오리진 설정 ('*' 또는 특정 도메인)
/// </summary>
procedure SCHS_SetCORS(AHandle: Integer; AAllowOrigin: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   자동 압축 설정 (Brotli/gzip, AMinSize: 최소 바이트, 0=비활성)
/// </summary>
procedure SCHS_SetCompression(AHandle: Integer; AMinSize: Integer); stdcall; external SCHttpServerDll delayed;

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
  ACallback: TSCHSRequestCallback; AUserData: Pointer): Integer; stdcall; external SCHttpServerDll delayed;

/// <summary>
///   SSE 라우트 등록
/// </summary>
function SCHS_RouteSSE(AHandle: Integer; APattern: PWideChar;
  AOnConnect: TSCHSSSEConnectCallback; AOnDisconnect: TSCHSSSEDisconnectCallback;
  AUserData: Pointer): Integer; stdcall; external SCHttpServerDll delayed;

/// <summary>
///   WebSocket 라우트 등록
/// </summary>
function SCHS_RouteWS(AHandle: Integer; APattern: PWideChar;
  ACallback: TSCHSWSCallback; AUserData: Pointer): Integer; stdcall; external SCHttpServerDll delayed;

{ ---------- Server Control ---------- }

/// <summary>
///   서버 시작 (1=성공, 0=실패)
/// </summary>
function SCHS_Start(AHandle: Integer): Integer; stdcall; external SCHttpServerDll delayed;

/// <summary>
///   서버 중지
/// </summary>
procedure SCHS_Stop(AHandle: Integer); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   Graceful 중지: 진행중 요청 완료 대기 (1=완료, 0=타임아웃)
/// </summary>
function SCHS_StopGraceful(AHandle: Integer; ATimeoutMs: Integer): Integer; stdcall; external SCHttpServerDll delayed;

/// <summary>
///   서버 실행 중 여부 (1=실행중, 0=중지)
/// </summary>
function SCHS_IsRunning(AHandle: Integer): Integer; stdcall; external SCHttpServerDll delayed;

/// <summary>
///   마지막 에러 메시지 (nil이면 에러 없음)
/// </summary>
function SCHS_GetLastError(AHandle: Integer): PWideChar; stdcall; external SCHttpServerDll delayed;

{ ---------- HTTP Response ---------- }

/// <summary>
///   HTTP 응답 전송
/// </summary>
procedure SCHS_Respond(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders, ABody: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   바이너리 HTTP 응답 전송
/// </summary>
procedure SCHS_RespondBinary(AReqId: Integer; AStatusCode: Integer;
  AContentType, AHeaders: PWideChar; AData: Pointer; ADataLen: Integer); stdcall; external SCHttpServerDll delayed;

{ ---------- Streamable HTTP (SSE as response body) ---------- }

/// <summary>
///   SSE 스트리밍 응답 시작 (연결 유지)
/// </summary>
procedure SCHS_RespondSSEStart(AReqId: Integer; AHeaders: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   SSE 이벤트 전송 (스트리밍 응답)
/// </summary>
procedure SCHS_RespondSSESend(AReqId: Integer; AEvent, AData, AId: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   SSE 스트리밍 응답 종료
/// </summary>
procedure SCHS_RespondSSEEnd(AReqId: Integer); stdcall; external SCHttpServerDll delayed;

{ ---------- SSE ---------- }

/// <summary>
///   SSE 이벤트 전송
/// </summary>
procedure SCHS_SSESend(AConnId: Integer; AEvent, AData: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   SSE 이벤트 전송 (ID 포함, Last-Event-ID 지원)
/// </summary>
procedure SCHS_SSESendEx(AConnId: Integer; AEvent, AData, AId: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   SSE 연결 종료
/// </summary>
procedure SCHS_SSEClose(AConnId: Integer); stdcall; external SCHttpServerDll delayed;

{ ---------- WebSocket ---------- }

/// <summary>
///   WebSocket 텍스트 메시지 전송
/// </summary>
procedure SCHS_WSSend(AConnId: Integer; AMessage: PWideChar); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   WebSocket 바이너리 메시지 전송
/// </summary>
procedure SCHS_WSSendBinary(AConnId: Integer; AData: Pointer; ADataLen: Integer); stdcall; external SCHttpServerDll delayed;

/// <summary>
///   WebSocket 연결 종료
/// </summary>
procedure SCHS_WSClose(AConnId: Integer); stdcall; external SCHttpServerDll delayed;

/// <summary>WebSocket 연결의 상대 주소(<c>192.168.0.7</c>).</summary>
/// <remarks>
///   주의: 연결이 <b>살아 있는 동안만</b> 유효한 포인터다 — 쓰려면 곧바로 <c>string</c> 으로
///   복사한다. 연결이 없으면 <c>nil</c>.
/// </remarks>
function SCHS_WSGetRemoteAddr(AConnId: Integer): PWideChar; stdcall; external SCHttpServerDll delayed;

/// <summary>WebSocket 연결의 상대 포트. 연결이 없으면 <c>0</c>.</summary>
function SCHS_WSGetRemotePort(AConnId: Integer): Integer; stdcall; external SCHttpServerDll delayed;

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
function SCHS_GetRemoteAddr(AReqId: Integer): PWideChar; stdcall; external SCHttpServerDll delayed;

implementation

uses
  SCDllLoader;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(SCDllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
