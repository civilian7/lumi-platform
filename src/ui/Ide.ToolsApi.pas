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

  TIdePluginRegister = procedure(const AServices: IIdeServices); stdcall;
  TIdePluginUnregister = procedure; stdcall;

const
  IdeApiVersion = 1;
  IdePluginRegisterName = 'IdePluginRegister';
  IdePluginUnregisterName = 'IdePluginUnregister';

implementation

end.