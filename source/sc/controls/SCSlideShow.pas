/// <summary>
///   슬라이드쇼 컨트롤. .slide(zip) 덱을 자체적으로 로드해 페이지를 탐색하고
///   sc_slidefx.dll 기반 전환 효과로 페이지 전환 애니메이션을 재생합니다.
///   TSCCustomControl 을 상속하며 SC 컨트롤 라이브러리의 D2D 레이어로 렌더링합니다.
/// </summary>
unit SCSlideShow;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.UITypes,
  System.Math,
  System.Zip,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  Winapi.Messages,
  Winapi.ActiveX,
  Winapi.Wincodec,
  Winapi.D2D1,
  Vcl.Controls,
  SCJson,
  SCJsonHelpers,
  SCAnimTypes,
  SCBase,
  SCDirect2D,
  SCSlideFx,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

type
  /// <summary>
  ///   페이지 전환 이징 함수 종류.
  /// </summary>
  TSCSlideEasing = (
    seLinear,
    seInQuad,
    seOutQuad,
    seInOutQuad,
    seInCubic,
    seOutCubic,
    seInOutCubic,
    seBounceOut
  );

  /// <summary>
  ///   디코드된 슬라이드 페이지의 top-down 32bpp BGRA 픽셀 버퍼.
  /// </summary>
  TSCSlidePageBgra = record
    Data: TBytes;
    W: Integer;
    H: Integer;
    Stride: Integer;
  end;

  /// <summary>
  ///   슬라이드쇼 컨트롤. LoadFromFile 로 .slide 덱을 열고 Next/Prev/GoToPage 로
  ///   페이지를 이동하면 Effect/Easing/DurationMs 로 설정된 전환 애니메이션을 재생합니다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCSlideShow = class(TSCCustomControl, ISCAccessible)
  private
    FActiveIndex: Integer;
    FCurrentBgra: TSCSlidePageBgra;
    FCurrentBitmap: ID2D1Bitmap;
    /// <summary>열린 덱의 원본 바이트 — <c>.dfm</c> 에 그대로 실린다.</summary>
    FDeckData: TBytes;
    /// <summary><see cref="FZip"/> 이 읽는 스트림. TZipFile 은 넘겨받은 스트림을 해제하지 않으므로 여기서 갖는다.</summary>
    FDeckStream: TBytesStream;
    FDeviceGen: Cardinal;
    FDurationMs: Integer;
    FEasing: TSCSlideEasing;
    FEffect: Integer;
    FPages: TArray<string>;
    FTitle: string;
    FTransBitmap: ID2D1Bitmap;
    FTransBuf: TBytes;
    FTransNew: TSCSlidePageBgra;
    FTransOld: TSCSlidePageBgra;
    FZip: TZipFile;

    /// <summary>폼을 읽는 동안 받은 <see cref="ActiveIndex"/> — 덱이 다 읽힌 뒤(Loaded)에 적용한다.</summary>
    FPendingIndex: Integer;

    FOnChange: TNotifyEvent;

    procedure BuildPageList;
    /// <summary>바이트로 덱을 연다. 비어 있으면 덱을 닫는다. 0번 페이지를 전환 없이 보인다.</summary>
    procedure OpenDeck(const ABytes: TBytes; const ATitle: string);
    procedure ReadDeck(AStream: TStream);
    procedure WriteDeck(AStream: TStream);
    /// <summary>전환 없이 그 페이지를 곧바로 보인다.</summary>
    procedure ShowPageNow(AIndex: Integer);
    procedure CancelTransition;
    function  DecodePage(const AIndex: Integer): TSCSlidePageBgra;
    procedure DrawFit(const ABitmap: ID2D1Bitmap; AW, AH: Integer);
    procedure EnsureCurrentBitmap;
    procedure EnsureTransBitmap;
    procedure FinishTransition;
    function  GetPageCount: Integer;
    function  IsTransitioning: Boolean;
    procedure RenderTransitionFrame(const AProgress: Single);
    procedure SetActiveIndex(const AValue: Integer);
    procedure SetDurationMs(const AValue: Integer);
    procedure SetEasing(const AValue: TSCSlideEasing);
    procedure SetEffect(const AValue: Integer);
    procedure StartTransition(const ATargetIndex: Integer);
  protected
    /// <summary>열린 덱을 <c>.dfm</c> 에 이진 블록(<c>Deck</c>)으로 싣는다.</summary>
    /// <remarks>
    ///   주의: 디자이너에서 「불러오기」로 연 덱이 폼과 함께 남게 하려고 파일 경로가 아니라
    ///   <b>바이트</b>를 싣는다 — 경로를 실으면 다른 컴퓨터에서 폼을 열 때 덱이 사라진다.
    ///   덱이 크면 <c>.dfm</c> 도 그만큼 커진다.
    /// </remarks>
    procedure DefineProperties(AFiler: TFiler); override;
    procedure Loaded; override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    function  WantKeyDlgCode: Word; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    // ISCAccessible — 슬라이드쇼 컨테이너(역할만, 패턴 없음).
    function  UIARole: TSCUIARole;
    function  UIAName: string;
    function  UIAValue: string;
    function  UIAPatterns: TSCUIAPatterns;
    function  UIAEnabled: Boolean;
    procedure UIAInvoke;
    function  UIAToggleState: TSCUIAToggle;
    procedure UIAToggle;
    function  UIAReadOnly: Boolean;
    procedure UIASetValue(const AValue: string);
    function  UIAElements: TSCUIAElements;
    procedure UIAElementInvoke(const AId: Integer);
    procedure UIAElementSelect(const AId: Integer);
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean);
    function  UIASelected: Boolean;
    procedure UIASelectSelf;
    procedure UIAElementToggle(const AId: Integer);
    function  UIARange: TSCUIARange;
    procedure UIARangeSetValue(const AValue: Double);
    function  UIAExpanded: Boolean;
    procedure UIAExpandSelf(const AExpand: Boolean);

    /// <summary>지정한 페이지로 전환 애니메이션과 함께 이동합니다. 범위를 벗어나면 클램프합니다.</summary>
    /// <param name="AIndex">이동할 페이지 인덱스(0 기반).</param>
    procedure GoToPage(const AIndex: Integer);
    /// <summary>
    ///   .slide 파일(STORE zip)을 열어 페이지 목록을 구성하고 0번 페이지를
    ///   전환 애니메이션 없이 즉시 표시합니다. 진행 중이던 전환은 중단됩니다.
    /// </summary>
    /// <param name="APath">.slide 파일 경로.</param>
    /// <exception cref="Exception">zip 을 열 수 없는 경우(TZipFile.Open 이 발생시키는 예외) 전파됩니다.</exception>
    procedure LoadFromFile(const APath: string);
    /// <summary>스트림의 현재 위치부터 끝까지를 .slide 덱으로 읽어 엽니다. 0번 페이지를 전환 없이 표시합니다.</summary>
    /// <param name="AStream">.slide(zip) 바이트가 든 스트림.</param>
    /// <exception cref="Exception">zip 을 열 수 없는 경우 전파됩니다.</exception>
    procedure LoadFromStream(AStream: TStream);
    /// <summary>덱을 닫고 화면을 비웁니다.</summary>
    procedure Clear;
    /// <summary>다음 페이지로 전환 애니메이션과 함께 이동합니다. 마지막 페이지면 아무 동작도 하지 않습니다.</summary>
    procedure Next;
    /// <summary>이전 페이지로 전환 애니메이션과 함께 이동합니다. 첫 페이지면 아무 동작도 하지 않습니다.</summary>
    procedure Prev;

    /// <summary>로드된 덱의 전체 페이지 수. 덱이 없으면 0.</summary>
    property PageCount: Integer read GetPageCount;
  published
    /// <summary>
    ///   현재(또는 전환 목표) 페이지 인덱스. 값을 설정하면 GoToPage 와 동일하게
    ///   전환 애니메이션과 함께 이동합니다. 기본값 0.
    /// </summary>
    property ActiveIndex: Integer read FActiveIndex write SetActiveIndex default 0;
    /// <summary>sc_slidefx 전환 효과 인덱스(0..sc_slidefx_count-1). 기본값 0(fade).</summary>
    property Effect: Integer read FEffect write SetEffect default 0;
    /// <summary>전환 애니메이션 이징 함수. 기본값 seInOutCubic.</summary>
    property Easing: TSCSlideEasing read FEasing write SetEasing default seInOutCubic;
    /// <summary>전환 애니메이션 지속 시간(밀리초). 기본값 800.</summary>
    property DurationMs: Integer read FDurationMs write SetDurationMs default 800;
    /// <summary>화살표로 페이지를 넘기므로 기본으로 탭 정지점이다.</summary>
    property TabStop default True;
    /// <summary>페이지 전환이 확정(완료)될 때마다 발생합니다.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

{$REGION 'uses'}
uses
  System.Win.ComObj,
  SCAnimate,
  SCStyle,
  SCTheme,
  SCWic;
{$ENDREGION}

// 이 컨트롤의 공개 이징 종류를 전역 애니메이션 엔진의 이징으로 옮긴다.
//   주의: published 프로퍼티라 enum 자체는 바꾸지 않는다 — 기존 .dfm 이 값 이름으로 스트리밍되기 때문.
//     계산만 SCAnimTypes.SCApplyEase 에 위임한다(공식은 동일).
function EaseKindOf(const AEasing: TSCSlideEasing): TSCEaseKind;
begin
  case AEasing of
    seInQuad:
      Result := ekInQuad;
    seOutQuad:
      Result := ekOutQuad;
    seInOutQuad:
      Result := ekInOutQuad;
    seInCubic:
      Result := ekInCubic;
    seOutCubic:
      Result := ekOutCubic;
    seInOutCubic:
      Result := ekInOutCubic;
    seBounceOut:
      Result := ekOutBounce;
  else
    Result := ekLinear;
  end;
end;

{$REGION 'TSCSlideShow'}

constructor TSCSlideShow.Create(AOwner: TComponent);
begin
  inherited;

  FActiveIndex := 0;
  FEffect := 0;
  FEasing := seInOutCubic;
  FDurationMs := 800;
  TabStop := True;

  Width := 320;
  Height := 240;
end;

destructor TSCSlideShow.Destroy;
begin
  { 진행 중인 전환을 끊는다 — 엔진이 대상 파괴도 감시하지만 명시적으로. }
  TSCAnimate.Stop(Self);
  FCurrentBitmap := nil;
  FTransBitmap := nil;

  if Assigned(FZip) then
  begin
    FZip.Close;
  end;

  FreeAndNil(FZip);
  FreeAndNil(FDeckStream);

  inherited;
end;

procedure TSCSlideShow.Clear;
begin
  OpenDeck(nil, '');
end;

procedure TSCSlideShow.DefineProperties(AFiler: TFiler);
begin
  inherited;

  AFiler.DefineBinaryProperty('Deck', ReadDeck, WriteDeck, Length(FDeckData) > 0);
end;

procedure TSCSlideShow.ReadDeck(AStream: TStream);
begin
  var LBytes: TBytes;
  SetLength(LBytes, AStream.Size - AStream.Position);
  if Length(LBytes) > 0 then
  begin
    AStream.ReadBuffer(LBytes[0], Length(LBytes));
  end;

  OpenDeck(LBytes, '');
end;

procedure TSCSlideShow.WriteDeck(AStream: TStream);
begin
  if Length(FDeckData) > 0 then
  begin
    AStream.WriteBuffer(FDeckData[0], Length(FDeckData));
  end;
end;

procedure TSCSlideShow.Loaded;
begin
  inherited;

  if (FPendingIndex > 0) and (FPendingIndex < PageCount) then
  begin
    ShowPageNow(FPendingIndex);
  end;

  FPendingIndex := 0;
end;

procedure TSCSlideShow.ShowPageNow(AIndex: Integer);
begin
  CancelTransition;
  FActiveIndex := AIndex;
  FCurrentBgra := DecodePage(AIndex);
  FCurrentBitmap := nil;
  Invalidate;
end;

procedure TSCSlideShow.OpenDeck(const ABytes: TBytes; const ATitle: string);
begin
  CancelTransition;

  if Assigned(FZip) then
  begin
    FZip.Close;
  end;

  FreeAndNil(FZip);
  FreeAndNil(FDeckStream);
  FDeckData := nil;
  FPages := [];
  FTitle := ATitle;
  FActiveIndex := 0;
  FCurrentBgra := Default(TSCSlidePageBgra);
  FCurrentBitmap := nil;

  if Length(ABytes) > 0 then
  begin
    FDeckStream := TBytesStream.Create(ABytes);
    FZip := TZipFile.Create;
    try
      FZip.Open(FDeckStream, zmRead);
    except
      FreeAndNil(FZip);
      FreeAndNil(FDeckStream);
      raise;
    end;

    FDeckData := ABytes;
    BuildPageList;
    FCurrentBgra := DecodePage(0);
  end;

  Invalidate;
end;

procedure TSCSlideShow.BuildPageList;
begin
  FPages := [];
  var LManifestIdx := FZip.IndexOf('deck.json');
  if LManifestIdx >= 0 then
  begin
    var LBytes: TBytes;
    FZip.Read('deck.json', LBytes);
    { 주의: TryParseObj 는 깨진 JSON 에 예외 대신 nil 을 준다 — 남이 만든 묶음 파일이라
      망가져 있을 수 있고, 그때는 빈 자료로 두는 것이 종전 동작이다. }
    var LJson := TSCJsonHelper.TryParseObj(TEncoding.UTF8.GetString(LBytes));

    if Assigned(LJson) then
    begin
      try
        { 키가 없을 때 빈 문자열로 덮지 않는다 — 종전에도 있을 때만 대입했다. }
        if LJson.Contains('title') then
        begin
          FTitle := LJson.S['title'];
        end;

        var LArr := LJson.PathArr('pages');
        if Assigned(LArr) then
        begin
          for var LItem in LArr do
          begin
            if FZip.IndexOf(LItem.Value) >= 0 then
            begin
              FPages := FPages + [LItem.Value];
            end;
          end;
        end;
      finally
        LJson.Free;
      end;
    end;
  end;

  if Length(FPages) = 0 then
  begin
    for var I := 0 to FZip.FileCount - 1 do
    begin
      if SameText(TPath.GetExtension(FZip.FileName[I]), '.png') then
      begin
        FPages := FPages + [FZip.FileName[I]];
      end;
    end;

    TArray.Sort<string>(FPages, TComparer<string>.Construct(
      function(const L, R: string): Integer
      begin
        Result := CompareText(L, R);
      end));
  end;
end;

procedure TSCSlideShow.CancelTransition;
begin
  TSCAnimate.Stop(Self);
  FTransOld.Data := nil;
  FTransNew.Data := nil;
  FTransBuf := nil;
  FTransBitmap := nil;
end;

function TSCSlideShow.DecodePage(const AIndex: Integer): TSCSlidePageBgra;
begin
  Result.Data := nil;
  Result.W := 0;
  Result.H := 0;
  Result.Stride := 0;
  if (AIndex < 0) or (AIndex >= Length(FPages)) then
  begin
    Exit;
  end;

  var LBytes: TBytes;
  FZip.Read(FPages[AIndex], LBytes);

  var LStream: IStream := TStreamAdapter.Create(TBytesStream.Create(LBytes), soOwned);
  var LFactory := TSCWic.Factory;
  if LFactory = nil then
  begin
    OleError(REGDB_E_CLASSNOTREG);
  end;

  var LDecoder: IWICBitmapDecoder;
  OleCheck(LFactory.CreateDecoderFromStream(LStream, GUID_NULL, WICDecodeMetadataCacheOnDemand, LDecoder));

  var LFrame: IWICBitmapFrameDecode;
  OleCheck(LDecoder.GetFrame(0, LFrame));

  var LConv: IWICFormatConverter;
  OleCheck(LFactory.CreateFormatConverter(LConv));
  OleCheck(LConv.Initialize(LFrame, GUID_WICPixelFormat32bppBGRA, WICBitmapDitherTypeNone, nil, 0.0,
    WICBitmapPaletteTypeCustom));

  var LW: Cardinal := 0;
  var LH: Cardinal := 0;
  OleCheck(LConv.GetSize(LW, LH));

  Result.W := Integer(LW);
  Result.H := Integer(LH);
  Result.Stride := Integer(LW) * 4;
  SetLength(Result.Data, Result.Stride * Integer(LH));
  OleCheck(LConv.CopyPixels(nil, Result.Stride, Length(Result.Data), @Result.Data[0]));
end;

procedure TSCSlideShow.DrawFit(const ABitmap: ID2D1Bitmap; AW, AH: Integer);
begin
  if (ABitmap = nil) or (AW <= 0) or (AH <= 0) then
  begin
    Exit;
  end;

  var LCW := ClientWidth;
  var LCH := ClientHeight;
  if (LCW <= 0) or (LCH <= 0) then
  begin
    Exit;
  end;

  var LScale := Min(LCW / AW, LCH / AH);
  var LDW := Round(AW * LScale);
  var LDH := Round(AH * LScale);
  var LX := (LCW - LDW) div 2;
  var LY := (LCH - LDH) div 2;

  D2D.DrawBitmap(ABitmap, Rect(LX, LY, LX + LDW, LY + LDH));
end;

procedure TSCSlideShow.EnsureCurrentBitmap;
begin
  if (FCurrentBitmap = nil) and (FCurrentBgra.W > 0) and (FCurrentBgra.H > 0) and (Length(FCurrentBgra.Data) > 0) then
  begin
    FCurrentBitmap := D2D.CreateBitmapFromBuffer(PCardinal(@FCurrentBgra.Data[0]), FCurrentBgra.W, FCurrentBgra.H);
  end;
end;

procedure TSCSlideShow.EnsureTransBitmap;
begin
  if (FTransBitmap = nil) and (FTransNew.W > 0) and (FTransNew.H > 0) and (Length(FTransBuf) > 0) then
  begin
    FTransBitmap := D2D.CreateBitmapFromBuffer(PCardinal(@FTransBuf[0]), FTransNew.W, FTransNew.H);
  end;
end;

procedure TSCSlideShow.FinishTransition;
begin
  FCurrentBgra := FTransNew;
  FCurrentBitmap := nil;
  FTransOld.Data := nil;
  FTransNew.Data := nil;
  FTransBuf := nil;

  Invalidate;

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

function TSCSlideShow.GetPageCount: Integer;
begin
  Result := Length(FPages);
end;

procedure TSCSlideShow.GoToPage(const AIndex: Integer);
begin
  if PageCount = 0 then
  begin
    Exit;
  end;

  var LIndex := AIndex;
  if LIndex < 0 then
  begin
    LIndex := 0;
  end;

  if LIndex > PageCount - 1 then
  begin
    LIndex := PageCount - 1;
  end;

  if LIndex = FActiveIndex then
  begin
    Exit;
  end;

  StartTransition(LIndex);
end;

function TSCSlideShow.IsTransitioning: Boolean;
begin
  Result := (Length(FTransBuf) > 0) and TSCAnimate.IsAnimating(Self);
end;

procedure TSCSlideShow.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;

  case AKey of
    VK_LEFT, VK_PRIOR:
      begin
        Prev;
        AKey := 0;
      end;
    VK_RIGHT, VK_NEXT, VK_SPACE:
      begin
        Next;
        AKey := 0;
      end;
    VK_HOME:
      begin
        GoToPage(0);
        AKey := 0;
      end;
    VK_END:
      begin
        GoToPage(PageCount - 1);
        AKey := 0;
      end;
  end;
end;

procedure TSCSlideShow.LoadFromFile(const APath: string);
begin
  OpenDeck(TFile.ReadAllBytes(APath), TPath.GetFileNameWithoutExtension(APath));
end;

procedure TSCSlideShow.LoadFromStream(AStream: TStream);
begin
  var LBytes: TBytes;
  SetLength(LBytes, AStream.Size - AStream.Position);
  if Length(LBytes) > 0 then
  begin
    AStream.ReadBuffer(LBytes[0], Length(LBytes));
  end;

  OpenDeck(LBytes, '');
end;

procedure TSCSlideShow.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if IsTransitioning then
  begin
    Exit;
  end;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  if AX < ClientWidth div 2 then
  begin
    Prev;
  end
  else
  begin
    Next;
  end;
end;

procedure TSCSlideShow.Next;
begin
  GoToPage(FActiveIndex + 1);
end;

procedure TSCSlideShow.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  // 렌더타깃 재생성(디바이스 로스) 감지 → 캐시된 ID2D1Bitmap 무효화(재생성은 Ensure*Bitmap 지연 처리).
  if D2D.DeviceGeneration <> FDeviceGen then
  begin
    FCurrentBitmap := nil;
    FTransBitmap := nil;
    FDeviceGen := D2D.DeviceGeneration;
  end;

  { 시트가 값을 주면 그것을, 없으면 기존 테마 토큰 그대로(무회귀). }
  var LBg: TColor;
  SCResolveColor(ResolvedStyle(ssNormal).Bg, Theme('bg'), LBg);
  D2D.Clear(LBg);

  if IsTransitioning then
  begin
    EnsureTransBitmap;
    DrawFit(FTransBitmap, FTransNew.W, FTransNew.H);
  end
  else
  begin
    EnsureCurrentBitmap;
    DrawFit(FCurrentBitmap, FCurrentBgra.W, FCurrentBgra.H);
  end;

  { 주의: 포커스 링 — 배경을 지우고 비트맵만 그리면 포커스가 와도 화면이 그대로다.
    좌우 절반이 이전·다음 버튼 노릇을 하는 컨트롤이라(MouseDown) 더더욱 필요하다. }
  if Focused and Enabled then
  begin
    D2D.DrawRect(ClientRect, Theme('border.focus'), 1.0, Sc(2.0));
  end;
end;

procedure TSCSlideShow.Prev;
begin
  GoToPage(FActiveIndex - 1);
end;

procedure TSCSlideShow.RenderTransitionFrame(const AProgress: Single);
begin
  if Length(FTransBuf) = 0 then
  begin
    Exit;
  end;

  // old 원본을 매 프레임 복원한 뒤 효과를 적용 — sc_slidefx_apply 는 display 를 파괴적으로 갱신한다.
  Move(FTransOld.Data[0], FTransBuf[0], Length(FTransBuf));
  sc_slidefx_apply(FEffect, Round(AProgress * 100), @FTransBuf[0], @FTransNew.Data[0],
    FTransNew.W, FTransNew.H, FTransNew.Stride);
  FTransBitmap := nil;

  Invalidate;
end;

procedure TSCSlideShow.SetActiveIndex(const AValue: Integer);
begin
  { 주의: 폼을 읽는 동안에는 덱(Deck 블록)이 published 값보다 <b>뒤에</b> 읽힌다 — 지금 옮기면
    페이지가 0개라 무시된다. 값만 받아 두고 Loaded 에서 적용한다. }
  if csLoading in ComponentState then
  begin
    FPendingIndex := AValue;
    Exit;
  end;

  GoToPage(AValue);
end;

procedure TSCSlideShow.SetDurationMs(const AValue: Integer);
begin
  if FDurationMs <> AValue then
  begin
    FDurationMs := Max(1, AValue);
  end;
end;

procedure TSCSlideShow.SetEasing(const AValue: TSCSlideEasing);
begin
  if FEasing <> AValue then
  begin
    FEasing := AValue;
  end;
end;

procedure TSCSlideShow.SetEffect(const AValue: Integer);
begin
  if FEffect <> AValue then
  begin
    FEffect := AValue;
  end;
end;

procedure TSCSlideShow.StartTransition(const ATargetIndex: Integer);
begin
  TSCAnimate.Stop(Self);   // 재진입 방어: 진행 중이던 전환을 즉시 중단하고 새 전환으로 대체

  var LNew := DecodePage(ATargetIndex);

  FActiveIndex := ATargetIndex;

  if (LNew.W = 0) or (LNew.H = 0) or (FCurrentBgra.W = 0) or (FCurrentBgra.H = 0)
    or (LNew.W <> FCurrentBgra.W) or (LNew.H <> FCurrentBgra.H) then
  begin
    // 최초 표시 또는 페이지 간 해상도 불일치 — 전환 없이 컷
    FCurrentBgra := LNew;
    FCurrentBitmap := nil;
    Invalidate;

    if Assigned(FOnChange) then
    begin
      FOnChange(Self);
    end;

    Exit;
  end;

  FTransOld := FCurrentBgra;
  FTransNew := LNew;
  SetLength(FTransBuf, Length(FTransNew.Data));
  FTransBitmap := nil;

  RenderTransitionFrame(0);   // 첫 프레임 즉시 반영 — 엔진의 첫 틱을 기다리지 않는다

  TSCAnimate.Run(Self, FDurationMs, EaseKindOf(FEasing),
    procedure(AProgress: Single)
    begin
      RenderTransitionFrame(AProgress);
    end,
    procedure
    begin
      FinishTransition;
    end);
end;

function TSCSlideShow.WantKeyDlgCode: Word;
begin
  Result := DLGC_WANTARROWS;
end;

function TSCSlideShow.UIARole: TSCUIARole;
begin
  Result := urPane;
end;

function TSCSlideShow.UIAName: string;
begin
  Result := FTitle;
  if Result = '' then
  begin
    Result := Hint;
  end;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCSlideShow.UIAValue: string;
begin
  Result := '';
end;

function TSCSlideShow.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCSlideShow.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCSlideShow.UIAInvoke;
begin
  // Invoke 패턴 미지원(no-op).
end;

function TSCSlideShow.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCSlideShow.UIAToggle;
begin
  // Toggle 패턴 미지원(no-op).
end;

function TSCSlideShow.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCSlideShow.UIASetValue(const AValue: string);
begin
  // Value 패턴 미지원(no-op).
end;

function TSCSlideShow.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCSlideShow.UIAElementInvoke(const AId: Integer);
begin
  // 단일 요소 — 내부 요소 없음.
end;

procedure TSCSlideShow.UIAElementSelect(const AId: Integer);
begin
  // 단일 요소 — 내부 요소 없음.
end;

procedure TSCSlideShow.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 단일요소 — 확장/축소 개념 없음(no-op).
end;

function TSCSlideShow.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCSlideShow.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCSlideShow.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 내부 요소 없음(no-op).
end;

function TSCSlideShow.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCSlideShow.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSCSlideShow.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCSlideShow.UIAExpandSelf(const AExpand: Boolean);
begin
  // no-op.
end;

{$ENDREGION}

end.
