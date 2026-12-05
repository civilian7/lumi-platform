{ 마크다운 린터 — <c>sc_mdlint.dll</c>(rumdl, MIT) 래퍼이자 <see cref="ILinter"/> 구현.

  주의: <b>규칙을 우리가 쓰지 않는다.</b> markdownlint 호환 규칙 85개를 그대로 쓴다. 규칙은 한 번
  쓰고 끝나는 물건이 아니라 상류가 계속 고치는 물건이고, 이름(MD009·MD012 …)이 널리 알려져
  있어 사용자가 무슨 뜻인지 <b>검색할 수 있다</b>. 손으로 옮겨 적으면 그 둘을 다 잃는다.

  주의: <b>기본은 「선별」이다 — 상류 기본값이 아니다.</b> rumdl 은 85개를 전부 켠 채 출발하는데,
  그중에는 취향(제목 스타일 통일·줄 길이)과 <b>한글에서 틀리는 것</b>이 섞여 있다. 실측
  2026-09-15: <c>MD089</c> 가 「4장」을 「4 와 장 사이에 공백이 빠졌다」고 잡았다 — 영어를
  전제한 규칙이다. 밑줄이 배경이 되면 진짜 문제가 묻히므로 <see cref="SC_MDLINT_DEFAULT_RULES"/>
  만 켠 채 낸다. 더 필요하면 설정 파일로 켠다.

  주의: <b>설정은 rumdl 의 제 파일로 넘긴다</b>(<c>.rumdl.toml</c>·<c>.markdownlint.json</c>).
  우리가 형식을 번역하면 상류가 규칙을 더할 때마다 손대야 하고, 사용자가 이미 쓰던 설정이
  그대로 먹지 않는다.

  주의: <b>워커 스레드에서 돈다</b> — VCL 도 설정 싱글턴도 만지지 않는다. 필요한 값(문서 폴더·
  설정 경로)은 <b>만들 때</b> 받아 둔다. }
unit Vcl.TextEditor.MarkdownLint;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.TextEditor.CodeEditor,
  Vcl.TextEditor.Lint;
{$ENDREGION}

const
  /// <summary>기본으로 켜는 규칙 — 「고칠 수 있는 것」만.</summary>
  /// <remarks>
  ///   주의: 여기 없는 규칙은 <b>취향이거나 한글에서 틀리는 것</b>이다(유닛 머리말). 켜고 싶으면
  ///   설정 파일에 적는다 — 이 목록을 늘리는 것은 <b>모든 사용자의 화면</b>을 바꾸는 일이다.
  /// </remarks>
  SC_MDLINT_DEFAULT_RULES: array[0..10] of string = (
    'MD009',  // 줄 끝 공백
    'MD010',  // 하드 탭
    'MD011',  // 링크 괄호가 뒤집힘
    'MD012',  // 빈 줄이 너무 많음
    'MD018',  // # 뒤에 공백이 없음
    'MD019',  // # 뒤에 공백이 여럿
    'MD023',  // 제목이 들여쓰기됨
    'MD040',  // 울타리에 언어가 없음
    'MD042',  // 링크에 대상이 없음
    'MD045',  // 그림에 대체글이 없음
    'MD057'   // 가리키는 파일이 없음(옛 LM001)
  );
  { 주의: <b><c>MD047</c>(파일이 줄바꿈으로 끝나야 한다)은 일부러 뺐다.</b> 우리가 받는 것은
    <b>줄 배열</b>이라 「마지막에 줄바꿈이 있었는가」가 애초에 담겨 있지 않다 — 넣어 두었더니
    멀쩡히 줄바꿈으로 끝나는 파일에서도 <b>마지막 줄에 경고가 붙었다</b>(실측 2026-09-15).
    파일을 어떻게 쓸지는 편집기가 정하는 일이지 글쓴이가 고칠 일이 아니다. }

type
  /// <summary>마크다운 문서를 검사하는 린터.</summary>
  TMarkdownLinter = class(TInterfacedObject, ILinter)
  private
    FConfigPath: string;
    FDocFolder: string;
    function BuildConfig: string;
  public
    /// <summary>검사할 문서의 자리와 설정 파일을 받아 만든다.</summary>
    /// <param name="ADocFolder">문서 파일이 있는 폴더. 저장한 적 없는 문서면 빈 문자열
    ///   — 그러면 <c>MD057</c>(없는 파일)은 기준이 없으므로 걸지 않는다.</param>
    /// <param name="AConfigPath">rumdl 설정 파일. 빈 문자열이면 <see cref="SC_MDLINT_DEFAULT_RULES"/>
    ///   만 켠 기본 설정을 쓴다.</param>
    constructor Create(const ADocFolder: string; const AConfigPath: string = '');

    /// <summary>DLL 이 있고 부를 수 있는가.</summary>
    /// <returns>버전 문자열을 받아 오면 True.</returns>
    /// <remarks>주의: DLL 은 지연 로드라 <b>없어도 앱은 뜬다</b> — 없으면 린트만 조용히 쉰다.</remarks>
    class function Available: Boolean; static;
    /// <summary>엔진 버전(<c>sc_mdlint.dll</c>). 없으면 빈 문자열.</summary>
    class function Version: string; static;

    function Name: string;
    function Run(const ALines: TArray<string>; const ACancelled: TFunc<Boolean>): TArray<TLintIssue>;
  end;

  /// <summary>마크다운의 구조(mdast)를 읽는다 — <c>sc_mdlint.dll</c> 의 markdown-rs 파서.</summary>
  /// <remarks>
  ///   주의: <b>읽기 전용 색인이다.</b> 나무를 고쳐 다시 마크다운으로 쓰지 않는다 — 그러면 사용자의
  ///   서식(목록 기호·표 줄맞춤·빈 줄)이 전부 바뀐다. 나무로 <b>자리</b>를 찾고 편집은 원문을 잘라 한다.
  ///   <para>주의: markdown-it 확장(attrs·deflist·sup/sub·임베드)은 모른다 — 글자 노드로 나온다.
  ///   미리보기와 해석이 갈릴 수 있는 자리다.</para>
  ///   <para>설명서 전체(300KB) 한 번에 약 130ms — 필요할 때 부르는 용도다. 글자를 칠 때마다 돌리지 않는다.</para>
  /// </remarks>
  TMarkdownAst = class sealed
  public
    /// <summary>글을 mdast JSON 으로 읽는다.</summary>
    /// <param name="AText">읽을 글. 위치는 <b>이 문자열 기준</b>이다.</param>
    /// <param name="AOptionsJson">빈 문자열이면 기본값(전부 켬).
    ///   <c>{"gfm":true,"frontmatter":true,"math":true,"types":["link","image"]}</c> — 모든 키 생략 가능.
    ///   <c>types</c> 를 주면 나무 대신 그 종류의 노드만 문서 순서로 모아 <c>nodes</c> 배열에 담는다.</param>
    /// <returns><c>{"ok":true,"error":null,"root":{…}}</c> 또는 <c>{…,"nodes":[…]}</c>. 파싱이 실패하면
    ///   <c>{"ok":false,"error":"…"}</c>. DLL 이 없거나 이 함수가 없는 옛 DLL 이면 빈 문자열.</returns>
    /// <remarks>주의: 위치의 <c>offset</c> 은 <b>UTF-16 코드 단위, 0부터</b>다 — <c>Copy(AText, offset + 1, …)</c>
    ///   로 바로 자른다. <c>line</c> 은 1부터. <c>column</c> 은 없다(상류의 column 은 UTF-8 바이트라 뺐다).</remarks>
    class function Parse(const AText: string; const AOptionsJson: string = ''): string; static;
  end;

resourcestring
  STextEditorMarkdownLintDllCallFailed = '%s 를 부르지 못했습니다 — 마크다운 린트를 쉽니다 (%s)';
  STextEditorMarkdownLintDefaultConfigWriteFailed = '기본 린트 설정을 쓰지 못했습니다: %s';
  STextEditorMarkdownLintCallFailed = '마크다운 린트를 부르지 못했습니다: %s';
  STextEditorMarkdownLintResultNotJson = '린트 결과를 읽지 못했습니다(JSON 아님)';
  STextEditorMarkdownLintLintFailed = '마크다운 린트 실패(%d): %s';
  STextEditorMarkdownLintNoReason = '까닭 없음';
  { 마크다운 린트 규칙별 표시 문구 — 규칙 id(MD009 등)는 키로 그대로 두고 문구만 옮긴다. }
  STextEditorMarkdownLintMD009Name = '줄 끝 공백';
  STextEditorMarkdownLintMD009Detail = '줄 끝에 공백이 %s칸 있습니다 — 보이지 않지만 결과가 달라집니다.';
  STextEditorMarkdownLintMD009DetailAlt = '줄 끝에 공백이 있습니다 — 보이지 않지만 결과가 달라집니다.';
  STextEditorMarkdownLintMD010Name = '탭 문자';
  STextEditorMarkdownLintMD010Detail = '탭이 섞여 있습니다 — 보는 곳마다 너비가 달라져 줄이 어긋납니다.';
  STextEditorMarkdownLintMD011Name = '뒤집힌 링크';
  STextEditorMarkdownLintMD011Detail = '괄호 차례가 뒤집혔습니다 — 글이 먼저이고 주소가 나중입니다: [글](주소).';
  STextEditorMarkdownLintMD012Name = '연속된 빈 줄';
  STextEditorMarkdownLintMD012Detail = '빈 줄이 세 줄 넘게 잇따릅니다 — 아무리 늘려도 화면은 달라지지 않습니다.';
  STextEditorMarkdownLintMD018Name = '제목 뒤 공백 없음';
  STextEditorMarkdownLintMD018Detail = '# 뒤에 공백이 없어 <b>제목으로 읽히지 않습니다</b> — 그냥 글자로 나옵니다.';
  STextEditorMarkdownLintMD019Name = '제목 뒤 공백 과다';
  STextEditorMarkdownLintMD019Detail = '# 뒤 공백이 여럿입니다 — 한 칸이면 됩니다.';
  STextEditorMarkdownLintMD023Name = '제목 들여쓰기';
  STextEditorMarkdownLintMD023Detail = '제목이 줄 맨 앞에서 시작하지 않습니다 — 들여쓴 #은 제목이 아닙니다.';
  STextEditorMarkdownLintMD040Name = '언어 없는 코드 블록';
  STextEditorMarkdownLintMD040Detail = '코드 블록에 언어가 적혀 있지 않습니다 — 구문 강조가 되지 않습니다(예: ```python).';
  STextEditorMarkdownLintMD042Name = '빈 링크';
  STextEditorMarkdownLintMD042Detail = '링크에 주소가 없습니다 — 눌러도 아무 일도 일어나지 않습니다.';
  STextEditorMarkdownLintMD045Name = '그림 설명 없음';
  STextEditorMarkdownLintMD045Detail = '그림에 대체 텍스트가 없습니다 — 화면을 읽어 주는 프로그램이 무엇인지 말할 수 없습니다.';
  STextEditorMarkdownLintMD057Name = '없는 파일';
  STextEditorMarkdownLintMD057Detail = '"%s" 파일이 없습니다';
  STextEditorMarkdownLintMD057DetailAlt = '가리키는 파일이 없습니다 — 문서를 옮기면 깨집니다.';
  { 마크다운 린트 규칙별 표시 문구 — 규칙 id(MD009 등)는 키로 그대로 두고 문구만 옮긴다. }

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.IOUtils,
  System.Character,
  System.Math,
  Vcl.Lang,
  System.JsonDataObjects,
  System.JsonHelpers,
  System.Log,
  System.DllLoader;
{$ENDREGION}

const
  SC_MDLINT_DLL = 'sc_mdlint.dll';

type
  { 규칙 하나를 사람 말로 옮긴 것. }
  TMdRuleText = record
    Rule: string;
    /// <summary>짧은 이름 — 줄 끝처럼 자리가 없는 곳에 쓴다.</summary>
    Name: PResStringRec;
    /// <summary>까닭 — <c>%s</c> 가 있으면 상류 메시지에서 뽑은 조각(따옴표 안 또는 숫자)이 들어간다.</summary>
    Detail: PResStringRec;
    /// <summary>조각을 못 뽑았을 때 쓸 문장. 비면 <see cref="Detail"/> 에서 <c>%s</c> 만 지운다.</summary>
    /// <remarks>
    ///   주의: <b>자리만 지우면 문장이 깨진다</b> — 「줄 끝에 공백이 <u>칸</u> 있습니다」가 실제로
    ///   나왔다(실측 2026-09-15). 상류가 한 칸일 때는 숫자를 말하지 않기 때문이다.
    /// </remarks>
    DetailAlt: PResStringRec;
  end;

const
  { 주의: <b>상류 메시지를 그대로 보이지 않는다.</b> rumdl 은 영어로 말한다("Trailing space found").
      규칙 이름은 만국 공통이라 그대로 두지만, <b>사람에게 보일 문장</b>은 우리 말로 적는다 —
      「무엇이 잘못됐나」보다 <b>「왜 문제인가」</b>를 적는 것이 이 표의 요점이다.
    주의: <c>SLangDef</c> 로 감싼다 — 언어 파일에 <c>mdlint.&lt;규칙&gt;.name</c> 같은 열쇠를
      넣으면 그쪽이 이긴다(사용자·앱이 문구를 덮어쓰는 자리). 기본값 자체는
      <c>SRes</c>(interface 절 resourcestring)로 지금 언어를 따라간다 — 규칙마다 열쇠가
      런타임에 조립돼(<c>'mdlint.' + Rule + '.name'</c>) 번역 파일에 미리 채울 수 없기
      때문이다(영어 지원 ②단계 Task 1 실측: 이 세 열쇠만 정적 추출이 안 됐다). 그래서
      기본값이 그 자리를 대신 언어별로 낸다 — <b>이 파일을 고치지 않아도</b> 다국어가 된다.
    주의: 여기 없는 규칙(사용자가 설정으로 켠 것)은 <b>상류 영어 문장을 그대로</b> 낸다 — 번역이
      없다고 문제를 숨기는 것이 가장 나쁘다. }
  SC_MDLINT_RULE_TEXTS: array[0..10] of TMdRuleText = (
    (Rule: 'MD009'; Name: @STextEditorMarkdownLintMD009Name;
     Detail: @STextEditorMarkdownLintMD009Detail;
     DetailAlt: @STextEditorMarkdownLintMD009DetailAlt),
    (Rule: 'MD010'; Name: @STextEditorMarkdownLintMD010Name;
     Detail: @STextEditorMarkdownLintMD010Detail),
    (Rule: 'MD011'; Name: @STextEditorMarkdownLintMD011Name;
     Detail: @STextEditorMarkdownLintMD011Detail),
    { 주의: 까닭을 <b>정확히</b> 적는다. 예전 문장은 「보는 곳마다 간격이 달라진다」였는데 <b>틀렸다</b> —
      CommonMark 4.9 는 블록 사이의 빈 줄을 <b>무시한다</b>(세 줄이든 한 줄이든 같은 HTML).
      문제는 간격이 달라지는 것이 아니라 <b>아무 일도 일어나지 않는다</b>는 것이다. }
    (Rule: 'MD012'; Name: @STextEditorMarkdownLintMD012Name;
     Detail: @STextEditorMarkdownLintMD012Detail),
    (Rule: 'MD018'; Name: @STextEditorMarkdownLintMD018Name;
     Detail: @STextEditorMarkdownLintMD018Detail),
    (Rule: 'MD019'; Name: @STextEditorMarkdownLintMD019Name;
     Detail: @STextEditorMarkdownLintMD019Detail),
    (Rule: 'MD023'; Name: @STextEditorMarkdownLintMD023Name;
     Detail: @STextEditorMarkdownLintMD023Detail),
    { 주의: <b>「울타리」는 <c>fence</c> 의 직역이었다</b>(사용자 지적 2026-09-16: 「말이 안 되는
      표현 아닌가」). 이 바닥에서 쓰는 말은 <b>코드 블록</b>이고, ``` 는 그 코드 블록을 여닫는
      표시다 — 「울타리에 언어가 없다」는 무엇을 하라는 말인지 읽는 사람이 알 수 없다. }
    (Rule: 'MD040'; Name: @STextEditorMarkdownLintMD040Name;
     Detail: @STextEditorMarkdownLintMD040Detail),
    (Rule: 'MD042'; Name: @STextEditorMarkdownLintMD042Name;
     Detail: @STextEditorMarkdownLintMD042Detail),
    { 주의: <c>alt</c> 는 「대체글」이 아니라 <b>대체 텍스트</b>다 — 스크린리더·접근성 문서가 쓰는 말이고,
      그림이 안 뜰 때 대신 보이는 글이기도 하다. }
    (Rule: 'MD045'; Name: @STextEditorMarkdownLintMD045Name;
     Detail: @STextEditorMarkdownLintMD045Detail),
    (Rule: 'MD057'; Name: @STextEditorMarkdownLintMD057Name;
     { 주의: <b>무엇이</b> 없는지를 앞세운다 — 「가리키는 파일이 없습니다: a.png」보다
       「"a.png" 파일이 없습니다」가 한눈에 읽힌다(사용자 지시 2026-09-15). }
     Detail: @STextEditorMarkdownLintMD057Detail;
     DetailAlt: @STextEditorMarkdownLintMD057DetailAlt)
  );

{$REGION 'DLL 외부 선언'}
{$WARN SYMBOL_PLATFORM OFF}
{ 주의: <c>delayed</c> 는 플랫폼 전용 지시어라 컴파일러가 W1002 를 낸다 — 이 유닛은 Windows DLL
  래퍼이므로 <b>의도한 것</b>이다. DLL 이 없어도 앱이 뜨게 하려고 일부러 지연 로드를 쓴다.
  주의: 유닛 전체가 아니라 <b>이 선언 구간만</b> 끈다. }

function sc_mdlint_version: PAnsiChar; cdecl; external SC_MDLINT_DLL delayed;

procedure sc_mdlint_free(AStr: PAnsiChar); cdecl; external SC_MDLINT_DLL delayed;

// 0=성공, -1=잘못된 인수, 1=린트 실패(AOutJson 의 error 참조)
function sc_mdlint_lint(AContent: PAnsiChar; AConfigPath: PAnsiChar; ABaseDir: PAnsiChar;
  var AOutJson: PAnsiChar): Integer; cdecl; external SC_MDLINT_DLL delayed;

// 0=성공, -1=잘못된 인수, 1=파싱 실패(AOutJson 의 error 참조)
function sc_mdlint_ast(AContent: PAnsiChar; AOptionsJson: PAnsiChar;
  var AOutJson: PAnsiChar): Integer; cdecl; external SC_MDLINT_DLL delayed;

{$WARN SYMBOL_PLATFORM ON}
{$ENDREGION}

{ 상류 메시지에서 <b>쓸 만한 조각</b> 하나를 뽑는다 — 따옴표 안이 있으면 그것, 없으면 첫 숫자.

  주의: 영어 문장을 통째로 옮기지 않고 <b>값만</b> 빼 온다. "3 trailing spaces found" 의 3 과
    "Relative link 'a.png' does not exist" 의 a.png 가 사람이 실제로 쓰는 정보이고, 나머지
    문장은 우리 말로 다시 적는 편이 낫다. }
function ExtractDetail(const AText: string): string;
begin
  Result := '';

  var LQuote := AText.IndexOf('''');

  if LQuote >= 0 then
  begin
    var LEnd := AText.IndexOf('''', LQuote + 1);

    if LEnd > LQuote then
    begin
      Exit(AText.Substring(LQuote + 1, LEnd - LQuote - 1));
    end;
  end;

  for var I := 1 to Length(AText) do
  begin
    if CharInSet(AText[I], ['0'..'9']) then
    begin
      var LStop := I;

      while (LStop <= Length(AText)) and CharInSet(AText[LStop], ['0'..'9']) do
      begin
        Inc(LStop);
      end;

      Exit(Copy(AText, I, LStop - I));
    end;
  end;
end;

{ 밑줄 자리를 <b>글 안에서 다시 찾는다</b> — 상류가 자리를 못 짚는 규칙이 있다.

  주의: <b>실측 2026-09-15</b>: <c>MD057</c> 은 <b>길이는 맞는데 시작 칸을 늘 1</b>로 준다.
    「![없는 그림](없는그림.png)」에서 대상은 10칸부터인데 1..9(=8글자)를 준다 — 길이 8은
    「없는그림.png」의 길이로 맞다. 그래서 밑줄이 <b>엉뚱한 자리에 짧게</b> 그어졌다.
  주의: <b>길이를 믿고 자리만 고친다</b> — 글 안에서 그 조각을 찾아 거기로 옮긴다. 못 찾으면
    상류 값을 그대로 둔다(고칠 근거가 없는데 옮기면 더 나빠진다).
  주의: 조각이 여럿 있으면 <b>상류가 가리킨 칸 이후</b>부터 찾는다 — 한 줄에 같은 파일이 두 번
    나올 수 있다. }
procedure RetargetRange(const ALines: TArray<string>; const APart: string;
  var ARange: TEditorRange);
begin
  if (APart = '') or (ARange.StartLine <> ARange.EndLine) then
  begin
    Exit;
  end;

  var LIndex := ARange.StartLine - 1;

  if (LIndex < 0) or (LIndex > High(ALines)) then
  begin
    Exit;
  end;

  var LLine := ALines[LIndex];
  var LFrom := Max(1, ARange.StartColumn);
  var LAt := LLine.IndexOf(APart, LFrom - 1) + 1;   { IndexOf 는 0 기준 }

  if LAt <= 0 then
  begin
    LAt := Pos(APart, LLine);
  end;

  if LAt <= 0 then
  begin
    Exit;
  end;

  ARange.StartColumn := LAt;
  ARange.EndColumn := LAt + APart.Length;
end;

{ 규칙 이름으로 우리 말 표를 찾아 <b>짧은 이름</b>과 <b>까닭</b>을 낸다.
  표에 없으면 상류 문장을 그대로 둔다(유닛의 표 주석 참조). }
procedure TranslateIssue(const ARule, AUpstream: string; out ATitle, AMessage: string);
begin
  ATitle := '';
  AMessage := AUpstream;

  for var LText in SC_MDLINT_RULE_TEXTS do
  begin
    if not SameText(LText.Rule, ARule) then
    begin
      Continue;
    end;

    ATitle := SLangDef('mdlint.' + LText.Rule + '.name', SRes(LText.Name));

    var LDetail := SLangDef('mdlint.' + LText.Rule + '.detail', SRes(LText.Detail));

    if LDetail.Contains('%s') then
    begin
      var LPart := ExtractDetail(AUpstream);

      if LPart <> '' then
      begin
        LDetail := LDetail.Replace('%s', LPart);
      end
      else
      if Assigned(LText.DetailAlt) then
      begin
        LDetail := SLangDef('mdlint.' + LText.Rule + '.detailAlt', SRes(LText.DetailAlt));
      end
      else
      begin
        { 대체 문장조차 없으면 자리만 지운다 — 「%s」가 그대로 보이는 것보다는 낫다. }
        LDetail := LDetail.Replace('%s', '');
      end;
    end;

    AMessage := LDetail;

    Exit;
  end;
end;

{ DLL 이 돌려준 문자열을 델파이 문자열로 옮기고 <b>반드시 해제한다</b>. }
function TakeString(var APtr: PAnsiChar): string;
begin
  Result := '';

  if APtr = nil then
  begin
    Exit;
  end;

  try
    { <c>PAnsiChar</c> 를 그대로 넘긴다 — NUL 까지 복사한다. 다른 DLL 래퍼(<c>SCSqlParser</c>)도
      같은 모양이다. }
    Result := UTF8ToString(APtr);
  finally
    sc_mdlint_free(APtr);
    APtr := nil;
  end;
end;

{$REGION 'TMarkdownLinter'}

constructor TMarkdownLinter.Create(const ADocFolder: string; const AConfigPath: string);
begin
  inherited Create;

  FDocFolder := ADocFolder;
  FConfigPath := AConfigPath;
end;

class function TMarkdownLinter.Available: Boolean;
begin
  Result := Version <> '';
end;

class function TMarkdownLinter.Version: string;
begin
  Result := '';

  try
    Result := UTF8ToString(sc_mdlint_version);
  except
    { 주의: DLL 이 없으면 지연 로드가 여기서 터진다 — 그게 정상 경로다. 린트가 없는 것과
      앱이 안 뜨는 것 중에서는 앞쪽이 낫다. }
    on E: Exception do
    begin
      TSCLog.Instance.Warn(SRes(@STextEditorMarkdownLintDllCallFailed, [SC_MDLINT_DLL, E.Message]), 'MarkdownLint');
    end;
  end;
end;

function TMarkdownLinter.Name: string;
begin
  Result := 'markdown';
end;

{ 기본 설정 파일을 임시 폴더에 한 번 만들어 두고 그 경로를 쓴다.

  주의: <b>규칙을 코드로 넘기지 않고 파일로 넘기는 까닭</b>: rumdl 의 설정 표면이 곧 사용자의
    설정 표면이다. 우리가 중간에 제 형식을 두면 사용자가 적은 <c>.markdownlint.json</c> 이
    먹지 않는다. 기본값도 <b>같은 길</b>로 넣어야 한 가지 경로만 검증하면 된다. }
function TMarkdownLinter.BuildConfig: string;
begin
  if FConfigPath <> '' then
  begin
    Exit(FConfigPath);
  end;

  Result := TPath.Combine(TPath.GetTempPath, 'sc_mdlint_default.toml');

  if TFile.Exists(Result) then
  begin
    Exit;
  end;

  var LText := TStringBuilder.Create;
  try
    { rumdl 설정: 먼저 전부 끄고(enable 목록만 켜기) 고를 것만 적는다. }
    LText.AppendLine('[global]');
    LText.Append('enable = [');

    for var I := Low(SC_MDLINT_DEFAULT_RULES) to High(SC_MDLINT_DEFAULT_RULES) do
    begin
      if I > Low(SC_MDLINT_DEFAULT_RULES) then
      begin
        LText.Append(', ');
      end;

      LText.Append('"').Append(SC_MDLINT_DEFAULT_RULES[I]).Append('"');
    end;

    LText.AppendLine(']');

    { 주의: <b>빈 줄은 <u>두 줄까지</u> 봐준다.</b> 상류 기본값은 한 줄인데, 두 줄은 CommonMark 에서
        <b>완전히 올바른 글</b>이고 문단을 크게 끊어 읽으려고 일부러 두는 사람이 많다.
        손으로 쓰던 린터도 두 줄까지 봐줬는데(<c>MAX_BLANK_RUN = 2</c>), 상류로 옮기면서
        <b>아무도 정하지 않은 채</b> 한 줄로 빡빡해졌다 — 그 자리를 되돌린다.
      주의: <b>세 줄부터는 여전히 낸다</b>: 빈 줄을 아무리 늘려도 <b>화면은 달라지지 않기</b>
        때문이다(CommonMark 4.9 「블록 사이의 빈 줄은 무시된다」). 넓히려고 넣은 줄이
        아무 일도 하지 않는데 그 사실이 글에서는 보이지 않는다. }
    LText.AppendLine('[MD012]');
    LText.AppendLine('maximum = 2');

    try
      TFile.WriteAllText(Result, LText.ToString, TEncoding.UTF8);
    except
      on E: Exception do
      begin
        TSCLog.Instance.Warn(SRes(@STextEditorMarkdownLintDefaultConfigWriteFailed, [E.Message]),
          'MarkdownLint');
        Result := '';   // 설정 없이 돈다 — 상류 기본값(전부 켬)이 된다
      end;
    end;
  finally
    LText.Free;
  end;
end;

function TMarkdownLinter.Run(const ALines: TArray<string>;
  const ACancelled: TFunc<Boolean>): TArray<TLintIssue>;
begin
  Result := nil;

  if ACancelled() then
  begin
    Exit;
  end;

  { 주의: DLL 은 글 <b>한 덩이</b>를 먹는다 — 줄 배열을 다시 붙인다. 줄바꿈은 <c>#10</c> 으로
    맞춘다(rumdl 이 그 셈으로 줄을 세고, 우리 줄 번호와 어긋나면 안 된다).
    주의: <b>끝에 줄바꿈을 붙인다</b> — 줄 배열에는 그 정보가 없어서, 안 붙이면 「파일이
    줄바꿈으로 끝나지 않는다」류 규칙이 늘 참이 된다(<see cref="SC_MDLINT_DEFAULT_RULES"/> 주석).
    주의: <b>마지막 줄이 이미 비어 있으면 붙이지 않는다</b>(2026-09-28) — 편집기는 「끝에 줄바꿈이 있다」를
      <b>빈 마지막 줄</b>로 드는 때가 있다(끝에서 Enter 를 쳤거나, 끝이 줄바꿈인 글을 통째로 넣었을 때).
      거기에 또 붙이면 끝에 빈 줄이 있는 것으로 읽혀 <c>MD012</c> 가 늘 떴고, 자동 교정은 지울 것이
      없어 그 경고가 사라지지 않았다. }
  var LText := string.Join(#10, ALines);

  if (Length(ALines) = 0) or (ALines[High(ALines)] <> '') then
  begin
    LText := LText + #10;
  end;
  var LContent := UTF8Encode(LText);
  var LConfig := UTF8Encode(BuildConfig);
  var LBase := UTF8Encode(FDocFolder);

  var LOut: PAnsiChar := nil;
  var LCode: Integer;

  try
    LCode := sc_mdlint_lint(PAnsiChar(LContent),
      PAnsiChar(LConfig), PAnsiChar(LBase), LOut);
  except
    on E: Exception do
    begin
      TSCLog.Instance.Warn(SRes(@STextEditorMarkdownLintCallFailed, [E.Message]),
        'MarkdownLint');
      Exit;
    end;
  end;

  var LJson := TakeString(LOut);

  if LJson = '' then
  begin
    Exit;
  end;

  { 주의: 결과를 다 받은 <b>뒤에</b> 물어본다 — 그 사이 글자를 쳤으면 이 결과는 버려진다. }
  if ACancelled() then
  begin
    Exit;
  end;

  var LRoot := TJsonHelper.TryParseObj(LJson);

  if LRoot = nil then
  begin
    TSCLog.Instance.Warn(SRes(@STextEditorMarkdownLintResultNotJson), 'MarkdownLint');
    Exit;
  end;

  try
    if not LRoot.Bool('ok', False) then
    begin
      TSCLog.Instance.Warn(SRes(@STextEditorMarkdownLintLintFailed, [LCode, LRoot.Str('error', SRes(@STextEditorMarkdownLintNoReason))]), 'MarkdownLint');
      Exit;
    end;

    var LIssues := LRoot.PathArr('issues');

    if LIssues = nil then
    begin
      Exit;
    end;

    SetLength(Result, LIssues.Count);
    var LCount := 0;

    for var I := 0 to LIssues.Count - 1 do
    begin
      var LItem := LIssues.O[I];

      if LItem = nil then
      begin
        Continue;
      end;

      var LIssue: TLintIssue;

      { 주의: 줄·칸 모두 <b>1부터</b>이고 칸은 <b>문자</b> 단위다 — DLL 쪽이 그렇게 낸다
        (바이트였다면 한글 줄에서 엉뚱한 자리가 강조된다). <c>TLintIssue</c> 와 같은 셈이라
        옮겨 담기만 한다. }
      LIssue.Range.StartLine := LItem.Int('line', 1);
      LIssue.Range.StartColumn := LItem.Int('column', 1);
      LIssue.Range.EndLine := LItem.Int('end_line', LIssue.Range.StartLine);
      LIssue.Range.EndColumn := LItem.Int('end_column', LIssue.Range.StartColumn + 1);
      LIssue.Rule := LItem.Str('rule', '');

      var LUpstream := LItem.Str('message', '');

      { 상류는 영어로 말한다 — 이름과 까닭을 우리 말로 갈라 담는다(표 주석 참조). }
      TranslateIssue(LIssue.Rule, LUpstream, LIssue.Title, LIssue.Message);

      { 주의: 상류가 따옴표로 짚어 준 조각(파일 이름 등)이 있으면 <b>글에서 그 자리를 찾아</b>
        밑줄을 옮긴다 — MD057 은 시작 칸을 늘 1 로 준다(RetargetRange 주석). }
      var LQuoted := ExtractDetail(LUpstream);

      if LQuoted.IndexOfAny(['.', '/', '\']) >= 0 then
      begin
        RetargetRange(ALines, LQuoted, LIssue.Range);
      end;

      { rumdl 의 등급은 error·warning·info 셋이고 우리 쪽은 넷(hint 가 더 있다) — 셋을 그대로
        옮기고 모르는 값만 hint 로 떨어뜨린다. 주의: 셋을 둘로 뭉개면 <b>색이 두 가지</b>가 되어
        거터·오버뷰 룰러에서 급한 것과 덜 급한 것을 가릴 수 없다. }
      var LSeverity := LItem.Str('severity', '');

      if SameText(LSeverity, 'error') then
      begin
        LIssue.Severity := esError;
      end
      else
      if SameText(LSeverity, 'warning') then
      begin
        LIssue.Severity := esWarning;
      end
      else
      if SameText(LSeverity, 'info') then
      begin
        LIssue.Severity := esInfo;
      end
      else
      begin
        LIssue.Severity := esHint;
      end;

      Result[LCount] := LIssue;
      Inc(LCount);
    end;

    SetLength(Result, LCount);
  finally
    LRoot.Free;
  end;
end;

{$ENDREGION}

{$REGION 'TMarkdownAst'}

class function TMarkdownAst.Parse(const AText: string; const AOptionsJson: string): string;
begin
  Result := '';

  var LContent := UTF8Encode(AText);
  var LOptions := UTF8Encode(AOptionsJson);
  var LOut: PAnsiChar := nil;

  try
    sc_mdlint_ast(PAnsiChar(LContent), PAnsiChar(LOptions), LOut);
  except
    { 주의: DLL 이 없거나 <b>이 함수가 없는 옛 DLL</b> 이면 지연 로드가 여기서 터진다 — 구조를 못 읽는
      것은 기능 하나가 쉬는 일이지 앱이 멈출 일이 아니다. 부르는 쪽은 빈 문자열로 안다. }
    on E: Exception do
    begin
      TSCLog.Instance.Warn(SRes(@STextEditorMarkdownLintDllCallFailed, [SC_MDLINT_DLL, E.Message]), 'MarkdownAst');
      Exit;
    end;
  end;

  { 반환 코드는 보지 않는다 — 성공·실패 모두 JSON(ok·error)으로 오고, 그 판단은 부르는 쪽이 한다. }
  Result := TakeString(LOut);
end;

{$ENDREGION}

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(System.DllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
