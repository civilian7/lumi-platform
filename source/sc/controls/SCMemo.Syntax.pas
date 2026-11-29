/// <summary>
///   줄 안에서 <b>색을 나눠 칠할 수 있는</b> 메모.
/// </summary>
/// <remarks>
///   주의: <b>텍스트 에디터 엔진을 들이지 않으려고 둔 것</b>입니다. 가사의 시각 표시,
///   <c>키=값</c> 설정, 로그 수준처럼 <b>규칙이 한두 개뿐인</b> 강조에 편집기 하나를
///   통째로 링크하고 하이라이터 정의 파일까지 배포하는 것은 값이 맞지 않습니다.
///   <para>여기서는 <see cref="TSCSyntaxMemo.LineRuns"/> 하나만 재정의하면 되고,
///   편집·선택·캐럿·IME·되돌리기는 <c>TSCMemo</c> 것을 그대로 씁니다.</para>
///
///   주의: <b>토큰을 나누는 일은 파생이 합니다.</b> 이 유닛은 문법을 하나도 모릅니다 —
///   알기 시작하면 결국 하이라이터 정의 형식을 만들게 되고, 그러면 처음에 피하려던
///   것으로 돌아갑니다.
/// </remarks>
unit SCMemo.Syntax;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.UITypes,
  SCMemo;
{$ENDREGION}

type
  /// <summary>한 줄 안에서 <b>색이 다른 토막</b> 하나.</summary>
  TSCSyntaxRun = record
    /// <summary>줄 안에서의 시작 열. <b>0 기준</b>입니다.</summary>
    Start: Integer;
    /// <summary>글자 수.</summary>
    Length: Integer;
    /// <summary>이 토막의 글자색.</summary>
    Color: TColor;
  end;

  TSCSyntaxRuns = TArray<TSCSyntaxRun>;

  /// <summary>
  ///   줄마다 색 토막을 물어보고 그대로 칠하는 메모.
  /// </summary>
  /// <remarks>
  ///   주의: <see cref="LineRuns"/> 를 재정의하지 않으면 <c>TSCMemo</c> 와 똑같이 동작합니다.
  /// </remarks>
  TSCSyntaxMemo = class(TSCMemo)
  protected
    /// <summary>
    ///   이 줄을 어떻게 칠할지 돌려줍니다. <b>빈 배열이면 평소대로 한 색</b>입니다.
    /// </summary>
    /// <param name="ALine">논리 줄 번호(<c>Lines</c> 의 인덱스).</param>
    /// <param name="AText">그 줄 전체의 글.</param>
    /// <remarks>
    ///   주의: <b>줄 전체를 기준으로</b> 돌려주면 됩니다 — 줄바꿈으로 잘린 조각은 이 클래스가
    ///    알아서 잘라 씁니다.
    ///   주의: 겹치지 않게, <b>시작 열 오름차순</b>으로 돌려주십시오. 겹치면 뒤엣것이 이깁니다.
    ///   주의: 칠하지 않은 자리는 본문 색으로 남습니다 — 전부를 덮을 필요가 없습니다.
    ///   주의: <b>그리는 동안</b> 불립니다. 여기서 파일을 읽거나 망을 타지 마십시오.
    /// </remarks>
    function  LineRuns(ALine: Integer; const AText: string): TSCSyntaxRuns; virtual;

    procedure DrawRowText(const AText: string; AX, AY: Integer; AColor: TColor;
      ALine, AStartCol: Integer); override;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  SCDirect2D;
{$ENDREGION}

{$REGION 'TSCSyntaxMemo'}

function TSCSyntaxMemo.LineRuns(ALine: Integer; const AText: string): TSCSyntaxRuns;
begin
  Result := nil;
end;

procedure TSCSyntaxMemo.DrawRowText(const AText: string; AX, AY: Integer;
  AColor: TColor; ALine, AStartCol: Integer);
begin
  var LRuns := LineRuns(ALine, Lines[ALine]);

  { 꺼진 메모는 강조를 덮지 않는다 — 나머지만 흐려져 반쯤 켜진 것처럼 보였다. }
  if (System.Length(LRuns) = 0) or not Enabled then
  begin
    inherited DrawRowText(AText, AX, AY, AColor, ALine, AStartCol);
    Exit;
  end;

  {
    주의: <b>바탕을 먼저 한 번에 그린다.</b> 칠하지 않은 자리를 토막마다 계산해 메우면
     경계에서 커닝이 끊겨 글자 사이가 벌어진다 — 온전한 줄을 한 번 그리고, 색이 다른
     토막만 그 위에 덮어쓰는 편이 자리도 정확하고 코드도 짧다.
  }
  inherited DrawRowText(AText, AX, AY, AColor, ALine, AStartCol);

  var LRowLen := System.Length(AText);

  for var LRun in LRuns do
  begin
    {
      줄 전체 기준의 토막을 <b>이 시각행의 창</b>으로 자른다 — 줄바꿈으로 잘린 조각에는
      그 일부만 걸리거나 아예 안 걸릴 수 있다.
    }
    var LFrom := Max(LRun.Start - AStartCol, 0);
    var LTo := Min(LRun.Start + LRun.Length - AStartCol, LRowLen);

    if LTo <= LFrom then
    begin
      Continue;
    end;

    {
      주의: <b>폭은 잘라 재지 않고 <u>줄 앞에서부터</u> 잰다.</b> 조각을 따로 재면 커닝이
       경계에서 끊겨 덮어쓴 글자가 원래 자리에서 1~2px 어긋난다 — 두 번 그린 것이
       그대로 드러난다(선택 배경도 같은 이유로 이렇게 잰다).
    }
    var LX := AX + Round(D2D.TextPrefixWidth(AText, LFrom));

    D2D.DrawText(Copy(AText, LFrom + 1, LTo - LFrom), LX, AY, LRun.Color);
  end;
end;

{$ENDREGION}

end.
