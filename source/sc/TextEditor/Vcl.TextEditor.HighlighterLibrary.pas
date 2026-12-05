/// <summary>
///   하이라이터(구문 강조) 정의를 DFM 에 내장하기 위한 라이브러리 컴포넌트.
///   각 정의는 이름 + 원문 JSON(TStrings)으로 구성되며, TCollection 으로 폼(.dfm)에
///   직렬화됩니다. 런타임에 Apply 로 에디터에 적용하면 외부 파일 없이 하이라이터가
///   로드됩니다(TTextEditorHighlighter.LoadFromJSON 경유).
/// </summary>
unit Vcl.TextEditor.HighlighterLibrary;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Vcl.TextEditor;
{$ENDREGION}

type
  THighlighterLibrary = class;

  /// <summary>
  ///   단일 하이라이터 정의. Name 으로 조회하고, JSON 에 하이라이터 정의 원문을 담습니다.
  ///   JSON 은 published TStrings 이므로 DFM 에 멀티라인 문자열로 그대로 저장/복원됩니다.
  /// </summary>
  THighlighterItem = class(TCollectionItem)
  private
    FJSON: TStrings;
    FName: string;
    procedure SetJSON(const AValue: TStrings);
  protected
    /// <summary>컬렉션 에디터에 표시할 이름(= Name).</summary>
    function  GetDisplayName: string; override;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;

    procedure Assign(ASource: TPersistent); override;
  published
    /// <summary>정의 식별 이름(예: 'JavaScript'). Find/Apply 조회에 사용됩니다.</summary>
    property Name: string read FName write FName;

    /// <summary>하이라이터 정의 원문 JSON. DFM 에 내장되며 Apply 시 에디터에 로드됩니다.</summary>
    property JSON: TStrings read FJSON write SetJSON;
  end;

  /// <summary>
  ///   THighlighterItem 컬렉션. Add(name)/Find(name) 및 타입드 기본 Items[] 를 제공합니다.
  /// </summary>
  THighlighterItems = class(TOwnedCollection)
  private
    function GetItem(AIndex: Integer): THighlighterItem;
  public
    constructor Create(AOwner: THighlighterLibrary);

    /// <summary>새 정의를 추가하고 Name 을 지정합니다.</summary>
    /// <param name="AName">정의 이름</param>
    /// <returns>추가된 THighlighterItem</returns>
    function Add(const AName: string = ''): THighlighterItem;

    /// <summary>이름으로 정의를 찾습니다(대소문자 무시).</summary>
    /// <param name="AName">찾을 정의 이름</param>
    /// <returns>일치하는 THighlighterItem. 없으면 nil.</returns>
    function Find(const AName: string): THighlighterItem;

    property Items[AIndex: Integer]: THighlighterItem read GetItem; default;
  end;

  /// <summary>
  ///   named 하이라이터 정의들을 한곳(DFM)에 내장하는 라이브러리. Apply 로 에디터에 적용합니다.
  ///   외부 .json 파일 배포 없이 하이라이터를 실행 파일/폼에 포함할 때 사용합니다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  THighlighterLibrary = class(TComponent)
  private
    FItems: THighlighterItems;
    procedure SetItems(const AValue: THighlighterItems);
    function  IsItemsStored: Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>정의를 이름으로 찾아 에디터에 적용합니다(내장 JSON 로드, 파일 불필요).</summary>
    /// <param name="AEditor">대상 에디터. nil 이면 아무 동작도 하지 않습니다.</param>
    /// <param name="AName">적용할 정의 이름</param>
    /// <returns>정의를 찾아 적용했으면 True.</returns>
    function Apply(const AEditor: TCustomTextEditor; const AName: string): Boolean;

    /// <summary>파일에서 JSON 을 읽어 정의로 추가합니다(디자인/개발 편의용).</summary>
    /// <param name="AName">정의 이름</param>
    /// <param name="AFileName">읽어올 하이라이터 JSON 파일 경로</param>
    /// <returns>추가된 THighlighterItem</returns>
    /// <exception cref="EFOpenError">파일을 열 수 없는 경우 발생</exception>
    function AddFromFile(const AName, AFileName: string): THighlighterItem;

    /// <summary>원문 JSON 문자열로 정의를 추가합니다.</summary>
    /// <param name="AName">정의 이름</param>
    /// <param name="AJSON">하이라이터 정의 JSON 원문</param>
    /// <returns>추가된 THighlighterItem</returns>
    function AddFromJSON(const AName, AJSON: string): THighlighterItem;
  published
    /// <summary>하이라이터 정의 컬렉션. DFM 스트리밍·컬렉션 에디터를 지원합니다.</summary>
    property Items: THighlighterItems read FItems write SetItems stored IsItemsStored;
  end;

implementation

{$REGION 'THighlighterItem'}
constructor THighlighterItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);

  FJSON := TStringList.Create;
end;

destructor THighlighterItem.Destroy;
begin
  FJSON.Free;

  inherited;
end;

procedure THighlighterItem.Assign(ASource: TPersistent);
begin
  if ASource is THighlighterItem then
  begin
    FName := THighlighterItem(ASource).FName;
    FJSON.Assign(THighlighterItem(ASource).FJSON);
  end
  else
  begin
    inherited Assign(ASource);
  end;
end;

function THighlighterItem.GetDisplayName: string;
begin
  if FName <> '' then
  begin
    Result := FName;
  end
  else
  begin
    Result := inherited GetDisplayName;
  end;
end;

procedure THighlighterItem.SetJSON(const AValue: TStrings);
begin
  FJSON.Assign(AValue);
end;
{$ENDREGION}

{$REGION 'THighlighterItems'}
constructor THighlighterItems.Create(AOwner: THighlighterLibrary);
begin
  inherited Create(AOwner, THighlighterItem);
end;

function THighlighterItems.Add(const AName: string): THighlighterItem;
begin
  Result := THighlighterItem(inherited Add);
  Result.Name := AName;
end;

function THighlighterItems.Find(const AName: string): THighlighterItem;
begin
  Result := nil;

  for var I := 0 to Count - 1 do
  begin
    if SameText(Items[I].Name, AName) then
    begin
      Result := Items[I];
      Exit;
    end;
  end;
end;

function THighlighterItems.GetItem(AIndex: Integer): THighlighterItem;
begin
  Result := THighlighterItem(inherited Items[AIndex]);
end;
{$ENDREGION}

{$REGION 'THighlighterLibrary'}
function THighlighterLibrary.IsItemsStored: Boolean;
begin
  Result := Items.Count > 0;
end;

constructor THighlighterLibrary.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FItems := THighlighterItems.Create(Self);
end;

destructor THighlighterLibrary.Destroy;
begin
  FItems.Free;

  inherited;
end;

function THighlighterLibrary.AddFromFile(const AName, AFileName: string): THighlighterItem;
begin
  Result := FItems.Add(AName);
  Result.JSON.LoadFromFile(AFileName);
end;

function THighlighterLibrary.AddFromJSON(const AName, AJSON: string): THighlighterItem;
begin
  Result := FItems.Add(AName);
  Result.JSON.Text := AJSON;
end;

function THighlighterLibrary.Apply(const AEditor: TCustomTextEditor; const AName: string): Boolean;
begin
  Result := False;

  if not Assigned(AEditor) then
  begin
    Exit;
  end;

  var LItem := FItems.Find(AName);
  if not Assigned(LItem) then
  begin
    Exit;
  end;

  // 정의 원문을 에디터 하이라이터의 JSON 버퍼에 넣고 재구축(LoadFromJSON 은 빈 JSON 이면 무시).
  AEditor.Highlighter.JSON := LItem.JSON;
  AEditor.Highlighter.LoadFromJSON;
  Result := True;
end;

procedure THighlighterLibrary.SetItems(const AValue: THighlighterItems);
begin
  FItems.Assign(AValue);
end;
{$ENDREGION}

end.
