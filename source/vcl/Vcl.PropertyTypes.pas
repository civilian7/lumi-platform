/// <summary>
///   TProperty — 컴포넌트의 그룹 프로퍼티(서브객체, 예: Border/Title/Description)용 베이스.
///   변경 알림·배치(BeginUpdate/EndUpdate·OnChanged)에 더해 다음을 준다:
///   (1) Owner 역참조 + GetOwner override — Object Inspector 그룹핑/스트리밍 문맥과
///       서브객체→소유 컨트롤 접근을 제공한다.
///   (2) 변경 종류(kind) — 색/표시 변경(pcRepaint)과 크기/폰트 변경(pcRelayout)을 구분해
///       소유 컨트롤이 재도색만 할지 재레이아웃까지 할지 판단할 수 있게 한다. 별도 이벤트를
///       신설하지 않고 OnChanged 를 그대로 쓰되, 소유 컨트롤 핸들러가
///       LastChange 를 읽어 종류를 판별한다(TBorder 등 기존 OnChange 계약과 충돌 없음).
///   (3) DPI 스케일 훅(ChangeScale) + ScaleValue — 96DPI 논리값 픽셀 프로퍼티를 소유 컨트롤의
///       ChangeScale 에서 일괄 스케일할 수 있게 한다.
///   테마 색 해석(clNone→Theme)은 core 레이어라 여기 두지 않는다(controls 의 Paint 에서 처리).
/// </summary>
unit Vcl.PropertyTypes;

interface

{$REGION 'uses'}
uses
  System.Classes;
{$ENDREGION}

type
  /// <summary>서브객체 변경이 소유 컨트롤에 요구하는 갱신 종류.</summary>
  TPropertyChange = (
    pcRepaint,    // 색·표시 등 — 재도색만
    pcRelayout    // 크기·폰트·표시 여부 등 — 부모 레이아웃 재계산까지
  );

  /// <summary>
  ///   변경 알림·Owner·DPI 훅을 제공하는 그룹 프로퍼티 베이스.
  /// </summary>
  TProperty = class(TPersistent)
  strict private
    FLastChange: TPropertyChange;
    FOwner: TPersistent;
    FUpdateCount: Integer;
    { 일괄 변경 중에 Changed 가 불렸는지 — 없었으면 EndUpdate 가 알리지 않는다. }
    FChangedPending: Boolean;
    FOnChanged: TNotifyEvent;
  protected
    /// <summary>변경 알림을 발동합니다. BeginUpdate 중이면 지연됩니다.</summary>
    procedure Changed; virtual;
    /// <summary>OI/스트리밍 문맥용 소유자. 생성자에서 받은 AOwner 를 반환한다.</summary>
    function  GetOwner: TPersistent; override;
    /// <summary>96DPI 논리값을 현재 배율로 스케일한다(D=0 이면 원값 반환).</summary>
    function  ScaleValue(AValue, M, D: Integer): Integer;
  public
    /// <summary>소유자(서브객체가 속한 컨트롤/부모 프로퍼티)를 받아 생성한다.</summary>
    /// <param name="AOwner">소유자. nil 허용(디자인타임 문맥 없이 생성 가능).</param>
    constructor Create(AOwner: TPersistent = nil); reintroduce;

    /// <summary>변경 종류를 기록하고 알림을 발생시킨다(배치 중이면 지연). 소유 컨트롤 핸들러는
    ///   LastChange 로 재도색/재레이아웃을 판단한다.</summary>
    /// <param name="AKind">이 변경이 요구하는 갱신 종류.</param>
    procedure Change(AKind: TPropertyChange);
    /// <summary>DPI 변경 시 소유 컨트롤의 ChangeScale 에서 호출된다. 픽셀 값을 보관하는
    ///   서브클래스가 오버라이드하여 ScaleValue 로 재계산한다. 기본 구현은 무동작.</summary>
    procedure ChangeScale(M, D: Integer); virtual;
    /// <summary>일괄 변경을 시작합니다. EndUpdate 호출 시까지 Changed 지연.</summary>
    procedure BeginUpdate; virtual;
    /// <summary>일괄 변경을 종료하고, 그동안 바뀐 것이 있으면 Changed 를 발동합니다.</summary>
    procedure EndUpdate; virtual;

    /// <summary>가장 최근 Change 로 기록된 갱신 종류. 소유 컨트롤 OnChanged 핸들러가 읽는다.</summary>
    property LastChange: TPropertyChange read FLastChange;
    /// <summary>이 서브객체를 소유한 컨트롤/부모(생성자 AOwner).</summary>
    property Owner: TPersistent read FOwner;
    /// <summary>변경 시 호출되는 이벤트.</summary>
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
  end;

implementation

{$REGION 'TProperty'}

constructor TProperty.Create(AOwner: TPersistent);
begin
  inherited Create;

  FOwner := AOwner;
  FLastChange := pcRepaint;
end;

procedure TProperty.Change(AKind: TPropertyChange);
begin
  FLastChange := AKind;
  Changed;   // OnChanged 발화(배치 중이면 지연)
end;

procedure TProperty.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TProperty.Changed;
begin
  if FUpdateCount > 0 then
  begin
    FChangedPending := True;
    Exit;
  end;

  if Assigned(FOnChanged) then
  begin
    FOnChanged(Self);
  end;
end;

procedure TProperty.EndUpdate;
begin
  { 균형이 깨져도 음수로 내려가지 않도록 방어 — 짝 없는 EndUpdate 는 아무것도 알리지 않는다. }
  if FUpdateCount = 0 then
  begin
    Exit;
  end;

  Dec(FUpdateCount);

  { 주의: 묶는 동안 실제로 바뀐 것이 있을 때만 알린다 — 바뀐 것 없는 Begin/End 짝에도 알리면 쓸데없는 다시 그리기·
    다시 읽기와 「수정됨」 표시가 생겼다. }
  if (FUpdateCount = 0) and FChangedPending then
  begin
    FChangedPending := False;
    Changed;
  end;
end;

procedure TProperty.ChangeScale(M, D: Integer);
begin
  // 기본 무동작 — 픽셀 값을 보관하는 서브클래스가 오버라이드한다.
end;

function TProperty.GetOwner: TPersistent;
begin
  Result := FOwner;
end;

function TProperty.ScaleValue(AValue, M, D: Integer): Integer;
begin
  if D = 0 then
  begin
    Exit(AValue);
  end;

  Result := (AValue * M) div D;
end;

{$ENDREGION}

end.
