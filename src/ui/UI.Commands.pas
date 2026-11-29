unit UI.Commands;

(* Commands: every feature of an application (and of the IDE) as an id that
  menus, tool bars, shortcuts, a command palette and other programs call.

  RegisterCommand('file.save', ...) gives a command:
  - its title, in the current language (a function: asked each time, so a
    language change needs nothing more)
  - a category, a shortcut text ('Ctrl+S'), an icon name
  - the JSON schema of its arguments (what a caller may pass)
  - its handler, which reads the arguments and sets a result
  - whether it can run now (Enabled, optional)
  - its owner (a package handle, say): UnregisterCommands(Owner) takes all
    of its commands away when the package goes

  ExecuteCommand('file.open', '{"path":"a.pas"}') runs one and gives its
  result as JSON; CommandsJson lists them all (id, title, category,
  shortcut, icon, enabled, schema): the one list menus, documentation, the
  IDE's other processes and AI agents read.

  Commands run on the thread that calls ExecuteCommand: a transport from
  another thread hands the call to the UI thread first. *)

interface

uses
  SysUtils, Classes, Variants, mormot.core.base, mormot.core.unicode, mormot.core.text, mormot.core.variants;

type
  ECommandError = class(Exception);

  { one call: its arguments in, its result out }
  TCommandCall = class
  private
    FArgs: Variant;
    FResult: Variant;
  public
    { an argument (Null when not given) }
    function Arg(const AName: string): Variant;
    function ArgText(const AName: string; const ADefault: string = ''): string;
    function ArgInt(const AName: string; ADefault: Integer = 0): Integer;
    function HasArg(const AName: string): Boolean;
    property Args: Variant read FArgs;
    { what the command gives back: a value or a document (_ObjFast / _Arr) }
    property Result: Variant read FResult write FResult;
  end;

  TCommandHandler = reference to procedure(ACall: TCommandCall);
  TCommandText = reference to function: string;
  TCommandEnabled = reference to function: Boolean;

  TCommand = class
  public
    Id, Category, Shortcut, Icon: string;
    Title: TCommandText;
    { the arguments' JSON schema ('' when it takes none) }
    Schema: string;
    Handler: TCommandHandler;
    Enabled: TCommandEnabled;
    Owner: Pointer;
    function TitleText: string;
    function IsEnabled: Boolean;
  end;

{ Register (or replace: the same id again) a command. }
function RegisterCommand(const AId: string; const ATitle: TCommandText; const AHandler: TCommandHandler;
  const ACategory: string = ''; const AShortcut: string = ''; const AIcon: string = '';
  const ASchema: string = ''; AOwner: Pointer = nil): TCommand;
procedure UnregisterCommand(const AId: string);
{ every command AOwner registered }
procedure UnregisterCommands(AOwner: Pointer);
function FindCommand(const AId: string): TCommand;
function CommandIds: TArray<string>;

{ Run a command: AArgsJson an object ('' for none). The result as JSON
  ('null' when it set none). ECommandError: no such command, not enabled,
  arguments that are not an object, or what the handler raised. }
function ExecuteCommand(const AId: string; const AArgsJson: string = ''): string;
{ The same with the arguments as a document. }
function ExecuteCommandArgs(const AId: string; const AArgs: Variant): Variant;

{ The command whose shortcut is AShortcut ('Ctrl+S', any case), or nil. }
function CommandForShortcut(const AShortcut: string): TCommand;
{ A key as menus write it: Shift+Ctrl+Alt+<key> ('' for a key no shortcut uses).
  AKey: a virtual key; the modifiers as they are down. }
function KeyShortcutText(AKey: Word; AShift, ACtrl, AAlt: Boolean): string;
{ Run the command whose shortcut the key is: True when there is one. }
function RunKeyShortcut(AKey: Word; AShift, ACtrl, AAlt: Boolean): Boolean;

(* every command as JSON: [{"id", "title", "category", "shortcut", "icon",
  "enabled", "schema"}], by id *)
function CommandsJson: string;

type
  TCommandsListener = procedure;
{ Called when commands are registered or taken away (a menu built from them). }
procedure AddCommandsListener(AListener: TCommandsListener);
procedure RemoveCommandsListener(AListener: TCommandsListener);

implementation

var
  GCommands: TStringList;   // id -> TCommand, sorted
  GListeners: array of TCommandsListener;

procedure NotifyListeners;
begin
  for var Listener in Copy(GListeners) do
    Listener();
end;

procedure AddCommandsListener(AListener: TCommandsListener);
begin
  GListeners := GListeners + [AListener];
end;

procedure RemoveCommandsListener(AListener: TCommandsListener);
begin
  for var Index := High(GListeners) downto 0 do
    if @GListeners[Index] = @AListener then
      Delete(GListeners, Index, 1);
end;

{ TCommandCall }

function TCommandCall.Arg(const AName: string): Variant;
begin
  Result := Null;
  var Doc := _Safe(FArgs);
  if Doc^.Kind = dvObject then
    Doc^.GetValueByPath(StringToUtf8(AName), Result);
end;

function TCommandCall.ArgText(const AName, ADefault: string): string;
begin
  var Value := Arg(AName);
  Result := if VarIsNull(Value) or VarIsEmpty(Value) then ADefault else VariantToString(Value);
end;

function TCommandCall.ArgInt(const AName: string; ADefault: Integer): Integer;
begin
  var Value := Arg(AName);
  if VarIsNull(Value) or VarIsEmpty(Value) then
    Exit(ADefault);
  { 5 or 5.0: JSON has one kind of number }
  var Number: Double;
  if TryStrToFloat(VariantToString(Value), Number, TFormatSettings.Invariant) then
    Result := Round(Number)
  else
    Result := ADefault;
end;

function TCommandCall.HasArg(const AName: string): Boolean;
begin
  var Value := Arg(AName);
  Result := not (VarIsNull(Value) or VarIsEmpty(Value));
end;

{ TCommand }

function TCommand.TitleText: string;
begin
  Result := if Assigned(Title) then Title() else Id;
end;

function TCommand.IsEnabled: Boolean;
begin
  Result := not Assigned(Enabled) or Enabled();
end;

function RegisterCommand(const AId: string; const ATitle: TCommandText; const AHandler: TCommandHandler;
  const ACategory, AShortcut, AIcon, ASchema: string; AOwner: Pointer): TCommand;
begin
  if Trim(AId) = '' then
    raise ECommandError.Create('a command needs an id');
  var Index := GCommands.IndexOf(AId);
  if Index >= 0 then
  begin
    GCommands.Objects[Index].Free;
    GCommands.Delete(Index);
  end;
  Result := TCommand.Create;
  Result.Id := AId;
  Result.Title := ATitle;
  Result.Handler := AHandler;
  Result.Category := ACategory;
  Result.Shortcut := AShortcut;
  Result.Icon := AIcon;
  Result.Schema := ASchema;
  Result.Owner := AOwner;
  GCommands.AddObject(AId, Result);
  NotifyListeners;
end;

procedure UnregisterCommand(const AId: string);
begin
  var Index := GCommands.IndexOf(AId);
  if Index < 0 then
    Exit;
  GCommands.Objects[Index].Free;
  GCommands.Delete(Index);
  NotifyListeners;
end;

procedure UnregisterCommands(AOwner: Pointer);
begin
  var Removed := False;
  for var Index := GCommands.Count - 1 downto 0 do
    if TCommand(GCommands.Objects[Index]).Owner = AOwner then
    begin
      GCommands.Objects[Index].Free;
      GCommands.Delete(Index);
      Removed := True;
    end;
  if Removed then
    NotifyListeners;
end;

function FindCommand(const AId: string): TCommand;
begin
  var Index := GCommands.IndexOf(AId);
  Result := if Index >= 0 then TCommand(GCommands.Objects[Index]) else nil;
end;

function CommandIds: TArray<string>;
begin
  Result := nil;
  for var Index := 0 to GCommands.Count - 1 do
    Result := Result + [GCommands[Index]];
end;

function ExecuteCommandArgs(const AId: string; const AArgs: Variant): Variant;
begin
  var Command := FindCommand(AId);
  if Command = nil then
    raise ECommandError.CreateFmt('no command "%s"', [AId]);
  if not Command.IsEnabled then
    raise ECommandError.CreateFmt('the command "%s" cannot run now', [AId]);
  var Call := TCommandCall.Create;
  try
    Call.FArgs := AArgs;
    Call.FResult := Null;
    try
      Command.Handler(Call);
    except
      on E: ECommandError do
        raise;
      on E: Exception do
        raise ECommandError.CreateFmt('%s: %s', [AId, E.Message]);
    end;
    Result := Call.FResult;
  finally
    Call.Free;
  end;
end;

function ExecuteCommand(const AId, AArgsJson: string): string;
begin
  var Args: Variant := Null;
  if Trim(AArgsJson) <> '' then
  begin
    Args := _JsonFast(StringToUtf8(AArgsJson));
    if _Safe(Args)^.Kind <> dvObject then
      raise ECommandError.CreateFmt('%s: the arguments are not a JSON object', [AId]);
  end;
  var Value := ExecuteCommandArgs(AId, Args);
  if VarIsNull(Value) or VarIsEmpty(Value) then
    Exit('null');
  if _Safe(Value)^.Kind <> dvUndefined then
    Exit(Utf8ToString(_Safe(Value)^.ToJson));
  { a plain value }
  var Wrapper := _ObjFast(['value', Value]);
  var Text := Utf8ToString(_Safe(Wrapper)^.ToJson);
  (* {"value":X} -> X *)
  Result := Copy(Text, Length('{"value":') + 1, Length(Text) - Length('{"value":') - 1);
end;

function CommandForShortcut(const AShortcut: string): TCommand;
begin
  if Trim(AShortcut) = '' then
    Exit(nil);
  for var Index := 0 to GCommands.Count - 1 do
    if SameText(TCommand(GCommands.Objects[Index]).Shortcut, AShortcut) then
      Exit(TCommand(GCommands.Objects[Index]));
  Result := nil;
end;

function KeyShortcutText(AKey: Word; AShift, ACtrl, AAlt: Boolean): string;
begin
  var Name := '';
  case AKey of
    $70..$7B: Name := 'F' + IntToStr(AKey - $70 + 1);       { VK_F1..VK_F12 }
    $0D: Name := 'Enter';
    $2E: Name := 'Del';
    $23: Name := 'End';
    Ord('0')..Ord('9'), Ord('A')..Ord('Z'): Name := Chr(AKey);
  else
    Exit('');
  end;
  Result := '';
  if AShift then Result := Result + 'Shift+';
  if ACtrl then Result := Result + 'Ctrl+';
  if AAlt then Result := Result + 'Alt+';
  Result := Result + Name;
end;

function RunKeyShortcut(AKey: Word; AShift, ACtrl, AAlt: Boolean): Boolean;
begin
  var Command := CommandForShortcut(KeyShortcutText(AKey, AShift, ACtrl, AAlt));
  Result := Assigned(Command) and Command.IsEnabled;
  if Result then
    ExecuteCommand(Command.Id);
end;

function CommandsJson: string;
begin
  var List := _Arr([]);
  for var Index := 0 to GCommands.Count - 1 do
  begin
    var Command := TCommand(GCommands.Objects[Index]);
    var Schema: Variant := Null;
    if Command.Schema <> '' then
      Schema := _JsonFast(StringToUtf8(Command.Schema));
    _Safe(List)^.AddItem(_ObjFast(['id', Command.Id, 'title', Command.TitleText, 'category', Command.Category,
      'shortcut', Command.Shortcut, 'icon', Command.Icon, 'enabled', Command.IsEnabled, 'schema', Schema]));
  end;
  Result := Utf8ToString(_Safe(List)^.ToJson);
end;

initialization
  GCommands := TStringList.Create;
  GCommands.Sorted := True;
  GCommands.CaseSensitive := False;

finalization
  for var Index := 0 to GCommands.Count - 1 do
    GCommands.Objects[Index].Free;
  GCommands.Free;

end.
