unit FindForm;

{ Find and Replace, the one dialog of the two. It works on the editor it was opened for;
  the layout is in FindForm.form. It is a Vcl.Forms form: the default button takes Enter and the cancel
  button Esc there. }

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.Labels, Vcl.Edit, Vcl.Buttons, Vcl.CheckControls, Vcl.Memo;

type
  TFindDialog = class(TForm)
  published
    FindLabel: TLabel;
    FindEdit: TEdit;
    ReplaceLabel: TLabel;
    ReplaceEdit: TEdit;
    MatchCaseCheck: TCheckBox;
    WrapCheck: TCheckBox;
    UpCheck: TCheckBox;
    FindNextButton: TButton;
    ReplaceButton: TButton;
    ReplaceAllButton: TButton;
    CloseButton: TButton;
    Notice: TLabel;
    procedure FindNextClick(Sender: TObject);
    procedure ReplaceClick(Sender: TObject);
    procedure ReplaceAllClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
  private
    FEditor: TMemo;
    function GetSearchText: string;
    function TextOfEditor: string;
    function Normalized(const AText: string): string;
    function SelectionIsMatch: Boolean;
    function Locate(AForward: Boolean): Boolean;
    procedure Arrange(AReplace: Boolean);
  public
    { shows the dialog for AEditor: as Find, or as Replace too }
    procedure Open(AEditor: TMemo; AReplace: Boolean);
    { the next (or previous) match of the text last searched for }
    procedure FindAgain(AForward: Boolean);
    property SearchText: string read GetSearchText;
  end;

implementation

{$R *.form}

const
  RowGap = 36;

{ the editor's text as the editor counts it: a line break is one character }
function TFindDialog.TextOfEditor: string;
begin
  Result := '';
  for var I := 0 to FEditor.Lines.Count - 1 do
  begin
    if I > 0 then
      Result := Result + #13#10;
    Result := Result + FEditor.Lines[I];
  end;
end;

function TFindDialog.Normalized(const AText: string): string;
begin
  Result := if MatchCaseCheck.Checked then AText else LowerCase(AText);
end;

function TFindDialog.GetSearchText: string;
begin
  Result := FindEdit.Text;
end;

{ Find has no replace row: the rest moves up }
procedure TFindDialog.Arrange(AReplace: Boolean);
begin
  ReplaceLabel.Visible := AReplace;
  ReplaceEdit.Visible := AReplace;
  ReplaceButton.Visible := AReplace;
  ReplaceAllButton.Visible := AReplace;
  var Shift := if AReplace then 0 else RowGap;
  MatchCaseCheck.Top := 94 - Shift;
  WrapCheck.Top := 120 - Shift;
  UpCheck.Top := 146 - Shift;
  FindNextButton.Top := 188 - Shift;
  ReplaceButton.Top := 188 - Shift;
  ReplaceAllButton.Top := 188 - Shift;
  CloseButton.Top := 188 - Shift;
  Notice.Top := 232 - Shift;
  Caption := if AReplace then '바꾸기' else '찾기';
  Height := (if AReplace then 300 else 300 - RowGap);
end;

procedure TFindDialog.Open(AEditor: TMemo; AReplace: Boolean);
begin
  FEditor := AEditor;
  Arrange(AReplace);
  { a selected word is what to look for }
  if (FEditor.SelLength > 0) and (Pos(#10, FEditor.SelText) = 0) then
    FindEdit.Text := FEditor.SelText;
  Notice.Caption := '';
  Show;
  FindEdit.SetFocus;
  { what was searched for last is selected: typing replaces it }
  FindEdit.SelectAll;
end;

{ the next match from the caret (or the one before it); at the end it goes on from the other end if it may }
function TFindDialog.Locate(AForward: Boolean): Boolean;
begin
  Result := False;
  var Needle := Normalized(FindEdit.Text);
  if (Needle = '') or (FEditor = nil) then
    Exit;
  var Haystack := Normalized(TextOfEditor);
  var Found := -1;
  if AForward then
  begin
    Found := Haystack.IndexOf(Needle, FEditor.SelStart + FEditor.SelLength);
    if (Found < 0) and WrapCheck.Checked then
      Found := Haystack.IndexOf(Needle, 0);
  end
  else
  begin
    { the last match that ends before the selection }
    var From := Haystack.IndexOf(Needle, 0);
    while (From >= 0) and (From + Length(Needle) <= FEditor.SelStart) do
    begin
      Found := From;
      From := Haystack.IndexOf(Needle, From + 1);
    end;
    if (Found < 0) and WrapCheck.Checked then
    begin
      From := Haystack.IndexOf(Needle, 0);
      while From >= 0 do
      begin
        Found := From;
        From := Haystack.IndexOf(Needle, From + 1);
      end;
    end;
  end;
  if Found < 0 then
  begin
    Notice.Caption := '"' + FindEdit.Text + '"을(를) 찾을 수 없습니다.';
    Exit;
  end;
  Notice.Caption := '';
  FEditor.SelStart := Found;
  FEditor.SelLength := Length(Needle);
  Result := True;
end;

procedure TFindDialog.FindAgain(AForward: Boolean);
begin
  Locate(AForward);
end;

procedure TFindDialog.FindNextClick(Sender: TObject);
begin
  Locate(not UpCheck.Checked);
end;

function TFindDialog.SelectionIsMatch: Boolean;
begin
  Result := (FEditor.SelLength > 0) and (Normalized(FEditor.SelText) = Normalized(FindEdit.Text));
end;

{ the match in the selection is replaced, then the next one is found }
procedure TFindDialog.ReplaceClick(Sender: TObject);
begin
  if SelectionIsMatch then
    FEditor.SelText := ReplaceEdit.Text;
  Locate(not UpCheck.Checked);
end;

procedure TFindDialog.ReplaceAllClick(Sender: TObject);
begin
  var Needle := Normalized(FindEdit.Text);
  if (Needle = '') or (FEditor = nil) then
    Exit;
  var Source := TextOfEditor;
  var Haystack := Normalized(Source);
  var Result_ := '';
  var Count := 0;
  var Start := 0;
  var Found := Haystack.IndexOf(Needle, 0);
  while Found >= 0 do
  begin
    Result_ := Result_ + Copy(Source, Start + 1, Found - Start) + ReplaceEdit.Text;
    Inc(Count);
    Start := Found + Length(Needle);
    Found := Haystack.IndexOf(Needle, Start);
  end;
  if Count = 0 then
  begin
    Notice.Caption := '"' + FindEdit.Text + '"을(를) 찾을 수 없습니다.';
    Exit;
  end;
  Result_ := Result_ + Copy(Source, Start + 1, MaxInt);
  FEditor.Text := Result_;
  Notice.Caption := IntToStr(Count) + '개를 바꿨습니다.';
end;

procedure TFindDialog.CloseClick(Sender: TObject);
begin
  Hide;
end;

end.
