/// <summary>
///   오브젝트 인스펙터 공통 타입 — 항목 노드, 소스 프로바이더 인터페이스, 예외, 이벤트 타입.
///   이 유닛은 컨트롤(SCInspector.pas)을 참조하지 않는다(순환 방지). 인스펙터 인스턴스는
///   TComponent 로 받아 구현부에서 캐스트한다.
/// </summary>
unit SCInspector.Types;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Rtti,
  System.TypInfo,
  System.Generics.Collections;
{$ENDREGION}

type
  /// <summary>인스펙터 항목의 종류.</summary>
  TSCInspectorItemKind = (
    iikCategory,     // 카테고리 헤더 행
    iikProperty,     // 일반 프로퍼티
    iikSetElement,   // 집합(set)의 원소 — 체크박스
    iikEvent         // tkMethod — 이벤트 탭에 표시
  );

  /// <summary>인스펙터 표시 페이지(탭).</summary>
  TSCInspectorPage = (
    ipProperties,
    ipEvents
  );

  /// <summary>인스펙터 일반 오류.</summary>
  ESCInspectorError = class(Exception);
  /// <summary>값 변환/설정 오류. 정상 입력 검증에는 사용하지 않는다(파싱 실패는 Boolean 반환).</summary>
  ESCInspectorValueError = class(ESCInspectorError);

  TSCInspectorItem = class;
  TSCInspectorItemList = TObjectList<TSCInspectorItem>;

  /// <summary>
  ///   인스펙터 항목 노드. 부모/자식 링크를 갖는 실제 트리이며, 자식은 소유(TObjectList)한다.
  ///   원본 zObjInspector 의 레코드 + raw 포인터(PPropItem) 방식은 dangling 을 유발해 폐기했다.
  /// </summary>
  TSCInspectorItem = class
  private
    FCaption: string;
    FChildren: TSCInspectorItemList;
    FChildrenBuilt: Boolean;
    FData: TObject;
    FExpandable: Boolean;
    FExpanded: Boolean;
    FInstance: TObject;
    FKind: TSCInspectorItemKind;
    FLevel: Integer;
    FMatchesFilter: Boolean;
    FName: string;
    FParent: TSCInspectorItem;
    FPropTypeInfo: PTypeInfo;
    FQualifiedName: string;
    FReadOnly: Boolean;
    FRttiProp: TRttiProperty;
    FSetOrdinal: Integer;

    function  GetHasChildren: Boolean;
  public
    constructor Create(AParent: TSCInspectorItem);
    destructor Destroy; override;

    /// <summary>자식 노드를 만들어 Children 에 추가하고 반환합니다(Level 자동 계산).</summary>
    function  AddChild: TSCInspectorItem;
    /// <summary>조상 체인에 AInstance 와 같은 인스턴스가 이미 있는지(순환 참조 검사).</summary>
    function  HasAncestorInstance(AInstance: TObject): Boolean;

    /// <summary>인스펙터에 보이는 이름.</summary>
    property Caption: string read FCaption write FCaption;
    /// <summary>자식 항목 목록. 지연 확장 전에는 비어 있습니다.</summary>
    property Children: TSCInspectorItemList read FChildren;
    /// <summary>자식이 이미 생성되었는지(지연 확장 플래그).</summary>
    property ChildrenBuilt: Boolean read FChildrenBuilt write FChildrenBuilt;
    /// <summary>프로바이더 전용 슬롯. 노드가 소유하지 않는다(해제 책임은 프로바이더).</summary>
    property Data: TObject read FData write FData;
    /// <summary>펼칠 수 있는 항목인지 여부.</summary>
    property Expandable: Boolean read FExpandable write FExpandable;
    /// <summary>펼쳐져 있는지 여부.</summary>
    property Expanded: Boolean read FExpanded write FExpanded;
    /// <summary>자식 항목이 있는지 여부.</summary>
    property HasChildren: Boolean read GetHasChildren;
    /// <summary>이 프로퍼티를 실제로 소유한 객체.</summary>
    property Instance: TObject read FInstance write FInstance;
    /// <summary>항목 종류(프로퍼티 또는 set 원소 등).</summary>
    property Kind: TSCInspectorItemKind read FKind write FKind;
    /// <summary>부모 기준으로 자동 계산된 깊이.</summary>
    property Level: Integer read FLevel;
    /// <summary>현재 필터에 부합하는지(필터가 비면 항상 True).</summary>
    property MatchesFilter: Boolean read FMatchesFilter write FMatchesFilter;
    /// <summary>프로퍼티 이름.</summary>
    property Name: string read FName write FName;
    /// <summary>부모 항목. 최상위 항목이면 nil 입니다.</summary>
    property Parent: TSCInspectorItem read FParent;
    /// <summary>프로퍼티의 RTTI 타입 정보. 에디터를 고를 때 씁니다.</summary>
    property PropTypeInfo: PTypeInfo read FPropTypeInfo write FPropTypeInfo;
    /// <summary>확장 상태 보존 키. 트리 구성에는 사용하지 않는다(원본의 QName 정렬 트릭 폐기).</summary>
    property QualifiedName: string read FQualifiedName write FQualifiedName;
    /// <summary>쓰기가 막힌 프로퍼티인지 여부.</summary>
    property ReadOnly: Boolean read FReadOnly write FReadOnly;
    /// <summary>프로퍼티의 RTTI 정보. RTTI 소스가 값을 읽고 쓸 때 씁니다.</summary>
    property RttiProp: TRttiProperty read FRttiProp write FRttiProp;
    /// <summary>iikSetElement 의 원소 서수. 그 외에는 -1.</summary>
    property SetOrdinal: Integer read FSetOrdinal write FSetOrdinal;
  end;

  /// <summary>
  ///   인스펙터에 항목과 값을 공급하는 프로바이더. 기본 구현은 TSCRttiInspectorSource(RTTI)와
  ///   TSCManualInspectorSource(수동 항목).
  /// </summary>
  ISCInspectorSource = interface
    ['{3C7F1B26-9A44-4E1D-9E3F-5B7C2D8A6E11}']
    /// <summary>인스펙터에 부착합니다. AInspector 는 TSCCustomObjectInspector 입니다.</summary>
    procedure Attach(AInspector: TComponent);
    /// <summary>인스펙터에서 떼어 냅니다. Attach 의 반대입니다.</summary>
    procedure Detach;
    /// <summary>최상위 항목을 AItems 에 채웁니다(AItems 는 호출자 소유, 이미 비워져 있음).</summary>
    procedure BuildRoot(AItems: TSCInspectorItemList);
    /// <summary>AItem 의 자식을 생성합니다(확장 시점 지연 호출). 순환은 프로바이더가 차단합니다.</summary>
    procedure BuildChildren(AItem: TSCInspectorItem);
    /// <summary>AItem 의 현재 값을 돌려줍니다.</summary>
    function  GetValue(AItem: TSCInspectorItem): TValue;
    /// <summary>값을 설정합니다. 실패 시 False(예외를 던지지 않습니다).</summary>
    function  SetValue(AItem: TSCInspectorItem; const AValue: TValue): Boolean;
    /// <summary>값 셀에 표시할 문자열. 읽기 실패 시 '(읽기 불가)'.</summary>
    function  GetValueText(AItem: TSCInspectorItem): string;
    /// <summary>AItem 이 읽기 전용인지 돌려줍니다.</summary>
    function  IsReadOnly(AItem: TSCInspectorItem): Boolean;
    /// <summary>값이 기본값과 같은지(다르면 볼드 + nondefault 색).</summary>
    function  IsDefaultValue(AItem: TSCInspectorItem): Boolean;
  end;

  /// <summary>항목 단위 veto 이벤트. False 를 반환하면 동작을 취소합니다.</summary>
  TSCInspectorItemEvent = function(ASender: TObject; AItem: TSCInspectorItem): Boolean of object;
  /// <summary>표시 이름 치환.</summary>
  TSCInspectorCaptionEvent = function(ASender: TObject; AItem: TSCInspectorItem): string of object;
  /// <summary>값 설정 직전. False 반환 시 취소, AValue 를 변조할 수 있습니다.</summary>
  TSCInspectorSetValueEvent = function(ASender: TObject; AItem: TSCInspectorItem; var AValue: TValue): Boolean of object;
  /// <summary>이벤트 탭에서 행을 더블클릭했을 때(폼 디자이너 연동).</summary>
  TSCInspectorEventDblClick = procedure(ASender: TObject; const AEventName: string) of object;
  /// <summary>스플리터 위치 변경. APos 를 보정할 수 있습니다.</summary>
  TSCInspectorSplitterEvent = procedure(ASender: TObject; var APos: Integer) of object;

implementation

{$REGION 'TSCInspectorItem'}
constructor TSCInspectorItem.Create(AParent: TSCInspectorItem);
begin
  inherited Create;
  FParent := AParent;
  FChildren := TSCInspectorItemList.Create(True);
  FSetOrdinal := -1;
  FMatchesFilter := True;
  if Assigned(AParent) then
  begin
    FLevel := AParent.Level + 1;
  end
  else
  begin
    FLevel := 0;
  end;
end;

destructor TSCInspectorItem.Destroy;
begin
  FreeAndNil(FChildren);
  inherited;
end;

function TSCInspectorItem.AddChild: TSCInspectorItem;
begin
  Result := TSCInspectorItem.Create(Self);
  FChildren.Add(Result);
end;

function TSCInspectorItem.GetHasChildren: Boolean;
begin
  Result := FChildren.Count > 0;
end;

function TSCInspectorItem.HasAncestorInstance(AInstance: TObject): Boolean;
begin
  Result := False;
  if not Assigned(AInstance) then
  begin
    Exit;
  end;

  var LNode := FParent;
  while Assigned(LNode) do
  begin
    if LNode.Instance = AInstance then
    begin
      Result := True;
      Exit;
    end;

    LNode := LNode.Parent;
  end;
end;
{$ENDREGION}

end.
