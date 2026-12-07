unit IdeRun;

{ running the program: started, watched, reset, its parameters, the leak report, and profiling it - moved out of TIdeShell }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Winapi.Windows, Vcl.WinForms, Vcl.WinControls, Vcl.Base.Forms, Vcl.TreeView,
  Vcl.TextEditor.CodeEditor, Vcl.TextEditor.StickyScroll, Vcl.TextEditor.Types, Vcl.TextEditor.Utils, LumiPe,
  { SC's own screen text in the current language: the packages' resourcestring
    registrations (a package build links them; a static program names them) }
  System.Consts.Core, IdeTypes;
{$ENDREGION}

type
  { the program Run started (its own window or console), until it ends }
  TStartedProgram = class
  private
    FProcess: THandle;
    FProcessId: Cardinal;
  public
    constructor Create(const AProgram: string; const AArguments: TArray<string>; const AFolder: string);
    destructor Destroy; override;
    function Running: Boolean;
    function ExitCode: Integer;
    procedure Terminate(AExitCode: Cardinal);
    property ProcessID: Cardinal read FProcessId;
  end;

  TIdeRun = class
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.WinForms.TWinForm;
    { Run with Profiler: the sampled routines (their lines under them); the run's profile events until its total }
    ProfileTree: TTreeView;
    ProfileEvents: TStringList;
    ProfiledProgram: string;
    Running: TStartedProgram;
    LastRunExitCode: Integer;
    constructor Create(AShell: Vcl.WinForms.TWinForm);
    procedure RunProgram;
    { Run > Attach to Process: the programs this user runs (but the IDE), the one chosen under the debugger }
    function RunningPrograms: TArray<TRunningProgram>;
    { Run > Parameters: the program's command line, kept in lumi.json ("runParameters") }
    function RunParameters: string;
    procedure SetRunParameters(const AText: string);
    procedure ResetProgram;
    procedure WatchProgram;
    procedure StopLeakReport;
    { the program under lumidbg profile (its arguments after it): the routines it spent its time in, at its end }
    procedure ProfileProgram(const AProgram: string; const AArguments: TArray<string>);
    { the profile events gathered: the tree, the routines by samples, each one's hottest lines under it }
    procedure ShowProfile;
    { Run > Run with Profiler: the project built with debug information, then profiled with its parameters }
    procedure ProfileRun;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils, Win32.System.Threading, System.JsonDataObjects, Vcl.Lang, System.Process, IdeShell, IdeStrings;
{$ENDREGION}

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeRunShell = class helper for TIdeRun
    function Shell: TIdeShell; inline;
  end;

function TIdeRunShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TStartedProgram.Create(const AProgram: string; const AArguments: TArray<string>; const AFolder: string);
begin
  inherited Create;
  var CommandLine := SCBuildCmdLine(AProgram, AArguments);
  UniqueString(CommandLine);
  var Startup := Default(STARTUPINFOW);
  Startup.cb := SizeOf(Startup);
  var Started: PROCESS_INFORMATION;
  if not CreateProcessW(nil, PWideChar(CommandLine), nil, nil, False, 0, nil, PWideChar(AFolder), Startup, Started) then
    RaiseLastOSError;
  CloseHandle(Started.hThread);
  FProcess := Started.hProcess;
  FProcessId := Started.dwProcessId;
end;

destructor TStartedProgram.Destroy;
begin
  if FProcess <> 0 then
    CloseHandle(FProcess);
  inherited;
end;

function TStartedProgram.Running: Boolean;
begin
  Result := WaitForSingleObject(FProcess, 0) = WAIT_TIMEOUT;
end;

function TStartedProgram.ExitCode: Integer;
begin
  var Code: Cardinal := 0;
  GetExitCodeProcess(FProcess, Code);
  Result := Integer(Code);
end;

procedure TStartedProgram.Terminate(AExitCode: Cardinal);
begin
  TerminateProcess(FProcess, AExitCode);
end;

constructor TIdeRun.Create(AShell: Vcl.WinForms.TWinForm);
begin
  inherited Create;
  ShellForm := AShell;
end;

{ Project > Metrics, as RAD Studio's QA Metrics: a unit (its lines, routines, complexity, average maintainability), its
  classes (methods, weighted methods - WMC -, the most complex) and their routines (Insight.Metrics' values), the
  routines without a class under the unit; the worst first. A double click opens the code. }
procedure TIdeRun.ProfileProgram(const AProgram: string; const AArguments: TArray<string>);
begin
  if Shell.Debugging.DebugRunning then
    Exit;
  ProfileEvents.Clear;
  ProfiledProgram := AProgram;
  ProfileTree.RootNodes.Clear;
  ProfileTree.Invalidate;
  Shell.ShowBottomPanel('profiler');
  Shell.Debugging.StartDebugger(['profile', AProgram] + AArguments, AProgram);
end;

procedure TIdeRun.ShowProfile;
begin
  { a file as the debug information names it: beside the program, else in the project by its name }
  var Located := function(const AName: string): string
    begin
      Result := '';
      if AName = '' then
        Exit;
      Result := ExpandFileName(ExtractFilePath(ProfiledProgram) + AName);
      if not FileExists(Result) and (Shell.FFolder <> '') and FileExists(TPath.Combine(Shell.FFolder, ExtractFileName(AName))) then
        Result := TPath.Combine(Shell.FFolder, ExtractFileName(AName));
    end;
  var Total := 0;
  for var Line in ProfileEvents do
  begin
    var Event := ParseJsonObject(Line);
    if Event = nil then
      Continue;
    try
      if Event.S['kind'] = 'total' then
        Total := Event.I['samples'];
    finally
      Event.Free;
    end;
  end;
  ProfileTree.RootNodes.BeginUpdate;
  try
    ProfileTree.RootNodes.Clear;
    if Total = 0 then
      Exit;
    { the routines, the most first (as sent) }
    for var Line in ProfileEvents do
    begin
      var Event := ParseJsonObject(Line);
      if Event = nil then
        Continue;
      try
        if Event.S['kind'] = 'routine' then
        begin
          var Node := TTreeNode(ProfileTree.RootNodes.Add);
          Node.Text := Format(SRes(@SProfileRoutine), [Event.S['name'], Event.I['samples'] * 100.0 / Total, Event.I['samples']]);
          Node.Hint := Located(Event.S['file']);
          Node.Tag := Event.I['line'];
          if Node.Hint <> '' then
            Node.SubText := ExtractFileName(Node.Hint) + '(' + IntToStr(Node.Tag) + ')';
        end;
      finally
        Event.Free;
      end;
    end;
    { each line under the routine it is in: the same file, the nearest start above it }
    for var Line in ProfileEvents do
    begin
      var Event := ParseJsonObject(Line);
      if Event = nil then
        Continue;
      try
        if Event.S['kind'] = 'line' then
        begin
          var FileName := Located(Event.S['file']);
          var Owner: TTreeNode := nil;
          for var Index := 0 to ProfileTree.RootNodes.Count - 1 do
          begin
            var Candidate := ProfileTree.RootNodes[Index];
            if SameText(Candidate.Hint, FileName) and (Candidate.Tag <= Event.I['line']) and
              ((Owner = nil) or (Candidate.Tag > Owner.Tag)) then
              Owner := Candidate;
          end;
          if Owner = nil then
            Continue;
          var Child := Owner.AddChild(ExtractFileName(FileName) + '(' + IntToStr(Event.I['line']) + ') — ' +
            FormatFloat('0.0', Event.I['samples'] * 100.0 / Total) + '%');
          Child.Hint := FileName;
          Child.Tag := Event.I['line'];
          if FileExists(FileName) then
          begin
            var Source := TFile.ReadAllLines(FileName);
            if (Child.Tag >= 1) and (Child.Tag <= Length(Source)) then
              Child.SubText := Trim(Source[Child.Tag - 1]);
          end;
        end;
      finally
        Event.Free;
      end;
    end;
    if ProfileTree.RootNodes.Count > 0 then
      ProfileTree.RootNodes[0].Expanded := True;
  finally
    ProfileTree.RootNodes.EndUpdate;
  end;
  ProfileTree.BuildFlatList;
  ProfileTree.Invalidate;
end;

function TIdeRun.RunParameters: string;
begin
  Result := '';
  var ProjectFile := IncludeTrailingPathDelimiter(Shell.FFolder) + 'lumi.json';
  if (Shell.FFolder = '') or not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    if Doc.Contains('runParameters') then
      Result := Doc.S['runParameters'];
  finally
    Doc.Free;
  end;
end;

procedure TIdeRun.SetRunParameters(const AText: string);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(Shell.FFolder) + 'lumi.json';
  if (Shell.FFolder = '') or not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    if Trim(AText) = '' then
    begin
      if Doc.Contains('runParameters') then
        Doc.Remove('runParameters');
    end
    else
      Doc.S['runParameters'] := Trim(AText);
    TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
end;

procedure TIdeRun.ProfileRun;
begin
  if Shell.Debugging.DebugRunning then
    Exit;
  Shell.SaveAll;
  Shell.BuildForDebugging := True;
  try
    Shell.ProjectArea.BuildProject;
  finally
    Shell.BuildForDebugging := False;
  end;
  if Shell.LastBuildOk and (Shell.LastOutput <> '') then
    ProfileProgram(Shell.LastOutput, SplitArguments(RunParameters));
end;

function TIdeRun.RunningPrograms: TArray<TRunningProgram>;
begin
  Result := nil;
  var Ids: array[0..4095] of Cardinal;
  var Needed: Cardinal := 0;
  if not K32EnumProcesses(@Ids[0], SizeOf(Ids), Needed) then
    Exit;
  for var Index := 0 to Integer(Needed div SizeOf(Cardinal)) - 1 do
  begin
    if (Ids[Index] = 0) or (Ids[Index] = GetCurrentProcessId) then
      Continue;
    { the ones this user may look into: their program file }
    var Handle := Win32.System.Threading.OpenProcess(Win32.System.Threading.PROCESS_QUERY_LIMITED_INFORMATION, False, Ids[Index]);
    if Handle = 0 then
      Continue;
    var Buffer: array[0..1023] of WideChar;
    var Size: Cardinal := Length(Buffer);
    if Win32.System.Threading.QueryFullProcessImageNameW(Handle, Win32.System.Threading.PROCESS_NAME_WIN32, @Buffer[0], @Size) then
    begin
      var Running: TRunningProgram;
      Running.Id := Ids[Index];
      Running.FileName := string(PWideChar(@Buffer[0]));
      Result := Result + [Running];
    end;
    CloseHandle(Handle);
  end;
  { by name (a short list: inserted in order) }
  for var Index := 1 to High(Result) do
  begin
    var Moving := Result[Index];
    var At := Index;
    while (At > 0) and (CompareText(ExtractFileName(Result[At - 1].FileName), ExtractFileName(Moving.FileName)) > 0) do
    begin
      Result[At] := Result[At - 1];
      Dec(At);
    end;
    Result[At] := Moving;
  end;
end;

procedure TIdeRun.RunProgram;
begin
  if Assigned(Running) and Running.Running then
  begin
    Shell.Log(SRes(@SLogRunBusy, [ExtractFileName(Shell.LastOutput)]));
    Exit;
  end;
  FreeAndNil(Running);
  if (Shell.LastOutput = '') or not FileExists(Shell.LastOutput) then
    Exit;
  Shell.StartLeakReport(Shell.LastOutput);
  try
    Running := TStartedProgram.Create(Shell.LastOutput, SplitArguments(RunParameters), ExtractFilePath(Shell.LastOutput));
    Shell.DiagTools.Attach(Running.ProcessID, Shell.LastOutput);
  finally
    StopLeakReport;
  end;
  LastRunExitCode := -1;
  Shell.Log(SRes(@SLogRun, [ExtractFileName(Shell.LastOutput)]));
  EmitEvent('run.started', ['program', Shell.LastOutput, 'pid', Integer(Running.ProcessID)]);
end;

procedure TIdeRun.ResetProgram;
begin
  if Assigned(Running) and Running.Running then
  begin
    Running.Terminate(1);
    Shell.Log(SRes(@SLogReset, [ExtractFileName(Shell.LastOutput)]));
  end;
end;

{ the program ended: its exit code, once }
procedure TIdeRun.WatchProgram;
begin
  if Assigned(Running) and not Running.Running then
  begin
    LastRunExitCode := Running.ExitCode;
    Shell.Log(SRes(@SLogRunEnded, [ExtractFileName(Shell.LastOutput), LastRunExitCode]));
    EmitEvent('run.ended', ['program', Shell.LastOutput, 'exitCode', LastRunExitCode]);
    FreeAndNil(Running);
    Shell.ShowLeaks;
  end;
end;

procedure TIdeRun.StopLeakReport;
begin
  { nothing else the IDE starts (the compiler, a terminal) gets it }
  SetEnvironmentVariableW('LUMI_LEAKS', nil);
  for var Saved in Shell.SavedEnvironment do
  begin
    var At := Pos('=', Saved);
    var Name := Copy(Saved, 1, At - 1);
    var Value := Copy(Saved, At + 1, MaxInt);
    if Value = '' then
      SetEnvironmentVariableW(PWideChar(UnicodeString(Name)), nil)
    else
      SetEnvironmentVariableW(PWideChar(UnicodeString(Name)), PWideChar(UnicodeString(Value)));
  end;
  Shell.SavedEnvironment := nil;
end;

end.
