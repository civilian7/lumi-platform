/// <summary>
///   HTTP 서버 인증 — Basic, Bearer, API Key
/// </summary>
unit SCHttpServer.Auth;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.NetEncoding,
  SCHttpServer;
{$ENDREGION}

type
  /// <summary>
  ///   자격 증명 검증 콜백
  /// </summary>
  TSCCredentialValidator = reference to function(
    const AUser, APass: string): Boolean;

  /// <summary>
  ///   토큰 검증 콜백
  /// </summary>
  TSCTokenValidator = reference to function(
    const AToken: string): TSCAuthResult;

  /// <summary>
  ///   API Key 소스
  /// </summary>
  TSCApiKeySource = (aksHeader, aksQuery, aksBoth);

  /// <summary>
  ///   Basic Auth 인증
  /// </summary>
  TSCBasicAuth = class(TInterfacedObject, ISCAuth)
  private
    FValidator: TSCCredentialValidator;
    FFixedUser: string;
    FFixedPass: string;
    FUseFixed: Boolean;
  public
    /// <summary>
    ///   콜백 기반 검증
    /// </summary>
    constructor Create(AValidator: TSCCredentialValidator); overload;
    /// <summary>
    ///   고정 자격 증명
    /// </summary>
    constructor Create(const AUser, APass: string); overload;
    /// <summary>Basic 자격 증명을 검사한다. 고정 계정 또는 콜백으로 확인한다.</summary>
    function Authenticate(const AReq: TSCHttpRequest): TSCAuthResult;
  end;

  /// <summary>
  ///   Bearer Token 인증
  /// </summary>
  TSCBearerAuth = class(TInterfacedObject, ISCAuth)
  private
    FFixedToken: string;
    FValidator: TSCTokenValidator;
    FUseFixed: Boolean;
  public
    /// <summary>
    ///   고정 토큰
    /// </summary>
    constructor Create(const AToken: string); overload;
    /// <summary>
    ///   콜백 기반 검증
    /// </summary>
    constructor Create(AValidator: TSCTokenValidator); overload;
    /// <summary>Bearer 토큰을 검사한다. 고정 토큰 또는 콜백으로 확인한다.</summary>
    function Authenticate(const AReq: TSCHttpRequest): TSCAuthResult;
  end;

  /// <summary>
  ///   API Key 인증 (헤더 또는 쿼리)
  /// </summary>
  TSCApiKeyAuth = class(TInterfacedObject, ISCAuth)
  private
    FKeyName: string;
    FKeyValue: string;
    FSource: TSCApiKeySource;
  public
    /// <param name="AKeyName">
    ///   헤더명 또는 쿼리 파라미터명 (예: 'X-API-Key')
    /// </param>
    /// <param name="AKeyValue">
    ///   기대하는 키 값
    /// </param>
    constructor Create(const AKeyName, AKeyValue: string;
      ASource: TSCApiKeySource = aksHeader);
    /// <summary>API 키를 헤더 또는 쿼리에서 찾아 기대 값과 비교한다.</summary>
    function Authenticate(const AReq: TSCHttpRequest): TSCAuthResult;
  end;

/// <summary>
///   Authorization 헤더에서 Bearer 토큰 추출
/// </summary>
function ExtractBearerToken(const AHeaders: string): string;

/// <summary>
///   Authorization 헤더에서 Basic 자격 증명 추출
/// </summary>
function ExtractBasicCredentials(const AHeaders: string;
  out AUser, APass: string): Boolean;

/// <summary>
///   쿼리 스트링에서 파라미터 값 추출
/// </summary>
function ExtractQueryParam(const AQuery, AName: string): string;

/// <summary>
///   헤더에서 특정 값 추출
/// </summary>
function ExtractHeader(const AHeaders, AName: string): string;

implementation

{$REGION 'uses'}
uses
  SCUtils;
{$ENDREGION}

{ Helpers }

function ExtractHeader(const AHeaders, AName: string): string;
begin
  Result := '';
  var LLines := AHeaders.Split([#13#10]);
  var LSearch := AName.ToLower + ':';
  for var LLine in LLines do
  begin
    if LLine.ToLower.StartsWith(LSearch) then
    begin
      Result := LLine.Substring(Length(LSearch)).Trim;
      Exit;
    end;
  end;
end;

function ExtractBearerToken(const AHeaders: string): string;
begin
  var LAuth := ExtractHeader(AHeaders, 'Authorization');
  if LAuth.StartsWith('Bearer ', True) then
    Result := LAuth.Substring(7).Trim
  else
    Result := '';
end;

function ExtractBasicCredentials(const AHeaders: string;
  out AUser, APass: string): Boolean;
begin
  AUser := '';
  APass := '';
  var LAuth := ExtractHeader(AHeaders, 'Authorization');
  if not LAuth.StartsWith('Basic ', True) then
    Exit(False);

  try
    var LDecoded := TNetEncoding.Base64.Decode(LAuth.Substring(6).Trim);
    var LPos := LDecoded.IndexOf(':');
    if LPos < 0 then
    begin
      Exit(False);
    end;

    AUser := LDecoded.Substring(0, LPos);
    APass := LDecoded.Substring(LPos + 1);
    Result := True;
  except
    on E: Exception do
    begin
      ODS('[Auth] ExtractBasicCredentials error: %s', [E.Message]);
      Result := False;
    end;
  end;
end;

function ExtractQueryParam(const AQuery, AName: string): string;
begin
  Result := '';
  if AQuery = '' then
  begin
    Exit;
  end;

  var LPairs := AQuery.Split(['&']);
  for var LPair in LPairs do
  begin
    var LPos := LPair.IndexOf('=');
    if LPos > 0 then
    begin
      if TNetEncoding.URL.Decode(LPair.Substring(0, LPos)) = AName then
      begin
        Result := TNetEncoding.URL.Decode(LPair.Substring(LPos + 1));
        Exit;
      end;
    end;
  end;
end;

{ TSCBasicAuth }

{$REGION 'TSCBasicAuth'}
constructor TSCBasicAuth.Create(AValidator: TSCCredentialValidator);
begin
  inherited Create;
  FValidator := AValidator;
  FUseFixed := False;
end;

constructor TSCBasicAuth.Create(const AUser, APass: string);
begin
  inherited Create;
  FFixedUser := AUser;
  FFixedPass := APass;
  FUseFixed := True;
end;

function TSCBasicAuth.Authenticate(const AReq: TSCHttpRequest): TSCAuthResult;
begin
  Result.Authenticated := False;
  Result.Claims := nil;

  var LUser, LPass: string;
  if not ExtractBasicCredentials(AReq.Headers, LUser, LPass) then
  begin
    Result.ErrorMessage := 'Missing or invalid Basic credentials';
    Exit;
  end;

  if FUseFixed then
  begin
    if (LUser = FFixedUser) and (LPass = FFixedPass) then
    begin
      Result.Authenticated := True;
      Result.UserId := LUser;
    end
    else
      Result.ErrorMessage := 'Invalid credentials';
  end
  else
  begin
    if FValidator(LUser, LPass) then
    begin
      Result.Authenticated := True;
      Result.UserId := LUser;
    end
    else
      Result.ErrorMessage := 'Invalid credentials';
  end;
end;

{ TSCBearerAuth }

{$ENDREGION}

{$REGION 'TSCBearerAuth'}
constructor TSCBearerAuth.Create(const AToken: string);
begin
  inherited Create;
  FFixedToken := AToken;
  FUseFixed := True;
end;

constructor TSCBearerAuth.Create(AValidator: TSCTokenValidator);
begin
  inherited Create;
  FValidator := AValidator;
  FUseFixed := False;
end;

function TSCBearerAuth.Authenticate(const AReq: TSCHttpRequest): TSCAuthResult;
begin
  Result.Authenticated := False;
  Result.Claims := nil;

  var LToken := ExtractBearerToken(AReq.Headers);
  if LToken = '' then
  begin
    Result.ErrorMessage := 'Missing Bearer token';
    Exit;
  end;

  if FUseFixed then
  begin
    if LToken = FFixedToken then
    begin
      Result.Authenticated := True;
      Result.UserId := 'bearer';
    end
    else
      Result.ErrorMessage := 'Invalid token';
  end
  else
    Result := FValidator(LToken);
end;

{ TSCApiKeyAuth }

{$ENDREGION}

{$REGION 'TSCApiKeyAuth'}
constructor TSCApiKeyAuth.Create(const AKeyName, AKeyValue: string;
  ASource: TSCApiKeySource);
begin
  inherited Create;
  FKeyName := AKeyName;
  FKeyValue := AKeyValue;
  FSource := ASource;
end;

function TSCApiKeyAuth.Authenticate(const AReq: TSCHttpRequest): TSCAuthResult;
begin
  Result.Authenticated := False;
  Result.Claims := nil;

  var LValue := '';

  case FSource of
    aksHeader:
      LValue := ExtractHeader(AReq.Headers, FKeyName);
    aksQuery:
      LValue := ExtractQueryParam(AReq.Query, FKeyName);
    aksBoth:
    begin
      LValue := ExtractHeader(AReq.Headers, FKeyName);
      if LValue = '' then
        LValue := ExtractQueryParam(AReq.Query, FKeyName);
    end;
  end;

  if LValue = '' then
  begin
    Result.ErrorMessage := 'Missing API key';
    Exit;
  end;

  if LValue = FKeyValue then
  begin
    Result.Authenticated := True;
    Result.UserId := 'apikey';
  end
  else
    Result.ErrorMessage := 'Invalid API key';
end;

{$ENDREGION}

end.
