{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Uploader — 단일 로컬 파일을 웹 서버로 업로드                             }
{                                                                              }
{******************************************************************************}
unit Net.HttpUploader;

{
  THttpClient 위에 올린 고수준 파일 업로더.
  - Upload: multipart/form-data 로 파일 1개(+선택 폼 필드)를 POST.
  - UploadRaw: 파일 바이트를 본문 그대로 PUT(또는 임의 메서드).
  - 동기/비동기, 진행률 콜백, 추가 헤더/필드, Content-Type 자동 추론.
}

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Net.HttpClient,
  Net.HttpParams,
  Net.HttpUtils;
{$ENDREGION}

type
  /// <summary>업로드 진행률 콜백(전송 바이트, 전체 바이트).</summary>
  TUploadProgressProc = reference to procedure(const ASent, ATotal: Int64);
  /// <summary>업로드 완료 콜백.</summary>
  TUploadCompleteProc = reference to procedure(const AResponse: IHttpClientResponse);

  /// <summary>
  ///   소스 스트림을 감싸 Read 시 진행률을 보고하는 읽기 전용 스트림.
  /// </summary>
  TProgressReadStream = class(TStream)
  private
    FSource: TStream;
    FOwnsSource: Boolean;
    FTotal: Int64;
    FSent: Int64;
    FOnProgress: TUploadProgressProc;
  public
    constructor Create(const ASource: TStream; const AOwnsSource: Boolean;
      const AOnProgress: TUploadProgressProc);
    destructor Destroy; override;
    /// <summary>원본에서 읽어 ABuffer 를 채우고 진행 콜백을 호출한다.</summary>
    function Read(var ABuffer; ACount: Longint): Longint; override;
    /// <summary>읽기 전용 스트림이므로 항상 EStreamError 를 던진다.</summary>
    function Write(const ABuffer; ACount: Longint): Longint; override;
    /// <summary>원본 위치를 옮기고 전송량을 그 위치로 맞춘다.</summary>
    function Seek(const AOffset: Int64; AOrigin: TSeekOrigin): Int64; override;
  end;

  /// <summary>
  ///   단일 로컬 파일을 웹 서버에 업로드한다.
  /// </summary>
  THttpUploader = class
  private
    FClient: IHttpClient;
    FOwnsClient: Boolean;
    FFieldName: string;
    FFields: TStringList;     // 추가 multipart 폼 필드(name=value)
    FHeaders: TStringList;    // 추가 요청 헤더(name=value)
    FOnProgress: TUploadProgressProc;
    function BuildHeaders: THttpHeader;
    function OpenSource(const AFilePath: string; out ASize: Int64): TStream;
    procedure DoMultipart(const AUrl, AFilePath, AMethod: string;
      const ACallback: TUploadCompleteProc);
    procedure DoRaw(const AUrl, AFilePath, AMethod: string;
      const ACallback: TUploadCompleteProc);
  public
    /// <summary>업로더 생성.</summary>
    /// <param name="AClient">사용할 HTTP 클라이언트. nil 이면 내부 생성/소유.</param>
    constructor Create(const AClient: IHttpClient = nil);
    destructor Destroy; override;

    /// <summary>multipart 폼 필드 추가.</summary>
    procedure AddField(const AName, AValue: string);
    /// <summary>요청 헤더 추가.</summary>
    procedure AddHeader(const AName, AValue: string);
    /// <summary>추가한 multipart 폼 필드를 모두 지운다.</summary>
    procedure ClearFields;
    /// <summary>추가한 요청 헤더를 모두 지운다.</summary>
    procedure ClearHeaders;

    /// <summary>동기: multipart/form-data 로 파일 업로드(기본 POST).</summary>
    function Upload(const AUrl, AFilePath: string;
      const AMethod: string = 'POST'): IHttpClientResponse;
    /// <summary>동기: 파일 바이트를 본문 그대로 업로드(기본 PUT).</summary>
    function UploadRaw(const AUrl, AFilePath: string;
      const AMethod: string = 'PUT'): IHttpClientResponse;

    /// <summary>비동기: multipart 업로드.</summary>
    procedure UploadAsync(const AUrl, AFilePath: string;
      const ACallback: TUploadCompleteProc; const AMethod: string = 'POST');
    /// <summary>비동기: 원시 본문 업로드.</summary>
    procedure UploadRawAsync(const AUrl, AFilePath: string;
      const ACallback: TUploadCompleteProc; const AMethod: string = 'PUT');

    /// <summary>내부 HTTP 클라이언트(설정 조정용).</summary>
    property Client: IHttpClient read FClient;
    /// <summary>multipart 파일 필드명(기본 'file').</summary>
    property FieldName: string read FFieldName write FFieldName;
    /// <summary>진행률 콜백.</summary>
    property OnProgress: TUploadProgressProc read FOnProgress write FOnProgress;
  end;

implementation

{$REGION 'TProgressReadStream'}
constructor TProgressReadStream.Create(const ASource: TStream;
  const AOwnsSource: Boolean; const AOnProgress: TUploadProgressProc);
begin
  inherited Create;
  FSource := ASource;
  FOwnsSource := AOwnsSource;
  FOnProgress := AOnProgress;
  FTotal := ASource.Size;
  FSent := 0;
end;

destructor TProgressReadStream.Destroy;
begin
  if FOwnsSource then
    FreeAndNil(FSource);
  inherited;
end;

function TProgressReadStream.Read(var ABuffer; ACount: Longint): Longint;
begin
  Result := FSource.Read(ABuffer, ACount);
  if (Result > 0) then
  begin
    Inc(FSent, Result);
    if Assigned(FOnProgress) then
      FOnProgress(FSent, FTotal);
  end;
end;

function TProgressReadStream.Write(const ABuffer; ACount: Longint): Longint;
begin
  raise EStreamError.Create('TProgressReadStream is read-only');
end;

function TProgressReadStream.Seek(const AOffset: Int64; AOrigin: TSeekOrigin): Int64;
begin
  Result := FSource.Seek(AOffset, AOrigin);
  FSent := Result;   // 위치 기반 진행 추적
end;
{$ENDREGION}

{$REGION 'THttpUploader'}
constructor THttpUploader.Create(const AClient: IHttpClient);
begin
  inherited Create;
  if (AClient <> nil) then
  begin
    FClient := AClient;
    FOwnsClient := False;
  end
  else
  begin
    FClient := THttpClient.Create;   // 기본 IO 스레드
    FOwnsClient := True;
  end;

  FFieldName := 'file';
  FFields := TStringList.Create;
  FHeaders := TStringList.Create;
end;

destructor THttpUploader.Destroy;
begin
  FFields.Free;
  FHeaders.Free;
  FClient := nil;   // 인터페이스 참조 해제(소유든 아니든 refcount)
  inherited;
end;

procedure THttpUploader.AddField(const AName, AValue: string);
begin
  FFields.AddPair(AName, AValue);
end;

procedure THttpUploader.AddHeader(const AName, AValue: string);
begin
  FHeaders.AddPair(AName, AValue);
end;

procedure THttpUploader.ClearFields;
begin
  FFields.Clear;
end;

procedure THttpUploader.ClearHeaders;
begin
  FHeaders.Clear;
end;

function THttpUploader.BuildHeaders: THttpHeader;
begin
  Result := THttpHeader.Create;
  for var I := 0 to FHeaders.Count - 1 do
    Result[FHeaders.Names[I]] := FHeaders.ValueFromIndex[I];
end;

function THttpUploader.OpenSource(const AFilePath: string; out ASize: Int64): TStream;
var
  LFile: TFileStream;
begin
  LFile := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyWrite);
  ASize := LFile.Size;
  if Assigned(FOnProgress) then
    Result := TProgressReadStream.Create(LFile, True, FOnProgress)
  else
    Result := LFile;
end;

procedure THttpUploader.DoMultipart(const AUrl, AFilePath, AMethod: string;
  const ACallback: TUploadCompleteProc);
var
  LForm: THttpMultiPartFormData;
  LHeaders: THttpHeader;
  LSource: TStream;
  LSize: Int64;
begin
  LForm := THttpMultiPartFormData.Create;
  LHeaders := BuildHeaders;
  try
    for var I := 0 to FFields.Count - 1 do
      LForm.AddField(FFields.Names[I], FFields.ValueFromIndex[I]);

    LSource := OpenSource(AFilePath, LSize);
    LForm.AddFile(FFieldName, ExtractFileName(AFilePath), LSource, True);  // 폼이 스트림 소유
  except
    LForm.Free;
    LHeaders.Free;
    raise;
  end;

  // DoRequest 가 동기 예외를 던지면 콜백이 호출되지 않아 LForm/LHeaders 누수.
  // try/except 로 보호하여 즉시 정리 후 예외 재전파.
  try
    FClient.DoRequest(AMethod, AUrl, LHeaders, LForm, nil, nil,
      procedure(const AResponse: IHttpClientResponse)
      begin
        try
          if Assigned(ACallback) then
            ACallback(AResponse);
        finally
          LForm.Free;       // 필드 + 파일 스트림(소유) 해제
          LHeaders.Free;
        end;
      end);
  except
    LForm.Free;
    LHeaders.Free;
    raise;
  end;
end;

procedure THttpUploader.DoRaw(const AUrl, AFilePath, AMethod: string;
  const ACallback: TUploadCompleteProc);
var
  LHeaders: THttpHeader;
  LSource: TStream;
  LSize: Int64;
begin
  LHeaders := BuildHeaders;
  try
    if (LHeaders[HEADER_CONTENT_TYPE] = '') then
      LHeaders[HEADER_CONTENT_TYPE] := THttpUtils.GetFileMIMEType(AFilePath);
    LSource := OpenSource(AFilePath, LSize);
  except
    LHeaders.Free;
    raise;
  end;

  // DoRequest 동기 예외 가드.
  try
    FClient.DoRequest(AMethod, AUrl, LHeaders, LSource, nil, nil,
      procedure(const AResponse: IHttpClientResponse)
      begin
        try
          if Assigned(ACallback) then
            ACallback(AResponse);
        finally
          LSource.Free;     // 파일 스트림(또는 progress 래퍼+파일) 해제
          LHeaders.Free;
        end;
      end);
  except
    LSource.Free;
    LHeaders.Free;
    raise;
  end;
end;

// 비동기 요청을 TEvent 로 동기화(클라이언트 Timeout 이 콜백 1회를 보장)
function _AwaitUpload(const AInvoke: TProc<TUploadCompleteProc>): IHttpClientResponse;
var
  LEvent: TEvent;
  LResponse: IHttpClientResponse;
begin
  LEvent := TEvent.Create(nil, True, False, '');
  try
    AInvoke(
      procedure(const AResponse: IHttpClientResponse)
      begin
        LResponse := AResponse;
        LEvent.SetEvent;
      end);
    LEvent.WaitFor;
    Result := LResponse;
  finally
    LEvent.Free;
  end;
end;

function THttpUploader.Upload(const AUrl, AFilePath, AMethod: string): IHttpClientResponse;
begin
  Result := _AwaitUpload(
    procedure(ACb: TUploadCompleteProc)
    begin
      DoMultipart(AUrl, AFilePath, AMethod, ACb);
    end);
end;

function THttpUploader.UploadRaw(const AUrl, AFilePath, AMethod: string): IHttpClientResponse;
begin
  Result := _AwaitUpload(
    procedure(ACb: TUploadCompleteProc)
    begin
      DoRaw(AUrl, AFilePath, AMethod, ACb);
    end);
end;

procedure THttpUploader.UploadAsync(const AUrl, AFilePath: string;
  const ACallback: TUploadCompleteProc; const AMethod: string);
begin
  DoMultipart(AUrl, AFilePath, AMethod, ACallback);
end;

procedure THttpUploader.UploadRawAsync(const AUrl, AFilePath: string;
  const ACallback: TUploadCompleteProc; const AMethod: string);
begin
  DoRaw(AUrl, AFilePath, AMethod, ACallback);
end;
{$ENDREGION}

end.
