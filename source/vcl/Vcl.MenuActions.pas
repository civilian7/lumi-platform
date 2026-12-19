(******************************************************************************
  Vcl.MenuActions — 메뉴 항목이 눌렸을 때 <b>폼을 띄우는</b> 기본 동작.

  <c>TMenuManager</c> 는 항목의 <c>"action"</c> 키로 등록된 동작을 실행한다. 이 유닛이 그 가운데 폼을 띄우는 둘을 등록한다
  (<c>uses Vcl.MenuActions</c> 만으로 켜진다):

    package — 패키지(.fpl)를 로드해 그 안의 폼을 만들어 띄운다(<c>TFormManager</c>).
      { "id": "orders", "caption": "주문", "action": "package", "package": "OrderPkg", "form": "OrderScreen" }
      "mode": "modeless"(기본) | "modal" · "title": 창 제목 · "multiple": true 면 이미 떠 있어도 또 연다
      "screen": "화면ID" 를 <c>package</c>/<c>form</c> 대신 쓰면 <c>TFormManager.RegisterScreen</c> 으로 등록한 화면을 연다.

    form — exe 에 내장된 폼을 만들어 띄운다.
      { "id": "settings", "caption": "설정", "action": "form", "form": "TSettingsForm", "mode": "modal" }
      폼은 <c>RegisterClass</c> 로 등록된 클래스 이름이거나 <see cref="TMenuActions.RegisterForm"/> 으로 등록한 이름이다.

  띄운 폼이 <see cref="IMenuTarget"/>(<c>Vcl.MenuForms</c>)을 구현하면 보이기 직전에 <c>MenuOpened</c> 로 눌린 항목의 정보(자유 키 포함)를
  받는다 — 폼이 자기 매개변수를 항목 JSON 에서 읽는 길이다.
*****************************************************************************)
unit Vcl.MenuActions;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.WinForms,
  Vcl.MenuManager,
  Vcl.MenuForms;
{$ENDREGION}

resourcestring
  SMenuActionKeyMissingFormat = '메뉴 "%s": action "%s" 에는 "%s" 키가 필요합니다.';
  SMenuActionFormUnknownFormat = '메뉴 "%s": 내장 폼 "%s" 을(를) 찾을 수 없습니다(RegisterClass 또는 RegisterForm).';

type
  /// <summary>내장 폼을 만드는 공장.</summary>
  TMenuFormFactory = reference to function: TWinForm;

  /// <summary>
  ///   패키지 폼·내장 폼 동작. 정적 클래스 — 직접 만들지 않는다.
  /// </summary>
  TMenuActions = class sealed
  strict private
    class var FFactories: TDictionary<string, TMenuFormFactory>;
    class constructor Create;
    class destructor Destroy;
    class procedure OpenPackage(const AInfo: TMenuInfo; ASource: TObject); static;
    class procedure OpenBuiltIn(const AInfo: TMenuInfo; ASource: TObject); static;
    class function  CreateBuiltIn(const AInfo: TMenuInfo): TWinForm; static;
  public
    /// <summary>
    ///   이름으로 내장 폼의 공장을 등록한다(<c>action: "form"</c> 의 <c>form</c> 값). 등록하지 않아도 <c>RegisterClass</c> 로
    ///   등록된 폼 클래스는 클래스 이름(<c>T</c> 를 뺀 이름도)으로 찾는다.
    /// </summary>
    class procedure RegisterForm(const AName: string; const AFactory: TMenuFormFactory); static;
    /// <summary>
    ///   <c>package</c>·<c>form</c> 동작을 <c>TMenuManager</c> 에 등록한다. 이 유닛의 initialization 이 이미 부르므로
    ///   보통 부를 일이 없다.
    /// </summary>
    class procedure Install; static;
    /// <summary>등록한 동작을 뺀다(유닛 종료가 부른다).</summary>
    class procedure Uninstall; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.Lang,
  Vcl.ModuleManager;
{$ENDREGION}

{$REGION 'TMenuActions'}

class constructor TMenuActions.Create;
begin
  FFactories := TDictionary<string, TMenuFormFactory>.Create;
end;

class destructor TMenuActions.Destroy;
begin
  FreeAndNil(FFactories);
end;

class procedure TMenuActions.RegisterForm(const AName: string; const AFactory: TMenuFormFactory);
begin
  FFactories.AddOrSetValue(LowerCase(AName), AFactory);
end;

class procedure TMenuActions.Install;
begin
  TMenuManager.Instance.RegisterAction('package', OpenPackage);
  TMenuManager.Instance.RegisterAction('form', OpenBuiltIn);
end;

class procedure TMenuActions.Uninstall;
begin
  if TMenuManager.Instance <> nil then
  begin
    TMenuManager.Instance.UnregisterAction('package');
    TMenuManager.Instance.UnregisterAction('form');
  end;
end;

class procedure TMenuActions.OpenPackage(const AInfo: TMenuInfo; ASource: TObject);
begin
  var LScreen := AInfo.Str('screen');
  var LPackage := AInfo.Str('package');
  var LFormName := AInfo.Str('form');
  if (LScreen = '') and (LPackage = '') then
  begin
    raise EMenuError.Create(SRes(@SMenuActionKeyMissingFormat, [AInfo.Id, 'package', 'package']));
  end;

  if (LScreen = '') and (LFormName = '') then
  begin
    raise EMenuError.Create(SRes(@SMenuActionKeyMissingFormat, [AInfo.Id, 'package', 'form']));
  end;

  { 이미 떠 있으면 앞으로 — 새로 만들지 않는다. }
  if TMenuForms.BringExisting(AInfo) then
  begin
    Exit;
  end;

  if TMenuForms.IsModal(AInfo) then
  begin
    if LScreen <> '' then
    begin
      var LResolved := TFormManager.Instance.GetScreenInfo(LScreen);
      LPackage := LResolved.PackageName;
      LFormName := LResolved.FormName;
    end;

    var LInfo := AInfo;
    TFormManager.Instance.ShowModalForm(LPackage, LFormName,
      procedure(AForm: TWinForm)
      begin
        TMenuForms.Prepare(LInfo, AForm);
      end);
    Exit;
  end;

  var LForm: TWinForm;
  if LScreen <> '' then
  begin
    LForm := TFormManager.Instance.OpenScreen(LScreen);
  end
  else
  begin
    LForm := TFormManager.Instance.Open(LPackage, LFormName);
  end;

  TMenuForms.Present(AInfo, LForm);
end;

class function TMenuActions.CreateBuiltIn(const AInfo: TMenuInfo): TWinForm;
var
  LFactory: TMenuFormFactory;
begin
  var LName := AInfo.Str('form');
  if LName = '' then
  begin
    raise EMenuError.Create(SRes(@SMenuActionKeyMissingFormat, [AInfo.Id, 'form', 'form']));
  end;

  if FFactories.TryGetValue(LowerCase(LName), LFactory) then
  begin
    Exit(LFactory());
  end;

  { 등록된 클래스 — 'TSettingsForm' 도 'SettingsForm' 도 받는다. }
  var LClass := GetClass(LName);
  if LClass = nil then
  begin
    LClass := GetClass('T' + LName);
  end;

  if (LClass = nil) or not LClass.InheritsFrom(TWinForm) then
  begin
    raise EMenuError.Create(SRes(@SMenuActionFormUnknownFormat, [AInfo.Id, LName]));
  end;

  Result := TWinFormClass(LClass).Create(nil);
end;

class procedure TMenuActions.OpenBuiltIn(const AInfo: TMenuInfo; ASource: TObject);
begin
  if TMenuForms.BringExisting(AInfo) then
  begin
    Exit;
  end;

  TMenuForms.Present(AInfo, CreateBuiltIn(AInfo));
end;
{$ENDREGION}

initialization
  TMenuActions.Install;

finalization
  { 주의: 이 패키지가 내려가기 전에 등록을 뺀다 — 처리기의 해제 코드는 이 패키지 안에 있어, 관리자(vclctrls)가 나중에
    사전을 비우다 사라진 코드를 부르면 접근 위반이다(디자인 호스트가 패키지를 내릴 때 죽던 원인). }
  TMenuActions.Uninstall;

end.
