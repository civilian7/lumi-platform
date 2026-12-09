/// <summary>
///   수동 항목 소스 — Delphi RTTI 가 없는 대상(JS 객체, 폼 디자이너의 스크립트 컴포넌트,
///   JSON 스키마 등)을 카테고리/항목으로 채워 편집한다. 구 controls/src/SCObjectInspector.pas
///   (문자열 기반 수동 빌드)의 유효한 용례를 새 소스 아키텍처로 흡수한 것이다.
///   PropTypeInfo 가 없는 항목은 Vcl.Inspector.Editors 의 전역 폴백(RegisterFallbackInspectorEditor)
///   경유로 이 유닛의 TManualInspectorEditor 가 처리한다.
/// </summary>
unit Vcl.Inspector.Manual;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Rtti,
  System.Generics.Collections,
  Vcl.Inspector.Types,
  Vcl.Inspector.Editors;
{$ENDREGION}

type
  /// <summary>수동 프로퍼티 항목의 편집 종류.</summary>
  TManualPropKind = (
    mpkString,
    mpkInteger,
    mpkFloat,
    mpkBoolean,
    mpkEnum,
    mpkText,
    mpkEvent
  );

  /// <summary>
  ///   수동 항목의 값/옵션 홀더. TInspectorItem.Data 슬롯에 매달리지만 노드가 소유하지
  ///   않으므로(Vcl.Inspector.Types 의 Data 프로퍼티 참조) TManualInspectorSource 가
  ///   TObjectList 로 따로 소유·해제한다.
  /// </summary>
  TManualValue = class
  private
    FKind: TManualPropKind;
    FLabels: TStringList;
    FOptions: TStringList;
    FValue: string;
    FEmphasized: Boolean;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>이 항목의 편집 종류.</summary>
    property Kind: TManualPropKind read FKind write FKind;
    /// <summary>mpkEnum 일 때 Options 와 짝을 이루는 표시 라벨 목록.</summary>
    property Labels: TStringList read FLabels;
    /// <summary>mpkEnum 일 때 선택 가능한 원시 값 목록.</summary>
    property Options: TStringList read FOptions;
    /// <summary>현재 값(항상 문자열로 보관).</summary>
    property Value: string read FValue write FValue;
    /// <summary>True 면 값이 굵게 그려진다(기본값이 아님 — 예: 빌드 구성이 따로 정한 값).</summary>
    property Emphasized: Boolean read FEmphasized write FEmphasized;
  end;

  /// <summary>
  ///   Delphi RTTI 가 없는 대상을 카테고리/항목으로 채워 편집하는 소스.
  ///   AddCategory/AddProperty 로 미리 정의 트리를 구성해 두면, BuildRoot 는 매번 이 정의를
  ///   복제해 컨트롤에 넘긴다(정의 트리 자체는 소스가 계속 소유 — Source 재대입·UpdateProperties
  ///   로 BuildRoot 가 여러 번 불려도 안전하다). 값 홀더(TManualValue)는 정의/복제 노드가
  ///   함께 참조하는 별도 리스트로 소유·해제한다.
  /// </summary>
  TManualInspectorSource = class(TInterfacedObject, IInspectorSource)
  private
    FInspector: TComponent;
    FRoots: TInspectorItemList;           // 영구 정의 트리(소유) — BuildRoot 는 매번 복제해 넘긴다
    FValues: TObjectList<TManualValue>;   // Data 홀더 소유(노드는 비소유)

    function  CloneItem(ASource: TInspectorItem; AParent: TInspectorItem): TInspectorItem;
    function  ValueOf(AItem: TInspectorItem): TManualValue;
  public
    /// <summary>빈 소스를 생성합니다. AddCategory/AddProperty 로 항목을 채우세요.</summary>
    constructor Create;
    destructor Destroy; override;

    { IInspectorSource }
    /// <summary>인스펙터에 부착합니다. AInspector 는 TCustomObjectInspector 입니다.</summary>
    procedure Attach(AInspector: TComponent);
    /// <summary>인스펙터에서 분리합니다.</summary>
    procedure Detach;
    /// <summary>정의 트리를 복제해 AItems 에 채웁니다(자식까지 한 번에 채워짐 — 지연 확장 없음).</summary>
    procedure BuildRoot(AItems: TInspectorItemList);
    /// <summary>수동 소스는 하위 전개가 없다(BuildRoot 에서 이미 모든 자식을 채운다) — no-op.</summary>
    procedure BuildChildren(AItem: TInspectorItem);
    /// <summary>항목의 현재 값을 문자열 TValue 로 반환합니다.</summary>
    function  GetValue(AItem: TInspectorItem): TValue;
    /// <summary>항목에 값을 문자열로 저장합니다. 읽기전용이거나 홀더가 없으면 False.</summary>
    function  SetValue(AItem: TInspectorItem; const AValue: TValue): Boolean;
    /// <summary>값 셀 표시 문자열. mpkEnum 은 라벨, mpkBoolean 은 'True'/'False' 로 정규화합니다.</summary>
    function  GetValueText(AItem: TInspectorItem): string;
    /// <summary>항목이 읽기전용인지(AddProperty 에서 계산해 둔 값).</summary>
    function  IsReadOnly(AItem: TInspectorItem): Boolean;
    /// <summary>SetEmphasisOf 로 강조한 항목만 False(값이 굵게), 그 밖은 True.</summary>
    function  IsDefaultValue(AItem: TInspectorItem): Boolean;

    /// <summary>카테고리 항목을 최상위에 추가합니다.</summary>
    /// <param name="AName">카테고리 식별자(QualifiedName 기반, 확장 상태 보존 키).</param>
    /// <param name="ACaption">화면에 표시할 카테고리 이름.</param>
    /// <returns>추가된 카테고리 항목. AddProperty 의 ACategory 인자로 씁니다.</returns>
    function  AddCategory(const AName, ACaption: string): TInspectorItem;
    /// <summary>ACategory 아래에 수동 프로퍼티 항목을 추가합니다.</summary>
    /// <param name="ACategory">AddCategory 로 만든 부모 카테고리.</param>
    /// <param name="AName">프로퍼티 이름(표시 캡션으로도 씁니다).</param>
    /// <param name="AKind">편집 종류. mpkEnum 이면 이어서 SetEnumOptions 를 호출하세요.</param>
    /// <returns>추가된 프로퍼티 항목. SetValueOf/GetValueOf 의 AItem 인자로 씁니다.</returns>
    function  AddProperty(ACategory: TInspectorItem; const AName: string; AKind: TManualPropKind): TInspectorItem;
    /// <summary>AItem 의 현재 값을 문자열로 반환합니다(홀더가 없으면 빈 문자열).</summary>
    function  GetValueOf(AItem: TInspectorItem): string;
    /// <summary>AItem 을 mpkEnum 으로 만들고 선택 가능한 값/라벨 목록을 지정합니다.</summary>
    /// <param name="AItem">AddProperty 로 만든 항목.</param>
    /// <param name="AValues">저장될 원시 값 목록.</param>
    /// <param name="ALabels">화면에 표시할 라벨 목록. AValues 보다 짧으면 남은 항목은 값 자체를 라벨로 씁니다.</param>
    procedure SetEnumOptions(AItem: TInspectorItem; const AValues, ALabels: array of string);
    /// <summary>AItem 의 값을 문자열로 직접 설정합니다(홀더가 없으면 아무 일도 하지 않습니다).</summary>
    procedure SetValueOf(AItem: TInspectorItem; const AValue: string);
    /// <summary>AItem 의 값을 굵게(기본값이 아닌 값으로) 그릴지 정합니다.</summary>
    procedure SetEmphasisOf(AItem: TInspectorItem; AEmphasized: Boolean);
  end;

  /// <summary>
  ///   PropTypeInfo 가 없는 항목(수동 소스 항목)의 전역 폴백 에디터. AItem.Data 의
  ///   TManualValue.Kind 로 표시/편집 방식을 분기한다. Data 가 TManualValue 가 아니면
  ///   (수동 소스 항목이 아니면) 안전하게 아무 것도 하지 않는다.
  /// </summary>
  TManualInspectorEditor = class(TInspectorEditor)
  private
    /// <summary>현재 항목의 값 홀더. TManualValue 가 아니면 nil.</summary>
    function  ManualValue: TManualValue;
  public
    /// <summary>불리언 항목의 체크 상태. 불리언이 아니면 False 를 돌려준다.</summary>
    function  Checked: Boolean; override;
    /// <summary>불리언 항목의 체크 값을 뒤집어 저장한다. 불리언이 아니면 False 를 돌려준다.</summary>
    function  ExtraClick: Boolean; override;
    /// <summary>불리언 항목이면 체크박스 속성을 돌려준다.</summary>
    function  GetAttributes: TInspectorEditorAttributes; override;
    /// <summary>열거형은 드롭다운, 불리언·이벤트는 편집 없음(불리언은 체크박스로만), 그 밖은 텍스트 편집을 돌려준다.</summary>
    function  GetEditKind: TInspectorEditKind; override;
    /// <summary>열거형 항목의 선택지를 AList 에 추가한다. 라벨을 텍스트로, 원래 인덱스를 Objects 로 넣는다.</summary>
    procedure GetValues(AList: TStrings); override;
    /// <summary>입력 텍스트를 항목 종류에 맞게 검사한 뒤 값으로 저장한다. 검사에 실패하면 False 를 돌려준다.</summary>
    function  SetValueText(const AText: string): Boolean; override;
  end;

implementation

{$REGION 'uses'}
uses
  System.Log;
{$ENDREGION}

{$REGION 'TManualValue'}
constructor TManualValue.Create;
begin
  inherited Create;
  FLabels := TStringList.Create;
  FOptions := TStringList.Create;
end;

destructor TManualValue.Destroy;
begin
  FreeAndNil(FOptions);
  FreeAndNil(FLabels);
  inherited;
end;
{$ENDREGION}

{$REGION 'TManualInspectorSource'}
constructor TManualInspectorSource.Create;
begin
  inherited Create;
  FRoots := TInspectorItemList.Create(True);
  FValues := TObjectList<TManualValue>.Create(True);
end;

destructor TManualInspectorSource.Destroy;
begin
  // 주의: FValues(홀더)와 FRoots(정의 트리) 는 서로 독립 소유다 — 어느 쪽을 먼저 해제해도
  //   상대를 건드리지 않는다(Data 는 노드가 소유하지 않으므로 TInspectorItem.Destroy 가
  //   FValues 의 홀더를 건드리지 않는다).
  FreeAndNil(FValues);
  FreeAndNil(FRoots);
  inherited;
end;

procedure TManualInspectorSource.Attach(AInspector: TComponent);
begin
  FInspector := AInspector;
end;

procedure TManualInspectorSource.Detach;
begin
  FInspector := nil;
end;

procedure TManualInspectorSource.BuildRoot(AItems: TInspectorItemList);
begin
  for var LRoot in FRoots do
  begin
    AItems.Add(CloneItem(LRoot, nil));
  end;
end;

procedure TManualInspectorSource.BuildChildren(AItem: TInspectorItem);
begin
  // 수동 소스는 하위 전개가 없다 — BuildRoot(CloneItem) 에서 이미 모든 자식을 채운다.
end;

function TManualInspectorSource.CloneItem(ASource: TInspectorItem;
  AParent: TInspectorItem): TInspectorItem;
begin
  if Assigned(AParent) then
  begin
    Result := AParent.AddChild;
  end
  else
  begin
    Result := TInspectorItem.Create(nil);   // 호출자(BuildRoot)가 AItems 에 넣어 소유
  end;

  Result.Name := ASource.Name;
  Result.Caption := ASource.Caption;
  Result.Kind := ASource.Kind;
  Result.Data := ASource.Data;   // 값 홀더 공유 — 정의 노드와 복제 노드 모두 같은 TManualValue 를 가리킨다
  Result.ReadOnly := ASource.ReadOnly;
  Result.Expandable := ASource.Expandable;
  Result.Expanded := ASource.Expanded;
  Result.ChildrenBuilt := True;
  Result.QualifiedName := ASource.QualifiedName;

  for var LChild in ASource.Children do
  begin
    CloneItem(LChild, Result);
  end;
end;

function TManualInspectorSource.GetValue(AItem: TInspectorItem): TValue;
begin
  Result := TValue.Empty;
  var LValue := ValueOf(AItem);
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  Result := TValue.From<string>(LValue.Value);
end;

function TManualInspectorSource.SetValue(AItem: TInspectorItem; const AValue: TValue): Boolean;
begin
  Result := False;
  if IsReadOnly(AItem) then
  begin
    Exit;
  end;

  var LValue := ValueOf(AItem);
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  try
    LValue.Value := AValue.AsString;
    Result := True;
  except
    on E: Exception do
    begin
      TLog.Instance.Warn(Format('수동 항목 값 설정 실패: %s (%s: %s)',
        [AItem.QualifiedName, E.ClassName, E.Message]), 'Inspector');
      Result := False;   // 예외를 밖으로 던지지 않는다(포커스 전환 중 상태 꼬임 방지)
    end;
  end;
end;

function TManualInspectorSource.GetValueText(AItem: TInspectorItem): string;
begin
  Result := '';
  var LValue := ValueOf(AItem);
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  case LValue.Kind of
    mpkBoolean:
      begin
        Result := BoolToStr(SameText(LValue.Value, 'True'), True);
      end;
    mpkEnum:
      begin
        var LIdx := LValue.Options.IndexOf(LValue.Value);
        if (LIdx >= 0) and (LIdx < LValue.Labels.Count) then
        begin
          Result := LValue.Labels[LIdx];
        end
        else
        begin
          Result := LValue.Value;
        end;
      end;
  else
    Result := LValue.Value;
  end;
end;

function TManualInspectorSource.IsReadOnly(AItem: TInspectorItem): Boolean;
begin
  Result := True;
  if not Assigned(AItem) then
  begin
    Exit;
  end;

  Result := AItem.ReadOnly;
end;

function TManualInspectorSource.IsDefaultValue(AItem: TInspectorItem): Boolean;
begin
  var LValue := ValueOf(AItem);
  Result := not (Assigned(LValue) and LValue.Emphasized);
end;

procedure TManualInspectorSource.SetEmphasisOf(AItem: TInspectorItem; AEmphasized: Boolean);
begin
  var LValue := ValueOf(AItem);
  if Assigned(LValue) then
  begin
    LValue.Emphasized := AEmphasized;
  end;
end;

function TManualInspectorSource.AddCategory(const AName, ACaption: string): TInspectorItem;
begin
  Result := TInspectorItem.Create(nil);
  Result.Kind := iikCategory;
  Result.Name := AName;
  Result.Caption := ACaption;
  Result.QualifiedName := AName + '.';
  Result.Expanded := True;
  Result.Expandable := True;
  Result.ChildrenBuilt := True;   // T8 규약 — 카테고리는 즉시 자식이 채워진 것으로 표시한다
  Result.ReadOnly := True;

  FRoots.Add(Result);
end;

function TManualInspectorSource.AddProperty(ACategory: TInspectorItem; const AName: string;
  AKind: TManualPropKind): TInspectorItem;
begin
  Result := ACategory.AddChild;
  Result.Kind := iikProperty;
  Result.Name := AName;
  Result.Caption := AName;
  Result.QualifiedName := ACategory.QualifiedName + AName;
  Result.Expandable := False;
  Result.ChildrenBuilt := True;
  Result.ReadOnly := AKind = mpkEvent;   // mpkEvent 는 표시만(편집 불가)

  var LValue := TManualValue.Create;
  LValue.Kind := AKind;
  FValues.Add(LValue);   // 소유권은 FValues 가 갖는다 — Result.Data 는 비소유 참조
  Result.Data := LValue;
end;

function TManualInspectorSource.GetValueOf(AItem: TInspectorItem): string;
begin
  Result := '';
  var LValue := ValueOf(AItem);
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  Result := LValue.Value;
end;

procedure TManualInspectorSource.SetEnumOptions(AItem: TInspectorItem;
  const AValues, ALabels: array of string);
begin
  var LValue := ValueOf(AItem);
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  LValue.Kind := mpkEnum;
  LValue.Options.Clear;
  LValue.Labels.Clear;

  for var I := 0 to High(AValues) do
  begin
    LValue.Options.Add(AValues[I]);
    if I <= High(ALabels) then
    begin
      LValue.Labels.Add(ALabels[I]);
    end
    else
    begin
      LValue.Labels.Add(AValues[I]);   // 라벨이 모자라면 값 자체를 라벨로 쓴다
    end;
  end;
end;

procedure TManualInspectorSource.SetValueOf(AItem: TInspectorItem; const AValue: string);
begin
  var LValue := ValueOf(AItem);
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  LValue.Value := AValue;
end;

function TManualInspectorSource.ValueOf(AItem: TInspectorItem): TManualValue;
begin
  Result := nil;
  if not Assigned(AItem) then
  begin
    Exit;
  end;

  if not (AItem.Data is TManualValue) then
  begin
    Exit;
  end;

  Result := TManualValue(AItem.Data);
end;
{$ENDREGION}

{$REGION 'TManualInspectorEditor'}
function TManualInspectorEditor.Checked: Boolean;
begin
  Result := False;
  var LValue := ManualValue;
  if not Assigned(LValue) or (LValue.Kind <> mpkBoolean) then
  begin
    Exit;
  end;

  Result := SameText(LValue.Value, 'True');
end;

function TManualInspectorEditor.ExtraClick: Boolean;
begin
  Result := False;
  var LValue := ManualValue;
  if not Assigned(LValue) or (LValue.Kind <> mpkBoolean) then
  begin
    Exit;
  end;

  Result := SetValueRaw(TValue.From<string>(BoolToStr(not Checked, True)));
end;

function TManualInspectorEditor.GetAttributes: TInspectorEditorAttributes;
begin
  Result := [];
  var LValue := ManualValue;
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  if LValue.Kind = mpkBoolean then
  begin
    Result := [ieaCheckBox];
  end;
end;

function TManualInspectorEditor.GetEditKind: TInspectorEditKind;
begin
  Result := iekText;
  var LValue := ManualValue;
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  case LValue.Kind of
    mpkEnum:
      begin
        Result := iekDropDown;
      end;
    mpkBoolean, mpkEvent:
      begin
        Result := iekNone;   // 불리언은 체크박스로만, 이벤트는 표시만
      end;
  end;
end;

procedure TManualInspectorEditor.GetValues(AList: TStrings);
begin
  var LValue := ManualValue;
  if not Assigned(LValue) or (LValue.Kind <> mpkEnum) then
  begin
    Exit;
  end;

  for var I := 0 to LValue.Options.Count - 1 do
  begin
    var LLabelText := LValue.Options[I];
    if I < LValue.Labels.Count then
    begin
      LLabelText := LValue.Labels[I];
    end;

    AList.AddObject(LLabelText, TObject(I));
  end;
end;

function TManualInspectorEditor.ManualValue: TManualValue;
begin
  Result := nil;
  if not Assigned(Item) then
  begin
    Exit;
  end;

  if not (Item.Data is TManualValue) then
  begin
    Exit;
  end;

  Result := TManualValue(Item.Data);
end;

function TManualInspectorEditor.SetValueText(const AText: string): Boolean;
begin
  Result := False;
  var LValue := ManualValue;
  if not Assigned(LValue) then
  begin
    Exit;
  end;

  case LValue.Kind of
    mpkInteger:
      begin
        var LIntValue: Int64;
        if not TryStrToInt64(AText, LIntValue) then
        begin
          Exit;
        end;

        Result := SetValueRaw(TValue.From<string>(AText));
      end;
    mpkFloat:
      begin
        var LFloatValue: Double;
        if not TryStrToFloat(AText, LFloatValue) then
        begin
          Exit;
        end;

        Result := SetValueRaw(TValue.From<string>(AText));
      end;
    mpkString, mpkText:
      begin
        Result := SetValueRaw(TValue.From<string>(AText));
      end;
    mpkEnum:
      begin
        var LIdx := LValue.Labels.IndexOf(AText);
        if LIdx < 0 then
        begin
          LIdx := LValue.Options.IndexOf(AText);   // 라벨이 아니라 원시값이 들어온 경우도 허용
        end;

        if (LIdx < 0) or (LIdx >= LValue.Options.Count) then
        begin
          Exit;
        end;

        Result := SetValueRaw(TValue.From<string>(LValue.Options[LIdx]));
      end;
  else
    Result := False;   // mpkBoolean/mpkEvent — 텍스트 편집 불가
  end;
end;
{$ENDREGION}

initialization
  RegisterFallbackInspectorEditor(TManualInspectorEditor);

end.
