library HelloPlugin;

{ An IDE plugin (Ide.ToolsApi): a command in English and Korean, a Tools menu item for it, a message when it
  loads. Its commands use the IDE's services - the editor's text upper-cased and a build, a label on the form in
  the designer, text inserted (an optional position left out) - and a notifier hears the IDE's module events. }

uses
  SysUtils, Ide.ToolsApi;

var
  Services: IIdeServices;
  Heard: string;

type
  TGreet = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  { the editor's text upper-cased, then a build }
  TUpper = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  { a label on the form in the designer, its caption, the form text }
  TDesign = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  { text inserted at a place, then at the caret (line and column left out) }
  TInsert = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  { the module events the notifier heard }
  THeard = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  TFail = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  TModuleNotifier = class(TInterfacedObject, IIdeNotifier)
    procedure Event(const AName, ADataJson: WideString); safecall;
  end;

  { the debugger shows a TPoint as (x, y) }
  { code insight for .hello files: one completion, a hint, a problem on each line with "bad" }
  THelloInsight = class(TInterfacedObject, ICodeInsightProvider)
    function Completions(const APath: WideString; ALine, AColumn: Integer; const ALineText: WideString): WideString; safecall;
    function Hover(const APath: WideString; ALine, AColumn: Integer; const AWord: WideString): WideString; safecall;
    function Diagnostics(const APath, AText: WideString): WideString; safecall;
  end;

  { for .boom files: it fails (the IDE turns it off) }
  TBoomInsight = class(THelloInsight, ICodeInsightProvider)
    function Hover(const APath: WideString; ALine, AColumn: Integer; const AWord: WideString): WideString; safecall;
  end;

  { a button's verb in the form designer: its caption made "Hello" }
  THelloVerbs = class(TInterfacedObject, IComponentVerbProvider)
    function Verbs(const AClassName, AComponentName: WideString): WideString; safecall;
    procedure ExecuteVerb(const AClassName, AComponentName: WideString; AIndex: Integer); safecall;
  end;

  TPointVisualizer = class(TInterfacedObject, IDebugVisualizer)
    function Display(const ATypeName, AValue: WideString): WideString; safecall;
  end;

function TGreet.Execute(const AArgsJson: WideString): WideString;
begin
  var Args := if AArgsJson = '' then '{}' else AArgsJson;
  Result := '{"args":' + Args + ',"host":' + Services.Commands.Execute('ide.state', '') +
    ',"language":"' + Services.Language + '"}';
end;

function TUpper.Execute(const AArgsJson: WideString): WideString;
begin
  Services.Editor.SetText('', UpperCase(Services.Editor.GetText('')));
  Result := Services.Project.Build('', True);
end;

function TDesign.Execute(const AArgsJson: WideString): WideString;
begin
  var Name := Services.FormEditor.Add('TLabel', 8, 8);
  Services.FormEditor.SetProperty(Name, 'Caption', '플러그인');
  Result := '{"name":"' + Name + '","formText":"' + Services.FormEditor.FormText + '"}';
end;

function TInsert.Execute(const AArgsJson: WideString): WideString;
begin
  Services.Editor.InsertText('a.pas', 2, 3, 'x');
  Result := Services.Editor.InsertText('', 0, 0, 'y');
end;

function THeard.Execute(const AArgsJson: WideString): WideString;
begin
  Result := '"' + Heard + '"';
end;

function TFail.Execute(const AArgsJson: WideString): WideString;
begin
  Result := '';
  raise Exception.Create('the plugin failed on purpose');
end;

procedure TModuleNotifier.Event(const AName, ADataJson: WideString);
begin
  Heard := Heard + AName + ' ';
end;

function THelloInsight.Completions(const APath: WideString; ALine, AColumn: Integer;
  const ALineText: WideString): WideString;
begin
  Result := '[{"text":"hello","description":"greeting"},{"text":"help","description":"line ' + IntToStr(ALine) + '"}]';
end;

function THelloVerbs.Verbs(const AClassName, AComponentName: WideString): WideString;
begin
  Result := '["Say hello"]';
end;

procedure THelloVerbs.ExecuteVerb(const AClassName, AComponentName: WideString; AIndex: Integer);
begin
  Services.FormEditor.SetProperty(AComponentName, 'Caption', 'Hello');
end;

function THelloInsight.Hover(const APath: WideString; ALine, AColumn: Integer; const AWord: WideString): WideString;
begin
  Result := 'hello: ' + AWord;
end;

function THelloInsight.Diagnostics(const APath, AText: WideString): WideString;
begin
  Result := '';
  var Lines := string(AText).Replace(#13, '').Split([#10]);
  for var Index := 0 to High(Lines) do
    if Pos('bad', Lines[Index]) > 0 then
      Result := Result + (if Result <> '' then ',' else '') + '{"line":' + IntToStr(Index + 1) + ',"column":' +
        IntToStr(Pos('bad', Lines[Index])) + ',"severity":"warning","message":"bad word","code":"HELLO1"}';
  Result := '[' + Result + ']';
end;

function TBoomInsight.Hover(const APath: WideString; ALine, AColumn: Integer; const AWord: WideString): WideString;
begin
  raise Exception.Create('boom');
end;

function TPointVisualizer.Display(const ATypeName, AValue: WideString): WideString;
begin
  Result := 'point ' + AValue;
end;

function IdePluginApiVersion: Integer; stdcall;
begin
  Result := IdeApiVersion;
end;

procedure IdePluginRegister(const AServices: IIdeServices); stdcall;
begin
  Services := AServices;
  Services.Commands.RegisterCommand('hello.greet', 'Greet', '인사', 'plugin', 'Ctrl+Alt+H', '', TGreet.Create);
  Services.Commands.RegisterCommand('hello.upper', 'Upper case', '대문자로', 'plugin', '', '', TUpper.Create);
  Services.Commands.RegisterCommand('hello.design', 'Label on the form', '폼에 라벨', 'plugin', '', '', TDesign.Create);
  Services.Commands.RegisterCommand('hello.insert', 'Insert text', '글 넣기', 'plugin', '', '', TInsert.Create);
  Services.Commands.RegisterCommand('hello.heard', 'Events heard', '들은 이벤트', 'plugin', '', '', THeard.Create);
  Services.Commands.RegisterCommand('hello.fail', 'Fail', '실패', 'plugin', '', '', TFail.Create);
  Services.Menus.AddItem('tools', 'hello.greet', '');
  Services.Menus.AddContextItem('editor', 'hello.upper');
  Services.AddNotifier(TModuleNotifier.Create, 'module.*');
  Services.Visualizers.RegisterVisualizer('TPoint, TSmallPoint', TPointVisualizer.Create);
  Services.InsightProviders.RegisterProvider('.hello', THelloInsight.Create);
  Services.InsightProviders.RegisterProvider('.boom', TBoomInsight.Create);
  Services.DesignProviders.RegisterVerbProvider('TButton', THelloVerbs.Create);
  Services.Messages.Add('hello plugin: loaded (API ' + IntToStr(Services.Version) + ')', '', 0, 0, '', '');
end;

procedure IdePluginUnregister; stdcall;
begin
  Services := nil;
end;

exports
  IdePluginApiVersion, IdePluginRegister, IdePluginUnregister;

end.
