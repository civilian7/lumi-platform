/// <summary>
///   여러 단계를 거쳐 입력을 받는 <b>마법사</b> 컨트롤 <c>TSCWizard</c> 와 그 페이지
///   <c>TSCWizardPage</c>.
/// </summary>
/// <remarks>
///   <para>페이지를 마법사 위에 올려 두면 자동으로 등록된다 — 디자이너에서 끌어다 놓거나
///   코드에서 <see cref="TSCWizard.AddPage"/> 를 부른다. 활성 페이지 하나만 보이고,
///   나머지는 숨은 채 대기한다.</para>
///
///   <code>
///   var LPage := Wizard1.AddPage('약관 동의');
///   LPage.Title := '이용 약관';
///   LPage.Description := '계속하려면 약관에 동의해야 합니다.';
///   </code>
///
///   <para>주의: <b>단계 이동은 컨트롤이 판단하지 않는다</b> — 다음으로 갈 수 있는지는 앱이
///   안다(입력이 유효한가, 서버 확인이 끝났는가). <see cref="TSCWizard.OnPageChanging"/>
///   에서 <c>AAllow := False</c> 로 막는다.</para>
///
///   <para>주의: <b>탭이 없는 것이 마법사의 요점이다.</b> 사용자가 임의의 단계로 뛰지 못하고
///   정해진 순서를 따라가게 한다 — 그래서 <c>TSCPageControl</c> 을 상속하지 않고 따로 만들었다.
///   단계 표시(<see cref="TSCWizard.ShowSteps"/>)는 위치를 알려줄 뿐 클릭 대상이 아니다.</para>
/// </remarks>
unit SCWizard;

interface

{$REGION 'uses'}
uses
  SCActionTargets,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  SCAnimTypes,
  SCBase,
  SCButtons,
  SCDirect2D,
  SCTheme,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

type
  TSCWizard = class;

  /// <summary>마법사의 한 단계. 자식 컨트롤을 올려 화면을 구성합니다.</summary>
  TSCWizardPage = class(TSCCustomControl)
  private
    { 주의: <c>Caption</c> 의 캐시 — 주인은 <c>TControl.Caption</c>, 갱신은 <c>CMTextChanged</c> 뿐. }
    FCaption: string;
    FDescription: string;
    FIconName: string;
    FPageVisible: Boolean;
    FTitle: string;
    FWizard: TSCWizard;
    procedure SetIconName(const AValue: string);

    procedure CMTextChanged(var AMsg: TMessage); message CM_TEXTCHANGED;
    procedure SetDescription(const AValue: string);
    procedure SetPageVisible(AValue: Boolean);
    procedure SetTitle(const AValue: string);
  protected
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    procedure SetParent(AParent: TWinControl); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>이 페이지를 담고 있는 마법사. 아직 붙지 않았으면 nil.</summary>
    property Wizard: TSCWizard read FWizard;
  published
    /// <summary>단계 표시에 쓸 짧은 이름. 비우면 <see cref="Title"/> 을 씁니다.</summary>
    property Caption;
    /// <summary>머리말 아래 설명 한 줄.</summary>
    property Description: string read FDescription write SetDescription;
    /// <summary>머리말 왼쪽 SVG 아이콘 이름. 비우면 아이콘을 그리지 않습니다.</summary>
    property IconName: string read FIconName write SetIconName;
    /// <summary>
    ///   False 면 이 단계를 <b>건너뜁니다</b>(앞뒤 이동에서 빠집니다). 기본 True.
    /// </summary>
    /// <remarks>
    ///   선택에 따라 단계가 달라지는 흐름에 쓴다 — 예를 들어 "고급 설정"을 고르지 않으면
    ///   해당 페이지를 꺼 둔다. 주의: <c>Visible</c> 과 다르다: 이쪽은 <b>흐름</b>에서 빠지는 것이고
    ///   <c>Visible</c> 은 지금 화면에 보이는지다(활성 페이지만 True).
    /// </remarks>
    property PageVisible: Boolean read FPageVisible write SetPageVisible default True;
    /// <summary>머리말에 굵게 표시할 제목.</summary>
    property Title: string read FTitle write SetTitle;
  end;

  /// <summary>마법사가 표시할 버튼.</summary>
  TSCWizardButton = (
    wbBack,
    wbNext,
    wbFinish,
    wbCancel,
    wbHelp
  );
  /// <summary><see cref="TSCWizardButton"/> 의 집합. 아래쪽에 표시할 버튼을 고릅니다.</summary>
  TSCWizardButtons = set of TSCWizardButton;

  /// <summary>단계 표시 위치.</summary>
  TSCWizardSteps = (
    /// <summary>표시하지 않음.</summary>
    wsNone,
    /// <summary>머리말 아래 가로 점·번호.</summary>
    wsTop,
    /// <summary>왼쪽 세로 목록.</summary>
    wsLeft
  );

  /// <summary>페이지가 바뀔 때의 움직임.</summary>
  TSCWizardTransition = (
    /// <summary>즉시 교체.</summary>
    wtNone,
    /// <summary>진행 방향으로 밀어 넣기.</summary>
    wtSlide
  );

  /// <summary>페이지가 바뀌려 할 때. <paramref name="AAllow"/> 를 False 로 두면 막힙니다.</summary>
  TSCWizardChangingEvent = procedure(ASender: TObject; AFromIndex, AToIndex: Integer;
    var AAllow: Boolean) of object;

  /// <summary>
  ///   여러 단계를 차례로 거치는 마법사 컨트롤.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCWizard = class(TSCCustomControl, ISCAccessible, ISCNavigateTarget)
  private
    { 96DPI 기준 논리값 — 쓰는 자리에서 Sc() 로 스케일한다. }
    const CHEADER_H = 64;
    const CFOOTER_H = 52;
    const CSTEPS_TOP_H = 40;
    const CSTEPS_LEFT_W = 180;
    const CPAD = 16;
    const CBTN_W = 88;
    const CBTN_H = 30;
    const CBTN_GAP = 8;
    const CICON = 32;
  private
    FActiveIndex: Integer;
    FBtnBack: TSCButton;
    FBtnCancel: TSCButton;
    FBtnFinish: TSCButton;
    FBtnHelp: TSCButton;
    FBtnNext: TSCButton;
    FButtons: TSCWizardButtons;
    FPages: TList<TSCWizardPage>;
    FShowHeader: Boolean;
    FShowSteps: TSCWizardSteps;
    FSliding: Boolean;
    FTransition: TSCWizardTransition;
    FTransitionMs: Integer;

    FOnCancel: TNotifyEvent;
    FOnFinish: TNotifyEvent;
    FOnHelp: TNotifyEvent;
    FOnPageChanged: TNotifyEvent;
    FOnPageChanging: TSCWizardChangingEvent;

    procedure DoButtonClick(ASender: TObject);
    function  GetActivePage: TSCWizardPage;
    function  GetPage(AIndex: Integer): TSCWizardPage;
    function  GetPageCount: Integer;
    /// <summary>버튼 4종을 만든다(캡션은 언어 자원에서).</summary>
    procedure CreateButtons;
    procedure SetActiveIndex(AValue: Integer);
    procedure SetButtons(AValue: TSCWizardButtons);
    procedure SetShowHeader(AValue: Boolean);
    procedure SetShowSteps(AValue: TSCWizardSteps);
    /// <summary>새 페이지를 보이고 이전 페이지를 감춘다(전환 포함).</summary>
    procedure SwitchPage(AFrom, ATo: TSCWizardPage; AForward: Boolean);
    /// <summary>버튼 표시·활성 상태를 지금 단계에 맞춘다.</summary>
    procedure UpdateButtons;
    /// <summary>버튼·페이지 영역을 다시 배치한다.</summary>
    procedure UpdateLayout;
  protected
    /// <summary>머리말(제목·설명·아이콘)을 그린다.</summary>
    procedure DrawHeader(const ARect: TRect); virtual;
    /// <summary>단계 표시를 그린다.</summary>
    procedure DrawSteps(const ARect: TRect); virtual;
    procedure CreateWnd; override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    procedure Resize; override;

    // ISCAccessible — 마법사 자체는 컨테이너(역할만). 안의 컨트롤이 각자 노출된다.
    function  UIARole: TSCUIARole;
    function  UIAName: string;
    function  UIAValue: string;
    function  UIAPatterns: TSCUIAPatterns;
    function  UIAEnabled: Boolean;
    procedure UIAInvoke;
    function  UIAToggleState: TSCUIAToggle;
    procedure UIAToggle;
    function  UIAReadOnly: Boolean;
    procedure UIASetValue(const AValue: string);
    function  UIAElements: TSCUIAElements;
    procedure UIAElementInvoke(const AId: Integer);
    procedure UIAElementSelect(const AId: Integer);
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean);
    function  UIASelected: Boolean;
    procedure UIASelectSelf;
    procedure UIAElementToggle(const AId: Integer);
    function  UIARange: TSCUIARange;
    procedure UIARangeSetValue(const AValue: Double);
    function  UIAExpanded: Boolean;
    procedure UIAExpandSelf(const AExpand: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>페이지를 만들어 끝에 붙입니다.</summary>
    /// <param name="ATitle">머리말 제목. 단계 이름으로도 쓰입니다.</param>
    function  AddPage(const ATitle: string = ''): TSCWizardPage;

    /// <summary>
    ///   <b>다음</b> 단계로 갑니다. 마지막이면 완료로 처리합니다.
    /// </summary>
    /// <remarks>
    ///   <see cref="OnPageChanging"/> 이 막으면 이동하지 않는다.
    ///   <see cref="TSCWizardPage.PageVisible"/> 이 False 인 단계는 건너뛴다.
    /// </remarks>
    procedure GoNext;

    /// <summary>이전 단계로 돌아갑니다. 첫 단계면 아무 일도 하지 않습니다.</summary>
    procedure GoBack;
    /// <summary>이동 명령을 할 수 있는가(ISCNavigateTarget).</summary>
    function  CanNavigate(ACommand: TSCNavigateCommand): Boolean;
    /// <summary>이동 명령을 수행한다(ISCNavigateTarget).</summary>
    procedure ExecuteNavigate(ACommand: TSCNavigateCommand);

    /// <summary>지정한 단계로 바로 갑니다(검증 이벤트는 그대로 발생합니다).</summary>
    /// <param name="AIndex">갈 단계 인덱스.</param>
    /// <returns>이동했으면 True.</returns>
    function  GoToPage(AIndex: Integer): Boolean;

    /// <summary>지금 단계 다음으로 갈 수 있는(건너뛰지 않는) 단계 인덱스. 없으면 -1.</summary>
    function  NextPageIndex: Integer;
    /// <summary>지금 단계 이전으로 갈 수 있는 단계 인덱스. 없으면 -1.</summary>
    function  PrevPageIndex: Integer;

    /// <summary>지금 보이는 페이지. 없으면 nil.</summary>
    property ActivePage: TSCWizardPage read GetActivePage;
    /// <summary>인덱스로 페이지를 얻습니다.</summary>
    property Pages[AIndex: Integer]: TSCWizardPage read GetPage;
    /// <summary>페이지 수.</summary>
    property PageCount: Integer read GetPageCount;

    /// <summary>완료 버튼(마지막 단계의 다음)입니다.</summary>
    property BtnFinish: TSCButton read FBtnFinish;
    /// <summary>취소 버튼입니다.</summary>
    property BtnCancel: TSCButton read FBtnCancel;
  published
    /// <summary>지금 단계 인덱스. 설정하면 <see cref="GoToPage"/> 와 같습니다.</summary>
    property ActiveIndex: Integer read FActiveIndex write SetActiveIndex default -1;
    /// <summary>표시할 버튼들.</summary>
    property Buttons: TSCWizardButtons read FButtons write SetButtons
      default [wbBack, wbNext, wbFinish, wbCancel];
    /// <summary>머리말(제목·설명)을 표시할지.</summary>
    property ShowHeader: Boolean read FShowHeader write SetShowHeader default True;
    /// <summary>단계 표시 위치.</summary>
    property ShowSteps: TSCWizardSteps read FShowSteps write SetShowSteps default wsTop;
    /// <summary>페이지가 바뀔 때의 움직임.</summary>
    property Transition: TSCWizardTransition read FTransition write FTransition default wtSlide;
    /// <summary>전환 시간(밀리초).</summary>
    property TransitionMs: Integer read FTransitionMs write FTransitionMs default 220;

    /// <summary>취소를 눌렀을 때.</summary>
    property OnCancel: TNotifyEvent read FOnCancel write FOnCancel;
    /// <summary>마지막 단계에서 완료를 눌렀을 때.</summary>
    property OnFinish: TNotifyEvent read FOnFinish write FOnFinish;
    /// <summary>도움말을 눌렀을 때.</summary>
    property OnHelp: TNotifyEvent read FOnHelp write FOnHelp;
    /// <summary>단계가 바뀐 뒤.</summary>
    property OnPageChanged: TNotifyEvent read FOnPageChanged write FOnPageChanged;
    /// <summary>
    ///   단계가 바뀌려 할 때 — 여기서 입력을 검증하고 <c>AAllow := False</c> 로 막습니다.
    /// </summary>
    property OnPageChanging: TSCWizardChangingEvent read FOnPageChanging write FOnPageChanging;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  SCAnimate,
  SCLang,
  SCStyle,
  SCSvg;
{$ENDREGION}

{$REGION 'TSCWizardPage'}

procedure TSCWizardPage.SetIconName(const AValue: string);
begin
  if FIconName <> AValue then
  begin
    FIconName := AValue;
    Invalidate;   { 값만 바꾸고 끝내지 않는다 — 코드로 바꿔도 화면이 그대로이던 자리 }
  end;
end;

constructor TSCWizardPage.Create(AOwner: TComponent);
begin
  inherited;

  { 주의: 자식 컨트롤을 받아야 한다 — TSCCustomControl 은 이 스타일을 넣지 않는다. }
  ControlStyle := ControlStyle + [csAcceptsControls, csOpaque];

  FPageVisible := True;

  { 활성 페이지만 보인다 — 붙는 순간 마법사가 정한다. }
  Visible := False;
end;

destructor TSCWizardPage.Destroy;
begin
  if Assigned(FWizard) then
  begin
    FWizard.FPages.Remove(Self);
    FWizard.UpdateButtons;
    FWizard := nil;
  end;

  inherited;
end;

procedure TSCWizardPage.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var LBg: TColor;
  SCResolveColor(ResolvedStyle(ssNormal).Bg, Theme('bg'), LBg);
  D2D.Clear(LBg);
end;

procedure TSCWizardPage.SetParent(AParent: TWinControl);
begin
  { 마법사에서 떠나면 등록을 지운다. }
  if Assigned(FWizard) and (AParent <> FWizard) then
  begin
    FWizard.FPages.Remove(Self);
    FWizard.UpdateButtons;
    FWizard := nil;
  end;

  inherited;

  { 마법사 위에 놓이면 스스로 등록한다 — 디자이너에서 끌어다 놓아도 목록에 들어온다. }
  if (AParent is TSCWizard) and (FWizard = nil) then
  begin
    FWizard := TSCWizard(AParent);
    if FWizard.FPages.IndexOf(Self) < 0 then
    begin
      FWizard.FPages.Add(Self);
    end;

    { 첫 페이지면 그것이 곧 시작 단계다. }
    if FWizard.FActiveIndex < 0 then
    begin
      FWizard.SetActiveIndex(FWizard.FPages.IndexOf(Self));
    end
    else
    begin
      FWizard.UpdateButtons;
      FWizard.UpdateLayout;
    end;
  end;
end;

procedure TSCWizardPage.CMTextChanged(var AMsg: TMessage);
begin
  inherited;

  FCaption := Caption;

  if Assigned(FWizard) then
  begin
    FWizard.Invalidate;
  end;
end;

procedure TSCWizardPage.SetDescription(const AValue: string);
begin
  if FDescription = AValue then
  begin
    Exit;
  end;

  FDescription := AValue;

  if Assigned(FWizard) then
  begin
    FWizard.Invalidate;
  end;
end;

procedure TSCWizardPage.SetTitle(const AValue: string);
begin
  if FTitle = AValue then
  begin
    Exit;
  end;

  FTitle := AValue;

  if Assigned(FWizard) then
  begin
    FWizard.Invalidate;
  end;
end;

procedure TSCWizardPage.SetPageVisible(AValue: Boolean);
begin
  if FPageVisible = AValue then
  begin
    Exit;
  end;

  FPageVisible := AValue;

  if Assigned(FWizard) then
  begin
    FWizard.UpdateButtons;
    FWizard.Invalidate;
  end;
end;

{$ENDREGION}

{$REGION 'TSCWizard'}

constructor TSCWizard.Create(AOwner: TComponent);
begin
  inherited;

  ControlStyle := ControlStyle + [csAcceptsControls, csOpaque];

  FPages := TList<TSCWizardPage>.Create;
  FActiveIndex := -1;
  FButtons := [wbBack, wbNext, wbFinish, wbCancel];
  FShowHeader := True;
  FShowSteps := wsTop;
  FTransition := wtSlide;
  FTransitionMs := 220;

  Width := 560;
  Height := 400;

  CreateButtons;
  UpdateButtons;
end;

destructor TSCWizard.Destroy;
begin
  { 페이지가 소멸자에서 우리를 건드리지 않도록 먼저 끊는다. }
  for var LPage in FPages do
  begin
    LPage.FWizard := nil;
  end;

  FreeAndNil(FPages);

  inherited;
end;

procedure TSCWizard.CreateButtons;

  function MakeButton(const ACaption: string): TSCButton;
  begin
    Result := TSCButton.Create(Self);
    Result.Parent := Self;            // Parent 를 가장 먼저(핸들 확보)
    Result.Caption := ACaption;
    Result.OnClick := DoButtonClick;
    Result.Visible := False;          // UpdateButtons 가 정한다
  end;

begin
  FBtnHelp := MakeButton(SLangDef('wizard.help', '도움말(&H)'));
  FBtnBack := MakeButton(SLangDef('wizard.back', '< 이전(&B)'));
  FBtnNext := MakeButton(SLangDef('wizard.next', '다음(&N) >'));
  FBtnFinish := MakeButton(SLangDef('wizard.finish', '완료(&F)'));
  FBtnCancel := MakeButton(SLangDef('wizard.cancel', '취소(&C)'));
end;

procedure TSCWizard.CreateWnd;
begin
  inherited;

  { 핸들이 생겨야 ClientWidth/ClientHeight 를 읽을 수 있다 — 생성자에서 미뤄 둔 배치를 여기서 한다. }
  UpdateButtons;
  UpdateLayout;
end;

function TSCWizard.GetPageCount: Integer;
begin
  Result := FPages.Count;
end;

function TSCWizard.GetPage(AIndex: Integer): TSCWizardPage;
begin
  Result := nil;
  if (AIndex >= 0) and (AIndex < FPages.Count) then
  begin
    Result := FPages[AIndex];
  end;
end;

function TSCWizard.GetActivePage: TSCWizardPage;
begin
  Result := GetPage(FActiveIndex);
end;

function TSCWizard.AddPage(const ATitle: string): TSCWizardPage;
begin
  Result := TSCWizardPage.Create(Owner);
  Result.Parent := Self;    // SetParent 가 목록에 등록한다
  Result.Title := ATitle;
  Result.Caption := ATitle;
end;

function TSCWizard.NextPageIndex: Integer;
begin
  for var I := FActiveIndex + 1 to FPages.Count - 1 do
  begin
    if FPages[I].PageVisible then
    begin
      Exit(I);
    end;
  end;

  Result := -1;
end;

function TSCWizard.PrevPageIndex: Integer;
begin
  for var I := FActiveIndex - 1 downto 0 do
  begin
    if FPages[I].PageVisible then
    begin
      Exit(I);
    end;
  end;

  Result := -1;
end;

function TSCWizard.GoToPage(AIndex: Integer): Boolean;
begin
  Result := False;

  if (AIndex < 0) or (AIndex >= FPages.Count) or (AIndex = FActiveIndex) then
  begin
    Exit;
  end;

  { 주의: 갈 수 있는지는 앱이 안다 — 입력이 유효한가, 확인이 끝났는가. }
  var LAllow := True;
  if Assigned(FOnPageChanging) then
  begin
    FOnPageChanging(Self, FActiveIndex, AIndex, LAllow);
  end;

  if not LAllow then
  begin
    Exit;
  end;

  var LOld := GetActivePage;
  var LForward := AIndex > FActiveIndex;
  FActiveIndex := AIndex;

  SwitchPage(LOld, GetActivePage, LForward);
  UpdateButtons;
  Invalidate;

  if Assigned(FOnPageChanged) then
  begin
    FOnPageChanged(Self);
  end;

  Result := True;
end;

procedure TSCWizard.GoNext;
begin
  var LNext := NextPageIndex;

  { 다음이 없으면 여기가 끝이다 — 완료로 본다. }
  if LNext < 0 then
  begin
    if Assigned(FOnFinish) then
    begin
      FOnFinish(Self);
    end;

    Exit;
  end;

  GoToPage(LNext);
end;

procedure TSCWizard.GoBack;
begin
  var LPrev := PrevPageIndex;
  if LPrev < 0 then
  begin
    Exit;
  end;

  GoToPage(LPrev);
end;

procedure TSCWizard.SetActiveIndex(AValue: Integer);
begin
  { 처음 붙는 페이지는 검증 없이 그대로 활성이 된다(아직 이동이 아니다). }
  if FActiveIndex < 0 then
  begin
    FActiveIndex := AValue;

    var LPage := GetActivePage;
    if Assigned(LPage) then
    begin
      LPage.Visible := True;
    end;

    UpdateButtons;
    UpdateLayout;
    Invalidate;

    Exit;
  end;

  GoToPage(AValue);
end;

procedure TSCWizard.SwitchPage(AFrom, ATo: TSCWizardPage; AForward: Boolean);
var
  LFrom: TSCWizardPage;
begin
  if not Assigned(ATo) then
  begin
    Exit;
  end;

  UpdateLayout;

  { 전환하지 않기로 했거나 이전 페이지가 없으면 그대로 교체한다. }
  if (FTransition = wtNone) or (FTransitionMs <= 0) or not Assigned(AFrom) or
     (csDesigning in ComponentState) then
  begin
    if Assigned(AFrom) then
    begin
      AFrom.Visible := False;
    end;

    ATo.Visible := True;

    Exit;
  end;

  { 밀어 넣기 — 새 페이지를 진행 방향 바깥에 두고 제자리로 당긴다.
    주의: 페이지는 윈도우 컨트롤이라 알파로 겹칠 수 없다. 위치를 옮기는 편이 자연스럽다. }
  var LArea := ATo.BoundsRect;
  var LStartX := LArea.Left + LArea.Width;
  if not AForward then
  begin
    LStartX := LArea.Left - LArea.Width;
  end;

  ATo.SetBounds(LStartX, LArea.Top, LArea.Width, LArea.Height);
  ATo.Visible := True;

  LFrom := AFrom;
  FSliding := True;

  TSCAnimate.Int(ATo, 'Left', LArea.Left, FTransitionMs, ekOutCubic,
    procedure
    begin
      LFrom.Visible := False;
      FSliding := False;
    end);
end;

procedure TSCWizard.UpdateButtons;
begin
  if not Assigned(FBtnNext) then
  begin
    Exit;
  end;

  var LLast := NextPageIndex < 0;

  FBtnHelp.Visible := wbHelp in FButtons;
  FBtnCancel.Visible := wbCancel in FButtons;

  { 주의: 마지막 단계에서는 "다음" 자리에 "완료"가 온다 — 둘을 동시에 보이지 않는다. }
  FBtnNext.Visible := (wbNext in FButtons) and not LLast;
  FBtnFinish.Visible := (wbFinish in FButtons) and LLast;

  FBtnBack.Visible := wbBack in FButtons;
  FBtnBack.Enabled := PrevPageIndex >= 0;

  UpdateLayout;
end;

procedure TSCWizard.UpdateLayout;
begin
  if not Assigned(FBtnNext) or (csDestroying in ComponentState) then
  begin
    Exit;
  end;

  { 주의: 핸들이 없을 때 ClientWidth/ClientHeight 를 읽으면 핸들 생성이 강제된다 — 아직 Parent 가
    없으면 "Control has no parent window"(EInvalidOperation) 로 터진다. 생성자에서
    UpdateButtons → UpdateLayout 을 부르는 경로가 정확히 그 상황이었다.
    Parent 가 붙으면 CreateWnd 가, 크기가 바뀌면 Resize 가 다시 부른다. }
  if not HandleAllocated then
  begin
    Exit;
  end;

  var LFooterH := Sc(CFOOTER_H);
  var LPad := Sc(CPAD);
  var LBtnW := Sc(CBTN_W);
  var LBtnH := Sc(CBTN_H);
  var LGap := Sc(CBTN_GAP);
  var LBtnY := ClientHeight - LFooterH + (LFooterH - LBtnH) div 2;

  { 오른쪽부터 취소 · 완료(또는 다음) · 이전 순으로 채운다. }
  var LRight := ClientWidth - LPad;

  if FBtnCancel.Visible then
  begin
    FBtnCancel.SetBounds(LRight - LBtnW, LBtnY, LBtnW, LBtnH);
    Dec(LRight, LBtnW + LGap);
  end;

  if FBtnFinish.Visible then
  begin
    FBtnFinish.SetBounds(LRight - LBtnW, LBtnY, LBtnW, LBtnH);
    Dec(LRight, LBtnW + LGap);
  end;

  if FBtnNext.Visible then
  begin
    FBtnNext.SetBounds(LRight - LBtnW, LBtnY, LBtnW, LBtnH);
    Dec(LRight, LBtnW + LGap);
  end;

  if FBtnBack.Visible then
  begin
    FBtnBack.SetBounds(LRight - LBtnW, LBtnY, LBtnW, LBtnH);
  end;

  { 도움말만 왼쪽 끝에 둔다 — 나머지와 성격이 다르다. }
  if FBtnHelp.Visible then
  begin
    FBtnHelp.SetBounds(LPad, LBtnY, LBtnW, LBtnH);
  end;

  { 페이지 영역 — 머리말·단계 표시·버튼 바를 뺀 나머지. }
  var LTop := 0;
  if FShowHeader then
  begin
    Inc(LTop, Sc(CHEADER_H));
  end;

  if FShowSteps = wsTop then
  begin
    Inc(LTop, Sc(CSTEPS_TOP_H));
  end;

  var LLeft := 0;
  if FShowSteps = wsLeft then
  begin
    LLeft := Sc(CSTEPS_LEFT_W);
  end;

  var LPageH := ClientHeight - LTop - LFooterH;
  if LPageH < 0 then
  begin
    LPageH := 0;
  end;

  { 주의: 밀어 넣는 중에는 위치를 건드리지 않는다 — 애니메이션과 싸운다. }
  if FSliding then
  begin
    Exit;
  end;

  for var LPage in FPages do
  begin
    LPage.SetBounds(LLeft, LTop, ClientWidth - LLeft, LPageH);
  end;
end;

procedure TSCWizard.Resize;
begin
  inherited;

  UpdateLayout;
end;

procedure TSCWizard.DoButtonClick(ASender: TObject);
begin
  if ASender = FBtnNext then
  begin
    GoNext;
  end
  else
  if ASender = FBtnBack then
  begin
    GoBack;
  end
  else
  if ASender = FBtnFinish then
  begin
    if Assigned(FOnFinish) then
    begin
      FOnFinish(Self);
    end;
  end
  else
  if ASender = FBtnCancel then
  begin
    if Assigned(FOnCancel) then
    begin
      FOnCancel(Self);
    end;
  end
  else
  if ASender = FBtnHelp then
  begin
    if Assigned(FOnHelp) then
    begin
      FOnHelp(Self);
    end;
  end;
end;

procedure TSCWizard.DrawHeader(const ARect: TRect);
begin
  var LPage := GetActivePage;
  if not Assigned(LPage) then
  begin
    Exit;
  end;

  var LBg: TColor;
  SCResolveColor(ResolvedPartStyle('header', ssNormal).Bg, Theme('bg.card'), LBg);
  D2D.FillRect(ARect, LBg);

  var LPad := Sc(CPAD);
  var LTextLeft := ARect.Left + LPad;

  { 아이콘이 있으면 왼쪽에 두고 글자를 밀어 준다. }
  if LPage.IconName <> '' then
  begin
    var LIcon := SvgIcons.Get(LPage.IconName);
    if LIcon <> nil then
    begin
      var LSize := Sc(CICON);
      LIcon.Draw(D2D, LTextLeft, ARect.Top + (ARect.Height - LSize) div 2, LSize, Theme('accent'));
      Inc(LTextLeft, LSize + LPad);
    end;
  end;

  var LTitle := LPage.Title;
  if LTitle = '' then
  begin
    LTitle := LPage.Caption;
  end;

  var LHasDesc := LPage.Description <> '';

  { 제목만 있으면 세로 가운데, 설명이 있으면 둘을 위아래로 나눈다. }
  var LTitleY := ARect.Top + (ARect.Height - D2D.TextHeight('Ag')) div 2;
  if LHasDesc then
  begin
    LTitleY := ARect.Top + Sc(12);
  end;

  D2D.SetFont(Font.Name, Font.Size, True);
  D2D.DrawText(LTitle, LTextLeft, LTitleY, Theme('text'));
  D2D.SetFont(Font.Name, Font.Size);

  if LHasDesc then
  begin
    D2D.DrawText(LPage.Description, LTextLeft, LTitleY + D2D.TextHeight('Ag') + Sc(4),
      Theme('text.secondary'));
  end;

  { 아래 구분선 }
  D2D.DrawHLine(ARect.Left, ARect.Right, ARect.Bottom - 1, Theme('border'), 0.6);
end;

procedure TSCWizard.DrawSteps(const ARect: TRect);
begin
  if FPages.Count = 0 then
  begin
    Exit;
  end;

  var LAccent := Theme('accent');
  var LDim := Theme('text.secondary');
  var LDotR := Sc(5);
  var LPad := Sc(CPAD);

  if FShowSteps = wsTop then
  begin
    { 가로 — 점을 균등 배치하고 사이를 선으로 잇는다. }
    var LCount := FPages.Count;
    var LStep := (ARect.Width - LPad * 2) div Max(1, LCount);
    var LY := ARect.Top + ARect.Height div 2;

    for var I := 0 to LCount - 1 do
    begin
      var LCX := ARect.Left + LPad + LStep div 2 + I * LStep;

      if I > 0 then
      begin
        var LPrevCX := ARect.Left + LPad + LStep div 2 + (I - 1) * LStep;
        D2D.DrawLine(LPrevCX + LDotR * 2, LY, LCX - LDotR * 2, LY, Theme('border'), 1.0, 1.0);
      end;

      { 지나온 단계와 지금 단계는 강조색, 앞으로 갈 단계는 흐리게. }
      var LColor := LDim;
      if I <= FActiveIndex then
      begin
        LColor := LAccent;
      end;

      D2D.FillCircle(LCX, LY, LDotR, LColor);
    end;

    Exit;
  end;

  { 세로 목록 — 이름까지 보여줄 자리가 있다. }
  var LRowH := Sc(28);
  var LY := ARect.Top + LPad;

  for var I := 0 to FPages.Count - 1 do
  begin
    var LColor := LDim;
    if I = FActiveIndex then
    begin
      LColor := LAccent;
    end
    else
    if I < FActiveIndex then
    begin
      LColor := Theme('text');
    end;

    D2D.FillCircle(ARect.Left + LPad + LDotR, LY + LRowH div 2, LDotR, LColor);

    var LText := FPages[I].Caption;
    if LText = '' then
    begin
      LText := FPages[I].Title;
    end;

    D2D.DrawText(LText, ARect.Left + LPad + LDotR * 2 + Sc(10),
      LY + (LRowH - D2D.TextHeight('Ag')) div 2, LColor);

    Inc(LY, LRowH);
  end;
end;

procedure TSCWizard.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var LBg: TColor;
  SCResolveColor(ResolvedStyle(ssNormal).Bg, Theme('bg'), LBg);
  D2D.Clear(LBg);

  var LTop := 0;

  if FShowHeader then
  begin
    var LH := Sc(CHEADER_H);
    DrawHeader(Rect(0, 0, ClientWidth, LH));
    Inc(LTop, LH);
  end;

  if FShowSteps = wsTop then
  begin
    var LH := Sc(CSTEPS_TOP_H);
    DrawSteps(Rect(0, LTop, ClientWidth, LTop + LH));
  end
  else
  if FShowSteps = wsLeft then
  begin
    var LW := Sc(CSTEPS_LEFT_W);
    var LBottom := ClientHeight - Sc(CFOOTER_H);

    var LSideBg: TColor;
    SCResolveColor(ResolvedPartStyle('steps', ssNormal).Bg, Theme('bg.card'), LSideBg);
    D2D.FillRect(Rect(0, LTop, LW, LBottom), LSideBg);

    DrawSteps(Rect(0, LTop, LW, LBottom));
    D2D.DrawVLine(LW - 1, LTop, LBottom, Theme('border'), 0.6);
  end;

  { 버튼 바 — 위쪽 구분선만 긋는다(배경은 컨트롤 배경 그대로). }
  var LFooterTop := ClientHeight - Sc(CFOOTER_H);
  D2D.DrawHLine(0, ClientWidth, LFooterTop, Theme('border'), 0.6);
end;

procedure TSCWizard.SetButtons(AValue: TSCWizardButtons);
begin
  if FButtons = AValue then
  begin
    Exit;
  end;

  FButtons := AValue;
  UpdateButtons;
  Invalidate;
end;

procedure TSCWizard.SetShowHeader(AValue: Boolean);
begin
  if FShowHeader = AValue then
  begin
    Exit;
  end;

  FShowHeader := AValue;
  UpdateLayout;
  Invalidate;
end;

procedure TSCWizard.SetShowSteps(AValue: TSCWizardSteps);
begin
  if FShowSteps = AValue then
  begin
    Exit;
  end;

  FShowSteps := AValue;
  UpdateLayout;
  Invalidate;
end;

{$REGION 'ISCAccessible'}

function TSCWizard.UIARole: TSCUIARole;
begin
  Result := urPane;
end;

function TSCWizard.UIAName: string;
begin
  var LPage := GetActivePage;
  if Assigned(LPage) then
  begin
    Result := LPage.Title;
  end
  else
  begin
    Result := Name;
  end;
end;

function TSCWizard.UIAValue: string;
begin
  { 지금 몇 번째 단계인지 읽어 준다 — 화면만 보고는 알 수 없는 정보다. }
  Result := Format('%d / %d', [FActiveIndex + 1, FPages.Count]);
end;

function TSCWizard.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCWizard.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCWizard.UIAInvoke;
begin
  { 컨테이너라 실행할 것이 없다. }
end;

function TSCWizard.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCWizard.UIAToggle;
begin
  { 토글 대상이 아니다. }
end;

function TSCWizard.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCWizard.UIASetValue(const AValue: string);
begin
  { 읽기 전용이다. }
end;

function TSCWizard.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCWizard.UIAElementInvoke(const AId: Integer);
begin
  { 하위 요소를 따로 노출하지 않는다 — 버튼·페이지 내용이 각자 컨트롤이라 스스로 나온다. }
end;

procedure TSCWizard.UIAElementSelect(const AId: Integer);
begin
end;

procedure TSCWizard.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
end;

function TSCWizard.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCWizard.UIASelectSelf;
begin
end;

procedure TSCWizard.UIAElementToggle(const AId: Integer);
begin
end;

function TSCWizard.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCWizard.UIARangeSetValue(const AValue: Double);
begin
end;

function TSCWizard.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCWizard.UIAExpandSelf(const AExpand: Boolean);
begin
end;

{$ENDREGION}

{$ENDREGION}

{$REGION 'TSCWizard (ISCNavigateTarget)'}
function TSCWizard.CanNavigate(ACommand: TSCNavigateCommand): Boolean;
begin
  case ACommand of
    nvPrior:
      Result := PrevPageIndex >= 0;
    nvNext:
      { 마지막 단계의 「다음」은 완료(OnFinish)다 — 그래서 페이지가 있으면 늘 살아 있다. }
      Result := PageCount > 0;
  else
    Result := False;
  end;
end;

procedure TSCWizard.ExecuteNavigate(ACommand: TSCNavigateCommand);
begin
  case ACommand of
    nvPrior:
      GoBack;
    nvNext:
      GoNext;
  end;
end;
{$ENDREGION}

end.
