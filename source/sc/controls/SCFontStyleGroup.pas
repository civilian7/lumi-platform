unit SCFontStyleGroup;

// 글꼴 속성(굵게/기울임/…) 다중 토글 그룹. TSCButtonGroup(bgmMultiToggle) 특화.

interface

{$REGION 'uses'}
uses
  System.Classes,
  SCButtonGroup,
  SCFontTypes;
{$ENDREGION}

type
  /// <summary>
  ///   글꼴 스타일 6종을 독립 토글하는 버튼 그룹. 각 항목은 SVG 아이콘으로 표시되며,
  ///   토글 시 typed OnFeatureToggle 이벤트를 발생시킵니다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCFontStyleGroup = class(TSCButtonGroup)
  private
    FUpdating: Boolean;   // Features 세팅 중 이벤트 억제

    FOnFeatureToggle: TSCFontFeatureEvent;

    function  GetFeatures: TSCFontFeatures;
    procedure SetFeatures(AValue: TSCFontFeatures);
    procedure HandleItemClick(ASender: TObject; AIndex: Integer; AItem: TSCButtonGroupItem);
  protected
    /// <summary>생성자가 서식 단추 여섯을 만든다.</summary>
    /// <returns>항상 True.</returns>
    function  HasDefaultItems: Boolean; override;
    /// <summary>기본 단추 여섯 그대로면(눌림 포함) <c>.dfm</c> 에 쓰지 않는다.</summary>
    /// <returns>하나라도 다르면 True.</returns>
    function  IsItemsStored: Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>지정 속성의 켜짐 상태를 설정합니다(이벤트 미발생).</summary>
    procedure SetFeature(AFeature: TSCFontFeature; AOn: Boolean);

    /// <summary>현재 켜진 속성 집합. 설정 시 각 항목 Down 을 반영하며 이벤트를 발생시키지 않습니다.</summary>
    property Features: TSCFontFeatures read GetFeatures write SetFeatures;
  published
    /// <summary>서식 단추는 저마다 켜고 끈다 — 기본이 다중 토글이다.</summary>
    property Mode default bgmMultiToggle;
    /// <summary>사용자가 속성 버튼을 토글할 때 발생합니다.</summary>
    property OnFeatureToggle: TSCFontFeatureEvent read FOnFeatureToggle write FOnFeatureToggle;
  end;

implementation

const
  { Ord(TSCFontFeature) 순서와 일치.
    주의: 이름은 <b>SCSvg 의 내장 아이콘 이름</b>(format-*)과 정확히 같아야 한다. 항목
    캡션이 빈 문자열이라, 내장에 없는 이름(접두어 없는 'bold' 등)을 쓰면 <b>버튼 6개가
    통째로 빈칸</b>이 된다(무엇을 누르는 버튼인지 알 수 없다).
    앱이 자기 아이콘으로 바꾸려면 생성 후 Items[I].IconName 을 대입하면 된다. }
  CFeatureIcons: array[TSCFontFeature] of string = (
    'format-bold',
    'format-italic',
    'format-underline',
    'format-strikethrough',
    'format-superscript',
    'format-subscript'
  );

constructor TSCFontStyleGroup.Create(AOwner: TComponent);
begin
  inherited;

  Mode := bgmMultiToggle;
  for var LFeature := Low(TSCFontFeature) to High(TSCFontFeature) do
  begin
    var LItem := Items.Add('', CFeatureIcons[LFeature]);
    LItem.Tag := Ord(LFeature);
  end;

  OnItemClick := HandleItemClick;
end;

function TSCFontStyleGroup.HasDefaultItems: Boolean;
begin
  Result := True;
end;

function TSCFontStyleGroup.IsItemsStored: Boolean;
begin
  if Items.Count <> Ord(High(TSCFontFeature)) + 1 then
  begin
    Exit(True);
  end;

  for var LFeature := Low(TSCFontFeature) to High(TSCFontFeature) do
  begin
    var LItem := Items[Ord(LFeature)];
    if (LItem.Caption <> '') or (LItem.IconName <> CFeatureIcons[LFeature]) or (LItem.Tag <> Ord(LFeature))
      or LItem.Down or not LItem.Enabled or (LItem.ImageIndex <> -1) then
    begin
      Exit(True);
    end;
  end;

  Result := False;
end;

function TSCFontStyleGroup.GetFeatures: TSCFontFeatures;
begin
  Result := [];
  for var I := 0 to Items.Count - 1 do
  begin
    if Items[I].Down then
    begin
      Include(Result, TSCFontFeature(Items[I].Tag));
    end;
  end;
end;

procedure TSCFontStyleGroup.SetFeatures(AValue: TSCFontFeatures);
begin
  FUpdating := True;
  try
    for var I := 0 to Items.Count - 1 do
    begin
      Items[I].Down := TSCFontFeature(Items[I].Tag) in AValue;
    end;
  finally
    FUpdating := False;
  end;
end;

procedure TSCFontStyleGroup.SetFeature(AFeature: TSCFontFeature; AOn: Boolean);
begin
  var LFeatures := GetFeatures;
  if AOn then
  begin
    Include(LFeatures, AFeature);
  end
  else
  begin
    Exclude(LFeatures, AFeature);
  end;

  SetFeatures(LFeatures);
end;

procedure TSCFontStyleGroup.HandleItemClick(ASender: TObject; AIndex: Integer; AItem: TSCButtonGroupItem);
begin
  if FUpdating then
  begin
    Exit;
  end;

  // ToggleItem 이 MouseUp 경로에서 OnItemClick 발화 전에 Down 을 이미 반전하므로
  // AItem.Down 은 토글 반영 후(최신) 값이다.
  if Assigned(FOnFeatureToggle) then
  begin
    FOnFeatureToggle(Self, TSCFontFeature(AItem.Tag), AItem.Down);
  end;
end;

end.
