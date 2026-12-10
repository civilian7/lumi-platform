{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Copyright (c) 2017 WiNDDRiVER(soulawing@gmail.com)                     }
{                                                                              }
{       Homepage: https://github.com/winddriver/Delphi-Cross-Socket            }
{                                                                              }
{******************************************************************************}
unit Net.WebSocketModule;

{
  WebSocket 모듈 시스템(HTTP 모듈 Net.HttpModule 과 대칭).

  - IWebSocketModule.Install(wsserver) 안에서 모듈이 자신의 WS 핸들러(OnOpen/OnMessage/
    OnClose)를 등록한다.
  - TWebSocketModules 레지스트리에 unit initialization 에서 셀프 등록 → 앱은
    TWebSocketModules.InstallAll(wsserver) 한 번이면 끝(개별 wiring 없음).
  - WS 서버 이벤트는 전역(모든 연결 공통)이므로, 여러 모듈이 섞이지 않도록
    TWsEndpointModule(경로 스코프)을 제공한다. 핸드셰이크 경로(AConnection.Path)가
    엔드포인트 경로와 일치하는 연결만 콜백으로 디스패치한다.
}

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  System.Generics.Defaults,

  Net.WebSocketParser,
  Net.WebSocketServer;
{$ENDREGION}

type
  /// <summary>
  ///   WebSocket 모듈: WS 핸들러 묶음을 서버에 스스로 설치한다.
  /// </summary>
  IWebSocketModule = interface
  ['{8C3D1F2A-7B6E-4A1C-9D5E-1F2A3B4C5D6E}']
    /// <summary>모듈 이름. 기본 구현은 클래스 이름이다.</summary>
    function  GetName: string;
    /// <summary>설치 순서. 작을수록 먼저 설치된다(기본 100).</summary>
    function  GetPriority: Integer;
    /// <summary>서버에 이 모듈의 WS 핸들러를 설치한다.</summary>
    procedure Install(const AServer: IWebSocketServer);

    /// <summary>모듈 이름(진단/열거용)</summary>
    property Name: string read GetName;
    /// <summary>설치 순서. 작을수록 먼저 설치된다.</summary>
    property Priority: Integer read GetPriority;
  end;

  /// <summary>WS 모듈 인스턴스를 생성하는 팩토리(레지스트리 셀프 등록에 사용).</summary>
  TWebSocketModuleFactory = reference to function: IWebSocketModule;

  /// <summary>WS 모듈 편의 베이스. Name/Priority 기본값 제공, Install 만 구현.</summary>
  TWebSocketModule = class abstract(TInterfacedObject, IWebSocketModule)
  protected
    function  GetName: string; virtual;
    function  GetPriority: Integer; virtual;
    procedure Install(const AServer: IWebSocketServer); virtual; abstract;
  end;

  /// <summary>
  ///   경로 스코프 WebSocket 엔드포인트 모듈. 지정 경로로 핸드셰이크한 연결의
  ///   OnOpen/OnMessage/OnClose 만 콜백으로 디스패치한다(전역 이벤트 충돌 방지).
  /// </summary>
  TWsEndpointModule = class(TWebSocketModule)
  private
    FName: string;
    FPriority: Integer;
    FPath: string;
    FOnOpen: TWsServerOnOpen;
    FOnMessage: TWsServerOnMessage;
    FOnClose: TWsServerOnClose;
  protected
    function  GetName: string; override;
    function  GetPriority: Integer; override;
    procedure Install(const AServer: IWebSocketServer); override;
  public
    /// <summary>경로 스코프 엔드포인트 모듈 생성</summary>
    /// <param name="APath">핸드셰이크 경로(정확 일치)</param>
    /// <param name="AOnMessage">메시지 수신 콜백</param>
    /// <param name="AOnOpen">연결 콜백(선택)</param>
    /// <param name="AOnClose">닫힘 콜백(선택)</param>
    /// <param name="APriority">설치 순서</param>
    constructor Create(const APath: string; const AOnMessage: TWsServerOnMessage;
      const AOnOpen: TWsServerOnOpen = nil; const AOnClose: TWsServerOnClose = nil;
      const APriority: Integer = 100);
  end;

  /// <summary>
  ///   WebSocket 모듈 레지스트리. 모듈을 셀프 등록하고 서버에 일괄 설치한다.
  /// </summary>
  TWebSocketModules = class
  strict private
    class var FFactories: TList<TWebSocketModuleFactory>;
    class var FLock: TCriticalSection;
    class constructor Create;
    class destructor Destroy;
  public
    /// <summary>모듈 팩토리를 등록한다(보통 unit initialization 에서 호출).</summary>
    class procedure RegisterModule(const AFactory: TWebSocketModuleFactory); static;
    /// <summary>등록된 모든 모듈을 Priority 순으로 서버에 설치한다.</summary>
    class procedure InstallAll(const AServer: IWebSocketServer); static;
    /// <summary>등록된 모듈 팩토리 개수.</summary>
    class function Count: Integer; static;
    /// <summary>등록을 모두 비운다(주로 테스트용).</summary>
    class procedure Clear; static;
  end;

/// <summary>단일 WS 모듈을 서버에 설치하는 헬퍼.</summary>
procedure InstallWsModule(const AServer: IWebSocketServer; const AModule: IWebSocketModule);

/// <summary>경로 스코프 WebSocket 엔드포인트 모듈 팩토리.</summary>
function WebSocketEndpoint(const APath: string; const AOnMessage: TWsServerOnMessage;
  const AOnOpen: TWsServerOnOpen = nil; const AOnClose: TWsServerOnClose = nil;
  const APriority: Integer = 100): IWebSocketModule;

implementation

{ TWebSocketModule }

function TWebSocketModule.GetName: string;
begin
  Result := ClassName;
end;

function TWebSocketModule.GetPriority: Integer;
begin
  Result := 100;
end;

{ TWsEndpointModule }

constructor TWsEndpointModule.Create(const APath: string; const AOnMessage: TWsServerOnMessage;
  const AOnOpen: TWsServerOnOpen; const AOnClose: TWsServerOnClose; const APriority: Integer);
begin
  inherited Create;

  FName := 'WsEndpoint(' + APath + ')';
  FPriority := APriority;
  FPath := APath;
  FOnOpen := AOnOpen;
  FOnMessage := AOnMessage;
  FOnClose := AOnClose;
end;

function TWsEndpointModule.GetName: string;
begin
  Result := FName;
end;

function TWsEndpointModule.GetPriority: Integer;
begin
  Result := FPriority;
end;

procedure TWsEndpointModule.Install(const AServer: IWebSocketServer);
begin
  // 필드를 지역변수로 복사해 클로저가 콜백을 직접 캡처하게 한다(모듈 수명과 무관).
  var LPath := FPath;

  if Assigned(FOnOpen) then
  begin
    var LOnOpen := FOnOpen;
    AServer.OnOpen(
      procedure(const AConnection: IWebSocketConnection)
      begin
        if (AConnection.Path = LPath) then
          LOnOpen(AConnection);
      end);
  end;

  if Assigned(FOnMessage) then
  begin
    var LOnMessage := FOnMessage;
    AServer.OnMessage(
      procedure(const AConnection: IWebSocketConnection;
        const ARequestType: TWsMessageType; const ARequestData: TBytes)
      begin
        if (AConnection.Path = LPath) then
          LOnMessage(AConnection, ARequestType, ARequestData);
      end);
  end;

  if Assigned(FOnClose) then
  begin
    var LOnClose := FOnClose;
    AServer.OnClose(
      procedure(const AConnection: IWebSocketConnection)
      begin
        if (AConnection.Path = LPath) then
          LOnClose(AConnection);
      end);
  end;
end;

{ TWebSocketModules }

class constructor TWebSocketModules.Create;
begin
  FFactories := TList<TWebSocketModuleFactory>.Create;
  FLock := TCriticalSection.Create;
end;

class destructor TWebSocketModules.Destroy;
begin
  FreeAndNil(FFactories);
  FreeAndNil(FLock);
end;

class procedure TWebSocketModules.RegisterModule(const AFactory: TWebSocketModuleFactory);
begin
  if not Assigned(AFactory) then Exit;

  FLock.Enter;
  try
    FFactories.Add(AFactory);
  finally
    FLock.Leave;
  end;
end;

class procedure TWebSocketModules.InstallAll(const AServer: IWebSocketServer);
var
  LFactories: TArray<TWebSocketModuleFactory>;
  LModules: TList<IWebSocketModule>;
  LFactory: TWebSocketModuleFactory;
  LModule: IWebSocketModule;
begin
  FLock.Enter;
  try
    LFactories := FFactories.ToArray;
  finally
    FLock.Leave;
  end;

  LModules := TList<IWebSocketModule>.Create;
  try
    for LFactory in LFactories do
    begin
      LModule := LFactory();
      if Assigned(LModule) then
        LModules.Add(LModule);
    end;

    LModules.Sort(TComparer<IWebSocketModule>.Construct(
      function(const L, R: IWebSocketModule): Integer
      begin
        Result := L.Priority - R.Priority;
      end));

    for LModule in LModules do
      LModule.Install(AServer);
  finally
    LModules.Free;
  end;
end;

class function TWebSocketModules.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FFactories.Count;
  finally
    FLock.Leave;
  end;
end;

class procedure TWebSocketModules.Clear;
begin
  FLock.Enter;
  try
    FFactories.Clear;
  finally
    FLock.Leave;
  end;
end;

{ 헬퍼/팩토리 }

procedure InstallWsModule(const AServer: IWebSocketServer; const AModule: IWebSocketModule);
begin
  if Assigned(AModule) then
    AModule.Install(AServer);
end;

function WebSocketEndpoint(const APath: string; const AOnMessage: TWsServerOnMessage;
  const AOnOpen: TWsServerOnOpen; const AOnClose: TWsServerOnClose;
  const APriority: Integer): IWebSocketModule;
begin
  Result := TWsEndpointModule.Create(APath, AOnMessage, AOnOpen, AOnClose, APriority);
end;

end.
