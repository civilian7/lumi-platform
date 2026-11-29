/// <summary>
///   배포 매니페스트(<c>sc-manifest/1</c>)와 서명 봉투 — 무엇을 어떤 버전으로 깔아야 하는지, 그리고 그것이 배포 서버가
///   서명한 것인지.
/// </summary>
/// <remarks>
///   설계: lumiworks docs/design/framework-design.md §4.5·§4.5.1(버전·배포 서버).
///   <list type="bullet">
///     <item>매니페스트 = 구성요소(<c>core</c>·업무 BPL·웹 번들·메인 UI 변형·런처) 목록. 구성요소마다 버전, 파일(경로·SHA-256·크기),
///       업무 BPL 이면 빌드 기준 코어 버전(<c>requiresCore</c>)과 interface 해시.</item>
///     <item>주의: 서명은 <b>원문 바이트</b>에 한다 — 봉투 <c>{"payload": base64(매니페스트 UTF-8), "sig": base64, "keyId"}</c>.
///       JSON 정규화(키 순서·공백)에 기대지 않으므로 서버·클라이언트 구현이 달라도 검증이 깨지지 않는다.</item>
///     <item>서명은 Ed25519(<c>TSCCrypt.Sign/Verify</c>, sc_crypt.dll). 클라이언트는 공개키를 <b>고정</b>해 둔다(키 ID → 공개키).</item>
///     <item>업무 화면 패키지 칸(<c>screens</c>·<c>api</c>·<c>requires</c>·<c>mandatory</c>·<c>minVersion</c>)은 고르는 칸이다. 비어 있으면
///       쓰지 않는다 — 그래서 칸이 없던 매니페스트는 읽고 다시 써도 바이트가 같고 ETag 가 그대로다.</item>
///   </list>
/// </remarks>
unit SCUpdate.Manifest;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  SCJson;
{$ENDREGION}

type
  /// <summary>매니페스트 읽기·형식 오류 예외.</summary>
  EUpdateManifestError = class(Exception);

const
  /// <summary>코어 — 시작할 때만 바꾼다.</summary>
  SC_KIND_CORE = 'core';
  /// <summary>업무 화면 BPL — 실행 중에 바꿀 수 있다.</summary>
  SC_KIND_BIZ = 'biz';
  /// <summary>업무 공용 BPL(다른 업무 BPL 이 requires) — 시작할 때만 바꾼다.</summary>
  SC_KIND_BIZ_LIB = 'biz-lib';
  /// <summary>셸 확장 BPL — 실행 중에 바꿀 수 있다.</summary>
  SC_KIND_ADDON = 'addon';

type
  /// <summary>화면 고유 권한 하나(<c>approve</c> …).</summary>
  TSCUpdateScreenAction = record
    /// <summary>권한 키.</summary>
    Key: string;
    /// <summary>표시 이름.</summary>
    Title: string;
  end;

  /// <summary>구성요소가 내놓는 화면 하나.</summary>
  TSCUpdateScreen = record
    /// <summary>화면 코드(대문자로 정규화한 값).</summary>
    Code: string;
    /// <summary>표시 이름.</summary>
    Title: string;
    /// <summary>화면 고유 권한.</summary>
    Actions: TArray<TSCUpdateScreenAction>;
    /// <summary>웹 화면 정의의 JSON 원문(객체 또는 문자열). 네이티브 화면이면 빈다.</summary>
    Web: string;
  end;

  /// <summary>구성요소에 속한 파일 하나.</summary>
  TSCUpdateFile = record
    /// <summary>구성요소 폴더 안의 상대 경로(<c>FBCore.bpl</c>, <c>web/app.js</c> …). 「..」 금지.</summary>
    Path: string;
    /// <summary>소문자 hex SHA-256.</summary>
    Sha256: string;
    Size: Int64;
  end;

  /// <summary>매니페스트의 구성요소 하나(코어·업무 BPL·웹·셸 UI·런처).</summary>
  TSCUpdateComponent = record
    /// <summary>구성요소 ID(<c>core</c>, <c>HIS.OR.Order</c>, <c>web.or</c>, <c>shellui.snuh</c>, <c>launcher</c> …).</summary>
    Id: string;
    Version: string;
    /// <summary><c>core</c>·<c>biz</c>·<c>biz-lib</c>·<c>addon</c>·<c>web</c>·<c>shellui</c>·<c>launcher</c>.</summary>
    Kind: string;
    /// <summary>업무 BPL 이 빌드될 때의 코어 버전. 비면 검사하지 않는다.</summary>
    RequiresCore: string;
    InterfaceHash: string;
    Files: TArray<TSCUpdateFile>;
    /// <summary>내놓는 화면.</summary>
    Screens: TArray<TSCUpdateScreen>;
    /// <summary>요구하는 셸 API 판(<c>SC_SHELL_API_VERSION</c>). 0 이면 검사하지 않는다.</summary>
    Api: Integer;
    /// <summary>먼저 실려 있어야 하는 구성요소 ID.</summary>
    Requires: TArray<string>;
    /// <summary>이 판으로 바꾸기 전에는 열지 않는다.</summary>
    Mandatory: Boolean;
    /// <summary>이보다 낮은 설치본으로는 열지 않는다. 비면 검사하지 않는다.</summary>
    MinVersion: string;
    /// <summary>실행 중에 내리고 새 판을 실을 수 있는 종류인가(<c>biz</c>·<c>addon</c>).</summary>
    function  IsLiveReplaceable: Boolean;
    /// <summary>그 화면 코드를 내놓는가(대소문자 무시).</summary>
    function  HasScreen(const ACode: string): Boolean;
    /// <summary>내놓는 화면 코드들.</summary>
    function  ScreenCodes: TArray<string>;
  end;

  /// <summary>배포 매니페스트 본문. 구성요소 목록과 채널·사이트·발행 시각을 든다.</summary>
  TSCUpdateManifest = class
  strict private
    FChannel: string;
    FComponents: TList<TSCUpdateComponent>;
    FIssuedAt: string;
    FSite: string;
    class procedure ParseShellFields(const AObj: TJsonObject; var AComponent: TSCUpdateComponent); static;
    class procedure WriteShellFields(const AObj: TJsonObject; const AComponent: TSCUpdateComponent); static;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>매니페스트 JSON 을 읽는다. 형식이 틀리면 <c>EUpdateManifestError</c>.</summary>
    class function Parse(const AJson: string): TSCUpdateManifest; static;
    /// <summary><c>sc-manifest/1</c> 형식 JSON 문자열을 만든다.</summary>
    function  ToJson: string;
    /// <summary>구성요소를 목록 끝에 추가한다. ID 중복은 검사하지 않는다.</summary>
    procedure Add(const AComponent: TSCUpdateComponent);
    /// <summary>ID 로 구성요소를 찾는다(대소문자 무시). 있으면 True.</summary>
    function  TryFind(const AId: string; out AComponent: TSCUpdateComponent): Boolean;
    /// <summary>구성요소 목록의 복사본을 돌려준다.</summary>
    function  Components: TArray<TSCUpdateComponent>;
    /// <summary>배포 채널 이름.</summary>
    property Channel: string read FChannel write FChannel;
    /// <summary>배포 사이트 이름.</summary>
    property Site: string read FSite write FSite;
    /// <summary>발행 시각 문자열. 파싱하지 않고 그대로 보관한다.</summary>
    property IssuedAt: string read FIssuedAt write FIssuedAt;
  end;

  /// <summary>서명 봉투 만들기·검증.</summary>
  TSCManifestSigner = class sealed
  public
    /// <summary>매니페스트 JSON 을 서명해 봉투 JSON 을 돌려준다(배포 서버·시험용).</summary>
    class function Sign(const AManifestJson: string; const APrivateKey: TBytes; const AKeyId: string): string; static;
    /// <summary>
    ///   봉투를 검증하고 매니페스트 JSON 을 돌려준다. 키 ID 가 고정 목록에 없거나 서명이 틀리면 False(<c>AError</c>).
    /// </summary>
    class function Verify(const AEnvelopeJson: string; const ATrustedKeys: TDictionary<string, TBytes>;
      out AManifestJson, AError: string): Boolean; static;
  end;

/// <summary>상대 경로가 안전한가(절대 경로·드라이브·「..」·빈 조각 금지).</summary>
function SCUpdateSafeRelPath(const APath: string): Boolean;

/// <summary>
///   점으로 나눈 판을 견준다(<c>1.10</c> &gt; <c>1.9</c>). 조각이 숫자가 아니면 그 조각은 글자로 견준다. 빈 쪽이 작다.
/// </summary>
/// <returns>A 가 작으면 음수, 같으면 0, 크면 양수.</returns>
function SCCompareVersions(const A, B: string): Integer;

/// <summary>화면 코드 정규화(대문자) — 권한표·화면 레지스트리와 같은 규칙.</summary>
function SCUpdateNormCode(const ACode: string): string;

/// <summary>
///   개발자 우회(환경 변수 <c>SC_DEV=1</c>)가 켜졌는가. 주의: <c>DEBUG</c> 로 지은 것에서만 볼 수 있다 —
///   Release 판은 환경 변수가 있어도 False 라 배포본에서 업데이트·서명 검사를 끌 수 없다.
/// </summary>
function SCUpdateDeveloperMode: Boolean;

resourcestring
  SUpdateManifestText1 = '지원하지 않는 스키마: %s';
  SUpdateManifestText2 = '구성요소에 id·version 이 없다';
  SUpdateManifestText3 = '구성요소 id 중복: %s';
  SUpdateManifestText4 = '안전하지 않은 파일 경로: %s (%s)';
  SUpdateManifestText5 = 'SHA-256 형식이 아니다: %s (%s)';
  SUpdateManifestText6 = '화면 코드 %s 를 두 구성요소가 내놓는다: %s, %s';
  SUpdateManifestText7 = 'requires 에 빈 ID 가 있다 (%s)';
  SUpdateManifestText8 = '화면에 code 가 없다 (%s)';
  SUpdateManifestText9 = '화면 코드 중복: %s (%s)';
  SUpdateManifestError = 'base64 형식이 아니다';

implementation

{$REGION 'uses'}
uses
  System.NetEncoding,
  SCCrypt,
  SCLang;
{$ENDREGION}

resourcestring
  SUpdateManifest_01 = '매니페스트 JSON 이 아니다: ';
  SUpdateManifest_02 = '매니페스트가 객체가 아니다';
  SUpdateManifest_03 = '봉투 JSON 이 아니다';
  SUpdateManifest_04 = '봉투가 객체가 아니다';
  SUpdateManifest_05 = '신뢰하지 않는 서명 키: %s';
  SUpdateManifest_06 = '서명이 맞지 않는다(변조 또는 다른 키)';

function SCUpdateNormCode(const ACode: string): string;
begin
  Result := UpperCase(ACode.Trim);
end;

function SCUpdateDeveloperMode: Boolean;
begin
  {$IFDEF DEBUG}
  Result := GetEnvironmentVariable('SC_DEV') = '1';
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function SCCompareVersions(const A, B: string): Integer;
begin
  var LA := A.Trim.Split(['.']);
  var LB := B.Trim.Split(['.']);
  if A.Trim = '' then
    LA := nil;
  if B.Trim = '' then
    LB := nil;
  var N := Length(LA);
  if Length(LB) > N then
    N := Length(LB);
  for var I := 0 to N - 1 do
  begin
    if I >= Length(LA) then
      Exit(-1);
    if I >= Length(LB) then
      Exit(1);
    var NA, NB: Int64;
    if TryStrToInt64(LA[I], NA) and TryStrToInt64(LB[I], NB) then
    begin
      if NA < NB then
        Exit(-1);
      if NA > NB then
        Exit(1);
    end
    else
    begin
      Result := CompareText(LA[I], LB[I]);
      if Result <> 0 then
        Exit;
    end;
  end;
  Result := 0;
end;

{ TSCUpdateComponent }

function TSCUpdateComponent.IsLiveReplaceable: Boolean;
begin
  Result := SameText(Kind, SC_KIND_BIZ) or SameText(Kind, SC_KIND_ADDON);
end;

function TSCUpdateComponent.HasScreen(const ACode: string): Boolean;
begin
  var LCode := SCUpdateNormCode(ACode);
  for var S in Screens do
    if S.Code = LCode then
      Exit(True);
  Result := False;
end;

function TSCUpdateComponent.ScreenCodes: TArray<string>;
begin
  SetLength(Result, Length(Screens));
  for var I := 0 to High(Screens) do
    Result[I] := Screens[I].Code;
end;

function SCUpdateSafeRelPath(const APath: string): Boolean;
begin
  Result := False;
  var P := APath.Replace('\', '/');
  if (P = '') or P.StartsWith('/') or (Pos(':', P) > 0) then
    Exit;
  for var LPart in P.Split(['/']) do
    if (LPart = '') or (LPart = '.') or (LPart = '..') then
      Exit;
  Result := True;
end;

{ TSCUpdateManifest }

constructor TSCUpdateManifest.Create;
begin
  inherited Create;
  FComponents := TList<TSCUpdateComponent>.Create;
end;

destructor TSCUpdateManifest.Destroy;
begin
  FComponents.Free;
  inherited;
end;

procedure TSCUpdateManifest.Add(const AComponent: TSCUpdateComponent);
begin
  FComponents.Add(AComponent);
end;

function TSCUpdateManifest.Components: TArray<TSCUpdateComponent>;
begin
  Result := FComponents.ToArray;
end;

function TSCUpdateManifest.TryFind(const AId: string; out AComponent: TSCUpdateComponent): Boolean;
begin
  for var C in FComponents do
    if SameText(C.Id, AId) then
    begin
      AComponent := C;
      Exit(True);
    end;
  Result := False;
end;

class function TSCUpdateManifest.Parse(const AJson: string): TSCUpdateManifest;
var
  LRoot: TJsonBaseObject;
begin
  try
    LRoot := TJsonBaseObject.Parse(AJson);
  except
    on E: Exception do
      raise EUpdateManifestError.Create(SRes(@SUpdateManifest_01) + E.Message);
  end;
  try
    if not (LRoot is TJsonObject) then
      raise EUpdateManifestError.Create(SRes(@SUpdateManifest_02));
    var O := TJsonObject(LRoot);
    if O.S['schema'] <> 'sc-manifest/1' then
      raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText1), [O.S['schema']]);
    Result := TSCUpdateManifest.Create;
    try
      Result.Channel := O.S['channel'];
      Result.Site := O.S['site'];
      Result.IssuedAt := O.S['issuedAt'];
      var LIds := TDictionary<string, Boolean>.Create;
      var LCodes := TDictionary<string, string>.Create;
      try
        for var I := 0 to O.A['components'].Count - 1 do
        begin
          var CO := O.A['components'].O[I];
          var C := Default(TSCUpdateComponent);
          C.Id := CO.S['id'];
          C.Version := CO.S['version'];
          C.Kind := CO.S['kind'];
          C.RequiresCore := CO.S['requiresCore'];
          C.InterfaceHash := CO.S['interfaceHash'];
          if (C.Id = '') or (C.Version = '') then
            raise EUpdateManifestError.Create(SRes(@SUpdateManifestText2));
          if LIds.ContainsKey(C.Id.ToLower) then
            raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText3), [C.Id]);
          LIds.Add(C.Id.ToLower, True);
          SetLength(C.Files, CO.A['files'].Count);
          for var J := 0 to CO.A['files'].Count - 1 do
          begin
            var FO := CO.A['files'].O[J];
            C.Files[J].Path := FO.S['path'];
            C.Files[J].Sha256 := FO.S['sha256'].ToLower;
            C.Files[J].Size := FO.L['size'];
            if not SCUpdateSafeRelPath(C.Files[J].Path) then
              raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText4), [C.Files[J].Path, C.Id]);
            if Length(C.Files[J].Sha256) <> 64 then
              raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText5), [C.Files[J].Path, C.Id]);
          end;
          ParseShellFields(CO, C);
          for var S in C.Screens do
          begin
            var LOwner: string;
            if LCodes.TryGetValue(S.Code, LOwner) then
              raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText6), [S.Code, LOwner, C.Id]);
            LCodes.Add(S.Code, C.Id);
          end;
          Result.Add(C);
        end;
      finally
        LCodes.Free;
        LIds.Free;
      end;
    except
      Result.Free;
      raise;
    end;
  finally
    LRoot.Free;
  end;
end;

class procedure TSCUpdateManifest.ParseShellFields(const AObj: TJsonObject; var AComponent: TSCUpdateComponent);
begin
  AComponent.Api := AObj.I['api'];
  AComponent.Mandatory := AObj.B['mandatory'];
  AComponent.MinVersion := AObj.S['minVersion'];
  if AObj.Contains('requires') then
  begin
    var LReq := AObj.A['requires'];
    SetLength(AComponent.Requires, LReq.Count);
    for var I := 0 to LReq.Count - 1 do
    begin
      AComponent.Requires[I] := LReq.S[I];
      if AComponent.Requires[I] = '' then
        raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText7), [AComponent.Id]);
    end;
  end;
  if not AObj.Contains('screens') then
    Exit;

  var LScreens := AObj.A['screens'];
  SetLength(AComponent.Screens, LScreens.Count);
  for var I := 0 to LScreens.Count - 1 do
  begin
    var SO := LScreens.O[I];
    var S := Default(TSCUpdateScreen);
    S.Code := SCUpdateNormCode(SO.S['code']);
    S.Title := SO.S['title'];
    if S.Code = '' then
      raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText8), [AComponent.Id]);
    if SO.Contains('actions') then
    begin
      var LActs := SO.A['actions'];
      SetLength(S.Actions, LActs.Count);
      for var J := 0 to LActs.Count - 1 do
      begin
        S.Actions[J].Key := LActs.O[J].S['key'];
        S.Actions[J].Title := LActs.O[J].S['title'];
      end;
    end;
    case SO.Types['web'] of
      jdtObject:
        S.Web := SO.O['web'].ToJSON(True);
      jdtString:
        S.Web := SO.S['web'];
    end;
    for var J := 0 to I - 1 do
      if AComponent.Screens[J].Code = S.Code then
        raise EUpdateManifestError.CreateFmt(SRes(@SUpdateManifestText9), [S.Code, AComponent.Id]);
    AComponent.Screens[I] := S;
  end;
end;

class procedure TSCUpdateManifest.WriteShellFields(const AObj: TJsonObject; const AComponent: TSCUpdateComponent);
begin
  if AComponent.Api <> 0 then
    AObj.I['api'] := AComponent.Api;
  if Length(AComponent.Requires) > 0 then
  begin
    var LReq := AObj.A['requires'];
    for var R in AComponent.Requires do
      LReq.Add(R);
  end;
  if AComponent.Mandatory then
    AObj.B['mandatory'] := True;
  if AComponent.MinVersion <> '' then
    AObj.S['minVersion'] := AComponent.MinVersion;
  if Length(AComponent.Screens) = 0 then
    Exit;

  var LScreens := AObj.A['screens'];
  for var S in AComponent.Screens do
  begin
    var SO := LScreens.AddObject;
    SO.S['code'] := S.Code;
    if S.Title <> '' then
      SO.S['title'] := S.Title;
    if Length(S.Actions) > 0 then
    begin
      var LActs := SO.A['actions'];
      for var LAct in S.Actions do
      begin
        var AO := LActs.AddObject;
        AO.S['key'] := LAct.Key;
        if LAct.Title <> '' then
          AO.S['title'] := LAct.Title;
      end;
    end;
    if S.Web.TrimLeft.StartsWith('{') then
      SO.O['web'] := TJsonObject.Parse(S.Web) as TJsonObject
    else if S.Web <> '' then
      SO.S['web'] := S.Web;
  end;
end;

function TSCUpdateManifest.ToJson: string;
begin
  var O := TJsonObject.Create;
  try
    O.S['schema'] := 'sc-manifest/1';
    O.S['channel'] := FChannel;
    O.S['site'] := FSite;
    O.S['issuedAt'] := FIssuedAt;
    var A := O.A['components'];
    for var C in FComponents do
    begin
      var CO := A.AddObject;
      CO.S['id'] := C.Id;
      CO.S['version'] := C.Version;
      CO.S['kind'] := C.Kind;
      if C.RequiresCore <> '' then
        CO.S['requiresCore'] := C.RequiresCore;
      if C.InterfaceHash <> '' then
        CO.S['interfaceHash'] := C.InterfaceHash;
      WriteShellFields(CO, C);
      var FA := CO.A['files'];
      for var F in C.Files do
      begin
        var FO := FA.AddObject;
        FO.S['path'] := F.Path;
        FO.S['sha256'] := F.Sha256;
        FO.L['size'] := F.Size;
      end;
    end;
    Result := O.ToJSON(True);
  finally
    O.Free;
  end;
end;

{ TSCManifestSigner }

class function TSCManifestSigner.Sign(const AManifestJson: string; const APrivateKey: TBytes; const AKeyId: string): string;
begin
  var LBytes := TEncoding.UTF8.GetBytes(AManifestJson);
  var LSig := TSCCrypt.Sign(LBytes, APrivateKey);
  var O := TJsonObject.Create;
  try
    O.S['payload'] := TNetEncoding.Base64String.EncodeBytesToString(LBytes).Replace(#13, '').Replace(#10, '');
    O.S['sig'] := TNetEncoding.Base64String.EncodeBytesToString(LSig).Replace(#13, '').Replace(#10, '');
    O.S['keyId'] := AKeyId;
    Result := O.ToJSON(True);
  finally
    O.Free;
  end;
end;

class function TSCManifestSigner.Verify(const AEnvelopeJson: string; const ATrustedKeys: TDictionary<string, TBytes>;
  out AManifestJson, AError: string): Boolean;
var
  LRoot: TJsonBaseObject;
  LKey: TBytes;
begin
  Result := False;
  AManifestJson := '';
  AError := '';
  try
    LRoot := TJsonBaseObject.Parse(AEnvelopeJson);
  except
    on E: Exception do
    begin
      AError := SRes(@SUpdateManifest_03);
      Exit;
    end;
  end;
  try
    if not (LRoot is TJsonObject) then
    begin
      AError := SRes(@SUpdateManifest_04);
      Exit;
    end;
    var O := TJsonObject(LRoot);
    var LKeyId := O.S['keyId'];
    if (ATrustedKeys = nil) or not ATrustedKeys.TryGetValue(LKeyId, LKey) then
    begin
      AError := Format(SRes(@SUpdateManifest_05), [LKeyId]);
      Exit;
    end;
    var LPayload, LSig: TBytes;
    try
      LPayload := TNetEncoding.Base64String.DecodeStringToBytes(O.S['payload']);
      LSig := TNetEncoding.Base64String.DecodeStringToBytes(O.S['sig']);
    except
      AError := SRes(@SUpdateManifestError);
      Exit;
    end;
    if (Length(LSig) <> 64) or not TSCCrypt.Verify(LPayload, LSig, LKey) then
    begin
      AError := SRes(@SUpdateManifest_06);
      Exit;
    end;
    AManifestJson := TEncoding.UTF8.GetString(LPayload);
    Result := True;
  finally
    LRoot.Free;
  end;
end;

end.
