/// <summary>
///   sc_http.dll import — WinHTTP 기반 HTTP/SSE/WebSocket 클라이언트.
///     raw stdcall API. OO 래퍼는 <c>[[SCHttp.Client]]</c>, REST 추상화는 <c>[[SCHttp.Rest]]</c>.
/// </summary>
unit SCHttp.Api;

interface

{ delayed 는 Windows 전용 지시어라 W1002(Symbol 'DELAYED' is specific to a platform)가
  선언마다 뜬다. 이 유닛은 <b>Windows 전용 DLL 바인딩</b> 자체이므로 경고에 뜻이 없다 —
  유닛 범위로만 끈다(전역 억제 아님). }
{$WARN SYMBOL_PLATFORM OFF}


const
  { 주의: 모든 import 를 delayed 로 둔다 — 32비트 sc_http.dll 이 배포돼 있지 않아
    로드타임 의존이면 FBNet.Client.bpl 이 32비트 IDE 에서 로드되지 않고,
    이것을 requires 하는 FBControls → FBControls.Design 까지 연쇄로 막힌다. }
  SCHttpDll = 'sc_http.dll';

{$REGION 'General HTTP'}

type
  /// <summary>
  ///   HTTP 응답 콜백 (DLL 워커 스레드에서 호출됨, 응답 완료 시 1회)
  /// </summary>
  TSCHTTPResponseCallback = procedure(AStatusCode: Integer; ABody: PWideChar; ABodyLen: Integer; AHeaders: PWideChar; AError: PWideChar; AUserData: Pointer); stdcall;

/// <summary>
///   비동기 HTTP 요청 (GET/POST/PUT/PATCH/DELETE)
/// </summary>
function SCHTTP_Request(AMethod: PWideChar; AUrl: PWideChar; AHeaders: PWideChar; ABody: PWideChar; ACallback: TSCHTTPResponseCallback; AUserData: Pointer): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   타임아웃 설정 (0=연결, 1=전송, 2=수신, 밀리초)
/// </summary>
procedure SCHTTP_SetTimeout(AType: Integer; AMilliseconds: Integer); stdcall; external SCHttpDll delayed;

/// <summary>
///   진행 중인 요청을 취소합니다.
/// </summary>
procedure SCHTTP_Cancel(ARequestId: Integer); stdcall; external SCHttpDll delayed;

/// <summary>
///   옵션 플래그 설정 (OR 결합 가능, 이후 모든 요청에 적용)
/// </summary>
procedure SCHTTP_SetOptions(AFlags: Integer); stdcall; external SCHttpDll delayed;

/// <summary>
///   User-Agent 설정 (nil이면 기본값 복원)
/// </summary>
procedure SCHTTP_SetUserAgent(AUserAgent: PWideChar); stdcall; external SCHttpDll delayed;

const
  SCHTTP_OPT_IGNORE_SSL  = 1;  /// SSL 인증서 검증 무시
  SCHTTP_OPT_NO_REDIRECT = 2;  /// 리다이렉트 비활성화

{$ENDREGION}

{$REGION 'File Download'}
type
  /// <summary>
  ///   다운로드 진행률 콜백
  /// </summary>
  TSCHTTPProgressCallback = procedure(
    ABytesReceived: Int64;
    ATotalBytes: Int64;
    AUserData: Pointer
  ); stdcall;

  /// <summary>
  ///   다운로드 완료 콜백
  /// </summary>
  TSCHTTPDownloadCallback = procedure(
    AStatusCode: Integer;
    AFilePath: PWideChar;
    AError: PWideChar;
    AUserData: Pointer
  ); stdcall;

/// <summary>
///   파일 다운로드 (진행률 콜백 지원)
/// </summary>
function SCHTTP_Download(
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ADestPath: PWideChar;
  ACallback: TSCHTTPDownloadCallback;
  AProgressCb: TSCHTTPProgressCallback;
  AUserData: Pointer
): Integer; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Synchronous Request'}
/// <summary>
///   동기 HTTP 요청. 응답까지 블로킹합니다.
/// </summary>
/// <returns>
///   HTTP 상태 코드 (>0) 또는 0 (에러)
/// </returns>
/// <remarks>
///   AOutBody/AOutHeaders는 SCHTTP_Free로 해제해야 합니다.
/// </remarks>
function SCHTTP_RequestSync(
  AMethod: PWideChar;
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ABody: PWideChar;
  AOutBody: PPWideChar;
  AOutBodyLen: PInteger;
  AOutHeaders: PPWideChar
): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   SCHTTP_RequestSync로 할당된 메모리를 해제합니다.
/// </summary>
procedure SCHTTP_Free(APtr: Pointer); stdcall; external SCHttpDll delayed;

/// <summary>
///   동기 binary 요청 — body 와 응답 모두 raw bytes (UTF-16 변환 없음).
///     큰 다운로드 / 미디어 / TStream 매핑 핫패스.
///     AOutBody/AOutHeaders 는 <c>SCHTTP_Free</c> 로 해제 필요.
/// </summary>
function SCHTTP_RequestSyncBinary(
  AMethod: PWideChar;
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ABody: Pointer;
  ABodyLen: Integer;
  AOutBody: PPointer;
  AOutBodyLen: PInteger;
  AOutHeaders: PPWideChar
): Integer; stdcall; external SCHttpDll delayed;

type
  /// <summary>
  ///   응답 body chunk 콜백. AData=nil/ALen=0 은 끝 마커.
  ///     반환 0=계속, 비0=중단.
  /// </summary>
  TSCHTTPBodyChunkCallback = function(AData: Pointer; ALen: Integer;
    AUserData: Pointer): Integer; stdcall;

/// <summary>
///   동기 스트리밍 요청 — 응답 body 가 chunk 단위로 콜백에 직접 전달.
///     wrapper 가 TStream 에 직접 write 가능 → byte buffer 할당/copy 0.
///     Content-Encoding 디컴프레션 미적용 — 호출자가 Accept-Encoding: identity 명시 권장.
/// </summary>
function SCHTTP_RequestSyncStream(
  AMethod: PWideChar;
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ABody: Pointer;
  ABodyLen: Integer;
  AChunkCb: TSCHTTPBodyChunkCallback;
  AUserData: Pointer;
  AOutHeaders: PPWideChar
): Integer; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Binary Response'}
type
  /// <summary>
  ///   바이너리 응답 콜백
  /// </summary>
  TSCHTTPBinaryCallback = procedure(
    AStatusCode: Integer;
    AData: Pointer;
    ADataLen: Integer;
    AHeaders: PWideChar;
    AError: PWideChar;
    AUserData: Pointer
  ); stdcall;

/// <summary>
///   비동기 HTTP 요청 + 바이너리 응답 (UTF-16 변환 없음)
/// </summary>
function SCHTTP_RequestBinary(
  AMethod: PWideChar;
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ABody: PWideChar;
  ACallback: TSCHTTPBinaryCallback;
  AUserData: Pointer
): Integer; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Multipart Upload'}
/// <summary>
///   multipart/form-data 파일 업로드
/// </summary>
/// <param name="AFields">
///   텍스트 필드 ('name=value'#13#10 형식, nil 가능)
/// </param>
/// <param name="AFilePart">
///   파일 필드명 (예: 'file')
/// </param>
/// <param name="AFilePath">
///   업로드할 파일 경로
/// </param>
function SCHTTP_Upload(
  AUrl: PWideChar;
  AHeaders: PWideChar;
  AFields: PWideChar;
  AFilePart: PWideChar;
  AFilePath: PWideChar;
  ACallback: TSCHTTPResponseCallback;
  AProgressCb: TSCHTTPProgressCallback;
  AUserData: Pointer
): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   라이브러리 초기화 (선택사항, 시작 시 1회)
/// </summary>
procedure SCHTTP_Init; stdcall; external SCHttpDll delayed;

/// <summary>
///   라이브러리 정리 (종료 시 1회, 모든 요청 취소)
/// </summary>
/// <remarks>
///   살아 있는 WebSocket 은 <b>실제로 끊는다</b> — 취소 표시만 하는 것이 아니다
///   (<c>WinHttpWebSocketReceive</c> 에는 수신 타임아웃이 걸리지 않아, 끊어 주지 않으면
///   조용한 연결의 워커는 영원히 잠들어 있다).
///   주의: 그때 올라오는 닫기 코드는 <b>1001</b>(going away)이지 <b>1006</b> 이 아니다 —
///   DLL 이 닫기 전에 1001 프레임을 보내 상대도 알게 한다. 「우리가 내려갔다」(1001)와
///   「네트워크·상대가 죽었다」(1006)는 다른 사건이라, 위층이 재연결·오류 표시를 가를 수 있다.
///   진행 중인 평범한 HTTP 요청은 <b>기다리지 않는다</b>(join 하지 않음). 그 워커는 WinHTTP 의
///   send/receive 타임아웃 안에 스스로 끝나고, detach 되어 있어 프로세스 종료를 막지 않는다.
/// </remarks>
procedure SCHTTP_Cleanup; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'SSE Streaming'}
type
  /// <summary>
  ///   SSE 스트리밍 콜백 (줄 단위, DLL 워커 스레드에서 호출됨)
  /// </summary>
  TSCHTTPStreamCallback = procedure(
    AChunk: PWideChar;
    ADone: Integer;
    AError: PWideChar;
    AUserData: Pointer
  ); stdcall;

/// <summary>
///   SSE 스트리밍 요청 (GET/POST 지원)
/// </summary>
function SCHTTP_RequestStream(
  AMethod: PWideChar;
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ABody: PWideChar;
  ACallback: TSCHTTPStreamCallback;
  AUserData: Pointer
): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   SSE 스트리밍 POST 요청 (하위 호환)
/// </summary>
function SCHTTP_PostStream(
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ABody: PWideChar;
  ACallback: TSCHTTPStreamCallback;
  AUserData: Pointer
): Integer; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'WebSocket'}
type
  /// <summary>
  ///   WebSocket 메시지 콜백 (DLL 워커 스레드에서 호출됨)
  /// </summary>
  /// <param name="AMsgType">
  ///   0=text, 1=binary, 2=close
  /// </param>
  /// <remarks>
  ///   주의: 구형 계약이다 — <c>AMsgType=1</c>(binary) 도 UTF-8 로 디코드된 UTF-16 으로 오므로
  ///   0x80~0xFF 바이트가 U+FFFD 로 무너진다. 새 코드는 <c>TSCHTTPWSCallbackEx</c> 를 쓴다.
  /// </remarks>
  TSCHTTPWSCallback = procedure(
    AData: PWideChar;
    ADataLen: Integer;
    AMsgType: Integer;
    AError: PWideChar;
    AUserData: Pointer
  ); stdcall;

const
  SCHTTP_WSEVT_OPEN   = 0;  /// 핸드셰이크 완료 — AText 는 협상된 서브프로토콜
  SCHTTP_WSEVT_TEXT   = 1;  /// 텍스트 프레임 — AData 는 PWideChar, ADataLen 은 문자 수
  SCHTTP_WSEVT_BINARY = 2;  /// 이진 프레임 — AData 는 raw bytes, ADataLen 은 바이트 수
  SCHTTP_WSEVT_CLOSE  = 3;  /// 종료 — ACode 는 RFC 6455 코드, AText 는 사유
  SCHTTP_WSEVT_ERROR  = 4;  /// 오류 — ACode 는 실패한 핸드셰이크의 HTTP 상태(모르면 0)

type
  /// <summary>
  ///   WebSocket 이벤트 콜백 (DLL 워커 스레드에서 호출됨).
  ///   연결 하나당 <c>SCHTTP_WSEVT_CLOSE</c> 가 정확히 한 번, 맨 마지막에 온다.
  /// </summary>
  /// <param name="AEvt">SCHTTP_WSEVT_* 중 하나</param>
  /// <param name="AData">TEXT=PWideChar, BINARY=raw bytes, 그 외 nil</param>
  /// <param name="ADataLen">TEXT=문자 수, BINARY=바이트 수, 그 외 0</param>
  /// <param name="ACode">
  ///   CLOSE=닫기 코드(1005=상태 없음, 1006=비정상), ERROR=HTTP 상태.
  ///   주의: <c>SCHTTP_Cleanup</c> 이 끊은 것은 <b>1001</b>(going away)이다 — 1006 이 아니다.
  /// </param>
  /// <param name="AText">OPEN=서브프로토콜, CLOSE=사유, ERROR=메시지</param>
  /// <param name="AUserData">호출자 컨텍스트</param>
  TSCHTTPWSCallbackEx = procedure(
    AEvt: Integer;
    AData: Pointer;
    ADataLen: Integer;
    ACode: Integer;
    AText: PWideChar;
    AUserData: Pointer
  ); stdcall;

/// <summary>
///   WebSocket 서버에 연결 (ws/wss)
/// </summary>
function SCHTTP_WSConnect(
  AUrl: PWideChar;
  AHeaders: PWideChar;
  ACallback: TSCHTTPWSCallback;
  AUserData: Pointer
): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   WebSocket 서버에 연결 (확장판 — 이진 원본·닫기 코드·open 통지·서브프로토콜).
/// </summary>
/// <param name="AProtocols">쉼표로 이은 서브프로토콜 목록 또는 nil</param>
function SCHTTP_WSConnectEx(
  AUrl: PWideChar;
  AHeaders: PWideChar;
  AProtocols: PWideChar;
  ACallback: TSCHTTPWSCallbackEx;
  AUserData: Pointer
): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   WebSocket 텍스트 메시지 전송 (1=성공, 0=실패)
/// </summary>
function SCHTTP_WSSend(
  AConnectionId: Integer;
  AMessage: PWideChar
): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   WebSocket 바이너리 메시지 전송 (1=성공, 0=실패)
/// </summary>
function SCHTTP_WSSendBinary(
  AConnectionId: Integer;
  AData: Pointer;
  ADataLen: Integer
): Integer; stdcall; external SCHttpDll delayed;

/// <summary>
///   WebSocket 연결 종료 (코드 1000, 사유 없음). <c>SCHTTP_WSCloseEx(id, 0, nil)</c> 과 같다.
/// </summary>
procedure SCHTTP_WSClose(AConnectionId: Integer); stdcall; external SCHttpDll delayed;

/// <summary>
///   닫기 코드·사유를 실어 WebSocket 연결을 종료합니다.
/// </summary>
/// <param name="ACode">
///   0이면 1000. 허용: 1000, 1001~1003, 1007~1011, 3000~4999.
///   주의: 1005 는 특별하다 — <b>상태 없는</b> 닫기 프레임을 보낸다(브라우저에서 <c>close()</c> 를
///   인자 없이 부른 것과 같은 전선 모양). 이때 사유는 실리지 않는다.
///   그 밖(1004/1006/1012~2999)은 1000 으로 내린다.
/// </param>
/// <param name="AReason">사유. UTF-8 123바이트를 넘으면 글자 경계에서 잘린다.</param>
procedure SCHTTP_WSCloseEx(AConnectionId: Integer; ACode: Integer; AReason: PWideChar); stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'URL Encoding'}
/// <summary>
///   URL 인코딩. SCHTTP_Free로 해제 필요.
/// </summary>
function SCHTTP_UrlEncode(AValue: PWideChar): PWideChar; stdcall; external SCHttpDll delayed;

/// <summary>
///   URL 디코딩. SCHTTP_Free로 해제 필요.
/// </summary>
function SCHTTP_UrlDecode(AValue: PWideChar): PWideChar; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'FormData (application/x-www-form-urlencoded)'}
type
  HSCFormData = Pointer;

/// <summary>빈 폼 데이터(application/x-www-form-urlencoded)를 만든다. SCHTTP_FormFree 로 해제한다.</summary>
function SCHTTP_FormCreate: HSCFormData; stdcall; external SCHttpDll delayed;
/// <summary>폼 데이터에 필드를 추가한다.</summary>
procedure SCHTTP_FormAddField(AForm: HSCFormData; AName, AValue: PWideChar); stdcall; external SCHttpDll delayed;
/// <summary>폼 데이터를 urlencoded 문자열로 만든다.</summary>
function SCHTTP_FormEncode(AForm: HSCFormData): PWideChar; stdcall; external SCHttpDll delayed;
/// <summary>폼 데이터를 POST 로 비동기 전송한다. 응답은 ACallback 으로 받는다.</summary>
function SCHTTP_FormPost(AForm: HSCFormData; AUrl, AHeaders: PWideChar;
  ACallback: TSCHTTPResponseCallback; AUserData: Pointer): Integer; stdcall; external SCHttpDll delayed;
/// <summary>폼 데이터를 POST 로 보내고 응답까지 블로킹한다.</summary>
function SCHTTP_FormPostSync(AForm: HSCFormData; AUrl, AHeaders: PWideChar;
  AOutBody: PPWideChar; AOutBodyLen: PInteger; AOutHeaders: PPWideChar): Integer; stdcall; external SCHttpDll delayed;
/// <summary>SCHTTP_FormCreate 로 만든 폼 데이터를 해제한다.</summary>
procedure SCHTTP_FormFree(AForm: HSCFormData); stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Multipart Builder'}
type
  HSCMultipart = Pointer;

/// <summary>빈 multipart/form-data 빌더를 만든다. SCHTTP_MultipartFree 로 해제한다.</summary>
function SCHTTP_MultipartCreate: HSCMultipart; stdcall; external SCHttpDll delayed;
/// <summary>multipart 빌더에 텍스트 필드를 추가한다.</summary>
procedure SCHTTP_MultipartAddField(AMP: HSCMultipart; AName, AValue: PWideChar); stdcall; external SCHttpDll delayed;
/// <summary>multipart 빌더에 파일 경로의 파일을 추가한다.</summary>
procedure SCHTTP_MultipartAddFile(AMP: HSCMultipart; AName, AFilePath, AContentType: PWideChar); stdcall; external SCHttpDll delayed;
/// <summary>multipart 빌더에 메모리 버퍼를 파일 파트로 추가한다.</summary>
procedure SCHTTP_MultipartAddBuffer(AMP: HSCMultipart; AName, AFileName: PWideChar;
  AData: Pointer; ADataLen: Integer; AContentType: PWideChar); stdcall; external SCHttpDll delayed;
/// <summary>multipart 를 POST 로 비동기 전송한다. 응답은 ACallback, 진행률은 AProgressCb 로 받는다.</summary>
function SCHTTP_MultipartSend(AMP: HSCMultipart; AUrl, AHeaders: PWideChar;
  ACallback: TSCHTTPResponseCallback; AProgressCb: TSCHTTPProgressCallback;
  AUserData: Pointer): Integer; stdcall; external SCHttpDll delayed;
/// <summary>multipart 를 POST 로 보내고 응답까지 블로킹한다.</summary>
function SCHTTP_MultipartSendSync(AMP: HSCMultipart; AUrl, AHeaders: PWideChar;
  AOutBody: PPWideChar; AOutBodyLen: PInteger; AOutHeaders: PPWideChar): Integer; stdcall; external SCHttpDll delayed;
/// <summary>multipart 빌더를 해제한다.</summary>
procedure SCHTTP_MultipartFree(AMP: HSCMultipart); stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Cookie Management'}
/// <summary>쿠키 자동 저장·전송을 켜거나 끈다.</summary>
procedure SCHTTP_EnableCookies(AEnable: Integer); stdcall; external SCHttpDll delayed;
/// <summary>도메인에 쿠키 한 개를 넣는다.</summary>
procedure SCHTTP_SetCookie(ADomain, ACookie: PWideChar); stdcall; external SCHttpDll delayed;
/// <summary>도메인에 해당하는 쿠키 문자열을 돌려준다.</summary>
function SCHTTP_GetCookies(ADomain: PWideChar): PWideChar; stdcall; external SCHttpDll delayed;
/// <summary>저장된 쿠키를 모두 지운다.</summary>
procedure SCHTTP_ClearCookies; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Proxy'}
/// <summary>수동 프록시 주소를 지정한다.</summary>
procedure SCHTTP_SetProxy(AProxyUrl: PWideChar); stdcall; external SCHttpDll delayed;
/// <summary>프록시 인증의 사용자와 암호를 지정한다.</summary>
procedure SCHTTP_SetProxyAuth(AUser, APass: PWideChar); stdcall; external SCHttpDll delayed;
/// <summary>수동 프록시를 거치지 않을 주소(<c>;</c> 구분). 빈 값 = 없음.</summary>
procedure SCHTTP_SetProxyBypass(ABypass: PWideChar); stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Binary Body'}
/// <summary>비동기 binary 요청. 본문과 응답 모두 raw bytes 이며 UTF-16 변환을 하지 않는다.</summary>
function SCHTTP_RequestBinaryBody(AMethod, AUrl, AHeaders: PWideChar;
  ABody: Pointer; ABodyLen: Integer;
  ACallback: TSCHTTPResponseCallback; AUserData: Pointer): Integer; stdcall; external SCHttpDll delayed;
/// <summary>동기 binary 요청. 본문과 응답 모두 raw bytes 이며 응답까지 블로킹한다.</summary>
function SCHTTP_RequestBinaryBodySync(AMethod, AUrl, AHeaders: PWideChar;
  ABody: Pointer; ABodyLen: Integer;
  AOutBody: PPWideChar; AOutBodyLen: PInteger; AOutHeaders: PPWideChar): Integer; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Sync Download'}
/// <summary>URL 을 동기로 받아 ADestPath 파일로 저장한다.</summary>
function SCHTTP_DownloadSync(AUrl, AHeaders, ADestPath: PWideChar): Integer; stdcall; external SCHttpDll delayed;
{$ENDREGION}

{$REGION 'Response Header Helper'}
/// <summary>응답 헤더 문자열에서 AName 헤더의 값을 돌려준다.</summary>
function SCHTTP_GetHeader(AHeaders, AName: PWideChar): PWideChar; stdcall; external SCHttpDll delayed;
{$ENDREGION}

implementation

uses
  SCDllLoader;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(SCDllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
