/// <summary>
///   TSCSystemToast — 윈도우 <b>알림 센터</b>에 뜨는 시스템 토스트.
///   띄울 수 없는 환경이면 앱 안에서 그리는 <see cref="SCToast.TSCToast"/> 로 되돌아갑니다.
/// </summary>
unit SCToast.Native;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  SCToast;
{$ENDREGION}

type
  /// <summary>시스템 토스트를 띄우려 한 결과.</summary>
  TSCSystemToastResult = (
    /// <summary>알림 센터에 띄웠다.</summary>
    strShown,
    /// <summary>이 윈도우가 WinRT 알림을 지원하지 않는다.</summary>
    strUnsupported,
    /// <summary>
    ///   앱이 <b>AUMID 로 등록되지 않았다</b>. 시작 메뉴 바로가기나 패키지 매니페스트가 필요하다.
    /// </summary>
    strNotRegistered,
    /// <summary>사용자·정책이 이 앱의 알림을 껐다.</summary>
    strDisabled,
    /// <summary>그 밖의 실패(XML 구성·COM 오류 등).</summary>
    strFailed
  );

  /// <summary>
  ///   윈도우 알림 센터에 뜨는 시스템 토스트.
  /// </summary>
  /// <remarks>
  ///   <para>
  ///     주의: 시스템 토스트는 <b>컴포넌트만으로 완결되지 않습니다.</b> 윈도우는 알림을 보낸 앱을
  ///     <b>AUMID</b>(Application User Model ID)로 식별하는데, 그 등록은 <b>설치 프로그램</b>의
  ///     몫입니다(시작 메뉴 바로가기에 AUMID 를 심거나 패키지 매니페스트에 선언).
  ///     등록되지 않은 앱이 알림을 보내면 <b>조용히 사라집니다</b>.
  ///   </para>
  ///   <para>
  ///     그래서 이 클래스는 띄우기 전에 <see cref="CanShow"/> 로 상태를 확인하고, 띄울 수 없으면
  ///     <b>앱 안에서 그리는 토스트로 되돌아갑니다</b>. 알림이 사라지는 것보다 어디에든 보이는
  ///     편이 낫기 때문입니다.
  ///   </para>
  /// </remarks>
  TSCSystemToast = class
  strict private
    class var FAppUserModelId: string;
    class var FFallbackToAppToast: Boolean;

    class constructor Create;
  private
    class function ShowNative(const ATitle, AText: string): TSCSystemToastResult; static;
  public
    /// <summary>
    ///   이 프로세스의 AUMID 를 지정하고 윈도우에도 알립니다(<c>SetCurrentProcessExplicitAppUserModelID</c>).
    ///   토스트를 띄우기 전에 한 번 불러야 합니다.
    /// </summary>
    /// <param name="AId">설치 프로그램이 바로가기에 심은 것과 <b>똑같은</b> 문자열이어야 합니다.</param>
    class procedure Register(const AId: string); static;

    /// <summary>
    ///   지금 시스템 토스트를 띄울 수 있는지 확인합니다. 실제로 띄우지는 않습니다.
    /// </summary>
    /// <returns>띄울 수 있으면 <c>strShown</c>, 아니면 못 띄우는 사유.</returns>
    class function CanShow: TSCSystemToastResult; static;

    /// <summary>
    ///   시스템 토스트를 띄웁니다. 띄울 수 없고 <see cref="FallbackToAppToast"/> 가 켜져 있으면
    ///   앱 안 토스트로 대신 보여 줍니다.
    /// </summary>
    /// <param name="ATitle">굵게 나오는 첫 줄. 비우면 본문만 나옵니다.</param>
    /// <param name="AText">본문.</param>
    /// <param name="AKind">되돌아갔을 때 앱 안 토스트에 쓸 종류.</param>
    /// <returns>실제로 어떻게 처리됐는지. 되돌아간 경우에도 원래의 실패 사유를 돌려줍니다.</returns>
    class function Show(const ATitle, AText: string;
      AKind: TSCToastKind = tkInfo): TSCSystemToastResult; static;

    /// <summary>
    ///   이 프로세스의 AUMID. <see cref="Register"/> 로 설정합니다.
    /// </summary>
    class property AppUserModelId: string read FAppUserModelId;

    /// <summary>
    ///   시스템 토스트를 띄울 수 없을 때 앱 안 토스트로 대신할지 여부(기본 True).
    ///   주의: 끄면 <b>알림이 아무 데도 나오지 않습니다</b>.
    /// </summary>
    class property FallbackToAppToast: Boolean read FFallbackToAppToast write FFallbackToAppToast;
  end;

implementation

{$REGION 'uses'}
uses
  System.Win.ComObj,
  Winapi.Windows,
  Winapi.ActiveX,
  Winapi.Winrt,
  Winapi.CommonTypes,
  Winapi.DataRT,
  Winapi.UI.Notifications,
  SCLog;
{$ENDREGION}

const
  RT_TOAST_MANAGER = 'Windows.UI.Notifications.ToastNotificationManager';
  RT_TOAST_NOTIFICATION = 'Windows.UI.Notifications.ToastNotification';
  RT_XML_DOCUMENT = 'Windows.Data.Xml.Dom.XmlDocument';

function SetCurrentProcessExplicitAppUserModelID(AppID: PWideChar): HRESULT; stdcall;
  external 'shell32.dll' name 'SetCurrentProcessExplicitAppUserModelID';

{ 문자열을 WinRT HSTRING 으로. 반환된 핸들은 호출자가 WindowsDeleteString 으로 지운다.
  주의: RTL 에 TWindowsString 같은 래퍼가 없어 직접 만든다. 지우지 않으면 그대로 샌다. }
function MakeHString(const AText: string): HSTRING;
begin
  Result := 0;
  WindowsCreateString(PWideChar(AText), Length(AText), Result);
end;

{ XML 특수문자를 escape 한다. 제목·본문은 사용자 데이터라 그대로 넣으면 &, < 하나로
  토스트 XML 전체가 깨진다. }
function XmlEscape(const AText: string): string;
begin
  Result := AText
    .Replace('&', '&amp;', [rfReplaceAll])
    .Replace('<', '&lt;', [rfReplaceAll])
    .Replace('>', '&gt;', [rfReplaceAll])
    .Replace('"', '&quot;', [rfReplaceAll]);
end;

{$REGION 'TSCSystemToast'}

class constructor TSCSystemToast.Create;
begin
  FFallbackToAppToast := True;
end;

class procedure TSCSystemToast.Register(const AId: string);
begin
  FAppUserModelId := AId;

  if AId = '' then
  begin
    Exit;
  end;

  { 프로세스에 AUMID 를 박아 둬야 윈도우가 알림을 이 앱의 것으로 인식한다.
    실패해도 치명적이지 않다 — 아래 CanShow 가 어차피 상태를 다시 확인한다. }
  if Failed(SetCurrentProcessExplicitAppUserModelID(PWideChar(AId))) then
  begin
    TSCLog.Instance.Warn(Format('AUMID 설정 실패: %s', [AId]), 'Toast');
  end;
end;

class function TSCSystemToast.CanShow: TSCSystemToastResult;
var
  LStatics: IToastNotificationManagerStatics;
begin
  if FAppUserModelId = '' then
  begin
    Exit(strNotRegistered);
  end;

  try
    var LClassId := MakeHString(RT_TOAST_MANAGER);
    try
      { 주의: RoGetActivationFactory 의 out 은 IInspectable 이다(var 파라미터라 타입이 정확히
        같아야 한다). 받은 뒤 Supports 로 원하는 인터페이스를 얻는다. }
      var LFactoryUnk: IInspectable := nil;
      if not Succeeded(RoGetActivationFactory(LClassId,
        IToastNotificationManagerStatics, LFactoryUnk)) or (LFactoryUnk = nil) or
         not Supports(LFactoryUnk, IToastNotificationManagerStatics, LStatics) then
      begin
        Exit(strUnsupported);
      end;
    finally
      WindowsDeleteString(LClassId);
    end;

    var LAumid := MakeHString(FAppUserModelId);
    var LNotifier: IToastNotifier := nil;
    try
      LNotifier := LStatics.CreateToastNotifier(LAumid);
    finally
      WindowsDeleteString(LAumid);
    end;

    if LNotifier = nil then
    begin
      Exit(strNotRegistered);
    end;

    { 주의: 여기가 핵심이다. Setting 을 보면 "보내도 뜨는가"를 추측이 아니라 확인할 수 있다.
      등록되지 않았거나 사용자가 껐으면 여기서 걸러진다. }
    case LNotifier.Setting of
      NotificationSetting.Enabled:
        begin
          Result := strShown;
        end;

      NotificationSetting.DisabledForApplication,
      NotificationSetting.DisabledForUser,
      NotificationSetting.DisabledByGroupPolicy:
        begin
          Result := strDisabled;
        end;

      else
        begin
          { DisabledByManifest — 매니페스트에 알림 선언이 없다. 등록 문제로 본다. }
          Result := strNotRegistered;
        end;
    end;
  except
    on E: Exception do
    begin
      TSCLog.Instance.Warn(Format('시스템 토스트 확인 실패 (%s: %s)',
        [E.ClassName, E.Message]), 'Toast');
      Result := strUnsupported;
    end;
  end;
end;

class function TSCSystemToast.ShowNative(const ATitle, AText: string): TSCSystemToastResult;
var
  LStatics: IToastNotificationManagerStatics;
  LFactory: IToastNotificationFactory;
  LInspectable: IInspectable;
  LDoc: Xml_Dom_IXmlDocument;
  LDocIO: Xml_Dom_IXmlDocumentIO;
begin

  try
    var LClassId := MakeHString(RT_TOAST_MANAGER);
    try
      { 주의: RoGetActivationFactory 의 out 은 IInspectable 이다(var 파라미터라 타입이 정확히
        같아야 한다). 받은 뒤 Supports 로 원하는 인터페이스를 얻는다. }
      var LFactoryUnk: IInspectable := nil;
      if not Succeeded(RoGetActivationFactory(LClassId,
        IToastNotificationManagerStatics, LFactoryUnk)) or (LFactoryUnk = nil) or
         not Supports(LFactoryUnk, IToastNotificationManagerStatics, LStatics) then
      begin
        Exit(strUnsupported);
      end;
    finally
      WindowsDeleteString(LClassId);
    end;

    { 템플릿 XML 을 직접 만든다 — GetTemplateContent 로 받아 노드를 찾아 채우는 것보다
      짧고, 제목 유무에 따라 줄 수를 바꾸기도 쉽다. }
    var LXml := '<toast><visual><binding template="ToastGeneric">';
    if ATitle <> '' then
    begin
      LXml := LXml + '<text>' + XmlEscape(ATitle) + '</text>';
    end;

    LXml := LXml + '<text>' + XmlEscape(AText) + '</text>';
    LXml := LXml + '</binding></visual></toast>';

    var LDocId := MakeHString(RT_XML_DOCUMENT);
    try
      if not Succeeded(RoActivateInstance(LDocId, LInspectable)) or (LInspectable = nil) then
      begin
        Exit(strUnsupported);
      end;
    finally
      WindowsDeleteString(LDocId);
    end;

    if not Supports(LInspectable, Xml_Dom_IXmlDocument, LDoc) then
    begin
      Exit(strFailed);
    end;

    if not Supports(LInspectable, Xml_Dom_IXmlDocumentIO, LDocIO) then
    begin
      Exit(strFailed);
    end;

    var LXmlH := MakeHString(LXml);
    try
      LDocIO.LoadXml(LXmlH);
    finally
      WindowsDeleteString(LXmlH);
    end;

    var LNotifId := MakeHString(RT_TOAST_NOTIFICATION);
    try
      var LNotifUnk: IInspectable := nil;
      if not Succeeded(RoGetActivationFactory(LNotifId,
        IToastNotificationFactory, LNotifUnk)) or (LNotifUnk = nil) or
         not Supports(LNotifUnk, IToastNotificationFactory, LFactory) then
      begin
        Exit(strUnsupported);
      end;
    finally
      WindowsDeleteString(LNotifId);
    end;

    var LToast := LFactory.CreateToastNotification(LDoc);
    if LToast = nil then
    begin
      Exit(strFailed);
    end;

    var LAumid := MakeHString(FAppUserModelId);
    var LNotifier: IToastNotifier := nil;
    try
      LNotifier := LStatics.CreateToastNotifier(LAumid);
    finally
      WindowsDeleteString(LAumid);
    end;

    if LNotifier = nil then
    begin
      Exit(strNotRegistered);
    end;

    LNotifier.Show(LToast);
    Result := strShown;
  except
    on E: Exception do
    begin
      TSCLog.Instance.Warn(Format('시스템 토스트 표시 실패 (%s: %s)',
        [E.ClassName, E.Message]), 'Toast');
      Result := strFailed;
    end;
  end;
end;

class function TSCSystemToast.Show(const ATitle, AText: string;
  AKind: TSCToastKind): TSCSystemToastResult;
begin
  Result := CanShow;

  if Result = strShown then
  begin
    Result := ShowNative(ATitle, AText);
  end;

  if Result = strShown then
  begin
    Exit;
  end;

  { 띄우지 못했다 — 알림이 사라지는 것보다 앱 안에서라도 보이는 편이 낫다. }
  if not FFallbackToAppToast then
  begin
    Exit;
  end;

  var LInfo := TSCToastInfo.Create(AText);
  LInfo.Title := ATitle;
  LInfo.Kind := AKind;

  { 주의: 앱 안 토스트는 창이라 메인 스레드에서 만든다 — 작업 스레드(다운로드를 마친 TTask 등)에서 부르면 메시지
    루프 없는 스레드에 창이 생겨 닫히지도 사라지지도 않고, 토스트 목록을 메인 스레드와 동시에 건드린다. 작업 스레드는 COM
    초기화가 없어 시스템 토스트가 실패하므로 이 길로 오기 쉽다. }
  if TThread.CurrentThread.ThreadID <> MainThreadID then
  begin
    TThread.Queue(nil,
      procedure
      begin
        TSCToast.Show(LInfo);
      end);

    Exit;
  end;

  TSCToast.Show(LInfo);
end;

{$ENDREGION}

end.
