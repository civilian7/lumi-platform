unit SCImage.Api;

interface

uses
  SCImage.Types;

const
  { 주의: 32/64 <b>동일명</b>이고 배포 <b>폴더</b>로 구분한다(전역 규약) —
    64비트 lib\dll\sc_image.dll, 32비트 lib\dll\win32\sc_image.dll.
    비트별로 다른 이름(sc_image32.dll 등)을 쓰면 그런 파일은 배포되지 않으므로
    <b>32비트 IDE 가 FBGraphics.bpl 을 로드하지 못한다</b>(로드타임 import 실패). }
  SCImageLib = 'sc_image.dll';

type
  /// <summary>네이티브 픽셀 포맷 코드. 주의: 값은 sc_image DLL 과 맞아야 하며 Ord 값이 그대로 전달된다.</summary>
  TSCNativePixelFormat = (
    SCI_FMT_UNKNOWN = 0,
    SCI_FMT_GRAY8   = 1,
    SCI_FMT_GRAYA8  = 2,
    SCI_FMT_RGB8    = 3,
    SCI_FMT_RGBA8   = 4,
    SCI_FMT_BGR8    = 5,
    SCI_FMT_BGRA8   = 6);

  /// <summary>파일 포맷 코드. SCI_FORMAT_AUTO 는 포맷을 자동 판별한다.</summary>
  TSCNativeImageFormat = (
    SCI_FORMAT_AUTO = 0,
    SCI_FORMAT_JPEG = 1,
    SCI_FORMAT_PNG  = 2,
    SCI_FORMAT_BMP  = 3,
    SCI_FORMAT_TGA  = 4);

  /// <summary>sci_image_get_info 가 채우는 이미지 정보. Reserved 는 DLL 전용 예약 영역이다.</summary>
  TSCNativeImageInfo = packed record
    Width: Cardinal;
    Height: Cardinal;
    Stride: Cardinal;
    Format: Integer;
    Premultiplied: Integer;
    Reserved: array[0..3] of Integer;
  end;

  /// <summary>sci_image_lock 이 채우는 픽셀 정보. Pixels 는 sci_image_unlock 전까지만 유효하다.</summary>
  TSCNativeLockInfo = packed record
    Pixels: PByte;
    Stride: Cardinal;
    Width: Cardinal;
    Height: Cardinal;
    Format: Integer;
  end;

{ ── 버전 / 진단 ── }

/// <summary>DLL 버전 문자열을 반환한다.</summary>
function sci_version_string: PAnsiChar; cdecl;
{ 주의: delayed 는 플랫폼 전용 지시어라 컴파일러가 W1002 를 낸다 — 이 유닛은 Windows
  DLL 래퍼이므로 <b>의도한 것</b>이고 고칠 것이 없다. DLL 이 없어도 앱이 뜨게 하려고
  일부러 지연 로드를 쓴다.
  주의: 유닛 전체가 아니라 <b>이 선언 구간만</b> 끈다 — 여기서 나는 다른 플랫폼 경고까지
  덮으면 그것을 놓친다. 이 경고는 저장소 전체 경고의 95%를 차지해 나머지를 가린다. }
{$WARN SYMBOL_PLATFORM OFF}
  external SCImageLib name 'sci_version_string' delayed;
/// <summary>DLL 버전 번호를 반환한다.</summary>
function sci_version_number: Cardinal; cdecl;
  external SCImageLib name 'sci_version_number' delayed;
/// <summary>마지막 오류 메시지를 반환한다.</summary>
function sci_get_last_error_message: PAnsiChar; cdecl;
  external SCImageLib name 'sci_get_last_error_message' delayed;
/// <summary>마지막 오류 메시지를 지운다.</summary>
procedure sci_clear_last_error; cdecl;
  external SCImageLib name 'sci_clear_last_error' delayed;

{ ── 라이프사이클 ── }

/// <summary>새 이미지 핸들을 h 에 만든다. 반환값 0 은 성공.</summary>
function sci_image_create(out h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_create' delayed;
/// <summary>이미지 핸들을 해제한다.</summary>
function sci_image_destroy(h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_destroy' delayed;
/// <summary>src 를 복제해 새 핸들을 dst 에 담는다.</summary>
function sci_image_clone(src: TSCImageHandle; out dst: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_clone' delayed;
/// <summary>h 에 지정한 크기와 포맷의 빈 이미지를 만든다.</summary>
function sci_image_create_blank(h: TSCImageHandle; width, height: Cardinal;
  format: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_create_blank' delayed;
/// <summary>외부 픽셀 버퍼를 h 의 이미지로 지정한다.</summary>
function sci_image_assign_pixels(h: TSCImageHandle; pixels: PByte;
  width, height, stride: Cardinal; format: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_assign_pixels' delayed;

{ ── 디코딩 / 인코딩 ── }

/// <summary>UTF-8 경로의 파일을 디코딩해 h 에 담는다.</summary>
function sci_image_load_from_file(h: TSCImageHandle;
  utf8_path: PAnsiChar): Integer; cdecl;
  external SCImageLib name 'sci_image_load_from_file' delayed;

/// <summary>메모리의 인코딩된 데이터 size 바이트를 디코딩해 h 에 담는다.</summary>
function sci_image_load_from_memory(h: TSCImageHandle;
  data: PByte; size: NativeUInt): Integer; cdecl;
  external SCImageLib name 'sci_image_load_from_memory' delayed;

/// <summary>h 를 UTF-8 경로에 format 으로 저장한다. quality 는 압축 품질.</summary>
function sci_image_save_to_file(h: TSCImageHandle;
  utf8_path: PAnsiChar; format: Integer; quality: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_save_to_file' delayed;

{ ── 정보 ── }

/// <summary>h 의 크기·stride·포맷 정보를 info 에 채운다.</summary>
function sci_image_get_info(h: TSCImageHandle;
  out info: TSCNativeImageInfo): Integer; cdecl;
  external SCImageLib name 'sci_image_get_info' delayed;

/// <summary>UTF-8 경로 파일의 포맷 코드를 fmt 에 받는다.</summary>
function sci_image_get_format_of_file(utf8_path: PAnsiChar;
  out fmt: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_get_format_of_file' delayed;

{ ── 픽셀 접근 ── }

/// <summary>픽셀 직접 접근을 시작하고 info 에 픽셀 정보를 채운다. 끝나면 sci_image_unlock 을 호출한다.</summary>
function sci_image_lock(h: TSCImageHandle;
  out info: TSCNativeLockInfo): Integer; cdecl;
  external SCImageLib name 'sci_image_lock' delayed;
/// <summary>sci_image_lock 으로 잡은 픽셀 접근을 끝낸다.</summary>
function sci_image_unlock(h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_unlock' delayed;

{ ── 변환 ── }

/// <summary>픽셀 포맷을 target(TSCNativePixelFormat 값)으로 바꾼다.</summary>
function sci_image_convert_format(h: TSCImageHandle; target: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_convert_format' delayed;

/// <summary>new_width × new_height 로 리사이즈한다. filter 는 보간 방식 코드.</summary>
function sci_image_resize(h: TSCImageHandle;
  new_width, new_height: Cardinal; filter: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_resize' delayed;

/// <summary>90도 단위로 quarter_turns 번 회전한다.</summary>
function sci_image_rotate90(h: TSCImageHandle; quarter_turns: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_rotate90' delayed;

/// <summary>horizontal·vertical 이 0 이 아니면 해당 방향으로 뒤집는다.</summary>
function sci_image_flip(h: TSCImageHandle; horizontal, vertical: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_flip' delayed;

/// <summary>(x, y) 위치부터 width × height 영역만 남긴다.</summary>
function sci_image_crop(h: TSCImageHandle;
  x, y: Integer; width, height: Cardinal): Integer; cdecl;
  external SCImageLib name 'sci_image_crop' delayed;

{ ── 기본 필터 ── }

/// <summary>그레이스케일로 바꾼다.</summary>
function sci_image_to_grayscale(h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_to_grayscale' delayed;
/// <summary>색상을 반전한다.</summary>
function sci_image_invert(h: TSCImageHandle): Integer; cdecl;
  external SCImageLib name 'sci_image_invert' delayed;
/// <summary>밝기를 delta 만큼 조정한다.</summary>
function sci_image_adjust_brightness(h: TSCImageHandle; delta: Double): Integer; cdecl;
  external SCImageLib name 'sci_image_adjust_brightness' delayed;

/// <summary>Adam7 인터레이스 PNG 로 UTF-8 경로에 저장한다. compression_level 은 압축 수준.</summary>
function sci_image_save_png_adam7(h: TSCImageHandle; utf8_path: PAnsiChar;
  compression_level: Integer): Integer; cdecl;
  external SCImageLib name 'sci_image_save_png_adam7' delayed;
{$WARN SYMBOL_PLATFORM ON}

implementation

uses
  SCDllLoader;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(SCDllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
