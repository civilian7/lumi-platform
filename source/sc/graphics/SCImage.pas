unit SCImage;

interface

uses
  System.Classes, System.SysUtils,
  Winapi.Windows,
  SCImage.Types, SCImage.Api;

type
  /// <summary>
  ///   비트맵 한 장을 읽고·바꾸고·저장하는 인터페이스. 구현은 <see cref="TSCImage"/> 이며
  ///   실제 픽셀 작업은 네이티브 <c>sc_image.dll</c> 이 수행합니다.
  /// </summary>
  /// <remarks>
  ///   인터페이스이므로 수명은 참조 카운트가 관리합니다 — 직접 <c>Free</c> 하지 마십시오.
  ///   모든 메서드는 실패 시 <see cref="ESCImageError"/> 를 던집니다(오류 코드를 조용히
  ///   돌려주지 않습니다).
  /// </remarks>
  /// <example>
  ///   <code>
  ///   var LImg := TSCImage.FromFile('photo.jpg');
  ///   LImg.Resize(800, 600);
  ///   LImg.ToGrayscale;
  ///   LImg.SaveToFile('out.png');
  ///   </code>
  /// </example>
  ISCImage = interface
    ['{B7E3D6F2-5E91-4F3A-9F31-9D2EAEC2D9A1}']
    /// <summary><see cref="Width"/> 의 게터.</summary>
    function  GetWidth: Integer;
    /// <summary><see cref="Height"/> 의 게터.</summary>
    function  GetHeight: Integer;
    /// <summary><see cref="PixelFormat"/> 의 게터.</summary>
    function  GetPixelFormat: TSCPixelFormat;
    /// <summary><see cref="IsEmpty"/> 의 게터.</summary>
    function  GetIsEmpty: Boolean;
    /// <summary><see cref="Info"/> 의 게터.</summary>
    function  GetInfo: TSCImageInfo;
    /// <summary><see cref="Handle"/> 의 게터.</summary>
    function  GetHandle: TSCImageHandle;

    /// <summary>파일에서 이미지를 읽어 현재 내용을 대체합니다.</summary>
    /// <param name="AFileName">읽을 파일 경로. 형식은 확장자가 아니라 <b>내용</b>으로 판별합니다.</param>
    /// <exception cref="ESCImageError">파일이 없거나 지원하지 않는 형식인 경우.</exception>
    procedure LoadFromFile(const AFileName: string);
    /// <summary>스트림에서 이미지를 읽어 현재 내용을 대체합니다.</summary>
    /// <param name="AStream">읽을 스트림. <b>현재 위치부터 끝까지</b> 읽습니다.</param>
    /// <exception cref="ESCImageError">디코드에 실패한 경우.</exception>
    procedure LoadFromStream(AStream: TStream);
    /// <summary>메모리 바이트 배열에서 이미지를 읽어 현재 내용을 대체합니다.</summary>
    /// <param name="ABytes">인코드된 이미지 바이트(PNG/JPEG 등).</param>
    /// <exception cref="ESCImageError">디코드에 실패한 경우.</exception>
    procedure LoadFromBytes(const ABytes: TBytes);
    /// <summary>이미지를 파일로 저장합니다.</summary>
    /// <param name="AFileName">저장할 경로.</param>
    /// <param name="AFormat">
    ///   저장 형식. 기본 <c>ifAuto</c> 는 <b>확장자로</b> 형식을 고릅니다.
    /// </param>
    /// <param name="AQuality">손실 압축(JPEG 등) 품질 1~100. 무손실 형식에서는 무시됩니다.</param>
    /// <exception cref="ESCImageError">경로에 쓸 수 없거나 인코드에 실패한 경우.</exception>
    procedure SaveToFile(const AFileName: string; AFormat: TSCImageFormat = ifAuto; AQuality: Integer = 90);
    /// <summary>이미지를 인코드해 스트림에 씁니다.</summary>
    /// <param name="AStream">쓸 스트림. 현재 위치에 이어 씁니다.</param>
    /// <param name="AFormat">저장 형식(기본 PNG). <c>ifAuto</c> 는 스트림에 확장자가 없어 쓸 수 없습니다.</param>
    /// <param name="AQuality">손실 압축 품질 1~100.</param>
    /// <remarks>
    ///   주의: 네이티브가 메모리 인코드를 지원하지 않아 <b>임시 파일을 거칩니다</b>(TEMP 에 만들고
    ///   지웁니다). 큰 이미지를 반복 저장하는 경로에서는 비용을 감안하십시오.
    /// </remarks>
    /// <exception cref="ESCImageError">인코드에 실패한 경우.</exception>
    procedure SaveToStream(AStream: TStream;
      AFormat: TSCImageFormat = ifPNG; AQuality: Integer = 90);

    /// <summary>픽셀 형식을 바꿉니다(예: RGB8 → BGRA8).</summary>
    /// <param name="AFormat">바꿀 픽셀 형식.</param>
    /// <remarks>채널이 줄어드는 변환(알파 제거 등)은 되돌릴 수 없습니다.</remarks>
    /// <exception cref="ESCImageError">지원하지 않는 변환인 경우.</exception>
    procedure ConvertTo(AFormat: TSCPixelFormat);
    /// <summary>이미지 크기를 바꿉니다(가로세로 비율을 유지하지 않습니다).</summary>
    /// <param name="ANewWidth">새 너비(px). 1 이상이어야 합니다.</param>
    /// <param name="ANewHeight">새 높이(px). 1 이상이어야 합니다.</param>
    /// <param name="AFilter">재표본화 필터. 기본 <c>rfBicubic</c>.</param>
    /// <exception cref="ESCImageError">크기가 0 이하이거나 메모리가 부족한 경우.</exception>
    procedure Resize(ANewWidth, ANewHeight: Integer; AFilter: TSCResampleFilter = rfBicubic);
    /// <summary>시계 방향으로 90도씩 회전합니다.</summary>
    /// <param name="AQuarterTurns">90도 회전 횟수(기본 1). 2 면 180도, 3 이면 270도입니다.</param>
    /// <remarks>홀수 번 돌리면 <see cref="Width"/> 와 <see cref="Height"/> 가 서로 바뀝니다.</remarks>
    procedure Rotate90(AQuarterTurns: Integer = 1);
    /// <summary>좌우로 뒤집습니다.</summary>
    procedure FlipHorizontal;
    /// <summary>위아래로 뒤집습니다.</summary>
    procedure FlipVertical;
    /// <summary>지정한 사각형만 남기고 잘라냅니다.</summary>
    /// <param name="AX">잘라낼 영역의 왼쪽(px).</param>
    /// <param name="AY">잘라낼 영역의 위쪽(px).</param>
    /// <param name="AWidth">잘라낼 너비(px).</param>
    /// <param name="AHeight">잘라낼 높이(px).</param>
    /// <exception cref="ESCImageError">영역이 이미지 밖으로 나가는 경우.</exception>
    procedure Crop(AX, AY: Integer; AWidth, AHeight: Cardinal);

    /// <summary>흑백(그레이스케일)으로 바꿉니다. 알파 채널은 유지됩니다.</summary>
    procedure ToGrayscale;
    /// <summary>색을 반전합니다(네거티브). 알파 채널은 반전하지 않습니다.</summary>
    procedure Invert;
    /// <summary>밝기를 조정합니다.</summary>
    /// <param name="ADelta">
    ///   더할 밝기. -1.0 이면 완전한 검정, +1.0 이면 완전한 흰색입니다. 0 은 변화 없음.
    /// </param>
    procedure AdjustBrightness(ADelta: Double);

    /// <summary>픽셀 버퍼를 직접 읽고 쓸 수 있도록 잠급니다.</summary>
    /// <returns>버퍼 주소·스트라이드·크기·픽셀 형식이 담긴 정보.</returns>
    /// <remarks>
    ///   주의: 반드시 <see cref="Unlock"/> 과 짝지어 부르십시오 — 잠긴 동안 다른 메서드(Resize 등)를
    ///   호출하면 안 됩니다. 반환된 포인터는 <c>Unlock</c> 이후 무효입니다.
    ///   행 사이 간격은 너비가 아니라 <c>Stride</c> 입니다(패딩이 있을 수 있음).
    /// </remarks>
    /// <exception cref="ESCImageError">이미 잠겨 있거나 비어 있는 경우.</exception>
    function &Lock: TSCLockInfo;
    /// <summary><see cref="Lock"/> 으로 얻은 버퍼를 놓아 줍니다.</summary>
    procedure Unlock;
    /// <summary>같은 내용의 독립된 사본을 만듭니다.</summary>
    /// <returns>새 이미지. 원본과 픽셀을 공유하지 않습니다.</returns>
    function Clone: ISCImage;

    /// <summary>이미지 너비(px). 비어 있으면 0.</summary>
    property Width: Integer read GetWidth;
    /// <summary>이미지 높이(px). 비어 있으면 0.</summary>
    property Height: Integer read GetHeight;
    /// <summary>현재 픽셀 형식.</summary>
    property PixelFormat: TSCPixelFormat read GetPixelFormat;
    /// <summary>이미지가 비어 있는지(아직 아무것도 읽지 않았거나 크기가 0).</summary>
    property IsEmpty: Boolean read GetIsEmpty;
    /// <summary>크기·형식·채널 수 등을 한 번에 담은 정보 레코드.</summary>
    property Info: TSCImageInfo read GetInfo;
    /// <summary>
    ///   네이티브 이미지 핸들. <c>sc_image</c> API 를 직접 부를 때만 쓰십시오.
    /// </summary>
    property Handle: TSCImageHandle read GetHandle;
  end;

  /// <summary>
  ///   <see cref="ISCImage"/> 의 기본 구현. 네이티브 <c>sc_image.dll</c> 을 감쌉니다.
  /// </summary>
  /// <remarks>
  ///   주의: <c>TInterfacedObject</c> 파생이라 <b>인터페이스 변수로만</b> 보유하십시오
  ///   (객체 참조와 섞으면 조기·이중 해제가 납니다). 인스턴스를 만드는 정상 경로는
  ///   <c>Create</c> 가 아니라 <c>FromXxx</c>/<c>CreateBlank</c> 클래스 함수입니다.
  ///   <para>주의: <b>같은 이름의 컨트롤이 따로 있습니다</b> — <c>controls/src/SCImageBox.pas</c> 의
  ///   <c>TSCImage</c>(팔레트에 등록된 <b>화면 컨트롤</b>). 이쪽은 화면에 놓는 것이 아니라
  ///   이미지 <b>데이터</b>입니다. 두 유닛을 함께 <c>uses</c> 하면 뒤에 적은 쪽이 이깁니다 —
  ///   섞어 쓸 일이 있으면 <c>SCImage.TSCImage</c> 처럼 유닛으로 한정하십시오.
  ///   (조회 도구 <c>sc-api.py</c> 는 <b>먼저 찾은 하나만</b> 답합니다.)</para>
  /// </remarks>
  TSCImage = class(TInterfacedObject, ISCImage)
  strict private
    FHandle: TSCImageHandle;
    procedure Check(AStatus: Integer); inline;
    function  ToUtf8(const AStr: string): RawByteString;
    function  NativeFormatToImageFormat(AFmt: Integer): TSCPixelFormat;
    function  ImageFormatToNative(AFmt: TSCImageFormat): Integer;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>파일을 읽어 새 이미지를 만듭니다.</summary>
    /// <param name="AFileName">읽을 파일 경로.</param>
    /// <returns>읽어들인 이미지.</returns>
    /// <exception cref="ESCImageError">파일이 없거나 지원하지 않는 형식인 경우.</exception>
    class function FromFile(const AFileName: string): ISCImage; static;
    /// <summary>스트림을 읽어 새 이미지를 만듭니다.</summary>
    /// <param name="AStream">읽을 스트림(현재 위치부터 끝까지).</param>
    /// <returns>읽어들인 이미지.</returns>
    /// <exception cref="ESCImageError">디코드에 실패한 경우.</exception>
    class function FromStream(AStream: TStream): ISCImage; static;
    /// <summary>메모리 바이트에서 새 이미지를 만듭니다.</summary>
    /// <param name="ABytes">인코드된 이미지 바이트(PNG/JPEG 등).</param>
    /// <returns>읽어들인 이미지.</returns>
    /// <exception cref="ESCImageError">디코드에 실패한 경우.</exception>
    class function FromBytes(const ABytes: TBytes): ISCImage; static;
    /// <summary>지정한 크기의 빈 이미지를 만듭니다.</summary>
    /// <param name="AWidth">너비(px).</param>
    /// <param name="AHeight">높이(px).</param>
    /// <param name="AFormat">픽셀 형식. 기본 <c>pfBGRA8</c>(윈도우 GDI/D2D 와 같은 배치).</param>
    /// <returns>새 이미지. 픽셀 초기값은 정의되지 않습니다 — 직접 채우십시오.</returns>
    /// <exception cref="ESCImageError">크기가 0 이하이거나 메모리가 부족한 경우.</exception>
    class function CreateBlank(AWidth, AHeight: Integer; AFormat: TSCPixelFormat = pfBGRA8): ISCImage; static;
    /// <summary>이미 가진 픽셀 버퍼를 <b>복사해</b> 새 이미지를 만듭니다.</summary>
    /// <param name="AData">픽셀 버퍼 시작 주소.</param>
    /// <param name="AWidth">너비(px).</param>
    /// <param name="AHeight">높이(px).</param>
    /// <param name="AStride">한 행의 바이트 수. 패딩이 있으면 너비×바이트수보다 큽니다.</param>
    /// <param name="AFormat">버퍼의 픽셀 형식.</param>
    /// <returns>새 이미지. 원본 버퍼와 메모리를 공유하지 <b>않으므로</b> 호출 후 버퍼를 놓아 줘도 됩니다.</returns>
    /// <exception cref="ESCImageError">인자가 서로 맞지 않거나 메모리가 부족한 경우.</exception>
    class function FromPixels(AData: PByte; AWidth, AHeight: Integer; AStride: Integer; AFormat: TSCPixelFormat): ISCImage; static;
    /// <summary>연결된 네이티브 <c>sc_image</c> 라이브러리의 버전 문자열.</summary>
    /// <returns>예: <c>"1.2.0"</c>. DLL 을 못 찾으면 예외가 납니다.</returns>
    class function VersionString: string; static;

    /// <summary><see cref="ISCImage.Width"/> 참조.</summary>
    function  GetWidth: Integer;
    /// <summary><see cref="ISCImage.Height"/> 참조.</summary>
    function  GetHeight: Integer;
    /// <summary><see cref="ISCImage.PixelFormat"/> 참조.</summary>
    function  GetPixelFormat: TSCPixelFormat;
    /// <summary><see cref="ISCImage.IsEmpty"/> 참조.</summary>
    function  GetIsEmpty: Boolean;
    /// <summary><see cref="ISCImage.Info"/> 참조.</summary>
    function  GetInfo: TSCImageInfo;
    /// <summary><see cref="ISCImage.Handle"/> 참조.</summary>
    function  GetHandle: TSCImageHandle;
    /// <summary><see cref="ISCImage.LoadFromFile"/> 참조.</summary>
    procedure LoadFromFile(const AFileName: string);
    /// <summary><see cref="ISCImage.LoadFromStream"/> 참조.</summary>
    procedure LoadFromStream(AStream: TStream);
    /// <summary><see cref="ISCImage.LoadFromBytes"/> 참조.</summary>
    procedure LoadFromBytes(const ABytes: TBytes);
    /// <summary><see cref="ISCImage.SaveToFile"/> 참조.</summary>
    procedure SaveToFile(const AFileName: string; AFormat: TSCImageFormat = ifAuto; AQuality: Integer = 90);
    /// <summary><see cref="ISCImage.SaveToStream"/> 참조.</summary>
    procedure SaveToStream(AStream: TStream; AFormat: TSCImageFormat = ifPNG; AQuality: Integer = 90);
    /// <summary><see cref="ISCImage.ConvertTo"/> 참조.</summary>
    procedure ConvertTo(AFormat: TSCPixelFormat);
    /// <summary><see cref="ISCImage.Resize"/> 참조.</summary>
    procedure Resize(ANewWidth, ANewHeight: Integer; AFilter: TSCResampleFilter = rfBicubic);
    /// <summary><see cref="ISCImage.Rotate90"/> 참조.</summary>
    procedure Rotate90(AQuarterTurns: Integer = 1);
    /// <summary><see cref="ISCImage.FlipHorizontal"/> 참조.</summary>
    procedure FlipHorizontal;
    /// <summary><see cref="ISCImage.FlipVertical"/> 참조.</summary>
    procedure FlipVertical;
    /// <summary><see cref="ISCImage.Crop"/> 참조.</summary>
    procedure Crop(AX, AY: Integer; AWidth, AHeight: Cardinal);
    /// <summary><see cref="ISCImage.ToGrayscale"/> 참조.</summary>
    procedure ToGrayscale;
    /// <summary><see cref="ISCImage.Invert"/> 참조.</summary>
    procedure Invert;
    /// <summary><see cref="ISCImage.AdjustBrightness"/> 참조.</summary>
    procedure AdjustBrightness(ADelta: Double);
    /// <summary><see cref="ISCImage.Lock"/> 참조.</summary>
    function  &Lock: TSCLockInfo;
    /// <summary><see cref="ISCImage.Unlock"/> 참조.</summary>
    procedure Unlock;
    /// <summary><see cref="ISCImage.Clone"/> 참조.</summary>
    function  Clone: ISCImage;
  end;

resourcestring
  SImageCreateBlankUnknownFormat = 'CreateBlank: 알 수 없는 픽셀 포맷';
  SImageFromPixelsUnknownFormat = 'FromPixels: 알 수 없는 픽셀 포맷';

implementation

uses
  SCLang;

{ TSCImage }

constructor TSCImage.Create;
begin
  inherited Create;

  Check(sci_image_create(FHandle));
end;

destructor TSCImage.Destroy;
begin
  if FHandle <> nil then
    sci_image_destroy(FHandle);

  inherited;
end;

procedure TSCImage.Check(AStatus: Integer);
var
  LMsg: PAnsiChar;
  LMsgStr: string;
begin
  if AStatus = 0 then
    Exit;

  LMsg := sci_get_last_error_message;
  if LMsg <> nil then
    LMsgStr := string(UTF8String(LMsg))
  else
    LMsgStr := Format('SCImage error %d', [AStatus]);

  raise ESCImageError.Create(AStatus, LMsgStr);
end;

function TSCImage.ToUtf8(const AStr: string): RawByteString;
begin
  Result := UTF8Encode(AStr);
end;

function TSCImage.NativeFormatToImageFormat(AFmt: Integer): TSCPixelFormat;
begin
  case AFmt of
    1: Result := pfGray8;
    2: Result := pfGrayA8;
    3: Result := pfRGB8;
    4: Result := pfRGBA8;
    5: Result := pfBGR8;
    6: Result := pfBGRA8;
  else
    Result := pfUnknown;
  end;
end;

function TSCImage.ImageFormatToNative(AFmt: TSCImageFormat): Integer;
begin
  case AFmt of
    ifJPEG: Result := 1;
    ifPNG:  Result := 2;
    ifBMP:  Result := 3;
    ifTGA:  Result := 4;
    ifWebP: Result := 5;
    ifTIFF: Result := 6;
    ifAVIF: Result := 7;
    ifJXL:  Result := 10;
    ifPSD:  Result := 11;
    ifGIF:  Result := 12;
    ifHDR:  Result := 13;
    ifPNM:  Result := 14;
  else
    Result := 0;
  end;
end;

function TSCImage.GetWidth: Integer;
var
  LInfo: TSCNativeImageInfo;
begin
  Check(sci_image_get_info(FHandle, LInfo));
  Result := Integer(LInfo.Width);
end;

function TSCImage.GetHeight: Integer;
var
  LInfo: TSCNativeImageInfo;
begin
  Check(sci_image_get_info(FHandle, LInfo));
  Result := Integer(LInfo.Height);
end;

function TSCImage.GetPixelFormat: TSCPixelFormat;
var
  LInfo: TSCNativeImageInfo;
begin
  Check(sci_image_get_info(FHandle, LInfo));
  Result := NativeFormatToImageFormat(LInfo.Format);
end;

function TSCImage.GetIsEmpty: Boolean;
var LInfo: TSCNativeImageInfo;
begin
  if sci_image_get_info(FHandle, LInfo) <> 0 then
  begin
    Exit(True);
  end;

  Result := (LInfo.Width = 0) or (LInfo.Height = 0);
end;

function TSCImage.GetInfo: TSCImageInfo;
var
  LNative: TSCNativeImageInfo;
begin
  Check(sci_image_get_info(FHandle, LNative));
  Result.Width := LNative.Width;
  Result.Height := LNative.Height;
  Result.Stride := LNative.Stride;
  Result.Format := NativeFormatToImageFormat(LNative.Format);
  Result.Premultiplied := LNative.Premultiplied <> 0;
end;

function TSCImage.GetHandle: TSCImageHandle;
begin
  Result := FHandle;
end;

procedure TSCImage.LoadFromFile(const AFileName: string);
var
  LUtf8: RawByteString;
begin
  LUtf8 := ToUtf8(AFileName);
  Check(sci_image_load_from_file(FHandle, PAnsiChar(LUtf8)));
end;

procedure TSCImage.LoadFromStream(AStream: TStream);
var
  LBytes: TBytes;
  LSize: Int64;
begin
  LSize := AStream.Size - AStream.Position;
  if LSize <= 0 then
    raise ESCImageError.Create(-1, 'empty stream');

  SetLength(LBytes, LSize);
  AStream.ReadBuffer(LBytes[0], LSize);
  LoadFromBytes(LBytes);
end;

procedure TSCImage.LoadFromBytes(const ABytes: TBytes);
begin
  if Length(ABytes) = 0 then
    raise ESCImageError.Create(-1, 'empty bytes');

  Check(sci_image_load_from_memory(FHandle, @ABytes[0], NativeUInt(Length(ABytes))));
end;

procedure TSCImage.SaveToFile(const AFileName: string; AFormat: TSCImageFormat; AQuality: Integer);
var
  LUtf8: RawByteString;
begin
  LUtf8 := ToUtf8(AFileName);
  Check(sci_image_save_to_file(FHandle, PAnsiChar(LUtf8), ImageFormatToNative(AFormat), AQuality));
end;

procedure TSCImage.ConvertTo(AFormat: TSCPixelFormat);
begin
  Check(sci_image_convert_format(FHandle, Ord(AFormat)));
end;

procedure TSCImage.Resize(ANewWidth, ANewHeight: Integer; AFilter: TSCResampleFilter);
begin
  Check(sci_image_resize(FHandle, Cardinal(ANewWidth), Cardinal(ANewHeight), Ord(AFilter)));
end;

procedure TSCImage.Rotate90(AQuarterTurns: Integer);
begin
  Check(sci_image_rotate90(FHandle, AQuarterTurns));
end;

procedure TSCImage.FlipHorizontal;
begin
  Check(sci_image_flip(FHandle, 1, 0));
end;

procedure TSCImage.FlipVertical;
begin
  Check(sci_image_flip(FHandle, 0, 1));
end;

procedure TSCImage.Crop(AX, AY: Integer; AWidth, AHeight: Cardinal);
begin
  Check(sci_image_crop(FHandle, AX, AY, AWidth, AHeight));
end;

procedure TSCImage.ToGrayscale;
begin
  Check(sci_image_to_grayscale(FHandle));
end;

procedure TSCImage.Invert;
begin
  Check(sci_image_invert(FHandle));
end;

procedure TSCImage.AdjustBrightness(ADelta: Double);
begin
  Check(sci_image_adjust_brightness(FHandle, ADelta));
end;

function TSCImage.&Lock: TSCLockInfo;
var
  LNative: TSCNativeLockInfo;
begin
  Check(sci_image_lock(FHandle, LNative));
  Result.Pixels := LNative.Pixels;
  Result.Stride := LNative.Stride;
  Result.Width := LNative.Width;
  Result.Height := LNative.Height;
  Result.Format := NativeFormatToImageFormat(LNative.Format);
end;

procedure TSCImage.Unlock;
begin
  Check(sci_image_unlock(FHandle));
end;

function TSCImage.Clone: ISCImage;
var
  LNew: TSCImage;
  LNewHandle: TSCImageHandle;
begin
  Check(sci_image_clone(FHandle, LNewHandle));
  LNew := TSCImage.Create;
  // Replace the auto-created handle with the cloned one
  sci_image_destroy(LNew.FHandle);
  LNew.FHandle := LNewHandle;
  Result := LNew;
end;

procedure TSCImage.SaveToStream(AStream: TStream; AFormat: TSCImageFormat; AQuality: Integer);
var
  LTempFile: string;
  LFs: TFileStream;
begin
  // 임시 파일을 거쳐 인코딩 — native가 메모리 인코드 미지원
  LTempFile := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP'))
             + 'sc_' + IntToStr(GetTickCount) + '_' + IntToStr(NativeUInt(Self)) + '.tmp';
  try
    SaveToFile(LTempFile, AFormat, AQuality);
    LFs := TFileStream.Create(LTempFile, fmOpenRead);
    try
      AStream.CopyFrom(LFs, 0);
    finally
      LFs.Free;
    end;
  finally
    if FileExists(LTempFile) then
      System.SysUtils.DeleteFile(LTempFile);
  end;
end;

class function TSCImage.FromFile(const AFileName: string): ISCImage;
var
  LImg: TSCImage;
begin
  LImg := TSCImage.Create;
  Result := LImg;
  LImg.LoadFromFile(AFileName);
end;

class function TSCImage.FromStream(AStream: TStream): ISCImage;
var
  LImg: TSCImage;
begin
  LImg := TSCImage.Create;
  Result := LImg;
  LImg.LoadFromStream(AStream);
end;

class function TSCImage.FromBytes(const ABytes: TBytes): ISCImage;
var LImg: TSCImage;
begin
  LImg := TSCImage.Create;
  Result := LImg;
  LImg.LoadFromBytes(ABytes);
end;

class function TSCImage.CreateBlank(AWidth, AHeight: Integer; AFormat: TSCPixelFormat): ISCImage;
var
  LImg: TSCImage;
  LFmtNative: Integer;
begin
  LImg := TSCImage.Create;
  Result := LImg;
  case AFormat of
    pfGray8:
      LFmtNative := 1;
    pfGrayA8:
      LFmtNative := 2;
    pfRGB8:
      LFmtNative := 3;
    pfRGBA8:
      LFmtNative := 4;
    pfBGR8:
      LFmtNative := 5;
    pfBGRA8:
      LFmtNative := 6;
  else
    raise ESCImageError.Create(-1, SRes(@SImageCreateBlankUnknownFormat));
  end;

  LImg.Check(sci_image_create_blank(LImg.FHandle, Cardinal(AWidth), Cardinal(AHeight), LFmtNative));
end;

class function TSCImage.FromPixels(AData: PByte; AWidth, AHeight, AStride: Integer; AFormat: TSCPixelFormat): ISCImage;
var
  LImg: TSCImage;
  LFmtNative: Integer;
begin
  case AFormat of
    pfGray8:
      LFmtNative := 1;
    pfGrayA8:
      LFmtNative := 2;
    pfRGB8:
      LFmtNative := 3;
    pfRGBA8:
      LFmtNative := 4;
    pfBGR8:
      LFmtNative := 5;
    pfBGRA8:
      LFmtNative := 6;
  else
    raise ESCImageError.Create(-1, SRes(@SImageFromPixelsUnknownFormat));
  end;

  LImg := TSCImage.Create;
  Result := LImg;
  LImg.Check(sci_image_assign_pixels(LImg.FHandle, AData, Cardinal(AWidth), Cardinal(AHeight), Cardinal(AStride), LFmtNative));
end;

class function TSCImage.VersionString: string;
begin
  Result := string(UTF8String(sci_version_string));
end;

end.
