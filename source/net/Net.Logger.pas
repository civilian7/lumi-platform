{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Cross-Socket 로깅 어댑터 — 기존 System.Log(TLog) 허브에 합류시키는 얇은 계층  }
{                                                                              }
{******************************************************************************}
unit Net.Logger;

{
  설계 개요
  =========
  로그 허브는 기존 System.Log 의 TLog 싱글톤 하나로 단일화한다.
    - 레벨 필터        : TLog.Instance.Level (이 레벨 이상만 기록)
    - 파일 sink(내장)  : TLog.Instance.LogDir := 'logs' (yyyymmdd.log)
    - 추가 sink(N개)   : TLog.Instance.Subscribe(handler) 로 fan-out
  이 유닛은 두 가지만 더한다(그래서 "얇은 어댑터"):
    1) TConsoleLogSink         : 콘솔 출력 sink(레벨별 색상). Subscribe 로 등록.
    2) 소켓 코어 → TLog 브릿지 : Net.Socket.Base 의 _Log/_LogLastOsError
       진단을 TLog 로 흘려보낸다.
  한 번에 켜려면 SetupLogging 하나면 콘솔+파일+소켓통합이 전부 동작한다.

  "콘솔로거, 파일로거를 추가하면 둘 다 동작" 패턴:
    TLog.Instance.LogDir := 'logs';            // 파일 sink ON(내장)
    TLog.Instance.Subscribe(GSink.OnLog);      // 콘솔 sink ON
    // 같은 한 줄 로그가 파일과 콘솔 양쪽으로 fan-out, 레벨은 TLog.Level 로 일괄 필터
}

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.SyncObjs,

  System.Log,
  Net.Socket.Base;
{$ENDREGION}

type
  /// <summary>
  ///   콘솔 출력 로그 sink. TLog 의 구독자(TLogEntryEvent)로 등록해 사용한다.
  ///   예) TLog.Instance.Subscribe(GConsoleSink.OnLog);
  ///   TLog 는 구독자를 락 밖에서(여러 IO 스레드 동시) 호출할 수 있으므로
  ///   내부에서 직렬화한다(콘솔 출력/색상 경합 방지).
  /// </summary>
  TConsoleLogSink = class
  strict private
    FLock: TCriticalSection;
    FMinLevel: TLogLevel;
    FUseColor: Boolean;
  public
    constructor Create(const AMinLevel: TLogLevel = llTrace; const AUseColor: Boolean = True);
    destructor Destroy; override;

    /// <summary>TLogEntryEvent 시그니처. TLog.Instance.Subscribe 에 전달한다.</summary>
    /// <param name="AEntry">TLog 가 통지하는 로그 항목</param>
    procedure OnLog(const AEntry: TLogEntry);

    /// <summary>이 레벨 미만은 콘솔에 출력하지 않는다(TLog.Level 과 별개의 sink 단위 필터).</summary>
    property MinLevel: TLogLevel read FMinLevel write FMinLevel;
    /// <summary>레벨별 색상 사용 여부</summary>
    property UseColor: Boolean read FUseColor write FUseColor;
  end;

/// <summary>
///   콘솔/파일/소켓코어 로그를 한 번에 구성한다(전부 TLog 허브로 합류).
/// </summary>
/// <param name="ALogDir">비어있지 않으면 TLog 파일 sink 활성(yyyymmdd.log)</param>
/// <param name="AConsole">콘솔 sink 추가 여부</param>
/// <param name="AMinLevel">TLog.Level(이 레벨 이상만 기록)</param>
/// <param name="ABridgeSocket">Cross-Socket 코어 진단을 TLog 로 브릿지할지 여부</param>
procedure SetupLogging(const ALogDir: string = '';
  const AConsole: Boolean = True;
  const AMinLevel: TLogLevel = llInfo;
  const ABridgeSocket: Boolean = True);

/// <summary>
///   Cross-Socket 코어 진단(_Log/_LogLastOsError)을 TLog 로 흘려보낸다.
///   콘솔/파일 sink 구성과 무관하게 단독 호출 가능. SocketLogEnabled 도 함께 켠다.
/// </summary>
/// <param name="ATag">TLog 에 기록될 분류 태그</param>
procedure InstallSocketLogBridge(const ATag: string = 'CrossSocket');

/// <summary>소켓 브릿지를 해제한다(_Logger := nil).</summary>
procedure UninstallSocketLogBridge;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows;
{$ENDREGION}

const
  // 레벨별 콘솔 텍스트 색상(SetConsoleTextAttribute 용 wAttributes)
  CLevelColor: array[TLogLevel] of Word = (
    FOREGROUND_INTENSITY,                                          // llTrace  : 진회색
    FOREGROUND_BLUE or FOREGROUND_GREEN or FOREGROUND_INTENSITY,   // llDebug  : 밝은 청록
    FOREGROUND_RED or FOREGROUND_GREEN or FOREGROUND_BLUE,         // llInfo   : 기본 흰색
    FOREGROUND_RED or FOREGROUND_GREEN or FOREGROUND_INTENSITY,    // llWarning: 노랑
    FOREGROUND_RED or FOREGROUND_INTENSITY,                        // llError  : 밝은 빨강
    FOREGROUND_RED or FOREGROUND_BLUE or FOREGROUND_INTENSITY      // llFatal  : 자홍
  );

var
  GConsoleSink: TConsoleLogSink = nil;

{$REGION 'Standalone'}
procedure InstallSocketLogBridge(const ATag: string);
var
  LTag: string;
begin
  SocketLogEnabled := True;
  LTag := ATag;   // 클로저 캡처용(인라인 변수는 캡처 불가) → var 블록 선언

  _SetLogger(
    procedure(const S: string)
    begin
      // 소켓 콜백은 레벨이 없다. OS 에러 메시지는 'System Error' 텍스트를 포함하므로
      // 그것만 llError 로 승격하고, 나머지 일반 진단은 llDebug 로 둔다.
      var LLevel := llDebug;
      if S.Contains('System Error') then
        LLevel := llError;

      TLog.Instance.Log(S, LLevel, LTag);
    end);
end;

procedure UninstallSocketLogBridge;
begin
  _SetLogger(nil);
end;

procedure SetupLogging(const ALogDir: string; const AConsole: Boolean; const AMinLevel: TLogLevel; const ABridgeSocket: Boolean);
begin
  TLog.Instance.Level := AMinLevel;

  if (ALogDir <> '') then
    TLog.Instance.LogDir := ALogDir;   // 내장 파일 sink ON

  if AConsole and (GConsoleSink = nil) then
  begin
    GConsoleSink := TConsoleLogSink.Create(llTrace, True);
    TLog.Instance.Subscribe(GConsoleSink.OnLog);
  end;

  if ABridgeSocket then
    InstallSocketLogBridge;
end;
{$ENDREGION}

{$REGION 'TConsoleLogSink'}
constructor TConsoleLogSink.Create(const AMinLevel: TLogLevel; const AUseColor: Boolean);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FMinLevel := AMinLevel;
  FUseColor := AUseColor;
end;

destructor TConsoleLogSink.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TConsoleLogSink.OnLog(const AEntry: TLogEntry);
begin
  if (AEntry.Level < FMinLevel) then
    Exit;

  // TLog.Clear 가 구독자에게 보내는 클리어 알림은 콘솔에서 무시
  if SameText(AEntry.Text, '__CLEAR__') then
    Exit;

  var LLine := Format('[%s] %-5s [%s] %s', [
    FormatDateTime('hh:nn:ss.zzz', AEntry.Timestamp),
    AEntry.Level.ToString,
    AEntry.Tag,
    AEntry.Text]);

  FLock.Enter;
  try
    var LStd := GetStdHandle(STD_OUTPUT_HANDLE);
    var LBufInfo: TConsoleScreenBufferInfo;
    // 실제 콘솔이면 True. 파이프/파일로 리다이렉트되면 실패 → 색상·WriteConsoleW 생략.
    var LIsConsole := GetConsoleScreenBufferInfo(LStd, LBufInfo);

    if FUseColor and LIsConsole then
      SetConsoleTextAttribute(LStd, CLevelColor[AEntry.Level]);
    try
      // WriteConsoleW 는 UTF-16 을 콘솔로 직접 출력 → 콘솔 코드페이지와 무관하게 한글 정상.
      // 리다이렉트 환경에서는 실패하므로 표준 Writeln 으로 폴백한다.
      var LOut := LLine + sLineBreak;
      var LWritten: Cardinal := 0;
      if not (LIsConsole and WriteConsoleW(LStd, PChar(LOut), Length(LOut), LWritten, nil)) then
        Writeln(LLine);
    finally
      if FUseColor and LIsConsole then
        SetConsoleTextAttribute(LStd, LBufInfo.wAttributes);   // 원래 색 복원
    end;
  finally
    FLock.Leave;
  end;
end;
{$ENDREGION}

initialization

finalization
  // 소켓 로그 브리지를 먼저 해제 — 살아있으면 finalization 중 TLog 호출 시 dangling 가능.
  try
    UninstallSocketLogBridge;
  except
  end;

  if (GConsoleSink <> nil) then
  begin
    if (TLog.Instance <> nil) then
      TLog.Instance.Unsubscribe(GConsoleSink.OnLog);

    FreeAndNil(GConsoleSink);
  end;

end.
