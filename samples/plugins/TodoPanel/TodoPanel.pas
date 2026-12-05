library TodoPanel;

{ An example IDE plugin (Ide.ToolsApi): a docked panel of the TODO comments in the file in front, and an item in
  the editor's context menu that fills it. Double-clicking a line of the panel moves the caret there (the IDE tells
  the plugin through the panel.itemActivated event).

  What it shows: a command of one's own (todo.scan) in English and Korean, IDockServices (a panel, its lines),
  IMenuServices (a context menu item), IEditorServices (the text, the caret), a notifier (IIdeNotifier), and taking
  it all away again when the plugin is unloaded.

  Build: fpc @platform.cfg -Fusource\vcl -Fusource\ToolsAPI samples\plugins\TodoPanel\TodoPanel.pas
  Load:  plugin.load with the DLL's path, or put the DLL in bin\plugins }

uses
  SysUtils, Ide.ToolsApi;

const
  PanelId = 'todos';

var
  Services: IIdeServices;
  NotifierId: Integer;
  { what the panel shows: the file and each line's number }
  ScannedPath: string;
  ScannedLines: TArray<Integer>;

type
  { todo.scan: the TODO comments of the file in front into the panel; the result: how many }
  TScan = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  { panel.itemActivated on this plugin's panel: the caret to that line }
  TPanelNotifier = class(TInterfacedObject, IIdeNotifier)
    procedure Event(const AName, ADataJson: WideString); safecall;
  end;

function TScan.Execute(const AArgsJson: WideString): WideString;
begin
  ScannedPath := JsonField(Services.Editor.Caret(''), 'path');
  ScannedLines := nil;
  var Items := '';
  var Lines := string(Services.Editor.GetText('')).Replace(#13, '').Split([#10]);
  for var Index := 0 to High(Lines) do
  begin
    var At := Pos('TODO', UpperCase(Lines[Index]));
    if At = 0 then
      Continue;
    ScannedLines := ScannedLines + [Index + 1];
    var Item := Format('%d: %s', [Index + 1, Trim(Copy(Lines[Index], At, MaxInt))]);
    Items := Items + (if Items <> '' then ',' else '') + JsonQuote(Item);
  end;
  Services.Panels.Add(PanelId, 'TODO', 'bottom');
  Services.Panels.SetItems(PanelId, '[' + Items + ']');
  Services.Panels.Show(PanelId);
  Result := '{"path":' + JsonQuote(ScannedPath) + ',"count":' + IntToStr(Length(ScannedLines)) + '}';
end;

procedure TPanelNotifier.Event(const AName, ADataJson: WideString);
begin
  if JsonField(ADataJson, 'panel') <> PanelId then
    Exit;
  var Index := StrToIntDef(JsonField(ADataJson, 'index'), -1);
  if (Index >= 0) and (Index <= High(ScannedLines)) then
    Services.Editor.SetCaret(ScannedPath, ScannedLines[Index], 1);
end;

function IdePluginApiVersion: Integer; stdcall;
begin
  Result := IdeApiVersion;
end;

procedure IdePluginRegister(const AServices: IIdeServices); stdcall;
begin
  Services := AServices;
  Services.Commands.RegisterCommand('todo.scan', 'Find TODOs', '할 일 찾기', 'plugin', '', '', TScan.Create);
  Services.Menus.AddContextItem('editor', 'todo.scan');
  NotifierId := Services.AddNotifier(TPanelNotifier.Create, 'panel.itemActivated');
end;

procedure IdePluginUnregister; stdcall;
begin
  { its command, menu item and notifier go by themselves; the panel is the plugin's to take away }
  Services.Panels.Remove(PanelId);
  Services := nil;
end;

exports
  IdePluginApiVersion, IdePluginRegister, IdePluginUnregister;

end.
