/// <summary>
///   SCButton 계열 공용 타입·메트릭·색 리졸버. VCL 컨트롤 비의존 leaf 유닛.
/// </summary>
unit Vcl.ButtonTypes;

interface

{$REGION 'uses'}
uses
  System.Types,
  System.UITypes,
  Vcl.Style,
  Vcl.Themes,
  Vcl.Color;
{$ENDREGION}

type
  /// <summary>버튼 크기 프리셋. bsCustom(기본)은 사용자가 크기를 직접 지정한 상태 —
  ///   enum 인덱스 0 이라 필드 제로초기화 시 자동으로 bsCustom 이 된다.</summary>
  TButtonSize = (
    bsCustom,
    bsSmall,
    bsMedium,
    bsLarge
  );

  /// <summary>버튼 의미별 색 변형.</summary>
  /// <remarks>
  ///   주의: <c>bvSubtle</c> 과 <c>bvGhost</c> 는 <b>평소 모습이 같고 호버가 다르다</b> —
  ///   subtle 은 옅은 채움만, ghost 는 채움 + <b>테두리</b>까지 낸다. 상태 표시줄·툴바처럼
  ///   크롬을 걷어 낸 자리에서 「여기가 단추다」를 호버로만 알릴 때 ghost 를 쓴다.
  /// </remarks>
  TButtonVariant = (
    bvDefault,
    bvPrimary,
    bvSubtle,
    bvDanger,
    bvSuccess,
    bvGhost
  );

  /// <summary>버튼 콘텐츠 표시 형태.</summary>
  TButtonDisplay = (
    bdText,
    bdIcon,
    bdIconText,
    bdIconTextDesc
  );

  /// <summary>아이콘 배치 위치.</summary>
  TIconPosition = (
    ipLeft,
    ipRight,
    ipTop
  );

  /// <summary>사용자 지정 크기는 <c>Custom</c>, 크기 프리셋은 <c>Small</c>, <c>Medium</c>, <c>Large</c>로 변환합니다.</summary>
  TButtonSizeHelper = record helper for TButtonSize
    /// <summary>크기 프리셋 이름을 문자열로 반환합니다.</summary>
    function ToString: string;
  end;

  /// <summary>버튼 변형을 <c>Primary</c>, <c>Danger</c>, <c>Ghost</c> 같은 영문 이름으로 변환합니다.</summary>
  TButtonVariantHelper = record helper for TButtonVariant
    /// <summary>의미별 변형 이름을 문자열로 반환합니다.</summary>
    function ToString: string;
  end;

  /// <summary>텍스트, 아이콘, 아이콘과 텍스트, 설명이 있는 조합을 각각 <c>Text</c>, <c>Icon</c>, <c>IconText</c>, <c>IconTextDesc</c>로 변환합니다.</summary>
  TButtonDisplayHelper = record helper for TButtonDisplay
    /// <summary>표시 형태 이름을 문자열로 반환합니다.</summary>
    function ToString: string;
  end;

  /// <summary>아이콘의 왼쪽, 오른쪽, 위쪽 배치를 각각 <c>Left</c>, <c>Right</c>, <c>Top</c>으로 변환합니다.</summary>
  TIconPositionHelper = record helper for TIconPosition
    /// <summary>아이콘 위치를 문자열로 반환합니다.</summary>
    function ToString: string;
  end;

  /// <summary>크기 프리셋이 결정하는 메트릭 묶음.</summary>
  TButtonMetrics = record
    Height: Integer;
    PadH: Integer;
    PadV: Integer;
    Gap: Integer;
    FontSize: Integer;
    IconSize: Integer;
    Radius: Integer;
  end;

  /// <summary>상태별로 해석된 버튼 색.</summary>
  TButtonColors = record
    Bg: TColor;
    Fg: TColor;
    Border: TColor;
  end;

/// <summary>크기 프리셋의 메트릭을 반환합니다. bsCustom 은 bsMedium 값을 폴백으로 반환합니다.</summary>
function SCButtonMetrics(ASize: TButtonSize): TButtonMetrics;
/// <summary>variant×상태×활성 으로 해석된 버튼 색을 반환합니다.
///   미설정/투명은 SC_STYLE_TRANSPARENT 로 반환합니다(소비측이 미렌더 처리).
///   이 함수 자체는 컨트롤 인스턴스가 없어 캐스케이드에 직접 접근하지 않는다 — variant 별
///   오버라이드는 호출측(`TButton`/`TCustomDropDownButton`)이
///   `ResolvedPartStyle(LowerCase(AVariant.ToString), AState)` 로 별도 파트 축을 해석해
///   이 결과 위에 얹는다(`TButton::primary`처럼 variant 이름 자체가 파트 셀렉터).</summary>
function SCButtonColors(AVariant: TButtonVariant; AState: TControlStyleState; AEnabled: Boolean): TButtonColors;

/// <summary>
///   <b>기본 단추</b>(Enter 를 받는 단추)의 색. <c>button.default.*</c> 토큰을 읽습니다.
/// </summary>
/// <remarks>
///   주의: <b>「기본 단추」와 「주요 단추」는 다른 것이다.</b> 기본 단추는 <b>Enter 를 누르면
///   이것</b>이라는 <u>안내</u>이고, 주요 단추(<c>bvPrimary</c>)는 <b>이걸 누르라</b>는
///   <u>권유</u>다. <c>Default := True</c> 가 변형을 <c>bvPrimary</c> 로 바꾸면 둘이 같은
///   그림이 되어, 확인·닫기 같은 평범한 단추까지 <c>accent</c> 로 꽉 찬
///   덩어리가 되어 <b>테마에서 혼자 튄다</b>.
///   주의: 이 함수는 <c>button.default.bg</c>·<c>.fg</c>·<c>.border</c> 토큰을 읽는다 —
///   폴백이 <c>accent.subtle</c>·<c>text.link</c>·<c>border</c> 로, 옅은 강조에 글자만 강조색인
///   모양이다.
/// </remarks>
/// <param name="AState">단추 상태(보통/호버/눌림).</param>
/// <param name="AEnabled">활성 여부. False 면 상태와 무관하게 비활성 토큰.</param>
/// <returns>배경·글자·테두리 색.</returns>
function SCDefaultButtonColors(AState: TControlStyleState; AEnabled: Boolean): TButtonColors;

implementation

{$REGION 'uses'}
uses
  System.Math;
{$ENDREGION}

function TButtonSizeHelper.ToString: string;
begin
  case Self of
    bsSmall:
      Result := 'Small';
    bsMedium:
      Result := 'Medium';
    bsLarge:
      Result := 'Large';
  else
    Result := 'Custom';
  end;
end;

function TButtonVariantHelper.ToString: string;
begin
  case Self of
    bvDefault:
      Result := 'Default';
    bvPrimary:
      Result := 'Primary';
    bvSubtle:
      Result := 'Subtle';
    bvDanger:
      Result := 'Danger';
    bvGhost:
      Result := 'Ghost';
  else
    Result := 'Success';
  end;
end;

function TButtonDisplayHelper.ToString: string;
begin
  case Self of
    bdText:
      Result := 'Text';
    bdIcon:
      Result := 'Icon';
    bdIconText:
      Result := 'IconText';
  else
    Result := 'IconTextDesc';
  end;
end;

function SCButtonMetrics(ASize: TButtonSize): TButtonMetrics;
begin
  case ASize of
    bsSmall:
    begin
      Result.Height := 24;
      Result.PadH := 8;
      Result.PadV := 3;
      Result.Gap := 4;
      Result.FontSize := 9;
      Result.IconSize := 14;
      Result.Radius := ThemeMetric('radius.md', 4); // 테마 수치를 따름(flat 이면 0)
    end;
    bsLarge:
    begin
      Result.Height := 36;
      Result.PadH := 16;
      Result.PadV := 7;
      Result.Gap := 8;
      Result.FontSize := 11;
      Result.IconSize := 18;
      Result.Radius := ThemeMetric('radius.lg', 8); // 테마 수치를 따름(flat 이면 0)
    end;
  else
  begin
    // bsMedium 및 bsCustom 폴백 — DataChat 표준 dialog 버튼(80x28) 안착값
    Result.Height := 28;
    Result.PadH := 12;
    Result.PadV := 5;
    Result.Gap := 6;
    Result.FontSize := 10;
    Result.IconSize := 16;
    Result.Radius := if ThemeMetric('radius.md', 4) = 0 then 0 else 6; // 테마가 flat(반경 0)이면 0
  end;
  end;
end;

function SCButtonColors(AVariant: TButtonVariant; AState: TControlStyleState; AEnabled: Boolean): TButtonColors;
var
  LDelta: Integer;
begin
  // 비활성 — 상태 무관 disabled 토큰
  if not AEnabled then
  begin
    Result.Bg := Theme('button.disabled.bg');
    Result.Fg := Theme('button.disabled.fg');
    Result.Border := Theme('border.subtle');

    { 주의: 평소에 판이 없는 변형(Subtle·Ghost)은 꺼져도 판을 만들지 않는다 — 도구 막대의 고스트 단추가 꺼지는 순간
      회색 상자로 바뀌었다. 글자만 흐리게 한다. }
    if AVariant in [bvSubtle, bvGhost] then
    begin
      Result.Bg := SC_STYLE_TRANSPARENT;
      Result.Border := SC_STYLE_TRANSPARENT;
    end;

    Exit;
  end;

  // 밝기 델타 — 다크에서 hover 는 밝게(+), 라이트에서는 반대(기존 BtnBgColor 규칙 계승)
  LDelta := IfThen(IsDarkTheme, 1, -1);

  case AVariant of
    bvDefault:
    begin
      Result.Fg := Theme('button.fg');
      Result.Border := Theme('button.border');
      case AState of
        ssHover:
          Result.Bg := Theme('button.hover');
        ssPressed:
          Result.Bg := Theme('button.pressed');
      else
        Result.Bg := Theme('button.bg');
      end;
    end;

    bvPrimary:
    begin
      Result.Fg := Theme('text.inverse');
      case AState of
        ssHover:
          Result.Bg := Theme('accent.hover');
        ssPressed:
          Result.Bg := Theme('accent.pressed');
      else
        Result.Bg := Theme('accent');
      end;
      Result.Border := Result.Bg;
    end;

    bvSubtle:
    begin
      Result.Fg := Theme('text');
      // Subtle 은 테두리가 항상 투명 — 상태 분기 전 고정
      Result.Border := SC_STYLE_TRANSPARENT;
      case AState of
        ssHover:
          Result.Bg := Theme('button.hover');
        ssPressed:
          Result.Bg := Theme('button.pressed');
      else
        Result.Bg := SC_STYLE_TRANSPARENT;
      end;
    end;

    bvDanger:
    begin
      Result.Fg := Theme('text.inverse');
      var LBase := Theme('status.danger');
      case AState of
        ssHover:
          Result.Bg := LBase.AdjustBrightness(18 * LDelta);
        ssPressed:
          Result.Bg := LBase.AdjustBrightness(-12 * LDelta);
      else
        Result.Bg := LBase;
      end;
      // Bg 확정 후 Border 에 복사
      Result.Border := Result.Bg;
    end;

    bvGhost:
    begin
      Result.Fg := Theme('text');

      { 주의: <b>테두리는 마우스가 올라갔을 때만</b> — 이것이 subtle 과 갈리는 유일한 점이다.
        평소에 상자가 없으니 「지금 상태를 적어 둔 글자」처럼 보이지만, 마우스가 닿으면
        상자가 떠올라 누를 것임이 드러난다. }
      case AState of
        ssHover:
        begin
          Result.Bg := Theme('button.hover');
          Result.Border := Theme('button.border');
        end;
        ssPressed:
        begin
          Result.Bg := Theme('button.pressed');
          Result.Border := Theme('button.border');
        end;
      else
        Result.Bg := SC_STYLE_TRANSPARENT;
        Result.Border := SC_STYLE_TRANSPARENT;
      end;
    end;

    bvSuccess:
    begin
      Result.Fg := Theme('text.inverse');
      var LBase := Theme('status.success');
      case AState of
        ssHover:
          Result.Bg := LBase.AdjustBrightness(18 * LDelta);
        ssPressed:
          Result.Bg := LBase.AdjustBrightness(-12 * LDelta);
      else
        Result.Bg := LBase;
      end;
      // Bg 확정 후 Border 에 복사
      Result.Border := Result.Bg;
    end;
  else
    Result.Bg := Theme('button.bg');
    Result.Fg := Theme('button.fg');
    Result.Border := Theme('button.border');
  end;
end;

function SCDefaultButtonColors(AState: TControlStyleState; AEnabled: Boolean): TButtonColors;
begin
  if not AEnabled then
  begin
    Result.Bg := Theme('button.disabled.bg');
    Result.Fg := Theme('button.disabled.fg');
    Result.Border := Theme('border.subtle');

    Exit;
  end;

  Result.Fg := Theme('button.default.fg');
  Result.Border := Theme('button.default.border');

  { 호버·눌림은 기본색을 밝기로 흔든다 — bvDanger·bvSuccess 와 같은 규칙이라 단추마다
    반응이 다르게 느껴지지 않는다. }
  var LDelta := IfThen(IsDarkTheme, 1, -1);
  var LBase := Theme('button.default.bg');

  case AState of
    ssHover:
      Result.Bg := LBase.AdjustBrightness(10 * LDelta);
    ssPressed:
      Result.Bg := LBase.AdjustBrightness(-8 * LDelta);
  else
    Result.Bg := LBase;
  end;
end;

function TIconPositionHelper.ToString: string;
begin
  case Self of
    ipLeft:
      Result := 'Left';
    ipRight:
      Result := 'Right';
  else
    Result := 'Top';
  end;
end;

end.
