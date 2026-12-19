program MenuActionsApp;

{ MenuActionsApp <package folder> <report.txt>: what a menu item does when it is clicked - an action named in its
  JSON ("action": package | form | url | custom). One line per check, "ok" or "FAIL"; exit code 1 when one fails.
  The package is tests\modulemanager\pkg (ScreenPkg.fpl), built before. }

{$APPTYPE GUI}

uses
  SysUtils, Classes, Generics.Collections, Winapi.Windows, Vcl.Base.Forms, Vcl.WinForms, Vcl.Forms,
  Vcl.MenuManager, Vcl.MenuForms, Vcl.MenuActions, Vcl.MenuWebAction, Vcl.ModuleManager, Vcl.Edge;

type
  { a form built into this program: the menu makes it by its class name }
  TInlineScreen = class(TForm, IMenuTarget)
  public
    Level: string;
    procedure MenuOpened(const AInfo: TMenuInfo);
    procedure AfterConstruction; override;
    destructor Destroy; override;
    procedure DoShow; override;
  end;

var
  Live: TList<TInlineScreen>;
  Failed: Integer;
  Report: TStringList;
  Menu: TMenuManager;

procedure TInlineScreen.AfterConstruction;
begin
  inherited AfterConstruction;
  Live.Add(Self);
end;

destructor TInlineScreen.Destroy;
begin
  Live.Remove(Self);
  inherited Destroy;
end;

procedure TInlineScreen.MenuOpened(const AInfo: TMenuInfo);
begin
  Level := AInfo.Str('level');
  if AInfo.Bool('autoclose') then
    Tag := 1;
end;

procedure TInlineScreen.DoShow;
begin
  inherited DoShow;
  if Tag = 1 then
    ModalResult := mrOk;
end;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  if AOk then
    Report.Add('ok ' + AName)
  else
  begin
    Report.Add('FAIL ' + AName + ': ' + ADetail);
    Inc(Failed);
  end;
end;

procedure Settle;
begin
  for var I := 1 to 8 do
  begin
    Application.ProcessMessages;
    Sleep(20);
  end;
end;

{ clicks the item and tells the error it raised ('' when none) }
function ClickError(const AId: string): string;
begin
  Result := '';
  try
    Menu.Click(AId);
  except
    on E: EMenuError do
      Result := E.Message;
  end;
end;

function OpenForms(const AClassName: string): Integer;
begin
  Result := Live.Count;
end;

function FirstForm(const AClassName: string): TInlineScreen;
begin
  Result := nil;
  if Live.Count > 0 then
    Result := Live[0];
end;

{ a package's form is not ours to hold: find its window by caption, close it as the user would }
function FindByCaption(const ACaption: string): HWND;
begin
  Result := FindWindowW(nil, PWideChar(ACaption));
end;

const
  MenuJson = '{ "main": [' +
    '{ "id": "c.ok",      "caption": "custom",   "action": "custom", "handler": "audit", "level": "7" },' +
    '{ "id": "c.nohand",  "caption": "nohand",   "action": "custom" },' +
    '{ "id": "c.unknown", "caption": "unknown",  "action": "custom", "handler": "nobody" },' +
    '{ "id": "c.kind",    "caption": "kind",     "action": "mine", "text": "hello" },' +
    '{ "id": "c.none",    "caption": "none",     "action": "nothing-registered" },' +
    '{ "id": "f.inline",  "caption": "inline",   "action": "form", "form": "TInlineScreen", "level": "3" },' +
    '{ "id": "f.short",   "caption": "short",    "action": "form", "form": "InlineScreen", "multiple": true },' +
    '{ "id": "f.modal",   "caption": "modal",    "action": "form", "form": "TInlineScreen", "mode": "modal", "autoclose": true },' +
    '{ "id": "f.bad",     "caption": "bad",      "action": "form", "form": "TNoSuchForm" },' +
    '{ "id": "f.mode",    "caption": "badmode",  "action": "form", "form": "TInlineScreen", "mode": "floating" },' +
    '{ "id": "f.made",    "caption": "made",     "action": "form", "form": "made-by-factory", "title": "Titled" },' +
    '{ "id": "p.open",    "caption": "pkg",      "action": "package", "package": "ScreenPkg", "form": "OrderScreen", "level": "9" },' +
    '{ "id": "p.modal",   "caption": "pkgmodal", "action": "package", "package": "ScreenPkg", "form": "OrderScreen", "mode": "modal", "autoclose": true },' +
    '{ "id": "p.nopkg",   "caption": "nopkg",    "action": "package", "form": "OrderScreen" },' +
    '{ "id": "u.nourl",   "caption": "nourl",    "action": "url" },' +
    '{ "id": "u.script",  "caption": "script",   "action": "url", "url": "javascript:alert(1)" },' +
    '{ "id": "u.file",    "caption": "file",     "action": "url", "url": "file:///C:/Windows/win.ini" },' +
    '{ "id": "u.target",  "caption": "target",   "action": "url", "url": "https://example.com/", "target": "tab" },' +
    '{ "id": "u.auth",    "caption": "auth",     "action": "url", "url": "http://127.0.0.1:1/home", "auth": "nobody" },' +
    '{ "id": "u.login",   "caption": "login",    "action": "url", "url": "http://127.0.0.1:1/home", "auth": "sso", "title": "Intranet" }' +
    '] }';

procedure RunCustom;
begin
  var Seen := 0;
  var SeenText := '';
  var SeenLevel := '';
  Menu.RegisterAction('audit',
    procedure(const AInfo: TMenuInfo; ASource: TObject)
    begin
      Inc(Seen);
      SeenLevel := AInfo.Str('level');
    end);
  Menu.RegisterAction('mine',
    procedure(const AInfo: TMenuInfo; ASource: TObject)
    begin
      SeenText := AInfo.Str('text');
    end);

  Check('custom: the named handler runs with the item''s keys', (ClickError('c.ok') = '') and (Seen = 1) and (SeenLevel = '7'), SeenLevel);
  Check('custom: no handler key is an error', ClickError('c.nohand') <> '');
  Check('custom: an unregistered handler name is an error', ClickError('c.unknown') <> '');
  Check('own kind: the action name is the handler', (ClickError('c.kind') = '') and (SeenText = 'hello'), SeenText);
  Check('unknown action is an error', ClickError('c.none') <> '');
  Check('HasAction', Menu.HasAction('package') and Menu.HasAction('FORM') and Menu.HasAction('url') and not Menu.HasAction('nope'));

  { the per-id handler and OnClick still run, with the action between them }
  var Order := '';
  Menu.Handle('c.ok', procedure(const AInfo: TMenuInfo; ASource: TObject) begin Order := Order + 'H'; end);
  Menu.RegisterAction('audit', procedure(const AInfo: TMenuInfo; ASource: TObject) begin Order := Order + 'A'; end);
  Menu.OnClick := procedure(const AInfo: TMenuInfo; ASource: TObject) begin Order := Order + 'C'; end;
  Menu.Click('c.ok');
  Menu.OnClick := nil;
  Check('order: handler, action, OnClick', Order = 'HAC', Order);
end;

procedure RunForms;
begin
  RegisterClass(TInlineScreen);
  Check('form: unknown class is an error', ClickError('f.bad') <> '');
  Check('form: unknown mode is an error', ClickError('f.mode') <> '');

  Menu.Click('f.inline');
  var Form := FirstForm('TInlineScreen');
  Check('form: made from its registered class, given the item', (Form <> nil) and Form.Visible and (Form.Level = '3'));
  Menu.Click('f.inline');
  Check('form: same menu brings the open one forward', OpenForms('TInlineScreen') = 1);
  Form.Close;
  Settle;
  Check('form: closing frees it', OpenForms('TInlineScreen') = 0);
  Menu.Click('f.inline');
  Check('form: opens again after closing', OpenForms('TInlineScreen') = 1);
  FirstForm('TInlineScreen').Close;
  Settle;

  Menu.Click('f.short');
  Menu.Click('f.short');
  Check('form: short class name, multiple opens another', OpenForms('TInlineScreen') = 2);
  while FirstForm('TInlineScreen') <> nil do
  begin
    FirstForm('TInlineScreen').Close;
    Settle;
  end;

  Menu.Click('f.modal');
  Settle;
  Check('form: modal returns and frees', OpenForms('TInlineScreen') = 0);

  TMenuActions.RegisterForm('made-by-factory',
    function: TWinForm
    begin
      Result := TInlineScreen.CreateNew(nil);
    end);
  Menu.Click('f.made');
  var Made := FirstForm('TInlineScreen');
  Check('form: a registered factory, title key', (Made <> nil) and (Made.Caption = 'Titled'));
  Made.Close;
  Settle;
end;

procedure RunPackage(const AFolder: string);
begin
  var Manager := TFormManager.Instance;
  Manager.ModulePath := AFolder;
  Check('package: missing keys are an error', ClickError('p.nopkg') <> '');

  Menu.Click('p.open');
  Settle;
  Check('package: loaded and form shown with the item''s keys', Manager.IsLoaded('ScreenPkg') and
    (Manager.UseCount('ScreenPkg') = 1) and (FindByCaption('Order#9') <> 0));
  Menu.Click('p.open');
  Check('package: same menu brings the open one forward', Manager.UseCount('ScreenPkg') = 1);
  SendMessage(FindByCaption('Order#9'), WM_CLOSE, 0, 0);
  Settle;
  Check('package: closing the form unloads the package', not Manager.IsLoaded('ScreenPkg'));

  Menu.Click('p.modal');
  Settle;
  Check('package: modal returns, package unloaded', not Manager.IsLoaded('ScreenPkg'));
end;

procedure RunUrl;
begin
  Check('url: missing url is an error', ClickError('u.nourl') <> '');
  Check('url: javascript: is refused', ClickError('u.script') <> '');
  Check('url: file: is refused', ClickError('u.file') <> '');
  Check('url: unknown target is an error', ClickError('u.target') <> '');
  Check('url: allowed schemes', TMenuWebAction.IsAllowedUrl('https://a.b/') and TMenuWebAction.IsAllowedUrl(' HTTP://a.b') and
    not TMenuWebAction.IsAllowedUrl('ftp://a.b') and not TMenuWebAction.IsAllowedUrl('about:blank'));

  if not TWebView.IsRuntimeInstalled then
  begin
    Check('url: auth window (skipped: no WebView2 runtime)', True);
    Check('url: unknown login handler (skipped: no WebView2 runtime)', True);
    Exit;
  end;

  Check('url: unknown login handler is an error', ClickError('u.auth') <> '');

  var Called := 0;
  var Request: IMenuWebRequest := nil;
  TMenuWebAction.RegisterAuthenticator('sso',
    procedure(const ARequest: IMenuWebRequest)
    begin
      Inc(Called);
      Request := ARequest;
    end);
  Menu.Click('u.login');
  for var I := 1 to 150 do
  begin
    if Called > 0 then
      Break;
    Application.ProcessMessages;
    Sleep(20);
  end;

  Check('url: login handler runs once the web view is ready', (Called = 1) and (Request <> nil) and (Request.Web <> nil) and
    (Request.Url = 'http://127.0.0.1:1/home') and (Request.Info.Id = 'u.login'), IntToStr(Called));
  Check('url: the browser window is open', FindByCaption('Intranet') <> 0);
  if Request <> nil then
  begin
    Request.Fail;
    Request := nil;
  end;
  Settle;
  Check('url: failing the login closes the window', FindByCaption('Intranet') = 0);
end;

procedure Run(const AFolder: string);
begin
  Live := TList<TInlineScreen>.Create;
  Menu := TMenuManager.Instance;
  Menu.LoadFromJson(MenuJson);
  RunCustom;
  RunForms;
  RunPackage(AFolder);
  RunUrl;
  Menu.Clear;
  Live.Free;
end;

begin
  Report := TStringList.Create;
  try
    Application.Initialize;
    Application.Unattended := True;
    if ParamCount >= 1 then
      Run(ParamStr(1))
    else
      Check('package folder argument', False, 'none');
  except
    on E: Exception do
    begin
      Report.Add('FAIL exception: ' + E.ClassName + ': ' + E.Message);
      Inc(Failed);
    end;
  end;

  if ParamCount >= 2 then
    Report.SaveToFile(ParamStr(2));
  ExitCode := if Failed > 0 then 1 else 0;
end.
