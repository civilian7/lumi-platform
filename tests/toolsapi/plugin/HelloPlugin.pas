library HelloPlugin;

{ An IDE plugin (Ide.ToolsApi): a command in English and Korean, a Tools menu
  item for it, a message when it loads. Its command asks the IDE for one of
  the IDE's own (ide.state) and gives back what it got. }

uses
  SysUtils, Ide.ToolsApi;

var
  Services: IIdeServices;

type
  TGreet = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  { IIdeServices2: the active editor's text upper-cased, then a build }
  TUpper = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  TFail = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

function TGreet.Execute(const AArgsJson: WideString): WideString;
begin
  var Args := if AArgsJson = '' then '{}' else AArgsJson;
  Result := '{"args":' + Args + ',"host":' + Services.Commands.Execute('ide.state', '') +
    ',"language":"' + Services.Language + '"}';
end;

function TUpper.Execute(const AArgsJson: WideString): WideString;
begin
  var Services2: IIdeServices2;
  if not Supports(Services, IIdeServices2, Services2) then
    raise Exception.Create('the IDE has no IIdeServices2');
  Services2.Editor.SetText('', UpperCase(Services2.Editor.GetText('')));
  var Diagnostics: WideString;
  var Built := Services2.Project.Build(Diagnostics);
  Result := '{"built":' + (if Built then 'true' else 'false') + ',"diagnostics":' + Diagnostics + '}';
end;

function TFail.Execute(const AArgsJson: WideString): WideString;
begin
  Result := '';
  raise Exception.Create('the plugin failed on purpose');
end;

procedure IdePluginRegister(const AServices: IIdeServices); stdcall;
begin
  Services := AServices;
  Services.Commands.RegisterCommand('hello.greet', 'Greet', '인사', 'plugin', 'Ctrl+Alt+H', '', TGreet.Create);
  Services.Commands.RegisterCommand('hello.upper', 'Upper case', '대문자로', 'plugin', '', '', TUpper.Create);
  Services.Commands.RegisterCommand('hello.fail', 'Fail', '실패', 'plugin', '', '', TFail.Create);
  Services.Menus.AddMenuItem('tools', 'hello.greet');
  Services.Messages.AddMessage('hello plugin: loaded (API ' + IntToStr(Services.Version) + ')');
end;

procedure IdePluginUnregister; stdcall;
begin
  Services := nil;
end;

exports
  IdePluginRegister, IdePluginUnregister;

end.