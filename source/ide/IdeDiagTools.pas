unit IdeDiagTools;

{ d7studio's Diagnostic Tools (View > Debug Windows > Diagnostic Tools): the program the IDE runs (Run, Run Without
  Debugging) sampled twice a second - its memory and CPU as graphs, a lane of its events (started, exceptions,
  ended), and its counters (threads, handles, GDI and USER objects, I/O) - with pause, clear, copy and CSV export.
  The sampler reads the process from outside (a handle that queries it), so the program needs nothing. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, System.Types, System.Math, System.UITypes, Winapi.Windows, Vcl.WinControls,
  Vcl.Controls, Vcl.Direct2D, Vcl.Themes, Vcl.Timers, Vcl.Panel, Vcl.Buttons, Vcl.ListBox;
{$ENDREGION}

type
  TDiagSample = record
    { milliseconds since the program started being watched }
    Time: Int64;
    Cpu: Double;
    PrivateBytes, WorkingSet: UInt64;
    Threads, Handles, GdiObjects, UserObjects: Integer;
    ReadBytes, WriteBytes: UInt64;
  end;

  TDiagEvent = record
    Time: Int64;
    Text: string;
  end;

  { the samples of one program (its process from outside) }
  TDiagSampler = class
  private
    FProcess: THandle;
    FProcessId: Cardinal;
    FProgram: string;
    FStart, FLastTick: UInt64;
    FLastCpuTime: UInt64;
    FSamples: TArray<TDiagSample>;
    FEvents: TArray<TDiagEvent>;
  public
    destructor Destroy; override;
    { watching AProcessId from now (the earlier samples kept until Clear); False: it cannot be opened }
    function Attach(AProcessId: Cardinal; const AProgram: string): Boolean;
    { it ended: one event, no more samples }
    procedure Detach(const AText: string);
    function Attached: Boolean;
    { one sample now (nothing when not attached or it has ended); True: one was added }
    function Sample: Boolean;
    procedure AddEvent(const AText: string);
    procedure Clear;
    { the samples as CSV (a header line, then one line a sample) }
    function CsvText: string;
    { the counters of the last sample, a line each }
    function CountersText: string;
    function Elapsed: Int64;
    property Samples: TArray<TDiagSample> read FSamples;
    property Events: TArray<TDiagEvent> read FEvents;
    property ProcessId: Cardinal read FProcessId;
    property ProgramName: string read FProgram;
  end;

  { the graphs: memory (private bytes, working set) and CPU over the time watched, the events' lane under them, the
    last sample's counters along the top }
  TDiagGraph = class(TCustomControl)
  private
    FSampler: TDiagSampler;
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
  public
    property Sampler: TDiagSampler read FSampler write FSampler;

  public
    function AutomationKind: TAutomationKind; override;
  end;

  { the panel: its buttons (pause, clear, copy, export), the graphs, the events; a sample twice a second }
  TDiagTools = class(TComponent)
  private
    FTimer: Vcl.Timers.TTimer;
    FPauseButton: TButton;
    FShownEvents: Integer;
    procedure Tick(Sender: TObject);
    procedure SetPaused(AValue: Boolean);
  public
    Panel: TPanel;
    Graph: TDiagGraph;
    EventList: TListBox;
    Sampler: TDiagSampler;
    Paused: Boolean;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { the program the IDE started (Run, or the debugger's) watched from now }
    procedure Attach(AProcessId: Cardinal; const AProgram: string);
    procedure AddEvent(const AText: string);
    { a sample now and the panel drawn again (the timer's; tests) }
    procedure Refresh;
    procedure Clear;
    procedure CopyToClipboard;
    procedure ExportCsv;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils, Winapi.TlHelp32, Win32.System.ProcessStatus, Win32.System.Threading, Vcl.Clipbrd, Vcl.Base.Dialogs, System.Lang,
  IdeStrings;
{$ENDREGION}

function FileTimeValue(const ATime: TFileTime): UInt64;
begin
  Result := UInt64(ATime.dwHighDateTime) shl 32 or ATime.dwLowDateTime;
end;

{ TDiagSampler }

destructor TDiagSampler.Destroy;
begin
  if FProcess <> 0 then
    CloseHandle(FProcess);
  inherited;
end;

function TDiagSampler.Elapsed: Int64;
begin
  Result := if FStart = 0 then 0 else Int64(GetTickCount64 - FStart);
end;

function TDiagSampler.Attach(AProcessId: Cardinal; const AProgram: string): Boolean;
begin
  if FProcess <> 0 then
    CloseHandle(FProcess);
  FProcess := OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ or SYNCHRONIZE, False, AProcessId);
  if FProcess = 0 then
    FProcess := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION or SYNCHRONIZE, False, AProcessId);
  Result := FProcess <> 0;
  if not Result then
    Exit;
  FProcessId := AProcessId;
  FProgram := AProgram;
  if FStart = 0 then
    FStart := GetTickCount64;
  FLastTick := 0;
  FLastCpuTime := 0;
  AddEvent(SRes(@SDiagStarted, [ExtractFileName(AProgram), AProcessId]));
end;

procedure TDiagSampler.Detach(const AText: string);
begin
  if FProcess = 0 then
    Exit;
  CloseHandle(FProcess);
  FProcess := 0;
  AddEvent(AText);
end;

function TDiagSampler.Attached: Boolean;
begin
  Result := FProcess <> 0;
end;

procedure TDiagSampler.AddEvent(const AText: string);
begin
  if FStart = 0 then
    FStart := GetTickCount64;
  var Event := Default(TDiagEvent);
  Event.Time := Elapsed;
  Event.Text := AText;
  FEvents := FEvents + [Event];
end;

procedure TDiagSampler.Clear;
begin
  FSamples := nil;
  FEvents := nil;
  FStart := if FProcess <> 0 then GetTickCount64 else 0;
end;

function TDiagSampler.Sample: Boolean;
begin
  Result := False;
  if FProcess = 0 then
    Exit;
  { ended: its exit code an event, no more samples }
  if WaitForSingleObject(FProcess, 0) = WAIT_OBJECT_0 then
  begin
    var Code: DWORD := 0;
    GetExitCodeProcess(FProcess, Code);
    Detach(SRes(@SDiagEnded, [Integer(Code)]));
    Exit;
  end;
  var Item := Default(TDiagSample);
  Item.Time := Elapsed;
  { CPU: the process's time since the last sample over the wall time, on all processors }
  var Created, Exited, Kernel, User: TFileTime;
  if GetProcessTimes(FProcess, Created, Exited, Kernel, User) then
  begin
    var CpuTime := FileTimeValue(Kernel) + FileTimeValue(User);
    var Tick := GetTickCount64;
    if (FLastTick > 0) and (Tick > FLastTick) then
      Item.Cpu := EnsureRange((CpuTime - FLastCpuTime) / 10000 / (Tick - FLastTick) / Max(1, TThread.ProcessorCount) * 100, 0, 100);
    FLastCpuTime := CpuTime;
    FLastTick := Tick;
  end;
  var Memory := Default(PROCESS_MEMORY_COUNTERS_EX);
  Memory.cb := SizeOf(Memory);
  if K32GetProcessMemoryInfo(FProcess, PPROCESS_MEMORY_COUNTERS(@Memory), SizeOf(Memory)) then
  begin
    Item.PrivateBytes := Memory.PrivateUsage;
    Item.WorkingSet := Memory.WorkingSetSize;
  end;
  var HandleCount: Cardinal := 0;
  if GetProcessHandleCount(FProcess, HandleCount) then
    Item.Handles := HandleCount;
  Item.GdiObjects := GetGuiResources(FProcess, GR_GDIOBJECTS);
  Item.UserObjects := GetGuiResources(FProcess, GR_USEROBJECTS);
  var Io := Default(IO_COUNTERS);
  if GetProcessIoCounters(FProcess, @Io) then
  begin
    Item.ReadBytes := Io.ReadTransferCount;
    Item.WriteBytes := Io.WriteTransferCount;
  end;
  { its threads: the system's list of them }
  var Snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0);
  if Snapshot <> INVALID_HANDLE_VALUE then
    try
      var Entry := Default(THREADENTRY32);
      Entry.dwSize := SizeOf(Entry);
      if Thread32First(Snapshot, Entry) then
        repeat
          if Entry.th32OwnerProcessID = FProcessId then
            Inc(Item.Threads);
          Entry.dwSize := SizeOf(Entry);
        until not Thread32Next(Snapshot, Entry);
    finally
      CloseHandle(Snapshot);
    end;
  FSamples := FSamples + [Item];
  Result := True;
end;

function TDiagSampler.CsvText: string;
begin
  var Lines := TStringList.Create;
  try
    Lines.Add('time_ms,cpu_percent,private_bytes,working_set,threads,handles,gdi_objects,user_objects,read_bytes,write_bytes');
    var Invariant := TFormatSettings.Invariant;
    for var Item in FSamples do
      Lines.Add(Format('%d,%.1f,%d,%d,%d,%d,%d,%d,%d,%d', [Item.Time, Item.Cpu, Item.PrivateBytes, Item.WorkingSet,
        Item.Threads, Item.Handles, Item.GdiObjects, Item.UserObjects, Item.ReadBytes, Item.WriteBytes], Invariant));
    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

function TDiagSampler.CountersText: string;
begin
  if Length(FSamples) = 0 then
    Exit('');
  var Last := FSamples[High(FSamples)];
  Result := SRes(@SDiagCounters, [Last.Cpu, Last.PrivateBytes / 1048576, Last.WorkingSet / 1048576, Last.Threads,
    Last.Handles, Last.GdiObjects, Last.UserObjects, Last.ReadBytes / 1048576, Last.WriteBytes / 1048576]);
end;

{ TDiagGraph }

procedure TDiagGraph.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  ACanvas.FillRect(ClientRect, Theme('bg'));
  var Text := Theme('text');
  var Muted := Theme('text.secondary');
  var Border := Theme('border');
  var Accent := Theme('accent');
  var Pad := MulDiv(8, CurrentPPI, 96);
  var LineHeight := MulDiv(20, CurrentPPI, 96);
  var FontName := Font.Name;
  var FontSize := Font.Size;
  ACanvas.SetFont(FontName, FontSize);
  if FSampler = nil then
    Exit;
  { the counters along the top }
  ACanvas.DrawTextRect(Rect(Pad, 0, ClientWidth - Pad, LineHeight), FSampler.CountersText, taLeftJustify, Text);
  var Samples := FSampler.Samples;
  var Events := FSampler.Events;
  { the time shown: all of it, at least a minute }
  var Span := Max(Int64(60000), FSampler.Elapsed);
  var Left := Pad + MulDiv(48, CurrentPPI, 96);
  var Right := ClientWidth - Pad;
  var LaneHeight := MulDiv(18, CurrentPPI, 96);
  var Top := LineHeight + Pad;
  var Bottom := ClientHeight - LaneHeight - Pad;
  if (Right - Left < 20) or (Bottom - Top < 40) then
    Exit;
  var Middle := (Top + Bottom) div 2;
  var XOf := function(ATime: Int64): Integer
    begin
      Result := Left + Round((Right - Left) * ATime / Span);
    end;
  { two charts: memory over CPU, each with its scale's top value at its left }
  var MaxMemory: UInt64 := 16 * 1048576;
  for var Item in Samples do
    MaxMemory := Max(MaxMemory, Max(Item.PrivateBytes, Item.WorkingSet));
  var Charts: array[0..1] of TRect;
  Charts[0] := Rect(Left, Top, Right, Middle - Pad div 2);
  Charts[1] := Rect(Left, Middle + Pad div 2, Right, Bottom);
  for var Chart in Charts do
  begin
    ACanvas.DrawLine(Chart.Left, Chart.Bottom, Chart.Right, Chart.Bottom, Border);
    ACanvas.DrawLine(Chart.Left, Chart.Top, Chart.Right, Chart.Top, Border, 0.4);
  end;
  ACanvas.DrawTextRect(Rect(Pad, Charts[0].Top - LineHeight div 2, Left - 4, Charts[0].Top + LineHeight div 2),
    Format('%.0f MB', [MaxMemory / 1048576]), taRightJustify, Muted);
  ACanvas.DrawTextRect(Rect(Pad, Charts[0].Bottom - LineHeight, Left - 4, Charts[0].Bottom), SRes(@SDiagMemory), taRightJustify, Muted);
  ACanvas.DrawTextRect(Rect(Pad, Charts[1].Top - LineHeight div 2, Left - 4, Charts[1].Top + LineHeight div 2), '100%',
    taRightJustify, Muted);
  ACanvas.DrawTextRect(Rect(Pad, Charts[1].Bottom - LineHeight, Left - 4, Charts[1].Bottom), 'CPU', taRightJustify, Muted);
  var Working := Theme('text.secondary');
  for var Index := 1 to High(Samples) do
  begin
    var X1 := XOf(Samples[Index - 1].Time);
    var X2 := XOf(Samples[Index].Time);
    var MemoryHeight := Charts[0].Height;
    ACanvas.DrawLine(X1, Charts[0].Bottom - Round(MemoryHeight * Samples[Index - 1].WorkingSet / MaxMemory), X2,
      Charts[0].Bottom - Round(MemoryHeight * Samples[Index].WorkingSet / MaxMemory), Working, 0.6, 1);
    ACanvas.DrawLine(X1, Charts[0].Bottom - Round(MemoryHeight * Samples[Index - 1].PrivateBytes / MaxMemory), X2,
      Charts[0].Bottom - Round(MemoryHeight * Samples[Index].PrivateBytes / MaxMemory), Accent, 1, 2);
    var CpuHeight := Charts[1].Height;
    ACanvas.DrawLine(X1, Charts[1].Bottom - Round(CpuHeight * Samples[Index - 1].Cpu / 100), X2,
      Charts[1].Bottom - Round(CpuHeight * Samples[Index].Cpu / 100), Accent, 1, 2);
  end;
  { the events' lane: a mark each }
  var LaneTop := Bottom + Pad div 2;
  ACanvas.DrawLine(Left, LaneTop + LaneHeight div 2, Right, LaneTop + LaneHeight div 2, Border);
  for var Event in Events do
  begin
    var X := XOf(Event.Time);
    ACanvas.FillRoundRect(Rect(X - 3, LaneTop + 3, X + 3, LaneTop + LaneHeight - 3), 2,
      if Event.Text.StartsWith(SRes(@SDiagException, [''])) then clRed else Accent);
  end;
  ACanvas.DrawTextRect(Rect(Right - MulDiv(120, CurrentPPI, 96), LaneTop, Right, LaneTop + LaneHeight),
    Format('%d s', [Span div 1000]), taRightJustify, Muted);
end;

type
  { a button's click that runs a procedure (owned by the button) }
  TDiagButtonHolder = class(TComponent)
  public
    Action: TProc;
    procedure Click(Sender: TObject);
  end;

procedure TDiagButtonHolder.Click(Sender: TObject);
begin
  if Assigned(Action) then
    Action();
end;

function ToolButtonOf(AOwner: TComponent; const AAction: TProc): TNotifyEvent;
begin
  var Holder := TDiagButtonHolder.Create(AOwner);
  Holder.Action := AAction;
  Result := Holder.Click;
end;

{ TDiagTools }

constructor TDiagTools.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Sampler := TDiagSampler.Create;
  Panel := TPanel.Create(Self);
  var Bar := TPanel.Create(Self);
  Bar.Parent := Panel;
  Bar.Align := alTop;
  Bar.Height := 34;
  var Left := 4;
  var Tools := Self;
  var AddButton := function(const ACaption: string; const AAction: TProc): TButton
    begin
      Result := TButton.Create(Tools);
      Result.Parent := Bar;
      Result.Caption := ACaption;
      Result.SetBounds(Left, 3, 110, 28);
      Result.OnClick := ToolButtonOf(Result, AAction);
      Inc(Left, 116);
    end;
  FPauseButton := AddButton(SRes(@SDiagPause), procedure begin SetPaused(not Paused); end);
  AddButton(SRes(@SDiagClear), procedure begin Clear; end);
  AddButton(SRes(@SDiagCopy), procedure begin CopyToClipboard; end);
  AddButton(SRes(@SDiagExport), procedure begin ExportCsv; end);
  EventList := TListBox.Create(Self);
  EventList.Parent := Panel;
  EventList.Align := alRight;
  EventList.Width := 300;
  Graph := TDiagGraph.Create(Self);
  Graph.Parent := Panel;
  Graph.Align := alClient;
  Graph.Sampler := Sampler;
  FTimer := Vcl.Timers.TTimer.Create(Self);
  FTimer.Interval := 500;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TDiagTools.Destroy;
begin
  FTimer.Enabled := False;
  inherited;
  Sampler.Free;
end;

procedure TDiagTools.SetPaused(AValue: Boolean);
begin
  Paused := AValue;
  FPauseButton.Caption := SRes(if Paused then @SDiagResume else @SDiagPause);
end;

procedure TDiagTools.Attach(AProcessId: Cardinal; const AProgram: string);
begin
  if Sampler.Attach(AProcessId, AProgram) then
    Refresh;
end;

procedure TDiagTools.AddEvent(const AText: string);
begin
  Sampler.AddEvent(AText);
  Refresh;
end;

procedure TDiagTools.Tick(Sender: TObject);
begin
  if not Paused and Sampler.Attached then
    Refresh;
end;

procedure TDiagTools.Refresh;
begin
  Sampler.Sample;
  { the events not listed yet }
  var Events := Sampler.Events;
  if Length(Events) < FShownEvents then
  begin
    EventList.Items.Clear;
    FShownEvents := 0;
  end;
  for var Index := FShownEvents to High(Events) do
    EventList.Items.Add(Format('%d.%d s  %s', [Events[Index].Time div 1000, Events[Index].Time mod 1000 div 100,
      Events[Index].Text]));
  FShownEvents := Length(Events);
  Graph.Invalidate;
end;

procedure TDiagTools.Clear;
begin
  Sampler.Clear;
  EventList.Items.Clear;
  FShownEvents := 0;
  Graph.Invalidate;
end;

procedure TDiagTools.CopyToClipboard;
begin
  Vcl.Clipbrd.Clipboard.AsText := Sampler.CountersText + sLineBreak + sLineBreak + Sampler.CsvText;
end;

procedure TDiagTools.ExportCsv;
begin
  var SaveDialog := Vcl.Base.Dialogs.TFileSaveDialog.Create(nil);
  try
    SaveDialog.DefaultExt := 'csv';
    SaveDialog.Filter := 'CSV (*.csv)|*.csv';
    if SaveDialog.Execute(0) then
      TFile.WriteAllText(SaveDialog.FileName, Sampler.CsvText, TEncoding.UTF8);
  finally
    SaveDialog.Free;
  end;
end;

function TDiagGraph.AutomationKind: TAutomationKind;
begin
  Result := akImage;
end;

end.
