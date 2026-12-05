/// <summary>
///   TSCPersistent — 변경 알림을 지원하는 TPersistent 베이스 클래스
/// </summary>
unit System.Persistent;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

type
  /// <summary>
  ///   변경 알림을 제공하는 TPersistent 확장 베이스
  /// </summary>
  TSCPersistent = class(TPersistent)
  private
    FUpdateCount: Integer;
    { 일괄 변경 중에 Changed 가 불렸는지 — 없었으면 EndUpdate 가 알리지 않는다. }
    FChangedPending: Boolean;

    FOnChanged: TNotifyEvent;
  protected
    /// <summary>
    ///   변경 알림을 발동합니다. BeginUpdate 중이면 지연됩니다.
    /// </summary>
    procedure Changed; virtual;
  public
    /// <summary>
    ///   일괄 변경을 시작합니다. EndUpdate 호출 시까지 Changed 지연.
    /// </summary>
    procedure BeginUpdate; virtual;
    /// <summary>
    ///   일괄 변경을 종료하고 Changed를 발동합니다.
    /// </summary>
    procedure EndUpdate; virtual;

    /// <summary>
    ///   변경 시 호출되는 이벤트
    /// </summary>
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
  end;

implementation

{$REGION 'TSCPersistent'}
procedure TSCPersistent.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TSCPersistent.Changed;
begin
  if FUpdateCount > 0 then
  begin
    FChangedPending := True;
    Exit;
  end;

  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TSCPersistent.EndUpdate;
begin
  { 균형이 깨져도 음수로 내려가지 않도록 방어 — 짝 없는 EndUpdate 는 아무것도 알리지 않는다. }
  if FUpdateCount = 0 then
    Exit;

  Dec(FUpdateCount);

  { 주의: 묶는 동안 실제로 바뀐 것이 있을 때만 알린다 — 바뀐 것 없는 Begin/End 짝에도 알리면 쓸데없는 다시 그리기·
    다시 읽기와 「수정됨」 표시가 생겼다. }
  if (FUpdateCount = 0) and FChangedPending then
  begin
    FChangedPending := False;
    Changed;
  end;
end;
{$ENDREGION}

end.
