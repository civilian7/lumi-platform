program ModuleManagerApp;

{ ModuleManagerApp <package folder> <report.txt>: the form manager loads a business package (.fpl), makes its forms
  by name, and unloads the package when its last form is gone. One line per check, "ok" or "FAIL"; exit code 1
  when one fails. The package is tests\modulemanager\pkg (ScreenPkg.fpl), built before. }

{$APPTYPE GUI}

uses
  SysUtils, Classes, Vcl.Base.Forms, Vcl.WinForms, Vcl.Forms, Vcl.ModuleManager;

var
  Failed: Integer;
  Report: TStringList;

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

{ the manager unloads from the message queue - let it run }
procedure Settle;
begin
  for var I := 1 to 5 do
  begin
    Application.ProcessMessages;
    Sleep(20);
  end;
end;

function OpenCancelled: Boolean;
begin
  Result := False;
  try
    TFormManager.Instance.Open('ScreenPkg', 'OrderScreen');
  except
    on E: EModuleLoadCancelled do
      Result := Pos('too old', E.Message) > 0;
  end;
end;

function OpenFails(const APackage: string): Boolean;
begin
  Result := False;
  try
    TFormManager.Instance.Open(APackage, 'X');
  except
    on EFileNotFoundException do
      Result := True;
  end;
end;

procedure Run(const AFolder: string);
begin
  var Manager := TFormManager.Instance;
  Manager.ModulePath := AFolder;
  Check('default extension is .fpl', Manager.PackageExtension = '.fpl', Manager.PackageExtension);
  Check('not loaded yet', not Manager.IsLoaded('ScreenPkg'));

  var Form := Manager.Open('ScreenPkg', 'OrderScreen');
  Check('open: package loaded, form made', Manager.IsLoaded('ScreenPkg') and (Form <> nil) and
    (Form.ClassName = 'TOrderScreen') and (Form.Caption = 'Order'));
  Check('use count is the form', Manager.UseCount('ScreenPkg') = 1, IntToStr(Manager.UseCount('ScreenPkg')));

  var Second := Manager.Open('ScreenPkg', 'OrderScreen');
  Check('two forms: counted', Manager.UseCount('ScreenPkg') = 2);
  Second.Free;
  Settle;
  Check('one form left: stays loaded', Manager.IsLoaded('ScreenPkg') and (Manager.UseCount('ScreenPkg') = 1));

  Form.Free;
  Settle;
  Check('last form gone: package unloaded', not Manager.IsLoaded('ScreenPkg'));

  { a screen by its id, with the IScreen hook }
  Manager.RegisterScreen('orders.edit', 'ScreenPkg', 'OrderScreen');
  var Screen := Manager.OpenScreen('orders.edit');
  var Activated: IScreen;
  Check('screen: opened and activated', Supports(Screen, IScreen, Activated) and (Screen.Caption = 'Order*') and
    (Activated.GetCaption = 'screen:Order*'), Screen.Caption);
  { an interface held on a package's form must be let go before the form and its package are: its release is the
    package's code }
  Activated := nil;
  Screen.Free;
  Settle;
  Check('screen closed: unloaded again', not Manager.IsLoaded('ScreenPkg'));

  { closing a form that was opened by name frees it, so the package follows }
  var Shown := Manager.Open('ScreenPkg', 'OrderScreen');
  Shown.Show;
  Shown.Close;
  Settle;
  Check('closed form: package unloaded', not Manager.IsLoaded('ScreenPkg'),
    IntToStr(Manager.UseCount('ScreenPkg')));

  Check('missing package is an error', OpenFails('NoSuchPkg'));

  { the hook before a package is loaded: the version control point }
  var Calls := 0;
  var SeenName := '';
  var SeenFile := '';
  Manager.OnBeforeLoad :=
    procedure(const ARequest: TModuleLoadRequest)
    begin
      Inc(Calls);
      SeenName := ARequest.PackageName;
      SeenFile := ARequest.FileName;
    end;
  var Hooked := Manager.Open('ScreenPkg', 'OrderScreen');
  var HookedAgain := Manager.Open('ScreenPkg', 'OrderScreen');
  Check('before load: fired once, with name and path', (Calls = 1) and (SeenName = 'ScreenPkg') and
    SameText(ExtractFileName(SeenFile), 'ScreenPkg.fpl') and SameText(ExtractFilePath(SeenFile), IncludeTrailingPathDelimiter(AFolder)), Format('%d %s %s', [Calls, SeenName, SeenFile]));
  HookedAgain.Free;
  Hooked.Free;
  Settle;
  Check('before load: package unloaded after', not Manager.IsLoaded('ScreenPkg'));

  Manager.OnBeforeLoad :=
    procedure(const ARequest: TModuleLoadRequest)
    begin
      ARequest.Cancel('version 1 is too old');
    end;
  Check('before load: cancel stops the load', OpenCancelled and (not Manager.IsLoaded('ScreenPkg')));

  { a handler that points at another file (a version folder) }
  Manager.ModulePath := AFolder + '\nowhere';
  Manager.OnBeforeLoad :=
    procedure(const ARequest: TModuleLoadRequest)
    begin
      ARequest.FileName := IncludeTrailingPathDelimiter(AFolder) + 'ScreenPkg.fpl';
    end;
  var Redirected := Manager.Open('ScreenPkg', 'OrderScreen');
  Check('before load: another file is loaded', (Redirected <> nil) and Manager.IsLoaded('ScreenPkg'));
  Redirected.Free;
  Settle;
  Manager.OnBeforeLoad := nil;
  Manager.ModulePath := AFolder;
  Manager.PackageExtension := 'bpl';
  Check('extension without a dot gets one', Manager.PackageExtension = '.bpl');
  Manager.PackageExtension := '.fpl';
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
