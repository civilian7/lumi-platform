unit TextEditor.SCSnippet;

{$I TextEditor.Defines.inc}

(*
  TextEditor.SCSnippet — Monaco/LSP 스니펫 Tier 2 엔진
  ===================================================
  $1/$2/$0 탭스톱, ${1:default} 플레이스홀더, 미러(동일 $N 다중 출현 동기), ${1|a,b|}
  choice(첫 옵션) 지원. 변수($TM_* 등)는 Tier 3 — 여기선 빈/리터럴 처리.

  설계 핵심: 탭스톱 값(FValues[index])을 단일 소스로 두고, Tab 이동마다 활성 필드의
  현재 텍스트를 읽어 값에 반영한 뒤 스니펫 영역 전체를 재렌더(영역 교체)한다. 이렇게
  하면 미러 동기와 편집에 따른 위치 이동이 개별 오프셋 산술 없이 일관 처리된다.
  내부 렌더 문자열은 줄바꿈을 #10 로 통일해 (line,col) 좌표 계산을 안정화한다.

  주의: GUI 동작은 컴파일 검증만 가능(헤드리스). 실제 키 입력 흐름은 런타임 확인 권장.
*)

{$REGION 'uses'}
interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  TextEditor,
  TextEditor.Types;
{$ENDREGION}

type
  TSCSnippetNodeKind = (snkText, snkStop);

  TSCSnippetNode = record
    Kind: TSCSnippetNodeKind;
    Text: string;    // snkText: 리터럴 / snkStop: (사용 안 함, 값은 FValues)
    Index: Integer;  // snkStop: 탭스톱 인덱스(0=최종)
  end;

  /// <summary>단일 스니펫 전개 세션. Editor 에 붙여 Start→Next/Prev 로 탭스톱 순회.</summary>
  TSCSnippetSession = class
  strict private
    FEditor: TTextEditor;
    FNodes: TArray<TSCSnippetNode>;
    FValues: TDictionary<Integer, string>;
    FOrder: TArray<Integer>;          // 방문 순서: 1,2,...,N, 그 다음 0
    FPrimaryOffset: TDictionary<Integer, Integer>; // 인덱스→최초 출현 char offset(0-base)
    FPrimaryLen: TDictionary<Integer, Integer>;
    FAnchor: TTextEditorTextPosition; // 삽입 시작 위치
    FRender: string;                  // 현재 렌더 문자열(#10 줄바꿈)
    FActiveOrderIdx: Integer;
    FActiveStart: TTextEditorTextPosition;
    FActive: Boolean;

    function  AdvancePos(const AAnchor: TTextEditorTextPosition; const AText: string; const ACount: Integer): TTextEditorTextPosition;
    procedure Parse(const ABody: string);
    function  Render: string;
    function  ReadActiveValue: string;
    procedure SelectStop(const AOrderPos: Integer);
  public
    constructor Create(const AEditor: TTextEditor);
    destructor Destroy; override;

    /// <summary>스니펫 본문을 파싱·삽입하고 첫 탭스톱을 활성화. 탭스톱이 없으면 평문 삽입 후 False.</summary>
    function Start(const ABody: string): Boolean;
    /// <summary>활성 필드를 확정(미러 동기)하고 다음 탭스톱으로. 최종($0/끝) 도달 시 False(세션 종료).</summary>
    function Next: Boolean;
    /// <summary>이전 탭스톱으로.</summary>
    function Prev: Boolean;
    /// <summary>세션 종료(편집 내용은 유지).</summary>
    procedure Cancel;

    property Active: Boolean read FActive;
  end;

implementation

constructor TSCSnippetSession.Create(const AEditor: TTextEditor);
begin
  inherited Create;

  FEditor := AEditor;
  FValues := TDictionary<Integer, string>.Create;
  FPrimaryOffset := TDictionary<Integer, Integer>.Create;
  FPrimaryLen := TDictionary<Integer, Integer>.Create;
end;

destructor TSCSnippetSession.Destroy;
begin
  FValues.Free;
  FPrimaryOffset.Free;
  FPrimaryLen.Free;

  inherited;
end;

function TSCSnippetSession.AdvancePos(const AAnchor: TTextEditorTextPosition;
  const AText: string; const ACount: Integer): TTextEditorTextPosition;
begin
  Result := AAnchor;
  var LIdx := 1;
  while LIdx <= ACount do
  begin
    var LCh := AText[LIdx];
    if LCh = #13 then
    begin
      Inc(Result.Line);
      Result.Char := 1;
      if (LIdx < Length(AText)) and (AText[LIdx + 1] = #10) then
        Inc(LIdx);
    end
    else
    if LCh = #10 then
    begin
      Inc(Result.Line);
      Result.Char := 1;
    end
    else
      Inc(Result.Char);
    Inc(LIdx);
  end;
end;

procedure TSCSnippetSession.Parse(const ABody: string);
var
  LBuf: TStringBuilder;
  LIndices: TList<Integer>;

  procedure FlushText;
  begin
    if LBuf.Length > 0 then
    begin
      var LNode: TSCSnippetNode;
      LNode.Kind := snkText;
      LNode.Text := LBuf.ToString;
      LNode.Index := -1;
      FNodes := FNodes + [LNode];
      LBuf.Clear;
    end;
  end;

  procedure SeedValue(const AIndex: Integer; const ADefault: string);
  begin
    if not LIndices.Contains(AIndex) then
      LIndices.Add(AIndex);

    var LExisting: string;
    if not FValues.TryGetValue(AIndex, LExisting) then
      FValues.AddOrSetValue(AIndex, ADefault)
    else
    if (LExisting = '') and (ADefault <> '') then
      FValues.AddOrSetValue(AIndex, ADefault);
  end;

  procedure AddStop(const AIndex: Integer; const ADefault: string);
  begin
    FlushText;
    var LNode: TSCSnippetNode;
    LNode.Kind := snkStop;
    LNode.Text := '';
    LNode.Index := AIndex;
    FNodes := FNodes + [LNode];
    SeedValue(AIndex, ADefault);
  end;

begin
  FNodes := nil;
  FValues.Clear;
  var LBody := ABody.Replace(#13#10, #10).Replace(#13, #10);
  LBuf := TStringBuilder.Create;
  LIndices := TList<Integer>.Create;
  try
    var LPos := 1;
    var LLen := Length(LBody);
    while LPos <= LLen do
    begin
      var LCh := LBody[LPos];

      // 이스케이프: \$ \} \\
      if (LCh = '\') and (LPos < LLen) and CharInSet(LBody[LPos + 1], ['$', '}', '\']) then
      begin
        LBuf.Append(LBody[LPos + 1]);
        Inc(LPos, 2);
        Continue;
      end;

      if LCh = '$' then
      begin
        // $123 (중괄호 없는 탭스톱)
        if (LPos < LLen) and CharInSet(LBody[LPos + 1], ['0'..'9']) then
        begin
          var LNum := '';
          Inc(LPos);
          while (LPos <= LLen) and CharInSet(LBody[LPos], ['0'..'9']) do
          begin
            LNum := LNum + LBody[LPos];
            Inc(LPos);
          end;
          AddStop(StrToInt(LNum), '');
          Continue;
        end;

        // ${...}
        if (LPos < LLen) and (LBody[LPos + 1] = '{') then
        begin
          var LClose := LBody.IndexOf('}', LPos + 1); // 0-base 결과
          if LClose >= 0 then
          begin
            var LInner := LBody.Substring(LPos + 1, LClose - (LPos + 1)); // {} 안쪽
            LInner := LInner.Substring(1); // 여는 '{' 제거
            LPos := LClose + 2; // '}' 다음(1-base)

            // 숫자로 시작 → 탭스톱
            if (LInner <> '') and CharInSet(LInner[1], ['0'..'9']) then
            begin
              var LNumEnd := 1;
              while (LNumEnd <= Length(LInner)) and CharInSet(LInner[LNumEnd], ['0'..'9']) do
                Inc(LNumEnd);
              var LIdx := StrToInt(Copy(LInner, 1, LNumEnd - 1));
              var LRest := Copy(LInner, LNumEnd, MaxInt);
              var LDefault := '';
              if LRest.StartsWith(':') then
                LDefault := LRest.Substring(1)
              else
              if LRest.StartsWith('|') then
              begin
                // ${1|a,b,c|} → 첫 옵션
                var LOpts := LRest.Trim(['|']);
                var LComma := LOpts.IndexOf(',');
                if LComma >= 0 then
                  LDefault := LOpts.Substring(0, LComma)
                else
                  LDefault := LOpts;
              end;
              AddStop(LIdx, LDefault);
            end
            else
            begin
              // 변수 ${NAME} / ${NAME:default} → Tier2: default 또는 빈값을 리터럴로
              var LColon := LInner.IndexOf(':');
              if LColon >= 0 then
                LBuf.Append(LInner.Substring(LColon + 1));
            end;
            Continue;
          end;
        end;

        // 그 외 $ → 변수명($NAME) 건너뛰기 또는 리터럴 $
        if (LPos < LLen) and CharInSet(LBody[LPos + 1], ['a'..'z', 'A'..'Z', '_']) then
        begin
          Inc(LPos);
          while (LPos <= LLen) and CharInSet(LBody[LPos], ['a'..'z', 'A'..'Z', '0'..'9', '_']) do
            Inc(LPos);
          // 변수 → Tier2: 빈값
          Continue;
        end;

        LBuf.Append('$');
        Inc(LPos);
        Continue;
      end;

      LBuf.Append(LCh);
      Inc(LPos);
    end;

    FlushText;

    // 방문 순서: 양수 오름차순 + 0 은 맨 끝
    LIndices.Sort;
    FOrder := nil;
    for var LI in LIndices do
      if LI <> 0 then
        FOrder := FOrder + [LI];
    if LIndices.Contains(0) then
      FOrder := FOrder + [0];
  finally
    LBuf.Free;
    LIndices.Free;
  end;
end;

function TSCSnippetSession.Render: string;
var
  LSB: TStringBuilder;
begin
  FPrimaryOffset.Clear;
  FPrimaryLen.Clear;
  LSB := TStringBuilder.Create;
  try
    for var LNode in FNodes do
    begin
      if LNode.Kind = snkText then
        LSB.Append(LNode.Text)
      else
      begin
        var LVal := '';
        FValues.TryGetValue(LNode.Index, LVal);
        if not FPrimaryOffset.ContainsKey(LNode.Index) then
        begin
          FPrimaryOffset.AddOrSetValue(LNode.Index, LSB.Length);
          FPrimaryLen.AddOrSetValue(LNode.Index, Length(LVal));
        end;
        LSB.Append(LVal);
      end;
    end;
    Result := LSB.ToString;
  finally
    LSB.Free;
  end;
end;

function TSCSnippetSession.ReadActiveValue: string;
begin
  var LCaret := FEditor.TextPosition;
  // 캐럿이 필드 시작보다 앞이면(비정상) 기존 값 유지
  if (LCaret.Line < FActiveStart.Line) or
    ((LCaret.Line = FActiveStart.Line) and (LCaret.Char < FActiveStart.Char)) then
    Exit(FValues[FOrder[FActiveOrderIdx]]);

  FEditor.SelectionStartPosition := FActiveStart;
  FEditor.SelectionEndPosition := LCaret;
  Result := FEditor.SelectedText;
end;

procedure TSCSnippetSession.SelectStop(const AOrderPos: Integer);
begin
  var LIdx := FOrder[AOrderPos];
  var LOff := FPrimaryOffset[LIdx];
  var LLen := FPrimaryLen[LIdx];
  var LStart := AdvancePos(FAnchor, FRender, LOff);
  var LEnd := AdvancePos(FAnchor, FRender, LOff + LLen);

  FEditor.SelectionStartPosition := LStart;
  FEditor.SelectionEndPosition := LEnd;
  FEditor.TextPosition := LEnd;
  FActiveStart := LStart;
  FActiveOrderIdx := AOrderPos;
end;

function TSCSnippetSession.Start(const ABody: string): Boolean;
begin
  Parse(ABody);
  FRender := Render;

  // 캐럿 위치에 삽입(선택이 있으면 대체)
  FAnchor := FEditor.SelectionStartPosition;
  FEditor.SelectedText := FRender;

  if Length(FOrder) = 0 then
  begin
    // 탭스톱 없음 — 평문 삽입만
    FActive := False;
    Exit(False);
  end;

  FActive := True;
  SelectStop(0);
  Result := True;
end;

function TSCSnippetSession.Next: Boolean;
begin
  if not FActive then
    Exit(False);

  // 1) 활성 필드 값 확정
  var LActiveIdx := FOrder[FActiveOrderIdx];
  var LVal := ReadActiveValue;

  // 2) 현재 버퍼 내용(렌더에서 활성 primary 만 새 값으로 치환)으로 영역 끝 계산
  var LOff := FPrimaryOffset[LActiveIdx];
  var LLen := FPrimaryLen[LActiveIdx];
  var LCurBuf := Copy(FRender, 1, LOff) + LVal + Copy(FRender, LOff + LLen + 1, MaxInt);
  var LRegionEnd := AdvancePos(FAnchor, LCurBuf, Length(LCurBuf));

  // 3) 값 반영 후 전체 재렌더(미러 동기) → 영역 교체
  FValues.AddOrSetValue(LActiveIdx, LVal);
  var LNewRender := Render;
  FEditor.SelectionStartPosition := FAnchor;
  FEditor.SelectionEndPosition := LRegionEnd;
  FEditor.SelectedText := LNewRender;
  FRender := LNewRender;

  // 4) 다음 탭스톱
  Inc(FActiveOrderIdx);
  if FActiveOrderIdx > High(FOrder) then
  begin
    Cancel;
    Exit(False);
  end;

  SelectStop(FActiveOrderIdx);

  // $0(최종)에 도달하면 캐럿만 두고 세션 종료
  if FOrder[FActiveOrderIdx] = 0 then
  begin
    FActive := False;
    Exit(False);
  end;

  Result := True;
end;

function TSCSnippetSession.Prev: Boolean;
begin
  if (not FActive) or (FActiveOrderIdx <= 0) then
    Exit(False);

  var LActiveIdx := FOrder[FActiveOrderIdx];
  var LVal := ReadActiveValue;
  var LOff := FPrimaryOffset[LActiveIdx];
  var LLen := FPrimaryLen[LActiveIdx];
  var LCurBuf := Copy(FRender, 1, LOff) + LVal + Copy(FRender, LOff + LLen + 1, MaxInt);
  var LRegionEnd := AdvancePos(FAnchor, LCurBuf, Length(LCurBuf));

  FValues.AddOrSetValue(LActiveIdx, LVal);
  var LNewRender := Render;
  FEditor.SelectionStartPosition := FAnchor;
  FEditor.SelectionEndPosition := LRegionEnd;
  FEditor.SelectedText := LNewRender;
  FRender := LNewRender;

  Dec(FActiveOrderIdx);
  SelectStop(FActiveOrderIdx);
  Result := True;
end;

procedure TSCSnippetSession.Cancel;
begin
  FActive := False;
end;

end.
