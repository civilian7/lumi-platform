/// <summary>
///   메모리 테이블(FireDAC 의 TFDMemTable 자리) — 필드 정의(FieldDefs)와 행(Rows)을 폼 파일에 글자로 담는다.
///   설계 때 넣은 데이터가 그대로 저장되고, 열면(Active) 그 행으로 채워진다.
/// </summary>
/// <remarks>
///   행은 한 줄에 한 레코드, 필드 정의 순서의 CSV 다(<c>"김, 철수",30</c>). 빈 칸은 Null. 바탕은 FPC memds 의
///   TMemDataset — 이진 스트림 대신 글자로 두는 까닭은 폼 파일이 글자라서(차이 보기·AI 가 읽고 고치기).
///   지금 데이터를 Rows 로 되쓰려면 <see cref="TMemTable.StoreRows"/>.
/// </remarks>
unit SCMemTable;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Data.DB,
  Data.MemDS;
{$ENDREGION}

type
  /// <summary>필드 정의와 행을 폼 파일에 글자로 담는 메모리 테이블.</summary>
  TMemTable = class(TMemDataset)
  private
    FRows: TStrings;
    FFilling: Boolean;
    procedure SetRows(AValue: TStrings);
    procedure RowsChanged(ASender: TObject);
    procedure FillFromRows;
  protected
    procedure DoAfterOpen; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>지금 데이터를 Rows 로 되쓴다(필드 정의 순서의 CSV 줄).</summary>
    procedure StoreRows;
  published
    /// <summary>행 — 한 줄에 한 레코드, 필드 정의 순서의 CSV. 열려 있을 때 바꾸면 데이터를 다시 채운다.</summary>
    property Rows: TStrings read FRows write SetRows;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  SCCsv;
{$ENDREGION}

constructor TMemTable.Create(AOwner: TComponent);
begin
  inherited;
  var List := TStringList.Create;
  List.OnChange := RowsChanged;
  FRows := List;
end;

destructor TMemTable.Destroy;
begin
  inherited;
  FRows.Free;
end;

procedure TMemTable.SetRows(AValue: TStrings);
begin
  FRows.Assign(AValue);
end;

procedure TMemTable.RowsChanged(ASender: TObject);
begin
  { 열린 채 고쳤으면(인스펙터의 문자열 편집기) 데이터를 다시 채운다. 읽는 중(csLoading)에는 열 때 채운다. }
  if FFilling or (csLoading in ComponentState) or not Active then
  begin
    Exit;
  end;
  Clear(False);
  FillFromRows;
  First;
end;

procedure TMemTable.DoAfterOpen;
begin
  { 처음 열 때 비어 있으면 Rows 로 채운다(폼 파일에서 읽은 행). 이미 데이터가 있으면(코드로 넣은 것) 그대로. }
  if (RecordCount = 0) and (FRows.Count > 0) then
  begin
    FillFromRows;
    First;
  end;
  inherited;
end;

procedure TMemTable.FillFromRows;
begin
  if FRows.Count = 0 then
  begin
    Exit;
  end;

  var Records := TSCCsv.ReadAll(FRows.Text, TSCCsvOptions.Default);
  FFilling := True;
  DisableControls;
  try
    for var Values in Records do
    begin
      { 빈 줄(필드 하나에 빈 값)은 건너뛴다 }
      if (Length(Values) = 0) or ((Length(Values) = 1) and (Values[0] = '')) then
      begin
        Continue;
      end;
      Append;
      for var Index := 0 to Min(Length(Values), FieldCount) - 1 do
      begin
        if Values[Index] = '' then
        begin
          Fields[Index].Clear;
        end
        else
        begin
          Fields[Index].AsString := Values[Index];
        end;
      end;
      Post;
    end;
  finally
    EnableControls;
    FFilling := False;
  end;
end;

procedure TMemTable.StoreRows;
begin
  if not Active then
  begin
    Exit;
  end;

  var Records: TArray<TArray<string>> := nil;
  var Mark := GetBookmark;
  DisableControls;
  try
    First;
    while not Eof do
    begin
      var Values: TArray<string> := nil;
      SetLength(Values, FieldCount);
      for var Index := 0 to FieldCount - 1 do
      begin
        Values[Index] := if Fields[Index].IsNull then '' else Fields[Index].AsString;
      end;
      Records := Records + [Values];
      Next;
    end;
    if BookmarkValid(Mark) then
    begin
      GotoBookmark(Mark);
    end;
  finally
    FreeBookmark(Mark);
    EnableControls;
  end;

  FFilling := True;
  try
    FRows.Text := TSCCsv.WriteAll(Records, TSCCsvOptions.Default);
  finally
    FFilling := False;
  end;
end;

initialization
  RegisterClasses([TMemTable]);

end.
