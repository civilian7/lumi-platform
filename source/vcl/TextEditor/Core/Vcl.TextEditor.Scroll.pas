unit Vcl.TextEditor.Scroll;

interface

uses
  System.Classes, System.UITypes, Vcl.TextEditor.Glyph, Vcl.TextEditor.Scroll.Hint, Vcl.TextEditor.Scroll.Shadow, Vcl.TextEditor.Types;

const
  { 주의: <c>soAutoHide</c> 를 기본에서 뺀다 — 에디터·메모는 내용이 넘치는 한
    <b>항상 보이는</b> 것이 이 저장소의 규약이다(<c>TScrollController</c> 의
    "AutoHide=False 면 … 에디터/메모" 주석, <c>TMemo</c> 동작).
    켜 두었더니 읽기 전용이라 포커스를 받지 않는 뷰(갤러리 소스 탭)에서
    내용이 넘쳐도 바가 나타나지 않았다 — 가로 바는 맨 아래라 우연히 지나갈 일조차 없다.
    오버레이로 두고 싶으면 호스트가 <c>Scroll.Options</c> 에 다시 넣으면 된다. }
  TEXTEDITOR_DEFAULT_SCROLL_OPTIONS = [soAutoDisableScrollButtons, soShowVerticalScrollHint,
    soWheelClickMove];

type
  TTextEditorScroll = class(TPersistent)
  strict private
    FBars: System.UITypes.TScrollStyle;
    FClickPastEndOfFile: Boolean;
    FDragging: Boolean;
    FHint: TTextEditorScrollHint;
    FIndicator: TTextEditorGlyph;
    FOptions: TTextEditorScrollOptions;
    FPastEndOfFileLines: Integer;
    FShadow: TTextEditorScrollShadow;

    FOnChange: TNotifyEvent;

    procedure DoChange;
    procedure SetBars(const AValue: System.UITypes.TScrollStyle);
    procedure SetPastEndOfFileLines(const AValue: Integer);
    procedure SetHint(const AValue: TTextEditorScrollHint);
    procedure SetIndicator(const AValue: TTextEditorGlyph);
    procedure SetOnChange(const AValue: TNotifyEvent);
    procedure SetOptions(const AValue: TTextEditorScrollOptions);
  public
    constructor Create;
    destructor Destroy; override;

    procedure Assign(ASource: TPersistent); override;
    procedure SetOption(const AOption: TTextEditorScrollOption; const AEnabled: Boolean);

    property Dragging: Boolean read FDragging write FDragging;
    property OnChange: TNotifyEvent read FOnChange write SetOnChange;
  published
    property Bars: System.UITypes.TScrollStyle read FBars write SetBars default System.UITypes.TScrollStyle.ssBoth;
    /// <summary>
    ///   마지막 줄 <b>아래 빈 자리</b>를 누르면 커서를 문서 끝으로 옮길 것인가.
    ///   기본 <c>True</c>(예전 동작). <c>False</c> 면 그 자리의 클릭은 <b>아무 일도 하지 않는다</b>.
    /// </summary>
    /// <remarks>
    ///   주의: <b>「문서 끝」이 곧 「왼쪽 끝」인 문서가 많다.</b> 글 파일은 대개 줄바꿈으로 끝나므로
    ///   편집기의 진짜 마지막 줄은 <b>빈 줄</b>이고, 그 끝은 1칸이다. 그래서 긴 줄의 오른쪽을
    ///   보고 있다가 아래 빈 자리를 누르면 커서를 보여 주려고 화면이 <b>맨 왼쪽으로 끌려간다</b>
    ///   — 읽던 자리를 잃는다(사용자 신고 2026-09-14).
    ///   <para>주의: <see cref="PastEndOfFileLines"/> 로 <b>일부러</b> 빈 자리를 둔 화면에서는 그 자리가
    ///   「숨 트일 여백」이지 문서의 일부가 아니므로, 눌러도 가만히 있는 편이 맞다.</para>
    /// </remarks>
    property ClickPastEndOfFile: Boolean read FClickPastEndOfFile write FClickPastEndOfFile default True;
    property Hint: TTextEditorScrollHint read FHint write SetHint;
    property Indicator: TTextEditorGlyph read FIndicator write SetIndicator;
    property Options: TTextEditorScrollOptions read FOptions write SetOptions default TEXTEDITOR_DEFAULT_SCROLL_OPTIONS;
    /// <summary>
    ///   <c>soPastEndOfFileMarker</c> 가 켜졌을 때 마지막 줄 뒤로 더 굴릴 <b>줄 수</b>.
    ///   <c>0</c>(기본)이면 예전처럼 <b>한 화면</b>만큼.
    /// </summary>
    /// <remarks>
    ///   주의: <b>「한 화면」이 늘 맞는 값은 아니다.</b> 그것은 코드 편집기의 관습이고
    ///   (VS Code 의 <c>scrollBeyondLastLine</c>), 옆에 <b>같은 글을 그리는 다른 판</b>이
    ///   놓이는 화면 — 마크다운 편집기의 나란히 보기 같은 — 에서는 두 판의 끝이 한 화면씩
    ///   어긋나 <b>같은 자리를 보고 있지 않은 것처럼</b> 보인다(사용자 지시 2026-09-14:
    ///   「에디터의 마지막 줄 아래 여백을 미리보기와 맞추자」).
    ///   <para>주의: 그렇다고 0 으로 돌아가면 끝줄이 <b>창 밑변에 붙어</b> 답답해진다 —
    ///   그래서 「끄거나 한 화면」이 아니라 <b>몇 줄</b>을 정할 수 있게 둔다.</para>
    /// </remarks>
    property PastEndOfFileLines: Integer read FPastEndOfFileLines write SetPastEndOfFileLines default 0;
    property Shadow: TTextEditorScrollShadow read FShadow write FShadow;
  end;

implementation


constructor TTextEditorScroll.Create;
begin
  inherited;

  FClickPastEndOfFile := True;
  FDragging := False;
  FOptions := TEXTEDITOR_DEFAULT_SCROLL_OPTIONS;
  FPastEndOfFileLines := 0;
  FBars := System.UITypes.TScrollStyle.ssBoth;
  FHint := TTextEditorScrollHint.Create;
  FIndicator := TTextEditorGlyph.Create;
  FShadow := TTextEditorScrollShadow.Create;
end;

destructor TTextEditorScroll.Destroy;
begin
  FHint.Free;
  FIndicator.Free;
  FShadow.Free;

  inherited;
end;

procedure TTextEditorScroll.SetOnChange(const AValue: TNotifyEvent);
begin
  FOnChange := AValue;
  FShadow.OnChange := AValue;
end;

procedure TTextEditorScroll.SetBars(const AValue: System.UITypes.TScrollStyle);
begin
  if FBars <> AValue then
  begin
    FBars := AValue;

    DoChange;
  end;
end;

procedure TTextEditorScroll.DoChange;
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TTextEditorScroll.Assign(ASource: TPersistent);
begin
  if Assigned(ASource) and (ASource is TTextEditorScroll) then
  with ASource as TTextEditorScroll do
  begin
    Self.FBars := FBars;
    Self.FClickPastEndOfFile := FClickPastEndOfFile;
    Self.FHint.Assign(FHint);
    Self.FIndicator.Assign(FIndicator);
    Self.FShadow.Assign(FShadow);
    Self.FOptions := FOptions;
    Self.FPastEndOfFileLines := FPastEndOfFileLines;

    Self.DoChange;
  end
  else
    inherited Assign(ASource);
end;

procedure TTextEditorScroll.SetOption(const AOption: TTextEditorScrollOption; const AEnabled: Boolean);
begin
  if AEnabled then
    Include(FOptions, AOption)
  else
    Exclude(FOptions, AOption);
end;

procedure TTextEditorScroll.SetOptions(const AValue: TTextEditorScrollOptions);
begin
  if FOptions <> AValue then
  begin
    FOptions := AValue;

    DoChange;
  end;
end;

procedure TTextEditorScroll.SetPastEndOfFileLines(const AValue: Integer);
begin
  var LValue := AValue;

  if LValue < 0 then
    LValue := 0;

  if FPastEndOfFileLines <> LValue then
  begin
    FPastEndOfFileLines := LValue;

    DoChange;
  end;
end;

procedure TTextEditorScroll.SetHint(const AValue: TTextEditorScrollHint);
begin
  FHint.Assign(AValue);
end;

procedure TTextEditorScroll.SetIndicator(const AValue: TTextEditorGlyph);
begin
  FIndicator.Assign(AValue);
end;

end.
