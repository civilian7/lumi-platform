/// <summary>
///   MySQL/MariaDB 공통 타입 및 레코드.
/// </summary>
unit Data.Sql.MySQL.Types;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>
  ///   MySQL 연결 파라미터
  /// </summary>
  TMySQLConnectionParams = record
    Database: string;
    Host: string;
    Password: string;
    Port: Integer;
    UseSSL: Boolean;
    User: string;
  end;

  /// <summary>
  ///   MySQL 에러 예외
  /// </summary>
  EMySQLError = class(Exception)
  private
    FErrorCode: Integer;
  public
    constructor Create(AErrorCode: Integer; const AMessage: string);

    /// <summary>예외 생성 시 전달된 MySQL 작업 결과 코드 또는 컴포넌트 오류 코드를 반환한다.</summary>
    property ErrorCode: Integer read FErrorCode;
  end;

/// <summary>
///   MySQL 연결 URI를 생성합니다 (password 포함).
/// </summary>
/// <param name="AParams">
///   연결 파라미터
/// </param>
/// <returns>
///   mysql://user:password@host:port/dbname?ssl=1 형식 URI
/// </returns>
/// <remarks>
///   User/Password 만 퍼센트 인코딩됩니다. Host/Database 는 인코딩하지 않으므로
///   URI 구분자 문자(':', '/', '?', '@')를 포함하면 ParseMySQLURI 가 오인할 수 있습니다.
///   해당 문자를 포함한 Host/Database 명은 호출부에서 사용하지 않도록 주의하십시오.
/// </remarks>
function BuildMySQLURI(const AParams: TMySQLConnectionParams): string; overload;

/// <summary>
///   MySQL 연결 URI를 생성합니다 (password 미포함, 표시용).
/// </summary>
/// <param name="AHost">
///   호스트명
/// </param>
/// <param name="APort">
///   포트 번호
/// </param>
/// <param name="AUser">
///   사용자명
/// </param>
/// <param name="ADatabase">
///   데이터베이스명
/// </param>
/// <returns>
///   mysql://user@host:port/dbname 형식 URI
/// </returns>
function BuildMySQLURI(const AHost: string; APort: Integer; const AUser, ADatabase: string): string; overload;

/// <summary>
///   MySQL URI를 파싱합니다.
/// </summary>
/// <param name="AURI">
///   mysql://user[:password]@host:port/dbname?ssl=1 형식 URI
/// </param>
/// <param name="AParams">
///   파싱 결과 (출력)
/// </param>
/// <returns>
///   파싱 성공 여부
/// </returns>
function ParseMySQLURI(const AURI: string; out AParams: TMySQLConnectionParams): Boolean;

/// <summary>
///   URI에 password를 삽입합니다.
/// </summary>
/// <param name="AURI">
///   password 없는 URI
/// </param>
/// <param name="APassword">
///   삽입할 password
/// </param>
/// <returns>
///   password가 포함된 URI
/// </returns>
function InsertPasswordToMySQLURI(const AURI, APassword: string): string;

implementation

{$REGION 'uses'}
uses
  System.Character;
{$ENDREGION}

{ EMySQLError }

constructor EMySQLError.Create(AErrorCode: Integer; const AMessage: string);
begin
  inherited Create(AMessage);

  FErrorCode := AErrorCode;
end;

{ URL 인코딩 헬퍼 }

function URIEncodeComponent(const AStr: string): string;
begin
  var LSB := TStringBuilder.Create(AStr.Length * 2);
  try
    var I := 1;
    while I <= AStr.Length do
    begin
      var C := AStr[I];
      if CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.', '~']) then
      begin
        LSB.Append(C);
        Inc(I);
      end
      else
      begin
        { 비BMP code point 은 UTF-16 서로게이트 쌍(2 유닛)으로 표현된다. 유닛을 하나씩
          인코딩하면 단독 서로게이트가 되어 UTF-8 변환이 손상되므로(U+FFFD 대체),
          쌍을 하나의 문자열로 묶어 함께 인코딩해 올바른 4바이트 시퀀스를 만든다. }
        var LUnit: string;
        if C.IsHighSurrogate and (I < AStr.Length) and AStr[I + 1].IsLowSurrogate then
        begin
          LUnit := C + AStr[I + 1];
          Inc(I, 2);
        end
        else
        begin
          LUnit := C;
          Inc(I);
        end;

        var LBytes := TEncoding.UTF8.GetBytes(LUnit);
        for var B in LBytes do
          LSB.AppendFormat('%%%2.2X', [B]);
      end;
    end;

    Result := LSB.ToString;
  finally
    LSB.Free;
  end;
end;

function URIDecodeComponent(const AStr: string): string;
var
  LBytes: TBytes;
  LByteCount: Integer;
begin
  var LSB := TStringBuilder.Create(AStr.Length);
  try
    // '%XX' 로 인코딩된 바이트는 UTF-8 멀티바이트 시퀀스일 수 있으므로
    // 즉시 Chr 로 문자화하지 않고 바이트 버퍼에 누적한 뒤, 비퍼센트 구간
    // 경계에서 UTF8.GetString 으로 한 번에 디코딩한다.
    SetLength(LBytes, AStr.Length);
    LByteCount := 0;
    var I := 1;
    while I <= AStr.Length do
    begin
      if (AStr[I] = '%') and (I + 2 <= AStr.Length) then
      begin
        var LHex := '$' + AStr[I + 1] + AStr[I + 2];
        var LVal := StrToIntDef(LHex, -1);
        if LVal >= 0 then
        begin
          LBytes[LByteCount] := Byte(LVal);
          Inc(LByteCount);
          Inc(I, 3);
          Continue;
        end;
      end;

      // 일반 문자를 만나면 누적된 바이트 버퍼를 먼저 flush 한 뒤 문자 추가
      if LByteCount > 0 then
      begin
        LSB.Append(TEncoding.UTF8.GetString(LBytes, 0, LByteCount));
        LByteCount := 0;
      end;

      LSB.Append(AStr[I]);
      Inc(I);
    end;

    // 루프 종료 시 남은 바이트 버퍼 flush
    if LByteCount > 0 then
    begin
      LSB.Append(TEncoding.UTF8.GetString(LBytes, 0, LByteCount));
    end;

    Result := LSB.ToString;
  finally
    LSB.Free;
  end;
end;

{ URI 함수 }

function BuildMySQLURI(const AParams: TMySQLConnectionParams): string;
begin
  var LURI := 'mysql://' + URIEncodeComponent(AParams.User);
  if AParams.Password <> '' then
    LURI := LURI + ':' + URIEncodeComponent(AParams.Password);

  LURI := LURI + '@' + AParams.Host + ':' + IntToStr(AParams.Port) + '/' + AParams.Database;
  if AParams.UseSSL then
    LURI := LURI + '?ssl=1';

  Result := LURI;
end;

function BuildMySQLURI(const AHost: string; APort: Integer; const AUser, ADatabase: string): string;
begin
  Result := Format('mysql://%s@%s:%d/%s', [URIEncodeComponent(AUser), AHost, APort, ADatabase]);
end;

function ParseMySQLURI(const AURI: string; out AParams: TMySQLConnectionParams): Boolean;
var
  LWork, LUserPart, LHostPort, LHost: string;
  LAtPos, LSlashPos, LColonPos: Integer;
begin
  AParams := Default(TMySQLConnectionParams);
  AParams.Port := 3306;
  Result := False;

  { mysql:// 접두어 제거 }
  if not AURI.StartsWith('mysql://', True) then
    Exit;

  LWork := AURI.Substring(8); { 'mysql://' 이후 }

  { user[:password]@host:port/dbname 파싱 }
  LAtPos := LWork.IndexOf('@');
  if LAtPos < 0 then
    Exit;

  LUserPart := LWork.Substring(0, LAtPos);
  LWork := LWork.Substring(LAtPos + 1);

  { user:password 분리 }
  LColonPos := LUserPart.IndexOf(':');
  if LColonPos >= 0 then
  begin
    AParams.User := URIDecodeComponent(LUserPart.Substring(0, LColonPos));
    AParams.Password := URIDecodeComponent(LUserPart.Substring(LColonPos + 1));
  end
  else
    AParams.User := URIDecodeComponent(LUserPart);

  { host:port/dbname?ssl=1 }
  LSlashPos := LWork.IndexOf('/');
  if LSlashPos < 0 then
  begin
    LHostPort := LWork;
    AParams.Database := '';
  end
  else
  begin
    LHostPort := LWork.Substring(0, LSlashPos);
    AParams.Database := LWork.Substring(LSlashPos + 1);
  end;

  { ?ssl=1 쿼리 파라미터 }
  var LQPos := AParams.Database.IndexOf('?');
  if LQPos >= 0 then
  begin
    var LQuery := AParams.Database.Substring(LQPos + 1);
    AParams.Database := AParams.Database.Substring(0, LQPos);
    AParams.UseSSL := LQuery.Contains('ssl=1');
  end;

  { host:port }
  LColonPos := LHostPort.IndexOf(':');
  if LColonPos < 0 then
    LHost := LHostPort
  else
  begin
    LHost := LHostPort.Substring(0, LColonPos);
    AParams.Port := StrToIntDef(LHostPort.Substring(LColonPos + 1), 3306);
  end;

  AParams.Host := LHost;
  Result := (AParams.Host <> '') and (AParams.User <> '');
end;

function InsertPasswordToMySQLURI(const AURI, APassword: string): string;
begin
  // 전체 분해/재조립은 Host/Database 등 다른 필드를 변형시킬 수 있으므로
  // 원본 문자열에서 '@' 앞 user[:password] 구간만 직접 치환한다.
  if not AURI.StartsWith('mysql://', True) then
  begin
    Exit(AURI);
  end;

  // 'mysql://' 이후, '@' 까지가 user[:password] 구간
  var LAtPos := AURI.IndexOf('@', 8);
  if LAtPos < 0 then
  begin
    Exit(AURI);
  end;

  // user 구간(인코딩된 사용자명)은 그대로 보존하고 password 만 교체한다.
  var LUserPart := AURI.Substring(8, LAtPos - 8);
  var LColonPos := LUserPart.IndexOf(':');
  var LUser: string;
  if LColonPos >= 0 then
  begin
    LUser := LUserPart.Substring(0, LColonPos);
  end
  else
  begin
    LUser := LUserPart;
  end;

  // 'mysql://' + user + ':' + 인코딩된 password + '@' + 나머지(host:port/db?...)
  Result := 'mysql://' + LUser + ':' + URIEncodeComponent(APassword) + AURI.Substring(LAtPos);
end;

end.
