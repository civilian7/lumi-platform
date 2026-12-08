/// <summary>RTTI 기반 MCP 도구 자동 노출. ez.* 호스트의 public 메서드를
/// `namespace.methodName` 형태 MCP 도구로 등록 + 동적 디스패치.</summary>
unit Net.Mcp.AutoTools;

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.SysUtils,
  System.Rtti,
  System.TypInfo,
  System.JsonDataObjects;

resourcestring
  SScriptHostGetterNotSet = 'SCMcpScriptHostGetter 훅이 설정되지 않았습니다';
  SToolParamTypeUnknown = 'Tool "%s": 파라미터 "%s" 의 타입을 알 수 없어 바인딩할 수 없습니다(untyped/var 미지원)';
  SToolParamMissing = 'Tool "%s": 필수 인자 "%s" 가 없습니다';

var
  /// <summary>네임스페이스 → 호스트 TObject 를 반환하는 훅.
  /// 앱이 TScriptHost.GetHost 로 주입. 미설정 시 모든 도구 목록/디스패치 비활성.</summary>
  SCMcpScriptHostGetter: TFunc<string, TObject> = nil;

  /// <summary>자동 노출할 네임스페이스 목록. 앱이 SCMcpScriptHostGetter 와 짝으로 주입한다.
  /// 빈 배열(기본)이면 자동 노출 전체 비활성. 노출 정책(제외/게이트) 계산은 앱 책임.</summary>
  SCMcpAutoNamespaces: TArray<string> = nil;

type
  /// <summary>자동 노출 대상 네임스페이스 (비차단 호스트만).</summary>
  TMcpAutoTools = class
  public
    /// <summary>전체 도구 목록을 JSON 배열 [{name,description,inputSchema}] 로 반환.</summary>
    class function BuildToolList: TJsonArray; static;
    /// <summary>도구 이름으로 호출. 반환: 실행 결과 문자열 (예외 시 에러 메시지).</summary>
    class function Dispatch(const AToolName: string; AArgs: TJsonObject): string; reintroduce; static;
    /// <summary>노출 대상 네임스페이스 목록.</summary>
    class function Namespaces: TArray<string>; static;
  end;

implementation

uses
  System.Lang,
  Net.Mcp.Attributes;

{ ---- Helpers ---- }

/// <summary>주입된 SCMcpAutoNamespaces 에 포함된(=노출 허용) 네임스페이스인지 검사.</summary>
function IsAllowed(const ANs: string): Boolean;
begin
  for var LN in SCMcpAutoNamespaces do
    if SameText(ANs, LN) then
      Exit(True);

  Result := False;
end;

function HasHideAttr(AMethod: TRttiMethod): Boolean; forward;

/// <summary>도구로 내놓는 메서드인지 — 목록(BuildToolList)과 호출(Dispatch)이 이 한 판정을 같이 쓴다.</summary>
/// <remarks>주의: 호스트 클래스가 <b>스스로 선언한</b> public 메서드만 연다. 상속 메서드(TObject.Free·Destroy·
///   FreeInstance 등)까지 열면 MCP 클라이언트가 <c>ns.Free</c> 로 호스트를 해제해 다음 호출이 해제 후 사용이 된다.</remarks>
function IsExposedMethod(AType: TRttiType; AMethod: TRttiMethod): Boolean;
const
  DENY: array[0..11] of string = ('Free', 'Destroy', 'DisposeOf', 'ClassName', 'ClassType', 'FreeInstance',
    'CleanupInstance', 'NewInstance', 'InitInstance', 'AfterConstruction', 'BeforeDestruction', 'DefaultHandler');
begin
  Result := False;

  if (AMethod = nil) or (AMethod.Parent <> AType) then
    Exit;

  if AMethod.Visibility <> mvPublic then
    Exit;

  if AMethod.MethodKind in [mkConstructor, mkDestructor, mkClassConstructor, mkClassDestructor, mkOperatorOverload] then
    Exit;

  if HasHideAttr(AMethod) or AMethod.Name.StartsWith('_') then
    Exit;

  for var LName in DENY do
    if SameText(AMethod.Name, LName) then
      Exit;

  Result := True;
end;

/// <summary>Get/Set 도구로 내놓는 프로퍼티인지 — 호스트가 스스로 선언한 public 프로퍼티만.</summary>
function IsExposedProperty(AType: TRttiType; AProp: TRttiProperty): Boolean;
begin
  Result := (AProp <> nil) and (AProp.Parent = AType) and (AProp.Visibility = mvPublic)
    and (AProp.PropertyType <> nil) and AProp.IsReadable;
end;

function IsOptionalParam(AParam: TRttiParameter): Boolean;
begin
  for var LAttr in AParam.GetAttributes do
    if LAttr is McpOptionalAttribute then
      Exit(True);

  Result := False;
end;

function GetDocAttr(AMethod: TRttiMethod): string;
begin
  Result := '';
  for var LAttr in AMethod.GetAttributes do
    if LAttr is McpDocAttribute then
      Exit(McpDocAttribute(LAttr).Text);
end;

function HasHideAttr(AMethod: TRttiMethod): Boolean;
begin
  for var LAttr in AMethod.GetAttributes do
    if LAttr is McpHideAttribute then
      Exit(True);

  Result := False;
end;

function TypeToSchema(AType: PTypeInfo): TJsonObject;
begin
  Result := TJsonObject.Create;
  if AType = nil then
  begin
    Result.S['type'] := 'string';
    Exit;
  end;

  case AType.Kind of
  tkInteger, tkInt64:
    Result.S['type'] := 'integer';
  tkFloat:
    Result.S['type'] := 'number';
  tkEnumeration:
    begin
      { Boolean 특별 처리 }
      if (AType = TypeInfo(Boolean)) or (AType = TypeInfo(ByteBool)) or (AType = TypeInfo(WordBool)) or (AType = TypeInfo(LongBool)) then
        Result.S['type'] := 'boolean'
      else
        Result.S['type'] := 'string';
    end;
  tkDynArray, tkArray:
    begin
      Result.S['type'] := 'array';
      Result.O['items'].S['type'] := 'string';
    end;
  else
    Result.S['type'] := 'string';
  end;
end;

{ ---- Namespace 목록 ---- }

class function TMcpAutoTools.Namespaces: TArray<string>;
begin
  Result := Copy(SCMcpAutoNamespaces);
end;

{ ---- 도구 목록 ---- }

class function TMcpAutoTools.BuildToolList: TJsonArray;
var
  LCtx: TRttiContext;
begin
  Result := TJsonArray.Create;
  if not Assigned(SCMcpScriptHostGetter) then
    Exit;

  for var LNs in Namespaces do
  begin
    var LHost := SCMcpScriptHostGetter(LNs);
    if LHost = nil then
    begin
      Continue;
    end;

    var LType := LCtx.GetType(LHost.ClassType);

    { Public 프로퍼티 → ns.GetXxx / ns.SetXxx 도구 자동 생성 }
    for var LP in LType.GetDeclaredProperties do
    begin
      if not IsExposedProperty(LType, LP) then
      begin
        Continue;
      end;

      var LGetTool := Result.AddObject;
      LGetTool.S['name'] := LNs + '.Get' + LP.Name;
      LGetTool.S['description'] := Format('Get property ez.%s.%s', [LNs, LP.Name]);
      var LGSchema := LGetTool.O['inputSchema'];
      LGSchema.S['type'] := 'object';
      LGSchema.O['properties'].Clone;  { 빈 객체 }

      if LP.IsWritable then
      begin
        var LSetTool := Result.AddObject;
        LSetTool.S['name'] := LNs + '.Set' + LP.Name;
        LSetTool.S['description'] := Format('Set property ez.%s.%s', [LNs, LP.Name]);
        var LSSchema := LSetTool.O['inputSchema'];
        LSSchema.S['type'] := 'object';

        var LValSch := TypeToSchema(LP.PropertyType.Handle);
        try
          LSSchema.O['properties'].O['value'] := LValSch.Clone as TJsonObject;
        finally
          LValSch.Free;
        end;
        LSSchema.A['required'].Add('value');
      end;
    end;

    for var LM in LType.GetDeclaredMethods do
    begin
      if not IsExposedMethod(LType, LM) then
        Continue;

      var LTool := Result.AddObject;
      LTool.S['name'] := LNs + '.' + LM.Name;
      var LDoc := GetDocAttr(LM);
      if LDoc = '' then
        LDoc := Format('ez.%s.%s', [LNs, LM.Name]);

      LTool.S['description'] := LDoc;

      var LSchema := LTool.O['inputSchema'];
      LSchema.S['type'] := 'object';
      var LProps := LSchema.O['properties'];
      var LRequired := LSchema.A['required'];

      for var LP in LM.GetParameters do
      begin
        var LPSchema := TypeToSchema(LP.ParamType.Handle);
        try
          LProps.O[LP.Name] := LPSchema.Clone as TJsonObject;
        finally
          LPSchema.Free;
        end;

        { [McpOptional] 어트리뷰트가 없으면 required. }
        if not IsOptionalParam(LP) then
          LRequired.Add(LP.Name);
      end;
    end;
  end;
end;

{ ---- 동적 호출 ---- }

function ValueFromJson(AJson: TJsonObject; const AKey: string; ATypeInfo: PTypeInfo): TValue;
begin
  if (AJson = nil) or AJson.IsNull(AKey) then
  begin
    case ATypeInfo.Kind of
      tkInteger, tkInt64:
        Result := TValue.From<Integer>(0);
      tkFloat:
        Result := TValue.From<Double>(0);
      tkEnumeration:
        Result := TValue.From<Boolean>(False);
      tkDynArray:
        Result := TValue.From<TArray<string>>([]);
    else
      Result := TValue.From<string>('');
    end;
    Exit;
  end;

  case ATypeInfo.Kind of
    tkInteger:
      Result := TValue.From<Integer>(AJson.I[AKey]);
    tkInt64:
      Result := TValue.From<Int64>(AJson.L[AKey]);
    tkFloat:
      Result := TValue.From<Double>(AJson.F[AKey]);
    tkEnumeration:
      begin
        if (ATypeInfo = TypeInfo(Boolean)) or (ATypeInfo = TypeInfo(ByteBool)) or (ATypeInfo = TypeInfo(WordBool)) or (ATypeInfo = TypeInfo(LongBool)) then
          Result := TValue.From<Boolean>(AJson.B[AKey])
        else
          Result := TValue.From<string>(AJson.S[AKey]);
      end;
    tkDynArray:
      begin
        { TArray<string> 만 지원. JSON array → string[] 변환. }
        var LArr := AJson.A[AKey];
        var LStrings: TArray<string>;
        SetLength(LStrings, LArr.Count);
        for var I := 0 to LArr.Count - 1 do
          LStrings[I] := LArr.S[I];
        Result := TValue.From<TArray<string>>(LStrings);
      end;
  else
    { tkClass (TJsonObject 등) → 객체로 직접 전달은 불가능, 문자열로 처리. }
    Result := TValue.From<string>(AJson.S[AKey]);
  end;
end;

class function TMcpAutoTools.Dispatch(const AToolName: string; AArgs: TJsonObject): string;
var
  LCtx: TRttiContext;
  LParts: TArray<string>;
  LHost: TObject;
  LM: TRttiMethod;
  LParams: TArray<TRttiParameter>;
  LValues: TArray<TValue>;
  LResult: TValue;
begin
  if not Assigned(SCMcpScriptHostGetter) then
    raise Exception.Create(SRes(@SScriptHostGetterNotSet));

  LParts := AToolName.Split(['.']);
  if Length(LParts) <> 2 then
    raise Exception.CreateFmt('Invalid tool name: %s', [AToolName]);

  var LNs := LParts[0];
  var LMethodName := LParts[1];

  if not IsAllowed(LNs) then
    raise Exception.CreateFmt('Namespace not exposed to MCP: %s', [LNs]);

  LHost := SCMcpScriptHostGetter(LNs);
  if LHost = nil then
    raise Exception.CreateFmt('Host not found: %s', [LNs]);

  var LType := LCtx.GetType(LHost.ClassType);

  { Get<Prop> / Set<Prop> 디스패치 — RTTI 프로퍼티 처리 }
  if LMethodName.StartsWith('Get') or LMethodName.StartsWith('Set') then
  begin
    var LPropName := LMethodName.Substring(3);
    var LProp: TRttiProperty := nil;
    for var LP in LType.GetDeclaredProperties do
      if SameText(LP.Name, LPropName) then
      begin
        LProp := LP;
        Break;
      end;

    if IsExposedProperty(LType, LProp) then
    begin
      if LMethodName.StartsWith('Get') and LProp.IsReadable then
      begin
        var LV := LProp.GetValue(LHost);
        if LV.IsType<string> then
          Exit(LV.AsString)
        else
        if LV.IsType<Boolean> then
          Exit(BoolToStr(LV.AsBoolean, True).ToLower)
        else
        if LV.Kind in [tkInteger, tkInt64] then
          Exit(LV.AsInt64.ToString)
        else
        if LV.Kind = tkFloat then
          Exit(LV.AsExtended.ToString)
        else
          Exit(LV.ToString);
      end
      else
      if LMethodName.StartsWith('Set') and LProp.IsWritable then
      begin
        if (AArgs = nil) or not AArgs.Contains('value') then
          raise Exception.Create(SRes(@SToolParamMissing, [AToolName, 'value']));

        var LValTV := ValueFromJson(AArgs, 'value', LProp.PropertyType.Handle);
        LProp.SetValue(LHost, LValTV);
        Exit('ok');
      end;
    end;
  end;

  { 주의: 목록에 내놓은 것만 부른다 — GetMethod 는 상속 메서드(Free·Destroy …)까지 찾는다. }
  LM := nil;
  for var LCand in LType.GetDeclaredMethods do
    if SameText(LCand.Name, LMethodName) and IsExposedMethod(LType, LCand) then
    begin
      LM := LCand;
      Break;
    end;

  if LM = nil then
    raise Exception.CreateFmt('Method not found: %s.%s', [LNs, LMethodName]);

  { 파라미터 바인딩 }
  LParams := LM.GetParameters;
  SetLength(LValues, Length(LParams));
  for var I := 0 to High(LParams) do
  begin
    { untyped/var 파라미터는 ParamType 이 nil — .Handle 접근 시 AV 이므로 명확히 거부. }
    if LParams[I].ParamType = nil then
      raise Exception.Create(SRes(@SToolParamTypeUnknown, [AToolName, LParams[I].Name]));

    { 필수 인자가 빠지면 0·'' 로 채워 부르지 않고 거절한다. }
    if (not IsOptionalParam(LParams[I])) and ((AArgs = nil) or not AArgs.Contains(LParams[I].Name)) then
      raise Exception.Create(SRes(@SToolParamMissing, [AToolName, LParams[I].Name]));

    LValues[I] := ValueFromJson(AArgs, LParams[I].Name, LParams[I].ParamType.Handle);
  end;

  { 호출 }
  LResult := LM.Invoke(LHost, LValues);

  { 반환값 직렬화 }
  if LM.MethodKind = mkProcedure then
    Result := 'ok'
  else
  if LResult.IsEmpty then
    Result := ''
  else
  if LResult.IsType<string> then
    Result := LResult.AsString
  else
  if LResult.IsType<Boolean> then
    Result := BoolToStr(LResult.AsBoolean, True).ToLower
  else
  if LResult.Kind in [tkInteger, tkInt64] then
    Result := LResult.AsInt64.ToString
  else
  if LResult.Kind = tkFloat then
    Result := LResult.AsExtended.ToString
  else
    Result := LResult.ToString;
end;

end.
