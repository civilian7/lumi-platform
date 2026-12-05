unit Vcl.TextEditor.CodeFolding.Ranges;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, Vcl.TextEditor.CodeFolding.Regions;

type
  TTextEditorCodeFoldingRange = class;
  TTextEditorAllCodeFoldingRanges = class;

  TTextEditorCodeFoldingRanges = class(TPersistent)
  strict private
    FList: TList;
    function GetCount: Integer;
    function GetItem(const AIndex: Integer): TTextEditorCodeFoldingRange;
  public
    constructor Create;
    destructor Destroy; override;
    function Add(const AAllCodeFoldingRanges: TTextEditorAllCodeFoldingRanges; const AFromLine, AIndentLevel, AFoldRangeLevel: Integer;
      const ARegionItem: TTextEditorCodeFoldingRegionItem; const AToLine: Integer = 0): TTextEditorCodeFoldingRange;
    procedure Clear;
    property Count: Integer read GetCount;
    property Items[const AIndex: Integer]: TTextEditorCodeFoldingRange read GetItem; default;
  end;

  TTextEditorAllCodeFoldingRanges = class(TTextEditorCodeFoldingRanges)
  strict private
    FList: TList;
    function GetAllCount: Integer;
    function GetItem(const AIndex: Integer): TTextEditorCodeFoldingRange;
    procedure SetItem(const AIndex: Integer; const Value: TTextEditorCodeFoldingRange);
  public
    constructor Create;
    destructor Destroy; override;
    procedure ClearAll(const AKeepCustom: Boolean = False);
    procedure Delete(const AFoldRange: TTextEditorCodeFoldingRange); overload;
    procedure Delete(const AIndex: Integer); overload;
    procedure SetParentCollapsedOfSubCodeFoldingRanges(const AFoldRange: TTextEditorCodeFoldingRange);
    procedure UpdateFoldRanges;
    property AllCount: Integer read GetAllCount;
    property Items[const AIndex: Integer]: TTextEditorCodeFoldingRange read GetItem write SetItem; default;
    property List: TList read FList;
  end;

  TTextEditorCodeFoldingRange = class
  strict private
    FAllCodeFoldingRanges: TTextEditorAllCodeFoldingRanges;
    FCollapseMarkRect: TRect;
    FCollapsed: Boolean;
    FCollapsedBy: Integer;
    FFoldRangeLevel: Integer;
    FFromLine: Integer;
    FGuideLineOffset: Integer;
    FIndentLevel: Integer;
    FCustomCollapsedText: string;
    FIsCustom: Boolean;
    FIsExtraTokenFound: Boolean;
    FParentCollapsed: Boolean;
    FRegionItem: TTextEditorCodeFoldingRegionItem;
    FSubCodeFoldingRanges: TTextEditorCodeFoldingRanges;
    FToLine: Integer;
    FUndoListed: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function Collapsable: Boolean;
    procedure MoveBy(const ALineCount: Integer);
    procedure MoveChildren(const ABy: Integer);
    procedure SetParentCollapsedOfSubCodeFoldingRanges(const AParentCollapsed: Boolean; const ACollapsedBy: Integer);
    procedure Widen(const ALineCount: Integer);
    property AllCodeFoldingRanges: TTextEditorAllCodeFoldingRanges read FAllCodeFoldingRanges write FAllCodeFoldingRanges;
    property CollapseMarkRect: TRect read FCollapseMarkRect write FCollapseMarkRect;
    property Collapsed: Boolean read FCollapsed write FCollapsed default False;
    property CollapsedBy: Integer read FCollapsedBy write FCollapsedBy;
    property FoldRangeLevel: Integer read FFoldRangeLevel write FFoldRangeLevel;
    property FromLine: Integer read FFromLine write FFromLine;
    property GuideLineOffset: Integer read FGuideLineOffset write FGuideLineOffset;
    property IndentLevel: Integer read FIndentLevel write FIndentLevel;
    // 언어 계층(AddD2DFoldRange)이 추가한 사용자 정의 fold — 베이스 rescan/ClearAll(AKeepCustom) 이 보존한다
    /// <summary>접힘 상태 표시 텍스트(IsCustom 전용). 비어 있으면 시작 줄 원문을 표시.
    ///  예: --@region '이름' fold 는 이름만 표시.</summary>
    property CustomCollapsedText: string read FCustomCollapsedText write FCustomCollapsedText;
    /// <summary>거터 세로 트리선 표시 여부. 이름 있는 사용자 region(--@region)은 글리프만 표시 —
    ///  한 컬럼에서 SQL 문장 폴딩 트리선과 겹치는 문제 방지.</summary>
    function TreeLineVisible: Boolean;
    property IsCustom: Boolean read FIsCustom write FIsCustom default False;
    property IsExtraTokenFound: Boolean read FIsExtraTokenFound write FIsExtraTokenFound default False;
    property ParentCollapsed: Boolean read FParentCollapsed write FParentCollapsed;
    property RegionItem: TTextEditorCodeFoldingRegionItem read FRegionItem write FRegionItem;
    property SubCodeFoldingRanges: TTextEditorCodeFoldingRanges read FSubCodeFoldingRanges;
    property ToLine: Integer read FToLine write FToLine;
    property UndoListed: Boolean read FUndoListed write FUndoListed default False;
  end;

implementation

uses
  Vcl.TextEditor.Utils;

{ TTextEditorAllCodeFoldingRanges }

constructor TTextEditorAllCodeFoldingRanges.Create;
begin
  inherited;

  FList := TList.Create;
end;

destructor TTextEditorAllCodeFoldingRanges.Destroy;
begin
  FreeList(FList);

  inherited;
end;

procedure TTextEditorAllCodeFoldingRanges.ClearAll(const AKeepCustom: Boolean = False);
var
  LFoldRange: TTextEditorCodeFoldingRange;
begin
  Clear;

  if not AKeepCustom then
  begin
    ClearList(FList);
    Exit;
  end;

  // 사용자 정의(IsCustom) fold 는 보존 — 언어 계층(DoLanguageRescan)이 수명을 관리한다.
  // 편집 키 입력마다 베이스가 fold 를 전부 지우면 가이드/트리선이 깜빡이므로 선택 삭제한다.
  for var LIndex := FList.Count - 1 downto 0 do
  begin
    LFoldRange := TTextEditorCodeFoldingRange(FList[LIndex]);

    if Assigned(LFoldRange) and LFoldRange.IsCustom then
    begin
      Continue;
    end;

    LFoldRange.Free;
    FList.Delete(LIndex);
  end;
end;

procedure TTextEditorAllCodeFoldingRanges.Delete(const AFoldRange: TTextEditorCodeFoldingRange);
begin
  for var LIndex := FList.Count - 1 downto 0 do
  if FList[LIndex] = AFoldRange then
  begin
    TTextEditorCodeFoldingRange(FList[LIndex]).Free;
    FList[LIndex] := nil;
    FList.Delete(LIndex);

    Break;
  end;
end;

procedure TTextEditorAllCodeFoldingRanges.Delete(const AIndex: Integer);
begin
  FList.Delete(AIndex);
end;

function TTextEditorAllCodeFoldingRanges.GetAllCount: Integer;
begin
  Result := FList.Count;
end;

function TTextEditorAllCodeFoldingRanges.GetItem(const AIndex: Integer): TTextEditorCodeFoldingRange;
begin
  if Cardinal(AIndex) < Cardinal(FList.Count) then
  begin
    Result := FList.List[AIndex];
  end
  else
  begin
    Result := nil;
  end;
end;

procedure TTextEditorAllCodeFoldingRanges.SetItem(const AIndex: Integer; const Value: TTextEditorCodeFoldingRange);
begin
  FList[AIndex] := Value;
end;

procedure TTextEditorAllCodeFoldingRanges.SetParentCollapsedOfSubCodeFoldingRanges(const AFoldRange: TTextEditorCodeFoldingRange);
var
  LFoldRange: TTextEditorCodeFoldingRange;
begin
  for var LIndex := 0 to AllCount - 1 do
  begin
    LFoldRange := GetItem(LIndex);

    if LFoldRange = AFoldRange then
      Continue;

    if LFoldRange.FromLine > AFoldRange.ToLine then
      Break;

    if (LFoldRange.FromLine > AFoldRange.FromLine) and (LFoldRange.FromLine <> AFoldRange.ToLine) then
      LFoldRange.ParentCollapsed := True;
  end;
end;

procedure TTextEditorAllCodeFoldingRanges.UpdateFoldRanges;
var
  LFoldRange: TTextEditorCodeFoldingRange;
begin
  for var LIndex := 0 to AllCount - 1 do
  begin
    LFoldRange := GetItem(LIndex);

    if Assigned(LFoldRange) then
      LFoldRange.ParentCollapsed := False;
  end;

  for var LIndex := 0 to AllCount - 1 do
  begin
    LFoldRange := GetItem(LIndex);

    if Assigned(LFoldRange) and not LFoldRange.ParentCollapsed then
      SetParentCollapsedOfSubCodeFoldingRanges(LFoldRange);
  end;
end;

{ TTextEditorCodeFoldingRanges }

constructor TTextEditorCodeFoldingRanges.Create;
begin
  inherited;

  FList := TList.Create;
end;

destructor TTextEditorCodeFoldingRanges.Destroy;
begin
  FList.Free;

  inherited;
end;

function TTextEditorCodeFoldingRanges.Add(const AAllCodeFoldingRanges: TTextEditorAllCodeFoldingRanges;
  const AFromLine, AIndentLevel, AFoldRangeLevel: Integer;
  const ARegionItem: TTextEditorCodeFoldingRegionItem; const AToLine: Integer): TTextEditorCodeFoldingRange;
begin
  Result := TTextEditorCodeFoldingRange.Create;

  with Result do
  begin
    FromLine := AFromLine;
    ToLine := AToLine;
    IndentLevel := AIndentLevel;
    FoldRangeLevel := AFoldRangeLevel;
    AllCodeFoldingRanges := AAllCodeFoldingRanges;
    RegionItem := ARegionItem;
  end;

  FList.Add(Result);
  AAllCodeFoldingRanges.List.Add(Result);
end;

procedure TTextEditorCodeFoldingRanges.Clear;
begin
  FList.Clear;
end;

function TTextEditorCodeFoldingRanges.GetCount: Integer;
begin
  Result := FList.Count;
end;

function TTextEditorCodeFoldingRanges.GetItem(const AIndex: Integer): TTextEditorCodeFoldingRange;
begin
  Result := FList[AIndex];
end;

{ TTextEditorCodeFoldingRange }

function TTextEditorCodeFoldingRange.Collapsable: Boolean;
begin
  Result := FFromLine < FToLine;
end;

constructor TTextEditorCodeFoldingRange.Create;
begin
  inherited;

  FCollapsed := False;
  FCollapsedBy := -1;
  FGuideLineOffset := 0;
  FIsCustom := False;
  FIsExtraTokenFound := False;
  FSubCodeFoldingRanges := TTextEditorCodeFoldingRanges.Create;
  FUndoListed := False;
end;

destructor TTextEditorCodeFoldingRange.Destroy;
begin;
  FSubCodeFoldingRanges.Free;

  inherited;
end;

procedure TTextEditorCodeFoldingRange.MoveBy(const ALineCount: Integer);
begin
  Inc(FFromLine, ALineCount);
  Inc(FToLine, ALineCount);
end;

procedure TTextEditorCodeFoldingRange.MoveChildren(const ABy: Integer);
var
  LCodeFoldingRange: TTextEditorCodeFoldingRange;
begin
  for var LIndex := 0 to FSubCodeFoldingRanges.Count - 1 do
  begin
    LCodeFoldingRange := FSubCodeFoldingRanges[LIndex];

    if Assigned(LCodeFoldingRange) then
    begin
      LCodeFoldingRange.MoveChildren(ABy);

      with FAllCodeFoldingRanges.List do
      if LCodeFoldingRange.FParentCollapsed then
        Move(IndexOf(LCodeFoldingRange), IndexOf(LCodeFoldingRange) + ABy);
    end;
  end;
end;

procedure TTextEditorCodeFoldingRange.SetParentCollapsedOfSubCodeFoldingRanges(const AParentCollapsed: Boolean; const ACollapsedBy: Integer);
var
  LCodeFoldingRange: TTextEditorCodeFoldingRange;
begin
  if Assigned(FSubCodeFoldingRanges) then
  for var LIndex := 0 to FSubCodeFoldingRanges.Count - 1 do
  begin
    LCodeFoldingRange := FSubCodeFoldingRanges[LIndex];
    LCodeFoldingRange.SetParentCollapsedOfSubCodeFoldingRanges(AParentCollapsed, ACollapsedBy);

    if (LCodeFoldingRange.FCollapsedBy = -1) or (LCodeFoldingRange.FCollapsedBy = ACollapsedBy) then
    begin
      LCodeFoldingRange.FParentCollapsed := AParentCollapsed;

      with LCodeFoldingRange do
      if not AParentCollapsed then
        FCollapsedBy := -1
      else
        FCollapsedBy := ACollapsedBy;
    end;
  end;
end;

procedure TTextEditorCodeFoldingRange.Widen(const ALineCount: Integer);
begin
  Inc(FToLine, ALineCount);
end;

function TTextEditorCodeFoldingRange.TreeLineVisible: Boolean;
begin
  Result := not (FIsCustom and (FCustomCollapsedText <> ''));
end;

end.
