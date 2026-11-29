/// <summary>
///   <b>디자이너에 놓는</b> 애니메이션 컴포넌트.
/// </summary>
/// <remarks>
///   <para>코드로 부를 때는 <c>SCAnimate</c> 가 더 간단하다. 이 유닛은 폼 디자이너에서
///   대상과 프로퍼티를 지정해 두고 <c>Start</c> 만 부르고 싶을 때 쓴다.</para>
///
///   <para>주의: <b>FMX 처럼 컨트롤의 자식으로 붙이지 않는다.</b> VCL 의 컴포넌트 소유 관계는
///   폼 단위라, 컨트롤 아래에 컴포넌트를 매다는 것이 자연스럽지 않다. 대신 폼에 놓고
///   <see cref="TSCCustomAnimation.Target"/> 으로 대상을 가리킨다 — <c>TActionList</c>·
///   <c>TImageList</c> 와 같은 VCL 관용구다.</para>
///
///   <code>
///   FloatAnimation1.Target := Panel1;
///   FloatAnimation1.PropertyName := 'Opacity';
///   FloatAnimation1.StopValue := 0;
///   FloatAnimation1.Start;
///   </code>
/// </remarks>
unit SCAnimation;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.UITypes,
  SCColor,
  SCAnimTypes,
  SCAnimEngine;
{$ENDREGION}

type
  /// <summary>애니메이션 컴포넌트 공통 베이스.</summary>
  TSCCustomAnimation = class(TComponent)
  private
    FAutoReverse: Boolean;
    FDelay: Integer;
    FDuration: Integer;
    FEase: TSCEaseKind;
    FLoop: Boolean;
    FEnabled: Boolean;
    FHandle: TSCAnimHandle;
    { Start 를 부를 때마다 하나씩 는다 — 시작 도중 OnFinish 가 다시 시작했는지 가린다. }
    FStartSerial: Integer;
    FPropertyName: string;
    FTarget: TComponent;

    FOnFinish: TNotifyEvent;
    FOnStart: TNotifyEvent;

    procedure SetTarget(AValue: TComponent);
  protected
    /// <summary>실제 애니메이션을 건다. 파생이 값 종류에 맞게 구현한다.</summary>
    /// <returns>엔진 손잡이. 즉시 완료됐으면 0.</returns>
    function  DoStart: TSCAnimHandle; virtual; abstract;
    /// <summary>대상이 사라지면 참조를 끊는다.</summary>
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;

    property Handle: TSCAnimHandle read FHandle;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>애니메이션을 시작합니다.</summary>
    /// <remarks>
    ///   <see cref="Enabled"/> 가 False 이거나 대상·프로퍼티가 비어 있으면 아무 일도 하지 않습니다.
    ///   이미 돌고 있으면 <b>지금 값에서</b> 새로 시작합니다.
    /// </remarks>
    procedure Start;

    /// <summary>진행 중이면 멈춥니다(현재 모습 유지).</summary>
    procedure Stop;

    /// <summary>진행 중인지.</summary>
    function IsRunning: Boolean;
  protected
    /// <summary>이 컴포넌트의 설정을 엔진 옵션으로 옮긴다.</summary>
    function  BuildOptions: TSCAnimOptions;
  published
    /// <summary>끝나면 거꾸로 한 번 더 돌아옵니다. Loop 과 함께 쓰면 왕복을 되풀이합니다.</summary>
    property AutoReverse: Boolean read FAutoReverse write FAutoReverse default False;
    /// <summary>시작 전 대기(밀리초).</summary>
    property Delay: Integer read FDelay write FDelay default 0;
    /// <summary>
    ///   끝나면 처음부터 다시 — <b>스스로 멈추지 않습니다</b>(Stop 으로 끊어야 하고 OnFinish 도
    ///   발생하지 않습니다).
    /// </summary>
    property Loop: Boolean read FLoop write FLoop default False;
    /// <summary>진행 시간(밀리초).</summary>
    property Duration: Integer read FDuration write FDuration default 250;
    /// <summary>이징 곡선.</summary>
    property Ease: TSCEaseKind read FEase write FEase default ekOutCubic;
    /// <summary>False 면 <see cref="Start"/> 가 아무 일도 하지 않습니다.</summary>
    property Enabled: Boolean read FEnabled write FEnabled default True;
    /// <summary>움직일 프로퍼티 이름. 대상의 <c>published</c> 프로퍼티여야 합니다.</summary>
    property PropertyName: string read FPropertyName write FPropertyName;
    /// <summary>대상 컴포넌트. 파괴되면 참조가 끊기고 애니메이션도 멈춥니다.</summary>
    property Target: TComponent read FTarget write SetTarget;

    /// <summary>끝났을 때 발생합니다.</summary>
    property OnFinish: TNotifyEvent read FOnFinish write FOnFinish;
    /// <summary>시작할 때 발생합니다.</summary>
    property OnStart: TNotifyEvent read FOnStart write FOnStart;
  end;

  /// <summary>정수 프로퍼티 애니메이션(Left·Top·Width·Height 등).</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCIntAnimation = class(TSCCustomAnimation)
  private
    FStopValue: Integer;
  protected
    function DoStart: TSCAnimHandle; override;
  published
    /// <summary>목표값. 시작값은 <b>시작 시점의 현재값</b>입니다.</summary>
    property StopValue: Integer read FStopValue write FStopValue default 0;
  end;

  /// <summary>바이트 프로퍼티 애니메이션(<c>Opacity</c> 등).</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCByteAnimation = class(TSCCustomAnimation)
  private
    FStopValue: Byte;
  protected
    function DoStart: TSCAnimHandle; override;
  published
    /// <summary>목표값(0..255). 시작값은 시작 시점의 현재값입니다.</summary>
    property StopValue: Byte read FStopValue write FStopValue default 0;
  end;

  /// <summary>색 프로퍼티 애니메이션.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCColorAnimation = class(TSCCustomAnimation)
  private
    FStopValue: TColor;
  protected
    function DoStart: TSCAnimHandle; override;
  public
    /// <summary>목표 색을 선언한 기본값(clNone)으로 두고 만든다.</summary>
    /// <param name="AOwner">소유자.</param>
    /// <remarks>
    ///   주의: 기본값이 clNone 으로 선언돼 있어 그 값은 .dfm 에 쓰이지 않는다 — 생성자가 맞춰 두지 않으면 clNone 으로
    ///   정한 것이 읽을 때 0(검정)으로 돌아온다.
    /// </remarks>
    constructor Create(AOwner: TComponent); override;
  published
    /// <summary>목표 색. 시작색은 시작 시점의 현재값입니다.</summary>
    property StopValue: TColor read FStopValue write FStopValue default clNone;
  end;

  /// <summary>실수 프로퍼티 애니메이션.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCFloatAnimation = class(TSCCustomAnimation)
  private
    FStopValue: Single;
  protected
    function DoStart: TSCAnimHandle; override;
  published
    /// <summary>목표값. 시작값은 시작 시점의 현재값입니다.</summary>
    property StopValue: Single read FStopValue write FStopValue;
  end;

implementation

{$REGION 'uses'}
uses
  SCAnimate;
{$ENDREGION}

{$REGION 'TSCCustomAnimation'}

constructor TSCCustomAnimation.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FDuration := 250;
  FEase := ekOutCubic;
  FEnabled := True;
end;

destructor TSCCustomAnimation.Destroy;
begin
  Stop;

  inherited;
end;

procedure TSCCustomAnimation.SetTarget(AValue: TComponent);
begin
  if FTarget = AValue then
  begin
    Exit;
  end;

  { 이전 대상의 통지 구독을 끊고 새 대상을 구독한다. }
  if Assigned(FTarget) then
  begin
    FTarget.RemoveFreeNotification(Self);
  end;

  FTarget := AValue;

  if Assigned(FTarget) then
  begin
    FTarget.FreeNotification(Self);
  end;
end;

procedure TSCCustomAnimation.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);

  if (Operation = opRemove) and (AComponent = FTarget) then
  begin
    { 엔진도 스스로 취소하지만, 여기서 참조를 끊어 두어야 이후 Start 가 유령을 겨냥하지 않는다. }
    FTarget := nil;
    FHandle := 0;
  end;
end;

procedure TSCCustomAnimation.Start;
begin
  if not FEnabled or (FTarget = nil) or (FPropertyName = '') then
  begin
    Exit;
  end;

  Stop;

  if Assigned(FOnStart) then
  begin
    FOnStart(Self);
  end;

  { 주의: 애니메이션을 하지 않는 경우(길이 0·엔진 꺼짐·움직임 줄이기) 엔진은 DoStart 안에서 바로 끝을 알린다 — 그
    OnFinish 가 다시 Start 하면 안쪽이 받은 진짜 손잡이를 바깥의 0 이 덮어, Stop·해제로 멈출 수 없는 트랙이 남았다. }
  Inc(FStartSerial);
  var LSerial := FStartSerial;
  var LHandle := DoStart;
  if FStartSerial = LSerial then
  begin
    FHandle := LHandle;
  end;
end;

procedure TSCCustomAnimation.Stop;
begin
  if FHandle = 0 then
  begin
    Exit;
  end;

  TSCAnimEngine.Cancel(FHandle);
  FHandle := 0;
end;

function TSCCustomAnimation.IsRunning: Boolean;
begin
  { 주의: 대상 단위로 묻지 않는다 — 같은 대상·프로퍼티의 다른 애니메이션이 시작하며 이 트랙을 취소해도(콜백 없음)
    그쪽이 도는 동안 True 였다. }
  Result := TSCAnimEngine.IsActive(FHandle);
end;

function TSCCustomAnimation.BuildOptions: TSCAnimOptions;
begin
  Result := TSCAnimOptions.Default;
  Result.DelayMs := FDelay;
  Result.Loop := FLoop;
  Result.AutoReverse := FAutoReverse;
end;

{$ENDREGION}

{$REGION '값 종류별'}

function TSCIntAnimation.DoStart: TSCAnimHandle;
begin
  var LSelf := Self;
  Result := TSCAnimate.Int(Target, PropertyName, FStopValue, Duration, Ease,
    procedure
    begin
      LSelf.FHandle := 0;
      if Assigned(LSelf.FOnFinish) then
      begin
        LSelf.FOnFinish(LSelf);
      end;
    end,
    BuildOptions);
end;

function TSCByteAnimation.DoStart: TSCAnimHandle;
begin
  var LSelf := Self;
  Result := TSCAnimate.Byte_(Target, PropertyName, FStopValue, Duration, Ease,
    procedure
    begin
      LSelf.FHandle := 0;
      if Assigned(LSelf.FOnFinish) then
      begin
        LSelf.FOnFinish(LSelf);
      end;
    end,
    BuildOptions);
end;

constructor TSCColorAnimation.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FStopValue := clNone;
end;

function TSCColorAnimation.DoStart: TSCAnimHandle;
begin
  var LSelf := Self;
  Result := TSCAnimate.Color(Target, PropertyName, FStopValue, Duration, Ease,
    procedure
    begin
      LSelf.FHandle := 0;
      if Assigned(LSelf.FOnFinish) then
      begin
        LSelf.FOnFinish(LSelf);
      end;
    end,
    BuildOptions);
end;

function TSCFloatAnimation.DoStart: TSCAnimHandle;
begin
  var LSelf := Self;
  Result := TSCAnimate.Float(Target, PropertyName, FStopValue, Duration, Ease,
    procedure
    begin
      LSelf.FHandle := 0;
      if Assigned(LSelf.FOnFinish) then
      begin
        LSelf.FOnFinish(LSelf);
      end;
    end,
    BuildOptions);
end;

{$ENDREGION}

end.
