unit UI.IdeServices;

(* The IDE's side of Ide.ToolsApi: IIdeServices over UI.Commands, and
  loading plugins.

  The host (the IDE) sets what only it knows - how to add a menu item, where
  messages go, its language - and calls LoadIdePlugin for each plugin. A
  plugin's commands are owned by its module: UnloadIdePlugin takes them away
  with it. *)

interface

uses
  SysUtils, Classes, Ide.ToolsApi;

type
  TAddMenuItem = reference to procedure(const AMenuId, ACommandId: string);
  TAddMessage = reference to procedure(const AText: string);
  TCurrentLanguage = reference to function: string;

var
  { set by the host }
  IdeAddMenuItem: TAddMenuItem;
  IdeAddMessage: TAddMessage;
  IdeLanguage: TCurrentLanguage;

{ The services the IDE hands its plugins (one for the process). }
function IdeServices: IIdeServices;

{ Load a plugin (a library exporting IdePluginRegister) and let it register.
  Raises when it is not one. Returns its module handle. }
function LoadIdePlugin(const AFileName: string): THandle;
{ Its IdePluginUnregister, its commands taken away, the library freed. }
procedure UnloadIdePlugin(AModule: THandle);
{ The menu items plugins added: menu id=command id, in order (the host's menus). }
function IdePluginMenuItems: TStringList;

implementation

uses
  Win32.Foundation, Win32.Storage.FileSystem, Win32.System.Threading, Win32.System.Console, Win32.System.LibraryLoader, Variants, Net.Json, UI.Commands;

var
  GLoadingOwner: Pointer;
  GMenuItems: TStringList;

type
  TCommandServices = class(TInterfacedObject, ICommandServices)
    procedure RegisterCommand(const AId, ATitleEn, ATitleKo, ACategory, AShortcut, ASchema: WideString;
      const AHandler: ICommandHandler); safecall;
    procedure UnregisterCommand(const AId: WideString); safecall;
    function Execute(const AId, AArgsJson: WideString): WideString; safecall;
    function CommandsJson: WideString; safecall;
  end;

  TMenuServices = class(TInterfacedObject, IMenuServices)
    procedure AddMenuItem(const AMenuId, ACommandId: WideString); safecall;
  end;

  TMessageServices = class(TInterfacedObject, IMessageServices)
    procedure AddMessage(const AText: WideString); safecall;
  end;

  { the IDE's commands behind typed interfaces: ide.openFolder, ide.openFile,
    ide.state, editor.text, editor.setText, ide.build (the host registers them) }
  TModuleServices = class(TInterfacedObject, IModuleServices)
    procedure OpenFolder(const APath: WideString); safecall;
    procedure OpenFile(const APath: WideString); safecall;
    function StateJson: WideString; safecall;
  end;

  TEditorServices = class(TInterfacedObject, IEditorServices)
    function GetText(const APath: WideString): WideString; safecall;
    procedure SetText(const APath, AText: WideString); safecall;
  end;

  TProjectServices = class(TInterfacedObject, IProjectServices)
    function Build(out ADiagnosticsJson: WideString): WordBool; safecall;
  end;

  TFormEditorServices = class(TInterfacedObject, IFormEditorServices)
    function StateJson: WideString; safecall;
    procedure Select(const AName: WideString); safecall;
    function Add(const AClassName: WideString; X, Y: Integer): WideString; safecall;
    procedure SetProperty(const AComponent, AProperty, AValue: WideString); safecall;
    function FormText: WideString; safecall;
  end;

  TIdeServicesImpl = class(TInterfacedObject, IIdeServices, IIdeServices2, IIdeServices3)
    FCommands: ICommandServices;
    FMenus: IMenuServices;
    FMessages: IMessageServices;
    FModules: IModuleServices;
    FEditor: IEditorServices;
    FProject: IProjectServices;
    FFormEditor: IFormEditorServices;
    function FormEditor: IFormEditorServices; safecall;
    function Modules: IModuleServices; safecall;
    function Editor: IEditorServices; safecall;
    function Project: IProjectServices; safecall;
    function Version: Integer; safecall;
    function Language: WideString; safecall;
    function Commands: ICommandServices; safecall;
    function Menus: IMenuServices; safecall;
    function Messages: IMessageServices; safecall;
  end;

function CurrentLanguage: string;
begin
  Result := if Assigned(IdeLanguage) then IdeLanguage() else 'en';
end;

{ the closures are made in functions of their own (a closure made in a loop
  or a method shares that frame's variables) }
function TitleOf(const AEnglish, AKorean: string): TCommandText;
begin
  Result := function: string
    begin
      Result := if (CurrentLanguage = 'ko') and (AKorean <> '') then AKorean else AEnglish;
    end;
end;

function HandlerOf(const AHandler: ICommandHandler): TCommandHandler;
begin
  Result := procedure(ACall: TCommandCall)
    begin
      var ArgsJson := if Assigned(ACall.Args) then ACall.Args.ToJSON(True) else '';
      var Answer := Trim(string(AHandler.Execute(WideString(ArgsJson))));
      if Answer = '' then
        Exit;
      { the plugin's answer as the call's result: a document as one, a value as one }
      var Wrapper := ParseJsonObject('{"v":' + Answer + '}');
      if Wrapper = nil then
        raise ECommandError.Create('the plugin answered no JSON: ' + Answer);
      try
        case Wrapper.Types['v'] of
          jdtObject: ACall.ResultDoc := Wrapper.O['v'].Clone;
          jdtArray: ACall.ResultDoc := Wrapper.A['v'].Clone;
          jdtInt, jdtLong, jdtULong: ACall.Result := Wrapper.L['v'];
          jdtFloat: ACall.Result := Wrapper.F['v'];
          jdtBool: ACall.Result := Wrapper.B['v'];
          jdtString: ACall.Result := Wrapper.S['v'];
        else
          ACall.Result := Null;
        end;
      finally
        Wrapper.Free;
      end;
    end;
end;

procedure TCommandServices.RegisterCommand(const AId, ATitleEn, ATitleKo, ACategory, AShortcut, ASchema: WideString;
  const AHandler: ICommandHandler);
begin
  if AHandler = nil then
    raise ECommandError.Create('a command needs a handler');
  UI.Commands.RegisterCommand(string(AId), TitleOf(string(ATitleEn), string(ATitleKo)), HandlerOf(AHandler),
    string(ACategory), string(AShortcut), '', string(ASchema), GLoadingOwner);
end;

procedure TCommandServices.UnregisterCommand(const AId: WideString);
begin
  UI.Commands.UnregisterCommand(string(AId));
end;

function TCommandServices.Execute(const AId, AArgsJson: WideString): WideString;
begin
  Result := WideString(ExecuteCommand(string(AId), string(AArgsJson)));
end;

function TCommandServices.CommandsJson: WideString;
begin
  Result := WideString(UI.Commands.CommandsJson);
end;

procedure TMenuServices.AddMenuItem(const AMenuId, ACommandId: WideString);
begin
  GMenuItems.Add(string(AMenuId) + '=' + string(ACommandId));
  if Assigned(IdeAddMenuItem) then
    IdeAddMenuItem(string(AMenuId), string(ACommandId));
end;

procedure TMessageServices.AddMessage(const AText: WideString);
begin
  if Assigned(IdeAddMessage) then
    IdeAddMessage(string(AText));
end;

{ a JSON object of name=value text arguments }
function ArgsJson(const ANames, AValues: array of string): string;
begin
  var Doc := TJsonObject.Create;
  try
    for var Index := 0 to High(ANames) do
      if AValues[Index] <> '' then
        Doc.S[ANames[Index]] := AValues[Index];
    Result := Doc.ToJSON(True);
  finally
    Doc.Free;
  end;
end;

{ a JSON value (a command's result) as text: a string unquoted, anything else as it is }
function PlainValue(const AJson: string): string;
begin
  Result := '';
  var Wrapper := ParseJsonObject('{"v":' + AJson + '}');
  if Wrapper = nil then
    Exit;
  try
    Result := Wrapper.S['v'];
  finally
    Wrapper.Free;
  end;
end;

{ a command's object result, read (nil: none) }
function ResultObject(const AJson: string): TJsonObject;
begin
  Result := ParseJsonObject(AJson);
  if Result = nil then
    Result := TJsonObject.Create;
end;

procedure TModuleServices.OpenFolder(const APath: WideString);
begin
  ExecuteCommand('ide.openFolder', ArgsJson(['path'], [string(APath)]));
end;

procedure TModuleServices.OpenFile(const APath: WideString);
begin
  ExecuteCommand('ide.openFile', ArgsJson(['path'], [string(APath)]));
end;

function TModuleServices.StateJson: WideString;
begin
  Result := WideString(ExecuteCommand('ide.state'));
end;

function TEditorServices.GetText(const APath: WideString): WideString;
begin
  var Answer := ResultObject(ExecuteCommand('editor.text', ArgsJson(['path'], [string(APath)])));
  try
    Result := WideString(Answer.S['text']);
  finally
    Answer.Free;
  end;
end;

procedure TEditorServices.SetText(const APath, AText: WideString);
begin
  ExecuteCommand('editor.setText', ArgsJson(['text', 'path'], [string(AText), string(APath)]));
end;

function TProjectServices.Build(out ADiagnosticsJson: WideString): WordBool;
begin
  var Answer := ResultObject(ExecuteCommand('ide.build'));
  try
    ADiagnosticsJson := WideString(Answer.A['diagnostics'].ToJSON(True));
    Result := Answer.B['ok'];
  finally
    Answer.Free;
  end;
end;


{ the designer commands (designer.*) behind IFormEditorServices }
function TFormEditorServices.StateJson: WideString;
begin
  Result := WideString(ExecuteCommand('designer.state'));
end;

procedure TFormEditorServices.Select(const AName: WideString);
begin
  ExecuteCommand('designer.select', ArgsJson(['name'], [string(AName)]));
end;

function TFormEditorServices.Add(const AClassName: WideString; X, Y: Integer): WideString;
begin
  var Doc := JsonObjectOf(['class', string(AClassName), 'x', X, 'y', Y]);
  try
    Result := WideString(PlainValue(ExecuteCommand('designer.add', Doc.ToJSON(True))));
  finally
    Doc.Free;
  end;
end;

procedure TFormEditorServices.SetProperty(const AComponent, AProperty, AValue: WideString);
begin
  var Doc := JsonObjectOf(['property', string(AProperty), 'value', string(AValue)]);
  try
    if AComponent <> '' then
      Doc.S['component'] := string(AComponent);
    ExecuteCommand('designer.setProperty', Doc.ToJSON(True));
  finally
    Doc.Free;
  end;
end;

function TFormEditorServices.FormText: WideString;
begin
  Result := WideString(PlainValue(ExecuteCommand('designer.formText')));
end;

function TIdeServicesImpl.FormEditor: IFormEditorServices;
begin
  Result := FFormEditor;
end;

function TIdeServicesImpl.Modules: IModuleServices;
begin
  Result := FModules;
end;

function TIdeServicesImpl.Editor: IEditorServices;
begin
  Result := FEditor;
end;

function TIdeServicesImpl.Project: IProjectServices;
begin
  Result := FProject;
end;

function TIdeServicesImpl.Version: Integer;
begin
  Result := IdeApiVersion;
end;

function TIdeServicesImpl.Language: WideString;
begin
  Result := WideString(CurrentLanguage);
end;

function TIdeServicesImpl.Commands: ICommandServices;
begin
  Result := FCommands;
end;

function TIdeServicesImpl.Menus: IMenuServices;
begin
  Result := FMenus;
end;

function TIdeServicesImpl.Messages: IMessageServices;
begin
  Result := FMessages;
end;

var
  GServices: IIdeServices;

function IdeServices: IIdeServices;
begin
  if GServices = nil then
  begin
    var Services := TIdeServicesImpl.Create;
    Services.FCommands := TCommandServices.Create;
    Services.FMenus := TMenuServices.Create;
    Services.FMessages := TMessageServices.Create;
    Services.FModules := TModuleServices.Create;
    Services.FEditor := TEditorServices.Create;
    Services.FProject := TProjectServices.Create;
    Services.FFormEditor := TFormEditorServices.Create;
    GServices := Services;
  end;
  Result := GServices;
end;

function IdePluginMenuItems: TStringList;
begin
  Result := GMenuItems;
end;

function LoadIdePlugin(const AFileName: string): THandle;
begin
  Result := LoadLibraryW(PWideChar(UnicodeString(AFileName)));
  if Result = 0 then
    raise Exception.CreateFmt('%s: not loaded (%s)', [ExtractFileName(AFileName), SysErrorMessage(GetLastError)]);
  var Register := TIdePluginRegister(GetProcAddress(Result, IdePluginRegisterName));
  if not Assigned(Register) then
  begin
    FreeLibrary(Result);
    raise Exception.CreateFmt('%s: not an IDE plugin (no %s)', [ExtractFileName(AFileName), IdePluginRegisterName]);
  end;
  GLoadingOwner := Pointer(Result);
  try
    Register(IdeServices);
  finally
    GLoadingOwner := nil;
  end;
end;

procedure UnloadIdePlugin(AModule: THandle);
begin
  var Unregister := TIdePluginUnregister(GetProcAddress(AModule, IdePluginUnregisterName));
  if Assigned(Unregister) then
    Unregister();
  { its commands (and their handlers, which live in the library) go first }
  UnregisterCommands(Pointer(AModule));
  FreeLibrary(AModule);
end;

initialization
  GMenuItems := TStringList.Create;

finalization
  GServices := nil;
  GMenuItems.Free;

end.