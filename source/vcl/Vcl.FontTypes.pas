unit Vcl.FontTypes;

// 폰트 서식 컨트롤 공용 열거형·이벤트 시그니처.
// Vcl.Bar 와 신규 폰트 컨트롤(Vcl.FontComboBox/Vcl.FontStyleGroup)이 공유한다.

interface

{$REGION 'uses'}
uses
  System.UITypes;   // TColor
{$ENDREGION}

type
  /// <summary>글꼴 스타일 속성(다중 토글 대상).</summary>
  TFontFeature = (
    ffBold,
    ffItalic,
    ffUnderline,
    ffStrikeout,
    ffSuperscript,
    ffSubscript
  );
  /// <summary>굵게, 기울임 등 함께 적용할 수 있는 글꼴 스타일 속성의 집합.</summary>
  TFontFeatures = set of TFontFeature;

  /// <summary>글꼴 스타일 속성의 현지화된 표시 이름을 반환하는 레코드 헬퍼.</summary>
  TFontFeatureHelper = record helper for TFontFeature
    /// <summary>속성의 한글 표시 이름을 반환합니다.</summary>
    function ToString: string;
  end;

  /// <summary>색상 대상 구분(글자색/배경색).</summary>
  TColorKind = (
    ckForeground,
    ckBackground
  );

  /// <summary>글꼴명 변경 이벤트.</summary>
  TFontNameEvent = procedure(Sender: TObject; const AName: string) of object;
  /// <summary>글꼴 크기 변경 이벤트.</summary>
  TFontSizeEvent = procedure(Sender: TObject; ASize: Double) of object;
  /// <summary>글꼴 속성 토글 이벤트.</summary>
  TFontFeatureEvent = procedure(Sender: TObject; AFeature: TFontFeature; AOn: Boolean) of object;
  /// <summary>글자색/배경색 변경 이벤트.</summary>
  TFontColorEvent = procedure(Sender: TObject; AKind: TColorKind; AColor: TColor) of object;

implementation

{$REGION 'uses'}
uses
  System.Lang;   { SLang — 스타일 이름은 폰트 도구모음에 그대로 보인다(A 경로) }
{$ENDREGION}

{ TFontFeatureHelper }

function TFontFeatureHelper.ToString: string;
begin
  case Self of
    ffBold:
      Result := SLang('font.style.bold');
    ffItalic:
      Result := SLang('font.style.italic');
    ffUnderline:
      Result := SLang('font.style.underline');
    ffStrikeout:
      Result := SLang('font.style.strikeout');
    ffSuperscript:
      Result := SLang('font.style.superscript');
    ffSubscript:
      Result := SLang('font.style.subscript');
  else
    Result := '';
  end;
end;

end.
