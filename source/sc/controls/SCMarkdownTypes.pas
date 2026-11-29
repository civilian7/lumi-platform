unit SCMarkdownTypes;

// 마크다운 <b>서식 갈래</b> 하나 — 위지윅 편집기와 소스 편집기가 <b>함께</b> 쓴다.
//
// 주의: <b>이 유닛이 따로 있는 까닭은 오직 하나다: 리소스를 끌고 오지 않는 것.</b>
//   <c>SCMarkdownEditor.pas</c> 에는 웹 번들이 통째로 박혀 있다(<c>{$R}</c> 로 2.1MB).
//   <c>TextEditor.SCMarkdownSource</c> 와 앱들이 <b>이 열거형 하나 때문에</b> 그 유닛을
//   <c>uses</c> 하면 스마트 링커도 그 리소스를 뺄 수 없다 — 위지윅 편집기를 한 번도
//   만들지 않는 프로그램도 <b>2.1MB 를 지고 다닌다</b>.
//
// 주의: 그래서 이 유닛에는 <b>리소스도 의존도 두지 않는다</b>. 여기에 무언가를 더하고 싶어지면
//   먼저 「그것이 <c>{$R}</c> 나 무거운 유닛을 끌고 오는가」를 묻는다 — 끌고 온다면 이 유닛의
//   존재 이유가 사라진다.

interface

type
  /// <summary>마크다운 서식 갈래 — 굵게·제목·목록·인용 따위.</summary>
  /// <remarks>주의: <b>두 화면이 같은 목록을 본다</b>: 위지윅(<c>TSCMarkdownEditor</c>)과 소스
  ///   편집기(<c>TSCMarkdownSourceEditor</c>). 하나를 더하면 양쪽을 함께 봐야 한다.</remarks>
  TSCMarkdownFormat = (
    mdfBold,
    mdfItalic,
    mdfStrike,
    mdfParagraph,
    mdfH1,
    mdfH2,
    mdfH3,
    mdfH4,
    mdfH5,
    mdfH6,
    mdfBulletList,
    mdfOrderedList,
    mdfTaskList,
    mdfLink,
    mdfCode,
    mdfCodeBlock,
    mdfQuote,
    mdfHorizontalRule
  );

  /// <summary><see cref="TSCMarkdownFormat"/> → 프로토콜의 <c>format</c> 문자열.</summary>
  TSCMarkdownFormatHelper = record helper for TSCMarkdownFormat
    /// <summary>마크다운 서식에 해당하는 프로토콜의 <c>format</c> 값을 반환한다. 정의되지 않은 서식 값에는 빈 문자열을 반환한다.</summary>
    function ToString: string;
  end;

implementation

{$REGION 'TSCMarkdownFormatHelper'}

function TSCMarkdownFormatHelper.ToString: string;
begin
  case Self of
    mdfBold: Result := 'bold';
    mdfItalic: Result := 'italic';
    mdfStrike: Result := 'strike';
    mdfParagraph: Result := 'paragraph';
    mdfH1: Result := 'h1';
    mdfH2: Result := 'h2';
    mdfH3: Result := 'h3';
    mdfH4: Result := 'h4';
    mdfH5: Result := 'h5';
    mdfH6: Result := 'h6';
    mdfBulletList: Result := 'ul';
    mdfOrderedList: Result := 'ol';
    mdfTaskList: Result := 'tasklist';
    mdfLink: Result := 'link';
    mdfCode: Result := 'code';
    mdfCodeBlock: Result := 'codeblock';
    mdfQuote: Result := 'quote';
    mdfHorizontalRule: Result := 'hr';
  else
    Result := '';
  end;
end;

{$ENDREGION}

end.
