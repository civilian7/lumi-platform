program PilotDemo6;

{ Port pilot P6: the IDE's frame. A TSCDockHost lays out docked panels the
  way the IDE will: a file list on the left, the code editor in the middle,
  the object inspector on the right, and output with a tabbed error list at
  the bottom. Each panel's content is a real SC control.

  PilotDemo6            shows the form
  PilotDemo6 <file.bmp> lays out, prints each check, paints the form into the
                        file and quits (exit code 1 if a check fails) }

uses
  SysUtils, Classes, Types, Winapi.Windows, Vcl.Forms, Vcl.Controls,
  SCBase, SCLabels, SCDock.Types, SCDock.Layout, SCDock.Panel, SCDock.Host, SCInspector,
  TextEditor.SCCodeEditor;

type
  TPilot = class(TForm)
  public
    Dock: TSCDockHost;
    Editor: TSCCodeEditor;
    Inspector: TSCObjectInspector;
    function NewPanel(const AId, ATitle: string; AContent: TControl): TSCDockPanel;
    function NewNote(const AText: string): TSCLabel;
    procedure Build;
  end;

function TPilot.NewNote(const AText: string): TSCLabel;
begin
  Result := TSCLabel.Create(Self);
  Result.Caption := AText;
end;

function TPilot.NewPanel(const AId, ATitle: string; AContent: TControl): TSCDockPanel;
begin
  Result := TSCDockPanel.Create(Self);
  Result.PanelId := AId;
  Result.Title := ATitle;
  Result.Content := AContent;
  Dock.Docking.RegisterPanel(Result);
end;

procedure TPilot.Build;
begin
  Caption := 'SC port pilot 6';
  SetBounds(60, 60, 1000, 640);

  Dock := TSCDockHost.Create(Self);
  Dock.Parent := Self;
  Dock.Align := alClient;

  Editor := TSCCodeEditor.Create(Self);
  Editor.SetLanguage('Object Pascal');
  Editor.Text := 'unit Main;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak + 'end.';

  Inspector := TSCObjectInspector.Create(Self);

  NewPanel('files', '파일', NewNote('Main.pas' + sLineBreak + 'Main.form' + sLineBreak + 'Main.css'));
  NewPanel('editor', 'Main.pas', Editor);
  NewPanel('inspector', '속성', Inspector);
  NewPanel('output', '출력', NewNote('빌드 성공 — 오류 0, 경고 0'));
  NewPanel('errors', '오류 목록', NewNote('(비어 있음)'));

  Dock.Docking.AddFirstPanel('editor');
  Dock.Docking.DockPanel('editor', daLeft, 'files');
  Dock.Docking.DockPanel('editor', daRight, 'inspector');
  Dock.Docking.DockPanel('editor', daBottom, 'output');
  Dock.Docking.DockPanel('output', daCenter, 'errors');
  { the IDE's proportions: narrow side panels, the editor takes the rest, a short output }
  var Sizes := GetEnvironmentVariable('PILOT_SIZES');
  if Sizes = '' then
    Sizes := 'fio';
  if Pos('f', Sizes) > 0 then
    Dock.Docking.Layout.FindLeafOf('files').Size := TSCDockSize.Pixel(200);
  if Pos('i', Sizes) > 0 then
    Dock.Docking.Layout.FindLeafOf('inspector').Size := TSCDockSize.Pixel(260);
  if Pos('o', Sizes) > 0 then
    Dock.Docking.Layout.FindLeafOf('output').Size := TSCDockSize.Pixel(150);
  if GetEnvironmentVariable('PILOT_NORELAYOUT') = '' then
    Dock.Docking.Relayout;

  Inspector.Component := Editor;
end;

{ the first exception raised, with where (diagnostics: a destructor after a
  failed constructor would otherwise hide it) }
procedure ReportRaise(Obj: TObject; Addr: CodePointer; Frame: Pointer; FrameCount: Longint;
  Frames: PCodePointer; Context: Pointer; Hardware: Boolean);
begin
  if Obj is Exception then
    WriteLn(ErrOutput, 'raised ', Obj.ClassName, ': ', Exception(Obj).Message, ' at ', BackTraceStrFunc(Addr));
  var Captured: array[0..40] of CodePointer;
  var Count := CaptureBacktrace(0, Length(Captured), @Captured[0]);
  for var Index := 0 to Count - 1 do
    WriteLn(ErrOutput, '  ', BackTraceStrFunc(Captured[Index]));
  ExceptionContextProc := nil;
end;

type
  TOSExceptionConverter = function(Code: Longint; const Rec: TExceptionRecord): Pointer;

var
  PreviousExceptObjProc: Pointer;

{ the same for an OS exception (access violation ...): its address, once }
function ReportOSException(Code: Longint; const Rec: TExceptionRecord): Pointer;
begin
  WriteLn(ErrOutput, 'os exception ', Code, ' at ', BackTraceStrFunc(Rec.ExceptionAddress));
  var Frames: array[0..40] of CodePointer;
  var Count := CaptureBacktrace(0, Length(Frames), @Frames[0]);
  for var Index := 0 to Count - 1 do
    WriteLn(ErrOutput, '  ', BackTraceStrFunc(Frames[Index]));
  ExceptObjProc := PreviousExceptObjProc;
  Result := TOSExceptionConverter(PreviousExceptObjProc)(Code, Rec);
end;

var
  Pilot: TPilot;
  Failures: Integer = 0;

procedure Check(const AStep: string; AOk: Boolean; const ADetail: string);
begin
  WriteLn(if AOk then 'ok   ' else 'FAIL ', AStep, ': ', ADetail);
  if not AOk then
    Inc(Failures);
end;

begin
  if GetEnvironmentVariable('PILOT_TRACE') <> '' then
  begin
    ExceptionContextProc := ReportRaise;
    PreviousExceptObjProc := ExceptObjProc;
    ExceptObjProc := @ReportOSException;
  end;
  Application.Initialize;
  Pilot := TPilot.CreateNew(Application);
  Pilot.Build;
  if ParamCount >= 1 then
  begin
    Pilot.Show;
    Application.ProcessMessages;
    var Docking := Pilot.Dock.Docking;
    Check('panels', Docking.PanelCount = 5, 'count=' + IntToStr(Docking.PanelCount));
    var Editor := Pilot.Editor;
    var Inspector := Pilot.Inspector;
    Check('editor placed', Editor.Width > 400, Format('editor %dx%d', [Editor.Width, Editor.Height]));
    Check('inspector placed', (Inspector.Width > 80) and
      (Inspector.ClientToScreen(Point(0, 0)).X > Editor.ClientToScreen(Point(0, 0)).X + Editor.Width div 2),
      Format('inspector %dx%d', [Inspector.Width, Inspector.Height]));
    Check('editor text', Editor.Lines.Count = 7, 'lines=' + IntToStr(Editor.Lines.Count));
    if GetEnvironmentVariable('PILOT_TRACE') <> '' then
      WriteLn(ErrOutput, Format('editor top=%d visible=%d charwidth=%d lineheight=%d visible=%s showing=%s',
        [Editor.TopLine, Editor.VisibleLineCount, Editor.CharWidth, Editor.LineHeight,
         BoolToStr(Editor.Visible, True), BoolToStr(Editor.Showing, True)]));
    Pilot.SaveScreenshot(ParamStr(1));
    if Failures > 0 then
      Halt(1);
    Exit;
  end;
  Pilot.Show;
  Application.Run;
end.
