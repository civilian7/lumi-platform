// Windows WebSocket Protocol Component(websocket.dll, WSPC) 저수준 바인딩.
// http.sys opaque mode 위에서 WebSocket 프레이밍을 처리한다.
// Win64 전용, 구조체는 SDK websocket.h 기준 기본 정렬.
unit Net.WebSocketApi;

interface

{$REGION 'uses'}
uses
  Winapi.Windows;
{$ENDREGION}

const
  WEBSOCKET_DLL = 'websocket.dll';

const
  // WEB_SOCKET_BUFFER_TYPE — SDK 의 high-bit-set enum 값
  WEB_SOCKET_UTF8_MESSAGE_TYPE        = $80000000;
  WEB_SOCKET_UTF8_FRAGMENT_TYPE       = $80000001;
  WEB_SOCKET_BINARY_MESSAGE_TYPE      = $80000002;
  WEB_SOCKET_BINARY_FRAGMENT_TYPE     = $80000003;
  WEB_SOCKET_CLOSE_TYPE               = $80000004;
  WEB_SOCKET_PING_PONG_TYPE           = $80000005;
  WEB_SOCKET_UNSOLICITED_PONG_TYPE    = $80000006;

  // WEB_SOCKET_ACTION — 0..4
  WEB_SOCKET_NO_ACTION                         = 0;
  WEB_SOCKET_SEND_TO_NETWORK_ACTION            = 1;
  WEB_SOCKET_INDICATE_SEND_COMPLETE_ACTION     = 2;
  WEB_SOCKET_RECEIVE_FROM_NETWORK_ACTION       = 3;
  WEB_SOCKET_INDICATE_RECEIVE_COMPLETE_ACTION  = 4;

  // WEB_SOCKET_ACTION_QUEUE — 비트 플래그(1/2/3)
  WEB_SOCKET_SEND_ACTION_QUEUE        = 1;
  WEB_SOCKET_RECEIVE_ACTION_QUEUE     = 2;
  WEB_SOCKET_ALL_ACTION_QUEUE         = 3;   // SEND or RECEIVE

  // WEB_SOCKET_PROPERTY_TYPE — 0..6
  WEB_SOCKET_RECEIVE_BUFFER_SIZE_PROPERTY_TYPE                = 0;
  WEB_SOCKET_SEND_BUFFER_SIZE_PROPERTY_TYPE                   = 1;
  WEB_SOCKET_DISABLE_MASKING_PROPERTY_TYPE                    = 2;
  WEB_SOCKET_ALLOCATED_BUFFER_PROPERTY_TYPE                   = 3;
  WEB_SOCKET_DISABLE_UTF8_VERIFICATION_PROPERTY_TYPE          = 4;
  WEB_SOCKET_KEEPALIVE_INTERVAL_PROPERTY_TYPE                 = 5;
  WEB_SOCKET_SUPPORTED_VERSIONS_PROPERTY_TYPE                 = 6;

  // WEB_SOCKET_CLOSE_STATUS (일부)
  WEB_SOCKET_SUCCESS_CLOSE_STATUS              = 1000;
  WEB_SOCKET_ENDPOINT_UNAVAILABLE_CLOSE_STATUS = 1001;
  WEB_SOCKET_PROTOCOL_ERROR_CLOSE_STATUS       = 1002;
  WEB_SOCKET_INVALID_DATA_TYPE_CLOSE_STATUS    = 1003;

type
  // ^PAnsiChar — 선택된 확장 목록(in 배열) 전달용
  PPAnsiChar = ^PAnsiChar;

  WEB_SOCKET_HANDLE = Pointer;

  // WEB_SOCKET_PROPERTY
  /// <summary>WebSocket 핸들 속성 하나(속성 종류·값·값 크기).</summary>
  WEB_SOCKET_PROPERTY = record
    PropertyType: Integer;   // WEB_SOCKET_PROPERTY_TYPE
    pvValue: Pointer;
    ulValueSize: ULONG;
  end;
  PWEB_SOCKET_PROPERTY = ^WEB_SOCKET_PROPERTY;

  // WEB_SOCKET_HTTP_HEADER
  /// <summary>핸드셰이크에 쓰는 HTTP 헤더 한 개(이름·값과 각 길이).</summary>
  WEB_SOCKET_HTTP_HEADER = record
    pcName: PAnsiChar;
    ulNameLength: ULONG;
    pcValue: PAnsiChar;
    ulValueLength: ULONG;
  end;
  PWEB_SOCKET_HTTP_HEADER = ^WEB_SOCKET_HTTP_HEADER;

  // WEB_SOCKET_BUFFER 는 C union.
  //   arm 0 = Data        { PBYTE pbBuffer; ULONG ulBufferLength; }
  //   arm 1 = CloseStatus { PBYTE pbReason; ULONG ulReasonLength; USHORT usStatus; }
  // 두 arm 모두 8바이트 포인터 + ULONG 로 시작하며, arm 1 만 Word 가 추가된다.
  // Delphi variant record 가 가장 큰 arm 기준으로 정렬·크기를 잡으므로(x64=16바이트)
  // C union 을 정확히 모델링한다.
  /// <summary>메시지 버퍼. 데이터 프레임은 Data 쪽, 닫기 프레임은 CloseStatus 쪽을 쓴다.</summary>
  WEB_SOCKET_BUFFER = record
    case Integer of
      0: (pbBuffer: PByte; ulBufferLength: ULONG);                 // Data
      1: (pbReason: PByte; ulReasonLength: ULONG; usStatus: Word); // CloseStatus
  end;
  PWEB_SOCKET_BUFFER = ^WEB_SOCKET_BUFFER;

/// <summary>서버용 WebSocket 핸들을 만든다.</summary>
function WebSocketCreateServerHandle(pProperties: PWEB_SOCKET_PROPERTY; ulPropertyCount: ULONG;
  out phWebSocket: WEB_SOCKET_HANDLE): HRESULT; stdcall; external WEBSOCKET_DLL;

/// <summary>WebSocket 핸들을 해제한다.</summary>
procedure WebSocketDeleteHandle(hWebSocket: WEB_SOCKET_HANDLE); stdcall; external WEBSOCKET_DLL;

/// <summary>요청 헤더를 받아 핸드셰이크 응답 헤더를 만든다. 응답 헤더는 pResponseHeaders 로 돌려준다.</summary>
function WebSocketBeginServerHandshake(hWebSocket: WEB_SOCKET_HANDLE;
  pszSubprotocolSelected: PAnsiChar; pszExtensionSelected: PPAnsiChar; ulExtensionSelectedCount: ULONG;
  pRequestHeaders: PWEB_SOCKET_HTTP_HEADER; ulRequestHeaderCount: ULONG;
  out pResponseHeaders: PWEB_SOCKET_HTTP_HEADER; out pulResponseHeaderCount: ULONG): HRESULT; stdcall; external WEBSOCKET_DLL;

/// <summary>핸드셰이크 응답을 보낸 뒤 호출해 WebSocket 통신을 시작한다.</summary>
function WebSocketEndServerHandshake(hWebSocket: WEB_SOCKET_HANDLE): HRESULT; stdcall; external WEBSOCKET_DLL;

/// <summary>메시지 또는 프레임 하나의 전송을 요청한다. 완료는 WebSocketGetAction 으로 확인한다.</summary>
function WebSocketSend(hWebSocket: WEB_SOCKET_HANDLE; BufferType: Integer;
  pBuffer: PWEB_SOCKET_BUFFER; Context: Pointer): HRESULT; stdcall; external WEBSOCKET_DLL;

/// <summary>수신을 요청한다. 완료는 WebSocketGetAction 으로 확인한다.</summary>
function WebSocketReceive(hWebSocket: WEB_SOCKET_HANDLE; pBuffer: PWEB_SOCKET_BUFFER;
  pvContext: Pointer): HRESULT; stdcall; external WEBSOCKET_DLL;

/// <summary>작업 큐에서 다음 작업(수행할 동작과 버퍼)을 꺼낸다.</summary>
function WebSocketGetAction(hWebSocket: WEB_SOCKET_HANDLE; eActionQueue: Integer;
  pDataBuffers: PWEB_SOCKET_BUFFER; var pulDataBufferCount: ULONG; var pAction: Integer;
  var pBufferType: Integer; var pvApplicationContext: Pointer; var pvActionContext: Pointer): HRESULT; stdcall; external WEBSOCKET_DLL;

/// <summary>GetAction 으로 받은 작업이 끝났음을 알리고 전송·수신한 바이트 수를 넘긴다.</summary>
procedure WebSocketCompleteAction(hWebSocket: WEB_SOCKET_HANDLE; pvActionContext: Pointer;
  ulBytesTransferred: ULONG); stdcall; external WEBSOCKET_DLL;

/// <summary>핸들의 진행 중인 작업을 모두 중단한다.</summary>
procedure WebSocketAbortHandle(hWebSocket: WEB_SOCKET_HANDLE); stdcall; external WEBSOCKET_DLL;

implementation

end.
