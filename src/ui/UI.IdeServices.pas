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
  Windows, Variants, mormot.core.base, mormot.core.unicode, mormot.core.text, mormot.core.variants, UI.Commands;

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

  TIdeServicesImpl = class(TInterfacedObject, IIdeServices)
    FCommands: ICommandServices;
    FMenus: IMenuServices;
    FMessages: IMessageServices;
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
      var ArgsJson := '';
      if _Safe(ACall.Args)^.Kind <> dvUndefined then
        ArgsJson := Utf8ToString(_Safe(ACall.Args)^.ToJson);
      var Answer := string(AHandler.Execute(WideString(ArgsJson)));
      if Trim(Answer) <> '' then
        ACall.Result := _JsonFast(StringToUtf8(Answer));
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