(******************************************************************************
  Vcl.MenuForms — 메뉴 동작이 폼을 <b>띄우는</b> 공통 길.

  모델리스/모달 정하기, 같은 메뉴로 이미 떠 있는 폼을 앞으로 가져오기, 닫으면 해제하기, 폼에 눌린 항목의 정보 넘기기를
  한 곳에 둔다(<c>Vcl.MenuActions</c> 의 패키지·내장 폼, <c>Vcl.MenuWebAction</c> 의 브라우저 창이 같이 쓴다).

  항목의 자유 키: <c>"mode"</c>: <c>modeless</c>(기본) / <c>modal</c> · <c>"title"</c>: 창 제목 ·
  <c>"multiple"</c>: true 면 이미 떠 있어도 또 연다.
*****************************************************************************)
unit Vcl.MenuForms;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Winapi.Windows,   { 주의: 여기에도 TMenuInfo 가 있다 — Vcl.MenuManager 가 뒤에 와야 우리 것이 된다 }
  Vcl.WinForms,
  Vcl.MenuManager;
{$ENDREGION}

resourcestring
  SMenuFormsModeFormat = '메뉴 "%s": 알 수 없는 mode "%s" (modeless, modal).';

type
  /// <summary>
  ///   메뉴로 열린 폼이 구현하면 보이기 직전에 눌린 항목의 정보를 받는다 — 폼이 자기 매개변수를 항목 JSON 의
  ///   자유 키에서 읽는 길이다.
  /// </summary>
  IMenuTarget = interface
    ['{8A3D5E1C-6B72-4F09-9C4A-2E7B1D0F5A63}']
    /// <summary>폼이 보이기 직전. <paramref name="AInfo"/> 는 메뉴 정의를 다시 읽기 전까지만 유효하니, 쥐려면 값을 복사한다.</summary>
    procedure MenuOpened(const AInfo: TMenuInfo);
  end;

  /// <summary>메뉴가 폼을 띄우는 공통 도우미. 정적 클래스 — 직접 만들지 않는다.</summary>
  TMenuForms = class sealed
  strict private
    class var FOpen: TObjectDictionary<string, TComponent>;
    class constructor Create;
    class destructor Destroy;
  public
    /// <summary>이 항목의 <c>mode</c> 가 모달인지(아니면 모델리스). 알 수 없는 값은 예외.</summary>
    class function IsModal(const AInfo: TMenuInfo): Boolean; static;
    /// <summary>
    ///   같은 메뉴로 이미 떠 있는 모델리스 폼이 있으면 앞으로 가져오고 True(<c>multiple</c> 이거나 모달이면 아무 일도 안 하고 False).
    /// </summary>
    class function BringExisting(const AInfo: TMenuInfo): Boolean; static;
    /// <summary>폼에 제목(<c>title</c>)을 주고 <see cref="IMenuTarget"/> 이면 항목 정보를 넘긴다.</summary>
    class procedure Prepare(const AInfo: TMenuInfo; AForm: TWinForm); static;
    /// <summary>
    ///   폼을 띄운다. 모달이면 닫힐 때까지 기다리고 해제한다. 모델리스는 기록해 두고(같은 메뉴 재사용) 닫히면 스스로
    ///   해제되게 한다(폼이 <c>OnClose</c> 를 이미 정했다면 그 결정을 따른다). <paramref name="AForm"/> 의 소유는 이 호출이 가져간다.
    /// </summary>
    class procedure Present(const AInfo: TMenuInfo; AForm: TWinForm); static;
    /// <summary>폼이 사라질 때 기록을 뺀다(내부용 — 낡은 기록만 뺀다).</summary>
    class procedure Forget(const AKey: string; AWatch: TObject); static;
  end;

implementation

{$REGION 'uses'}
uses
  System.Lang,
  Vcl.Base.Forms;
{$ENDREGION}

type
  { 띄워 둔 폼을 메뉴 ID 로 기억한다 — 폼이 사라지면 알아서 빠진다. }
  TOpenFormWatch = class(TComponent)
  strict private
    FForm: TWinForm;
    FKey: string;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    constructor Create(const AKey: string; AForm: TWinForm); reintroduce;
    property Form: TWinForm read FForm;
  end;

  { 닫으면 해제 — 모델리스 폼의 OnClose. 상태가 없어 하나를 나눠 쓴다. }
  TFormCloser = class
  public
    procedure Closing(ASender: TObject; var AAction: TCloseAction);
  end;

var
  GCloser: TFormCloser;

procedure TFormCloser.Closing(ASender: TObject; var AAction: TCloseAction);
begin
  AAction := caFree;
end;

constructor TOpenFormWatch.Create(const AKey: string; AForm: TWinForm);
begin
  inherited Create(nil);

  FKey := AKey;
  FForm := AForm;
  AForm.FreeNotification(Self);
end;

procedure TOpenFormWatch.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);

  if (AOperation = opRemove) and (AComponent = FForm) then
  begin
    FForm := nil;
    { 자기를 사전에서 빼면 해제되므로 알림 안에서 하지 않고 미룬다. }
    var LKey := FKey;
    var LSelf: TObject := Self;
    TThread.ForceQueue(nil,
      procedure
      begin
        TMenuForms.Forget(LKey, LSelf);
      end);
  end;
end;

{$REGION 'TMenuForms'}

class constructor TMenuForms.Create;
begin
  FOpen := TObjectDictionary<string, TComponent>.Create([doOwnsValues]);
end;

class destructor TMenuForms.Destroy;
begin
  FreeAndNil(FOpen);
end;

class function TMenuForms.IsModal(const AInfo: TMenuInfo): Boolean;
begin
  var LMode := LowerCase(AInfo.Str('mode', 'modeless'));
  Result := LMode = 'modal';
  if not Result and (LMode <> 'modeless') then
  begin
    raise EMenuError.Create(SRes(@SMenuFormsModeFormat, [AInfo.Id, AInfo.Str('mode')]));
  end;
end;

class function TMenuForms.BringExisting(const AInfo: TMenuInfo): Boolean;
var
  LWatch: TComponent;
begin
  Result := False;
  if AInfo.Bool('multiple') or IsModal(AInfo) then
  begin
    Exit;
  end;

  if FOpen.TryGetValue(LowerCase(AInfo.Id), LWatch) and (TOpenFormWatch(LWatch).Form <> nil) then
  begin
    var LForm := TOpenFormWatch(LWatch).Form;
    if IsIconic(LForm.Handle) then
    begin
      ShowWindow(LForm.Handle, SW_RESTORE);
    end;

    SetForegroundWindow(LForm.Handle);
    Result := True;
  end;
end;

class procedure TMenuForms.Forget(const AKey: string; AWatch: TObject);
var
  LWatch: TComponent;
begin
  { 같은 키로 새 폼이 이미 들어왔다면 그 기록은 두고, 낡은 기록만 뺀다. }
  if (FOpen <> nil) and FOpen.TryGetValue(LowerCase(AKey), LWatch) and (TObject(LWatch) = AWatch) then
  begin
    FOpen.Remove(LowerCase(AKey));
  end;
end;

class procedure TMenuForms.Prepare(const AInfo: TMenuInfo; AForm: TWinForm);
var
  LTarget: IMenuTarget;
begin
  var LTitle := AInfo.Str('title');
  if LTitle <> '' then
  begin
    AForm.Caption := LTitle;
  end;

  if Supports(AForm, IMenuTarget, LTarget) then
  begin
    LTarget.MenuOpened(AInfo);
  end;
end;

class procedure TMenuForms.Present(const AInfo: TMenuInfo; AForm: TWinForm);
begin
  var LModal: Boolean;
  try
    LModal := IsModal(AInfo);
  except
    AForm.Free;
    raise;
  end;

  Prepare(AInfo, AForm);
  if LModal then
  begin
    try
      AForm.ShowModal;
    finally
      AForm.Free;
    end;
    Exit;
  end;

  if not Assigned(AForm.OnClose) then
  begin
    AForm.OnClose := GCloser.Closing;
  end;

  if not AInfo.Bool('multiple') then
  begin
    FOpen.AddOrSetValue(LowerCase(AInfo.Id), TOpenFormWatch.Create(AInfo.Id, AForm));
  end;

  AForm.Show;
end;
{$ENDREGION}

initialization
  GCloser := TFormCloser.Create;

finalization
  FreeAndNil(GCloser);

end.
