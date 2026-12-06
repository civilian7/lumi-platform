unit Vcl.TextEditor.PaintHelper;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Types, System.UITypes, Vcl.Graphics;

const
  CFontStyleCount = Ord(High(TFontStyle)) + 1;
  CFontStyleCombineCount = 1 shl CFontStyleCount;

type
  TTextEditorStockFontPatterns = 0 .. CFontStyleCombineCount - 1;

  PTextEditorFontData = ^TTextEditorFontData;
  TTextEditorFontData = record
    CharHeight: Integer;
    CharWidth: Integer;
    FixedSize: Boolean;
    Handle: HFont;
    Style: TFontStyles;
  end;

  TTextEditorFontsData = array [TTextEditorStockFontPatterns] of TTextEditorFontData;

  PTextEditorSharedFontsInfo = ^TTextEditorSharedFontsInfo;
  TTextEditorSharedFontsInfo = record
    BaseFont: TFont;
    BaseLogFont: TLogFont;
    FontsData: TTextEditorFontsData;
    LockCount: Integer;
    RefCount: Integer;
  end;

  { TTextEditorFontsInfoManager }

  TTextEditorFontsInfoManager = class(TObject)
  strict private
    FFontsInfo: TList;
    function CreateFontsInfo(const ABaseFont: TFont; const ALogFont: TLogFont): PTextEditorSharedFontsInfo;
    function FindFontsInfo(const ALogFont: TLogFont): PTextEditorSharedFontsInfo;
    procedure DestroyFontHandles(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
    procedure RetrieveLogFontForComparison(const ABaseFont: TFont; var ALogFont: TLogFont);
  public
    constructor Create;
    destructor Destroy; override;
    function GetFontsInfo(const ABaseFont: TFont): PTextEditorSharedFontsInfo;
    procedure LockFontsInfo(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
    procedure ReleaseFontsInfo(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
    procedure UnlockFontsInfo(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
  end;

  TTextEditorFontStock = class(TObject)
  strict private
    FBaseLogFont: TLogFont;
    FCurrentFont: HFont;
    FCurrentStyle: TFontStyles;
    FHandle: HDC;
    FHandleRefCount: Integer;
    FPCurrentFontData: PTextEditorFontData;
    FSharedFontsInfo: PTextEditorSharedFontsInfo;
    FUsingFontHandles: Boolean;
    function GetBaseFont: TFont;
  protected
    function GetCharHeight: Integer;
    function GetCharWidth: Integer;
    function GetFixedSizeFont: Boolean;
    function GetFontData(const AIndex: Integer): PTextEditorFontData;
    function InternalCreateFont(const AStyle: TFontStyles): HFont;
    function InternalGetHandle: HDC;
    procedure CalculateFontMetrics(const AHandle: HDC; const ACharHeight: PInteger; const ACharWidth: PInteger);
    procedure InternalReleaseDC(const AValue: HDC);
    procedure ReleaseFontsInfo;
    procedure SetBaseFont(const AValue: TFont);
    procedure SetStyle(const AValue: TFontStyles);
    procedure UseFontHandles;
    property FontData[const AIndex: Integer]: PTextEditorFontData read GetFontData;
  public
    constructor Create(const AInitialFont: TFont);
    destructor Destroy; override;
    procedure ReleaseFontHandles; virtual;
    property BaseFont: TFont read GetBaseFont;
    property CharWidth: Integer read GetCharWidth;
    property FontHandle: HFont read FCurrentFont;
  end;

  ETextEditorFontStockException = class(Exception);

  /// <summary>글꼴 메트릭 — 편집기의 <b>셀 격자</b>(한 칸 폭·줄 높이)를 정한다.</summary>
  /// <remarks>
  ///   주의: <b>이름과 달리 아무것도 그리지 않는다.</b> 그리기는 전부 DirectWrite 로 옮겼고
  ///   (<c>TTextEditorD2DRenderer</c>·<c>TD2DCanvas</c>), 여기 남은 것은 <b>재는 일</b>뿐이다.
  ///   그런데 재는 방법은 여전히 GDI 다 — <c>CreateFontIndirect</c> → <c>SelectObject</c> →
  ///   <c>GetTextExtentPoint32</c>·<c>GetTextMetrics</c>.
  ///
  ///   주의: <b>「GDI 를 걷어내자」를 <u>이미 해 봤다. 못 옮긴다</u></b>(실측 2026-09-15).
  ///   같은 생각을 다시 하기 전에 아래를 읽을 것.
  ///
  ///   <para>■ <b>지금 상태는 어긋나 있지 않다.</b> 고정폭 글꼴 + 리거처 끔(기본)에서는
  ///   <c>GetTokenWidthRaw</c> 가 <c>FixedCellWidth</c> 한 갈래만 타므로, <b>글리프를 놓는 자리와
  ///   캐럿이 서는 자리가 같은 값</b>에서 나온다. Consolas 9~18pt 로 200열까지 재어 <b>차이 0</b>.
  ///   「두 엔진이라 이미 어긋나 있다」는 <b>틀린 진단</b>이다.</para>
  ///
  ///   <para>■ <b><c>CharWidth</c>·<c>FixedSizeFont</c> 는 옮길 수 있다.</b> DirectWrite 로
  ///   <c>Round(100자 폭 ÷ 100)</c> 하면 GDI 값과 <b>15/15 일치</b>(Consolas·Cascadia Mono·
  ///   Courier New × 9~24pt). 주의: <b>글자 하나를 재면 안 된다</b> — <c>TextWidth('W')</c> 는
  ///   단일 글자를 올림해 15 중 7 이 1px 틀린다.</para>
  ///
  ///   <para>■ <b><c>CharHeight</c> 는 못 옮긴다.</b> GDI 는 <c>Abs(tmHeight)</c> 인데 이것을
  ///   DirectWrite 쪽에서 재현하는 식이 <b>없다</b>. 글꼴 7종 × em 5단계 = 35건으로 후보를 다 돌렸다:
  ///   <c>usWinAscent+usWinDescent</c> 11건 불일치(가장 근접) · 각각 반올림 14 · <c>hhea</c> 20 ·
  ///   <c>hhea</c>+gap 24 · <c>sTypo…</c> 35 · <c>DWRITE_FONT_METRICS</c> 도 불일치.
  ///   Cascadia Mono 24pt 에서 43 vs 37(<b>14%</b>) — 옮기면 <b>모든 줄의 Y·캐럿 높이·페이지
  ///   크기</b>가 그만큼 움직인다. GDI 가 그 위에 공개되지 않은 보정을 얹는다.</para>
  ///
  ///   <para>■ <b>RTL 은 원리상 못 옮긴다.</b> <c>DT_RTLREADING</c> 에 해당하는 것이 DirectWrite 에
  ///   없어 <c>GetTokenWidthRaw</c> 가 <see cref="StockBitmap"/> 의 DC 로 <c>DrawText</c> 한다.</para>
  ///
  ///   <para>■ <b>진짜 원인은 GDI 가 아니라 <c>Integer</c> 다.</b> Consolas 11pt 의 실제 advance 는
  ///   <b>8.25px</b> 인데 <c>CharWidth</c> 는 <b>8</b> 이다. 정수로 접는 순간 「어느 지점에서
  ///   반올림하나」가 생기고, 그것이 두 엔진을 맞출 수 없게 만든다.
  ///   주의: <b>WPF 는 이 문제가 없다</b> — 엔진이 하나(DirectWrite)이고, 폭·줄높이를 전부
  ///   <c>double</c> DIP 로 들고(<c>GlyphTypeface.AdvanceWidths</c>·<c>FontFamily.LineSpacing</c>),
  ///   <b>GDI 값을 재현하려 하지 않는다</b>(WinForms→WPF 에서 글자가 달라 보이는 것이 그 값이다).
  ///   AvalonEdit·Visual Studio 편집기도 글자 폭을 <c>double</c> 로 든다.</para>
  ///
  ///   <para>■ <b>그래서 다시 손대려면 순서가 이렇다</b>: ①<c>CharWidth</c>/<c>CharHeight</c> 를
  ///   실수로 바꾸고 그것을 쓰는 31곳의 정수 셈(나눗셈으로 열 구하기·탭 스톱·스크롤 단위)을
  ///   전부 다시 본다 → ②캐럿·히트테스트·탭·스크롤 골든을 깐다 → ③그 다음에 엔진을 통일한다.
  ///   <b>①②를 건너뛰고 엔진만 바꾸면 줄 높이만 흔들고 얻는 것이 없다.</b></para>
  /// </remarks>
  TTextEditorPaintHelper = class(TObject)
  strict private
    FBackgroundColor: TColor;
    FCalcExtentBaseStyle: TFontStyles;
    FCharHeight: Integer;
    FCharWidth: Integer;
    FColor: TColor;
    FCurrentFont: HFont;
    FDrawingCount: Integer;
    FFixedSizeFont: Boolean;
    FFontStock: TTextEditorFontStock;
    FHandle: HDC;
    FSaveHandle: Integer;
    FStockBitmap: Vcl.Graphics.TBitmap;
  protected
    property DrawingCount: Integer read FDrawingCount;
  public
    constructor Create(const ACalcExtentBaseStyle: TFontStyles; const ABaseFont: TFont);
    destructor Destroy; override;
    procedure BeginDrawing(const AHandle: HDC);
    procedure EndDrawing;
    procedure SetBackgroundColor(const AValue: TColor);
    procedure SetBaseFont(const AValue: TFont);
    procedure SetBaseStyle(const AValue: TFontStyles);
    procedure SetForegroundColor(const AValue: TColor);
    procedure SetStyle(const AValue: TFontStyles);
    property BackgroundColor: TColor read FBackgroundColor;
    /// <summary>줄 하나의 높이(px) — <c>GetTextMetrics</c> 의 <c>Abs(tmHeight)</c>.</summary>
    /// <remarks>주의: <b>DirectWrite 로 못 옮긴다</b> — 재현하는 식이 없다(클래스 주석의 실측표).</remarks>
    property CharHeight: Integer read FCharHeight;
    /// <summary>셀 한 칸의 폭(px) — 공백 글자의 ABC 폭 + <c>tmOverhang</c>.</summary>
    /// <remarks>
    ///   주의: <b><c>'W'</c> 폭이 아니다</b> — <c>CalculateFontMetrics</c> 는 <c>GetCharABCWidths(' ')</c>
    ///   를 쓴다. <see cref="FixedSizeFont"/> 쪽이 <c>'W'</c> 와 <c>'!'</c> 를 견주는 것이고, 둘을
    ///   헷갈리면 가변폭에서 「왜 이렇게 좁지」를 한참 찾는다.
    ///   주의: <b>정수라 실제 advance 와 다르다</b>(Consolas 11pt: 실제 8.25, 이 값 8). 그 대신 <b>그리는
    ///   쪽도 같은 값</b>을 쓰므로 화면은 어긋나지 않는다(클래스 주석).
    /// </remarks>
    property CharWidth: Integer read FCharWidth;
    property Color: TColor read FColor;
    property FixedSizeFont: Boolean read FFixedSizeFont;
    property FontStock: TTextEditorFontStock read FFontStock;
    property StockBitmap: Vcl.Graphics.TBitmap read FStockBitmap;
  end;

  ETextEditorPaintHelperException = class(Exception);

implementation

uses
  Vcl.TextEditor.Language;

var
  GFontsInfoManager: TTextEditorFontsInfoManager;

{ TTextEditorFontsInfoManager }

procedure TTextEditorFontsInfoManager.LockFontsInfo(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
begin
  Inc(ASharedFontsInfo^.LockCount);
end;

constructor TTextEditorFontsInfoManager.Create;
begin
  inherited;

  FFontsInfo := TList.Create;
end;

function TTextEditorFontsInfoManager.CreateFontsInfo(const ABaseFont: TFont; const ALogFont: TLogFont): PTextEditorSharedFontsInfo;
begin
  New(Result);
  FillChar(Result^, SizeOf(TTextEditorSharedFontsInfo), 0);

  with Result^ do
  try
    BaseFont := TFont.Create;
    BaseFont.Assign(ABaseFont);
    BaseLogFont := ALogFont;
  except
    Result^.BaseFont.Free;
    Dispose(Result);
    raise;
  end;
end;

procedure TTextEditorFontsInfoManager.UnlockFontsInfo(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
begin
  with ASharedFontsInfo^ do
  begin
    Dec(LockCount);

    if LockCount = 0 then
      DestroyFontHandles(ASharedFontsInfo);
  end;
end;

destructor TTextEditorFontsInfoManager.Destroy;
var
  LSharedFontsInfo: PTextEditorSharedFontsInfo;
begin
  GFontsInfoManager := nil;

  // [SC] 원본 2fb8693 — 이 유닛의 finalization 은 Vcl.WinForms 의 것보다 먼저 돈다. 그래서 폼에 얹힌 편집기가
  // 아직 살아 있어 RefCount 가 1 이 아니고 잠금도 남아 있다. ReleaseFontsInfo(Assert) 를 거치지 않고 직접
  // 풀며, 뒤늦게 풀리는 편집기는 GFontsInfoManager 가 nil 인 것을 보고 아무것도 만지지 않는다(FontStock).
  if Assigned(FFontsInfo) then
  begin
    for var LIndex := FFontsInfo.Count - 1 downto 0 do
    begin
      LSharedFontsInfo := PTextEditorSharedFontsInfo(FFontsInfo[LIndex]);
      DestroyFontHandles(LSharedFontsInfo);
      LSharedFontsInfo^.BaseFont.Free;
      Dispose(LSharedFontsInfo);
    end;

    FFontsInfo.Free;
  end;

  inherited;
end;

procedure TTextEditorFontsInfoManager.DestroyFontHandles(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
var
  LFontData: TTextEditorFontData;
begin
  with ASharedFontsInfo^ do
  for var LIndex := Low(TTextEditorStockFontPatterns) to High(TTextEditorStockFontPatterns) do
  begin
    LFontData := FontsData[LIndex];

    if LFontData.Handle <> 0 then
    begin
      DeleteObject(LFontData.Handle);
      LFontData.Handle := 0;
    end;
  end;
end;

function TTextEditorFontsInfoManager.FindFontsInfo(const ALogFont: TLogFont): PTextEditorSharedFontsInfo;
begin
  for var LIndex := 0 to FFontsInfo.Count - 1 do
  begin
    Result := PTextEditorSharedFontsInfo(FFontsInfo[LIndex]);

    if CompareMem(@(Result^.BaseLogFont), @ALogFont, SizeOf(TLogFont)) then
      Exit;
  end;

  Result := nil;
end;

function TTextEditorFontsInfoManager.GetFontsInfo(const ABaseFont: TFont): PTextEditorSharedFontsInfo;
var
  LLogFont: TLogFont;
begin
  Assert(Assigned(ABaseFont));

  RetrieveLogFontForComparison(ABaseFont, LLogFont);

  Result := FindFontsInfo(LLogFont);

  if not Assigned(Result) then
  begin
    Result := CreateFontsInfo(ABaseFont, LLogFont);
    FFontsInfo.Add(Result);
  end;

  if Assigned(Result) then
    Inc(Result^.RefCount);
end;

procedure TTextEditorFontsInfoManager.ReleaseFontsInfo(const ASharedFontsInfo: PTextEditorSharedFontsInfo);
begin
  Assert(Assigned(ASharedFontsInfo));

  with ASharedFontsInfo^ do
  begin
    Assert(LockCount < RefCount);

    if RefCount > 1 then
      Dec(RefCount)
    else
    begin
      FFontsInfo.Remove(ASharedFontsInfo);
      BaseFont.Free;
      Dispose(ASharedFontsInfo);
    end;
  end;
end;

procedure TTextEditorFontsInfoManager.RetrieveLogFontForComparison(const ABaseFont: TFont; var ALogFont: TLogFont);
var
  LPEnd: PWideChar;
begin
  GetObject(ABaseFont.Handle, SizeOf(TLogFont), @ALogFont);

  with ALogFont do
  begin
    lfItalic := 0;
    lfUnderline := 0;
    lfStrikeOut := 0;

    LPEnd := StrEnd(lfFaceName);

    FillChar(LPEnd[1], @lfFaceName[High(lfFaceName)] - LPEnd, 0);
  end;
end;

{ TTextEditorFontStock }

procedure TTextEditorFontStock.CalculateFontMetrics(const AHandle: HDC; const ACharHeight: PInteger; const ACharWidth: PInteger);
var
  LTextMetric: TTextMetric;
  LCharInfo: TABC;
  LHasABC: LongBool;
begin
  GetTextMetrics(AHandle, LTextMetric);

  LHasABC := GetCharABCWidths(AHandle, Ord(' '), Ord(' '), LCharInfo);

  if not LHasABC then
  begin
    with LCharInfo do
    begin
      abcA := 0;
      abcB := LTextMetric.tmAveCharWidth;
      abcC := 0;
    end;

    LTextMetric.tmOverhang := 0;
  end;

  with LCharInfo do
    ACharWidth^ := abcA + Integer(abcB) + abcC + LTextMetric.tmOverhang;

  ACharHeight^ := Abs(LTextMetric.tmHeight);
end;

constructor TTextEditorFontStock.Create(const AInitialFont: TFont);
begin
  inherited Create;

  SetBaseFont(AInitialFont);
end;

destructor TTextEditorFontStock.Destroy;
begin
  ReleaseFontsInfo;

  Assert(FHandleRefCount = 0);

  inherited;
end;

function TTextEditorFontStock.GetBaseFont: TFont;
begin
  Result := FSharedFontsInfo^.BaseFont;
end;

function TTextEditorFontStock.GetCharWidth: Integer;
begin
  Result := FPCurrentFontData^.CharWidth;
end;

function TTextEditorFontStock.GetCharHeight: Integer;
begin
  Result := FPCurrentFontData^.CharHeight;
end;

function TTextEditorFontStock.GetFixedSizeFont: Boolean;
begin
  Result := FPCurrentFontData^.FixedSize;
end;

function TTextEditorFontStock.GetFontData(const AIndex: Integer): PTextEditorFontData;
begin
  Result := @FSharedFontsInfo^.FontsData[AIndex];
end;

function TTextEditorFontStock.InternalCreateFont(const AStyle: TFontStyles): HFont;
const
  FontWeights: array [Boolean] of Integer = (FW_NORMAL, FW_BOLD);
begin
  with FBaseLogFont do
  begin
    lfWeight := FontWeights[fsBold in AStyle];
    lfItalic := Ord(BOOL(fsItalic in AStyle));
    lfUnderline := Ord(BOOL(fsUnderline in AStyle));
    lfStrikeOut := Ord(BOOL(fsStrikeOut in AStyle));
  end;

  Result := CreateFontIndirect(FBaseLogFont);
end;

function TTextEditorFontStock.InternalGetHandle: HDC;
begin
  if FHandleRefCount = 0 then
  begin
    Assert(FHandle = 0);
    FHandle := GetDC(0);
  end;

  Inc(FHandleRefCount);

  Result := FHandle;
end;

procedure TTextEditorFontStock.InternalReleaseDC(const AValue: HDC);
begin
  Dec(FHandleRefCount);

  if FHandleRefCount <= 0 then
  begin
    Assert((FHandle <> 0) and (FHandle = AValue));

    ReleaseDC(0, FHandle);
    FHandle := 0;

    Assert(FHandleRefCount = 0);
  end;
end;

// [SC] 원본 2fb8693 — 관리자가 먼저 풀렸으면(GFontsInfoManager = nil) 공유 글꼴 정보도 이미 풀린 것이다.
// 그때는 잠금·참조를 되돌리지 않고 가리키던 것만 놓는다. 전에는 nil 관리자와 풀린 정보를 그대로 만졌다.
procedure TTextEditorFontStock.ReleaseFontHandles;
begin
  if FUsingFontHandles and Assigned(GFontsInfoManager) then
    GFontsInfoManager.UnlockFontsInfo(FSharedFontsInfo);

  FUsingFontHandles := False;
end;

procedure TTextEditorFontStock.ReleaseFontsInfo;
begin
  if not Assigned(FSharedFontsInfo) then
    Exit;

  if Assigned(GFontsInfoManager) then
  begin
    if FUsingFontHandles then
      GFontsInfoManager.UnlockFontsInfo(FSharedFontsInfo);

    GFontsInfoManager.ReleaseFontsInfo(FSharedFontsInfo);
  end;

  FUsingFontHandles := False;
  FSharedFontsInfo := nil;
end;

procedure TTextEditorFontStock.SetBaseFont(const AValue: TFont);
var
  LSharedFontsInfo: PTextEditorSharedFontsInfo;
begin
  if Assigned(AValue) then
  begin
    LSharedFontsInfo := GFontsInfoManager.GetFontsInfo(AValue);

    if LSharedFontsInfo = FSharedFontsInfo then
      GFontsInfoManager.ReleaseFontsInfo(LSharedFontsInfo)
    else
    begin
      ReleaseFontsInfo;
      FSharedFontsInfo := LSharedFontsInfo;
      FBaseLogFont := FSharedFontsInfo^.BaseLogFont;
      SetStyle(AValue.Style);
    end;
  end
  else
    raise ETextEditorFontStockException.Create(STextEditorValueMustBeSpecified);
end;

procedure TTextEditorFontStock.SetStyle(const AValue: TFontStyles);
var
  LIndex: Byte;
  LFontDataPointer: PTextEditorFontData;
  LHandle: HDC;
  LOldFont: HFont;
  LSize1, LSize2: TSize;
begin
  Assert(SizeOf(TFontStyles) = 1);

  LIndex := Byte(AValue);

  Assert(LIndex <= High(TTextEditorStockFontPatterns));

  UseFontHandles;

  LFontDataPointer := FontData[LIndex];

  if FPCurrentFontData = LFontDataPointer then
    Exit;

  FPCurrentFontData := LFontDataPointer;

  with LFontDataPointer^ do
  if Handle <> 0 then
  begin
    FCurrentFont := Handle;
    FCurrentStyle := Style;
    Exit;
  end;

  FCurrentFont := InternalCreateFont(AValue);

  LHandle := InternalGetHandle;
  LOldFont := SelectObject(LHandle, FCurrentFont);

  GetTextExtentPoint32(LHandle, 'W', 1, LSize1);
  GetTextExtentPoint32(LHandle, '!', 1, LSize2);

  with FPCurrentFontData^ do
  begin
    Handle := FCurrentFont;
    CalculateFontMetrics(LHandle, @CharHeight, @CharWidth);
    FixedSize := LSize1.cx = LSize2.cx;
  end;

  SelectObject(LHandle, LOldFont);
  InternalReleaseDC(LHandle);
end;

procedure TTextEditorFontStock.UseFontHandles;
begin
  if not FUsingFontHandles and Assigned(GFontsInfoManager) then
  begin
    GFontsInfoManager.LockFontsInfo(FSharedFontsInfo);
    FUsingFontHandles := True;
  end;
end;

{ TTextEditorPaintHelper }

constructor TTextEditorPaintHelper.Create(const ACalcExtentBaseStyle: TFontStyles; const ABaseFont: TFont);
begin
  inherited Create;

  FFontStock := TTextEditorFontStock.Create(ABaseFont);
  FStockBitmap := Vcl.Graphics.TBitmap.Create;
  FStockBitmap.Canvas.Brush.Color := TColors.White;
  FCalcExtentBaseStyle := ACalcExtentBaseStyle;
  FColor := TColors.SysWindowText;
  FBackgroundColor := TColors.SysWindow;

  SetBaseFont(ABaseFont);
end;

destructor TTextEditorPaintHelper.Destroy;
begin
  FStockBitmap.Free;
  FFontStock.Free;

  inherited;
end;

procedure TTextEditorPaintHelper.BeginDrawing(const AHandle: HDC);
begin
  if FHandle = AHandle then
    Assert(FHandle <> 0)
  else
  begin
    Assert((FHandle = 0) and (AHandle <> 0) and (FDrawingCount = 0));

    FHandle := AHandle;
    FSaveHandle := SaveDC(AHandle);
    SelectObject(AHandle, FCurrentFont);

    Winapi.Windows.SetTextColor(AHandle, ColorToRGB(FColor));
    Winapi.Windows.SetBkColor(AHandle, ColorToRGB(FBackgroundColor));
  end;

  Inc(FDrawingCount);
end;

procedure TTextEditorPaintHelper.EndDrawing;
begin
  Assert(FDrawingCount >= 1);

  Dec(FDrawingCount);

  if FDrawingCount <= 0 then
  begin
    if FHandle <> 0 then
      RestoreDC(FHandle, FSaveHandle);

    FSaveHandle := 0;
    FHandle := 0;
    FDrawingCount := 0;
  end;
end;

procedure TTextEditorPaintHelper.SetBaseFont(const AValue: TFont);
begin
  if Assigned(AValue) then
  begin
    FStockBitmap.Canvas.Font.Assign(AValue);
    FStockBitmap.Canvas.Font.Style := [];

    with FFontStock do
    begin
      SetBaseFont(AValue);
      SetStyle(FCalcExtentBaseStyle);
      FCharWidth := GetCharWidth;
      FCharHeight := GetCharHeight;
      FFixedSizeFont := GetFixedSizeFont;
    end;

    SetStyle(AValue.Style);
  end
  else
    raise ETextEditorPaintHelperException.Create(STextEditorValueMustBeSpecified);
end;

procedure TTextEditorPaintHelper.SetBaseStyle(const AValue: TFontStyles);
begin
  if FCalcExtentBaseStyle <> AValue then
  begin
    FCalcExtentBaseStyle := AValue;

    with FFontStock do
    begin
      SetStyle(AValue);
      FCharWidth := GetCharWidth;
      FCharHeight := GetCharHeight;
      FFixedSizeFont := GetFixedSizeFont;
    end;
  end;
end;

procedure TTextEditorPaintHelper.SetStyle(const AValue: TFontStyles);
begin
  with FFontStock do
  begin
    SetStyle(AValue);
    Self.FCurrentFont := FontHandle;
  end;

  FStockBitmap.Canvas.Font.Style := AValue;

  if FHandle <> 0 then
    SelectObject(FHandle, FCurrentFont);
end;

procedure TTextEditorPaintHelper.SetForegroundColor(const AValue: TColor);
begin
  if FColor <> AValue then
  begin
    FColor := AValue;

    if FHandle <> 0 then
      SetTextColor(FHandle, ColorToRGB(AValue));
  end;
end;

procedure TTextEditorPaintHelper.SetBackgroundColor(const AValue: TColor);
begin
  if FBackgroundColor <> AValue then
  begin
    FBackgroundColor := AValue;

    if FHandle <> 0 then
      Winapi.Windows.SetBkColor(FHandle, ColorToRGB(AValue));
  end;
end;

initialization

  GFontsInfoManager := TTextEditorFontsInfoManager.Create;

finalization

  GFontsInfoManager.Free;

end.
