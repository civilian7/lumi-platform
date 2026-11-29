unit Ide.ToolsApi;

(* The IDE's open API for plugins, as Delphi's ToolsAPI: the IDE hands a
  plugin an IIdeServices and the plugin adds to the IDE through it.

  A plugin is a library (a platform package .fpl or any DLL) that exports

    procedure IdePluginRegister(const AServices: IIdeServices); stdcall;
    procedure IdePluginUnregister; stdcall;            (optional)

  The interfaces keep to COM's rules - WideString, Integer, safecall - so a
  plugin need not be built with the IDE: what crosses the boundary is an
  interface and text. Arguments and results of commands are JSON.

  Published interfaces never change; what comes later is a new interface
  (ICommandServices2), as Delphi's IOTAxxx2. *)

interface

type
  { what a plugin's command does: its arguments (a JSON object, '' for none)
    in, its result (JSON, '' for none) out; an exception is the command's error }
  ICommandHandler = interface
    ['{8B1E4C2A-5D7F-4E31-9A60-3C2B1D0E4F71}']
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

  ICommandServices = interface
    ['{2F6A9D13-7C4B-4E85-B1D2-6E3F0A9C8B42}']
    { the same id again replaces it; ATitle in English and in Korean (the IDE
      shows the current language's); ASchema: the arguments' JSON schema }
    procedure RegisterCommand(const AId, ATitleEn, ATitleKo, ACategory, AShortcut, ASchema: WideString;
      const AHandler: ICommandHandler); safecall;
    procedure UnregisterCommand(const AId: WideString); safecall;
    { any command of the IDE: its result as JSON }
    function Execute(const AId, AArgsJson: WideString): WideString; safecall;
    { every command (id, title, category, shortcut, enabled, schema) as JSON }
    function CommandsJson: WideString; safecall;
  end;

  IMenuServices = interface
    ['{C47E1B90-2A3D-4F68-8E15-9D0B7A6C5E23}']
    { the command as an item at the end of a main menu: 'file', 'edit', ..., 'tools', 'help' }
    procedure AddMenuItem(const AMenuId, ACommandId: WideString); safecall;
  end;

  IMessageServices = interface
    ['{5A0D3E7C-9B21-4C46-A8F3-1E7D2C6B9F04}']
    { a line in the IDE's output }
    procedure AddMessage(const AText: WideString); safecall;
  end;

  IIdeServices = interface
    ['{E93C5A12-4F80-4B7D-9C26-7A1B3D5E8F60}']
    function Version: Integer; safecall;
    { 'ko', 'en' }
    function Language: WideString; safecall;
    function Commands: ICommandServices; safecall;
    function Menus: IMenuServices; safecall;
    function Messages: IMessageServices; safecall;
  end;

  { files open in the IDE }
  IModuleServices = interface
    ['{6D2B8F41-3A9C-4E07-B5D1-0C7E2A4F9B36}']
    procedure OpenFolder(const APath: WideString); safecall;
    procedure OpenFile(const APath: WideString); safecall;
    { the IDE's state as JSON: folder, files, active, language, lastBuildOk }
    function StateJson: WideString; safecall;
  end;

  { the text of an open file (APath '' : the active one) }
  IEditorServices = interface
    ['{A18E5C27-9F3D-4B60-8C42-7E1D0B3A5F92}']
    function GetText(const APath: WideString): WideString; safecall;
    procedure SetText(const APath, AText: WideString); safecall;
  end;

  IProjectServices = interface
    ['{3C7F1A96-2E4B-4D85-9A07-5B8C6E1F2D43}']
    { save all and build: True when it built; ADiagnosticsJson the diagnostics }
    function Build(out ADiagnosticsJson: WideString): WordBool; safecall;
  end;

  { IIdeServices with the file, editor and project services (version 2) }
  IIdeServices2 = interface(IIdeServices)
    ['{F04B7D3E-8A21-4C9F-B6E5-2D1C0A9E7B58}']
    function Modules: IModuleServices; safecall;
    function Editor: IEditorServices; safecall;
    function Project: IProjectServices; safecall;
  end;

  { the form in the designer (the one in front, or the last one) }
  IFormEditorServices = interface
    ['{B7E2D48A-1F63-4C95-8D20-4A9C3E5F6B17}']
    { file, class, components (name, class, inherited), selected, modified - JSON }
    function StateJson: WideString; safecall;
    procedure Select(const AName: WideString); safecall;
    { a new control of AClassName at X, Y: its name }
    function Add(const AClassName: WideString; X, Y: Integer): WideString; safecall;
    { a property from text ('' AComponent: the form itself) }
    procedure SetProperty(const AComponent, AProperty, AValue: WideString); safecall;
    { the form file now (only what differs, comments kept) }
    function FormText: WideString; safecall;
  end;

  { IIdeServices2 with the form editor (version 3) }
  IIdeServices3 = interface(IIdeServices2)
    ['{4E81A0C6-D29B-4F37-A5E8-0B6C1D7F3A95}']
    function FormEditor: IFormEditorServices; safecall;
  end;

  TIdePluginRegister = procedure(const AServices: IIdeServices); stdcall;
  TIdePluginUnregister = procedure; stdcall;

const
  { 2: IIdeServices2; 3: IIdeServices3 (Supports(Services, IIdeServices3, Services3)) }
  IdeApiVersion = 3;
  IdePluginRegisterName = 'IdePluginRegister';
  IdePluginUnregisterName = 'IdePluginUnregister';

implementation

end.