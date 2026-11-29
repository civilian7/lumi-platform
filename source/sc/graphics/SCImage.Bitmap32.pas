unit SCImage.Bitmap32;

(*
  TSCBitmap32 — BGRA8 전용 비트맵 클래스

  GR32 TBitmap32 동등 대안. 분기 없는 hot loop + AVX2 SIMD + OpenMP.

  특징:
   - BGRA8 32-bit 고정 (4채널, premultiplied 아님)
   - inline pixel 접근 (Pixel/SetPixel/PixelAddr)
   - VCL TBitmap 호환 (Assign/AssignTo)
   - ISCImage 호환 (FromImage/ToImage)
   - sc_image64.dll의 BGRA8 fast-path 함수 위임

  메모리 레이아웃: contiguous, stride = Width * 4
  Pixel index = (Y * Width + X) * 4
  Color32 layout: 0xAARRGGBB (TColor32 호환) — Pixels 직접 접근 시 BGRA byte order
*)

interface

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  System.Math,
  Winapi.Windows,
  Vcl.Graphics,
  SCImage,
  SCImage.Types,
  SCImage.Api;

resourcestring
  SBitmap32LoadFromFileFailed = 'LoadFromFile 실패: %s';
  SBitmap32SaveToFileFailed = 'SaveToFile 실패: %s';

type
  TSCColor32 = type Cardinal;  // 0xAARRGGBB

  /// 채널 단위 분해/합성/변환 헬퍼 — TSCColor32 ↔ TColor (VCL)
  TSCColor32Helper = record helper for TSCColor32
    /// <summary>빨강(R) 채널 값</summary>
    function  R: Byte; inline;
    /// <summary>초록(G) 채널 값</summary>
    function  G: Byte; inline;
    /// <summary>파랑(B) 채널 값</summary>
    function  B: Byte; inline;
    /// <summary>알파 채널 값 (255가 불투명)</summary>
    function  A: Byte; inline;
    /// <summary>VCL TColor(0x00BBGGRR)로 바꾼다. 알파는 버린다</summary>
    function  ToColor: TColor; inline;          // VCL TColor (0x00BBGGRR)
    /// <summary>0xAABBGGRR 순서로 바꾼다 (Win32 GDI+ 호환)</summary>
    function  ToColorWithAlpha: Cardinal; inline; // 0xAABBGGRR (Win32 GDI+ 호환)
    /// <summary>알파만 바꾼 색상을 돌려준다</summary>
    function  WithAlpha(AAlpha: Byte): TSCColor32; inline;
    /// <summary>RGB에 알파를 곱한 사전 곱셈 색상. 알파가 0 또는 255면 그대로 돌려준다</summary>
    function  Premultiplied: TSCColor32;        // RGB *= A/255
    /// <summary>사전 곱셈 색상을 원래 RGB로 되돌린다. 알파가 0 또는 255면 그대로 돌려준다</summary>
    /// <remarks>주의: 8비트 정수 나눗셈이라 Premultiplied 후 되돌리면 알파가 낮을 때 RGB가 원래 값과 다를 수 있다</remarks>
    function  Unpremultiplied: TSCColor32;      // RGB /= A/255
    /// <summary>채널을 R, G, B, A 순서로 꺼낸다</summary>
    procedure Decompose(out AR, AG, AB, AA: Byte); inline;
  end;

  /// <summary>BGRA8 고정 32비트 비트맵. 픽셀 버퍼는 네이티브 이미지 핸들이 관리한다</summary>
  TSCBitmap32 = class
  strict private
    FHandle: TSCImageHandle;  // sci_image_t* — BGRA8 고정
    FPixels: PByte;
    FWidth, FHeight: Integer;
    FStride: Integer;

    procedure RefreshLockInfo;
    procedure NeedHandle;
  public
    constructor Create; overload;
    constructor Create(AWidth, AHeight: Integer); overload;
    destructor Destroy; override;

    /// <summary>빈 이미지로 크기를 바꾼다. 0 이하 크기면 기존 내용을 그대로 둔다</summary>
    procedure SetSize(AWidth, AHeight: Integer);
    /// <summary>모든 픽셀을 AColor로 채운다 (기본 0 = 투명 검정)</summary>
    procedure Clear(AColor: TSCColor32 = 0);
    /// <summary>(X, Y) 픽셀의 메모리 주소</summary>
    /// <remarks>주의: 좌표 범위를 검사하지 않는다. 밖의 좌표는 버퍼 밖 메모리를 가리킨다</remarks>
    function  PixelAddr(X, Y: Integer): PCardinal; inline;
    /// <summary>(X, Y) 픽셀 색상을 읽는다</summary>
    /// <remarks>주의: 좌표 범위를 검사하지 않는다</remarks>
    function  Pixel(X, Y: Integer): TSCColor32; inline;
    /// <summary>(X, Y) 픽셀에 AColor를 그대로 쓴다</summary>
    /// <remarks>주의: 좌표 범위를 검사하지 않는다. 바깥 좌표일 수 있으면 SetPixelSafe를 쓴다</remarks>
    procedure SetPixel(X, Y: Integer; AColor: TSCColor32); inline;
    /// <summary>(X, Y)가 이미지 안일 때만 픽셀을 쓴다</summary>
    procedure SetPixelSafe(X, Y: Integer; AColor: TSCColor32); inline;
    /// <summary>(X, Y) 픽셀에 AColor를 src over 알파 합성한다. 범위 밖이거나 알파가 0이면 무시한다</summary>
    procedure BlendPixel(X, Y: Integer; AColor: TSCColor32);
    /// <summary>Y행의 시작 주소. 범위 검사를 하지 않는다</summary>
    function  Scanline(Y: Integer): PCardinal;

    { ── 직접 그리기 API (BGRA8 fast-path, 클립 자동 처리) ── }
    /// <summary>가로선을 AX1에서 AX2까지 양 끝 포함으로 긋는다. 이미지 밖은 잘라낸다</summary>
    procedure HLine(AX1, AY, AX2: Integer; AColor: TSCColor32);
    /// <summary>세로선을 AY1에서 AY2까지 양 끝 포함으로 긋는다. 이미지 밖은 잘라낸다</summary>
    procedure VLine(AX, AY1, AY2: Integer; AColor: TSCColor32);
    /// <summary>두 점을 잇는 직선을 긋는다. 이미지 밖은 잘라낸다</summary>
    procedure Line(AX1, AY1, AX2, AY2: Integer; AColor: TSCColor32);
    /// <summary>실수 좌표 직선을 안티앨리어싱으로 긋는다</summary>
    procedure LineAA(AX1, AY1, AX2, AY2: Single; AColor: TSCColor32);
    /// <summary>사각형을 채운다. 두 점의 순서는 상관없고 양 끝을 포함한다</summary>
    procedure FillRect(AX1, AY1, AX2, AY2: Integer; AColor: TSCColor32);
    /// <summary>사각형 테두리를 긋는다</summary>
    procedure FrameRect(AX1, AY1, AX2, AY2: Integer; AColor: TSCColor32);
    /// <summary>원 테두리를 그린다. 반지름이 0이면 중심 한 점을 찍는다</summary>
    procedure DrawCircle(ACX, ACY, ARadius: Integer; AColor: TSCColor32);
    /// <summary>원을 채운다. 반지름이 0이면 중심 한 점을 찍는다</summary>
    procedure FillCircle(ACX, ACY, ARadius: Integer; AColor: TSCColor32);
    /// <summary>점들을 순서대로 잇는 꺾은선을 긋는다. 점이 2개 미만이면 아무것도 하지 않는다</summary>
    procedure DrawPolyline(const APts: array of TPoint; AColor: TSCColor32);
    /// <summary>행 AY의 가로 구간들을 채운다</summary>
    /// <remarks>AStartEnd는 [x0, x1, x0, x1, ...] 쌍으로 준다. 주의: 짝이 안 맞는 마지막 값은 조용히 무시된다</remarks>
    procedure FillScanlines(AY: Integer; const AStartEnd: array of Integer; AColor: TSCColor32);

    /// VCL TBitmap → BGRA8 복사 (24bit는 0xFF 알파 채움)
    procedure Assign(ASource: TBitmap); overload;
    procedure Assign(ASource: TSCBitmap32); overload;
    /// <summary>ISCImage 내용을 BGRA8로 바꿔 복사하고 크기도 원본에 맞춘다</summary>
    procedure AssignFromImage(const ASource: ISCImage);
    procedure AssignTo(ADest: TBitmap);
    /// <summary>현재 픽셀을 복사한 새 ISCImage를 만든다 (BGRA8)</summary>
    function  ToImage: ISCImage;

    /// <summary>파일을 읽어 BGRA8로 바꾼다. 읽기에 실패하면 예외를 던진다</summary>
    procedure LoadFromFile(const AFileName: string);
    /// <summary>확장자(.png, .jpg, .bmp, .tga, .webp, .tif)로 형식을 정해 저장한다. 목록에 없으면 PNG로 저장한다</summary>
    procedure SaveToFile(const AFileName: string; AQuality: Integer = 90);

    // BGRA8 fast-path 연산 (sc_image64.dll의 _bgra8 함수 위임)
    /// <summary>그레이스케일로 바꾼다 (네이티브 BGRA8 함수 위임)</summary>
    procedure ToGrayscale;
    /// <summary>색을 반전한다 (네이티브 BGRA8 함수 위임)</summary>
    procedure Invert;
    /// <summary>가로와 세로를 각각 절반으로 줄인다</summary>
    procedure ResizeHalf;
    /// <summary>좌우로 뒤집는다</summary>
    procedure FlipHorizontal;

    /// <summary>네이티브 이미지 핸들 (sci_image_t*). 이 객체가 소유하며 Destroy에서 해제한다</summary>
    property Handle: TSCImageHandle read FHandle;
    /// <summary>픽셀 가로 크기</summary>
    property Width: Integer read FWidth;
    /// <summary>픽셀 세로 크기</summary>
    property Height: Integer read FHeight;
    /// <summary>한 행의 바이트 수 (패딩이 붙을 수 있다)</summary>
    property Stride: Integer read FStride;
    /// <summary>픽셀 버퍼 시작 주소</summary>
    /// <remarks>주의: SetSize, LoadFromFile, ResizeHalf 뒤에는 바뀔 수 있다. 이전 포인터를 보관하지 않는다</remarks>
    property Pixels: PByte read FPixels;
  end;

const
  // ── 기본 / 시스템 색상 ──
  scTransparent : TSCColor32 = $00000000;
  scNone        : TSCColor32 = $00000000;

  // ── 그레이스케일 ──
  scBlack       : TSCColor32 = $FF000000;
  scDimGray     : TSCColor32 = $FF696969;
  scGray        : TSCColor32 = $FF808080;
  scDarkGray    : TSCColor32 = $FFA9A9A9;
  scSilver      : TSCColor32 = $FFC0C0C0;
  scLightGray   : TSCColor32 = $FFD3D3D3;
  scGainsboro   : TSCColor32 = $FFDCDCDC;
  scWhiteSmoke  : TSCColor32 = $FFF5F5F5;
  scWhite       : TSCColor32 = $FFFFFFFF;

  // ── 빨강 계열 ──
  scMaroon      : TSCColor32 = $FF800000;
  scDarkRed     : TSCColor32 = $FF8B0000;
  scFirebrick   : TSCColor32 = $FFB22222;
  scCrimson     : TSCColor32 = $FFDC143C;
  scRed         : TSCColor32 = $FFFF0000;
  scTomato      : TSCColor32 = $FFFF6347;
  scSalmon      : TSCColor32 = $FFFA8072;
  scLightSalmon : TSCColor32 = $FFFFA07A;
  scIndianRed   : TSCColor32 = $FFCD5C5C;

  // ── 분홍 계열 ──
  scPink        : TSCColor32 = $FFFFC0CB;
  scLightPink   : TSCColor32 = $FFFFB6C1;
  scHotPink     : TSCColor32 = $FFFF69B4;
  scDeepPink    : TSCColor32 = $FFFF1493;
  scMediumVioletRed: TSCColor32 = $FFC71585;
  scPaleVioletRed: TSCColor32 = $FFDB7093;

  // ── 주황 계열 ──
  scOrangeRed   : TSCColor32 = $FFFF4500;
  scDarkOrange  : TSCColor32 = $FFFF8C00;
  scOrange      : TSCColor32 = $FFFFA500;
  scCoral       : TSCColor32 = $FFFF7F50;

  // ── 노랑 계열 ──
  scGold        : TSCColor32 = $FFFFD700;
  scYellow      : TSCColor32 = $FFFFFF00;
  scLightYellow : TSCColor32 = $FFFFFFE0;
  scLemonChiffon: TSCColor32 = $FFFFFACD;
  scKhaki       : TSCColor32 = $FFF0E68C;
  scDarkKhaki   : TSCColor32 = $FFBDB76B;
  scOlive       : TSCColor32 = $FF808000;

  // ── 초록 계열 ──
  scGreenYellow : TSCColor32 = $FFADFF2F;
  scChartreuse  : TSCColor32 = $FF7FFF00;
  scLawnGreen   : TSCColor32 = $FF7CFC00;
  scLime        : TSCColor32 = $FF00FF00;
  scGreen       : TSCColor32 = $FF008000;
  scLimeGreen   : TSCColor32 = $FF32CD32;
  scForestGreen : TSCColor32 = $FF228B22;
  scDarkGreen   : TSCColor32 = $FF006400;
  scSeaGreen    : TSCColor32 = $FF2E8B57;
  scMediumSeaGreen: TSCColor32 = $FF3CB371;
  scLightGreen  : TSCColor32 = $FF90EE90;
  scPaleGreen   : TSCColor32 = $FF98FB98;
  scOliveDrab   : TSCColor32 = $FF6B8E23;
  scYellowGreen : TSCColor32 = $FF9ACD32;

  // ── 청록 계열 ──
  scAqua        : TSCColor32 = $FF00FFFF;
  scCyan        : TSCColor32 = $FF00FFFF;
  scLightCyan   : TSCColor32 = $FFE0FFFF;
  scTurquoise   : TSCColor32 = $FF40E0D0;
  scMediumTurquoise: TSCColor32 = $FF48D1CC;
  scDarkTurquoise: TSCColor32 = $FF00CED1;
  scTeal        : TSCColor32 = $FF008080;
  scDarkCyan    : TSCColor32 = $FF008B8B;

  // ── 파랑 계열 ──
  scLightBlue   : TSCColor32 = $FFADD8E6;
  scSkyBlue     : TSCColor32 = $FF87CEEB;
  scLightSkyBlue: TSCColor32 = $FF87CEFA;
  scDeepSkyBlue : TSCColor32 = $FF00BFFF;
  scDodgerBlue  : TSCColor32 = $FF1E90FF;
  scCornflowerBlue: TSCColor32 = $FF6495ED;
  scSteelBlue   : TSCColor32 = $FF4682B4;
  scRoyalBlue   : TSCColor32 = $FF4169E1;
  scBlue        : TSCColor32 = $FF0000FF;
  scMediumBlue  : TSCColor32 = $FF0000CD;
  scDarkBlue    : TSCColor32 = $FF00008B;
  scNavy        : TSCColor32 = $FF000080;
  scMidnightBlue: TSCColor32 = $FF191970;

  // ── 보라 / 마젠타 계열 ──
  scLavender    : TSCColor32 = $FFE6E6FA;
  scThistle     : TSCColor32 = $FFD8BFD8;
  scPlum        : TSCColor32 = $FFDDA0DD;
  scViolet      : TSCColor32 = $FFEE82EE;
  scOrchid      : TSCColor32 = $FFDA70D6;
  scFuchsia     : TSCColor32 = $FFFF00FF;
  scMagenta     : TSCColor32 = $FFFF00FF;
  scMediumOrchid: TSCColor32 = $FFBA55D3;
  scMediumPurple: TSCColor32 = $FF9370DB;
  scBlueViolet  : TSCColor32 = $FF8A2BE2;
  scDarkViolet  : TSCColor32 = $FF9400D3;
  scDarkOrchid  : TSCColor32 = $FF9932CC;
  scDarkMagenta : TSCColor32 = $FF8B008B;
  scPurple      : TSCColor32 = $FF800080;
  scIndigo      : TSCColor32 = $FF4B0082;
  scSlateBlue   : TSCColor32 = $FF6A5ACD;
  scDarkSlateBlue: TSCColor32 = $FF483D8B;

  // ── 갈색 계열 ──
  scCornsilk    : TSCColor32 = $FFFFF8DC;
  scBlanchedAlmond: TSCColor32 = $FFFFEBCD;
  scBisque      : TSCColor32 = $FFFFE4C4;
  scWheat       : TSCColor32 = $FFF5DEB3;
  scBurlyWood   : TSCColor32 = $FFDEB887;
  scTan         : TSCColor32 = $FFD2B48C;
  scRosyBrown   : TSCColor32 = $FFBC8F8F;
  scSandyBrown  : TSCColor32 = $FFF4A460;
  scGoldenrod   : TSCColor32 = $FFDAA520;
  scPeru        : TSCColor32 = $FFCD853F;
  scChocolate   : TSCColor32 = $FFD2691E;
  scSaddleBrown : TSCColor32 = $FF8B4513;
  scSienna      : TSCColor32 = $FFA0522D;
  scBrown       : TSCColor32 = $FFA52A2A;

/// (R, G, B, A) → TSCColor32 (0xAARRGGBB)
function Color32(AR, AG, AB: Byte; AA: Byte = 255): TSCColor32; inline;

/// VCL TColor → TSCColor32 (시스템 컬러는 ColorToRGB로 해석)
function Color32FromColor(AColor: TColor; AAlpha: Byte = 255): TSCColor32; inline;

/// TSCColor32 → VCL TColor (alpha 무시)
function Color32ToColor(AColor: TSCColor32): TColor; inline;

/// src over dst 알파 블렌드
function Color32Blend(ASrc, ADst: TSCColor32): TSCColor32;

/// 두 색상을 t (0..1) 만큼 선형 보간
function Color32Lerp(AC1, AC2: TSCColor32; T: Single): TSCColor32;

/// HSV → TSCColor32 (Hue: 0..360, Sat/Val: 0..1)
function Color32FromHSV(AHueDeg, ASat, AVal: Single; AAlpha: Byte = 255): TSCColor32;

implementation

{$REGION 'uses'}
uses
  SCLang,
  SCDllLoader;
{$ENDREGION}

{ 추가 export 함수.
  주의: DLL 이름은 반드시 SCImageLib 상수를 쓴다 — 'sc_image64.dll' 처럼 <b>하드코딩</b>하면
  32비트에는 없는 이름이라 FBGraphics.bpl 로드가 막힌다. }
function sci_image_to_grayscale_bgra8(h: TSCImageHandle): Integer; cdecl;
{ 주의: delayed 는 플랫폼 전용 지시어라 컴파일러가 W1002 를 낸다 — 이 유닛은 Windows
  DLL 래퍼이므로 <b>의도한 것</b>이고 고칠 것이 없다. DLL 이 없어도 앱이 뜨게 하려고
  일부러 지연 로드를 쓴다.
  주의: 유닛 전체가 아니라 <b>이 선언 구간만</b> 끈다 — 여기서 나는 다른 플랫폼 경고까지
  덮으면 그것을 놓친다. 이 경고는 저장소 전체 경고의 95%를 차지해 나머지를 가린다. }
{$WARN SYMBOL_PLATFORM OFF}
  external SCImageLib name 'sci_image_to_grayscale_bgra8' delayed;
function sci_image_resize_half_bgra8(h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_resize_half_bgra8' delayed;
function sci_image_flip_h_bgra8(h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_flip_h_bgra8' delayed;
function sci_image_invert_bgra8(h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_invert_bgra8' delayed;
{$WARN SYMBOL_PLATFORM ON}

constructor TSCBitmap32.Create;
begin
  inherited Create;
  sci_image_create(FHandle);
end;

constructor TSCBitmap32.Create(AWidth, AHeight: Integer);
begin
  Create;
  SetSize(AWidth, AHeight);
end;

destructor TSCBitmap32.Destroy;
begin
  if FHandle <> nil then
  begin
    sci_image_destroy(FHandle);
  end;

  inherited;
end;

procedure TSCBitmap32.NeedHandle;
begin
  if FHandle = nil then
  begin
    sci_image_create(FHandle);
  end;

end;

procedure TSCBitmap32.RefreshLockInfo;
var LInfo: TSCNativeImageInfo;
    LLock: TSCNativeLockInfo;
begin
  if (FHandle = nil) or (sci_image_get_info(FHandle, LInfo) <> 0) then
  begin
    FPixels := nil; FWidth := 0; FHeight := 0; FStride := 0; Exit;
  end;
  FWidth := Integer(LInfo.Width);
  FHeight := Integer(LInfo.Height);
  FStride := Integer(LInfo.Stride);
  if sci_image_lock(FHandle, LLock) = 0 then
  begin
    FPixels := LLock.Pixels;
    sci_image_unlock(FHandle);
  end;
end;

procedure TSCBitmap32.SetSize(AWidth, AHeight: Integer);
begin
  NeedHandle;
  if (AWidth <= 0) or (AHeight <= 0) then
  begin
    Exit;
  end;

  sci_image_create_blank(FHandle, AWidth, AHeight, Ord(pfBGRA8));
  RefreshLockInfo;
end;

procedure TSCBitmap32.Clear(AColor: TSCColor32);
type TArr = array[0..$3FFFFFF] of Cardinal;
var P: ^TArr; I, N: Integer;
begin
  if FPixels = nil then
  begin
    Exit;
  end;

  P := Pointer(FPixels);
  N := FWidth * FHeight;
  for I := 0 to N - 1 do
  begin
    P^[I] := AColor;
  end;

end;

function TSCBitmap32.PixelAddr(X, Y: Integer): PCardinal;
begin
  Result := PCardinal(NativeUInt(FPixels) + NativeUInt(Y) * NativeUInt(FStride) +
    NativeUInt(X) * 4);
end;

function TSCBitmap32.Pixel(X, Y: Integer): TSCColor32;
begin
  Result := PixelAddr(X, Y)^;
end;

procedure TSCBitmap32.SetPixel(X, Y: Integer; AColor: TSCColor32);
begin
  PixelAddr(X, Y)^ := AColor;
end;

function TSCBitmap32.Scanline(Y: Integer): PCardinal;
begin
  Result := PCardinal(NativeUInt(FPixels) + NativeUInt(Y) * NativeUInt(FStride));
end;

procedure TSCBitmap32.Assign(ASource: TBitmap);
type TPixArr = array[0..$3FFFFFF] of Cardinal;
var Y, X: Integer; SrcRow, DstRow: PByte; P: ^TPixArr;
begin
  if ASource = nil then
  begin
    Exit;
  end;

  SetSize(ASource.Width, ASource.Height);
  ASource.PixelFormat := pf32bit;
  for Y := 0 to ASource.Height - 1 do
  begin
    SrcRow := ASource.ScanLine[Y];
    DstRow := PByte(NativeUInt(FPixels) + NativeUInt(Y) * NativeUInt(FStride));
    Move(SrcRow^, DstRow^, ASource.Width * 4);
  end;
  // pf32bit는 보통 alpha=0 — 채움
  for Y := 0 to FHeight - 1 do
  begin
    P := Pointer(NativeUInt(FPixels) + NativeUInt(Y) * NativeUInt(FStride));
    for X := 0 to FWidth - 1 do
      P^[X] := P^[X] or $FF000000;
  end;
end;

procedure TSCBitmap32.Assign(ASource: TSCBitmap32);
begin
  if ASource = nil then
  begin
    Exit;
  end;

  SetSize(ASource.Width, ASource.Height);
  if (FPixels <> nil) and (ASource.Pixels <> nil) then
    Move(ASource.Pixels^, FPixels^, FStride * FHeight);
end;

procedure TSCBitmap32.AssignFromImage(const ASource: ISCImage);
var LSrc: ISCImage; LSI: TSCLockInfo;
begin
  if ASource = nil then
  begin
    Exit;
  end;

  LSrc := ASource.Clone;
  LSrc.ConvertTo(pfBGRA8);
  SetSize(Integer(LSrc.Width), Integer(LSrc.Height));
  LSI := LSrc.&Lock;
  try
    Move(LSI.Pixels^, FPixels^, FStride * FHeight);
  finally LSrc.Unlock; end;
end;

procedure TSCBitmap32.AssignTo(ADest: TBitmap);
var Y: Integer;
begin
  if ADest = nil then
  begin
    Exit;
  end;

  ADest.PixelFormat := pf32bit;
  ADest.SetSize(FWidth, FHeight);
  for Y := 0 to FHeight - 1 do
    Move(Scanline(Y)^, ADest.ScanLine[Y]^, FWidth * 4);
end;

function TSCBitmap32.ToImage: ISCImage;
var LRI: TSCLockInfo;
begin
  Result := TSCImage.CreateBlank(FWidth, FHeight, pfBGRA8);
  LRI := Result.&Lock;
  try
    Move(FPixels^, LRI.Pixels^, FStride * FHeight);
  finally Result.Unlock; end;
end;

procedure TSCBitmap32.LoadFromFile(const AFileName: string);
var LUtf8: AnsiString;
begin
  NeedHandle;
  LUtf8 := AnsiString(UTF8Encode(AFileName));
  if sci_image_load_from_file(FHandle, PAnsiChar(LUtf8)) <> 0 then
    raise Exception.Create(SRes(@SBitmap32LoadFromFileFailed, [AFileName]));
  // BGRA8로 강제 변환
  sci_image_convert_format(FHandle, Ord(pfBGRA8));
  RefreshLockInfo;
end;

procedure TSCBitmap32.SaveToFile(const AFileName: string; AQuality: Integer);
var LUtf8: AnsiString; LFmt: TSCImageFormat;
begin
  if FHandle = nil then
  begin
    Exit;
  end;

  LUtf8 := AnsiString(UTF8Encode(AFileName));
  // 확장자 자동 감지 SaveToFile 사용. format=AUTO 의도.
  // sci_image_save_to_file(handle, path, format, quality)
  LFmt := ifPNG;
  var LExt := LowerCase(ExtractFileExt(AFileName));
  if (LExt = '.jpg') or (LExt = '.jpeg') then LFmt := ifJPEG
  else if LExt = '.bmp' then LFmt := ifBMP
  else if LExt = '.tga' then LFmt := ifTGA
  else if LExt = '.webp' then LFmt := ifWebP
  else if LExt = '.tif' then LFmt := ifTIFF;
  if sci_image_save_to_file(FHandle, PAnsiChar(LUtf8), Ord(LFmt), AQuality) <> 0 then
    raise Exception.Create(SRes(@SBitmap32SaveToFileFailed, [AFileName]));
end;

procedure TSCBitmap32.ToGrayscale;
begin
  if FHandle <> nil then
  begin
    sci_image_to_grayscale_bgra8(FHandle);
  end;

end;

procedure TSCBitmap32.Invert;
begin
  if FHandle <> nil then
  begin
    sci_image_invert_bgra8(FHandle);
  end;

end;

procedure TSCBitmap32.ResizeHalf;
begin
  if FHandle <> nil then
  begin
    sci_image_resize_half_bgra8(FHandle);
    RefreshLockInfo;
  end;
end;

{ ── TSCColor32 헬퍼 ── }

function TSCColor32Helper.R: Byte; begin Result := (Self shr 16) and $FF; end;
function TSCColor32Helper.G: Byte; begin Result := (Self shr  8) and $FF; end;
function TSCColor32Helper.B: Byte; begin Result :=  Self         and $FF; end;
function TSCColor32Helper.A: Byte; begin Result := (Self shr 24) and $FF; end;

function TSCColor32Helper.ToColor: TColor;
begin
  Result := TColor((Self and $FF) shl 16) or
            TColor(Self and $FF00) or
            TColor((Self shr 16) and $FF);
end;

function TSCColor32Helper.ToColorWithAlpha: Cardinal;
begin
  // 0xAARRGGBB → 0xAABBGGRR (GDI+/Win32 일부 API 형식)
  Result := (Self and $FF000000) or
            ((Self and $FF) shl 16) or
            (Self and $00FF00) or
            ((Self shr 16) and $FF);
end;

function TSCColor32Helper.WithAlpha(AAlpha: Byte): TSCColor32;
begin
  Result := (Self and $00FFFFFF) or (Cardinal(AAlpha) shl 24);
end;

function TSCColor32Helper.Premultiplied: TSCColor32;
var LA, LR, LG, LB: Cardinal;
begin
  LA := (Self shr 24) and $FF;
  if (LA = 0) or (LA = 255) then
  begin
    Exit(Self);
  end;

  LR := ((Self shr 16) and $FF) * LA div 255;
  LG := ((Self shr 8)  and $FF) * LA div 255;
  LB := ( Self         and $FF) * LA div 255;
  Result := (LA shl 24) or (LR shl 16) or (LG shl 8) or LB;
end;

function TSCColor32Helper.Unpremultiplied: TSCColor32;
var LA, LR, LG, LB: Cardinal;
begin
  LA := (Self shr 24) and $FF;
  if (LA = 0) or (LA = 255) then
  begin
    Exit(Self);
  end;

  LR := ((Self shr 16) and $FF) * 255 div LA; if LR > 255 then
  begin
    LR := 255;
  end;

  LG := ((Self shr 8)  and $FF) * 255 div LA; if LG > 255 then
  begin
    LG := 255;
  end;

  LB := ( Self         and $FF) * 255 div LA; if LB > 255 then
  begin
    LB := 255;
  end;

  Result := (LA shl 24) or (LR shl 16) or (LG shl 8) or LB;
end;

procedure TSCColor32Helper.Decompose(out AR, AG, AB, AA: Byte);
begin
  AB :=  Self         and $FF;
  AG := (Self shr 8)  and $FF;
  AR := (Self shr 16) and $FF;
  AA := (Self shr 24) and $FF;
end;

function Color32(AR, AG, AB: Byte; AA: Byte): TSCColor32;
begin
  Result := (Cardinal(AA) shl 24) or
            (Cardinal(AR) shl 16) or
            (Cardinal(AG) shl 8)  or
             Cardinal(AB);
end;

function Color32FromColor(AColor: TColor; AAlpha: Byte): TSCColor32;
var LRgb: Cardinal;
begin
  LRgb := Cardinal(ColorToRGB(AColor));  // 0x00BBGGRR
  Result := (Cardinal(AAlpha) shl 24) or
            ((LRgb and $FF) shl 16) or       // R
            (LRgb and $FF00) or              // G
            ((LRgb shr 16) and $FF);         // B
end;

function Color32ToColor(AColor: TSCColor32): TColor;
begin
  Result := TColor(((AColor and $FF) shl 16) or
                   (AColor and $FF00) or
                   ((AColor shr 16) and $FF));
end;

function Color32Blend(ASrc, ADst: TSCColor32): TSCColor32;
var
  Sa, Inv: Cardinal;
  Sr, Sg, Sb, Dr, Dg, Db, Da, Or_, Og, Ob, Oa: Cardinal;
begin
  Sa := (ASrc shr 24) and $FF;
  if Sa = 0   then
  begin
    Exit(ADst);
  end;

  if Sa = 255 then
  begin
    Exit(ASrc);
  end;

  Sr := (ASrc shr 16) and $FF;
  Sg := (ASrc shr  8) and $FF;
  Sb :=  ASrc         and $FF;
  Da := (ADst shr 24) and $FF;
  Dr := (ADst shr 16) and $FF;
  Dg := (ADst shr  8) and $FF;
  Db :=  ADst         and $FF;
  Inv := 255 - Sa;
  Or_ := (Sr * Sa + Dr * Inv) div 255;
  Og  := (Sg * Sa + Dg * Inv) div 255;
  Ob  := (Sb * Sa + Db * Inv) div 255;
  Oa  := Sa + (Da * Inv) div 255; if Oa > 255 then
  begin
    Oa := 255;
  end;

  Result := (Oa shl 24) or (Or_ shl 16) or (Og shl 8) or Ob;
end;

function Color32Lerp(AC1, AC2: TSCColor32; T: Single): TSCColor32;
var
  R1, G1, B1, A1, R2, G2, B2, A2: Single;
begin
  if T < 0 then T := 0 else if T > 1 then T := 1;
  R1 := (AC1 shr 16) and $FF; G1 := (AC1 shr 8) and $FF;
  B1 :=  AC1 and $FF;          A1 := (AC1 shr 24) and $FF;
  R2 := (AC2 shr 16) and $FF; G2 := (AC2 shr 8) and $FF;
  B2 :=  AC2 and $FF;          A2 := (AC2 shr 24) and $FF;
  Result := Color32(
    Round(R1 + (R2 - R1) * T),
    Round(G1 + (G2 - G1) * T),
    Round(B1 + (B2 - B1) * T),
    Round(A1 + (A2 - A1) * T));
end;

function Color32FromHSV(AHueDeg, ASat, AVal: Single; AAlpha: Byte): TSCColor32;
var
  C, X, M, Rf, Gf, Bf: Single;
  Hp: Integer;
begin
  while AHueDeg >= 360 do
  begin
    AHueDeg := AHueDeg - 360;
  end;

  if AHueDeg < 0 then
  begin
    AHueDeg := 0;
  end;

  C := AVal * ASat;
  Hp := Trunc(AHueDeg / 60);
  X := C * (1 - Abs((Hp and 1) +
            (AHueDeg / 60 - Trunc(AHueDeg / 60)) - 1));
  case Hp of
    0: begin Rf := C; Gf := X; Bf := 0; end;
    1: begin Rf := X; Gf := C; Bf := 0; end;
    2: begin Rf := 0; Gf := C; Bf := X; end;
    3: begin Rf := 0; Gf := X; Bf := C; end;
    4: begin Rf := X; Gf := 0; Bf := C; end;
  else  begin Rf := C; Gf := 0; Bf := X; end;
  end;
  M := AVal - C;
  Result := Color32(Round((Rf + M) * 255), Round((Gf + M) * 255),
                    Round((Bf + M) * 255), AAlpha);
end;

procedure TSCBitmap32.SetPixelSafe(X, Y: Integer; AColor: TSCColor32);
begin
  if (X >= 0) and (Y >= 0) and (X < FWidth) and (Y < FHeight) then
    PixelAddr(X, Y)^ := AColor;
end;

procedure TSCBitmap32.BlendPixel(X, Y: Integer; AColor: TSCColor32);
var
  P: PCardinal;
  LSrc, LDst: TSCColor32;
  Sa, Da, Inv, Sr, Sg, Sb, Dr, Dg, Db, Or_, Og, Ob, Oa: Cardinal;
begin
  if (X < 0) or (Y < 0) or (X >= FWidth) or (Y >= FHeight) then
  begin
    Exit;
  end;

  Sa := (AColor shr 24) and $FF;
  if Sa = 0 then
  begin
    Exit;
  end;

  P := PixelAddr(X, Y);
  if Sa = 255 then begin P^ := AColor; Exit; end;
  LDst := P^;
  Da := (LDst shr 24) and $FF;
  Sr := (AColor shr 16) and $FF;
  Sg := (AColor shr 8)  and $FF;
  Sb :=  AColor         and $FF;
  Dr := (LDst shr 16) and $FF;
  Dg := (LDst shr 8)  and $FF;
  Db :=  LDst         and $FF;
  Inv := 255 - Sa;
  Or_ := (Sr * Sa + Dr * Inv) div 255;
  Og  := (Sg * Sa + Dg * Inv) div 255;
  Ob  := (Sb * Sa + Db * Inv) div 255;
  Oa  := Sa + (Da * Inv) div 255; if Oa > 255 then
  begin
    Oa := 255;
  end;

  P^ := (Oa shl 24) or (Or_ shl 16) or (Og shl 8) or Ob;
  LSrc := AColor; if LSrc = 0 then
  begin
    ;  // unused-warning suppression
  end;

end;

procedure TSCBitmap32.HLine(AX1, AY, AX2: Integer; AColor: TSCColor32);
var
  LP: PCardinal;
  I: Integer;
begin
  if (AY < 0) or (AY >= FHeight) then
  begin
    Exit;
  end;

  if AX1 > AX2 then begin I := AX1; AX1 := AX2; AX2 := I; end;
  if AX1 < 0 then
  begin
    AX1 := 0;
  end;

  if AX2 >= FWidth then
  begin
    AX2 := FWidth - 1;
  end;

  if AX1 > AX2 then
  begin
    Exit;
  end;

  LP := PixelAddr(AX1, AY);
  for I := AX1 to AX2 do
  begin
    LP^ := AColor;
    Inc(LP);
  end;
end;

procedure TSCBitmap32.VLine(AX, AY1, AY2: Integer; AColor: TSCColor32);
var
  I: Integer;
begin
  if (AX < 0) or (AX >= FWidth) then
  begin
    Exit;
  end;

  if AY1 > AY2 then begin I := AY1; AY1 := AY2; AY2 := I; end;
  if AY1 < 0 then
  begin
    AY1 := 0;
  end;

  if AY2 >= FHeight then
  begin
    AY2 := FHeight - 1;
  end;

  for I := AY1 to AY2 do
    PixelAddr(AX, I)^ := AColor;
end;

procedure TSCBitmap32.Line(AX1, AY1, AX2, AY2: Integer; AColor: TSCColor32);
var
  Dx, Dy, Sx, Sy, Err, E2: Integer;
begin
  if AY1 = AY2 then begin HLine(AX1, AY1, AX2, AColor); Exit; end;
  if AX1 = AX2 then begin VLine(AX1, AY1, AY2, AColor); Exit; end;
  Dx := Abs(AX2 - AX1);
  Dy := -Abs(AY2 - AY1);
  if AX1 < AX2 then
  begin
    Sx := 1;
  end
  else
  begin
    Sx := -1;
  end;

  if AY1 < AY2 then
  begin
    Sy := 1;
  end
  else
  begin
    Sy := -1;
  end;

  Err := Dx + Dy;
  while True do
  begin
    SetPixelSafe(AX1, AY1, AColor);
    if (AX1 = AX2) and (AY1 = AY2) then
    begin
      Break;
    end;

    E2 := 2 * Err;
    if E2 >= Dy then begin Inc(Err, Dy); Inc(AX1, Sx); end;
    if E2 <= Dx then begin Inc(Err, Dx); Inc(AY1, Sy); end;
  end;
end;

procedure TSCBitmap32.LineAA(AX1, AY1, AX2, AY2: Single; AColor: TSCColor32);
{ Wu's antialiased line — alpha만 변조해서 BlendPixel 호출 }
  function Frac01(V: Single): Single; inline;
  begin Result := V - Floor(V); end;
  function Rfrac01(V: Single): Single; inline;
  begin Result := 1 - (V - Floor(V)); end;
  procedure Plot(X, Y: Integer; A: Single);
  var LA: Cardinal; LCol: TSCColor32;
  begin
    LA := Round(((AColor shr 24) and $FF) * A);
    if LA = 0 then
    begin
      Exit;
    end;

    LCol := (LA shl 24) or (AColor and $00FFFFFF);
    BlendPixel(X, Y, LCol);
  end;
var
  Steep: Boolean;
  Dx, Dy, Grad, Xend, Yend, XGap, IntersectY, T: Single;
  X, Xpx1, Xpx2, Ypx1, Xt: Integer;
begin
  Steep := Abs(AY2 - AY1) > Abs(AX2 - AX1);
  if Steep then
  begin
    T := AX1; AX1 := AY1; AY1 := T;
    T := AX2; AX2 := AY2; AY2 := T;
  end;
  if AX1 > AX2 then
  begin
    T := AX1; AX1 := AX2; AX2 := T;
    T := AY1; AY1 := AY2; AY2 := T;
  end;
  Dx := AX2 - AX1;
  Dy := AY2 - AY1;
  if Dx = 0 then
  begin
    Grad := 1.0;
  end
  else
  begin
    Grad := Dy / Dx;
  end;

  Xend := Round(AX1);
  Yend := AY1 + Grad * (Xend - AX1);
  XGap := Rfrac01(AX1 + 0.5);
  Xpx1 := Trunc(Xend);
  Ypx1 := Trunc(Yend);
  if Steep then
  begin
    Plot(Trunc(Yend),     Xpx1, Rfrac01(Yend) * XGap);
    Plot(Trunc(Yend) + 1, Xpx1, Frac01(Yend)  * XGap);
  end else
  begin
    Plot(Xpx1, Trunc(Yend),     Rfrac01(Yend) * XGap);
    Plot(Xpx1, Trunc(Yend) + 1, Frac01(Yend)  * XGap);
  end;
  IntersectY := Yend + Grad;

  Xend := Round(AX2);
  Yend := AY2 + Grad * (Xend - AX2);
  XGap := Frac01(AX2 + 0.5);
  Xpx2 := Trunc(Xend);
  if Steep then
  begin
    Plot(Trunc(Yend),     Xpx2, Rfrac01(Yend) * XGap);
    Plot(Trunc(Yend) + 1, Xpx2, Frac01(Yend)  * XGap);
  end else
  begin
    Plot(Xpx2, Trunc(Yend),     Rfrac01(Yend) * XGap);
    Plot(Xpx2, Trunc(Yend) + 1, Frac01(Yend)  * XGap);
  end;

  for X := Xpx1 + 1 to Xpx2 - 1 do
  begin
    Xt := Trunc(IntersectY);
    if Steep then
    begin
      Plot(Xt,     X, Rfrac01(IntersectY));
      Plot(Xt + 1, X, Frac01(IntersectY));
    end else
    begin
      Plot(X, Xt,     Rfrac01(IntersectY));
      Plot(X, Xt + 1, Frac01(IntersectY));
    end;
    IntersectY := IntersectY + Grad;
  end;
  T := Single(Ypx1); if T = 0 then
  begin
    ;  // suppress unused
  end;

end;

procedure TSCBitmap32.FillRect(AX1, AY1, AX2, AY2: Integer; AColor: TSCColor32);
var Y, T: Integer;
begin
  if AX1 > AX2 then begin T := AX1; AX1 := AX2; AX2 := T; end;
  if AY1 > AY2 then begin T := AY1; AY1 := AY2; AY2 := T; end;
  for Y := AY1 to AY2 do
  begin
    HLine(AX1, Y, AX2, AColor);
  end;

end;

procedure TSCBitmap32.FrameRect(AX1, AY1, AX2, AY2: Integer; AColor: TSCColor32);
begin
  HLine(AX1, AY1, AX2, AColor);
  HLine(AX1, AY2, AX2, AColor);
  VLine(AX1, AY1, AY2, AColor);
  VLine(AX2, AY1, AY2, AColor);
end;

procedure TSCBitmap32.DrawCircle(ACX, ACY, ARadius: Integer; AColor: TSCColor32);
var
  X, Y, D: Integer;
begin
  if ARadius < 1 then begin SetPixelSafe(ACX, ACY, AColor); Exit; end;
  X := 0; Y := ARadius; D := 3 - 2 * ARadius;
  while X <= Y do
  begin
    SetPixelSafe(ACX + X, ACY + Y, AColor);
    SetPixelSafe(ACX - X, ACY + Y, AColor);
    SetPixelSafe(ACX + X, ACY - Y, AColor);
    SetPixelSafe(ACX - X, ACY - Y, AColor);
    SetPixelSafe(ACX + Y, ACY + X, AColor);
    SetPixelSafe(ACX - Y, ACY + X, AColor);
    SetPixelSafe(ACX + Y, ACY - X, AColor);
    SetPixelSafe(ACX - Y, ACY - X, AColor);
    Inc(X);
    if D > 0 then begin Dec(Y); D := D + 4 * (X - Y) + 10; end
    else
    begin
      D := D + 4 * X + 6;
    end;

  end;
end;

procedure TSCBitmap32.FillCircle(ACX, ACY, ARadius: Integer; AColor: TSCColor32);
var X, Y, D: Integer;
begin
  if ARadius < 1 then begin SetPixelSafe(ACX, ACY, AColor); Exit; end;
  X := 0; Y := ARadius; D := 3 - 2 * ARadius;
  while X <= Y do
  begin
    HLine(ACX - X, ACY + Y, ACX + X, AColor);
    HLine(ACX - X, ACY - Y, ACX + X, AColor);
    HLine(ACX - Y, ACY + X, ACX + Y, AColor);
    HLine(ACX - Y, ACY - X, ACX + Y, AColor);
    Inc(X);
    if D > 0 then begin Dec(Y); D := D + 4 * (X - Y) + 10; end
    else
    begin
      D := D + 4 * X + 6;
    end;

  end;
end;

procedure TSCBitmap32.DrawPolyline(const APts: array of TPoint; AColor: TSCColor32);
var I: Integer;
begin
  if Length(APts) < 2 then
  begin
    Exit;
  end;

  for I := 0 to High(APts) - 1 do
    Line(APts[I].X, APts[I].Y, APts[I+1].X, APts[I+1].Y, AColor);
end;

procedure TSCBitmap32.FillScanlines(AY: Integer;
  const AStartEnd: array of Integer; AColor: TSCColor32);
var I: Integer;
begin
  // [x0, x1, x0, x1, ...] 형식
  I := 0;
  while I + 1 <= High(AStartEnd) do
  begin
    HLine(AStartEnd[I], AY, AStartEnd[I + 1], AColor);
    Inc(I, 2);
  end;
end;

procedure TSCBitmap32.FlipHorizontal;
begin
  if FHandle <> nil then
  begin
    sci_image_flip_h_bgra8(FHandle);
  end;

end;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(SCDllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
