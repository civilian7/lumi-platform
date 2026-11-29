unit SCRegexMask;

(* 정규식 마스크 엔진 — 입력 중 판정을 위한 작은 정규식(Thompson NFA).

  주의: System.RegularExpressions 는 「다 맞는가」만 답한다. 마스크는 입력 <b>도중</b>에 「지금까지 친 글이 맞는 글의 앞부분이
    될 수 있는가」를 물어야 한다(안 되는 글자는 받지 않는다) — 그래서 NFA 를 직접 돈다(상태 집합이 비지 않으면 앞부분).
  주의: 지원: 글자, 이스케이프(\d \w \s \D \W \S, \x{HHHH}, \uHHHH, 특수 문자), 문자 집합 [...](범위·부정·이스케이프), ., 묶음
    (...)·(?:...), 고르기 |, 반복 * + ? {n} {n,} {n,m}. ^ 와 $ 는 마스크가 늘 전체를 보므로 무시한다.
    역참조·앞보기 같은 것은 마스크에 뜻이 없어 받지 않는다(ESCRegexMaskError). *)

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>식 문법 오류.</summary>
  ESCRegexMaskError = class(Exception);

  /// <summary>정규식 마스크 — 식을 한 번 엮어 두고 입력 글을 판정한다.</summary>
  TSCRegexMask = class
  private
    type
      { 코드 포인트 범위 — 서로게이트 쌍(이모지·확장 한자)도 글자 하나로 다룬다. }
      TRange = record
        Lo, Hi: UCS4Char;
      end;

      TStateKind = (skChar, skSplit, skMatch);

      TState = record
        Kind: TStateKind;
        { skChar — 받는 글자 집합 }
        Ranges: TArray<TRange>;
        Negated: Boolean;
        { skChar 의 다음 / skSplit 의 두 갈래 }
        Out1: Integer;
        Out2: Integer;
      end;

      TFrag = record
        Start: Integer;
        Outs: TArray<Integer>;   { 이어 붙일 자리 — 상태 번호*2 + (0=Out1, 1=Out2) }
      end;

      TNodeKind = (nkSet, nkConcat, nkAlt, nkRepeat, nkEmpty);

      TNode = class
        Kind: TNodeKind;
        Ranges: TArray<TRange>;
        Negated: Boolean;
        Children: TArray<TNode>;
        MinCount: Integer;
        MaxCount: Integer;       { -1 = 끝없음 }
        destructor Destroy; override;
      end;
  private
    FPattern: string;
    FStates: TArray<TState>;
    FStart: Integer;
    FPos: Integer;
    { 파서 }
    function Peek: Char;
    function AtEnd: Boolean;
    function Next: Char;
    function ParseAlt: TNode;
    function ParseConcat: TNode;
    function ParseRepeat: TNode;
    function ParseAtom: TNode;
    function ParseClass: TNode;
    function ParseEscape(out ARanges: TArray<TRange>; out ANegated: Boolean): Boolean;
    function ParseInt: Integer;
    { NFA }
    function NewState(AKind: TStateKind): Integer;
    procedure Patch(const AOuts: TArray<Integer>; ATarget: Integer);
    function Compile(ANode: TNode): TFrag;
    function CompileOnce(ANode: TNode): TFrag;
    procedure AddClosure(AState: Integer; var ASet: TArray<Boolean>);
    function Accepts(const AState: TState; C: UCS4Char): Boolean;
    /// <summary>패턴에서 글자 하나를 읽는다 — 서로게이트 쌍이면 둘을 합친 코드 포인트.</summary>
    function NextCodePoint(AFirst: Char): UCS4Char;
    function StatesAfter(const AText: string; out ASet: TArray<Boolean>): Boolean;
  public
    /// <summary>식을 엮는다.</summary>
    /// <exception cref="ESCRegexMaskError">문법 오류 — 까닭과 자리를 담는다.</exception>
    constructor Create(const APattern: string);
    /// <summary>이 글 뒤에 무언가를 더 쳐서 식에 맞출 수 있는가(빈 글은 늘 True).</summary>
    function IsPrefix(const AText: string): Boolean;
    /// <summary>이 글이 식에 다 맞는가.</summary>
    function IsComplete(const AText: string): Boolean;
    /// <summary>
    ///   이 글 다음에 올 수 있는 글자가 꼭 하나뿐이면 그 글자(구분자 자동 채우기) — 없거나 여럿이거나 이미 다 맞으면 #0.
    /// </summary>
    function NextForced(const AText: string): Char;
    /// <summary>마스크를 만들 때 넘긴 정규식을 그대로 돌려준다.</summary>
    property Pattern: string read FPattern;
  end;

implementation

{$REGION 'uses'}
uses
  System.Character,
  SCLang;
{$ENDREGION}

resourcestring
  SRxBadEnd = '식이 끝나지 않았습니다(%d)';
  SRxBadClose = '닫는 괄호가 없습니다(%d)';
  SRxBadRepeat = '반복할 것이 없습니다(%d)';
  SRxBadCount = '반복 횟수가 잘못됐습니다(%d)';
  SRxUnsupported = '마스크에서 쓸 수 없는 식입니다(%d)';

const
  MAX_REPEAT = 1000;

function R(Lo, Hi: UCS4Char): TSCRegexMask.TRange; overload;
begin
  Result.Lo := Lo;
  Result.Hi := Hi;
end;

function R(Lo, Hi: Char): TSCRegexMask.TRange; overload;
begin
  Result.Lo := UCS4Char(Ord(Lo));
  Result.Hi := UCS4Char(Ord(Hi));
end;

{ TSCRegexMask.TNode }

destructor TSCRegexMask.TNode.Destroy;
begin
  for var C in Children do
  begin
    C.Free;
  end;

  inherited;
end;

{ TSCRegexMask }

constructor TSCRegexMask.Create(const APattern: string);
begin
  inherited Create;
  FPattern := APattern;
  FPos := 1;

  { ^ … $ — 마스크는 늘 전체를 보므로 닻은 빈 것으로 읽는다(ParseAtom). }

  var LRoot := ParseAlt;
  try
    if not AtEnd then
    begin
      if Peek = ')' then
      begin
        raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadClose), [FPos]);
      end;

      raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadEnd), [FPos]);
    end;

    var LFrag := Compile(LRoot);
    var LMatch := NewState(skMatch);
    Patch(LFrag.Outs, LMatch);
    FStart := LFrag.Start;
  finally
    LRoot.Free;
  end;
end;

{$REGION '파서'}
function TSCRegexMask.AtEnd: Boolean;
begin
  Result := FPos > Length(FPattern);
end;

function TSCRegexMask.Peek: Char;
begin
  if FPos <= Length(FPattern) then
  begin
    Result := FPattern[FPos];
  end
  else
  begin
    Result := #0;
  end;
end;

function TSCRegexMask.Next: Char;
begin
  Result := Peek;
  Inc(FPos);
end;

function TSCRegexMask.ParseInt: Integer;
begin
  Result := -1;
  while not AtEnd and Peek.IsDigit do
  begin
    if Result < 0 then
    begin
      Result := 0;
    end;

    Result := Result * 10 + (Ord(Next) - Ord('0'));
    if Result > MAX_REPEAT then
    begin
      raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadCount), [FPos]);
    end;
  end;
end;

function TSCRegexMask.ParseAlt: TNode;
begin
  Result := ParseConcat;
  if AtEnd or (Peek <> '|') then
  begin
    Exit;
  end;

  var LAlt := TNode.Create;
  LAlt.Kind := nkAlt;
  LAlt.Children := [Result];
  { 주의: 구문 오류는 예외로 나온다 — 만들던 가지를 놓고 나가야 한다(편집기에서 패턴을 한 글자씩 칠 때마다 샜다). }
  try
    while not AtEnd and (Peek = '|') do
    begin
      Next;
      LAlt.Children := LAlt.Children + [ParseConcat];
    end;
  except
    LAlt.Free;
    raise;
  end;

  Result := LAlt;
end;

function TSCRegexMask.ParseConcat: TNode;
begin
  Result := TNode.Create;
  Result.Kind := nkConcat;
  try
    while not AtEnd and (Peek <> '|') and (Peek <> ')') do
    begin
      Result.Children := Result.Children + [ParseRepeat];
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TSCRegexMask.ParseRepeat: TNode;
begin
  Result := ParseAtom;
  try
    while not AtEnd and CharInSet(Peek, ['*', '+', '?', '{']) do
    begin
      var LMin := 0;
      var LMax := -1;
      var C := Next;
      case C of
        '*':
          begin
            LMin := 0;
            LMax := -1;
          end;
        '+':
          begin
            LMin := 1;
            LMax := -1;
          end;
        '?':
          begin
            LMin := 0;
            LMax := 1;
          end;
        '{':
          begin
            LMin := ParseInt;
            if LMin < 0 then
            begin
              raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadCount), [FPos]);
            end;

            LMax := LMin;
            if Peek = ',' then
            begin
              Next;
              LMax := ParseInt;   { 없으면 -1 = 끝없음 }
            end;

            if Next <> '}' then
            begin
              raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadCount), [FPos]);
            end;

            if (LMax >= 0) and (LMax < LMin) then
            begin
              raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadCount), [FPos]);
            end;
          end;
      end;

      { 게으른 반복(?) — 판정에는 같은 뜻이다. }
      if not AtEnd and (Peek = '?') then
      begin
        Next;
      end;

      var LRep := TNode.Create;
      LRep.Kind := nkRepeat;
      LRep.Children := [Result];
      LRep.MinCount := LMin;
      LRep.MaxCount := LMax;
      Result := LRep;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TSCRegexMask.ParseAtom: TNode;
begin
  var C := Peek;
  case C of
    '(':
      begin
        Next;
        if Peek = '?' then
        begin
          Next;
          if Next <> ':' then
          begin
            raise ESCRegexMaskError.CreateFmt(SRes(@SRxUnsupported), [FPos]);
          end;
        end;

        Result := ParseAlt;
        if Next <> ')' then
        begin
          Result.Free;
          raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadClose), [FPos]);
        end;
      end;
    '[':
      begin
        Next;
        Result := ParseClass;
      end;
    '.':
      begin
        Next;
        Result := TNode.Create;
        Result.Kind := nkSet;
        Result.Ranges := [R(#10, #10)];
        Result.Negated := True;
      end;
    '\':
      begin
        Next;
        // 이스케이프를 먼저 읽는다 — 잘못된 것이면 예외라, 노드를 먼저 만들면 샌다.
        var LNeg: Boolean;
        var LRanges: TArray<TRange>;
        ParseEscape(LRanges, LNeg);
        Result := TNode.Create;
        Result.Kind := nkSet;
        Result.Ranges := LRanges;
        Result.Negated := LNeg;
      end;
    '^', '$':
      begin
        // 주의: 닻은 어디에 있든 빈 것이다 — 맨 앞·맨 끝만 걷어 내면 갈래마다 닻을 단 패턴(「^A$|^B$」)의 안쪽
        //   닻이 글자로 읽혀 아무것도 받지 않는 마스크가 됐다.
        Next;
        Result := TNode.Create;
        Result.Kind := nkConcat;
      end;
    '*', '+', '?', '{':
      raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadRepeat), [FPos]);
  else
    begin
      Next;
      { 주의: 서로게이트 쌍은 한 글자다 — 반쪽씩 따로 맞추면 이모지 하나가 두 글자로 세어졌다. }
      var LCode := NextCodePoint(C);
      Result := TNode.Create;
      Result.Kind := nkSet;
      Result.Ranges := [R(LCode, LCode)];
    end;
  end;
end;

function TSCRegexMask.ParseEscape(out ARanges: TArray<TRange>; out ANegated: Boolean): Boolean;
begin
  Result := True;
  ANegated := False;
  var C := Next;
  case C of
    'd':
      ARanges := [R('0', '9')];
    'D':
      begin
        ARanges := [R('0', '9')];
        ANegated := True;
      end;
    'w':
      ARanges := [R('a', 'z'), R('A', 'Z'), R('0', '9'), R('_', '_'), R(#$AC00, #$D7A3)];
    'W':
      begin
        ARanges := [R('a', 'z'), R('A', 'Z'), R('0', '9'), R('_', '_'), R(#$AC00, #$D7A3)];
        ANegated := True;
      end;
    's':
      ARanges := [R(' ', ' '), R(#9, #13)];
    'S':
      begin
        ARanges := [R(' ', ' '), R(#9, #13)];
        ANegated := True;
      end;
    't':
      ARanges := [R(#9, #9)];
    'n':
      ARanges := [R(#10, #10)];
    'x', 'u':
      begin
        var LHex := '';
        if (C = 'x') and (Peek = '{') then
        begin
          Next;
          while not AtEnd and (Peek <> '}') do
          begin
            LHex := LHex + Next;
          end;

          Next;
        end
        else
        begin
          var LLen := 2;
          if C = 'u' then
          begin
            LLen := 4;
          end;

          for var I := 1 to LLen do
          begin
            LHex := LHex + Next;
          end;
        end;

        var LCode := StrToIntDef('$' + LHex, -1);
        if (LCode < 0) or (LCode > $10FFFF) then
        begin
          raise ESCRegexMaskError.CreateFmt(SRes(@SRxUnsupported), [FPos]);
        end;

        ARanges := [R(UCS4Char(LCode), UCS4Char(LCode))];
      end;
    #0:
      raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadEnd), [FPos]);
  else
    begin
      { 역참조(\1)·경계(\b) 는 마스크에 뜻이 없다. }
      if C.IsLetterOrDigit then
      begin
        raise ESCRegexMaskError.CreateFmt(SRes(@SRxUnsupported), [FPos]);
      end;

      ARanges := [R(C, C)];
    end;
  end;
end;

function TSCRegexMask.ParseClass: TNode;
begin
  Result := TNode.Create;
  Result.Kind := nkSet;
  if Peek = '^' then
  begin
    Next;
    Result.Negated := True;
  end;

  var LFirst := True;
  while True do
  begin
    if FPos > Length(FPattern) then
    begin
      Result.Free;
      raise ESCRegexMaskError.CreateFmt(SRes(@SRxBadClose), [FPos]);
    end;

    var C := Next;
    if (C = ']') and not LFirst then
    begin
      Break;
    end;

    LFirst := False;
    var LCode: UCS4Char := 0;
    if C = '\' then
    begin
      var LRanges: TArray<TRange>;
      var LNeg: Boolean;
      ParseEscape(LRanges, LNeg);
      if LNeg then
      begin
        { 집합 안의 \D 같은 부정 — 마스크 집합에서는 드물어 받지 않는다. }
        Result.Free;
        raise ESCRegexMaskError.CreateFmt(SRes(@SRxUnsupported), [FPos]);
      end;

      // 글자 하나를 낸 이스케이프(\x{AC00})는 범위의 시작일 수 있다 — [\x{AC00}-\x{D7A3}].
      if (Length(LRanges) = 1) and (LRanges[0].Lo = LRanges[0].Hi) then
      begin
        LCode := LRanges[0].Lo;
      end
      else
      begin
        Result.Ranges := Result.Ranges + LRanges;
        Continue;
      end;
    end;

    if C <> '\' then
    begin
      LCode := NextCodePoint(C);
    end;

    { 범위 a-z — 끝의 - 는 글자 그대로. }
    if (Peek = '-') and (FPos + 1 <= Length(FPattern)) and (FPattern[FPos + 1] <> ']') then
    begin
      Next;
      var LHiChar := Next;
      var LHi: UCS4Char;
      if LHiChar = '\' then
      begin
        var LRanges: TArray<TRange>;
        var LNeg: Boolean;
        ParseEscape(LRanges, LNeg);
        LHi := LRanges[0].Lo;
      end
      else
      begin
        LHi := NextCodePoint(LHiChar);
      end;

      Result.Ranges := Result.Ranges + [R(LCode, LHi)];
    end
    else
    begin
      Result.Ranges := Result.Ranges + [R(LCode, LCode)];
    end;
  end;
end;
{$ENDREGION}

{$REGION 'NFA'}
function TSCRegexMask.NewState(AKind: TStateKind): Integer;
begin
  Result := Length(FStates);
  SetLength(FStates, Result + 1);
  FStates[Result].Kind := AKind;
  FStates[Result].Out1 := -1;
  FStates[Result].Out2 := -1;
end;

procedure TSCRegexMask.Patch(const AOuts: TArray<Integer>; ATarget: Integer);
begin
  for var O in AOuts do
  begin
    if (O and 1) = 0 then
    begin
      FStates[O shr 1].Out1 := ATarget;
    end
    else
    begin
      FStates[O shr 1].Out2 := ATarget;
    end;
  end;
end;

function TSCRegexMask.Compile(ANode: TNode): TFrag;
begin
  Result := CompileOnce(ANode);
end;

function TSCRegexMask.CompileOnce(ANode: TNode): TFrag;

  function Empty: TFrag;
  begin
    { 빈 조각 — 아무것도 먹지 않는 갈래 하나. }
    var S := NewState(skSplit);
    Result.Start := S;
    Result.Outs := [S * 2, S * 2 + 1];   { 두 갈래 모두 다음으로 — Patch 가 같은 곳으로 잇는다 }
  end;

  function Star(AChild: TNode): TFrag;
  begin
    var S := NewState(skSplit);
    var F := CompileOnce(AChild);
    FStates[S].Out1 := F.Start;
    Patch(F.Outs, S);
    Result.Start := S;
    Result.Outs := [S * 2 + 1];
  end;

  function Opt(AChild: TNode): TFrag;
  begin
    var S := NewState(skSplit);
    var F := CompileOnce(AChild);
    FStates[S].Out1 := F.Start;
    Result.Start := S;
    Result.Outs := F.Outs + [S * 2 + 1];
  end;

  function Join(const A, B: TFrag): TFrag;
  begin
    Patch(A.Outs, B.Start);
    Result.Start := A.Start;
    Result.Outs := B.Outs;
  end;

begin
  case ANode.Kind of
    nkSet:
      begin
        var S := NewState(skChar);
        FStates[S].Ranges := ANode.Ranges;
        FStates[S].Negated := ANode.Negated;
        Result.Start := S;
        Result.Outs := [S * 2];
      end;

    nkConcat:
      begin
        if Length(ANode.Children) = 0 then
        begin
          Exit(Empty);
        end;

        Result := CompileOnce(ANode.Children[0]);
        for var I := 1 to High(ANode.Children) do
        begin
          Result := Join(Result, CompileOnce(ANode.Children[I]));
        end;
      end;

    nkAlt:
      begin
        Result := CompileOnce(ANode.Children[0]);
        for var I := 1 to High(ANode.Children) do
        begin
          var S := NewState(skSplit);
          var F := CompileOnce(ANode.Children[I]);
          FStates[S].Out1 := Result.Start;
          FStates[S].Out2 := F.Start;
          Result.Start := S;
          Result.Outs := Result.Outs + F.Outs;
        end;
      end;

    nkRepeat:
      begin
        var LChild := ANode.Children[0];
        var LHave := False;
        { 꼭 있어야 하는 만큼 이어 붙이고, 남은 것은 있어도 되는 것(? 의 사슬)이나 끝없는 것(*)으로. }
        for var I := 1 to ANode.MinCount do
        begin
          if LHave then
          begin
            Result := Join(Result, CompileOnce(LChild));
          end
          else
          begin
            Result := CompileOnce(LChild);
            LHave := True;
          end;
        end;

        if ANode.MaxCount < 0 then
        begin
          if LHave then
          begin
            Result := Join(Result, Star(LChild));
          end
          else
          begin
            Result := Star(LChild);
            LHave := True;
          end;
        end
        else
        begin
          for var I := ANode.MinCount + 1 to ANode.MaxCount do
          begin
            if LHave then
            begin
              Result := Join(Result, Opt(LChild));
            end
            else
            begin
              Result := Opt(LChild);
              LHave := True;
            end;
          end;
        end;

        if not LHave then
        begin
          Result := Empty;   // 반복 0번
        end;
      end;
  else
    Result := Empty;
  end;
end;

procedure TSCRegexMask.AddClosure(AState: Integer; var ASet: TArray<Boolean>);
begin
  if (AState < 0) or ASet[AState] then
  begin
    Exit;
  end;

  ASet[AState] := True;
  if FStates[AState].Kind = skSplit then
  begin
    AddClosure(FStates[AState].Out1, ASet);
    AddClosure(FStates[AState].Out2, ASet);
  end;
end;

function TSCRegexMask.NextCodePoint(AFirst: Char): UCS4Char;
begin
  if AFirst.IsHighSurrogate and (FPos <= Length(FPattern)) and FPattern[FPos].IsLowSurrogate then
  begin
    Result := UCS4Char(Char.ConvertToUtf32(AFirst, Next));
  end
  else
  begin
    Result := UCS4Char(Ord(AFirst));
  end;
end;

function TSCRegexMask.Accepts(const AState: TState; C: UCS4Char): Boolean;
begin
  var LIn := False;
  for var LRange in AState.Ranges do
  begin
    if (C >= LRange.Lo) and (C <= LRange.Hi) then
    begin
      LIn := True;
      Break;
    end;
  end;

  Result := LIn <> AState.Negated;
end;

function TSCRegexMask.StatesAfter(const AText: string; out ASet: TArray<Boolean>): Boolean;
begin
  SetLength(ASet, Length(FStates));
  AddClosure(FStart, ASet);

  { 주의: 코드 포인트 단위로 걷는다 — 반쪽씩 걸으면 「.」 이 이모지를 두 글자로 세고 반쪽짜리 글을 받았다. }
  var LPos := 1;
  while LPos <= Length(AText) do
  begin
    var C := UCS4Char(Ord(AText[LPos]));
    if AText[LPos].IsHighSurrogate and (LPos < Length(AText)) and AText[LPos + 1].IsLowSurrogate then
    begin
      C := UCS4Char(Char.ConvertToUtf32(AText[LPos], AText[LPos + 1]));
      Inc(LPos);
    end;

    Inc(LPos);
    var LNext: TArray<Boolean>;
    SetLength(LNext, Length(FStates));
    var LAny := False;
    for var I := 0 to High(FStates) do
    begin
      if ASet[I] and (FStates[I].Kind = skChar) and Accepts(FStates[I], C) then
      begin
        AddClosure(FStates[I].Out1, LNext);
        LAny := True;
      end;
    end;

    ASet := LNext;
    if not LAny then
    begin
      Exit(False);
    end;
  end;

  Result := True;
end;

function TSCRegexMask.IsPrefix(const AText: string): Boolean;
var
  LSet: TArray<Boolean>;
begin
  Result := StatesAfter(AText, LSet);
end;

function TSCRegexMask.IsComplete(const AText: string): Boolean;
var
  LSet: TArray<Boolean>;
begin
  Result := False;
  if not StatesAfter(AText, LSet) then
  begin
    Exit;
  end;

  for var I := 0 to High(FStates) do
  begin
    if LSet[I] and (FStates[I].Kind = skMatch) then
    begin
      Exit(True);
    end;
  end;
end;

function TSCRegexMask.NextForced(const AText: string): Char;
var
  LSet: TArray<Boolean>;
begin
  Result := #0;
  if not StatesAfter(AText, LSet) then
  begin
    Exit;
  end;

  for var I := 0 to High(FStates) do
  begin
    if not LSet[I] then
    begin
      Continue;
    end;

    case FStates[I].Kind of
      skMatch:
        Exit(#0);   { 여기서 끝낼 수도 있다 — 억지로 채우지 않는다 }
      skChar:
        begin
          var S := FStates[I];
          if S.Negated or (Length(S.Ranges) <> 1) or (S.Ranges[0].Lo <> S.Ranges[0].Hi) then
          begin
            Exit(#0);
          end;

          // 한 Char 에 들지 않는 글자(서로게이트 쌍)는 자동으로 채우지 않는다.
          if S.Ranges[0].Lo > $FFFF then
          begin
            Exit(#0);
          end;

          if (Result <> #0) and (Ord(Result) <> S.Ranges[0].Lo) then
          begin
            Exit(#0);
          end;

          Result := Char(S.Ranges[0].Lo);
        end;
    end;
  end;
end;
{$ENDREGION}

end.
