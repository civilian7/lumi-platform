/// <summary>MCP 도구 레지스트리 — 수동 등록 도구와 RTTI 리플렉션 클래스의 public 메서드를
/// 병합하여 단일 목록/디스패치로 제공한다. 이름이 충돌하면 수동 등록이 우선한다.</summary>
unit SCMcp.ToolRegistry;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Rtti,
  System.TypInfo,
  SCJson,
  SCMcp.Attributes;
{$ENDREGION}

resourcestring
  SToolRegistryParamTypeUnknown = '도구 "%s": 파라미터 "%s" 의 타입을 알 수 없어 바인딩할 수 없습니다(untyped/var 미지원)';
  SUnknownTool = '알 수 없는 도구: %s';
  SRegisterInstanceNil = 'RegisterInstance: 인스턴스가 nil 입니다';

type
  /// <summary>MCP 도구 핸들러. JSON 인자를 받아 결과 문자열을 반환한다.</summary>
  TSCMcpToolHandler = reference to function(AArgs: TJsonObject): string;

  /// <summary>목록 조회에 쓰이는 도구 메타 정보.</summary>
  TSCMcpToolInfo = record
    Name: string;
    Description: string;
    InputSchemaJson: string;
  end;

  /// <summary>등록되지 않은 도구를 호출했을 때 발생하는 예외.</summary>
  EMcpToolNotFound = class(Exception);

  /// <summary>수동 등록 도구(TDictionary 저장)와 RTTI 클래스의 public 메서드를 병합해
  /// 노출하는 MCP 도구 레지스트리. <c>RegisterRttiClass</c> 로 명시 등록된 클래스만
  /// 리플렉션 대상이며, 전역 훅(SCMcpScriptHostGetter)에는 의존하지 않는다.</summary>
  TSCMcpToolRegistry = class
  private
    type
      /// <summary>수동 등록 도구 1건 — 설명/입력 스키마/핸들러.</summary>
      TManualTool = record
        Description: string;
        SchemaJson: string;
        Handler: TSCMcpToolHandler;
      end;
  private
    FManualTools: TDictionary<string, TManualTool>;
    { 수동 도구 표의 잠금 — 서버가 도는 중에도 등록·해제할 수 있게. 핸들러 호출은 잠금 밖에서 한다. }
    FLock: TObject;
    FOwnedInstances: TObjectList<TObject>;
    FRttiCtx: TRttiContext;
    FRttiInstances: TList<TObject>;
    FWorkerTools: TDictionary<string, Boolean>;

    function FindRttiMethod(const AName: string; out AInstance: TObject; out AMethod: TRttiMethod): Boolean;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>도구를 이름으로 호출한다. 수동 등록 도구를 먼저 찾고, 없으면 RTTI 클래스의
    /// public 메서드를 찾아 호출한다.</summary>
    /// <param name="AName">도구 이름(수동 등록 시 지정한 이름 또는 RTTI 메서드명)</param>
    /// <param name="AArgs">JSON 인자 객체(도구가 인자를 요구하지 않으면 nil 가능)</param>
    /// <returns>도구 실행 결과 문자열</returns>
    /// <exception cref="EMcpToolNotFound">이름에 해당하는 도구가 없는 경우 발생</exception>
    function  CallTool(const AName: string; AArgs: TJsonObject): string;
    /// <summary>이름에 해당하는 도구(수동 또는 RTTI)가 존재하는지 검사한다.</summary>
    function  HasTool(const AName: string): Boolean;
    /// <summary>등록된 모든 도구 목록을 반환한다. 수동 등록 도구가 먼저 담기고, RTTI 도구는
    /// 이름이 이미 목록에 있으면(수동 우선) 건너뛴다.</summary>
    function  ListTools: TArray<TSCMcpToolInfo>;
    /// <summary>클래스를 RTTI 리플렉션 대상으로 등록한다. 인스턴스를 하나 생성해 보관하며,
    /// 소멸자에서 해제한다. public function/procedure 중 <c>McpHide</c> 어트리뷰트가 없고
    /// <c>Get</c>/<c>Set</c> 접두어·<c>_</c> 로 시작하지 않는 메서드만 노출된다.</summary>
    /// <param name="AClass">리플렉션할 클래스. 인자 없는 생성자(Create)가 있어야 한다.</param>
    procedure RegisterRttiClass(AClass: TClass);
    /// <summary>이미 생성된 인스턴스를 RTTI 리플렉션 대상으로 등록한다. <c>RegisterRttiClass</c> 와
    /// 동일한 노출 규칙(public·McpHide 없음·Get/Set·<c>_</c> 접두어 제외)을 적용하되, 새 인스턴스를
    /// 만들지 않고 <b>제공된 인스턴스 그 자체</b>를 도구 호출 대상으로 사용한다. 앱 서비스(폼/DB/설정
    /// 등)에 전역 없이 접근하는 도구를 노출할 때 쓴다.</summary>
    /// <param name="AInstance">노출할 인스턴스. 이 인스턴스의 상태(필드/프로퍼티)가 도구 호출에 그대로 반영된다.</param>
    /// <param name="AOwnsInstance">True 면 레지스트리가 소멸자에서 인스턴스를 해제한다. False(기본)면
    /// 앱이 수명을 소유하며 레지스트리는 참조만 보관한다(해제하지 않음).</param>
    /// <remarks>등록된 인스턴스의 메서드는 MCP 요청 처리 시 HTTP <b>워커 스레드</b>에서 호출된다
    /// (메인/UI 스레드가 아님). VCL/FMX UI 나 스레드 안전하지 않은 상태에 접근한다면
    /// <c>TThread.Synchronize</c> 또는 서버의 <c>MarshalToMainThread</c> 를 사용해야 한다.</remarks>
    procedure RegisterInstance(AInstance: TObject; AOwnsInstance: Boolean = False);
    /// <summary>도구를 수동으로 등록한다. 동일 이름이 이미 있으면 갱신한다.</summary>
    /// <param name="AName">도구 이름</param>
    /// <param name="ADescription">도구 설명</param>
    /// <param name="ASchemaJson">JSON Schema 문자열(inputSchema)</param>
    /// <param name="AHandler">호출 시 실행할 핸들러</param>
    procedure RegisterTool(const AName, ADescription, ASchemaJson: string; const AHandler: TSCMcpToolHandler);
    /// <summary>수동 등록 도구를 뺀다(없으면 False). 서버가 도는 중에도 된다 — 이미 시작된 호출은 끝까지 간다.</summary>
    /// <remarks>주의: 도구 핸들러가 든 패키지를 언로드하기 <b>전에</b> 부른다 — 남겨 두면 호출이 해제된 코드로 간다.</remarks>
    function  UnregisterTool(const AName: string): Boolean;
    /// <summary>이 도구를 <b>메인 스레드로 넘기지 않고</b> 요청을 받은 워커 스레드에서 부르는가.</summary>
    /// <param name="AName">도구 이름(대소문자 무시).</param>
    /// <returns><see cref="SetRunsOnWorkerThread"/> 로 표시했으면 True.</returns>
    function  RunsOnWorkerThread(const AName: string): Boolean;
    /// <summary>도구 하나를 워커 스레드에서 부르도록 표시한다(또는 표시를 걷는다).</summary>
    /// <param name="AName">도구 이름. 등록 전이어도 된다 — 표시는 이름에 붙는다.</param>
    /// <param name="AValue">True 면 워커 스레드, False 면 서버 설정(<c>MarshalToMainThread</c>)을 따른다.</param>
    /// <remarks>
    ///   결과가 <b>나중에 콜백으로 오는</b> 일(웹뷰가 그린 결과 등)에 쓴다. 메인 스레드에서 돌면 콜백을
    ///   기다릴 길이 메시지 펌프뿐이지만, 워커에서 돌면 <b>워커가 기다리고</b> 메인 스레드는 평소대로
    ///   메시지를 돌려 콜백이 제때 온다.
    ///   주의: 그 핸들러는 <b>직렬화되지 않는다</b> — 다른 도구 호출과 동시에 돌 수 있다. UI·앱 상태는
    ///   <c>TThread.Synchronize</c> 안에서만 만지고, 취소는 <c>TSCMcpContext.Current.IsCancelled</c> 로 본다.
    ///   주의: <c>OnToolCall</c> 도 그 도구에서는 워커 스레드에서 발생한다.
    ///   주의: 서버가 시작한 뒤에는 바꾸지 않는다(읽기는 여러 워커가 동시에 한다).
    /// </remarks>
    procedure SetRunsOnWorkerThread(const AName: string; AValue: Boolean);
  end;

implementation

{$REGION 'uses'}
uses
  SCLang;
{$ENDREGION}

{ ---- RTTI 리플렉션 헬퍼 ---- }

function HasHideAttr(AMethod: TRttiMethod): Boolean;
begin
  for var LAttr in AMethod.GetAttributes do
    if LAttr is McpHideAttribute then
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

function IsOptionalParam(AParam: TRttiParameter): Boolean;
begin
  for var LAttr in AParam.GetAttributes do
    if LAttr is McpOptionalAttribute then
      Exit(True);

  Result := False;
end;

/// <summary>RTTI 메서드가 MCP 도구로 노출 가능한지 판단한다.
/// public 이 아니거나, 생성자/소멸자거나, McpHide 가 붙었거나,
/// Get/Set 접두어·`_` 로 시작하는 메서드는 제외한다.</summary>
function IsExposableMethod(AMethod: TRttiMethod): Boolean;
begin
  Result := False;

  if AMethod.Visibility <> mvPublic then
  begin
    Exit;
  end;

  if AMethod.MethodKind in [mkConstructor, mkDestructor] then
  begin
    Exit;
  end;

  if AMethod.Name.StartsWith('_') then
  begin
    Exit;
  end;

  if AMethod.Name.StartsWith('Get') or AMethod.Name.StartsWith('Set') then
  begin
    Exit;
  end;

  if SameText(AMethod.Name, 'Free') or SameText(AMethod.Name, 'Destroy')
    or SameText(AMethod.Name, 'ClassName') or SameText(AMethod.Name, 'ClassType') then
  begin
    Exit;
  end;

  if HasHideAttr(AMethod) then
  begin
    Exit;
  end;

  Result := True;
end;

/// <summary>도구 설명 — McpDoc 어트리뷰트 값이 있으면 그것을, 없으면 메서드명을 사용한다.
/// (참고: XML 문서 주석의 &lt;summary&gt; 는 컴파일 타임 정보로 RTTI 로 조회할 수 없어
/// 런타임 폴백은 메서드명이다.)</summary>
function GetMethodDescription(AMethod: TRttiMethod): string;
begin
  Result := GetDocAttr(AMethod);
  if Result = '' then
  begin
    Result := AMethod.Name;
  end;
end;

/// <summary>파라미터/프로퍼티 타입을 JSON Schema 2020-12 조각으로 변환한다.
/// Integer/Int64 → integer, Double → number, Boolean → boolean, 그 외(문자열 등) → string.</summary>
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
        if (AType = TypeInfo(Boolean)) or (AType = TypeInfo(ByteBool))
          or (AType = TypeInfo(WordBool)) or (AType = TypeInfo(LongBool)) then
        begin
          Result.S['type'] := 'boolean';
        end
        else
        begin
          Result.S['type'] := 'string';
        end;
      end;
  else
    Result.S['type'] := 'string';
  end;
end;

/// <summary>메서드 파라미터 목록으로부터 inputSchema JSON 문자열을 생성한다.</summary>
function BuildInputSchema(AMethod: TRttiMethod): string;
begin
  var LSchema := TJsonObject.Create;
  try
    LSchema.S['type'] := 'object';
    var LProps := LSchema.O['properties'];
    var LRequired := LSchema.A['required'];

    for var LParam in AMethod.GetParameters do
    begin
      if LParam.ParamType = nil then
      begin
        Continue;
      end;

      var LParamSchema := TypeToSchema(LParam.ParamType.Handle);
      try
        LProps.O[LParam.Name] := LParamSchema.Clone as TJsonObject;
      finally
        LParamSchema.Free;
      end;

      if not IsOptionalParam(LParam) then
      begin
        LRequired.Add(LParam.Name);
      end;
    end;

    Result := LSchema.ToJSON(True);
  finally
    LSchema.Free;
  end;
end;

/// <summary>JSON 인자 객체에서 지정한 키의 값을 파라미터 타입에 맞는 TValue 로 변환한다.
/// 인자가 없거나 null 이면 타입별 기본값을 반환한다.</summary>
function ValueFromJson(AArgs: TJsonObject; const AKey: string; AType: PTypeInfo): TValue;
begin
  if (AArgs = nil) or AArgs.IsNull(AKey) then
  begin
    case AType.Kind of
      tkInteger, tkInt64:
        Result := TValue.From<Integer>(0);
      tkFloat:
        Result := TValue.From<Double>(0);
      tkEnumeration:
        Result := TValue.From<Boolean>(False);
    else
      Result := TValue.From<string>('');
    end;
    Exit;
  end;

  case AType.Kind of
    tkInteger:
      Result := TValue.From<Integer>(AArgs.I[AKey]);
    tkInt64:
      Result := TValue.From<Int64>(AArgs.L[AKey]);
    tkFloat:
      Result := TValue.From<Double>(AArgs.F[AKey]);
    tkEnumeration:
      begin
        if (AType = TypeInfo(Boolean)) or (AType = TypeInfo(ByteBool))
          or (AType = TypeInfo(WordBool)) or (AType = TypeInfo(LongBool)) then
        begin
          Result := TValue.From<Boolean>(AArgs.B[AKey]);
        end
        else
        begin
          Result := TValue.From<string>(AArgs.S[AKey]);
        end;
      end;
  else
    Result := TValue.From<string>(AArgs.S[AKey]);
  end;
end;

/// <summary>RTTI Invoke 결과값(TValue)을 문자열로 직렬화한다.</summary>
function ResultToString(AMethod: TRttiMethod; const AResult: TValue): string;
begin
  if AMethod.MethodKind = mkProcedure then
  begin
    Result := 'ok';
    Exit;
  end;

  if AResult.IsEmpty then
  begin
    Result := '';
  end
  else
  if AResult.IsType<string> then
  begin
    Result := AResult.AsString;
  end
  else
  if AResult.IsType<Boolean> then
  begin
    Result := BoolToStr(AResult.AsBoolean, True).ToLower;
  end
  else
  if AResult.Kind in [tkInteger, tkInt64] then
  begin
    Result := AResult.AsInt64.ToString;
  end
  else
  if AResult.Kind = tkFloat then
  begin
    Result := AResult.AsExtended.ToString;
  end
  else
  begin
    Result := AResult.ToString;
  end;
end;

{ TSCMcpToolRegistry }

constructor TSCMcpToolRegistry.Create;
begin
  inherited Create;

  { 도구명 대소문자 무시 — RTTI 메서드명 조회(SameText)와 일관되게 수동 등록도 대소문자를 구분하지 않는다. }
  FManualTools := TDictionary<string, TManualTool>.Create(TIStringComparer.Ordinal);
  FLock := TObject.Create;
  { FRttiInstances: 리플렉션 대상 전체(소유/비소유 공통, 비소유 목록). 실제 해제는 FOwnedInstances 담당. }
  FRttiInstances := TList<TObject>.Create;
  FOwnedInstances := TObjectList<TObject>.Create(True);
  FRttiCtx := TRttiContext.Create;
  FWorkerTools := TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
end;

destructor TSCMcpToolRegistry.Destroy;
begin
  FRttiCtx.Free;
  { 소유 인스턴스만 해제(FOwnedInstances=OwnsObjects). FRttiInstances 는 참조 목록이므로 컨테이너만 해제. }
  FreeAndNil(FOwnedInstances);
  FreeAndNil(FRttiInstances);
  FreeAndNil(FManualTools);
  FreeAndNil(FWorkerTools);
  FreeAndNil(FLock);

  inherited Destroy;
end;

function TSCMcpToolRegistry.FindRttiMethod(const AName: string; out AInstance: TObject; out AMethod: TRttiMethod): Boolean;
begin
  Result := False;
  AInstance := nil;
  AMethod := nil;

  { ListTools 가 노출하는 것과 정확히 같은 집합(GetDeclaredMethods + IsExposableMethod)에서만
    찾는다. TRttiType.GetMethod 는 TObject 로부터 상속된 메서드(ToString/Equals/... )까지
    찾아버려 "광고되지 않은 메서드가 호출 가능"해지는 문제가 있어 사용하지 않는다. }
  for var LInst in FRttiInstances do
  begin
    var LType := FRttiCtx.GetType(LInst.ClassType);
    for var LMethod in LType.GetDeclaredMethods do
    begin
      if not SameText(LMethod.Name, AName) then
      begin
        Continue;
      end;

      if not IsExposableMethod(LMethod) then
      begin
        Continue;
      end;

      AInstance := LInst;
      AMethod := LMethod;
      Exit(True);
    end;
  end;
end;

function TSCMcpToolRegistry.CallTool(const AName: string; AArgs: TJsonObject): string;
begin
  var LManual: TManualTool;
  var LFound: Boolean;
  TMonitor.Enter(FLock);
  try
    LFound := FManualTools.TryGetValue(AName, LManual);
  finally
    TMonitor.Exit(FLock);
  end;
  if LFound then
  begin
    Result := LManual.Handler(AArgs);   // 잠금 밖 — 핸들러가 오래 걸리거나 등록을 바꿔도 막히지 않는다
    Exit;
  end;

  var LInstance: TObject;
  var LMethod: TRttiMethod;
  if FindRttiMethod(AName, LInstance, LMethod) then
  begin
    var LParams := LMethod.GetParameters;
    var LValues: TArray<TValue>;
    SetLength(LValues, Length(LParams));

    for var I := 0 to High(LParams) do
    begin
      if LParams[I].ParamType = nil then
      begin
        raise Exception.Create(SRes(@SToolRegistryParamTypeUnknown,
          [AName, LParams[I].Name]));
      end;

      LValues[I] := ValueFromJson(AArgs, LParams[I].Name, LParams[I].ParamType.Handle);
    end;

    var LResult := LMethod.Invoke(LInstance, LValues);
    Result := ResultToString(LMethod, LResult);
    Exit;
  end;

  raise EMcpToolNotFound.Create(SRes(@SUnknownTool, [AName]));
end;

function TSCMcpToolRegistry.HasTool(const AName: string): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FManualTools.ContainsKey(AName);
  finally
    TMonitor.Exit(FLock);
  end;
  if Result then
    Exit;

  var LInstance: TObject;
  var LMethod: TRttiMethod;
  Result := FindRttiMethod(AName, LInstance, LMethod);
end;

function TSCMcpToolRegistry.ListTools: TArray<TSCMcpToolInfo>;
begin
  var LList := TList<TSCMcpToolInfo>.Create;
  try
    { 수동 등록 우선 판정도 대소문자 무시 — FManualTools 와 동일한 비교 규칙(TIStringComparer.Ordinal). }
    var LAddedNames := TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
    try
      TMonitor.Enter(FLock);
      try
        for var LPair in FManualTools do
        begin
          var LInfo: TSCMcpToolInfo;
          LInfo.Name := LPair.Key;
          LInfo.Description := LPair.Value.Description;
          LInfo.InputSchemaJson := LPair.Value.SchemaJson;
          LList.Add(LInfo);
          LAddedNames.Add(LPair.Key, True);
        end;
      finally
        TMonitor.Exit(FLock);
      end;

      for var LInst in FRttiInstances do
      begin
        var LType := FRttiCtx.GetType(LInst.ClassType);
        for var LMethod in LType.GetDeclaredMethods do
        begin
          if not IsExposableMethod(LMethod) then
          begin
            Continue;
          end;

          if LAddedNames.ContainsKey(LMethod.Name) then
          begin
            Continue;
          end;

          var LInfo: TSCMcpToolInfo;
          LInfo.Name := LMethod.Name;
          LInfo.Description := GetMethodDescription(LMethod);
          LInfo.InputSchemaJson := BuildInputSchema(LMethod);
          LList.Add(LInfo);
          LAddedNames.Add(LMethod.Name, True);
        end;
      end;

      Result := LList.ToArray;
    finally
      LAddedNames.Free;
    end;
  finally
    LList.Free;
  end;
end;

procedure TSCMcpToolRegistry.RegisterInstance(AInstance: TObject; AOwnsInstance: Boolean);
begin
  if not Assigned(AInstance) then
  begin
    raise EArgumentNilException.Create(SRes(@SRegisterInstanceNil));
  end;

  FRttiInstances.Add(AInstance);
  if AOwnsInstance then
  begin
    FOwnedInstances.Add(AInstance);
  end;
end;

procedure TSCMcpToolRegistry.RegisterRttiClass(AClass: TClass);
begin
  var LInstance := AClass.Create;
  FRttiInstances.Add(LInstance);
  FOwnedInstances.Add(LInstance);
end;

procedure TSCMcpToolRegistry.RegisterTool(const AName, ADescription, ASchemaJson: string; const AHandler: TSCMcpToolHandler);
begin
  var LTool: TManualTool;
  LTool.Description := ADescription;
  LTool.SchemaJson := ASchemaJson;
  LTool.Handler := AHandler;
  TMonitor.Enter(FLock);
  try
    FManualTools.AddOrSetValue(AName, LTool);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCMcpToolRegistry.UnregisterTool(const AName: string): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FManualTools.ContainsKey(AName);
    FManualTools.Remove(AName);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCMcpToolRegistry.RunsOnWorkerThread(const AName: string): Boolean;
begin
  Result := FWorkerTools.ContainsKey(AName);
end;

procedure TSCMcpToolRegistry.SetRunsOnWorkerThread(const AName: string; AValue: Boolean);
begin
  if AValue then
  begin
    FWorkerTools.AddOrSetValue(AName, True);
  end
  else
  begin
    FWorkerTools.Remove(AName);
  end;
end;

end.
