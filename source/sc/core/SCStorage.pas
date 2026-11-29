/// <summary>
///   내용을 <b>어디에 두고 어디서 가져올지</b>를 앱이 정하게 하는 통로.
/// </summary>
/// <remarks>
///   주의: 파일만 아는 컴포넌트는 실제 환경에서 쓰이지 못한다 — 병원·기관에서는 문서가
///   서버·문서관리 시스템에 있고, 그 방식은 기관마다 다르다. 컴포넌트는 "어디에" 를
///   몰라야 하고, 그걸 아는 것은 앱이다.
///   주의: <b>바이트가 기본</b>이다. 문자열이 아니다 — 암호화·이미지·압축 컨테이너처럼 본문이
///   텍스트가 아닌 경우가 흔하고, 텍스트로 좁히면 그 모두를 담을 수 없다. 글자로 다루고
///   싶으면 <c>ReadText</c>/<c>WriteText</c> 가 <b>기반 클래스에 이미 있다</b>.
///   주의: 앱이 만들 것은 보통 <b>두 메서드</b>다 — <c>TSCStorage</c> 를 상속해
///   <c>DoRead</c>·<c>DoWrite</c> 만 채우면 글자 읽기·쓰기가 따라온다. 인터페이스를
///   직접 구현하게 두면 매번 일곱 개를 쓰게 되고, 그 부담이 결국 "그냥 파일로 하자" 를 부른다.
/// </remarks>
unit SCStorage;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

type
  /// <summary>저장소 작업이 실패했을 때.</summary>
  ESCStorageError = class(Exception);

  /// <summary>저장소 목록의 항목 하나.</summary>
  TSCStorageItem = record
    /// 저장소가 해석하는 위치 문자열. <c>Read</c> 에 그대로 넘긴다.
    Location: string;
    /// 사람에게 보일 이름.
    DisplayName: string;
    /// 마지막으로 바뀐 시각. 모르면 <c>0</c>.
    ModifiedAt: TDateTime;
    /// 바이트 크기. 모르면 <c>0</c>.
    Size: Int64;
  end;

  /// <summary>내용을 읽고 쓰는 곳.</summary>
  /// <remarks>
  ///   위치(<c>ALocation</c>)는 <b>저장소가 해석하는 문자열</b>이다 — 파일 경로 · URL ·
  ///   레코드 Id 무엇이든 된다. 쓰는 쪽은 그것을 들여다보지 않는다.
  /// </remarks>
  ISCStorage = interface
    ['{9B4E2D71-5A38-4C0F-8E62-1D7A5F3B9C04}']
    /// <summary>그 위치의 내용을 읽는다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <returns>내용 바이트.</returns>
    /// <exception cref="ESCStorageError">없거나 읽지 못하면.</exception>
    function  Read(const ALocation: string): TBytes;
    /// <summary>그 위치에 내용을 쓴다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <param name="AData">쓸 바이트.</param>
    procedure Write(const ALocation: string; const AData: TBytes);
    /// <summary>UTF-8 글자로 읽는다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <returns>글자.</returns>
    function  ReadText(const ALocation: string): string;
    /// <summary>UTF-8 글자로 쓴다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <param name="AText">쓸 글자.</param>
    procedure WriteText(const ALocation, AText: string);
    /// <summary>그 위치에 내용이 있는지.</summary>
    /// <param name="ALocation">위치.</param>
    /// <returns>있으면 <c>True</c>.</returns>
    function  Exists(const ALocation: string): Boolean;
    /// <summary>그 위치의 내용을 지운다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <exception cref="ESCStorageError">지우기를 지원하지 않거나 실패하면.</exception>
    procedure Delete(const ALocation: string);
    /// <summary>그 범위의 항목 목록.</summary>
    /// <param name="AFolder">폴더 · 컬렉션 등 저장소가 해석하는 범위.</param>
    /// <param name="APattern">이름 걸러내기(예: <c>*.gnd</c>). 빈 문자열이면 전부.</param>
    /// <returns>항목 배열. 목록을 지원하지 않으면 빈 배열.</returns>
    function  List(const AFolder: string;
      const APattern: string = ''): TArray<TSCStorageItem>;
  end;

  /// <summary>
  ///   저장소 기반 클래스. <b>바이트 읽기·쓰기 둘만</b> 채우면 나머지가 따라온다.
  /// </summary>
  /// <remarks>
  ///   주의: 서버 저장소를 만들 때 앱이 쓰는 코드는 보통 <c>DoRead</c>·<c>DoWrite</c> 두 개다.
  ///   글자 읽기·쓰기는 여기서 바이트 위에 얹어 두었다 — 앱마다 인코딩을 다시 정하면
  ///   같은 문서가 저장소마다 다르게 읽힌다.
  /// </remarks>
  TSCStorage = class(TInterfacedObject, ISCStorage)
  protected
    /// <summary>실제 읽기. 파생이 반드시 구현한다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <returns>내용 바이트.</returns>
    function  DoRead(const ALocation: string): TBytes; virtual; abstract;
    /// <summary>실제 쓰기. 파생이 반드시 구현한다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <param name="AData">쓸 바이트.</param>
    procedure DoWrite(const ALocation: string; const AData: TBytes); virtual; abstract;
  public
    /// <summary>파생 클래스의 <c>DoRead</c> 에서 읽은 바이트를 그대로 돌려준다.</summary>
    function  Read(const ALocation: string): TBytes;
    /// <summary>위치와 바이트를 변환 없이 파생 클래스의 <c>DoWrite</c> 에 넘긴다.</summary>
    procedure Write(const ALocation: string; const AData: TBytes);

    /// <summary>UTF-8 로 읽는다. BOM 이 있으면 걷어낸다.</summary>
    /// <param name="ALocation">위치.</param>
    /// <returns>글자.</returns>
    function  ReadText(const ALocation: string): string;
    /// <summary>UTF-8 로 쓴다(BOM 없이).</summary>
    /// <param name="ALocation">위치.</param>
    /// <param name="AText">쓸 글자.</param>
    /// <remarks>
    ///   주의: BOM 을 붙이지 않는다 — JSON·XML 을 받는 서버가 BOM 을 내용의 일부로 보고
    ///   파싱에 실패하는 일이 흔하다.
    /// </remarks>
    procedure WriteText(const ALocation, AText: string);

    /// <summary>
    ///   있는지 확인한다. 기본은 <b>읽어 보고 판단</b>한다 — 값싼 방법이 있으면 덮어쓴다.
    /// </summary>
    /// <param name="ALocation">위치.</param>
    /// <returns>있으면 <c>True</c>.</returns>
    function  Exists(const ALocation: string): Boolean; virtual;
    /// <summary>
    ///   지운다. 기본은 <b>지원하지 않는다고 알린다</b>.
    /// </summary>
    /// <param name="ALocation">위치.</param>
    /// <exception cref="ESCStorageError">덮어쓰지 않았으면 항상.</exception>
    /// <remarks>
    ///   주의: 조용히 성공한 척하지 않는다. 지워진 줄 알고 넘어간 뒤에 그 자리에 내용이
    ///   남아 있으면, 그건 못 지운 것보다 나쁘다.
    /// </remarks>
    procedure Delete(const ALocation: string); virtual;
    /// <summary>
    ///   목록. 기본은 <b>빈 배열</b>이다 — 목록을 지원하지 않는 저장소가 흔하고,
    ///   그때 화면은 아무것도 안 보이면 된다(예외로 막을 일이 아니다).
    /// </summary>
    /// <param name="AFolder">범위.</param>
    /// <param name="APattern">이름 걸러내기.</param>
    /// <returns>항목 배열.</returns>
    function  List(const AFolder: string;
      const APattern: string = ''): TArray<TSCStorageItem>; virtual;
  end;

  /// <summary>파일 시스템 저장소.</summary>
  /// <remarks>쓰기는 원자적이다 — 쓰는 도중 전원이 나가도 반쯤 쓰인 파일이 남지 않는다.</remarks>
  TSCFileStorage = class(TSCStorage)
  protected
    function  DoRead(const ALocation: string): TBytes; override;
    procedure DoWrite(const ALocation: string; const AData: TBytes); override;
  public
    /// <summary>파일을 열지 않고 그 경로에 파일이 있는지 확인한다.</summary>
    function  Exists(const ALocation: string): Boolean; override;
    /// <summary>그 경로의 파일을 지운다. 파일이 없으면 그냥 돌아온다.</summary>
    procedure Delete(const ALocation: string); override;
    /// <summary>지정한 폴더 바로 아래에서 이름이 패턴에 맞는 파일을 나열한다.</summary>
    /// <param name="APattern">파일 이름 패턴. 빈 문자열이면 모든 파일을 나열한다.</param>
    /// <returns>파일 항목 배열. 폴더가 없으면 빈 배열.</returns>
    function  List(const AFolder: string;
      const APattern: string = ''): TArray<TSCStorageItem>; override;
  end;

  /// <summary>메모리 저장소. 시험과 임시 내용에 쓴다.</summary>
  TSCMemoryStorage = class(TSCStorage)
  private
    FItems: TStringList;
  protected
    function  DoRead(const ALocation: string): TBytes; override;
    procedure DoWrite(const ALocation: string; const AData: TBytes); override;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>메모리에 그 위치로 저장된 항목이 있는지 확인한다.</summary>
    function  Exists(const ALocation: string): Boolean; override;
    /// <summary>메모리에서 그 위치의 항목을 지운다. 항목이 없으면 그냥 돌아온다.</summary>
    procedure Delete(const ALocation: string); override;
    /// <summary>메모리에 저장된 항목을 위치 문자열의 패턴으로 걸러 나열한다. 패턴이 비면 전부 나열한다.</summary>
    /// <remarks>주의: <c>AFolder</c> 값은 무시한다. 폴더를 지정해도 전체 저장소에서 찾는다.</remarks>
    function  List(const AFolder: string;
      const APattern: string = ''): TArray<TSCStorageItem>; override;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.Masks,
  SCAtomicFile;
{$ENDREGION}

{$REGION 'TSCStorage'}
procedure TSCStorage.Delete(const ALocation: string);
begin
  raise ESCStorageError.CreateFmt('이 저장소는 지우기를 지원하지 않습니다: %s', [ALocation]);
end;

function TSCStorage.Exists(const ALocation: string): Boolean;
begin
  // 값싼 확인 방법이 있는 저장소는 덮어쓴다. 기본은 읽어 보는 수밖에 없다.
  try
    DoRead(ALocation);
    Result := True;
  except
    Result := False;
  end;
end;

function TSCStorage.List(const AFolder, APattern: string): TArray<TSCStorageItem>;
begin
  Result := nil;
end;

function TSCStorage.Read(const ALocation: string): TBytes;
begin
  Result := DoRead(ALocation);
end;

function TSCStorage.ReadText(const ALocation: string): string;
begin
  var LBytes := DoRead(ALocation);

  // 주의: BOM 이 있으면 걷어낸다 — 그러지 않으면 첫 글자가 보이지 않는 문자가 되어,
  // JSON 파서가 "예상치 못한 문자" 로 죽는다.
  if (Length(LBytes) >= 3) and (LBytes[0] = $EF) and (LBytes[1] = $BB)
    and (LBytes[2] = $BF) then
  begin
    Result := TEncoding.UTF8.GetString(LBytes, 3, Length(LBytes) - 3);
  end
  else
  begin
    Result := TEncoding.UTF8.GetString(LBytes);
  end;
end;

procedure TSCStorage.Write(const ALocation: string; const AData: TBytes);
begin
  DoWrite(ALocation, AData);
end;

procedure TSCStorage.WriteText(const ALocation, AText: string);
begin
  DoWrite(ALocation, TEncoding.UTF8.GetBytes(AText));
end;
{$ENDREGION}

{$REGION 'TSCFileStorage'}
procedure TSCFileStorage.Delete(const ALocation: string);
begin
  if not TFile.Exists(ALocation) then
  begin
    Exit;
  end;

  TFile.Delete(ALocation);
end;

function TSCFileStorage.DoRead(const ALocation: string): TBytes;
begin
  if not TFile.Exists(ALocation) then
  begin
    raise ESCStorageError.CreateFmt('파일을 찾을 수 없습니다: %s', [ALocation]);
  end;

  Result := TFile.ReadAllBytes(ALocation);
end;

procedure TSCFileStorage.DoWrite(const ALocation: string; const AData: TBytes);
begin
  // 원자적으로 쓴다 — 반쯤 쓰인 파일은 없는 파일보다 나쁘다(열리는데 내용이 잘려 있다).
  TSCAtomicFile.WriteAllBytes(ALocation, AData);
end;

function TSCFileStorage.Exists(const ALocation: string): Boolean;
begin
  // 파일은 읽어 보지 않고도 알 수 있다 — 기반의 "읽어 보고 판단" 을 덮어쓴다.
  Result := TFile.Exists(ALocation);
end;

function TSCFileStorage.List(const AFolder, APattern: string): TArray<TSCStorageItem>;
begin
  Result := nil;

  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;

  var LMask := APattern;
  if LMask = '' then
  begin
    LMask := '*';
  end;

  for var LFile in TDirectory.GetFiles(AFolder, LMask) do
  begin
    var LItem: TSCStorageItem;
    LItem.Location := LFile;
    LItem.DisplayName := TPath.GetFileName(LFile);
    LItem.ModifiedAt := TFile.GetLastWriteTime(LFile);
    LItem.Size := 0;

    var LStream := TFileStream.Create(LFile, fmOpenRead or fmShareDenyNone);
    try
      LItem.Size := LStream.Size;
    finally
      LStream.Free;
    end;

    Result := Result + [LItem];
  end;
end;
{$ENDREGION}

{$REGION 'TSCMemoryStorage'}
constructor TSCMemoryStorage.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
  FItems.OwnsObjects := True;
end;

destructor TSCMemoryStorage.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TSCMemoryStorage.Delete(const ALocation: string);
begin
  var LIndex := FItems.IndexOf(ALocation);
  if LIndex >= 0 then
  begin
    FItems.Delete(LIndex);
  end;
end;

function TSCMemoryStorage.DoRead(const ALocation: string): TBytes;
begin
  var LIndex := FItems.IndexOf(ALocation);
  if LIndex < 0 then
  begin
    raise ESCStorageError.CreateFmt('저장된 내용이 없습니다: %s', [ALocation]);
  end;

  var LStream := TMemoryStream(FItems.Objects[LIndex]);
  SetLength(Result, LStream.Size);

  if LStream.Size > 0 then
  begin
    Move(LStream.Memory^, Result[0], LStream.Size);
  end;
end;

procedure TSCMemoryStorage.DoWrite(const ALocation: string; const AData: TBytes);
begin
  var LIndex := FItems.IndexOf(ALocation);
  var LStream: TMemoryStream;

  if LIndex < 0 then
  begin
    LStream := TMemoryStream.Create;
    FItems.AddObject(ALocation, LStream);
  end
  else
  begin
    LStream := TMemoryStream(FItems.Objects[LIndex]);
    LStream.Clear;
  end;

  if Length(AData) > 0 then
  begin
    LStream.WriteBuffer(AData[0], Length(AData));
  end;
end;

function TSCMemoryStorage.Exists(const ALocation: string): Boolean;
begin
  Result := FItems.IndexOf(ALocation) >= 0;
end;

function TSCMemoryStorage.List(const AFolder, APattern: string): TArray<TSCStorageItem>;
begin
  Result := nil;

  for var I := 0 to FItems.Count - 1 do
  begin
    if (APattern <> '') and not MatchesMask(FItems[I], APattern) then
    begin
      Continue;
    end;

    var LItem: TSCStorageItem;
    LItem.Location := FItems[I];
    LItem.DisplayName := FItems[I];
    LItem.ModifiedAt := 0;
    LItem.Size := TMemoryStream(FItems.Objects[I]).Size;

    Result := Result + [LItem];
  end;
end;
{$ENDREGION}

end.
