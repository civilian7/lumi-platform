unit IdeProjectApi;

{ The open API's second stage (ToolsAPI v2): the project (what it is, its files, lumi.json's options a key at a
  time, the build configuration; building is ide.build, a job when asked) and running the program (start without
  the debugger, its state, end it, its parameters, the programs running) - commands (api\project.json, run.json),
  the plugins' IProjectServices and IRunServices on them. Events: project.optionsChanged, run.started, run.ended
  (build.* are the build's own). }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Vcl.WinForms;
{$ENDREGION}

type
  TIdeProjectApi = class
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.WinForms.TWinForm;
    constructor Create(AShell: Vcl.WinForms.TWinForm);
    procedure RegisterCommands;
    { the project's lumi.json ('' no project open) }
    function ProjectFile: string;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils, System.JsonDataObjects, Vcl.Commands, IdeTypes, IdeShell;
{$ENDREGION}

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeProjectApiShell = class helper for TIdeProjectApi
    function Shell: TIdeShell; inline;
  end;

function TIdeProjectApiShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeProjectApi.Create(AShell: Vcl.WinForms.TWinForm);
begin
  inherited Create;
  ShellForm := AShell;
end;

function TIdeProjectApi.ProjectFile: string;
begin
  Result := if Shell.FFolder = '' then '' else IncludeTrailingPathDelimiter(Shell.FFolder) + 'lumi.json';
end;

{ lumi.json read (an empty document when there is none); raises when no project is open }
function ReadProject(const AFile: string): TJsonObject;
begin
  if AFile = '' then
    raise Exception.Create('no project open');
  Result := if FileExists(AFile) then ParseJsonObject(TFile.ReadAllText(AFile, TEncoding.UTF8)) else nil;
  if Result = nil then
    Result := TJsonObject.Create;
end;

{ ASource's ASourceName as ATarget's ATargetName, whatever kind of value it is (a copy) }
procedure CopyJsonValue(ASource: TJsonObject; const ASourceName: string; ATarget: TJsonObject; const ATargetName: string);
begin
  case ASource.Types[ASourceName] of
    jdtString: ATarget.S[ATargetName] := ASource.S[ASourceName];
    jdtInt, jdtLong, jdtULong: ATarget.L[ATargetName] := ASource.L[ASourceName];
    jdtFloat: ATarget.F[ATargetName] := ASource.F[ASourceName];
    jdtBool: ATarget.B[ATargetName] := ASource.B[ASourceName];
    jdtArray: ATarget.A[ATargetName] := ASource.A[ASourceName].Clone;
    jdtObject:
      if ASource.O[ASourceName] = nil then
        ATarget.O[ATargetName] := nil
      else
        ATarget.O[ATargetName] := ASource.O[ASourceName].Clone;
  else
    ATarget.O[ATargetName] := nil;
  end;
end;

procedure TIdeProjectApi.RegisterCommands;
begin
  var Api := Self;
  var Shell := Self.Shell;

  RegisterCommand('project.info', function: string begin Result := 'The project'; end,
    procedure(ACall: TCommandCall)
    begin
      var Folder := Shell.FFolder;
      if Folder = '' then
        raise Exception.Create('no project open');
      var Sources := TJsonArray.Create;
      for var Source in Shell.SearchFiles('*.pas;*.dpr;*.form', Folder) do
        Sources.Add(Source);
      var Projects := TJsonArray.Create;
      for var Project in Shell.ProjectArea.GroupProjects do
        Projects.Add(Project);
      var Configurations := TJsonArray.Create;
      for var Configuration in Shell.ProjectArea.ProjectConfigurations(Folder) do
        Configurations.Add(Configuration);
      ACall.ResultDoc := JsonObjectOf(['folder', Folder, 'name', ExtractFileName(ExcludeTrailingPathDelimiter(Folder)),
        'configuration', Shell.ProjectArea.ActiveConfiguration(Folder), 'configurations', Configurations,
        'output', Shell.LastOutput, 'lastBuildOk', Shell.LastBuildOk, 'files', Sources, 'group',
        Shell.ProjectArea.GroupFile, 'groupProjects', Projects]);
    end, 'project', '', '', '', Shell);
  RegisterCommand('project.addFile', function: string begin Result := 'Add a file to the project'; end,
    procedure(ACall: TCommandCall)
    begin
      var Source := ACall.ArgText('path');
      if not FileExists(Source) then
        raise Exception.Create('no such file: ' + Source);
      if Shell.FFolder = '' then
        raise Exception.Create('no project open');
      ACall.Result := Shell.ProjectArea.AddFilesToProject([Source]) > 0;
      if ACall.Result then
        EmitEvent('project.fileAdded', ['project', Shell.FFolder, 'path',
          TPath.Combine(Shell.FFolder, ExtractFileName(Source))]);
    end, 'project', '', '', '', Shell);
  RegisterCommand('project.option', function: string begin Result := 'A project option'; end,
    procedure(ACall: TCommandCall)
    begin
      var Doc := ReadProject(Api.ProjectFile);
      try
        var Key := ACall.ArgText('key');
        var Config := ACall.ArgText('configuration');
        var Answer := JsonObjectOf(['key', Key]);
        { a configuration's: its own value, else the project's (inherited, Delphi's Base) }
        var Own: TJsonObject := nil;
        if (Config <> '') and (Doc.Types['configurations'] = jdtObject) and
          (Doc.O['configurations'].Types[Config] = jdtObject) then
          Own := Doc.O['configurations'].O[Config];
        if (Config <> '') and (Own = nil) then
          raise Exception.Create('no build configuration ' + Config);
        if Assigned(Own) and Own.Contains(Key) then
          CopyJsonValue(Own, Key, Answer, 'value')
        else if Doc.Contains(Key) then
          CopyJsonValue(Doc, Key, Answer, 'value')
        else
          Answer.O['value'] := nil;
        if Config <> '' then
        begin
          Answer.S['configuration'] := Config;
          Answer.B['inherited'] := not Own.Contains(Key);
        end;
        ACall.ResultDoc := Answer;
      finally
        Doc.Free;
      end;
    end, 'project', '', '', '', Shell);
  RegisterCommand('project.setOption', function: string begin Result := 'Set a project option'; end,
    procedure(ACall: TCommandCall)
    begin
      var Key := ACall.ArgText('key');
      if Key = '' then
        raise Exception.Create('needs a key');
      // the value as JSON text (a quoted string, a number, true, an array, an object); null takes the key away
      var Given := ParseJsonObject('{"v":' + ACall.ArgText('value', 'null') + '}');
      if Given = nil then
        raise Exception.Create('value is not JSON: ' + ACall.ArgText('value'));
      var Doc := ReadProject(Api.ProjectFile);
      try
        var Config := ACall.ArgText('configuration');
        var Target := Doc;
        if Config <> '' then
        begin
          if (Doc.Types['configurations'] <> jdtObject) or (Doc.O['configurations'].Types[Config] <> jdtObject) then
            raise Exception.Create('no build configuration ' + Config);
          Target := Doc.O['configurations'].O[Config];
        end;
        var Clearing := (Given.Types['v'] = jdtNone) or (Given.Types['v'] = jdtObject) and (Given.O['v'] = nil);
        { a configuration's value the same as the project's: not kept, it inherits it (Delphi's) }
        if (Config <> '') and not Clearing and Doc.Contains(Key) then
        begin
          var BaseValue := TJsonObject.Create;
          try
            CopyJsonValue(Doc, Key, BaseValue, 'v');
            Clearing := BaseValue.ToJSON(True) = Given.ToJSON(True);
          finally
            BaseValue.Free;
          end;
        end;
        if Target.Contains(Key) then
          Target.Remove(Key);
        if not Clearing then
          CopyJsonValue(Given, 'v', Target, Key);
        TFile.WriteAllText(Api.ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
      finally
        Doc.Free;
        Given.Free;
      end;
      EmitEvent('project.optionsChanged', ['project', Shell.FFolder, 'key', Key]);
    end, 'project', '', '', '', Shell);
  RegisterCommand('project.setConfiguration', function: string begin Result := 'Set the build configuration'; end,
    procedure(ACall: TCommandCall)
    begin
      if Shell.FFolder = '' then
        raise Exception.Create('no project open');
      Shell.ProjectArea.SetActiveConfiguration(Shell.FFolder, ACall.ArgText('name'));
      Shell.ProjectArea.UpdateConfigurationMenu;
      EmitEvent('project.optionsChanged', ['project', Shell.FFolder, 'key', 'configuration']);
      ACall.Result := Shell.ProjectArea.ActiveConfiguration(Shell.FFolder);
    end, 'project', '', '', '', Shell);

  { running the program (without the debugger: Run > Run Without Debugging) }
  var RunState := function: TJsonObject
    begin
      var Running := Assigned(Shell.Runner.Running) and Shell.Runner.Running.Running;
      Result := JsonObjectOf(['program', Shell.LastOutput, 'running', Running, 'pid',
        if Running then Integer(Shell.Runner.Running.ProcessID) else 0, 'exitCode', Shell.Runner.LastRunExitCode,
        'parameters', Shell.Runner.RunParameters]);
    end;
  RegisterCommand('run.start', function: string begin Result := 'Run the program'; end,
    procedure(ACall: TCommandCall)
    begin
      if (Shell.LastOutput = '') or not FileExists(Shell.LastOutput) then
        raise Exception.Create('no program built: build first');
      Shell.Runner.RunProgram;
      ACall.ResultDoc := RunState();
    end, 'run', '', '', '', Shell);
  RegisterCommand('run.state', function: string begin Result := 'The running program'; end,
    procedure(ACall: TCommandCall) begin ACall.ResultDoc := RunState(); end, 'run', '', '', '', Shell);
  RegisterCommand('run.terminate', function: string begin Result := 'End the running program'; end,
    procedure(ACall: TCommandCall)
    begin
      var Was := Assigned(Shell.Runner.Running) and Shell.Runner.Running.Running;
      Shell.Runner.ResetProgram;
      ACall.Result := Was;
    end, 'run', '', '', '', Shell);
  RegisterCommand('run.getParameters', function: string begin Result := 'The run parameters'; end,
    procedure(ACall: TCommandCall) begin ACall.Result := Shell.Runner.RunParameters; end, 'run', '', '', '', Shell);
  RegisterCommand('run.setParameters', function: string begin Result := 'Set the run parameters'; end,
    procedure(ACall: TCommandCall)
    begin
      if Shell.FFolder = '' then
        raise Exception.Create('no project open');
      Shell.Runner.SetRunParameters(ACall.ArgText('parameters'));
    end, 'run', '', '', '', Shell);
  RegisterCommand('run.programs', function: string begin Result := 'Programs running'; end,
    procedure(ACall: TCommandCall)
    begin
      var Programs := TJsonArray.Create;
      for var Running in Shell.Runner.RunningPrograms do
        Programs.Add(JsonObjectOf(['pid', Running.Id, 'file', Running.FileName]));
      ACall.ResultDoc := JsonObjectOf(['programs', Programs]);
    end, 'run', '', '', '', Shell);
end;

end.
