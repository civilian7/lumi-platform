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

  { the object model: a file's module and its editor held as objects - the text, a change, then the file closed
    under them: Alive turns false and the editor's calls raise }
  TObjects = class(TInterfacedObject, ICommandHandler)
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

function BoolStr(AValue: Boolean): string;
begin
  if AValue then
    Result := 'true'
  else
    Result := 'false';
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

function TObjects.Execute(const AArgsJson: WideString): WideString;
var
  Stage: string;
begin
  Stage := '0';
  try
  var Path := JsonField(AArgsJson, 'path');
  Services.Modules.OpenFile(Path);
  Stage := '1';
  var Module := Services.Modules.Module(Path);
  Stage := '2';
  var View := Module.EditView;
  Stage := '3';
  var Before := Module.Alive;
  Stage := '4';
  var SamePath := SameText(Module.Path, Path);
  Stage := '5';
  var Text := View.GetText;
  View.InsertText(1, 1, '// object' + #10);
  Stage := '6';
  var Changed := Pos('// object', View.GetText) = 1;
  Module.Close(True);
  Stage := '7';
  var After := Module.Alive;
  Stage := '8';
  var Raised := False;
  try
    View.GetText;
  except
    Raised := True;
  end;
  Stage := '9';
  var Front := Services.Editor.View('');
  { the open files as objects, a form file's designer }
  Stage := '10';
  Services.Modules.OpenFile(JsonField(AArgsJson, 'form'));
  var Counted := Services.Modules.ModuleCount;
  Stage := '11';
  var Listed := False;
  for var Index := 0 to Counted - 1 do
    if SameText(Services.Modules.ModuleAt(Index).Path, JsonField(AArgsJson, 'form')) then
      Listed := True;
  Stage := '12';
  var FormModule := Services.Modules.Module(JsonField(AArgsJson, 'form'));
  Stage := '14';
  var KindText := FormModule.Kind;
  var ActiveNow := FormModule.Active;
  var ModifiedNow := FormModule.Modified;
  Result := '{"before":' + BoolStr(Before) + ',"samePath":' + BoolStr(SamePath) + ',"length":' + IntToStr(Length(Text)) +
    ',"changed":' + BoolStr(Changed) + ',"after":' + BoolStr(After) + ',"raised":' + BoolStr(Raised) +
    ',"frontPath":' + JsonQuote(Front.Path) + ',"listed":' + BoolStr(Listed) +
    ',"kind":' + JsonQuote(KindText) + '}';
  except
    on E: Exception do
      Result := '{"stage":' + JsonQuote(Stage) + ',"error":' + JsonQuote(E.ClassName + ': ' + Services.Commands.LastError) + ',"form":' + JsonQuote(JsonField(AArgsJson, 'form')) + '}';
  end;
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
  Services.Commands.RegisterCommand('hello.objects', 'Objects', '객체', 'plugin', '', '', TObjects.Create);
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
