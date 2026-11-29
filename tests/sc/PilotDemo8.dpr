program PilotDemo8;

{ Port pilot P8: the everyday widgets of an IDE screen on one form - a tree
  (project), a list, a combo box, check and radio buttons in a group, tabs, a
  grid, a progress bar, a memo, a spin edit and a status bar - each filled
  with data and checked for what it holds.

  PilotDemo8            shows the form
  PilotDemo8 <file.bmp> fills, prints each check, paints the form into the
                        file and quits (exit code 1 if a check fails) }

uses
  SysUtils, Classes, Winapi.Windows, Vcl.Forms, Vcl.Controls,
  SCBase, SCTreeView, SCListBox, SCComboBox, SCCheckControls, SCPageControl, SCGrid,
  SCRangeControls, SCMemo, SCSpinEdit, SCStatusBar;

type
  TPilot = class(TForm)
  public
    Tree: TSCTreeView;
    List: TSCListBox;
    Combo: TSCComboBox;
    Group: TSCGroupBox;
    Check: TSCCheckBox;
    Radio: TSCRadioButton;
    Pages: TSCPageControl;
    Grid: TSCGrid;
    Progress: TSCProgressBar;
    Memo: TSCMemo;
    Spin: TSCSpinEdit;
    Status: TSCStatusBar;
    procedure Build;
  end;

procedure TPilot.Build;
begin
  Caption := 'SC port pilot 8';
  SetBounds(40, 40, 960, 600);

  Status := TSCStatusBar.Create(Self);
  Status.Parent := Self;
  Status.Align := alBottom;
  Status.Panels.Add('state').Text := '준비';
  Status.Panels.Add('position').Text := '1:1';

  Tree := TSCTreeView.Create(Self);
  Tree.Parent := Self;
  Tree.Align := alLeft;
  Tree.Width := 220;
  var Project := TSCTreeNode(Tree.RootNodes.Add);
  Project.Text := '주문 관리';
  Project.AddChild('Main.pas');
  Project.AddChild('Main.form');
  Project.AddChild('Orders.pas');
  Project.Expanded := True;

  Pages := TSCPageControl.Create(Self);
  Pages.Parent := Self;
  Pages.SetBounds(240, 10, 700, 300);
  var DataPage := Pages.AddTab('데이터');
  Pages.AddTab('설정');
  Pages.ActivePage := DataPage;

  Grid := TSCGrid.Create(Self);
  Grid.Parent := DataPage;
  Grid.Align := alClient;
  Grid.Columns.AddColumn('번호', 60);
  Grid.Columns.AddColumn('고객', 180);
  Grid.Columns.AddColumn('금액', 120);
  Grid.RowCount := 4;
  Grid.Cells[0, 1] := '1';
  Grid.Cells[1, 1] := '홍길동';
  Grid.Cells[2, 1] := '12,000';
  Grid.Cells[0, 2] := '2';
  Grid.Cells[1, 2] := '김철수';
  Grid.Cells[2, 2] := '8,500';

  List := TSCListBox.Create(Self);
  List.Parent := Self;
  List.SetBounds(240, 320, 220, 150);
  List.Items.Add('Error: 식별자 없음');
  List.Items.Add('Warning: 쓰이지 않는 변수');
  List.Items.Add('Hint: 인라인 가능');

  Group := TSCGroupBox.Create(Self);
  Group.Parent := Self;
  Group.SetBounds(480, 320, 220, 150);
  Group.Caption := '빌드';

  Check := TSCCheckBox.Create(Self);
  Check.Parent := Group;
  Check.SetBounds(12, 30, 180, 24);
  Check.Caption := '디버그 정보';
  Check.Checked := True;

  Radio := TSCRadioButton.Create(Self);
  Radio.Parent := Group;
  Radio.SetBounds(12, 60, 180, 24);
  Radio.Caption := 'Win64';
  Radio.Checked := True;

  Combo := TSCComboBox.Create(Self);
  Combo.Parent := Group;
  Combo.SetBounds(12, 96, 180, 28);
  Combo.Items.Add('Debug');
  Combo.Items.Add('Release');
  Combo.ItemIndex := 1;

  Progress := TSCProgressBar.Create(Self);
  Progress.Parent := Self;
  Progress.SetBounds(720, 330, 220, 20);
  Progress.Max := 100;
  Progress.Position := 65;

  Spin := TSCSpinEdit.Create(Self);
  Spin.Parent := Self;
  Spin.SetBounds(720, 370, 120, 28);

  Memo := TSCMemo.Create(Self);
  Memo.Parent := Self;
  Memo.SetBounds(720, 410, 220, 60);
  Memo.Text := '빌드 성공' + sLineBreak + '오류 0, 경고 1';
end;

{$I PilotTrace.inc}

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
  InstallPilotTrace;
  Application.Initialize;
  Pilot := TPilot.CreateNew(Application);
  Pilot.Build;
  if ParamCount >= 1 then
  begin
    Pilot.Show;
    Application.ProcessMessages;
    Check('tree', Pilot.Tree.RootNodes.Count = 1, Format('roots=%d size=%dx%d visible=%s showing=%s window=%s',
      [Pilot.Tree.RootNodes.Count, Pilot.Tree.Width, Pilot.Tree.Height, BoolToStr(Pilot.Tree.Visible, True),
       BoolToStr(Pilot.Tree.Showing, True), BoolToStr(Pilot.Tree.HandleAllocated, True)]));
    Check('list', Pilot.List.Items.Count = 3, 'items=' + IntToStr(Pilot.List.Items.Count));
    Check('combo', Pilot.Combo.ItemIndex = 1, 'index=' + IntToStr(Pilot.Combo.ItemIndex));
    Check('check', Pilot.Check.Checked and Pilot.Radio.Checked, 'checkbox and radio checked');
    Check('grid', Pilot.Grid.Cells[1, 1] = '홍길동', 'cell="' + Pilot.Grid.Cells[1, 1] + '"');
    Check('progress', Pilot.Progress.Position = 65, 'position=' + IntToStr(Pilot.Progress.Position));
    Check('memo', Pos('경고 1', Pilot.Memo.Text) > 0, 'text="' + Pilot.Memo.Text + '"');
    Pilot.SaveScreenshot(ParamStr(1));
    if Failures > 0 then
      Halt(1);
    Exit;
  end;
  Pilot.Show;
  Application.Run;
end.
