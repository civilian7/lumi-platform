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

  TFail = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

function TGreet.Execute(const AArgsJson: WideString): WideString;
begin
  var Args := if AArgsJson = '' then '{}' else AArgsJson;
  Result := '{"args":' + Args + ',"host":' + Services.Commands.Execute('ide.state', '') +
    ',"language":"' + Services.Language + '"}';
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