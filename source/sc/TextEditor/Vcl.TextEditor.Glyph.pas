{ 거터·표시 칸에 놓이는 <b>표식 하나의 상태</b> — 켜져 있는가, 어디에 놓이는가.

  주의: <b>이름이 「글리프」인데 그림이 없다.</b> 예전에는 <c>TBitmap</c> 둘(바깥에서 꽂는 것과
  리소스에서 읽는 내장본)을 들고 마스크 색으로 투명 처리해 GDI <c>Canvas.Draw</c> 로 찍었다.
  그리는 길은 2026-09-11에 지웠고, 비트맵은 <b>그 뒤로 아무도 읽지 않았다</b> — 그런데도
  편집기 하나가 뜰 때마다 이 객체 다섯이 <b>비트맵 열 개</b>를 만들고 있었다(실측 2026-09-15:
  <c>ActiveLine</c>·<c>CodeFolding.Hint.Indicator</c>·<c>Scroll</c>·<c>SyncEdit</c>·<c>WordWrap</c>).
  이름을 바꾸지 않은 것은 <c>uses</c> 와 프로퍼티 이름이 저장소 곳곳에 박혀 있어서다.

  주의: <b>남긴 둘에는 임자가 있다.</b> <c>Visible</c> 은 <b>동작을 가른다</b>(동기 편집 시작
  자리를 누를 수 있는가 · 접힘 표시를 그리는가), <c>Left</c> 는 그 자리의 가로 위치다.
  <c>Bitmap</c>·<c>MaskColor</c>·<c>Width</c>·<c>Height</c> 는 <b>꽂아도 아무 일이 없어</b>
  지웠다 — 남겨 두면 쓰는 사람이 원인을 한참 찾는다.

  주의: 그림이 다시 필요해지면 <c>SvgIcons</c>(Vcl.Svg)에서 이름으로 가져다 D2D 로 그린다. 마스크 색
  방식은 DPI·테마를 못 따라가고 가장자리가 계단으로 남는다. }
unit Vcl.TextEditor.Glyph;

interface

{$REGION 'uses'}
uses
  System.Classes;
{$ENDREGION}

type
  TTextEditorGlyph = class(TPersistent)
  strict private
    FLeft: Integer;
    FVisible: Boolean;

    FOnChange: TNotifyEvent;
    procedure SetLeft(const AValue: Integer);
    procedure SetVisible(const AValue: Boolean);
  public
    /// <summary>표식 하나를 만든다.</summary>
    /// <remarks>주의: 인자 없는 생성자다 — 예전에는 리소스 이름과 마스크 색을 받아 비트맵을
    ///   읽었다(유닛 머리말). 부르는 쪽이 넘기던 값은 전부 버려졌다.</remarks>
    constructor Create;
    procedure Assign(ASource: TPersistent); override;
    /// <summary>화면 배율이 바뀌었다 — 가로 위치를 그만큼 옮긴다.</summary>
    /// <param name="AMultiplier">새 배율의 분자.</param>
    /// <param name="ADivider">새 배율의 분모.</param>
    procedure ChangeScale(const AMultiplier, ADivider: Integer);
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  published
    /// <summary>표식의 가로 위치(왼쪽에서). 96DPI 기준.</summary>
    property Left: Integer read FLeft write SetLeft default 2;
    /// <summary>이 표식을 쓰는가. <b>동작을 가른다</b>(유닛 머리말).</summary>
    property Visible: Boolean read FVisible write SetVisible default True;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows;   { MulDiv }
{$ENDREGION}

constructor TTextEditorGlyph.Create;
begin
  inherited Create;

  FVisible := True;
  FLeft := 2;
end;

procedure TTextEditorGlyph.Assign(ASource: TPersistent);
begin
  if Assigned(ASource) and (ASource is TTextEditorGlyph) then
  begin
    var LSource := TTextEditorGlyph(ASource);

    FVisible := LSource.FVisible;
    FLeft := LSource.FLeft;

    if Assigned(FOnChange) then
    begin
      FOnChange(Self);
    end;
  end
  else
  begin
    inherited Assign(ASource);
  end;
end;

procedure TTextEditorGlyph.ChangeScale(const AMultiplier, ADivider: Integer);
begin
  { 주의: 배율을 그대로 쓴다 — 정수 나눗셈으로 몫을 먼저 내면 125%·150% 에서 1 이 되어 배율이
    죽는다(그 DPI 에서 자리가 안 옮겨졌다). }
  FLeft := MulDiv(FLeft, AMultiplier, ADivider);
end;

procedure TTextEditorGlyph.SetVisible(const AValue: Boolean);
begin
  if FVisible = AValue then
  begin
    Exit;
  end;

  FVisible := AValue;

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TTextEditorGlyph.SetLeft(const AValue: Integer);
begin
  if FLeft = AValue then
  begin
    Exit;
  end;

  FLeft := AValue;

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

end.
