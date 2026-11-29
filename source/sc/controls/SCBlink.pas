/// <summary>
///   전역 블링킹 매니저. 등록된 ISCBlinkable 컨트롤에 타이머 기반 깜빡임을 브로드캐스팅합니다.
/// </summary>
unit SCBlink;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections;
{$ENDREGION}

type
  /// <summary>
  ///   블링킹 대상 컨트롤이 구현하는 인터페이스.
  /// </summary>
  ISCBlinkable = interface
    ['{A3E7F1D2-8B4C-4E5A-9D6F-1C2A3B4D5E6F}']
    /// <summary>
    ///   블링킹 틱. AVisible=True이면 표시, False이면 숨김.
    /// </summary>
    procedure BlinkTick(AVisible: Boolean);
  end;

  /// <summary>
  ///   전역 블링킹 매니저. 싱글톤.
  /// </summary>
  TSCBlinkManager = class
  strict private
    class var FInstance: TSCBlinkManager;

    class constructor Create;
    class destructor Destroy;
  private
    FBlinkOn: Boolean;
    FItems: TList<ISCBlinkable>;
    FInterval: Integer;
    FTimerHandle: NativeUInt;

    procedure StartTimer;
    procedure StopTimer;
    procedure DoTick;
    procedure SetInterval(AValue: Integer);
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>
    ///   블링킹 대상을 등록합니다. 첫 등록 시 타이머가 시작됩니다.
    /// </summary>
    procedure Register(const AItem: ISCBlinkable);
    /// <summary>
    ///   블링킹 대상을 해제합니다. 등록된 항목이 없으면 타이머가 중지됩니다.
    /// </summary>
    procedure Unregister(const AItem: ISCBlinkable);
    /// <summary>
    ///   등록 여부를 확인합니다.
    /// </summary>
    function IsRegistered(const AItem: ISCBlinkable): Boolean;

    /// <summary>
    ///   블링킹 간격 (밀리초). 기본 500ms. 250 보다 짧으면 250 으로 둔다.
    /// </summary>
    /// <remarks>
    ///   주의: 하한은 광과민성 때문이다 — 0 이하를 받으면 SetTimer 가 약 10ms 로 올려 초당 50번 번쩍였다.
    ///   돌고 있는 타이머에도 바로 적용된다.
    /// </remarks>
    property Interval: Integer read FInterval write SetInterval;

    /// <summary>컨트롤의 깜빡임을 관리하는 전역 매니저를 반환합니다.</summary>
    class property Instance: TSCBlinkManager read FInstance;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  Winapi.Messages;
{$ENDREGION}

var
  GBlinkManager: TSCBlinkManager;

procedure BlinkTimerProc(AWnd: HWND; AMsg: UINT; AIdEvent: UINT_PTR; ATick: DWORD); stdcall;
begin
  if GBlinkManager <> nil then
    GBlinkManager.DoTick;
end;

{$REGION 'TSCBlinkManager'}

class constructor TSCBlinkManager.Create;
begin
  FInstance := TSCBlinkManager.Create;
end;

class destructor TSCBlinkManager.Destroy;
begin
  FreeAndNil(FInstance);
end;

constructor TSCBlinkManager.Create;
begin
  inherited;

  FItems := TList<ISCBlinkable>.Create;
  FInterval := 500;
  FBlinkOn := True;
  GBlinkManager := Self;
end;

destructor TSCBlinkManager.Destroy;
begin
  StopTimer;
  FItems.Free;
  GBlinkManager := nil;

  inherited;
end;

procedure TSCBlinkManager.Register(const AItem: ISCBlinkable);
begin
  if FItems.Contains(AItem) then
    Exit;

  FItems.Add(AItem);
  if FItems.Count = 1 then
    StartTimer;
end;

procedure TSCBlinkManager.Unregister(const AItem: ISCBlinkable);
begin
  FItems.Remove(AItem);
  { 해제 시 표시 상태로 복원 }
  AItem.BlinkTick(True);
  if FItems.Count = 0 then
    StopTimer;
end;

function TSCBlinkManager.IsRegistered(const AItem: ISCBlinkable): Boolean;
begin
  Result := FItems.Contains(AItem);
end;

procedure TSCBlinkManager.SetInterval(AValue: Integer);
begin
  if AValue < 250 then
  begin
    AValue := 250;
  end;

  if FInterval = AValue then
  begin
    Exit;
  end;

  FInterval := AValue;

  // 같은 id 로 다시 걸면 간격만 바뀐다 — 등록된 항목이 모두 빠질 때까지 옛 간격으로 돌지 않게.
  if FTimerHandle <> 0 then
  begin
    SetTimer(0, FTimerHandle, FInterval, @BlinkTimerProc);
  end;
end;

procedure TSCBlinkManager.StartTimer;
begin
  if FTimerHandle <> 0 then
    Exit;

  FBlinkOn := True;
  FTimerHandle := SetTimer(0, 0, FInterval, @BlinkTimerProc);
end;

procedure TSCBlinkManager.StopTimer;
begin
  if FTimerHandle = 0 then
  begin
    Exit;
  end;

  KillTimer(0, FTimerHandle);
  FTimerHandle := 0;
end;

procedure TSCBlinkManager.DoTick;
begin
  FBlinkOn := not FBlinkOn;

  { 스냅샷(인터페이스라 RC로 생존)으로 순회 — BlinkTick 중 항목이 Unregister 되어도 라이브 리스트의
    인덱스가 밀려 스킵/중복 발생하는 것을 막고, 매 항목 직전 아직 등록돼 있는지 재확인한다. }
  var LSnapshot := FItems.ToArray;
  for var LItem in LSnapshot do
  begin
    if FItems.IndexOf(LItem) < 0 then
      Continue;

    try
      LItem.BlinkTick(FBlinkOn);
    except
      on E: Exception do
        { 일시적 실패로 컨트롤을 영구 등록 해제하지 않는다 — ODS 로 진단만. }
        OutputDebugString(PChar('[SCBlink] BlinkTick ERR: ' + E.Message));
    end;
  end;

  { 모든 항목이 Unregister 되어 비면 타이머를 멈춘다 — 빈 리스트 위에서
    타이머가 무한히 발화하는 것을 방지. }
  if FItems.Count = 0 then
    StopTimer;
end;

{$ENDREGION}

end.
