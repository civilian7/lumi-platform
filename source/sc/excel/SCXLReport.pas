unit SCXLReport;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  SCJson,
  SCJsonHelpers,
  Data.DB,
  SCXLReport.Types;
{$ENDREGION}

type
  TSCXLReportData = class;

  /// <summary>
  ///   스칼라 필드 콜백 — 템플릿의 {{name}} 필드 값을 제공
  /// </summary>
  /// <param name="AName">
  ///   필드명
  /// </param>
  /// <param name="AValue">
  ///   반환할 값
  /// </param>
  TSCXLGetValueProc = reference to procedure(const AName: string; var AValue: Variant);

  /// <summary>
  ///   밴드 행 콜백 — 행 단위로 데이터 제공
  /// </summary>
  /// <param name="ABandName">
  ///   밴드명 (JSON 배열 키)
  /// </param>
  /// <param name="ARowIndex">
  ///   현재 행 인덱스 (0-based)
  /// </param>
  /// <param name="ARow">
  ///   행 데이터 빌더 — 여기에 필드 값을 추가
  /// </param>
  /// <param name="AEof">
  ///   True로 설정하면 반복 종료
  /// </param>
  TSCXLGetRowProc = reference to procedure(const ABandName: string; ARowIndex: Integer; ARow: TSCXLReportData; var AEof: Boolean);
  /// <summary>
  ///   리포트 데이터 빌더 — 스칼라 값과 TDataSet을 조합하여 JSON 구성
  /// </summary>
  /// <remarks>
  ///   var LData := TSCXLReportData.Create;
  ///   try
  ///     LData.Add('company', '주식회사 ABC');
  ///     LData.Add('total', 350);
  ///     LData.AddDataSet('customers', qryCustomers);
  ///     TSCXLReport.Generate('template.xlsx', LData, 'output.xlsx');
  ///   finally
  ///     LData.Free;
  ///   end;
  /// </remarks>
  TSCXLReportData = class
  private
    FJson: TJsonObject;
    class procedure FieldToJson(AField: TField; const AObj: TJsonObject;
      const AKey: string); static;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>
    ///   스칼라 문자열 값 추가
    /// </summary>
    /// <param name="AKey">
    ///   JSON 키
    /// </param>
    /// <param name="AValue">
    ///   문자열 값
    /// </param>
    function Add(const AKey, AValue: string): TSCXLReportData; overload;

    /// <summary>
    ///   스칼라 정수 값 추가
    /// </summary>
    /// <param name="AKey">
    ///   JSON 키
    /// </param>
    /// <param name="AValue">
    ///   정수 값
    /// </param>
    function Add(const AKey: string; AValue: Integer): TSCXLReportData; overload;

    /// <summary>
    ///   스칼라 실수 값 추가
    /// </summary>
    /// <param name="AKey">
    ///   JSON 키
    /// </param>
    /// <param name="AValue">
    ///   실수 값
    /// </param>
    function Add(const AKey: string; AValue: Double): TSCXLReportData; overload;

    /// <summary>
    ///   스칼라 Boolean 값 추가
    /// </summary>
    /// <param name="AKey">
    ///   JSON 키
    /// </param>
    /// <param name="AValue">
    ///   Boolean 값
    /// </param>
    function Add(const AKey: string; AValue: Boolean): TSCXLReportData; overload;

    /// <summary>
    ///   JSON 객체 직접 추가 (소유권 이전됨)
    /// </summary>
    /// <param name="AKey">
    ///   JSON 키
    /// </param>
    /// <param name="AValue">
    ///   JSON 값 (소유권 이전)
    /// </param>
    function Add(const AKey: string; AValue: TJsonObject): TSCXLReportData; overload;
    /// <summary>JSON 배열 직접 추가 (소유권 이전됨)</summary>
    function Add(const AKey: string; AValue: TJsonArray): TSCXLReportData; overload;

    /// <summary>
    ///   TDataSet을 JSON 배열로 추가
    /// </summary>
    /// <param name="AKey">
    ///   JSON 키 (템플릿의 밴드 이름)
    /// </param>
    /// <param name="ADataSet">
    ///   데이터셋 (현재 위치부터 끝까지 순회)
    /// </param>
    function AddDataSet(const AKey: string; ADataSet: TDataSet): TSCXLReportData;

    /// <summary>
    ///   TDataSet의 현재 레코드를 중첩 객체로 추가
    /// </summary>
    /// <param name="AKey">
    ///   JSON 키
    /// </param>
    /// <param name="ADataSet">
    ///   데이터셋 (현재 레코드만)
    /// </param>
    function AddRecord(const AKey: string; ADataSet: TDataSet): TSCXLReportData;

    /// <summary>
    ///   내부 JSON 객체 반환 (소유권 유지)
    /// </summary>
    function ToJSON: TJsonObject;

    /// <summary>
    ///   JSON 문자열로 직렬화
    /// </summary>
    function ToJsonString: string;
  end;

  /// <summary>
  ///   Excel 템플릿 + JSON 데이터 → 완성된 .xlsx 생성 엔진
  /// </summary>
  TSCXLReport = class
  private
    FTemplatePath: string;
    FOutputPath: string;
    class procedure CheckResult(AResult: Integer); static;
  public
    constructor Create;

    /// <summary>
    ///   JSON 문자열로 리포트 생성
    /// </summary>
    /// <param name="AJsonData">
    ///   JSON 문자열
    /// </param>
    procedure Generate(const AJsonData: string); overload;

    /// <summary>
    ///   TJSONObject로 리포트 생성
    /// </summary>
    /// <param name="AJsonObject">
    ///   JSON 객체 (소유권 이전 없음)
    /// </param>
    procedure Generate(AJsonObject: TJsonObject); overload;

    /// <summary>
    ///   TSCXLReportData로 리포트 생성
    /// </summary>
    /// <param name="AData">
    ///   데이터 빌더 (소유권 이전 없음)
    /// </param>
    procedure Generate(AData: TSCXLReportData); overload;

    /// <summary>
    ///   JSON 파일로 리포트 생성
    /// </summary>
    /// <param name="AJsonFilePath">
    ///   JSON 파일 경로
    /// </param>
    procedure GenerateFromFile(const AJsonFilePath: string); overload;

    /// <summary>
    ///   템플릿 + JSON 문자열 → 출력 파일 (인스턴스 불필요)
    /// </summary>
    class procedure Generate(const ATemplatePath, AJsonData, AOutputPath: string); overload; static;

    /// <summary>
    ///   템플릿 + TJSONObject → 출력 파일 (인스턴스 불필요)
    /// </summary>
    class procedure Generate(const ATemplatePath: string; AJsonObject: TJsonObject; const AOutputPath: string); overload; static;

    /// <summary>
    ///   템플릿 + TSCXLReportData → 출력 파일 (인스턴스 불필요)
    /// </summary>
    class procedure Generate(const ATemplatePath: string; AData: TSCXLReportData; const AOutputPath: string); overload; static;

    /// <summary>
    ///   템플릿 + JSON 파일 → 출력 파일 (인스턴스 불필요)
    /// </summary>
    class procedure GenerateFromFile(const ATemplatePath, AJsonFilePath, AOutputPath: string); overload; static;

    /// <summary>
    ///   콜백 기반 리포트 생성 — 템플릿을 스캔하고 필드/밴드별로 콜백 호출
    /// </summary>
    /// <param name="ATemplatePath">
    ///   템플릿 .xlsx 경로
    /// </param>
    /// <param name="AOutputPath">
    ///   출력 .xlsx 경로
    /// </param>
    /// <param name="AOnGetValue">
    ///   스칼라 필드 콜백
    /// </param>
    /// <param name="AOnGetRow">
    ///   밴드 행 콜백
    /// </param>
    class procedure Generate(const ATemplatePath, AOutputPath: string;
      AOnGetValue: TSCXLGetValueProc; AOnGetRow: TSCXLGetRowProc); overload; static;

    /// <summary>
    ///   템플릿 스캔 — 필드명/밴드명 반환
    /// </summary>
    /// <param name="ATemplatePath">
    ///   템플릿 .xlsx 경로
    /// </param>
    /// <param name="AFields">
    ///   출력: 루트 필드명 목록
    /// </param>
    /// <param name="ABands">
    ///   출력: 밴드명 → 필드명 목록 맵
    /// </param>
    class procedure ScanTemplate(const ATemplatePath: string; out AFields: TArray<string>; out ABands: TJsonObject);

    /// <summary>
    ///   엔진 버전
    /// </summary>
    class function Version: string;

    /// <summary>
    ///   TDataSet → JSON 배열 변환 유틸리티
    /// </summary>
    /// <param name="ADataSet">
    ///   변환할 데이터셋
    /// </param>
    /// <returns>
    ///   JSON 배열 문자열
    /// </returns>
    class procedure DataSetToJsonArray(ADataSet: TDataSet; const AArr: TJsonArray);

    /// <summary>
    ///   TDataSet의 현재 레코드 → JSON 객체 변환 유틸리티
    /// </summary>
    /// <param name="ADataSet">
    ///   변환할 데이터셋 (현재 레코드)
    /// </param>
    /// <returns>
    ///   JSON 객체
    /// </returns>
    class procedure RecordToJsonObject(ADataSet: TDataSet; const AObj: TJsonObject);

    /// <summary>
    ///   템플릿 .xlsx 파일 경로
    /// </summary>
    property TemplatePath: string read FTemplatePath write FTemplatePath;
    /// <summary>
    ///   출력 .xlsx 파일 경로
    /// </summary>
    property OutputPath: string read FOutputPath write FOutputPath;
  end;

implementation

{$REGION 'uses'}
uses
  System.Variants,
  System.DateUtils,
  SCXLReport.Api;
{$ENDREGION}

{$REGION 'TSCXLReportData'}
constructor TSCXLReportData.Create;
begin
  inherited;
  FJson := TJsonObject.Create;
end;

destructor TSCXLReportData.Destroy;
begin
  FJson.Free;
  inherited;
end;

{ 주의: 값을 만들어 돌려주지 않고 받는 객체에 쓴다 — SCJson 은 홑값을 객체로 들고 있지 않다.
  null 은 키를 만들지 않는 것으로 갈음한다(읽는 쪽이 없는 키를 빈 값으로 본다). }
class procedure TSCXLReportData.FieldToJson(AField: TField; const AObj: TJsonObject;
  const AKey: string);
begin
  if AField.IsNull then
    Exit;

  case AField.DataType of
    ftSmallint, ftInteger, ftWord, ftAutoInc, ftShortint, ftByte:
      AObj.I[AKey] := AField.AsInteger;

    ftLargeint:
      AObj.L[AKey] := AField.AsLargeInt;

    ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle:
      AObj.F[AKey] := AField.AsFloat;

    ftBoolean:
      AObj.B[AKey] := AField.AsBoolean;

    ftDate:
      AObj.S[AKey] := FormatDateTime('yyyy-mm-dd', AField.AsDateTime);

    ftTime:
      AObj.S[AKey] := FormatDateTime('hh:nn:ss', AField.AsDateTime);

    ftDateTime, ftTimeStamp:
      AObj.S[AKey] := FormatDateTime('yyyy-mm-dd hh:nn:ss', AField.AsDateTime);
  else
    AObj.S[AKey] := AField.AsString;
  end;
end;

function TSCXLReportData.Add(const AKey, AValue: string): TSCXLReportData;
begin
  FJson.S[AKey] := AValue;
  Result := Self;
end;

function TSCXLReportData.Add(const AKey: string; AValue: Integer): TSCXLReportData;
begin
  FJson.F[AKey] := AValue;
  Result := Self;
end;

function TSCXLReportData.Add(const AKey: string; AValue: Double): TSCXLReportData;
begin
  FJson.F[AKey] := AValue;
  Result := Self;
end;

function TSCXLReportData.Add(const AKey: string; AValue: Boolean): TSCXLReportData;
begin
  FJson.B[AKey] := AValue;
  Result := Self;
end;

function TSCXLReportData.Add(const AKey: string; AValue: TJsonObject): TSCXLReportData;
begin
  FJson.O[AKey] := AValue;   { 소유가 넘어간다 }
  Result := Self;
end;

function TSCXLReportData.Add(const AKey: string; AValue: TJsonArray): TSCXLReportData;
begin
  FJson.A[AKey] := AValue;   { 소유가 넘어간다 }
  Result := Self;
end;

function TSCXLReportData.AddDataSet(const AKey: string; ADataSet: TDataSet): TSCXLReportData;
begin
  TSCXLReport.DataSetToJsonArray(ADataSet, FJson.A[AKey]);
  Result := Self;
end;

function TSCXLReportData.AddRecord(const AKey: string; ADataSet: TDataSet): TSCXLReportData;
begin
  TSCXLReport.RecordToJsonObject(ADataSet, FJson.O[AKey]);
  Result := Self;
end;

function TSCXLReportData.ToJSON: TJsonObject;
begin
  Result := FJson;
end;

function TSCXLReportData.ToJsonString: string;
begin
  Result := FJson.ToJSON;
end;

// ============================================================================
// TSCXLReport
// ============================================================================

{$ENDREGION}

{$REGION 'TSCXLReport'}
constructor TSCXLReport.Create;
begin
  inherited;
end;

class procedure TSCXLReport.CheckResult(AResult: Integer);
begin
  if AResult = 0 then
    Exit;

  var LMessage := string(SCXR_LastError);
  if LMessage.IsEmpty then
    LMessage := 'Unknown error (code: ' + IntToStr(AResult) + ')';

  raise ESCXLReportException.Create(TSCXLReportError(AResult), LMessage);
end;

// --- DataSet 변환 유틸리티 ---

class procedure TSCXLReport.RecordToJsonObject(ADataSet: TDataSet; const AObj: TJsonObject);
begin
  for var I := 0 to ADataSet.FieldCount - 1 do
    TSCXLReportData.FieldToJson(ADataSet.Fields[I], AObj, ADataSet.Fields[I].FieldName);
end;

class procedure TSCXLReport.DataSetToJsonArray(ADataSet: TDataSet; const AArr: TJsonArray);
begin

  var LBookmark := ADataSet.Bookmark;
  ADataSet.DisableControls;
  try
    ADataSet.First;
    while not ADataSet.Eof do
    begin
      RecordToJsonObject(ADataSet, AArr.AddObject);
      ADataSet.Next;
    end;
  finally
    ADataSet.Bookmark := LBookmark;
    ADataSet.EnableControls;
  end;
end;

// --- 인스턴스 메서드 ---

procedure TSCXLReport.Generate(const AJsonData: string);
begin
  CheckResult(SCXR_Generate(
    PWideChar(FTemplatePath),
    PWideChar(AJsonData),
    PWideChar(FOutputPath)
  ));
end;

procedure TSCXLReport.Generate(AJsonObject: TJsonObject);
begin
  Generate(AJsonObject.ToJSON);
end;

procedure TSCXLReport.Generate(AData: TSCXLReportData);
begin
  Generate(AData.ToJsonString);
end;

procedure TSCXLReport.GenerateFromFile(const AJsonFilePath: string);
begin
  CheckResult(SCXR_GenerateFromFile(
    PWideChar(FTemplatePath),
    PWideChar(AJsonFilePath),
    PWideChar(FOutputPath)
  ));
end;

// --- class 메서드 (인스턴스 불필요) ---

class procedure TSCXLReport.Generate(const ATemplatePath, AJsonData, AOutputPath: string);
begin
  CheckResult(SCXR_Generate(
    PWideChar(ATemplatePath),
    PWideChar(AJsonData),
    PWideChar(AOutputPath)
  ));
end;

class procedure TSCXLReport.Generate(const ATemplatePath: string; AJsonObject: TJsonObject; const AOutputPath: string);
begin
  Generate(ATemplatePath, AJsonObject.ToJSON, AOutputPath);
end;

class procedure TSCXLReport.Generate(const ATemplatePath: string; AData: TSCXLReportData; const AOutputPath: string);
begin
  Generate(ATemplatePath, AData.ToJsonString, AOutputPath);
end;

class procedure TSCXLReport.GenerateFromFile(const ATemplatePath, AJsonFilePath, AOutputPath: string);
begin
  CheckResult(SCXR_GenerateFromFile(
    PWideChar(ATemplatePath),
    PWideChar(AJsonFilePath),
    PWideChar(AOutputPath)
  ));
end;

class procedure TSCXLReport.ScanTemplate(const ATemplatePath: string;
  out AFields: TArray<string>;
  out ABands: TJsonObject);
begin
  { DLL 계약: SCXR_ScanTemplate/SCXR_LastError은 내부 thread-local 정적 버퍼 반환.
    `string(...)` 캐스팅이 즉시 Delphi string으로 복사하므로 호출자가 해제할 필요 없음.
    다음 SCXR_* 호출 시 버퍼가 덮어써지므로 반환 직후 사용해야 함. }
  var LResult := string(SCXR_ScanTemplate(PWideChar(ATemplatePath)));
  if LResult.IsEmpty then
    raise ESCXLReportException.Create(xreInternal, string(SCXR_LastError));

  var LJson := TSCJsonHelper.TryParseObj(LResult);
  if LJson = nil then
    raise ESCXLReportException.Create(xreInternal, 'ScanTemplate: invalid JSON');

  try
    // 루트 필드
    var LFieldsArr := LJson.PathArr('fields');
    if Assigned(LFieldsArr) then
    begin
      SetLength(AFields, LFieldsArr.Count);
      for var I := 0 to LFieldsArr.Count - 1 do
        AFields[I] := LFieldsArr.S[I];
    end;

    // 밴드 (소유권 이전)
    var LBandsObj := LJson.PathObj('bands');
    if Assigned(LBandsObj) then
      ABands := LBandsObj.Clone
    else
      ABands := TJsonObject.Create;
  finally
    LJson.Free;
  end;
end;

class procedure TSCXLReport.Generate(const ATemplatePath, AOutputPath: string;
  AOnGetValue: TSCXLGetValueProc; AOnGetRow: TSCXLGetRowProc);
begin
  // 1. 템플릿 스캔
  var LFields: TArray<string>;
  var LBands: TJsonObject;
  ScanTemplate(ATemplatePath, LFields, LBands);
  try
    var LData := TSCXLReportData.Create;
    try
      // 2. 스칼라 필드 콜백 호출
      if Assigned(AOnGetValue) then
      begin
        for var LField in LFields do
        begin
          var LValue: Variant := Unassigned;
          AOnGetValue(LField, LValue);
          if not VarIsEmpty(LValue) and not VarIsNull(LValue) then
          begin
            case VarType(LValue) and varTypeMask of
              varSmallint, varInteger, varShortInt, varByte, varWord, varLongWord:
                LData.Add(LField, Integer(LValue));
              varInt64, varUInt64:
                LData.Add(LField, Double(Int64(LValue)));
              varSingle, varDouble, varCurrency:
                LData.Add(LField, Double(LValue));
              varBoolean:
                LData.Add(LField, Boolean(LValue));
            else
              LData.Add(LField, VarToStr(LValue));
            end;
          end;
        end;
      end;

      // 3. 밴드 행 콜백 호출
      if Assigned(AOnGetRow) then
      begin
        for var LPair in LBands do
        begin
          var LBandName := LPair.Name;
          var LArray := TJsonArray.Create;
          { LArray 소유권을 즉시 확보 — 행 채우기 루프 중 예외 발생 시
            LData.Add 전이므로 누수. try/except 로 보호하여 누수 방지. }
          try
            var LRowIndex := 0;
            var LEof := False;
            while not LEof do
            begin
              var LRow := TSCXLReportData.Create;
              try
                AOnGetRow(LBandName, LRowIndex, LRow, LEof);
                if not LEof then
                  LArray.Add(LRow.ToJSON.Clone);
              finally
                LRow.Free;
              end;
              Inc(LRowIndex);
            end;

            LData.Add(LBandName, LArray);
          except
            LArray.Free;
            raise;
          end;
        end;
      end;

      // 4. 생성
      Generate(ATemplatePath, LData, AOutputPath);
    finally
      LData.Free;
    end;
  finally
    LBands.Free;
  end;
end;

class function TSCXLReport.Version: string;
begin
  Result := string(SCXR_Version);
end;

{$ENDREGION}

end.
