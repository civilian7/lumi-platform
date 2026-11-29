unit SCDbFieldLink;

// TSCDbFieldLink — TFieldDataLink 소유·배선·해제를 캡슐화하는 managed record.
// 10개 TSCDb* 데이터연동 컨트롤이 공통으로 필요로 하는 DataField/DataSource/Field 접근과
// DataSource 제거 시 정리 로직을 한 곳에 모은다.

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Vcl.DBCtrls,
  Data.DB,
  SCDataBinding,
  SCDataSetBinding;
{$ENDREGION}

type
  /// <summary>TFieldDataLink 소유·배선·해제를 캡슐화하는 managed record.
  ///   Finalize 연산자가 내부 TFieldDataLink 를 자동 해제하므로, 이 레코드를 필드로 갖는
  ///   클래스는 별도의 FreeAndNil 호출이 필요 없습니다.</summary>
  TSCDbFieldLink = record
  strict private
    FDataLink: TFieldDataLink;
    { 어댑터는 한 번 만들어 재사용한다 — 접근할 때마다 만들면 인터페이스 참조가
      매번 새 객체를 가리켜, 호출측이 보관해 둔 참조와 어긋난다. }
    FBinding: ISCFieldBinding;
    { 외부에서 지정한 바인딩(JSON·XML 등). 지정되면 데이터셋 어댑터 대신 이것을 쓴다. }
    FExternal: ISCFieldBinding;
    { 외부 소스의 변화를 컨트롤의 DataChange 로 되돌리는 다리. }
    FObserver: ISCDataObserver;
    FOnDataChange: TNotifyEvent;
    FControl: TComponent;
    function  GetBinding: ISCFieldBinding;
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    function  GetReadOnly: Boolean;
    procedure SetDataField(const AValue: string);
    procedure SetReadOnly(AValue: Boolean);
    procedure SetDataSource(AValue: TDataSource);
  public
    class operator Initialize(out ADest: TSCDbFieldLink);
    class operator Finalize(var ADest: TSCDbFieldLink);

    /// <summary>내부 TFieldDataLink 를 생성하고 컨트롤·이벤트를 배선합니다. 호스트 컨트롤의
    ///   생성자에서 inherited 호출 직후 한 번 호출해야 합니다. AOnActiveChange 는
    ///   ReadOnly/CanModify 갱신이 필요한 클래스만 전달하고, 나머지는 생략(nil)합니다.</summary>
    procedure Setup(AControl: TComponent; AOnDataChange, AOnUpdateData: TNotifyEvent;
      AOnActiveChange: TNotifyEvent = nil);
    /// <summary>호스트 컨트롤의 Notification 오버라이드에서 그대로 위임 호출합니다.
    ///   DataSource 컴포넌트가 제거될 때 바인딩을 정리합니다.</summary>
    procedure Notify(AComponent: TComponent; AOperation: TOperation);

    /// <summary>바인딩할 필드명.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>바인딩할 TDataSource.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>현재 바인딩된 필드(런타임 전용). 미바인딩이면 nil.</summary>
    property Field: TField read GetField;
    /// <summary>DataChange/UpdateData/OnChange 가로채기 등 클래스별 로직에서 Edit/Modified 등
    ///   TFieldDataLink 의 나머지 API 가 필요할 때 직접 접근합니다.</summary>
    property DataLink: TFieldDataLink read FDataLink;

    /// <summary>
    ///   컨트롤이 데이터에 닿는 <b>유일한 통로</b>(<see cref="ISCFieldBinding"/>).
    /// </summary>
    /// <remarks>
    ///   주의: 컨트롤은 <c>Field</c>/<c>DataLink</c> 대신 <b>이것만</b> 써야 한다. 그래야 나중에
    ///   JSON·XML 소스를 붙일 때 컨트롤을 건드리지 않는다. <c>Field</c>/<c>DataLink</c> 는
    ///   기존 앱 호환을 위해 남겨 둔 것이지 컨트롤이 쓸 자리가 아니다.
    ///
    ///   <para>지금은 <c>TFieldDataLink</c> 를 감싼 어댑터를 돌려준다. 나중에 소스를 직접
    ///   지정하는 경로가 생기면 그때 이 프로퍼티가 다른 구현을 돌려주고, <b>컨트롤 코드는
    ///   그대로다.</b></para>
    /// </remarks>
    property Binding: ISCFieldBinding read GetBinding;

    /// <summary>
    ///   컨트롤을 읽기전용으로 둘지 — <b>사용자 설정</b>이지 소스의 성질이 아니다.
    /// </summary>
    /// <remarks>
    ///   주의: 그래서 <see cref="ISCFieldBinding"/> 에 넣지 않았다. "이 소스가 수정 가능한가"는
    ///   <c>Binding.CanModify</c> 이고, 이것은 "사용자가 이 컨트롤을 잠갔는가"다. 둘을 한
    ///   곳에 두면 JSON 소스에 "사용자가 잠갔는지"를 물어보는 이상한 계약이 된다.
    /// </remarks>
    property ReadOnly: Boolean read GetReadOnly write SetReadOnly;

    /// <summary>
    ///   <c>TDataSet</c> 이 아닌 소스를 직접 붙입니다(JSON·XML 등).
    /// </summary>
    /// <param name="ABinding">쓸 바인딩. <c>nil</c> 이면 데이터셋 경로로 돌아갑니다.</param>
    /// <remarks>
    ///   주의: <b>컨트롤 코드는 이것 때문에 바뀌지 않는다.</b> 컨트롤은 <see cref="Binding"/> 만
    ///   보고, 그 뒤에 무엇이 있는지 모른다 — 이 설계의 요점이 그것이다.
    ///
    ///   <para>지정하면 <c>DataSource</c>/<c>DataField</c> 는 무시된다. 둘을 섞어 쓰지 말 것.</para>
    /// </remarks>
    procedure SetExternalBinding(const ABinding: ISCFieldBinding);
  end;

implementation

type
  { 필드 하나에 묶인 컨트롤의 링크. 그리드가 그릴 때 나가는 메아리(SCIsScanEcho)를 걸러 낸다 —
    거르지 않으면 같은 데이터 소스의 그리드가 다시 그려질 때마다 컨트롤이 값을 다시 읽는다. }
  TSCFieldDataLink = class(TFieldDataLink)
  protected
    procedure DataSetChanged; override;
  end;

procedure TSCFieldDataLink.DataSetChanged;
begin
  if SCIsScanEcho(DataSet) then
  begin
    Exit;
  end;

  inherited;
end;

{$REGION 'TSCDbFieldLink'}

class operator TSCDbFieldLink.Initialize(out ADest: TSCDbFieldLink);
begin
  ADest.FDataLink := nil;
  ADest.FBinding := nil;
  ADest.FExternal := nil;
  ADest.FObserver := nil;
  ADest.FOnDataChange := nil;
  ADest.FControl := nil;
end;

class operator TSCDbFieldLink.Finalize(var ADest: TSCDbFieldLink);
begin
  { 주의: 어댑터를 먼저 놓는다 — 링크를 참조하고 있으므로 순서가 뒤집히면 해제된 링크를
    가리킨 채 남는다(어댑터는 링크를 소유하지 않는다). }
  ADest.FBinding := nil;

  { 관측자를 먼저 뗀다 — 남겨 두면 사라진 컨트롤로 통지가 간다. }
  if (ADest.FExternal <> nil) and (ADest.FObserver <> nil) then
  begin
    ADest.FExternal.RemoveObserver(ADest.FObserver);
  end;

  ADest.FObserver := nil;
  ADest.FExternal := nil;
  FreeAndNil(ADest.FDataLink);
end;

procedure TSCDbFieldLink.SetExternalBinding(const ABinding: ISCFieldBinding);
begin
  { 먼저 이전 소스에서 뗀다 — 남겨 두면 해제된 컨트롤로 통지가 간다. }
  if (FExternal <> nil) and (FObserver <> nil) then
  begin
    FExternal.RemoveObserver(FObserver);
  end;

  FExternal := ABinding;

  if FExternal = nil then
  begin
    FObserver := nil;

    Exit;
  end;

  { 주의: 여기가 비대칭을 없애는 지점이다. 데이터셋 경로는 TFieldDataLink 가 컨트롤의
    DataChange 를 부르고, 외부 경로는 이 관측자가 같은 핸들러를 부른다 — 컨트롤
    입장에서는 두 경로가 구분되지 않는다. }
  if FObserver = nil then
  begin
    FObserver := TSCNotifyObserver.Create(FControl, FOnDataChange);
  end;

  FExternal.AddObserver(FObserver);
end;

function TSCDbFieldLink.GetBinding: ISCFieldBinding;
begin
  { 외부 소스가 지정돼 있으면 그쪽이 이긴다. }
  if FExternal <> nil then
  begin
    Exit(FExternal);
  end;

  if (FBinding = nil) and (FDataLink <> nil) then
  begin
    FBinding := TSCDataSetFieldBinding.Create(FDataLink);
  end;

  Result := FBinding;
end;

function TSCDbFieldLink.GetDataField: string;
begin
  Result := FDataLink.FieldName;
end;

function TSCDbFieldLink.GetDataSource: TDataSource;
begin
  Result := FDataLink.DataSource;
end;

function TSCDbFieldLink.GetField: TField;
begin
  Result := FDataLink.Field;
end;

function TSCDbFieldLink.GetReadOnly: Boolean;
begin
  Result := (FDataLink <> nil) and FDataLink.ReadOnly;
end;

procedure TSCDbFieldLink.SetReadOnly(AValue: Boolean);
begin
  if FDataLink <> nil then
  begin
    FDataLink.ReadOnly := AValue;
  end;
end;

procedure TSCDbFieldLink.Notify(AComponent: TComponent; AOperation: TOperation);
begin
  if (AOperation = opRemove) and (FDataLink <> nil) and (AComponent = FDataLink.DataSource) then
  begin
    SetDataSource(nil);
  end;
end;

procedure TSCDbFieldLink.SetDataField(const AValue: string);
begin
  FDataLink.FieldName := AValue;
end;

procedure TSCDbFieldLink.SetDataSource(AValue: TDataSource);
begin
  FDataLink.DataSource := AValue;

  if AValue <> nil then
  begin
    AValue.FreeNotification(FDataLink.Control);
  end;
end;

procedure TSCDbFieldLink.Setup(AControl: TComponent; AOnDataChange, AOnUpdateData: TNotifyEvent;
  AOnActiveChange: TNotifyEvent);
begin
  { 외부 소스 경로에서 같은 핸들러를 다시 부르기 위해 보관한다. }
  FControl := AControl;
  FOnDataChange := AOnDataChange;

  FDataLink := TSCFieldDataLink.Create;
  FDataLink.Control := AControl;
  FDataLink.OnDataChange := AOnDataChange;
  FDataLink.OnUpdateData := AOnUpdateData;
  FDataLink.OnActiveChange := AOnActiveChange;
end;

{$ENDREGION}

end.
