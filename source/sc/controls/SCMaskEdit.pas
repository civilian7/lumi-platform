/// <summary>
///   TMaskEdit — TCustomEdit 파생 네이티브 마스킹 에디터.
///   VCL TMaskEdit 호환 EditMask 문법(L l A a C c 0 9 # \)을 슬롯 배열로 파싱하고,
///   FText 를 템플릿(리터럴+채움문자)으로 유지한다. 입력은 현재 캐럿 슬롯부터
///   리터럴을 자동 스킵하며 입력 슬롯을 overwrite 하는 방식(VCL 템플릿 overwrite).
/// </summary>
unit SCMaskEdit;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.UITypes,
  SCEdit,
  SCRegexMask;
{$ENDREGION}

type
  /// <summary>마스크 슬롯 종류. 입력 슬롯(필수/선택)과 리터럴을 구분한다.</summary>
  TMaskKind = (
    mkLiteral,      // 고정 리터럴 문자
    mkDigitReq,     // 0 — 필수 숫자
    mkDigitOpt,     // 9 — 선택 숫자
    mkDigitSign,    // # — 숫자/공백/부호
    mkAlphaReq,     // L — 필수 영문
    mkAlphaOpt,     // l — 선택 영문
    mkAlnumReq,     // A — 필수 영숫자
    mkAlnumOpt,     // a — 선택 영숫자
    mkAnyReq,       // C — 필수 임의문자
    mkAnyOpt        // c — 선택 임의문자
  );

  /// <summary>마스크의 한 자리(슬롯) 정보.</summary>
  TMaskSlot = record
    FKind: TMaskKind;
    FLiteral: Char;     // mkLiteral 일 때 표시 문자
    FRequired: Boolean; // 입력 슬롯이고 필수면 True
  end;

  /// <summary>마스크 종류 — 표준(VCL TMaskEdit 표기) 또는 정규식.</summary>
  TMaskEditKind = (
    /// <summary>VCL TMaskEdit 와 같은 슬롯 표기(0 9 L A …) — 자리가 고정된 입력.</summary>
    mekStandard,
    /// <summary>
    ///   정규식 — 길이가 바뀌는 입력(이메일·숫자 범위·고르기 …). 맞을 수 없는 글자는 받지 않고, 반드시 와야 하는 구분자는
    ///   스스로 채운다. 다 맞지 않으면 검사(ValidateInput)가 오류를 낸다.
    /// </summary>
    mekRegex
  );

  /// <summary>
  ///   입력 서식을 강제하는 편집기(전화번호·주민번호·날짜 등).
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TMaskEdit = class(TCustomEdit)
  private
    FEditMask: string;
    FMaskKind: TMaskEditKind;
    FRegex: TRegexMask;
    FRegexError: string;
    FBlankChar: Char;                 // 채움문자(빈 입력슬롯 표시), 기본 '_'
    FSlots: TArray<TMaskSlot>;
    procedure SetMaskKind(AValue: TMaskEditKind);
    function  GetEditText: string;
    /// <summary>구분자 입력으로 현재 숫자 그룹을 오른쪽 정렬 마감하고 다음 그룹으로 이동.</summary>
    function  CommitDigitGroup(ASep: Char): Boolean;
    /// <summary>캐럿이 속한 연속 숫자 슬롯 구간.</summary>
    function  CurrentDigitGroup(out AFrom, ATo: Integer): Boolean;
    function  IsDigitSlot(AIndex: Integer): Boolean;
    function  IsInputSlot(AIndex: Integer): Boolean;
    function  NextInputSlot(AFrom: Integer): Integer;
    function  PrevInputSlot(AFrom: Integer): Integer;
    function  ValidateForSlot(AChar: Char; AKind: TMaskKind): Boolean;
    procedure BuildTemplate;
    procedure SetEditMask(const AValue: string);
  protected
    function  ProcessChar(var AChar: Char; APos: Integer): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyPress(var Key: Char); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>정규식 마스크가 켜져 있는가(MaskKind = mekRegex 이고 식이 있음).</summary>
    function  IsRegexMasked: Boolean;
    /// <summary>정규식 마스크에서 지금 글이 식에 다 맞는가. 정규식 마스크가 아니면 True.</summary>
    function  IsRegexComplete: Boolean;
    /// <summary>선언 규칙 + 마스크 — 정규식 마스크면 다 맞는지도 본다(식이 틀렸으면 그 까닭).</summary>
    function  ValidateInput(out AError: string): Boolean; override;

    /// <summary>마스크 모드에서 각 입력 문자를 현재 캐럿 슬롯부터 리터럴 자동 스킵 후
    ///   입력 슬롯에 overwrite 합니다. 마스크 미설정 시 베이스 삽입 동작.</summary>
    procedure InsertText(const AStr: string); override;

    /// <summary>마스크 모드에서 캐럿 이전 입력 슬롯을 채움문자로 되돌리고 캐럿을 그 슬롯으로
    ///   이동합니다. 이전 입력 슬롯이 없으면 무동작. 마스크 미설정 시 베이스 Backspace 동작.</summary>
    procedure MaskBackspace;

    /// <summary>각 입력 슬롯의 필수(0/L/A/C/#) 충족 여부를 검사하고, 미충족 시
    ///   베이스 ShowRequiredWarning 으로 경고 말풍선을 표시합니다.</summary>
    procedure ValidateEdit;
    /// <summary>마스크가 설정되어 있으면(EditMask &lt;&gt; '') True.</summary>
    function  IsMasked: Boolean;
    /// <summary>마스크 문법 문자열. 설정 시 FText 를 템플릿으로 초기화하고
    ///   캐럿을 첫 입력 슬롯으로 옮깁니다.</summary>
  published
    /// <summary>
    ///   마스크 종류 — 표준(기본) 또는 정규식. 주의: EditMask 보다 먼저 선언한다 — DFM 에서 종류를 먼저 읽어야 식을 바르게 해석한다.
    /// </summary>
    property MaskKind: TMaskEditKind read FMaskKind write SetMaskKind default mekStandard;
    { EditText 는 읽기 전용(마스크 적용 결과)이라 스트리밍 대상이 아니다 — public 유지. }
    /// <summary>
    ///   입력 서식 문자열. 비우면 보통 편집기와 같이 동작합니다.
    /// </summary>
    /// <remarks>VCL <c>TMaskEdit.EditMask</c> 와 같은 표기를 씁니다.</remarks>
    property EditMask: string read FEditMask write SetEditMask;
    /// <summary>리터럴/채움문자를 제외한 순수 입력값.</summary>
    property EditText: string read GetEditText;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Math,
  System.Character,
  Vcl.Lang,
  System.Generics.Collections,
  Winapi.Windows;
{$ENDREGION}

resourcestring
  SMaskRegexIncomplete = '형식이 맞지 않습니다.';
  SMaskRegexInvalid = '마스크 식이 잘못됐습니다 (%s)';

const
  DEFAULT_BLANK_CHAR = '_';

{$REGION 'TMaskEdit'}
constructor TMaskEdit.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FBlankChar := DEFAULT_BLANK_CHAR;
end;

destructor TMaskEdit.Destroy;
begin
  FreeAndNil(FRegex);
  inherited;
end;

procedure TMaskEdit.SetMaskKind(AValue: TMaskEditKind);
begin
  if FMaskKind = AValue then
  begin
    Exit;
  end;

  FMaskKind := AValue;

  { 같은 식을 새 종류로 다시 해석한다. 표준의 자리 틀(___-____)은 정규식에 뜻이 없어 비운다. }
  var LMask := FEditMask;
  FEditMask := '';
  FSlots := nil;
  if AValue = mekRegex then
  begin
    Text := '';
  end;

  SetEditMask(LMask);
end;

function TMaskEdit.IsRegexMasked: Boolean;
begin
  Result := (FMaskKind = mekRegex) and Assigned(FRegex);
end;

function TMaskEdit.IsRegexComplete: Boolean;
begin
  Result := not IsRegexMasked or (Text = '') or FRegex.IsComplete(Text);
end;

function TMaskEdit.ValidateInput(out AError: string): Boolean;
begin
  Result := inherited ValidateInput(AError);
  if not Result or (FMaskKind <> mekRegex) or (FEditMask = '') then
  begin
    Exit;
  end;

  if FRegexError <> '' then
  begin
    AError := Format(SRes(@SMaskRegexInvalid), [FRegexError]);
    Exit(False);
  end;

  if not IsRegexComplete then
  begin
    AError := SRes(@SMaskRegexIncomplete);
    var LName := ValidationDisplayName;
    if LName <> '' then
    begin
      AError := LName + ': ' + AError;
    end;

    Result := False;
  end;
end;

procedure TMaskEdit.SetEditMask(const AValue: string);
begin
  if FEditMask = AValue then
  begin
    Exit;
  end;

  FEditMask := AValue;

  { 정규식 — 자리 틀이 없다. 식을 엮어 두고 입력할 때마다 판정한다. 주의: 식이 틀려도 예외를 내지 않는다(DFM 읽기·디자이너에서
    컨트롤이 깨지면 안 된다) — 까닭을 남겨 검사(ValidateInput)가 보인다. }
  if FMaskKind = mekRegex then
  begin
    FreeAndNil(FRegex);
    FRegexError := '';
    FSlots := nil;
    if AValue <> '' then
    begin
      try
        FRegex := TRegexMask.Create(AValue);
      except
        on E: ERegexMaskError do
        begin
          FRegexError := E.Message;
        end;
      end;
    end;

    Invalidate;
    Exit;
  end;

  // ; 3필드(마스크;리터럴저장여부;채움문자) — YAGNI: 채움문자(3번째)만 파싱.
  var LMaskPart := AValue;
  FBlankChar := DEFAULT_BLANK_CHAR;
  var LSemi := Pos(';', AValue);
  if LSemi > 0 then
  begin
    LMaskPart := Copy(AValue, 1, LSemi - 1);
    // 2번째 ; 뒤가 채움문자
    var LRest := Copy(AValue, LSemi + 1, MaxInt);
    var LSemi2 := Pos(';', LRest);
    if LSemi2 > 0 then
    begin
      var LFill := Copy(LRest, LSemi2 + 1, MaxInt);
      if LFill <> '' then
      begin
        FBlankChar := LFill[1];
      end;
    end;
  end;

  // 마스크를 슬롯 배열로 파싱
  var LList := TList<TMaskSlot>.Create;
  try
    var I := 1;
    while I <= Length(LMaskPart) do
    begin
      var LCh := LMaskPart[I];
      var LSlot: TMaskSlot;
      LSlot.FLiteral := #0;
      LSlot.FRequired := False;

      if LCh = '\' then
      begin
        // 다음 문자 리터럴 이스케이프
        Inc(I);
        if I <= Length(LMaskPart) then
        begin
          LSlot.FKind := mkLiteral;
          LSlot.FLiteral := LMaskPart[I];
          LList.Add(LSlot);
        end;

        Inc(I);
        Continue;
      end;

      case LCh of
        '0':
          begin
            LSlot.FKind := mkDigitReq;
            LSlot.FRequired := True;
          end;
        '9':
          begin
            LSlot.FKind := mkDigitOpt;
          end;
        '#':
          begin
            LSlot.FKind := mkDigitSign;
          end;
        'L':
          begin
            LSlot.FKind := mkAlphaReq;
            LSlot.FRequired := True;
          end;
        'l':
          begin
            LSlot.FKind := mkAlphaOpt;
          end;
        'A':
          begin
            LSlot.FKind := mkAlnumReq;
            LSlot.FRequired := True;
          end;
        'a':
          begin
            LSlot.FKind := mkAlnumOpt;
          end;
        'C':
          begin
            LSlot.FKind := mkAnyReq;
            LSlot.FRequired := True;
          end;
        'c':
          begin
            LSlot.FKind := mkAnyOpt;
          end;
      else
        begin
          LSlot.FKind := mkLiteral;
          LSlot.FLiteral := LCh;
        end;
      end;

      LList.Add(LSlot);
      Inc(I);
    end;

    FSlots := LList.ToArray;
  finally
    LList.Free;
  end;

  BuildTemplate;
end;

procedure TMaskEdit.BuildTemplate;
begin
  var LSb := TStringBuilder.Create;
  try
    for var I := 0 to High(FSlots) do
    begin
      if FSlots[I].FKind = mkLiteral then
      begin
        LSb.Append(FSlots[I].FLiteral);
      end
      else
      begin
        LSb.Append(FBlankChar);
      end;
    end;

    // 베이스 SetText 를 우회 — 마스크 없으면 빈 문자열, 있으면 템플릿
    if Length(FSlots) = 0 then
    begin
      Text := '';
    end
    else
    begin
      Text := LSb.ToString;
    end;
  finally
    LSb.Free;
  end;

  // 캐럿을 첫 입력 슬롯으로
  var LFirst := NextInputSlot(0);
  if LFirst < 0 then
  begin
    LFirst := 0;
  end;

  SelStart := LFirst;
end;

function TMaskEdit.IsInputSlot(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FSlots)) and (FSlots[AIndex].FKind <> mkLiteral);
end;

function TMaskEdit.NextInputSlot(AFrom: Integer): Integer;
begin
  // 범위 가드: 음수 또는 배열 초과 시 안전 반환
  if (AFrom < 0) or (AFrom > High(FSlots)) then
  begin
    Result := -1;
    Exit;
  end;

  var I := AFrom;
  while (I <= High(FSlots)) and (FSlots[I].FKind = mkLiteral) do
  begin
    Inc(I);
  end;

  if I <= High(FSlots) then
  begin
    Result := I;
  end
  else
  begin
    Result := -1;
  end;
end;

function TMaskEdit.PrevInputSlot(AFrom: Integer): Integer;
begin
  // 범위 가드: 배열 초과 시 High(FSlots) 로 클램프, 음수는 즉시 -1 반환
  if AFrom < 0 then
  begin
    Result := -1;
    Exit;
  end;

  var I := AFrom;
  if I > High(FSlots) then
  begin
    I := High(FSlots);
  end;

  while (I >= 0) and (FSlots[I].FKind = mkLiteral) do
  begin
    Dec(I);
  end;

  Result := I;   // -1 이면 없음
end;

function TMaskEdit.ValidateForSlot(AChar: Char; AKind: TMaskKind): Boolean;
begin
  case AKind of
    mkDigitReq,
    mkDigitOpt:
      begin
        Result := (AChar >= '0') and (AChar <= '9');
      end;
    mkDigitSign:
      begin
        Result := ((AChar >= '0') and (AChar <= '9')) or (AChar = ' ') or (AChar = '+') or (AChar = '-');
      end;
    mkAlphaReq,
    mkAlphaOpt:
      begin
        Result := AChar.IsLetter;
      end;
    mkAlnumReq,
    mkAlnumOpt:
      begin
        Result := AChar.IsLetterOrDigit;
      end;
    mkAnyReq,
    mkAnyOpt:
      begin
        Result := AChar >= ' ';
      end;
  else
    begin
      Result := False;
    end;
  end;
end;

// APos 는 베이스의 캐럿 위치가 아니라 슬롯 인덱스(0-based)로 재해석한다.
function TMaskEdit.ProcessChar(var AChar: Char; APos: Integer): Boolean;
begin
  // 마스크 미설정 시 베이스 동작(NumbersOnly/CharCase) 그대로
  if not IsMasked then
  begin
    Result := inherited ProcessChar(AChar, APos);
    Exit;
  end;

  // APos = 슬롯 인덱스. InsertText override 가 입력 슬롯에서만 호출한다.
  if not IsInputSlot(APos) then
  begin
    Result := False;
    Exit;
  end;

  Result := ValidateForSlot(AChar, FSlots[APos].FKind);
end;

procedure TMaskEdit.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if not IsMasked then
  begin
    inherited KeyDown(Key, Shift);
    Exit;
  end;

  // 마스크 모드: ←/→ 는 리터럴 슬롯을 자동 스킵, Delete 는 채움문자 되돌리기
  case Key of
    VK_LEFT:
      begin
        var LPrev := PrevInputSlot(SelStart - 1);
        if LPrev >= 0 then
        begin
          SelStart := LPrev;
        end;

        Key := 0;
        Exit;
      end;
    VK_RIGHT:
      begin
        var LNext := NextInputSlot(SelStart + 1);
        if LNext >= 0 then
        begin
          SelStart := LNext;
        end;

        Key := 0;
        Exit;
      end;
    VK_DELETE:
      begin
        if not ReadOnly then
        begin
          // 현재 캐럿 위치의 입력 슬롯을 채움문자로 되돌림(캐럿 유지, FText 길이 불변)
          var LSlot := NextInputSlot(SelStart);
          var LFull := Text;
          // FText 가 외부(Cut/IME 등 베이스 DeleteSelection)로 슬롯보다 짧게 축소됐을 수 있어
          // 상한도 확인한다(LFull[LSlot+1] 범위 밖 쓰기 = 버퍼 오버런 방지).
          if (LSlot >= 0) and (LSlot < Length(LFull)) then
          begin
            PushUndo(1);
            LFull[LSlot + 1] := FBlankChar;
            FText := LFull;
            DoChange;
            Invalidate;
          end;
        end;

        Key := 0;
        Exit;
      end;
  end;

  inherited KeyDown(Key, Shift);
end;

{ 캐럿이 놓인 <b>숫자 그룹</b>(연속된 숫자 슬롯)의 범위를 구한다. 숫자 슬롯이 아니면 False. }
function TMaskEdit.CurrentDigitGroup(out AFrom, ATo: Integer): Boolean;
begin
  Result := False;

  var LPos := FCaret;
  { 캐럿이 그룹 바로 뒤(리터럴 위)에 있을 수 있으므로 한 칸 앞도 본다. }
  if not IsDigitSlot(LPos) and IsDigitSlot(LPos - 1) then
  begin
    LPos := LPos - 1;
  end;

  if not IsDigitSlot(LPos) then
  begin
    Exit;
  end;

  AFrom := LPos;
  while IsDigitSlot(AFrom - 1) do
  begin
    Dec(AFrom);
  end;

  ATo := LPos;
  while IsDigitSlot(ATo + 1) do
  begin
    Inc(ATo);
  end;

  Result := True;
end;

function TMaskEdit.IsDigitSlot(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FSlots)) and
    (FSlots[AIndex].FKind in [mkDigitReq, mkDigitOpt]);
end;

{ 구분자 입력으로 현재 숫자 그룹을 마감한다. 지금까지 친 숫자를 그룹 <b>오른쪽에 맞추고</b>
  앞을 '0' 으로 채운 뒤, 구분자 다음 입력 슬롯으로 캐럿을 옮긴다.

  이렇게 하지 않으면 '099.099.099.099' 같은 자리 고정 마스크에서 IP 를 넣을 때
  1 을 001 로 <b>세 자리를 다 쳐야</b> 한다(리뷰 66). 이제 "1.2.3.4" 로 입력된다. }
function TMaskEdit.CommitDigitGroup(ASep: Char): Boolean;
begin
  Result := False;

  var LFrom := 0;
  var LTo := 0;
  if not CurrentDigitGroup(LFrom, LTo) then
  begin
    Exit;
  end;

  { 그룹 바로 뒤 슬롯이 이 구분자인 리터럴이어야 한다 — 아니면 평범한 문자 입력으로 넘긴다. }
  var LSepIdx := LTo + 1;
  if (LSepIdx > High(FSlots)) or (FSlots[LSepIdx].FKind <> mkLiteral) or
     (FSlots[LSepIdx].FLiteral <> ASep) then
  begin
    Exit;
  end;

  var LFull := Text;
  if Length(LFull) <= LTo then
  begin
    Exit;
  end;

  { 그룹 안에서 실제로 입력된 숫자만 모은다. }
  var LDigits := '';
  for var I := LFrom to LTo do
  begin
    var LCh := LFull[I + 1];
    if (LCh >= '0') and (LCh <= '9') then
    begin
      LDigits := LDigits + LCh;
    end;
  end;

  { 아무것도 입력하지 않았으면 구분자만으로 건너뛰지 않는다(빈 칸이 0 으로 채워지는 것 방지). }
  if LDigits = '' then
  begin
    Exit;
  end;

  PushUndo(LTo - LFrom + 1);

  var LWidth := LTo - LFrom + 1;
  while Length(LDigits) < LWidth do
  begin
    LDigits := '0' + LDigits;
  end;

  for var I := 0 to LWidth - 1 do
  begin
    LFull[LFrom + I + 1] := LDigits[I + 1];
  end;

  FText := LFull;

  var LNext := NextInputSlot(LSepIdx + 1);
  if LNext < 0 then
  begin
    LNext := LSepIdx + 1;
  end;

  FCaret := LNext;
  EnsureCaretVisible;
  DoChange;
  Invalidate;

  Result := True;
end;

procedure TMaskEdit.KeyPress(var Key: Char);
begin
  { 구분자를 치면 현재 숫자 그룹을 오른쪽 정렬로 마감하고 다음 그룹으로 넘어간다. }
  if IsMasked and not ReadOnly and (Key >= ' ') and CommitDigitGroup(Key) then
  begin
    Key := #0;
    Exit;
  end;

  if IsMasked and (Key = #8) then
  begin
    // 마스크 모드 Backspace: 베이스 Delete(FText 길이 축소) 방지, 채움문자 되돌리기
    if not ReadOnly then
    begin
      MaskBackspace;
    end;

    Key := #0;
    Exit;
  end;

  inherited KeyPress(Key);
end;

procedure TMaskEdit.MaskBackspace;
begin
  // 캐럿 이전 입력 슬롯을 찾아 채움문자로 되돌리고 캐럿을 그 슬롯으로 이동
  var LPrev := PrevInputSlot(SelStart - 1);
  var LFull := Text;
  if (LPrev < 0) or (LPrev >= Length(LFull)) then
  begin
    Exit;   // 이전 입력 슬롯 없음 / 범위 밖(FText 축소) — 무동작(버퍼 오버런 방지)
  end;

  PushUndo(1);
  LFull[LPrev + 1] := FBlankChar;
  FText := LFull;
  FCaret := LPrev;
  EnsureCaretVisible;
  DoChange;
  Invalidate;
end;

procedure TMaskEdit.InsertText(const AStr: string);
begin
  if ReadOnly then
  begin
    Exit;
  end;

  { 정규식 — 글자마다 「앞부분이 될 수 있는가」를 본다. 안 되면 반드시 와야 하는 구분자를 채워 다시 본다(010 다음 4 → 010-4).
    그래도 안 되면 그 글자는 받지 않는다. 뒤쪽 글은 판정하지 않는다(가운데 고치기는 검사가 마지막에 본다). }
  if IsRegexMasked then
  begin
    var LHead := Copy(Text, 1, SelStart);
    var LBuf := '';
    for var K := 1 to Length(AStr) do
    begin
      var LCh := AStr[K];
      if not inherited ProcessChar(LCh, SelStart + Length(LBuf)) then
      begin
        Continue;
      end;

      if FRegex.IsPrefix(LHead + LBuf + LCh) then
      begin
        LBuf := LBuf + LCh;
        Continue;
      end;

      var LFill := '';
      var LForced := FRegex.NextForced(LHead + LBuf);
      while (LForced <> #0) and (Length(LFill) < 8) do
      begin
        LFill := LFill + LForced;
        if FRegex.IsPrefix(LHead + LBuf + LFill + LCh) then
        begin
          Break;
        end;

        LForced := FRegex.NextForced(LHead + LBuf + LFill);
      end;

      if (LFill <> '') and FRegex.IsPrefix(LHead + LBuf + LFill + LCh) then
      begin
        LBuf := LBuf + LFill + LCh;
      end;
    end;

    if LBuf <> '' then
    begin
      inherited InsertText(LBuf);
    end;

    Exit;
  end;

  // 마스크 미설정 시 베이스 삽입 경로
  if not IsMasked then
  begin
    inherited InsertText(AStr);
    Exit;
  end;

  { 주의: 고른 글자가 있으면 그 자리의 입력 칸을 비우고 <b>선택의 앞</b>에서부터 받는다. 선택만 풀면 캐럿이 선택의
    끝에 남는다 — 전체를 고른 채로 치면(칸에 들어설 때의 기본 상태) 캐럿이 틀의 끝이라 아무 글자도 받지 못한다. }
  var LSelFrom := -1;
  var LSelCount := 0;
  if HasSel then
  begin
    LSelFrom := SelStart;
    LSelCount := SelLength;
  end;

  // 선택 하이라이트 잔존 방지(마스크는 overwrite — DeleteSelection 부적절)
  ClearSelection;

  { 주의: 지우기 단추·잘라내기·메뉴의 삭제는 조상의 길로 글자를 <b>줄여</b> 버린다. 글자가 틀보다 짧으면 아래의
    칸 덮어쓰기가 범위를 벗어나 아무 글자도 받지 못한다 — 한 번 지우면 그 칸은 다시 입력할 수 없다.
    틀을 다시 깔고 처음 칸부터 받는다. }
  if Length(Text) < Length(FSlots) then
  begin
    BuildTemplate;
  end;

  var LCaret := SelStart;
  var LChanged := False;

  if (LSelFrom >= 0) and (LSelCount > 0) then
  begin
    var LBlanked := Text;
    var LAnyBlanked := False;
    for var I := LSelFrom to Min(LSelFrom + LSelCount - 1, Min(High(FSlots), Length(LBlanked) - 1)) do
    begin
      if (FSlots[I].FKind <> mkLiteral) and (LBlanked[I + 1] <> FBlankChar) then
      begin
        LBlanked[I + 1] := FBlankChar;
        LAnyBlanked := True;
      end;
    end;

    if LAnyBlanked then
    begin
      PushUndo(1);
      FText := LBlanked;
      LChanged := True;
    end;

    LCaret := LSelFrom;
  end;

  for var K := 1 to Length(AStr) do
  begin
    // 현재 캐럿부터 리터럴 자동 스킵(캐럿 전진)
    var LSlot := NextInputSlot(LCaret);
    if LSlot < 0 then
    begin
      Break;   // 더 이상 입력 슬롯 없음
    end;

    var LCh := AStr[K];
    if not ProcessChar(LCh, LSlot) then
    begin
      Continue;   // 거부 문자는 무시(캐럿 유지)
    end;

    // 슬롯 overwrite (FText 는 1-based). FText 가 외부(Cut/IME)로 슬롯보다 짧게 축소됐으면
    // 범위 밖 쓰기가 되므로 상한을 확인한다(버퍼 오버런 방지).
    var LFull := Text;
    if LSlot >= Length(LFull) then
    begin
      Break;
    end;

    // 슬롯 overwrite 전 Undo 스냅샷 저장 — 마스크 모드 Ctrl+Z 동작 보장
    PushUndo(1);
    LFull[LSlot + 1] := LCh;
    FText := LFull;
    LChanged := True;

    // 캐럿을 다음 입력 슬롯(리터럴 스킵)으로
    var LAfter := NextInputSlot(LSlot + 1);
    if LAfter < 0 then
    begin
      LCaret := LSlot + 1;
    end
    else
    begin
      LCaret := LAfter;
    end;
  end;

  FCaret := LCaret;
  EnsureCaretVisible;
  if LChanged then
  begin
    DoChange;
  end;

  Invalidate;
end;

procedure TMaskEdit.ValidateEdit;
begin
  if FMaskKind = mekRegex then
  begin
    if not IsRegexComplete then
    begin
      ShowRequiredWarning;
    end;

    Exit;
  end;

  for var I := 0 to High(FSlots) do
  begin
    if (FSlots[I].FKind <> mkLiteral) and FSlots[I].FRequired then
    begin
      // 해당 슬롯이 아직 채움문자면 필수 미충족
      if (I + 1 <= Length(Text)) and (Text[I + 1] = FBlankChar) then
      begin
        ShowRequiredWarning;
        Exit;
      end;
    end;
  end;
end;

function TMaskEdit.IsMasked: Boolean;
begin
  { 자리 틀(슬롯) 마스크만 — 정규식은 보통 편집처럼 움직이고 InsertText 에서 거른다. }
  Result := (FEditMask <> '') and (FMaskKind = mekStandard);
end;

function TMaskEdit.GetEditText: string;
begin
  if not IsMasked then
  begin
    Result := Text;
    Exit;
  end;

  var LSb := TStringBuilder.Create;
  try
    var LFull := Text;
    for var I := 0 to High(FSlots) do
    begin
      if FSlots[I].FKind = mkLiteral then
      begin
        Continue;
      end;

      if I + 1 > Length(LFull) then
      begin
        Continue;
      end;

      var LCh := LFull[I + 1];
      if LCh <> FBlankChar then
      begin
        LSb.Append(LCh);
      end;
    end;

    Result := LSb.ToString;
  finally
    LSb.Free;
  end;
end;
{$ENDREGION}

initialization
  { 폼 파일에서 클래스 이름으로 찾도록(GetClass) 등록한다 - SCLabels 의 주석 참고. }
  RegisterClasses([TMaskEdit]);

end.
