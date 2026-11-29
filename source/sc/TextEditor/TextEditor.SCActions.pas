unit TextEditor.SCActions;

{ 코드 편집기 표준 액션 — 잘라내기·복사·붙여넣기·실행 취소·다시 실행·모두 고르기. 도구 모음 단추·메뉴에 걸면 포커스를 가진
  코드 편집기(또는 Control 로 고정한 편집기)에 적용된다. 디자인 패키지의 「도구 모음 만들기」가 이것으로 단추를 잇는다. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Controls,
  SCActions,
  TextEditor.SCCodeEditor;
{$ENDREGION}

type
  /// <summary>코드 편집기 액션의 베이스 — 대상은 <see cref="TSCCodeEditor"/>.</summary>
  TSCCodeEditorAction = class(TSCControlAction)
  protected
    function TargetClass: TControlClass; override;
    /// <summary>대상 편집기. 없으면 nil.</summary>
    function Editor(ATarget: TObject): TSCCodeEditor;
  end;

  /// <summary>잘라내기.</summary>
  TSCCodeEditorCutAction = class(TSCCodeEditorAction)
  public
    constructor Create(AOwner: TComponent); override;
    procedure ExecuteTarget(Target: TObject); override;
  end;

  /// <summary>복사.</summary>
  TSCCodeEditorCopyAction = class(TSCCodeEditorAction)
  public
    constructor Create(AOwner: TComponent); override;
    procedure ExecuteTarget(Target: TObject); override;
  end;

  /// <summary>붙여넣기.</summary>
  TSCCodeEditorPasteAction = class(TSCCodeEditorAction)
  public
    constructor Create(AOwner: TComponent); override;
    procedure ExecuteTarget(Target: TObject); override;
  end;

  /// <summary>실행 취소 — 되돌릴 것이 없으면 흐려진다.</summary>
  TSCCodeEditorUndoAction = class(TSCCodeEditorAction)
  public
    constructor Create(AOwner: TComponent); override;
    procedure ExecuteTarget(Target: TObject); override;
    procedure UpdateTarget(Target: TObject); override;
  end;

  /// <summary>다시 실행 — 다시 할 것이 없으면 흐려진다.</summary>
  TSCCodeEditorRedoAction = class(TSCCodeEditorAction)
  public
    constructor Create(AOwner: TComponent); override;
    procedure ExecuteTarget(Target: TObject); override;
    procedure UpdateTarget(Target: TObject); override;
  end;

  /// <summary>모두 고르기.</summary>
  TSCCodeEditorSelectAllAction = class(TSCCodeEditorAction)
  public
    constructor Create(AOwner: TComponent); override;
    procedure ExecuteTarget(Target: TObject); override;
  end;

implementation

{$REGION 'uses'}
uses
  Vcl.Menus,
  SCLang;
{$ENDREGION}

resourcestring
  SEdAct_Cut = '잘라내기';
  SEdAct_Copy = '복사';
  SEdAct_Paste = '붙여넣기';
  SEdAct_Undo = '실행 취소';
  SEdAct_Redo = '다시 실행';
  SEdAct_SelectAll = '모두 고르기';

{$REGION 'TSCCodeEditorAction'}
function TSCCodeEditorAction.TargetClass: TControlClass;
begin
  Result := TSCCodeEditor;
end;

function TSCCodeEditorAction.Editor(ATarget: TObject): TSCCodeEditor;
begin
  Result := TSCCodeEditor(ResolveTarget(ATarget));
end;
{$ENDREGION}

{$REGION '액션'}
constructor TSCCodeEditorCutAction.Create(AOwner: TComponent);
begin
  inherited;
  Caption := SRes(@SEdAct_Cut);
  ShortCut := TextToShortCut('Ctrl+X');
end;

procedure TSCCodeEditorCutAction.ExecuteTarget(Target: TObject);
begin
  var E := Editor(Target);
  if Assigned(E) then
  begin
    E.CutToClipboard;
  end;
end;

constructor TSCCodeEditorCopyAction.Create(AOwner: TComponent);
begin
  inherited;
  Caption := SRes(@SEdAct_Copy);
  ShortCut := TextToShortCut('Ctrl+C');
end;

procedure TSCCodeEditorCopyAction.ExecuteTarget(Target: TObject);
begin
  var E := Editor(Target);
  if Assigned(E) then
  begin
    E.CopyToClipboard;
  end;
end;

constructor TSCCodeEditorPasteAction.Create(AOwner: TComponent);
begin
  inherited;
  Caption := SRes(@SEdAct_Paste);
  ShortCut := TextToShortCut('Ctrl+V');
end;

procedure TSCCodeEditorPasteAction.ExecuteTarget(Target: TObject);
begin
  var E := Editor(Target);
  if Assigned(E) then
  begin
    E.PasteFromClipboard;
  end;
end;

constructor TSCCodeEditorUndoAction.Create(AOwner: TComponent);
begin
  inherited;
  Caption := SRes(@SEdAct_Undo);
  ShortCut := TextToShortCut('Ctrl+Z');
end;

procedure TSCCodeEditorUndoAction.ExecuteTarget(Target: TObject);
begin
  var E := Editor(Target);
  if Assigned(E) then
  begin
    E.UndoEdit;
  end;
end;

procedure TSCCodeEditorUndoAction.UpdateTarget(Target: TObject);
begin
  var E := Editor(Target);
  Enabled := Assigned(E) and E.CanUndo;
end;

constructor TSCCodeEditorRedoAction.Create(AOwner: TComponent);
begin
  inherited;
  Caption := SRes(@SEdAct_Redo);
  ShortCut := TextToShortCut('Ctrl+Y');
end;

procedure TSCCodeEditorRedoAction.ExecuteTarget(Target: TObject);
begin
  var E := Editor(Target);
  if Assigned(E) then
  begin
    E.RedoEdit;
  end;
end;

procedure TSCCodeEditorRedoAction.UpdateTarget(Target: TObject);
begin
  var E := Editor(Target);
  Enabled := Assigned(E) and E.CanRedo;
end;

constructor TSCCodeEditorSelectAllAction.Create(AOwner: TComponent);
begin
  inherited;
  Caption := SRes(@SEdAct_SelectAll);
  ShortCut := TextToShortCut('Ctrl+A');
end;

procedure TSCCodeEditorSelectAllAction.ExecuteTarget(Target: TObject);
begin
  var E := Editor(Target);
  if Assigned(E) then
  begin
    E.SelectAll;
  end;
end;
{$ENDREGION}

end.
