{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Copyright (c) 2017 WiNDDRiVER(soulawing@gmail.com)                     }
{                                                                              }
{       Homepage: https://github.com/winddriver/Delphi-Cross-Socket            }
{                                                                              }
{******************************************************************************}
unit Net.WebSocketParser;

{
  The WebSocket Protocol
  https://tools.ietf.org/html/rfc6455

  0                   1                   2                   3
  0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
  +-+-+-+-+-------+-+-------------+-------------------------------+
  |F|R|R|R| opcode|M| Payload len |    Extended payload length    |
  |I|S|S|S|  (4)  |A|     (7)     |             (16/64)           |
  |N|V|V|V|       |S|             |   (if payload len==126/127)   |
  | |1|2|3|       |K|             |                               |
  +-+-+-+-+-------+-+-------------+ - - - - - - - - - - - - - - - +
  |     Extended payload length continued, if payload len == 127  |
  + - - - - - - - - - - - - - - - +-------------------------------+
  |                               |Masking-key, if MASK set to 1  |
  +-------------------------------+-------------------------------+
  | Masking-key (continued)       |          Payload Data         |
  +-------------------------------- - - - - - - - - - - - - - - - +
  :                     Payload Data continued ...                :
  + - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - +
  |                     Payload Data continued ...                |
  +---------------------------------------------------------------+
  opcode:
       *  %x0 denotes a continuation frame
       *  %x1 denotes a text frame
       *  %x2 denotes a binary frame
       *  %x3-7 are reserved for further non-control frames
       *  %x8 denotes a connection close
       *  %x9 denotes a ping
       *  %xA denotes a pong
       *  %xB-F are reserved for further control frames
  Payload length:  7 bits, 7+16 bits, or 7+64 bits
  Masking-key:  0 or 4 bytes
}

interface

uses
  System.SysUtils,
  System.Classes,
  System.ZLib,
  System.Generics.Collections,

  Net.Socket.Base,
  Net.SendQueue,

  System.NetEncoding,
  System.Hash.Crypto,
  System.Hash.IO,
  System.SyncObjsExt,
  System.Utils;

const
  WS_OP_CONTINUATION = $00;
  WS_OP_TEXT         = $01;
  WS_OP_BINARY       = $02;
  WS_OP_CLOSE        = $08;
  WS_OP_PING         = $09;
  WS_OP_PONG         = $0A;

  WS_MAGIC_STR       = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';

  // CLOSE 는 제어 프레임(페이로드 ≤125B). 코드 2바이트를 뺀 사유 최대 길이
  WS_MAX_CLOSE_REASON = 123;

  // RFC 6455 §7.4.1 닫기 상태 코드
  WS_CLOSE_NORMAL          = 1000; // 정상 종료
  WS_CLOSE_GOING_AWAY      = 1001; // 엔드포인트가 사라짐(서버 종료/페이지 이탈)
  WS_CLOSE_PROTOCOL_ERROR  = 1002; // 프로토콜 오류
  WS_CLOSE_UNSUPPORTED     = 1003; // 처리할 수 없는 데이터 타입
  WS_CLOSE_NO_STATUS       = 1005; // 예약: 상태 코드 없음(전송 금지)
  WS_CLOSE_ABNORMAL        = 1006; // 예약: 비정상 종료(전송 금지)
  WS_CLOSE_INVALID_PAYLOAD = 1007; // 메시지가 타입과 불일치(예: 잘못된 UTF-8)
  WS_CLOSE_POLICY          = 1008; // 정책 위반
  WS_CLOSE_TOO_BIG         = 1009; // 메시지가 너무 큼
  WS_CLOSE_EXTENSION       = 1010; // 필요한 확장을 협상하지 못함
  WS_CLOSE_INTERNAL_ERROR  = 1011; // 내부 오류

  // RFC 6455: 제어 프레임(PING/PONG/CLOSE)의 페이로드는 125 바이트를 초과할 수 없다
  WS_MAX_CONTROL_FRAME_SIZE = 125;

  // 단일 프레임 및 재조립된 메시지 전체의 최대 허용 크기 (OOM/DoS 방지).
  // 주의: 연결마다 이만큼까지 잡을 수 있다 — 압축 메시지는 압축본과 해제본을 함께 들고 있으므로
  //   더 큰 메시지가 필요하면 MaxMessageSize 로 연결 종류별로 올린다.
  WS_MAX_MESSAGE_SIZE = 16 * 1024 * 1024;

  // 본문 버퍼를 헤더가 선언한 길이만큼 미리 잡지 않고, 이만큼만 먼저 잡은 뒤 바이트가 들어오는 대로 키운다.
  // 14바이트 헤더 하나로 선언 길이(최대 MaxMessageSize)만큼의 메모리를 잡히지 않기 위해서다.
  WS_INITIAL_BODY_RESERVE = 64 * 1024;

  // 닫기를 시작한 뒤(우리 CLOSE 를 큐에 넣은 때부터) 연결을 끊기까지의 상한(ms).
  // 주의: 송신 큐가 막혀 CLOSE 가 나가지 못해도, 상대가 답하지 않아도 이 시간이 지나면 TCP 를 끊는다 —
  //   줄이면 느린 상대의 정상 닫힘이 1006 이 되고, 늘리면 응답 없는 상대가 연결을 그만큼 오래 붙잡는다.
  WS_CLOSE_WAIT_MS = 3000;

  // 아직 보내지 않은 PONG 을 연결마다 이만큼까지 따로 둔다. 넘치면 마지막 자리를 가장 최근 PING 의 본문으로 바꾼다.
  // 주의: 1 로 줄이면 몰아 온 PING 몇 개에도 첫 것과 마지막 것에만 답해 Autobahn 2.10·2.11 이 FAILED 다.
  //   제한을 없애면 읽지 않으면서 PING 만 보내는 상대가 송신 큐를 끝없이 키운다(본문 125 바이트 × 이 값이 상한).
  WS_MAX_PENDING_PONGS = 32;

  // 서버가 분할 메시지 하나를 다 받기까지 기다리는 기본 상한(ms). 첫 조각부터 FIN 조각까지를 잰다.
  WS_SERVER_FRAGMENT_TIMEOUT_MS = 60000;

type
  /// <summary>WebSocket 메시지 종류(텍스트·바이너리·미지원).</summary>
  TWsMessageType = (wtUnknown, wtText, wtBinary);
  /// <summary>수신 프레임 파싱 단계(헤더·본문·완료).</summary>
  TWsFrameParseState = (wsHeader, wsBody, wsDone);

  // 송신 직렬화 큐는 Net.SendQueue 의 공용 타입으로 통합됨(전 프로토콜 공용).
  // 하위 호환 별칭 — WS 코드는 TWsSendQueue/TWsSendJob 를 그대로 사용한다.
  TWsSendJob = Net.SendQueue.TSendJob;
  TWsSendQueue = Net.SendQueue.TSendQueue;

  // RFC 7692 permessage-deflate 용 연결별 raw deflate/inflate 컨텍스트(컨텍스트 테이크오버).
  // 송신은 deflate, 수신은 inflate 스트림을 영속적으로 유지한다
  /// <summary>permessage-deflate 연결별 압축·해제 컨텍스트.</summary>
  TWsPerMessageDeflate = class
  private
    FDeflate: TZStreamRec;
    FInflate: TZStreamRec;
    FDeflateInit: Boolean;
    FInflateInit: Boolean;
    FResetDeflate: Boolean;
  public
    /// <summary>압축·해제 컨텍스트를 만든다.</summary>
    /// <param name="ADeflateWindowBits">송신 압축 윈도 비트(9~15). 상대가 제한한 값 이하로 준다.</param>
    /// <param name="ANoContextTakeover">True 면 메시지마다 송신 압축 사전을 비운다(협상된 *_no_context_takeover).</param>
    constructor Create(const ADeflateWindowBits: Integer = 13; const ANoContextTakeover: Boolean = False);
    destructor Destroy; override;

    /// <summary>메시지를 raw deflate(Z_SYNC_FLUSH)로 압축하고 말미의 00 00 FF FF 4바이트를 제거한다</summary>
    function Compress(const AData: TBytes): TBytes;

    /// <summary>압축 메시지에 00 00 FF FF 를 덧붙여 inflate 한다. AMaxSize 초과 시 예외(압축 폭탄 방지)</summary>
    function Decompress(const AData: TBytes; const AMaxSize: NativeInt): TBytes;
  end;

  /// <summary>permessage-deflate 제안·응답 한 개의 매개변수(RFC 7692 §7.1).</summary>
  TWsDeflateParams = record
    ServerNoContextTakeover: Boolean;
    ClientNoContextTakeover: Boolean;
    /// <summary>0 이면 지정 없음.</summary>
    ServerMaxWindowBits: Integer;
    /// <summary>0 이면 지정 없음, -1 이면 값 없이 지정(제안에서만 허용).</summary>
    ClientMaxWindowBits: Integer;
  end;

  /// <summary>닫기 대기 상한 타이머의 손잡이. 연결이 먼저 끊기면 Cancel 로 연결 참조를 놓는다.</summary>
  IWsCloseWait = interface
  ['{4F0B6C2E-8E1D-4B7A-9C55-2A6D3E9B1F70}']
    /// <summary>타이머가 붙잡은 연결 참조를 놓는다. 타이머는 그대로 돌지만 아무것도 하지 않는다.</summary>
    procedure Cancel;
  end;

  /// <summary>닫기를 시작한 연결을 상한 시간 뒤 끊는 일회성 타이머.</summary>
  /// <remarks>
  ///   주의: 타이머는 이 객체만 붙잡고, 연결은 이 객체가 붙잡는다. 연결이 먼저 끊기면 Cancel 로 연결을
  ///   놓아야 한다 — 놓지 않으면 끊긴 연결이 타이머가 돌 때까지(최대 WS_CLOSE_WAIT_MS) 해제되지 않는다.
  /// </remarks>
  TWsCloseWait = class(TInterfacedObject, IWsCloseWait)
  private
    FLock: ILockable;
    FConnection: IConnection;
    function _Take: IConnection;
  public
    constructor Create(const AConnection: IConnection);
    /// <summary>AMs 뒤 AConnection 을 끊는 타이머를 건다.</summary>
    class function Start(const AConnection: IConnection; const AMs: Cardinal): IWsCloseWait; overload; static;
    /// <summary>AMs 뒤 AConnection 으로 AOnExpire 를 부르는 타이머를 건다. 그 전에 Cancel 하면 부르지 않는다.</summary>
    /// <remarks>주의: AOnExpire 는 타이머 스레드에서 돈다.</remarks>
    class function Start(const AConnection: IConnection; const AMs: Cardinal;
      const AOnExpire: TProc<IConnection>): IWsCloseWait; overload; static;
    procedure Cancel;
  end;

  TWsOnCommand = reference to procedure(const AOpCode: Byte; const AData: TBytes);
  TWsOnMessage = reference to procedure(const AType: TWsMessageType; const AData: TBytes);
  TWsOnFailed = reference to procedure;

  /// <summary>WebSocket 프레임 파서. 수신 바이트를 프레임과 메시지로 조립하고 핸드셰이크 키를 만든다.</summary>
  TWebSocketParser = class
  private
    FWsFrameState: TWsFrameParseState;
    // 헤더는 최대 14바이트(2 기본 + 8 확장 길이 + 4 마스크). 힙 스트림 대신 고정 배열로 받는다 (B2)
    FWsFrameHeader: array[0..13] of Byte;
    FWsFrameHeaderLen: Byte;
    // 본문 버퍼는 TBytes 로 직접 관리하여 중간 복사/스트림 객체를 제거한다 (B3/B4)
    FWsMessageBody: TBytes;
    FWsMessageBodyLen: NativeInt;
    FWsControlBody: TBytes;
    FWsControlBodyLen: NativeInt;
    FWsFIN: Boolean;
    FWsOpCode: Byte;
    FWsFrameOpCode: Byte;
    FWsIsControlFrame: Boolean;
    FWsFragmented: Boolean;
    FWsMask: Boolean;
    FWsMaskKey: Cardinal;
    FWsMaskKeyShift: Integer;
    FWsPayload: Byte;
    FWsHeaderSize: Byte;
    FWsBodySize: UInt64;

    // 수신 프레임에 기대하는 MASK 비트 상태 (RFC 6455 §5.1)
    // 서버 측: 피어(클라이언트)가 보낸 프레임은 반드시 masked 여야 한다 -> True
    // 클라이언트 측: 피어(서버)가 보낸 프레임은 반드시 unmasked 여야 한다 -> False
    FExpectMaskedInput: Boolean;

    // 수신 TEXT 메시지의 UTF-8 유효성 검사 여부 (RFC 6455 §8.1)
    FValidateUtf8: Boolean;
    // 단일 프레임/재조립 메시지 최대 허용 크기
    FMaxMessageSize: NativeInt;
    // 분할 메시지 idle timeout(ms). 0=비활성. 첫 프래그먼트 도착 후 이 시간 안에 FIN 가
    // 안 오면 ProtocolError → 슬로 분할 메시지로 메모리/슬롯 점유 차단.
    FFragmentTimeoutMs: Cardinal;
    FFragmentStartTick: Int64;

    // permessage-deflate (RFC 7692)
    FPerMessageDeflate: Boolean;        // 압축 협상 여부
    FPmd: TWsPerMessageDeflate;         // 연결별 압축 컨텍스트
    FWsMsgCompressed: Boolean;          // 현재 재조립 중인 메시지가 압축되었는지(첫 프레임 RSV1)
    FPmdResponse: string;               // 서버가 돌려줄 확장 응답 항목

    // 한 번 실패하면 이후 입력은 전부 버린다. 실패 직후의 상태(헤더 길이·본문 크기)는 믿을 수 없다.
    FFailed: Boolean;
    // 실패 사유에 맞는 RFC 6455 닫기 코드(1002/1007/1009). 실패 콜백에서 읽는다.
    FFailCode: Word;

    FOnCommand: TWsOnCommand;
    FOnMessage: TWsOnMessage;
    FWsOnFailed: TWsOnFailed;

    // 재조립 버퍼가 ANeed 바이트를 담을 수 있게 기하급수로 키운다(MaxMessageSize 를 넘기지 않는다).
    procedure _EnsureBodyCapacity(const ANeed: NativeInt);
    procedure _ResetFrameHeader;
    procedure _ResetRequest;
    // 회전 마스크를 적용하며 ASrc -> ADst 로 단일 패스 복사한다 (마스크 미사용 시 단순 Move) (B3)
    procedure _UnmaskCopy(ADst, ASrc: PByte; ACount: Integer);
    // 엄격한 UTF-8 유효성 검사 (overlong/범위/서로게이트 거부)
    class function _IsValidUtf8(const AData: TBytes): Boolean; static;
  protected
    procedure TriggerCommand(const AOpCode: Byte; const AData: TBytes);
    procedure TriggerMessage(const AType: TWsMessageType; const AData: TBytes);
    procedure TriggerFailed(const ACode: Word = WS_CLOSE_PROTOCOL_ERROR);
    function IsValidOpCode(const AOpCode: Byte): Boolean; virtual;
    function IsValidBodySize(const ABodySize: UInt64): Boolean; virtual;
  public
    constructor Create(const AOnCommand: TWsOnCommand;
      const AOnMessage: TWsOnMessage; const AWsOnFailed: TWsOnFailed;
      const AIsServerSide: Boolean);
    destructor Destroy; override;

    /// <summary>수신 버퍼를 프레임 단위로 소비한다. 처리한 만큼 ABuf 와 ALen 을 전진시키며, 프레임 경계를 넘는 입력도 이어서 처리한다</summary>
    procedure Decode(var ABuf: Pointer; var ALen: Integer);

    /// <summary>데이터 프레임 opcode 를 메시지 종류로 바꾼다. 텍스트·바이너리 외는 wtUnknown</summary>
    class function OpCodeToReqType(AOpCode: Byte): TWsMessageType; static;
    /// <summary>WebSocket 프레임 하나(헤더 + 페이로드)를 만든다.</summary>
    /// <param name="AMaskKey">
    ///   마스킹 키. <c>0</c> 이면 마스킹하지 않는다. RFC 6455 §5.1 — <b>서버는 반드시 0</b>,
    ///   <b>클라이언트는 프레임마다 <see cref="NewMaskingKey"/></b> 를 넘긴다(역할이 정하지 사용자가 정하지 않는다).
    /// </param>
    class function MakeFrameData(AOpCode: Byte; AFin: Boolean; AMaskKey: Cardinal; AData: Pointer; ADataSize: UInt64; ARsv1: Boolean = False): TBytes; static;

    /// <summary>CLOSE 프레임 페이로드(2바이트 빅엔디언 코드 + UTF-8 사유)를 만든다</summary>
    /// <param name="ACode">닫기 상태 코드. 0 이면 빈 페이로드를 반환한다</param>
    /// <param name="AReason">선택적 사유 텍스트</param>
    class function MakeClosePayload(const ACode: Word; const AReason: string): TBytes; static;

    /// <summary>CLOSE 프레임 페이로드를 코드/사유로 해석한다. 비어 있으면 코드 1005 를 돌려준다</summary>
    class procedure ParseClosePayload(const AData: TBytes; out ACode: Word; out AReason: string); static;

    /// <summary>수신해도 되는 CLOSE 상태 코드인지 검사한다 (RFC 6455 §7.4.1)</summary>
    class function IsValidReceivedCloseCode(const ACode: Word): Boolean; static;

    /// <summary>
    ///   수신한 CLOSE 페이로드의 적법성(길이/코드 범위/사유 UTF-8)을 검증하고 코드/사유를 돌려준다.
    ///   적법하지 않으면 False (프로토콜 오류로 처리해야 함)
    /// </summary>
    class function ValidateClosePayload(const AData: TBytes; out ACode: Word; out AReason: string): Boolean; static;

    /// <summary>프레임마다 사용할 예측 불가능한 4바이트 마스킹 키를 생성한다 (항상 0 이 아님)</summary>
    class function NewMaskingKey: Cardinal; static;

    /// <summary>핸드셰이크용 Sec-WebSocket-Key 를 만든다. 16바이트 난수를 base64 로 인코딩한다</summary>
    class function NewSecWebSocketKey: string; static;
    /// <summary>Sec-WebSocket-Accept 값을 계산한다. RFC 6455 §4.2.2 에 따라 키와 GUID 를 SHA-1 후 base64 로 인코딩한다</summary>
    class function MakeSecWebSocketAccept(const ASecWebSocketKey: string): string; static;

    /// <summary>permessage-deflate 압축을 활성화하고 컨텍스트를 생성한다</summary>
    /// <param name="ADeflateWindowBits">송신 압축 윈도 비트(9~15).</param>
    /// <param name="ANoContextTakeover">True 면 메시지마다 송신 압축 사전을 비운다.</param>
    procedure EnablePerMessageDeflate(const ADeflateWindowBits: Integer = 13; const ANoContextTakeover: Boolean = False);

    /// <summary>
    ///   Sec-WebSocket-Extensions 값에서 permessage-deflate 항목들을 순서대로 꺼낸다.
    ///   매개변수가 틀린 항목은 건너뛴다.
    /// </summary>
    /// <param name="AHeader">확장 헤더 값.</param>
    /// <param name="AAllowBareClientBits">True 면 값 없는 client_max_window_bits 를 허용한다(클라이언트 제안).</param>
    /// <returns>올바른 permessage-deflate 항목의 매개변수들. 앞쪽이 우선이다.</returns>
    class function ParseDeflateOffers(const AHeader: string; const AAllowBareClientBits: Boolean): TArray<TWsDeflateParams>; static;

    /// <summary>
    ///   permessage-deflate 항목이 있는데 매개변수가 틀렸는지. 클라이언트는 이 응답을 받으면 연결을 실패시켜야 한다(RFC 7692 §5).
    /// </summary>
    class function HasInvalidDeflateItem(const AHeader: string): Boolean; static;

    /// <summary>송신 메시지를 압축한다(협상되지 않았으면 원본 그대로 반환)</summary>
    function CompressMessage(const AData: TBytes): TBytes;

    /// <summary>수신 TEXT 메시지의 UTF-8 유효성 검사 여부 (기본 True). 위반 시 연결을 실패 처리한다</summary>
    property ValidateUtf8: Boolean read FValidateUtf8 write FValidateUtf8;

    /// <summary>단일 프레임/재조립 메시지 최대 허용 크기 (기본 16MB)</summary>
    property MaxMessageSize: NativeInt read FMaxMessageSize write FMaxMessageSize;

    /// <summary>분할 메시지(FIN=0) 의 한도(ms). 첫 프래그먼트 도착 후 이 시간이 지나 다음 프레임 헤더가
    ///   오면 실패(1008 정책 위반). 0=비활성(파서 기본). 슬로 분할 점유 차단.</summary>
    /// <remarks>주의: 파서 혼자서는 프레임 헤더가 도착할 때만 검사한다 — 조각을 보내다 멈춘 상대는
    ///   <see cref="TWsFragmentGuard"/> 의 타이머가 끊는다(서버·클라이언트 연결이 건다).</remarks>
    property FragmentTimeoutMs: Cardinal read FFragmentTimeoutMs write FFragmentTimeoutMs;
    /// <summary>분할 메시지를 받는 중인지(첫 조각을 받았고 FIN 조각은 아직).</summary>
    property Fragmented: Boolean read FWsFragmented;
    /// <summary>받는 중인 분할 메시지의 첫 조각을 받은 시각(TThread.GetTickCount64). Fragmented 일 때만 뜻이 있다.</summary>
    property FragmentStartTick: Int64 read FFragmentStartTick;

    /// <summary>실패한 뒤인지. True 면 Decode 는 입력을 모두 버린다.</summary>
    property Failed: Boolean read FFailed;
    /// <summary>실패 사유에 맞는 닫기 코드(1002 프로토콜 오류·1007 잘못된 데이터·1009 너무 큼). 실패 전에는 0.</summary>
    property FailCode: Word read FFailCode;

    /// <summary>permessage-deflate 협상 여부 (읽기 전용)</summary>
    property PerMessageDeflate: Boolean read FPerMessageDeflate;
    /// <summary>서버가 수락한 permessage-deflate 응답 항목(매개변수 포함). 협상 전에는 빈 문자열.</summary>
    property PerMessageDeflateResponse: string read FPmdResponse write FPmdResponse;
  end;

  /// <summary>
  ///   분할 메시지 시한 감시. 첫 조각을 받으면 타이머를 걸고, 시한 안에 FIN 조각이 오지 않으면 연결을 실패시킨다.
  /// </summary>
  /// <remarks>
  ///   파서는 다음 프레임 헤더가 올 때만 시한을 볼 수 있어, 조각 하나를 보내고 입을 닫은 상대를 잡지 못한다.
  ///   주의: Update 는 수신 스레드가 Decode 뒤마다 부르고, 연결이 끊기면 Cancel 해야 한다 — 걸린 타이머가
  ///   연결 참조를 붙잡고 있다.
  /// </remarks>
  TWsFragmentGuard = class
  private
    FLock: ILockable;
    FWatch: IWsCloseWait;
    FArmedTick: Int64;
  public
    constructor Create;
    /// <summary>파서 상태에 맞춰 타이머를 걸거나 푼다.</summary>
    /// <param name="AOnExpire">시한을 넘겼을 때 타이머 스레드에서 부를 실패 처리.</param>
    procedure Update(const AConnection: IConnection; const AParser: TWebSocketParser;
      const AOnExpire: TProc<IConnection>);
    /// <summary>걸린 타이머를 풀고 연결 참조를 놓는다.</summary>
    procedure Cancel;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.Crypt,
  System.TimerQueue,
  Net.TextDecode;
{$ENDREGION}

{ TWsCloseWait }

constructor TWsCloseWait.Create(const AConnection: IConnection);
begin
  inherited Create;
  FLock := TSafeObject.Create;
  FConnection := AConnection;
end;

class function TWsCloseWait.Start(const AConnection: IConnection; const AMs: Cardinal): IWsCloseWait;
begin
  Result := Start(AConnection, AMs, nil);
end;

class function TWsCloseWait.Start(const AConnection: IConnection; const AMs: Cardinal;
  const AOnExpire: TProc<IConnection>): IWsCloseWait;
var
  LWait: IWsCloseWait;
begin
  LWait := TWsCloseWait.Create(AConnection);
  Result := LWait;
  TTimerQueue.Once(AMs,
    procedure
    var
      LConnection: IConnection;
    begin
      try
        LConnection := (LWait as TWsCloseWait)._Take;
        if (LConnection <> nil) then
        begin
          if Assigned(AOnExpire) then
          begin
            AOnExpire(LConnection);
          end
          else
          begin
            // 주의: Disconnect(shutdown)가 아니라 Close 다. 읽지 않는 상대에게 막힌 송신은 shutdown 으로는
            //   끝나지 않아 연결이 남는다. 이미 닫혔으면 Close 는 아무것도 하지 않는다.
            LConnection.Close;
          end;
        end;
      finally
        LConnection := nil;
        LWait := nil;
      end;
    end);
end;

function TWsCloseWait._Take: IConnection;
begin
  FLock.Enter;
  try
    Result := FConnection;
    FConnection := nil;
  finally
    FLock.Leave;
  end;
end;

procedure TWsCloseWait.Cancel;
begin
  // 참조를 잠금 밖에서 놓는다 — 마지막 참조면 연결 소멸자가 여기서 돈다.
  var LConnection := _Take;
  LConnection := nil;
end;

{ TWsFragmentGuard }

// 타이머가 돌 때 부를 처리. 갈무리하는 것을 이 셋으로 줄이려고 따로 둔다.
function _FragmentExpire(const AParser: TWebSocketParser; const AStartTick: Int64;
  const AOnExpire: TProc<IConnection>): TProc<IConnection>;
begin
  Result :=
    procedure(AConnection: IConnection)
    begin
      // 시한 사이에 메시지가 끝났거나 다음 메시지가 시작됐으면 아무것도 하지 않는다.
      if AParser.Fragmented and not AParser.Failed and (AParser.FragmentStartTick = AStartTick) then
      begin
        AOnExpire(AConnection);
      end;
    end;
end;

constructor TWsFragmentGuard.Create;
begin
  inherited Create;
  FLock := TSafeObject.Create;
end;

procedure TWsFragmentGuard.Update(const AConnection: IConnection; const AParser: TWebSocketParser;
  const AOnExpire: TProc<IConnection>);
var
  LOld: IWsCloseWait;
  LStart: Int64;
  LLeft: Int64;
begin
  LOld := nil;
  FLock.Enter;
  try
    if AParser.Fragmented and not AParser.Failed and (AParser.FragmentTimeoutMs > 0) then
    begin
      LStart := AParser.FragmentStartTick;
      if (FWatch = nil) or (FArmedTick <> LStart) then
      begin
        LOld := FWatch;
        LLeft := Int64(AParser.FragmentTimeoutMs) - (Int64(TThread.GetTickCount64) - LStart);
        if (LLeft < 1) then
        begin
          LLeft := 1;
        end;
        FArmedTick := LStart;
        FWatch := TWsCloseWait.Start(AConnection, Cardinal(LLeft), _FragmentExpire(AParser, LStart, AOnExpire));
      end;
    end
    else
    begin
      LOld := FWatch;
      FWatch := nil;
    end;
  finally
    FLock.Leave;
  end;

  // 잠금 밖에서 놓는다 — 마지막 연결 참조면 연결 소멸자가 여기서 돈다.
  if (LOld <> nil) then
  begin
    LOld.Cancel;
  end;
end;

procedure TWsFragmentGuard.Cancel;
var
  LOld: IWsCloseWait;
begin
  FLock.Enter;
  try
    LOld := FWatch;
    FWatch := nil;
  finally
    FLock.Leave;
  end;

  if (LOld <> nil) then
  begin
    LOld.Cancel;
  end;
end;

// TWsSendQueue 구현은 Net.SendQueue.TSendQueue 로 이전됨.

type
  // 해제 결과가 상한을 넘었다 — 닫기 코드를 1009 로 고르기 위해 다른 inflate 실패와 구별한다.
  EWsInflateTooLarge = class(Exception);

{$REGION 'TWsPerMessageDeflate'}
constructor TWsPerMessageDeflate.Create(const ADeflateWindowBits: Integer; const ANoContextTakeover: Boolean);
begin
  inherited Create;
  FResetDeflate := ANoContextTakeover;

  FillChar(FDeflate, SizeOf(FDeflate), 0);
  FillChar(FInflate, SizeOf(FInflate), 0);

  // windowBits 음수 = raw deflate(zlib 헤더/트레일러 없음), 컨텍스트 테이크오버(영속 스트림).
  // 압축(deflate)측은 메모리 절약을 위해 작은 윈도(-13=8KB) + memLevel(1)을 사용한다.
  // 협상값(15)보다 작은 윈도로 압축해도 출력은 15비트 디코더가 정상 해제하므로 호환에 문제없다.
  // 이로써 연결당 zlib 풋프린트를 ~256KB 에서 수십 KB 수준으로 낮춘다.
  // 해제(inflate)측은 피어 압축기의 윈도(최대 15)를 수용해야 하므로 -15 를 유지한다.
  // 주의: zlib 은 raw deflate 의 윈도 8 을 받지 않는다 — 8 을 요구하는 협상은 부르는 쪽이 거절한다.
  FDeflateInit := (deflateInit2(FDeflate, Z_DEFAULT_COMPRESSION, Z_DEFLATED,
    -EnsureRange(ADeflateWindowBits, 9, 15), 1, Z_DEFAULT_STRATEGY) = Z_OK);
  FInflateInit := (inflateInit2(FInflate, -15) = Z_OK);
end;

destructor TWsPerMessageDeflate.Destroy;
begin
  if FDeflateInit then
    deflateEnd(FDeflate);
  if FInflateInit then
    inflateEnd(FInflate);

  inherited;
end;

function TWsPerMessageDeflate.Compress(const AData: TBytes): TBytes;
var
  LChunk: array[0..16383] of Byte;
  LOutLen, LProduced: NativeInt;
  R: Integer;
begin
  if not FDeflateInit then
    raise Exception.Create('permessage-deflate: deflate not initialized');

  if (Length(AData) > 0) then
  begin
    FDeflate.next_in := @AData[0];
    FDeflate.avail_in := Length(AData);
  end else
  begin
    FDeflate.next_in := nil;
    FDeflate.avail_in := 0;
  end;

  LOutLen := 0;
  Result := nil;
  repeat
    FDeflate.next_out := @LChunk[0];
    FDeflate.avail_out := SizeOf(LChunk);
    R := deflate(FDeflate, Z_SYNC_FLUSH);
    if (R <> Z_OK) and (R <> Z_BUF_ERROR) then
      raise Exception.CreateFmt('permessage-deflate: deflate failed (%d)', [R]);

    LProduced := SizeOf(LChunk) - NativeInt(FDeflate.avail_out);
    if (LProduced > 0) then
    begin
      SetLength(Result, LOutLen + LProduced);
      Move(LChunk[0], Result[LOutLen], LProduced);
      Inc(LOutLen, LProduced);
    end;
  until (FDeflate.avail_out <> 0);

  // Z_SYNC_FLUSH 가 덧붙인 말미의 00 00 FF FF 4바이트를 제거한다 (RFC 7692 §7.2.1)
  if (LOutLen >= 4) then
    SetLength(Result, LOutLen - 4)
  else
    Result := nil;

  // 상대가 컨텍스트 테이크오버를 쓰지 않기로 했으면 다음 메시지가 이전 메시지를 참조하면 안 된다.
  if FResetDeflate then
  begin
    deflateReset(FDeflate);
  end;
end;

function TWsPerMessageDeflate.Decompress(const AData: TBytes;
  const AMaxSize: NativeInt): TBytes;
const
  // RFC 7692 §7.2.2: 압축 데이터 끝에 00 00 FF FF 를 덧붙여서 inflate 한다
  TRAILER: array[0..3] of Byte = ($00, $00, $FF, $FF);
var
  LChunk: array[0..16383] of Byte;
  LOutLen, LProduced: NativeInt;
  R: Integer;
  LPass: Integer;
begin
  if not FInflateInit then
    raise Exception.Create('permessage-deflate: inflate not initialized');

  LOutLen := 0;
  Result := nil;
  R := Z_OK;
  // 주의: 본문과 꼬리 4바이트를 두 번에 나눠 먹인다. 이어 붙인 사본을 만들면 큰 메시지에서 압축본이 한 벌 더 든다.
  for LPass := 0 to 1 do
  begin
    if (LPass = 0) then
    begin
      if (Length(AData) = 0) then
      begin
        Continue;
      end;
      FInflate.next_in := @AData[0];
      FInflate.avail_in := Length(AData);
    end
    else
    begin
      FInflate.next_in := @TRAILER[0];
      FInflate.avail_in := SizeOf(TRAILER);
    end;

    repeat
      FInflate.next_out := @LChunk[0];
      FInflate.avail_out := SizeOf(LChunk);
      R := inflate(FInflate, Z_NO_FLUSH);
      if (R <> Z_OK) and (R <> Z_BUF_ERROR) and (R <> Z_STREAM_END) then
        raise Exception.CreateFmt('permessage-deflate: inflate failed (%d)', [R]);

      LProduced := SizeOf(LChunk) - NativeInt(FInflate.avail_out);
      if (LProduced > 0) then
      begin
        // 압축 폭탄 방지: 해제 결과가 상한을 넘으면 거부한다
        if (LOutLen + LProduced > AMaxSize) then
          raise EWsInflateTooLarge.Create('permessage-deflate: inflated message too large');

        // 기하 grow — 정확 SetLength 마다 alloc+Move 누적되던 O(n²) 차단.
        if (Length(Result) < LOutLen + LProduced) then
        begin
          var LNewCap := Length(Result) * 2;
          if (LNewCap < LOutLen + LProduced) then LNewCap := LOutLen + LProduced;
          if (LNewCap > AMaxSize) then LNewCap := AMaxSize;
          SetLength(Result, LNewCap);
        end;
        Move(LChunk[0], Result[LOutLen], LProduced);
        Inc(LOutLen, LProduced);
      end;
    until ((FInflate.avail_out <> 0) and (FInflate.avail_in = 0)) or (R = Z_STREAM_END) or
      ((R = Z_BUF_ERROR) and (LProduced = 0));

    if (R = Z_STREAM_END) then
    begin
      Break;
    end;
  end;
  // 정확한 출력 크기로 truncate.
  if (Length(Result) <> LOutLen) then
    SetLength(Result, LOutLen);
end;
{$ENDREGION}

{ TWebSocketParser }

constructor TWebSocketParser.Create(const AOnCommand: TWsOnCommand;
  const AOnMessage: TWsOnMessage; const AWsOnFailed: TWsOnFailed;
  const AIsServerSide: Boolean);
begin
  FOnCommand := AOnCommand;
  FOnMessage := AOnMessage;
  FWsOnFailed := AWsOnFailed;

  // 서버는 masked 입력을, 클라이언트는 unmasked 입력을 기대한다 (RFC 6455 §5.1)
  FExpectMaskedInput := AIsServerSide;

  FValidateUtf8 := True;
  FMaxMessageSize := WS_MAX_MESSAGE_SIZE;
  FFailed := False;
  FFailCode := 0;

  _ResetRequest;
end;

destructor TWebSocketParser.Destroy;
begin
  FreeAndNil(FPmd);
  inherited;
end;

function TWebSocketParser.IsValidBodySize(
  const ABodySize: UInt64): Boolean;
begin
  // 단일 프레임이 최대 허용 메시지 크기를 초과하면 거부한다 (OOM/DoS 방지)
  Result := (ABodySize <= UInt64(FMaxMessageSize));
end;

function TWebSocketParser.IsValidOpCode(const AOpCode: Byte): Boolean;
begin
  case AOpCode of
    WS_OP_CONTINUATION, WS_OP_TEXT, WS_OP_BINARY, WS_OP_CLOSE, WS_OP_PING, WS_OP_PONG:
      Result := True;
  else
    Result := False;
  end;
end;

procedure TWebSocketParser.EnablePerMessageDeflate(const ADeflateWindowBits: Integer; const ANoContextTakeover: Boolean);
begin
  if FPerMessageDeflate then Exit;

  FPmd := TWsPerMessageDeflate.Create(ADeflateWindowBits, ANoContextTakeover);
  FPerMessageDeflate := True;
end;

// 항목 하나(이름 뒤의 ';' 매개변수들)를 읽는다. 모르는 매개변수·중복·범위 밖 값이면 False.
function ParseDeflateItem(const AParams: TArray<string>; const AAllowBareClientBits: Boolean;
  out AResult: TWsDeflateParams): Boolean;
var
  LName, LValue: string;
  LEq, LBits: Integer;
begin
  Result := False;
  AResult := Default(TWsDeflateParams);
  for var I := 1 to High(AParams) do
  begin
    LName := Trim(AParams[I]);
    if (LName = '') then
    begin
      Continue;
    end;

    LValue := '';
    LEq := Pos('=', LName);
    if (LEq > 0) then
    begin
      LValue := Trim(Copy(LName, LEq + 1, MaxInt)).DeQuotedString('"');
      LName := Trim(Copy(LName, 1, LEq - 1));
    end;
    LName := LowerCase(LName);

    if (LName = 'server_no_context_takeover') then
    begin
      if (LEq > 0) or AResult.ServerNoContextTakeover then
      begin
        Exit;
      end;
      AResult.ServerNoContextTakeover := True;
      Continue;
    end;

    if (LName = 'client_no_context_takeover') then
    begin
      if (LEq > 0) or AResult.ClientNoContextTakeover then
      begin
        Exit;
      end;
      AResult.ClientNoContextTakeover := True;
      Continue;
    end;

    if (LName = 'client_max_window_bits') and (LEq = 0) then
    begin
      // 값 없는 client_max_window_bits 는 「제한을 받을 수 있다」는 클라이언트 제안의 표시다.
      if not AAllowBareClientBits or (AResult.ClientMaxWindowBits <> 0) then
      begin
        Exit;
      end;
      AResult.ClientMaxWindowBits := -1;
      Continue;
    end;

    if (LName <> 'server_max_window_bits') and (LName <> 'client_max_window_bits') then
    begin
      Exit;
    end;
    if not TryStrToInt(LValue, LBits) or (LBits < 8) or (LBits > 15) or (Length(LValue) > 2) then
    begin
      Exit;
    end;
    if (LName = 'server_max_window_bits') then
    begin
      if (AResult.ServerMaxWindowBits <> 0) then
      begin
        Exit;
      end;
      AResult.ServerMaxWindowBits := LBits;
    end
    else
    begin
      if (AResult.ClientMaxWindowBits <> 0) then
      begin
        Exit;
      end;
      AResult.ClientMaxWindowBits := LBits;
    end;
  end;
  Result := True;
end;

class function TWebSocketParser.ParseDeflateOffers(const AHeader: string;
  const AAllowBareClientBits: Boolean): TArray<TWsDeflateParams>;
var
  LParams: TWsDeflateParams;
begin
  Result := nil;
  for var LItem in AHeader.Split([',']) do
  begin
    var LParts := LItem.Split([';']);
    if (Length(LParts) = 0) or not SameText(Trim(LParts[0]), 'permessage-deflate') then
    begin
      Continue;
    end;
    if ParseDeflateItem(LParts, AAllowBareClientBits, LParams) then
    begin
      Result := Result + [LParams];
    end;
  end;
end;

class function TWebSocketParser.HasInvalidDeflateItem(const AHeader: string): Boolean;
var
  LParams: TWsDeflateParams;
begin
  Result := False;
  for var LItem in AHeader.Split([',']) do
  begin
    var LParts := LItem.Split([';']);
    if (Length(LParts) > 0) and SameText(Trim(LParts[0]), 'permessage-deflate') and
       not ParseDeflateItem(LParts, False, LParams) then
    begin
      Exit(True);
    end;
  end;
end;

function TWebSocketParser.CompressMessage(const AData: TBytes): TBytes;
begin
  if FPerMessageDeflate and (FPmd <> nil) then
    Result := FPmd.Compress(AData)
  else
    Result := AData;
end;

procedure TWebSocketParser.Decode(var ABuf: Pointer; var ALen: Integer);
var
  PBuf, PHeader: PByte;
  LMessageData: TBytes;
  LBlockLen: Integer;
  LNeed: NativeInt;
  LCompressed: Boolean;
  LOk: Boolean;
begin
  PBuf := ABuf;

  while (ALen > 0) do
  begin
    // 실패한 뒤에는 헤더 길이·본문 크기가 믿을 수 없는 값이다 — 남은 입력은 해석하지 않고 버린다.
    if FFailed then
    begin
      Inc(PBuf, ALen);
      ALen := 0;
      Break;
    end;

    // 루프로 패킷 병합(sticky packet)을 처리한다. 재귀 호출보다 자원을 절약한다
    while (ALen > 0) and (FWsFrameState <> wsDone) do
    begin
      case FWsFrameState of
        wsHeader:
          begin
            FWsFrameHeader[FWsFrameHeaderLen] := PBuf^;
            Inc(FWsFrameHeaderLen);
            Dec(ALen);
            Inc(PBuf);

            PHeader := @FWsFrameHeader[0];

            if (FWsFrameHeaderLen = 2) then
            begin
              // 첫 번째 바이트의 최상위 비트는 FIN 상태
              FWsFIN := (PHeader[0] and $80 <> 0);

              // 첫 번째 바이트의 하위 4비트는 이 프레임의 opcode
              FWsFrameOpCode := PHeader[0] and $0F;

              // 제어 프레임 여부 (CLOSE/PING/PONG 등 $08 이상)
              FWsIsControlFrame := (FWsFrameOpCode >= WS_OP_CLOSE);

              // 데이터 프레임의 opcode 만 누적 메시지 opcode 로 반영한다
              // 제어 프레임은 진행 중인 분할 메시지의 opcode/버퍼를 건드리지 않는다
              if not FWsIsControlFrame and (FWsFrameOpCode <> WS_OP_CONTINUATION) then
                FWsOpCode := FWsFrameOpCode;

              // 두 번째 바이트의 최상위 비트는 MASK 상태
              FWsMask := (PHeader[1] and $80 <> 0);

              // 두 번째 바이트의 하위 7비트는 payload len
              FWsPayload := PHeader[1] and $7F;

              FWsHeaderSize := 2;
              if (FWsPayload < 126) then
                FWsBodySize := FWsPayload
              else if (FWsPayload = 126) then
                Inc(FWsHeaderSize, 2)
              else if (FWsPayload = 127) then
                Inc(FWsHeaderSize, 8);
              if FWsMask then
              begin
                Inc(FWsHeaderSize, 4);
                FWsMaskKeyShift := 0;
              end;

              if not IsValidOpCode(FWsFrameOpCode) then
              begin
                _Log('websocket decode, invalid opcode[%d], ABuf=0x%p, ALen=%d', [
                  FWsFrameOpCode, ABuf, ALen
                ]);
                Inc(PBuf, ALen);
                ALen := 0;
                TriggerFailed;
                Break;
              end;

              // RFC 6455 §5.2 / RFC 7692: RSV 비트 검증
              if FPerMessageDeflate then
              begin
                // RSV2/RSV3 은 항상 0 이어야 한다
                if (PHeader[0] and $30 <> 0) then
                begin
                  _Log('websocket decode, non-zero RSV2/3 bits[0x%.2x], ABuf=0x%p, ALen=%d', [
                    PHeader[0], ABuf, ALen
                  ]);
                  Inc(PBuf, ALen);
                  ALen := 0;
                  TriggerFailed;
                  Break;
                end;

                // RSV1(압축)은 데이터 메시지의 첫 프레임에서만 유효하다
                if (PHeader[0] and $40 <> 0) and
                   (FWsIsControlFrame or (FWsFrameOpCode = WS_OP_CONTINUATION)) then
                begin
                  _Log('websocket decode, unexpected RSV1[0x%.2x], ABuf=0x%p, ALen=%d', [
                    PHeader[0], ABuf, ALen
                  ]);
                  Inc(PBuf, ALen);
                  ALen := 0;
                  TriggerFailed;
                  Break;
                end;

                // 데이터 메시지의 첫 프레임이면 압축 여부를 기록한다
                if not FWsIsControlFrame and (FWsFrameOpCode <> WS_OP_CONTINUATION) then
                  FWsMsgCompressed := (PHeader[0] and $40 <> 0);
              end else
              begin
                // 확장을 협상하지 않았으면 RSV1~3 비트는 0 이어야 한다
                if (PHeader[0] and $70 <> 0) then
                begin
                  _Log('websocket decode, non-zero RSV bits[0x%.2x], ABuf=0x%p, ALen=%d', [
                    PHeader[0], ABuf, ALen
                  ]);
                  Inc(PBuf, ALen);
                  ALen := 0;
                  TriggerFailed;
                  Break;
                end;
              end;

              // RFC 6455 §5.1: 수신 프레임의 MASK 비트는 방향에 맞아야 한다.
              // 서버는 masked, 클라이언트는 unmasked 프레임만 허용한다. 위반 시 연결 실패 처리
              if (FWsMask <> FExpectMaskedInput) then
              begin
                _Log('websocket decode, invalid mask flag[%d], expected[%d], ABuf=0x%p, ALen=%d', [
                  Ord(FWsMask), Ord(FExpectMaskedInput), ABuf, ALen
                ]);
                Inc(PBuf, ALen);
                ALen := 0;
                TriggerFailed;
                Break;
              end;

              // RFC 6455: 제어 프레임은 단편화될 수 없다 (FIN 필수)
              if FWsIsControlFrame and not FWsFIN then
              begin
                _Log('websocket decode, fragmented control frame[%d], ABuf=0x%p, ALen=%d', [
                  FWsFrameOpCode, ABuf, ALen
                ]);
                Inc(PBuf, ALen);
                ALen := 0;
                TriggerFailed;
                Break;
              end;

              if not FWsIsControlFrame then
              begin
                // CONTINUATION 인데 진행 중인 분할 메시지가 없으면 거부 (S-19 b)
                if (FWsFrameOpCode = WS_OP_CONTINUATION) and not FWsFragmented then
                begin
                  _Log('websocket decode, unexpected continuation frame, ABuf=0x%p, ALen=%d', [
                    ABuf, ALen
                  ]);
                  Inc(PBuf, ALen);
                  ALen := 0;
                  TriggerFailed;
                  Break;
                end;

                // 분할 메시지 진행 중에 새 데이터 프레임(비 CONTINUATION)이 오면 거부 (S-19 c)
                if (FWsFrameOpCode <> WS_OP_CONTINUATION) and FWsFragmented then
                begin
                  _Log('websocket decode, new data frame while fragmented, ABuf=0x%p, ALen=%d', [
                    ABuf, ALen
                  ]);
                  Inc(PBuf, ALen);
                  ALen := 0;
                  TriggerFailed;
                  Break;
                end;
              end;
            end;

            if (FWsFrameHeaderLen = FWsHeaderSize) then
            begin
              // mask key 저장
              if FWsMask then
                Move(FWsFrameHeader[FWsHeaderSize - 4], FWsMaskKey, 4);

              if (FWsPayload = 126) then
                FWsBodySize := PHeader[3]
                  + Word(PHeader[2]) shl 8
              else if (FWsPayload = 127) then
                FWsBodySize := PHeader[9]
                  + UInt64(PHeader[8]) shl 8
                  + UInt64(PHeader[7]) shl 16
                  + UInt64(PHeader[6]) shl 24
                  + UInt64(PHeader[5]) shl 32
                  + UInt64(PHeader[4]) shl 40
                  + UInt64(PHeader[3]) shl 48
                  + UInt64(PHeader[2]) shl 56
                  ;

              // RFC 6455 §5.2: 64비트 길이의 최상위 비트는 0이어야 함(프로토콜 위반 → 실패).
              // 방어심화: 이후 NativeInt 캐스트(재조립 크기 계산)가 음수가 되는 것도 차단.
              if (FWsPayload = 127) and ((FWsBodySize shr 63) <> 0) then
              begin
                _Log('websocket decode, 64-bit length MSB set, ABuf=0x%p, ALen=%d', [ABuf, ALen]);
                Inc(PBuf, ALen);
                ALen := 0;
                TriggerFailed;
                Break;
              end;

              if not IsValidBodySize(FWsBodySize) then
              begin
                _Log('websocket decode, invalid bodysize[%u], ABuf=0x%p, ALen=%d', [
                  FWsBodySize, ABuf, ALen
                ]);
                Inc(PBuf, ALen);
                ALen := 0;
                TriggerFailed(WS_CLOSE_TOO_BIG);
                Break;
              end;

              // RFC 6455: 제어 프레임 페이로드는 125 바이트를 초과할 수 없다 (S-16)
              if FWsIsControlFrame and (FWsBodySize > WS_MAX_CONTROL_FRAME_SIZE) then
              begin
                _Log('websocket decode, oversized control frame[%u], ABuf=0x%p, ALen=%d', [
                  FWsBodySize, ABuf, ALen
                ]);
                Inc(PBuf, ALen);
                ALen := 0;
                TriggerFailed;
                Break;
              end;

              // 본문 버퍼 용량을 미리 확보한다. 비분할 메시지는 정확히 1회만 할당된다 (B3/B4).
              // 제어 프레임은 별도 버퍼를 사용해 진행 중인 분할 메시지 버퍼를 건드리지 않는다 (S-19 a)
              if FWsIsControlFrame then
              begin
                FWsControlBodyLen := 0;
                if (Length(FWsControlBody) < Integer(FWsBodySize)) then
                  SetLength(FWsControlBody, Integer(FWsBodySize));
              end else
              begin
                // 누적 재조립 크기 상한 검사 (S-5). 할당 전에 검사해 과대 할당을 막는다
                LNeed := FWsMessageBodyLen + NativeInt(FWsBodySize);
                if (LNeed > FMaxMessageSize) then
                begin
                  _Log('websocket decode, message too large[%d], ABuf=0x%p, ALen=%d', [
                    LNeed, ABuf, ALen
                  ]);
                  Inc(PBuf, ALen);
                  ALen := 0;
                  TriggerFailed(WS_CLOSE_TOO_BIG);
                  Break;
                end;

                // 주의: 선언 길이만큼 미리 잡지 않는다 — 14바이트 헤더 하나로 MaxMessageSize 를 잡힐 수 있다.
                //   일부만 먼저 잡고 나머지는 바이트가 들어오는 대로 키운다(wsBody).
                _EnsureBodyCapacity(FWsMessageBodyLen + NativeInt(Min(FWsBodySize, UInt64(WS_INITIAL_BODY_RESERVE))));
              end;

              // 분할 메시지 시간 초과 검사 — 한도 초과 시 protocol error 로 실패 처리.
              if FWsFragmented and (FFragmentTimeoutMs > 0)
                and (Int64(TThread.GetTickCount64) - FFragmentStartTick > Int64(FFragmentTimeoutMs)) then
              begin
                _Log('websocket decode, fragmented message timed out, ABuf=0x%p, ALen=%d', [ABuf, ALen]);
                Inc(PBuf, ALen);
                ALen := 0;
                // 규약 위반이 아니라 이쪽 시한을 넘긴 것이라 1008(정책 위반)이다(RFC 6455 §7.4.1).
                TriggerFailed(WS_CLOSE_POLICY);
                Break;
              end;

              // 데이터 프레임이고 FIN 이 아니면 분할 메시지가 시작/진행됨을 표시
              if not FWsIsControlFrame and not FWsFIN then
              begin
                if not FWsFragmented then
                  FFragmentStartTick := Int64(TThread.GetTickCount64);   // 첫 프래그먼트 시각
                FWsFragmented := True;
              end;

              // 모든 검사를 통과한 뒤에만 본문 단계로 넘어간다.
              FWsFrameState := wsBody;

              // 한 프레임 수신 완료 (페이로드가 비어있음). UInt64 이므로 = 0 으로 비교 (L1-WS)
              if (FWsBodySize = 0) then
              begin
                // 이것이 독립 프레임이거나 연속 프레임의 마지막 프레임이면
                // 한 번의 요청 데이터 수신이 완료되었음을 의미한다
                if FWsFIN then
                begin
                  FWsFrameState := wsDone;
                  Break;
                // 그렇지 않으면 다음 프레임을 계속 수신한다
                end else
                  _ResetFrameHeader;
              end;
            end;
          end;

        wsBody:
          begin
            // 한 번에 처리할 블록 크기 = min(ALen, 남은 본문 크기) (S-17 벌크 복사)
            if (UInt64(ALen) < FWsBodySize) then
              LBlockLen := ALen
            else
              LBlockLen := Integer(FWsBodySize);

            if (LBlockLen > 0) then
            begin
              // 소스 버퍼 -> 대상 버퍼로 마스킹과 동시에 단일 패스 복사 (B3).
              // 제어 프레임 버퍼는 헤더 단계에서 다 잡았고, 재조립 버퍼는 들어온 만큼 여기서 키운다.
              if FWsIsControlFrame then
              begin
                _UnmaskCopy(@FWsControlBody[FWsControlBodyLen], PBuf, LBlockLen);
                Inc(FWsControlBodyLen, LBlockLen);
              end else
              begin
                _EnsureBodyCapacity(FWsMessageBodyLen + LBlockLen);
                _UnmaskCopy(@FWsMessageBody[FWsMessageBodyLen], PBuf, LBlockLen);
                Inc(FWsMessageBodyLen, LBlockLen);
              end;

              Inc(PBuf, LBlockLen);
              Dec(ALen, LBlockLen);
              Dec(FWsBodySize, UInt64(LBlockLen));
            end;

            // 한 프레임 수신 완료. UInt64 이므로 = 0 으로 비교 (L1-WS)
            if (FWsBodySize = 0) then
            begin
              // 이것이 독립 프레임이거나 연속 프레임의 마지막 프레임이면
              // 한 번의 요청 데이터 수신이 완료되었음을 의미한다
              if FWsFIN then
              begin
                FWsFrameState := wsDone;
                Break;
              // 그렇지 않으면 다음 프레임을 계속 수신한다
              end else
                _ResetFrameHeader;
            end;
          end;
      end;
    end;

    // 완전한 WebSocket 프레임 하나의 수신이 끝남
    if (FWsFrameState = wsDone) then
    begin
      if FWsIsControlFrame then
      begin
        // 제어 프레임은 별도 버퍼에서 읽어 처리한다.
        // 진행 중인 분할 데이터 메시지의 버퍼/opcode/상태는 보존한다 (S-19 a)
        if (Length(FWsControlBody) <> FWsControlBodyLen) then
          SetLength(FWsControlBody, FWsControlBodyLen);
        LMessageData := FWsControlBody;   // 정확히 맞는 버퍼를 그대로 넘긴다 (복사 없음) (B4)
        FWsControlBody := nil;
        FWsControlBodyLen := 0;

        // 다음 프레임을 받을 수 있도록 프레임 헤더 상태만 초기화 (분할 진행 상태 유지)
        _ResetFrameHeader;

        TriggerCommand(FWsFrameOpCode, LMessageData);
      end else
      begin
        if (Length(FWsMessageBody) <> FWsMessageBodyLen) then
          SetLength(FWsMessageBody, FWsMessageBodyLen);
        LMessageData := FWsMessageBody;   // 재조립 버퍼를 그대로 넘긴다 (복사 없음) (B4)
        FWsMessageBody := nil;
        FWsMessageBodyLen := 0;
        LCompressed := FWsMsgCompressed;
        _ResetRequest;

        // permessage-deflate: 압축된 메시지는 전달 전에 먼저 해제한다
        LOk := True;
        if LCompressed and (FPmd <> nil) then
        begin
          try
            LMessageData := FPmd.Decompress(LMessageData, FMaxMessageSize);
          except
            on E: Exception do
            begin
              _Log('websocket decode, inflate failed: %s', [E.Message]);
              if (E is EWsInflateTooLarge) then
              begin
                TriggerFailed(WS_CLOSE_TOO_BIG);
              end
              else
              begin
                TriggerFailed(WS_CLOSE_INVALID_PAYLOAD);
              end;
              LOk := False;
            end;
          end;
        end;

        if LOk then
          case FWsOpCode of
            WS_OP_TEXT, WS_OP_BINARY:
              begin
                // RFC 6455 §8.1: TEXT 메시지는 유효한 UTF-8 이어야 한다. 위반 시 연결 실패
                if (FWsOpCode = WS_OP_TEXT) and FValidateUtf8 and not _IsValidUtf8(LMessageData) then
                begin
                  _Log('websocket decode, invalid utf-8 in text message');
                  TriggerFailed(WS_CLOSE_INVALID_PAYLOAD);
                end else
                  TriggerMessage(OpCodeToReqType(FWsOpCode), LMessageData);
              end;
          else
            TriggerCommand(FWsOpCode, LMessageData);
          end;
      end;
    end;
  end;

  ABuf := PBuf;
end;

class function TWebSocketParser.MakeClosePayload(const ACode: Word;
  const AReason: string): TBytes;
var
  LReason: TBytes;
  LCut: Integer;
begin
  // 코드 0 은 "코드 없음"을 의미하므로 빈 페이로드를 만든다
  if (ACode = 0) then
    Exit(nil);

  if (AReason <> '') then
    LReason := TEncoding.UTF8.GetBytes(AReason)
  else
    LReason := nil;

  // 제어 프레임 한계(125B) 준수: 사유를 123B 이하로 자른다.
  // UTF-8 멀티바이트 시퀀스를 중간에서 끊지 않도록 시작 바이트 경계까지 되돌린다 (A)
  if (Length(LReason) > WS_MAX_CLOSE_REASON) then
  begin
    LCut := WS_MAX_CLOSE_REASON;
    while (LCut > 0) and ((LReason[LCut] and $C0) = $80) do
      Dec(LCut);
    SetLength(LReason, LCut);
  end;

  SetLength(Result, 2 + Length(LReason));
  // 빅엔디언 2바이트 상태 코드
  Result[0] := Byte(ACode shr 8);
  Result[1] := Byte(ACode and $FF);
  if (Length(LReason) > 0) then
    Move(LReason[0], Result[2], Length(LReason));
end;

class procedure TWebSocketParser.ParseClosePayload(const AData: TBytes;
  out ACode: Word; out AReason: string);
begin
  if (Length(AData) >= 2) then
  begin
    ACode := (Word(AData[0]) shl 8) or AData[1];
    if (Length(AData) > 2) then
      AReason := Utf8Lenient(AData, 2, Length(AData) - 2)   // 검사하지 않는 해석 — 표시용
    else
      AReason := '';
  end else
  begin
    // RFC 6455 §7.1.5: 코드 없는 CLOSE 는 1005 로 본다
    ACode := WS_CLOSE_NO_STATUS;
    AReason := '';
  end;
end;

class function TWebSocketParser.IsValidReceivedCloseCode(const ACode: Word): Boolean;
begin
  // RFC 6455 §7.4.1: 와이어에서 받아도 되는 코드.
  // 1004/1005/1006/1015, 1000 미만, 1016~2999 는 금지(예약). 3000~4999 는 허용.
  case ACode of
    1000, 1001, 1002, 1003, 1007, 1008, 1009, 1010, 1011, 1012, 1013, 1014:
      Result := True;
  else
    Result := (ACode >= 3000) and (ACode <= 4999);
  end;
end;

class function TWebSocketParser.ValidateClosePayload(const AData: TBytes;
  out ACode: Word; out AReason: string): Boolean;
begin
  ACode := WS_CLOSE_NO_STATUS;
  AReason := '';

  // 코드 없는 CLOSE (빈 페이로드)는 적법
  if (Length(AData) = 0) then
    Exit(True);

  // 1바이트 페이로드는 프로토콜 위반(코드는 0 또는 2바이트 이상)
  if (Length(AData) = 1) then
    Exit(False);

  ACode := (Word(AData[0]) shl 8) or AData[1];
  if not IsValidReceivedCloseCode(ACode) then
    Exit(False);

  if (Length(AData) > 2) then
  begin
    // RFC 6455 §7.1.6: 사유 텍스트는 유효한 UTF-8 이어야 한다
    if not _IsValidUtf8(Copy(AData, 2, Length(AData) - 2)) then
      Exit(False);
    AReason := TEncoding.UTF8.GetString(AData, 2, Length(AData) - 2);
  end;

  Result := True;
end;

class function TWebSocketParser.MakeFrameData(AOpCode: Byte; AFin: Boolean;
  AMaskKey: Cardinal; AData: Pointer; ADataSize: UInt64; ARsv1: Boolean): TBytes;
var
  LPayload: Byte;
  LHeaderSize: Integer;
  LDataSize: UInt64;
  I: UInt64;
  LMaskKey: PByte;
begin
  if (AData <> nil) and (ADataSize > 0) then
    LDataSize := ADataSize
  else
    LDataSize := 0;

  // 주소 공간을 초과하는 페이로드는 할당할 수 없으므로 거부한다 (S-23)
  if (LDataSize > UInt64(High(NativeInt)) - 16) then
    raise ERangeError.CreateFmt('websocket frame data too large: %u', [LDataSize]);

  // 헤더의 길이 필드는 실제 기록할 본문 크기(LDataSize)를 기준으로 작성한다.
  // AData=nil 인데 ADataSize>0 인 오용 시에도 헤더와 버퍼가 어긋나지 않도록 한다
  LHeaderSize := 2;
  if (LDataSize < 126) then
    LPayload := LDataSize
  else if (LDataSize <= $FFFF) then
  begin
    LPayload := 126;
    Inc(LHeaderSize, 2);
  end else
  begin
    LPayload := 127;
    Inc(LHeaderSize, 8);
  end;
  if (AMaskKey <> 0) then
    Inc(LHeaderSize, 4);

  SetLength(Result, UInt64(LHeaderSize) + LDataSize);
  // 페이로드 영역은 곧바로 Move/마스킹으로 덮어쓰므로 헤더만 0으로 초기화한다 (B1)
  FillChar(Result[0], LHeaderSize, 0);

  if AFin then
    Result[0] := Result[0] or $80;
  if ARsv1 then
    Result[0] := Result[0] or $40;   // RSV1 = permessage-deflate 압축 표시
  Result[0] := Result[0] or (AOpCode and $0F);

  if (AMaskKey <> 0) then
    Result[1] := Result[1] or $80;
  Result[1] := Result[1] or (LPayload and $7F);

  if (LPayload = 126) then
  begin
    Result[2] := PByte(@LDataSize)[1];
    Result[3] := PByte(@LDataSize)[0];
  end else
  if (LPayload = 127) then
  begin
    Result[2] := PByte(@LDataSize)[7];
    Result[3] := PByte(@LDataSize)[6];
    Result[4] := PByte(@LDataSize)[5];
    Result[5] := PByte(@LDataSize)[4];
    Result[6] := PByte(@LDataSize)[3];
    Result[7] := PByte(@LDataSize)[2];
    Result[8] := PByte(@LDataSize)[1];
    Result[9] := PByte(@LDataSize)[0];
  end;

  if (AMaskKey <> 0) then
    Move(AMaskKey, Result[LHeaderSize - 4], 4);

  if (LDataSize > 0) then
  begin
    if (AMaskKey <> 0) then
    begin
      // 마스킹: 4바이트 워드 단위 XOR 후 잔여 바이트 처리 (마스크 정렬은 항상 0에서 시작)
      LMaskKey := PByte(@AMaskKey);
      I := 0;
      while (I + 4 <= LDataSize) do
      begin
        PCardinal(@Result[UInt64(LHeaderSize) + I])^ := PCardinal(@PByte(AData)[I])^ xor AMaskKey;
        Inc(I, 4);
      end;
      while (I < LDataSize) do
      begin
        Result[UInt64(LHeaderSize) + I] := PByte(AData)[I] xor LMaskKey[I and 3];
        Inc(I);
      end;
    end else
      Move(AData^, Result[LHeaderSize], LDataSize);
  end;
end;

class function TWebSocketParser.MakeSecWebSocketAccept(
  const ASecWebSocketKey: string): string;
begin
  Result := TNetEncoding.Base64String.EncodeBytesToString(
    THashIO.DigestString(daSHA1, ASecWebSocketKey + WS_MAGIC_STR)
  );
end;

class function TWebSocketParser.NewMaskingKey: Cardinal;
begin
  // RFC 6455 §5.3: 클라이언트는 프레임마다 예측 불가능한 마스킹 키를 사용해야 한다.
  // 주의: GUID 는 버전·변형 비트가 고정이라 전 비트가 난수가 아니다 — CSPRNG 바이트를 바로 쓴다.
  // MakeFrameData 는 키가 0 이면 마스킹을 건너뛰므로 0 이 아닌 값을 보장한다
  repeat
    var LBytes := TCrypt.RandomBytes(SizeOf(Cardinal));
    Result := PCardinal(@LBytes[0])^;
  until (Result <> 0);
end;

class function TWebSocketParser.NewSecWebSocketKey: string;
begin
  var LNonce := TCrypt.RandomBytes(16);

  // RFC 6455 §4.1: Sec-WebSocket-Key 는 16바이트 nonce 를 base64 로 인코딩한 값이어야 한다.
  // (이전엔 16바이트를 hex 문자열로 바꾼 뒤 base64 해서 32바이트로 디코딩됐고,
  //  node ws 등 엄격한 서버가 길이 검사로 400 거부하던 상호운용 버그를 수정)
  Result := TNetEncoding.Base64String.EncodeBytesToString(LNonce);
end;

class function TWebSocketParser.OpCodeToReqType(AOpCode: Byte): TWsMessageType;
begin
  case AOpCode of
    WS_OP_TEXT: Exit(wtText);
    WS_OP_BINARY: Exit(wtBinary);
  else
    Exit(wtUnknown);
  end;
end;

procedure TWebSocketParser.TriggerCommand(const AOpCode: Byte;
  const AData: TBytes);
begin
  if Assigned(FOnCommand) then
    FOnCommand(AOpCode, AData);
end;

procedure TWebSocketParser.TriggerFailed(const ACode: Word);
begin
  // 실패는 한 번만 알린다. 이후 Decode 는 입력을 버린다.
  if FFailed then
  begin
    Exit;
  end;
  FFailed := True;
  FFailCode := ACode;
  FWsMessageBody := nil;
  FWsMessageBodyLen := 0;

  if Assigned(FWsOnFailed) then
    FWsOnFailed();
end;

procedure TWebSocketParser._EnsureBodyCapacity(const ANeed: NativeInt);
var
  LNewCap: NativeInt;
begin
  if (Length(FWsMessageBody) >= ANeed) then
  begin
    Exit;
  end;

  // 기하 grow — 조각이 N 번 들어와도 SetLength 는 log N 회. 정확한 길이로 매번 키우면 누적분 Move 가 O(n²) 이다.
  LNewCap := Length(FWsMessageBody) * 2;
  if (LNewCap < ANeed) then
  begin
    LNewCap := ANeed;
  end;
  if (LNewCap > FMaxMessageSize) then
  begin
    LNewCap := FMaxMessageSize;
  end;
  if (LNewCap < ANeed) then
  begin
    LNewCap := ANeed;
  end;
  SetLength(FWsMessageBody, LNewCap);
end;

procedure TWebSocketParser.TriggerMessage(const AType: TWsMessageType;
  const AData: TBytes);
begin
  if Assigned(FOnMessage) then
    FOnMessage(AType, AData);
end;

procedure TWebSocketParser._ResetFrameHeader;
begin
  FWsFrameState := wsHeader;
  FWsFrameHeaderLen := 0;
  FWsMaskKeyShift := 0;
end;

procedure TWebSocketParser._ResetRequest;
begin
  FWsFrameState := wsHeader;
  FWsFrameHeaderLen := 0;
  FWsMessageBody := nil;
  FWsMessageBodyLen := 0;
  FWsControlBody := nil;
  FWsControlBodyLen := 0;
  FWsHeaderSize := 0;
  FWsMaskKeyShift := 0;
  FWsFragmented := False;
  FWsIsControlFrame := False;
  FWsMsgCompressed := False;
end;

procedure TWebSocketParser._UnmaskCopy(ADst, ASrc: PByte; ACount: Integer);
var
  I: Integer;
begin
  // 마스크 미사용(클라이언트 수신)이면 단순 복사
  if not FWsMask then
  begin
    Move(ASrc^, ADst^, ACount);
    Exit;
  end;

  // 4바이트 회전 마스크: 정렬 전까지 바이트 단위 -> 4바이트 워드 단위 -> 잔여 바이트
  I := 0;
  while (FWsMaskKeyShift <> 0) and (I < ACount) do
  begin
    ADst[I] := ASrc[I] xor PByte(@FWsMaskKey)[FWsMaskKeyShift];
    FWsMaskKeyShift := (FWsMaskKeyShift + 1) and 3;
    Inc(I);
  end;

  while (I + 4 <= ACount) do
  begin
    PCardinal(@ADst[I])^ := PCardinal(@ASrc[I])^ xor FWsMaskKey;
    Inc(I, 4);
  end;

  while (I < ACount) do
  begin
    ADst[I] := ASrc[I] xor PByte(@FWsMaskKey)[FWsMaskKeyShift];
    FWsMaskKeyShift := (FWsMaskKeyShift + 1) and 3;
    Inc(I);
  end;
end;

class function TWebSocketParser._IsValidUtf8(const AData: TBytes): Boolean;
var
  I, L: NativeInt;
  B: Byte;
  LExtra: Integer;
  LCp: Cardinal;
  LMin: Cardinal;
begin
  I := 0;
  L := Length(AData);
  while (I < L) do
  begin
    B := AData[I];

    if (B < $80) then
    begin
      // ASCII 단일 바이트
      Inc(I);
      Continue;
    end
    else if ((B shr 5) = $06) then        // 110xxxxx -> 2바이트
    begin
      LExtra := 1; LCp := B and $1F; LMin := $80;
    end
    else if ((B shr 4) = $0E) then        // 1110xxxx -> 3바이트
    begin
      LExtra := 2; LCp := B and $0F; LMin := $800;
    end
    else if ((B shr 3) = $1E) then        // 11110xxx -> 4바이트
    begin
      LExtra := 3; LCp := B and $07; LMin := $10000;
    end
    else
      Exit(False);                        // 잘못된 선두 바이트

    Inc(I);
    while (LExtra > 0) do
    begin
      if (I >= L) then Exit(False);       // 잘린 시퀀스
      B := AData[I];
      if ((B shr 6) <> $02) then Exit(False); // 10xxxxxx 가 아님
      LCp := (LCp shl 6) or (B and $3F);
      Inc(I);
      Dec(LExtra);
    end;

    // overlong 인코딩 / 범위 초과 / 서로게이트 거부
    if (LCp < LMin) then Exit(False);
    if (LCp > $10FFFF) then Exit(False);
    if (LCp >= $D800) and (LCp <= $DFFF) then Exit(False);
  end;

  Result := True;
end;

end.
