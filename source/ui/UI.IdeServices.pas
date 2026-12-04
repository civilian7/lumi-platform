unit UI.IdeServices;

(* The IDE's side of Ide.ToolsApi: the core of IIdeServices (its commands, menus, notifiers) and loading plugins.
  The services themselves (modules, editor, messages, ...) are UI.IdeServices.Api, generated from the API's
  definitions: each method is an IDE command.

  The host (the IDE) sets what only it knows - how to add a menu item, its language - and calls LoadIdePlugin for
  each plugin. A plugin built for another IdeApiVersion is not loaded. A plugin's commands and notifiers are owned
  by its module: UnloadIdePlugin takes them away with it. *)

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Ide.ToolsApi;
{$ENDREGION}

type
  TAddMenuItem = reference to procedure(const AMenuId, ACommandId: string);
  TCurrentLanguage = reference to function: string;

var
  { set by the host }
  IdeAddMenuItem: TAddMenuItem;
  IdeLanguage: TCurrentLanguage;

{ The services the IDE hands its plugins (one for the process). }
function IdeServices: IIdeServices;
{ Load a plugin (a library exporting IdePluginRegister and IdePluginApiVersion) and let it register. Raises when
  it is not one, or one for another API version. Returns its module handle. }
function LoadIdePlugin(const AFileName: string): THandle;
{ Its IdePluginUnregister, its commands and notifiers taken away, the library freed. }
procedure UnloadIdePlugin(AModule: THandle);
{ The menu items plugins added: menu id=command id, in order (the host's menus). }
function IdePluginMenuItems: TStringList;

{ for UI.IdeServices.Api: the core services, the language, notifiers as event listeners }
function CoreCommandServices: ICommandServices;
function CoreMenuServices: IMenuServices;
function CurrentLanguage: string;
function AddIdeNotifier(const ANotifier: IIdeNotifier; const AEvents: string): Integer;
procedure RemoveIdeNotifier(AId: Integer);

implementation

{$REGION 'uses'}
uses
  Win32.Foundation, Win32.System.LibraryLoader, Variants, Net.Json, UI.Commands, UI.Events, UI.IdeServices.Api;
{$ENDREGION}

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

var
  GServices: IIdeServices;
  GCommands: ICommandServices;
  GMenus: IMenuServices;

function CoreCommandServices: ICommandServices;
begin
  if GCommands = nil then
    GCommands := TCommandServices.Create;
  Result := GCommands;
end;

function CoreMenuServices: IMenuServices;
begin
  if GMenus = nil then
    GMenus := TMenuServices.Create;
  Result := GMenus;
end;

{ the listener made in a function of its own (it holds the notifier) }
function NotifierListener(const ANotifier: IIdeNotifier): TEventListener;
begin
  Result := procedure(const AName, ADataJson: string)
    begin
      ANotifier.Event(WideString(AName), WideString(ADataJson));
    end;
end;

function AddIdeNotifier(const ANotifier: IIdeNotifier; const AEvents: string): Integer;
begin
  if ANotifier = nil then
    raise ECommandError.Create('a notifier is needed');
  Result := AddEventListener(AEvents, NotifierListener(ANotifier), GLoadingOwner);
end;

procedure RemoveIdeNotifier(AId: Integer);
begin
  RemoveEventListener(AId);
end;

function IdeServices: IIdeServices;
begin
  if GServices = nil then
    GServices := NewIdeServices;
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
  var ApiVersion := TIdePluginApiVersion(GetProcAddress(Result, IdePluginApiVersionName));
  var Refusal := '';
  if not Assigned(Register) then
    Refusal := Format('not an IDE plugin (no %s)', [IdePluginRegisterName])
  else if not Assigned(ApiVersion) then
    Refusal := Format('no %s: built for an older API (this IDE''s is %d)', [IdePluginApiVersionName, IdeApiVersion])
  else if ApiVersion() <> IdeApiVersion then
    Refusal := Format('built for API %d, this IDE''s is %d', [ApiVersion(), IdeApiVersion]);
  if Refusal <> '' then
  begin
    FreeLibrary(Result);
    raise Exception.CreateFmt('%s: %s', [ExtractFileName(AFileName), Refusal]);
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
  { its commands and notifiers (their code lives in the library) go first }
  UnregisterCommands(Pointer(AModule));
  RemoveEventListeners(Pointer(AModule));
  FreeLibrary(AModule);
end;

initialization
  GMenuItems := TStringList.Create;

finalization
  GServices := nil;
  GCommands := nil;
  GMenus := nil;
  GMenuItems.Free;

end.
