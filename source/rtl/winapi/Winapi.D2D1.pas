unit Winapi.D2D1;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.D2D1 for MoonCompiler (FPC): the platform's Direct2D and
  DirectWrite bindings (generated from the Windows metadata, so the interface
  and enumeration names are the SDK's, as in Delphi's), plus Delphi's own
  names: T-prefixed record aliases, the D2D1_ spellings of the D2D_ records,
  the *_FORCE_DWORD enumeration ends and the record constructor functions. }

interface

uses
  Winapi.Windows,
  export Win32.Graphics.Direct2D.Common,
  export Win32.Graphics.Direct2D,
  export Win32.Graphics.DirectWrite,
  export Win32.Graphics.Dxgi.Common,
  export Win32.Graphics.Imaging,
  Win32.Storage.Xps.Printing;

type
  { Delphi's D2D1 declares the print target ID2D1Device.CreatePrintControl takes }
  IPrintDocumentPackageTarget = Win32.Storage.Xps.Printing.IPrintDocumentPackageTarget;
  D2D1_POINT_2F = D2D_POINT_2F;
  D2D1_POINT_2U = D2D_POINT_2U;
  D2D1_RECT_F = D2D_RECT_F;
  D2D1_RECT_U = D2D_RECT_U;
  D2D1_SIZE_F = D2D_SIZE_F;
  D2D1_SIZE_U = D2D_SIZE_U;
  D2D1_MATRIX_3X2_F = D2D_MATRIX_3X2_F;
  D2D1_MATRIX_4X4_F = D2D_MATRIX_4X4_F;
  D2D1_TAG = UInt64;

  TD2D1Point2F = D2D_POINT_2F;
  PD2D1Point2F = ^TD2D1Point2F;
  TD2D1Point2U = D2D_POINT_2U;
  TD2D1RectF = D2D_RECT_F;
  PD2D1RectF = ^TD2D1RectF;
  TD2D1RectU = D2D_RECT_U;
  TD2D1SizeF = D2D_SIZE_F;
  TD2D1SizeU = D2D_SIZE_U;
  TD2D1ColorF = D2D1_COLOR_F;
  PD2D1ColorF = ^TD2D1ColorF;
  TD2D1Matrix3x2F = D2D_MATRIX_3X2_F;
  { Delphi spells it both ways }
  TD2DMatrix3x2F = D2D_MATRIX_3X2_F;
  PD2D1Matrix3x2F = ^TD2D1Matrix3x2F;
  TD2D1PixelFormat = D2D1_PIXEL_FORMAT;
  TD2D1ArcSegment = D2D1_ARC_SEGMENT;
  TD2D1BezierSegment = D2D1_BEZIER_SEGMENT;
  TD2D1QuadraticBezierSegment = D2D1_QUADRATIC_BEZIER_SEGMENT;
  TD2D1Ellipse = D2D1_ELLIPSE;
  TD2D1RoundedRect = D2D1_ROUNDED_RECT;
  TD2D1GradientStop = D2D1_GRADIENT_STOP;
  PD2D1GradientStop = ^TD2D1GradientStop;
  TD2D1BrushProperties = D2D1_BRUSH_PROPERTIES;
  PD2D1BrushProperties = ^TD2D1BrushProperties;
  TD2D1BitmapProperties = D2D1_BITMAP_PROPERTIES;
  TD2D1BitmapBrushProperties = D2D1_BITMAP_BRUSH_PROPERTIES;
  TD2D1LinearGradientBrushProperties = D2D1_LINEAR_GRADIENT_BRUSH_PROPERTIES;
  TD2D1RadialGradientBrushProperties = D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES;
  TD2D1StrokeStyleProperties = D2D1_STROKE_STYLE_PROPERTIES;
  TD2D1RenderTargetProperties = D2D1_RENDER_TARGET_PROPERTIES;
  TD2D1HwndRenderTargetProperties = D2D1_HWND_RENDER_TARGET_PROPERTIES;
  TD2D1RenderTargetType = D2D1_RENDER_TARGET_TYPE;
  TD2D1RenderTargetUsage = D2D1_RENDER_TARGET_USAGE;
  TD2D1FeatureLevel = D2D1_FEATURE_LEVEL;
  TD2D1AlphaMode = D2D1_ALPHA_MODE;

  { pointers the Delphi side declares (SCD2DMissing) }
  PD2D1_BITMAP_OPTIONS = ^D2D1_BITMAP_OPTIONS;
  PD2D1_BUFFER_PRECISION = ^D2D1_BUFFER_PRECISION;
  PD2D1_COLOR_BITMAP_GLYPH_SNAP_OPTION = ^D2D1_COLOR_BITMAP_GLYPH_SNAP_OPTION;
  PD2D1_COLOR_CONTEXT_TYPE = ^D2D1_COLOR_CONTEXT_TYPE;
  PD2D1_COLOR_INTERPOLATION_MODE = ^D2D1_COLOR_INTERPOLATION_MODE;
  PD2D1_COLOR_SPACE = ^D2D1_COLOR_SPACE;
  PD2D1_COMPOSITE_MODE = ^D2D1_COMPOSITE_MODE;
  PD2D1_DEVICE_CONTEXT_OPTIONS = ^D2D1_DEVICE_CONTEXT_OPTIONS;
  PD2D1_GAMMA1 = ^D2D1_GAMMA1;
  PD2D1_IMAGE_BRUSH_PROPERTIES = ^D2D1_IMAGE_BRUSH_PROPERTIES;
  PD2D1_IMAGE_SOURCE_FROM_DXGI_OPTIONS = ^D2D1_IMAGE_SOURCE_FROM_DXGI_OPTIONS;
  PD2D1_IMAGE_SOURCE_LOADING_OPTIONS = ^D2D1_IMAGE_SOURCE_LOADING_OPTIONS;
  PD2D1_INK_NIB_SHAPE = ^D2D1_INK_NIB_SHAPE;
  PD2D1_INK_POINT = ^D2D1_INK_POINT;
  PD2D1_INTERPOLATION_MODE = ^D2D1_INTERPOLATION_MODE;
  PD2D1_LAYER_OPTIONS1 = ^D2D1_LAYER_OPTIONS1;
  PD2D1_LAYER_PARAMETERS1 = ^D2D1_LAYER_PARAMETERS1;
  PD2D1_MAP_OPTIONS = ^D2D1_MAP_OPTIONS;
  PD2D1_MAPPED_RECT = ^D2D1_MAPPED_RECT;
  PD2D1_ORIENTATION = ^D2D1_ORIENTATION;
  PD2D1_PATCH_EDGE_MODE = ^D2D1_PATCH_EDGE_MODE;
  PD2D1_POINT_DESCRIPTION = ^D2D1_POINT_DESCRIPTION;
  PD2D1_PRIMITIVE_BLEND = ^D2D1_PRIMITIVE_BLEND;
  PD2D1_PRINT_FONT_SUBSET_MODE = ^D2D1_PRINT_FONT_SUBSET_MODE;
  PD2D1_PROPERTY = ^D2D1_PROPERTY;
  PD2D1_PROPERTY_TYPE = ^D2D1_PROPERTY_TYPE;
  PD2D1_RENDERING_CONTROLS = ^D2D1_RENDERING_CONTROLS;
  PD2D1_SIMPLE_COLOR_PROFILE = ^D2D1_SIMPLE_COLOR_PROFILE;
  PD2D1_SPRITE_OPTIONS = ^D2D1_SPRITE_OPTIONS;
  PD2D1_SUBPROPERTY = ^D2D1_SUBPROPERTY;
  PD2D1_SVG_ASPECT_ALIGN = ^D2D1_SVG_ASPECT_ALIGN;
  PD2D1_SVG_ASPECT_SCALING = ^D2D1_SVG_ASPECT_SCALING;
  PD2D1_SVG_ATTRIBUTE_POD_TYPE = ^D2D1_SVG_ATTRIBUTE_POD_TYPE;
  PD2D1_SVG_ATTRIBUTE_STRING_TYPE = ^D2D1_SVG_ATTRIBUTE_STRING_TYPE;
  PD2D1_SVG_DISPLAY = ^D2D1_SVG_DISPLAY;
  PD2D1_SVG_LENGTH_UNITS = ^D2D1_SVG_LENGTH_UNITS;
  PD2D1_SVG_LINE_CAP = ^D2D1_SVG_LINE_CAP;
  PD2D1_SVG_LINE_JOIN = ^D2D1_SVG_LINE_JOIN;
  PD2D1_SVG_OVERFLOW = ^D2D1_SVG_OVERFLOW;
  PD2D1_SVG_PAINT_TYPE = ^D2D1_SVG_PAINT_TYPE;
  PD2D1_SVG_PRESERVE_ASPECT_RATIO = ^D2D1_SVG_PRESERVE_ASPECT_RATIO;
  PD2D1_SVG_UNIT_TYPE = ^D2D1_SVG_UNIT_TYPE;
  PD2D1_SVG_VIEWBOX = ^D2D1_SVG_VIEWBOX;
  PD2D1_SVG_VISIBILITY = ^D2D1_SVG_VISIBILITY;
  PD2D1_TRANSFORMED_IMAGE_SOURCE_OPTIONS = ^D2D1_TRANSFORMED_IMAGE_SOURCE_OPTIONS;
  PD2D1_TRANSFORMED_IMAGE_SOURCE_PROPERTIES = ^D2D1_TRANSFORMED_IMAGE_SOURCE_PROPERTIES;
  PD2D1_UNIT_MODE = ^D2D1_UNIT_MODE;
  PD2D1_MATRIX_4X4_F = ^D2D_MATRIX_4X4_F;
  PD2D1RectU = ^D2D_RECT_U;
  PD2D1Tag = ^D2D1_TAG;
  TDwriteTextRange = DWRITE_TEXT_RANGE;
  PDwriteTextRange = ^TDwriteTextRange;
  TDwriteHitTestMetrics = DWRITE_HIT_TEST_METRICS;
  TDwriteLineMetrics = DWRITE_LINE_METRICS;
  TDwriteTextMetrics = DWRITE_TEXT_METRICS;
  TDwriteTrimming = DWRITE_TRIMMING;

const
  { the C headers' 0xffffffff enumeration ends (sizing the enum to 32 bits) }
  D2D1_BITMAP_OPTIONS_FORCE_DWORD = D2D1_BITMAP_OPTIONS($FFFFFFFF);
  D2D1_BUFFER_PRECISION_FORCE_DWORD = D2D1_BUFFER_PRECISION($FFFFFFFF);
  D2D1_COLOR_BITMAP_GLYPH_SNAP_OPTION_FORCE_DWORD = D2D1_COLOR_BITMAP_GLYPH_SNAP_OPTION($FFFFFFFF);
  D2D1_COLOR_CONTEXT_TYPE_FORCE_DWORD = D2D1_COLOR_CONTEXT_TYPE($FFFFFFFF);
  D2D1_COLOR_INTERPOLATION_MODE_FORCE_DWORD = D2D1_COLOR_INTERPOLATION_MODE($FFFFFFFF);
  D2D1_COMPOSITE_MODE_FORCE_DWORD = D2D1_COMPOSITE_MODE($FFFFFFFF);
  D2D1_DEVICE_CONTEXT_OPTIONS_FORCE_DWORD = D2D1_DEVICE_CONTEXT_OPTIONS($FFFFFFFF);
  D2D1_GAMMA1_FORCE_DWORD = D2D1_GAMMA1($FFFFFFFF);
  D2D1_IMAGE_SOURCE_FROM_DXGI_OPTIONS_FORCE_DWORD = D2D1_IMAGE_SOURCE_FROM_DXGI_OPTIONS($FFFFFFFF);
  D2D1_IMAGE_SOURCE_LOADING_OPTIONS_FORCE_DWORD = D2D1_IMAGE_SOURCE_LOADING_OPTIONS($FFFFFFFF);
  D2D1_INK_NIB_SHAPE_FORCE_DWORD = D2D1_INK_NIB_SHAPE($FFFFFFFF);
  D2D1_INTERPOLATION_MODE_FORCE_DWORD = D2D1_INTERPOLATION_MODE($FFFFFFFF);
  D2D1_LAYER_OPTIONS1_FORCE_DWORD = D2D1_LAYER_OPTIONS1($FFFFFFFF);
  D2D1_MAP_OPTIONS_FORCE_DWORD = D2D1_MAP_OPTIONS($FFFFFFFF);
  D2D1_ORIENTATION_FORCE_DWORD = D2D1_ORIENTATION($FFFFFFFF);
  D2D1_PATCH_EDGE_MODE_FORCE_DWORD = D2D1_PATCH_EDGE_MODE($FFFFFFFF);
  D2D1_PRIMITIVE_BLEND_FORCE_DWORD = D2D1_PRIMITIVE_BLEND($FFFFFFFF);
  D2D1_PRINT_FONT_SUBSET_MODE_FORCE_DWORD = D2D1_PRINT_FONT_SUBSET_MODE($FFFFFFFF);
  D2D1_PROPERTY_FORCE_DWORD = D2D1_PROPERTY($FFFFFFFF);
  D2D1_PROPERTY_TYPE_FORCE_DWORD = D2D1_PROPERTY_TYPE($FFFFFFFF);
  D2D1_SPRITE_OPTIONS_FORCE_DWORD = D2D1_SPRITE_OPTIONS($FFFFFFFF);
  D2D1_SUBPROPERTY_FORCE_DWORD = D2D1_SUBPROPERTY($FFFFFFFF);
  D2D1_SVG_ASPECT_ALIGN_FORCE_DWORD = D2D1_SVG_ASPECT_ALIGN($FFFFFFFF);
  D2D1_SVG_ASPECT_SCALING_FORCE_DWORD = D2D1_SVG_ASPECT_SCALING($FFFFFFFF);
  D2D1_SVG_ATTRIBUTE_POD_TYPE_FORCE_DWORD = D2D1_SVG_ATTRIBUTE_POD_TYPE($FFFFFFFF);
  D2D1_SVG_ATTRIBUTE_STRING_TYPE_FORCE_DWORD = D2D1_SVG_ATTRIBUTE_STRING_TYPE($FFFFFFFF);
  D2D1_SVG_DISPLAY_FORCE_DWORD = D2D1_SVG_DISPLAY($FFFFFFFF);
  D2D1_SVG_LENGTH_UNITS_FORCE_DWORD = D2D1_SVG_LENGTH_UNITS($FFFFFFFF);
  D2D1_SVG_LINE_CAP_FORCE_DWORD = D2D1_SVG_LINE_CAP($FFFFFFFF);
  D2D1_SVG_LINE_JOIN_FORCE_DWORD = D2D1_SVG_LINE_JOIN($FFFFFFFF);
  D2D1_SVG_OVERFLOW_FORCE_DWORD = D2D1_SVG_OVERFLOW($FFFFFFFF);
  D2D1_SVG_PAINT_TYPE_FORCE_DWORD = D2D1_SVG_PAINT_TYPE($FFFFFFFF);
  D2D1_SVG_PATH_COMMAND_FORCE_DWORD = D2D1_SVG_PATH_COMMAND($FFFFFFFF);
  D2D1_SVG_UNIT_TYPE_FORCE_DWORD = D2D1_SVG_UNIT_TYPE($FFFFFFFF);
  D2D1_SVG_VISIBILITY_FORCE_DWORD = D2D1_SVG_VISIBILITY($FFFFFFFF);
  D2D1_TRANSFORMED_IMAGE_SOURCE_OPTIONS_FORCE_DWORD = D2D1_TRANSFORMED_IMAGE_SOURCE_OPTIONS($FFFFFFFF);
  D2D1_UNIT_MODE_FORCE_DWORD = D2D1_UNIT_MODE($FFFFFFFF);
  { color fonts (Windows 8.1+): the bitmap glyph flag of D2D1_DRAW_TEXT_OPTIONS }
  D2D1_DRAW_TEXT_OPTIONS_ENABLE_COLOR_FONT_BITMAP = D2D1_DRAW_TEXT_OPTIONS($00000004);

{ Delphi's record constructors }
function D2D1PointF(const X, Y: Single): TD2D1Point2F; inline;
function D2D1SizeF(const Width, Height: Single): TD2D1SizeF; inline;
function D2D1SizeU(const Width, Height: UInt32): TD2D1SizeU; inline;
function D2D1RectF(const Left, Top, Right, Bottom: Single): TD2D1RectF; inline;
function D2D1ColorF(const R, G, B, A: Single): TD2D1ColorF; inline;
function D2D1PixelFormat(const DxgiFormat: DXGI_FORMAT = DXGI_FORMAT_UNKNOWN;
  AlphaMode: TD2D1AlphaMode = D2D1_ALPHA_MODE_UNKNOWN): TD2D1PixelFormat;
function D2D1RenderTargetProperties(AType: TD2D1RenderTargetType = D2D1_RENDER_TARGET_TYPE_DEFAULT): TD2D1RenderTargetProperties; overload;
function D2D1RenderTargetProperties(AType: TD2D1RenderTargetType; const PixelFormat: TD2D1PixelFormat;
  DpiX: Single = 0; DpiY: Single = 0; Usage: TD2D1RenderTargetUsage = D2D1_RENDER_TARGET_USAGE_NONE;
  MinLevel: TD2D1FeatureLevel = D2D1_FEATURE_LEVEL_DEFAULT): TD2D1RenderTargetProperties; overload;
function D2D1Matrix3x2F(const M11, M12, M21, M22, DX, DY: Single): TD2D1Matrix3x2F; inline;

type
  { Delphi's TD2D1Matrix3x2F record functions }
  TD2D1Matrix3x2FHelper = record helper for D2D_MATRIX_3X2_F
    class function Identity: D2D_MATRIX_3X2_F; static;
    class function Translation(X, Y: Single): D2D_MATRIX_3X2_F; overload; static;
    class function Translation(const Size: D2D_SIZE_F): D2D_MATRIX_3X2_F; overload; static;
    class function Scale(X, Y: Single): D2D_MATRIX_3X2_F; overload; static;
    class function Scale(X, Y: Single; const Center: D2D_POINT_2F): D2D_MATRIX_3X2_F; overload; static;
    class function Rotation(AngleDegrees: Single; const Center: D2D_POINT_2F): D2D_MATRIX_3X2_F; static;
  end;

  { Delphi's parameter forms of these methods: a record where the SDK has a
    pointer (an optional one in C), and the other way round }
  TD2D1RenderTargetHelper = type helper for ID2D1RenderTarget
    procedure Clear(const ClearColor: D2D1_COLOR_F); overload;
    procedure DrawBitmap(ABitmap: ID2D1Bitmap; const DestinationRectangle: D2D_RECT_F; Opacity: Single = 1.0;
      AInterpolationMode: D2D1_BITMAP_INTERPOLATION_MODE = D2D1_BITMAP_INTERPOLATION_MODE_LINEAR;
      SourceRectangle: PD2D_RECT_F = nil); overload;
  end;

  TD2D1GeometryHelper = type helper for ID2D1Geometry
    function GetBounds(const WorldTransform: D2D_MATRIX_3X2_F; out Bounds: D2D_RECT_F): HRESULT; overload;
  end;

  TDWriteTextLayoutHelper = type helper for IDWriteTextLayout
    function HitTestTextRange(TextPosition, TextLength: Cardinal; OriginX, OriginY: Single;
      var HitTestMetrics: DWRITE_HIT_TEST_METRICS; MaxHitTestMetricsCount: Cardinal;
      out ActualHitTestMetricsCount: Cardinal): HRESULT; overload;
  end;

  TD2D1BitmapHelper = type helper for ID2D1Bitmap
    function CopyFromMemory(const DstRect: D2D_RECT_U; SrcData: Pointer; Pitch: Cardinal): HRESULT; overload;
    function CopyFromBitmap(const DestPoint: D2D_POINT_2U; ABitmap: ID2D1Bitmap; const SrcRect: D2D_RECT_U): HRESULT; overload;
  end;

  TD2D1DeviceContextHelper = type helper for ID2D1DeviceContext
    function CreateBitmap(ASize: D2D_SIZE_U; SourceData: Pointer; Pitch: Cardinal;
      BitmapProperties: PD2D1_BITMAP_PROPERTIES1; out ABitmap: ID2D1Bitmap1): HRESULT; overload;
    procedure DrawBitmap(ABitmap: ID2D1Bitmap; const DestinationRectangle: D2D_RECT_F; Opacity: Single;
      AInterpolationMode: D2D1_INTERPOLATION_MODE; SourceRectangle: PD2D_RECT_F = nil;
      PerspectiveTransform: PD2D_MATRIX_4X4_F = nil); overload;
  end;

{ matrix product: first A, then B (Direct2D's row-vector convention) }
operator * (const A, B: D2D_MATRIX_3X2_F): D2D_MATRIX_3X2_F;

implementation

function D2D1PointF(const X, Y: Single): TD2D1Point2F;
begin
  Result.x := X;
  Result.y := Y;
end;

function D2D1SizeF(const Width, Height: Single): TD2D1SizeF;
begin
  Result.width := Width;
  Result.height := Height;
end;

function D2D1SizeU(const Width, Height: UInt32): TD2D1SizeU;
begin
  Result.width := Width;
  Result.height := Height;
end;

function D2D1RectF(const Left, Top, Right, Bottom: Single): TD2D1RectF;
begin
  Result.left := Left;
  Result.top := Top;
  Result.right := Right;
  Result.bottom := Bottom;
end;

function D2D1ColorF(const R, G, B, A: Single): TD2D1ColorF;
begin
  Result.r := R;
  Result.g := G;
  Result.b := B;
  Result.a := A;
end;

function D2D1PixelFormat(const DxgiFormat: DXGI_FORMAT; AlphaMode: TD2D1AlphaMode): TD2D1PixelFormat;
begin
  Result.format := DxgiFormat;
  Result.alphaMode := AlphaMode;
end;

function D2D1RenderTargetProperties(AType: TD2D1RenderTargetType): TD2D1RenderTargetProperties;
begin
  Result := D2D1RenderTargetProperties(AType, D2D1PixelFormat);
end;

function D2D1RenderTargetProperties(AType: TD2D1RenderTargetType; const PixelFormat: TD2D1PixelFormat;
  DpiX: Single; DpiY: Single; Usage: TD2D1RenderTargetUsage; MinLevel: TD2D1FeatureLevel): TD2D1RenderTargetProperties;
begin
  Result.&type := AType;
  Result.pixelFormat := PixelFormat;
  Result.dpiX := DpiX;
  Result.dpiY := DpiY;
  Result.usage := Usage;
  Result.minLevel := MinLevel;
end;

function D2D1Matrix3x2F(const M11, M12, M21, M22, DX, DY: Single): TD2D1Matrix3x2F;
begin
  Result.m11 := M11;
  Result.m12 := M12;
  Result.m21 := M21;
  Result.m22 := M22;
  Result.dx := DX;
  Result.dy := DY;
end;

class function TD2D1Matrix3x2FHelper.Identity: D2D_MATRIX_3X2_F;
begin
  Result := D2D1Matrix3x2F(1, 0, 0, 1, 0, 0);
end;

class function TD2D1Matrix3x2FHelper.Translation(X, Y: Single): D2D_MATRIX_3X2_F;
begin
  Result := D2D1Matrix3x2F(1, 0, 0, 1, X, Y);
end;

class function TD2D1Matrix3x2FHelper.Translation(const Size: D2D_SIZE_F): D2D_MATRIX_3X2_F;
begin
  Result := D2D1Matrix3x2F(1, 0, 0, 1, Size.width, Size.height);
end;

class function TD2D1Matrix3x2FHelper.Scale(X, Y: Single): D2D_MATRIX_3X2_F;
begin
  Result := D2D1Matrix3x2F(X, 0, 0, Y, 0, 0);
end;

class function TD2D1Matrix3x2FHelper.Scale(X, Y: Single; const Center: D2D_POINT_2F): D2D_MATRIX_3X2_F;
begin
  Result := D2D1Matrix3x2F(X, 0, 0, Y, Center.x - X * Center.x, Center.y - Y * Center.y);
end;

class function TD2D1Matrix3x2FHelper.Rotation(AngleDegrees: Single; const Center: D2D_POINT_2F): D2D_MATRIX_3X2_F;
begin
  var Radians := AngleDegrees * Pi / 180;
  var C := Cos(Radians);
  var S := Sin(Radians);
  Result := D2D1Matrix3x2F(C, S, -S, C, Center.x - C * Center.x + S * Center.y, Center.y - S * Center.x - C * Center.y);
end;

procedure TD2D1RenderTargetHelper.Clear(const ClearColor: D2D1_COLOR_F);
begin
  Self.Clear(@ClearColor);
end;

function TD2D1BitmapHelper.CopyFromMemory(const DstRect: D2D_RECT_U; SrcData: Pointer; Pitch: Cardinal): HRESULT;
begin
  Result := Self.CopyFromMemory(@DstRect, SrcData, Pitch);
end;

function TD2D1BitmapHelper.CopyFromBitmap(const DestPoint: D2D_POINT_2U; ABitmap: ID2D1Bitmap; const SrcRect: D2D_RECT_U): HRESULT;
begin
  Result := Self.CopyFromBitmap(@DestPoint, ABitmap, @SrcRect);
end;

function TD2D1DeviceContextHelper.CreateBitmap(ASize: D2D_SIZE_U; SourceData: Pointer; Pitch: Cardinal;
  BitmapProperties: PD2D1_BITMAP_PROPERTIES1; out ABitmap: ID2D1Bitmap1): HRESULT;
begin
  Result := Self.CreateBitmap(ASize, SourceData, Pitch, BitmapProperties^, ABitmap);
end;

procedure TD2D1RenderTargetHelper.DrawBitmap(ABitmap: ID2D1Bitmap; const DestinationRectangle: D2D_RECT_F;
  Opacity: Single; AInterpolationMode: D2D1_BITMAP_INTERPOLATION_MODE; SourceRectangle: PD2D_RECT_F);
begin
  Self.DrawBitmap(ABitmap, @DestinationRectangle, Opacity, AInterpolationMode, SourceRectangle);
end;

procedure TD2D1DeviceContextHelper.DrawBitmap(ABitmap: ID2D1Bitmap; const DestinationRectangle: D2D_RECT_F;
  Opacity: Single; AInterpolationMode: D2D1_INTERPOLATION_MODE; SourceRectangle: PD2D_RECT_F;
  PerspectiveTransform: PD2D_MATRIX_4X4_F);
begin
  Self.DrawBitmap(ABitmap, @DestinationRectangle, Opacity, AInterpolationMode, SourceRectangle, PerspectiveTransform);
end;

function TD2D1GeometryHelper.GetBounds(const WorldTransform: D2D_MATRIX_3X2_F; out Bounds: D2D_RECT_F): HRESULT;
begin
  Result := Self.GetBounds(@WorldTransform, Bounds);
end;

function TDWriteTextLayoutHelper.HitTestTextRange(TextPosition, TextLength: Cardinal; OriginX, OriginY: Single;
  var HitTestMetrics: DWRITE_HIT_TEST_METRICS; MaxHitTestMetricsCount: Cardinal;
  out ActualHitTestMetricsCount: Cardinal): HRESULT;
begin
  Result := Self.HitTestTextRange(TextPosition, TextLength, OriginX, OriginY, @HitTestMetrics,
    MaxHitTestMetricsCount, ActualHitTestMetricsCount);
end;
operator * (const A, B: D2D_MATRIX_3X2_F): D2D_MATRIX_3X2_F;
begin
  Result.m11 := A.m11 * B.m11 + A.m12 * B.m21;
  Result.m12 := A.m11 * B.m12 + A.m12 * B.m22;
  Result.m21 := A.m21 * B.m11 + A.m22 * B.m21;
  Result.m22 := A.m21 * B.m12 + A.m22 * B.m22;
  Result.dx := A.dx * B.m11 + A.dy * B.m21 + B.dx;
  Result.dy := A.dx * B.m12 + A.dy * B.m22 + B.dy;
end;
end.
