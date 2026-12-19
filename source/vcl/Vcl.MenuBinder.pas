/// <summary>
///   메뉴 정보 관리자(<see cref="TMenuManager"/>)의 정의를 <b>메인 메뉴(<c>TMenuBar</c>)·툴바(<c>TToolBar</c>)·
///   사이드 메뉴(<c>TNavView</c>)</b> 에 채우고, 정의가 다시 읽히거나 항목 상태가 바뀌면 그 컨트롤을 따라 고친다.
/// </summary>
/// <remarks>
///   <code>
///   uses Vcl.MenuManager, Vcl.MenuBinder;
///   ...
///   TMenuManager.Instance.LoadFromFile('menus.json');
///   TMenuManager.Instance.BindMenuBar(MainMenu);
///   TMenuManager.Instance.BindToolBar(MainToolBar);
///   TMenuManager.Instance.BindNavView(SideMenu);
///   </code>
///   <para>채운 항목은 <c>MenuId</c> 를 지니므로 눌리면 관리자의 <c>Click</c> 이 불려 메뉴 정보가 넘어간다.
///   컨트롤이 없어질 때 연결도 함께 풀린다.</para>
///   <para>주의: 정의를 다시 읽으면 컨트롤의 항목을 <b>모두 지우고 다시 만든다</b> — 컨트롤에 손으로 넣은 항목은
///   남지 않는다. 눌린 항목의 처리기 안에서 다시 읽으면(<see cref="TMenuManager.Dispatching"/>) 다시 만들기를
///   스택이 풀린 뒤로 미뤄, 눌린 항목이 호출 스택에 남은 채 해제되지 않게 한다.</para>
/// </remarks>
unit Vcl.MenuBinder;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Bar,
  Vcl.BarBase,
  Vcl.MenuManager,
  Vcl.MenuActions,
  Vcl.NavView;
{$ENDREGION}

type
  /// <summary><see cref="TMenuManager"/> 에 컨트롤을 거는 메서드들(<c>uses Vcl.MenuBinder</c> 로 나타난다).</summary>
  TMenuManagerBinding = class helper for TMenuManager
  public
    /// <summary>
    ///   메인 메뉴 바에 정의의 <c>main</c> 을 채우고 이후 변경을 따라간다. 이미 이 바에 걸려 있으면 다시 채우기만 한다.
    /// </summary>
    /// <param name="ABar">채울 메뉴 바.</param>
    procedure BindMenuBar(ABar: TMenuBar);
    /// <summary>툴바에 정의의 <c>toolbar</c> 를 채우고 이후 변경을 따라간다.</summary>
    /// <param name="ABar">채울 툴바.</param>
    procedure BindToolBar(ABar: TToolBar);
    /// <summary>사이드 메뉴에 정의의 <c>side</c> 를 채우고 이후 변경을 따라간다.</summary>
    /// <param name="AView">채울 사이드 메뉴.</param>
    procedure BindNavView(AView: TNavView);
  end;

implementation

type
  /// <summary>미뤄 둔 다시 만들기가 도는 때 연결이 아직 있는지 알려 주는 표 — 작업이 쥐고 있으면 연결이 사라져도 남는다.</summary>
  TAliveFlag = class(TInterfacedObject)
  public
    Alive: Boolean;
  end;

  /// <summary>컨트롤 하나에 걸린 화면 — 컨트롤이 소유하고, 사라지면 등록을 푼다.</summary>
  TMenuViewLink = class(TComponent, IMenuView)
  private
    FAliveFlag: TAliveFlag;
    FAliveRef: IInterface;
    procedure Refresh;
    procedure RefreshNow;
    { IInterface — 참조 세기를 하지 않는다(컨트롤이 수명을 쥔다) }
    function  QueryInterface(const AIID: TGUID; out AObj): HResult; stdcall;
    function  _AddRef: Integer; stdcall;
    function  _Release: Integer; stdcall;
  protected
    procedure Fill; virtual; abstract;
    procedure Apply(const AInfo: TMenuInfo); virtual; abstract;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure MenuReloaded;
    procedure MenuChanged(const AInfo: TMenuInfo);
  end;

  TMenuBarLink = class(TMenuViewLink)
  private
    FBar: TMenuBar;
    procedure AddInfos(AInfos: TList<TMenuInfo>; ATarget: TMenuItems);
    procedure ApplyTo(AItems: TMenuItems; const AInfo: TMenuInfo);
  protected
    procedure Fill; override;
    procedure Apply(const AInfo: TMenuInfo); override;
  public
    constructor Create(ABar: TMenuBar); reintroduce;
  end;

  TToolBarLink = class(TMenuViewLink)
  private
    FBar: TToolBar;
  protected
    procedure Fill; override;
    procedure Apply(const AInfo: TMenuInfo); override;
  public
    constructor Create(ABar: TToolBar); reintroduce;
  end;

  TNavViewLink = class(TMenuViewLink)
  private
    FView: TNavView;
    procedure AddInfos(AInfos: TList<TMenuInfo>; ATarget: TNavItems);
    procedure ApplyTo(AItems: TNavItems; const AInfo: TMenuInfo);
  protected
    procedure Fill; override;
    procedure Apply(const AInfo: TMenuInfo); override;
  public
    constructor Create(AView: TNavView); reintroduce;
  end;

{$REGION 'TMenuViewLink'}

constructor TMenuViewLink.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FAliveFlag := TAliveFlag.Create;
  FAliveFlag.Alive := True;
  FAliveRef := FAliveFlag;
  TMenuManager.Instance.RegisterView(Self);
end;

destructor TMenuViewLink.Destroy;
begin
  { 종료 때는 관리자가 먼저 사라졌을 수 있다. }
  if TMenuManager.Instance <> nil then
  begin
    TMenuManager.Instance.UnregisterView(Self);
  end;

  { 미뤄 둔 작업이 이 연결을 만지지 않게 한다 — 표는 작업이 쥐고 있는 동안 남는다. }
  FAliveFlag.Alive := False;

  inherited Destroy;
end;

function TMenuViewLink.QueryInterface(const AIID: TGUID; out AObj): HResult;
begin
  if GetInterface(AIID, AObj) then
  begin
    Result := 0;
  end
  else
  begin
    Result := HResult($80004002);   // E_NOINTERFACE
  end;
end;

function TMenuViewLink._AddRef: Integer;
begin
  Result := -1;
end;

function TMenuViewLink._Release: Integer;
begin
  Result := -1;
end;

procedure TMenuViewLink.RefreshNow;
begin
  Fill;
end;

procedure TMenuViewLink.Refresh;
begin
  if not TMenuManager.Instance.Dispatching then
  begin
    RefreshNow;
    Exit;
  end;

  { 눌린 항목이 아직 호출 스택에 있다 — 지금 항목을 지우면 그 항목을 쓰는 코드가 해제된 메모리를 만진다.
    스택이 풀린 뒤로 미룬다. 작업이 표를 쥐고 있어(참조 세기) 연결이 먼저 사라져도 안전하다. }
  var LRef := FAliveRef;
  var LFlag := FAliveFlag;
  var LSelf := Self;
  TThread.ForceQueue(nil,
    procedure
    begin
      if (LRef <> nil) and LFlag.Alive then
      begin
        LSelf.RefreshNow;
      end;
    end);
end;

procedure TMenuViewLink.MenuReloaded;
begin
  Refresh;
end;

procedure TMenuViewLink.MenuChanged(const AInfo: TMenuInfo);
begin
  Apply(AInfo);
end;
{$ENDREGION}

{$REGION 'TMenuBarLink'}

constructor TMenuBarLink.Create(ABar: TMenuBar);
begin
  inherited Create(ABar);

  FBar := ABar;
end;

procedure TMenuBarLink.AddInfos(AInfos: TList<TMenuInfo>; ATarget: TMenuItems);
begin
  for var I := 0 to AInfos.Count - 1 do
  begin
    var LInfo := AInfos[I];
    if LInfo.Kind = mkSeparator then
    begin
      ATarget.Add.Caption := '-';
      Continue;
    end;

    var LItem := ATarget.Add;
    LItem.Caption := LInfo.Caption;
    LItem.IconName := LInfo.Icon;
    LItem.Hint := LInfo.Hint;
    LItem.CommandName := LInfo.CommandName;
    LItem.MenuId := LInfo.Id;
    LItem.Tag := LInfo.Tag;
    LItem.Enabled := LInfo.Enabled;
    LItem.Visible := LInfo.Visible;
    LItem.Checked := LInfo.Checked;
    if LInfo.Shortcut <> '' then
    begin
      LItem.Shortcut := LInfo.Shortcut;
    end;

    { 묶음 머리글은 메뉴에 맞는 모양이 없다 — 하위 메뉴로 보인다. }
    AddInfos(LInfo.Items, LItem.Items);
  end;
end;

procedure TMenuBarLink.Fill;
begin
  FBar.Items.Clear;
  AddInfos(TMenuManager.Instance.MainItems, FBar.Items);
  FBar.Invalidate;
end;

procedure TMenuBarLink.ApplyTo(AItems: TMenuItems; const AInfo: TMenuInfo);
begin
  for var I := 0 to AItems.Count - 1 do
  begin
    var LItem := AItems[I];
    if SameText(LItem.MenuId, AInfo.Id) then
    begin
      LItem.Enabled := AInfo.Enabled;
      LItem.Visible := AInfo.Visible;
      LItem.Checked := AInfo.Checked;
    end;

    ApplyTo(LItem.Items, AInfo);
  end;
end;

procedure TMenuBarLink.Apply(const AInfo: TMenuInfo);
begin
  ApplyTo(FBar.Items, AInfo);
  FBar.Invalidate;
end;
{$ENDREGION}

{$REGION 'TToolBarLink'}

constructor TToolBarLink.Create(ABar: TToolBar);
begin
  inherited Create(ABar);

  FBar := ABar;
end;

procedure TToolBarLink.Fill;
begin
  FBar.Items.Clear;

  var LInfos := TMenuManager.Instance.ToolbarItems;
  for var I := 0 to LInfos.Count - 1 do
  begin
    var LInfo := LInfos[I];
    if LInfo.Kind = mkSeparator then
    begin
      FBar.AddSeparator;
      Continue;
    end;

    var LItem: TToolItem;
    if LInfo.Items.Count > 0 then
    begin
      { 하위가 있으면 드롭다운 — 하위 항목이 각자 MenuId 를 지닌다(한 단계만). }
      LItem := FBar.AddDropdown(LInfo.Caption);
      LItem.IconName := LInfo.Icon;
      for var J := 0 to LInfo.Items.Count - 1 do
      begin
        var LSub := LInfo.Items[J];
        if LSub.Kind = mkSeparator then
        begin
          LItem.AddSeparator;
          Continue;
        end;

        var LSubItem := LItem.AddItem(LSub.Caption, LSub.Icon);
        LSubItem.MenuId := LSub.Id;
        LSubItem.Hint := LSub.Hint;
        LSubItem.Enabled := LSub.Enabled;
        LSubItem.Checked := LSub.Checked;
        LSubItem.Tag := LSub.Tag;
      end;
    end
    else
    begin
      LItem := FBar.AddButton(LInfo.Icon, nil);
      LItem.Caption := LInfo.Caption;
    end;

    LItem.MenuId := LInfo.Id;
    LItem.Hint := LInfo.Hint;
    LItem.CommandName := LInfo.CommandName;
    LItem.Tag := LInfo.Tag;
    LItem.Enabled := LInfo.Enabled;
    LItem.Visible := LInfo.Visible;
    LItem.Checked := LInfo.Checked;
  end;

  FBar.Invalidate;
end;

procedure TToolBarLink.Apply(const AInfo: TMenuInfo);
begin
  for var I := 0 to FBar.Items.Count - 1 do
  begin
    var LItem := FBar.Items[I];
    if SameText(LItem.MenuId, AInfo.Id) then
    begin
      LItem.Enabled := AInfo.Enabled;
      LItem.Visible := AInfo.Visible;
      LItem.Checked := AInfo.Checked;
    end;
  end;

  FBar.Invalidate;
end;
{$ENDREGION}

{$REGION 'TNavViewLink'}

constructor TNavViewLink.Create(AView: TNavView);
begin
  inherited Create(AView);

  FView := AView;
end;

procedure TNavViewLink.AddInfos(AInfos: TList<TMenuInfo>; ATarget: TNavItems);
begin
  for var I := 0 to AInfos.Count - 1 do
  begin
    var LInfo := AInfos[I];
    var LItem := ATarget.Add;
    case LInfo.Kind of
      mkSeparator: LItem.Kind := nikSeparator;
      mkGroup: LItem.Kind := nikGroupHeader;
    else
      LItem.Kind := nikItem;
    end;

    LItem.Key := if LInfo.Id <> '' then LInfo.Id else LInfo.Path;
    LItem.MenuId := LInfo.Id;
    LItem.Caption := LInfo.Caption;
    LItem.IconName := LInfo.Icon;
    LItem.Badge := LInfo.Badge;
    LItem.Shortcut := LInfo.Shortcut;
    LItem.Tag := LInfo.Tag;
    LItem.Enabled := LInfo.Enabled;
    LItem.Visible := LInfo.Visible;
    if LInfo.Data.Count > 0 then
    begin
      LItem.UserData := LInfo.Data;
    end;

    if LInfo.Kind = mkGroup then
    begin
      { 섹션 머리글 — 하위는 머리글 아래 같은 줄에 이어 놓는다. }
      AddInfos(LInfo.Items, ATarget);
    end
    else
    begin
      AddInfos(LInfo.Items, LItem.SubItems);
    end;
  end;
end;

procedure TNavViewLink.Fill;
begin
  FView.Items.Clear;
  AddInfos(TMenuManager.Instance.SideItems, FView.Items);
  FView.Rebuild;
end;

procedure TNavViewLink.ApplyTo(AItems: TNavItems; const AInfo: TMenuInfo);
begin
  for var I := 0 to AItems.Count - 1 do
  begin
    var LItem := AItems[I];
    if SameText(LItem.MenuId, AInfo.Id) then
    begin
      LItem.Enabled := AInfo.Enabled;
      LItem.Visible := AInfo.Visible;
    end;

    ApplyTo(LItem.SubItems, AInfo);
  end;
end;

procedure TNavViewLink.Apply(const AInfo: TMenuInfo);
begin
  ApplyTo(FView.Items, AInfo);
  FView.Rebuild;
end;
{$ENDREGION}

{$REGION 'TMenuManagerBinding'}

function FindLink(AOwner: TComponent; AClass: TClass): TMenuViewLink;
begin
  Result := nil;
  for var I := 0 to AOwner.ComponentCount - 1 do
  begin
    if AOwner.Components[I].ClassType = AClass then
    begin
      Exit(TMenuViewLink(AOwner.Components[I]));
    end;
  end;
end;

procedure TMenuManagerBinding.BindMenuBar(ABar: TMenuBar);
begin
  var LLink := FindLink(ABar, TMenuBarLink);
  if LLink = nil then
  begin
    LLink := TMenuBarLink.Create(ABar);
  end;

  LLink.RefreshNow;
end;

procedure TMenuManagerBinding.BindToolBar(ABar: TToolBar);
begin
  var LLink := FindLink(ABar, TToolBarLink);
  if LLink = nil then
  begin
    LLink := TToolBarLink.Create(ABar);
  end;

  LLink.RefreshNow;
end;

procedure TMenuManagerBinding.BindNavView(AView: TNavView);
begin
  var LLink := FindLink(AView, TNavViewLink);
  if LLink = nil then
  begin
    LLink := TNavViewLink.Create(AView);
  end;

  LLink.RefreshNow;
end;
{$ENDREGION}

end.
