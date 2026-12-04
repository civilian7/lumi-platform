unit IdeExtensionApi;

{ The open API's eighth stage (ToolsAPI v2): what extends the IDE - plugins (a library with IdePluginRegister:
  loaded, unloaded, listed) - commands (api\plugin.json), the plugins' IPluginServices on them. A plugin loaded
  here is the IDE's until it is unloaded or the IDE ends (bin\plugins loads at the start). Events: plugin.loaded,
  plugin.unloaded. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Vcl.Forms;
{$ENDREGION}

type
  TIdeExtensionApi = class
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.Forms.TForm;
    constructor Create(AShell: Vcl.Forms.TForm);
    procedure RegisterCommands;
  end;

implementation

{$REGION 'uses'}
uses
  Net.Json, UI.Commands, UI.Events, UI.IdeServices, IdeShell;
{$ENDREGION}

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeExtensionApiShell = class helper for TIdeExtensionApi
    function Shell: TIdeShell; inline;
  end;

function TIdeExtensionApiShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeExtensionApi.Create(AShell: Vcl.Forms.TForm);
begin
  inherited Create;
  ShellForm := AShell;
end;

procedure TIdeExtensionApi.RegisterCommands;
begin
  var Shell := Self.Shell;

  { the loaded plugin with this file ('' none) }
  var LoadedAs := function(const APath: string; out AModule: THandle): Boolean
    begin
      AModule := 0;
      for var Loaded in LoadedIdePlugins do
        if SameText(Loaded.FileName, ExpandFileName(APath)) then
          AModule := Loaded.Module;
      Result := AModule <> 0;
    end;

  RegisterCommand('plugin.load', function: string begin Result := 'Load a plugin'; end,
    procedure(ACall: TCommandCall)
    begin
      var Path := ExpandFileName(ACall.ArgText('path'));
      var Module: THandle;
      if LoadedAs(Path, Module) then
        raise Exception.Create('loaded already: ' + Path);
      if not FileExists(Path) then
        raise Exception.Create('no such file: ' + Path);
      LoadIdePlugin(Path);
      { its menu items and buttons (made only for commands there are) }
      Shell.BuildMenu;
      Shell.BuildToolBar;
      EmitEvent('plugin.loaded', ['path', Path]);
    end, 'tools', '', '', '', Shell);
  RegisterCommand('plugin.unload', function: string begin Result := 'Unload a plugin'; end,
    procedure(ACall: TCommandCall)
    begin
      var Path := ExpandFileName(ACall.ArgText('path'));
      var Module: THandle;
      if not LoadedAs(Path, Module) then
        raise Exception.Create('not loaded: ' + Path);
      UnloadIdePlugin(Module);
      Shell.BuildMenu;
      Shell.BuildToolBar;
      EmitEvent('plugin.unloaded', ['path', Path]);
    end, 'tools', '', '', '', Shell);
  RegisterCommand('plugin.list', function: string begin Result := 'Plugins'; end,
    procedure(ACall: TCommandCall)
    begin
      var Plugins := TJsonArray.Create;
      for var Loaded in LoadedIdePlugins do
        Plugins.Add(JsonObjectOf(['path', Loaded.FileName, 'name', ChangeFileExt(ExtractFileName(Loaded.FileName),
          '')]));
      ACall.ResultDoc := JsonObjectOf(['plugins', Plugins]);
    end, 'tools', '', '', '', Shell);
end;

end.
