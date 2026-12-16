unit NotepadForm;

{ A Notepad clone. The layout, the menus and every command are in NotepadForm.form:
  each command is an action of Actions, and a menu item only points at its action.
  The standard edit commands (undo, cut, copy, paste, delete, select all) are TEditAction:
  they act on the editor in front, with no code here. }

interface

uses
  System.SysUtils, System.Classes, Vcl.Base.Forms, Vcl.Bar, Vcl.StatusBar, Vcl.Memo, Vcl.ActionList, Vcl.StdActns,
  Vcl.Timers, FindForm;

type
  TNotepadWindow = class(TForm)
  published
    MenuBar: TMenuBar;
    StatusBar: TStatusBar;
    Editor: TMemo;
    Actions: TActionList;
    StatusTimer: TTimer;
    ActNew: TAction;
    ActOpen: TAction;
    ActSave: TAction;
    ActSaveAs: TAction;
    ActExit: TAction;
    ActUndo: TEditAction;
    ActCut: TEditAction;
    ActCopy: TEditAction;
    ActPaste: TEditAction;
    ActDelete: TEditAction;
    ActSelectAll: TEditAction;
    ActFind: TAction;
    ActFindNext: TAction;
    ActFindPrevious: TAction;
    ActReplace: TAction;
    ActGoTo: TAction;
    ActTimeDate: TAction;
    ActWordWrap: TAction;
    ActFont: TAction;
    ActZoomIn: TAction;
    ActZoomOut: TAction;
    ActZoomReset: TAction;
    ActStatusBar: TAction;
    ActAbout: TAction;
    procedure WindowShow(Sender: TObject);
    procedure WindowCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure EditorChange(Sender: TObject);
    procedure NewExecute(Sender: TObject);
    procedure OpenExecute(Sender: TObject);
    procedure SaveExecute(Sender: TObject);
    procedure SaveAsExecute(Sender: TObject);
    procedure ExitExecute(Sender: TObject);
    procedure FindExecute(Sender: TObject);
    procedure FindNextExecute(Sender: TObject);
    procedure FindPreviousExecute(Sender: TObject);
    procedure ReplaceExecute(Sender: TObject);
    procedure GoToExecute(Sender: TObject);
    procedure TimeDateExecute(Sender: TObject);
    procedure WordWrapExecute(Sender: TObject);
    procedure FontExecute(Sender: TObject);
    procedure ZoomInExecute(Sender: TObject);
    procedure ZoomOutExecute(Sender: TObject);
    procedure ZoomResetExecute(Sender: TObject);
    procedure StatusBarExecute(Sender: TObject);
    procedure AboutExecute(Sender: TObject);
    procedure TextUpdate(Sender: TObject);
    procedure StatusTick(Sender: TObject);
  private
    FFileName: string;
    FEncoding: TEncoding;
    FHasByteOrderMark: Boolean;
    FEncodingName: string;
    FLineBreak: string;
    FLineBreakName: string;
    FEndsWithLineBreak: Boolean;
    FChanged: Boolean;
    FLoading: Boolean;
    FStarted: Boolean;
    FBaseFontSize: Integer;
    FZoomPercent: Integer;
    FFindDialog: TFindDialog;
    function DisplayName: string;
    function ConfirmDiscard: Boolean;
    function SaveTo(const AFileName: string): Boolean;
    function SaveAs: Boolean;
    function Save: Boolean;
    procedure LoadFrom(const AFileName: string);
    procedure StartNewDocument;
    procedure SetZoom(APercent: Integer);
    function FindDialogOfWindow: TFindDialog;
  end;

var
  NotepadWindow: TNotepadWindow;

implementation

uses
  System.IOUtils, System.Math, System.Types, System.UITypes, Vcl.Dialogs, Vcl.FontDialog, Vcl.InputDialog;

{$R *.form}

const
  AppTitle = '메모장';
  UntitledName = '제목 없음';
  TextFilter = '텍스트 문서 (*.txt)|*.txt|모든 파일 (*.*)|*.*';
  ZoomStep = 10;
  ZoomMin = 10;
  ZoomMax = 500;

function TNotepadWindow.DisplayName: string;
begin
  Result := if FFileName = '' then UntitledName else ExtractFileName(FFileName);
end;

function TNotepadWindow.FindDialogOfWindow: TFindDialog;
begin
  if FFindDialog = nil then
    FFindDialog := TFindDialog.Create(Self);
  Result := FFindDialog;
end;

{ ---- the document: a new one, loaded, saved ---- }

procedure TNotepadWindow.StartNewDocument;
begin
  FLoading := True;
  try
    Editor.Text := '';
  finally
    FLoading := False;
  end;
  FFileName := '';
  FEncoding := TEncoding.UTF8;
  FHasByteOrderMark := False;
  FEncodingName := 'UTF-8';
  FLineBreak := #13#10;
  FLineBreakName := 'Windows (CRLF)';
  FEndsWithLineBreak := False;
  FChanged := False;
end;

procedure TNotepadWindow.LoadFrom(const AFileName: string);
begin
  var Bytes := TFile.ReadAllBytes(AFileName);
  var Encoding: TEncoding := nil;
  { a byte order mark says its encoding; with none, UTF-8 }
  var PreambleSize := TEncoding.GetBufferEncoding(Bytes, Encoding, TEncoding.UTF8);
  var Content := Encoding.GetString(Bytes, PreambleSize, Length(Bytes) - PreambleSize);

  { the file's own line ending is kept for the save: the first one found }
  FLineBreak := #13#10;
  FLineBreakName := 'Windows (CRLF)';
  var Found := False;
  for var I := 1 to Length(Content) do
    if Content[I] = #10 then
    begin
      FLineBreak := #10;
      FLineBreakName := 'Unix (LF)';
      Found := True;
      Break;
    end
    else if Content[I] = #13 then
    begin
      if (I < Length(Content)) and (Content[I + 1] = #10) then
      begin
        FLineBreak := #13#10;
        FLineBreakName := 'Windows (CRLF)';
      end
      else
      begin
        FLineBreak := #13;
        FLineBreakName := 'Macintosh (CR)';
      end;
      Found := True;
      Break;
    end;
  if not Found then
  begin
    FLineBreak := #13#10;
    FLineBreakName := 'Windows (CRLF)';
  end;
  FEndsWithLineBreak := (Content <> '') and ((Content[Length(Content)] = #10) or (Content[Length(Content)] = #13));

  FEncoding := Encoding;
  FHasByteOrderMark := PreambleSize > 0;
  if Encoding = TEncoding.UTF8 then
    FEncodingName := if FHasByteOrderMark then 'UTF-8 BOM' else 'UTF-8'
  else if Encoding = TEncoding.Unicode then
    FEncodingName := 'UTF-16 LE'
  else if Encoding = TEncoding.BigEndianUnicode then
    FEncodingName := 'UTF-16 BE'
  else
    FEncodingName := 'ANSI';

  FLoading := True;
  try
    Editor.Text := Content;
  finally
    FLoading := False;
  end;
  Editor.CaretPos := Point(0, 0);
  FFileName := AFileName;
  FChanged := False;
end;

function TNotepadWindow.SaveTo(const AFileName: string): Boolean;
begin
  Result := False;
  var Content := '';
  for var I := 0 to Editor.Lines.Count - 1 do
  begin
    if I > 0 then
      Content := Content + FLineBreak;
    Content := Content + Editor.Lines[I];
  end;
  if FEndsWithLineBreak then
    Content := Content + FLineBreak;
  try
    var Body := FEncoding.GetBytes(Content);
    if FHasByteOrderMark then
      Body := FEncoding.GetPreamble + Body;
    TFile.WriteAllBytes(AFileName, Body);
  except
    on Problem: Exception do
    begin
      MessageDlg('파일을 저장하지 못했습니다.' + #13#10 + Problem.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  FFileName := AFileName;
  FChanged := False;
  Result := True;
end;

function TNotepadWindow.SaveAs: Boolean;
begin
  Result := False;
  var Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := TextFilter;
    Dialog.DefaultExt := 'txt';
    Dialog.FileName := if FFileName = '' then '*.txt' else FFileName;
    if Dialog.Execute then
      Result := SaveTo(Dialog.FileName);
  finally
    Dialog.Free;
  end;
end;

function TNotepadWindow.Save: Boolean;
begin
  Result := if FFileName = '' then SaveAs else SaveTo(FFileName);
end;

{ a document with changes: asked what to do with them (False: the caller stops) }
function TNotepadWindow.ConfirmDiscard: Boolean;
begin
  if not FChanged then
    Exit(True);
  case MessageDlg(DisplayName + '의 변경 내용을 저장하시겠습니까?', mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: Result := Save;
    mrNo: Result := True;
  else
    Result := False;
  end;
end;

{ ---- the window ---- }

procedure TNotepadWindow.WindowShow(Sender: TObject);
begin
  if FStarted then
    Exit;
  FStarted := True;
  Editor.Font.Name := 'Consolas';
  Editor.Font.Size := 11;
  FBaseFontSize := Editor.Font.Size;
  FZoomPercent := 100;
  StartNewDocument;
  { a file given on the command line is opened }
  if (ParamCount > 0) and FileExists(ParamStr(1)) then
    try
      LoadFrom(ExpandFileName(ParamStr(1)));
    except
      on Problem: Exception do
        MessageDlg('파일을 열지 못했습니다.' + #13#10 + Problem.Message, mtError, [mbOK], 0);
    end;
  Editor.SetFocus;
end;

procedure TNotepadWindow.WindowCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := ConfirmDiscard;
end;

procedure TNotepadWindow.EditorChange(Sender: TObject);
begin
  if not FLoading then
    FChanged := True;
end;

{ the title and the status bar follow the document }
procedure TNotepadWindow.StatusTick(Sender: TObject);
begin
  if not FStarted then
    Exit;
  Caption := (if FChanged then '*' else '') + DisplayName + ' - ' + AppTitle;
  var Place := Editor.CaretPos;
  StatusBar.Panels.Find('position').Text := Format('줄 %d, 열 %d', [Place.Y + 1, Place.X + 1]);
  StatusBar.Panels.Find('zoom').Text := IntToStr(FZoomPercent) + '%';
  StatusBar.Panels.Find('lineEnding').Text := FLineBreakName;
  StatusBar.Panels.Find('encoding').Text := FEncodingName;
end;

{ commands that need some text }
procedure TNotepadWindow.TextUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (Editor.Lines.Count > 1) or ((Editor.Lines.Count = 1) and (Editor.Lines[0] <> ''));
end;

{ ---- File ---- }

procedure TNotepadWindow.NewExecute(Sender: TObject);
begin
  if ConfirmDiscard then
    StartNewDocument;
end;

procedure TNotepadWindow.OpenExecute(Sender: TObject);
begin
  if not ConfirmDiscard then
    Exit;
  var Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := TextFilter;
    if Dialog.Execute then
      try
        LoadFrom(Dialog.FileName);
      except
        on Problem: Exception do
          MessageDlg('파일을 열지 못했습니다.' + #13#10 + Problem.Message, mtError, [mbOK], 0);
      end;
  finally
    Dialog.Free;
  end;
end;

procedure TNotepadWindow.SaveExecute(Sender: TObject);
begin
  Save;
end;

procedure TNotepadWindow.SaveAsExecute(Sender: TObject);
begin
  SaveAs;
end;

procedure TNotepadWindow.ExitExecute(Sender: TObject);
begin
  Close;
end;

{ ---- Edit: find, replace, go to ---- }

procedure TNotepadWindow.FindExecute(Sender: TObject);
begin
  FindDialogOfWindow.Open(Editor, False);
end;

procedure TNotepadWindow.ReplaceExecute(Sender: TObject);
begin
  FindDialogOfWindow.Open(Editor, True);
end;

{ F3 with no search yet asks for it }
procedure TNotepadWindow.FindNextExecute(Sender: TObject);
begin
  if FindDialogOfWindow.SearchText = '' then
    FindDialogOfWindow.Open(Editor, False)
  else
    FindDialogOfWindow.FindAgain(True);
end;

procedure TNotepadWindow.FindPreviousExecute(Sender: TObject);
begin
  if FindDialogOfWindow.SearchText = '' then
    FindDialogOfWindow.Open(Editor, False)
  else
    FindDialogOfWindow.FindAgain(False);
end;

procedure TNotepadWindow.GoToExecute(Sender: TObject);
begin
  var Answer := IntToStr(Editor.CaretPos.Y + 1);
  if not SCInputQuery('줄 이동', '줄 번호:', Answer) then
    Exit;
  var LineNumber := StrToIntDef(Trim(Answer), 0);
  if (LineNumber < 1) or (LineNumber > Editor.Lines.Count) then
  begin
    MessageDlg('줄 번호가 전체 줄 수를 넘습니다.', mtInformation, [mbOK], 0);
    Exit;
  end;
  Editor.CaretPos := Point(0, LineNumber - 1);
end;

procedure TNotepadWindow.TimeDateExecute(Sender: TObject);
begin
  Editor.SelText := FormatDateTime('hh:nn yyyy-mm-dd', Now);
end;

{ ---- Format and View ---- }

procedure TNotepadWindow.WordWrapExecute(Sender: TObject);
begin
  Editor.WordWrap := not Editor.WordWrap;
  ActWordWrap.Checked := Editor.WordWrap;
end;

procedure TNotepadWindow.FontExecute(Sender: TObject);
begin
  if TFontDialog.Execute(Editor.Font) then
    FBaseFontSize := Round(Editor.Font.Size * 100 / FZoomPercent);
end;

procedure TNotepadWindow.SetZoom(APercent: Integer);
begin
  FZoomPercent := Max(ZoomMin, Min(ZoomMax, APercent));
  Editor.Font.Size := Max(4, Round(FBaseFontSize * FZoomPercent / 100));
end;

procedure TNotepadWindow.ZoomInExecute(Sender: TObject);
begin
  SetZoom(FZoomPercent + ZoomStep);
end;

procedure TNotepadWindow.ZoomOutExecute(Sender: TObject);
begin
  SetZoom(FZoomPercent - ZoomStep);
end;

procedure TNotepadWindow.ZoomResetExecute(Sender: TObject);
begin
  SetZoom(100);
end;

procedure TNotepadWindow.StatusBarExecute(Sender: TObject);
begin
  StatusBar.Visible := not StatusBar.Visible;
  ActStatusBar.Checked := StatusBar.Visible;
end;

procedure TNotepadWindow.AboutExecute(Sender: TObject);
begin
  MessageDlg(AppTitle + ' - lumi platform sample', mtInformation, [mbOK], 0);
end;

end.
