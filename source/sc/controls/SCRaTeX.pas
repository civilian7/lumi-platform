/// <summary>
///   <c>sc_ratex.dll</c>(RaTeX — KaTeX 호환 Rust 수식 조판) 바인딩. LaTeX 수식을 브라우저 없이 그림(32bpp PBGRA)으로 굽는다.
/// </summary>
/// <remarks>
///   주의: DLL 은 <b>지연 로드</b>한다 — 수식을 안 쓰는 앱이 DLL 이 없다고 죽으면 안 된다(<c>SCMermaid</c> 와 같은 규약).
///   <see cref="TSCRaTeX.Available"/> 로 확인한 뒤 쓴다(<see cref="TSCRaTeX.Render"/> 는 스스로 확인한다).
///   <para>주의: 웹 미리보기(KaTeX)와 <b>같은 글꼴·같은 조판 규칙</b>이다 — 두 미리보기의 수식 모양이 맞는다.
///   <c>SCLaTeX</c>(MicroTeX)는 인쇄·리포트용 벡터 경로이고, 이것은 화면용 그림이다.</para>
///   <para>주의: <see cref="TSCRaTeX.Render"/> 는 <b>어느 스레드에서든</b> 불러도 된다. 한 개에 수 ms 라 UI 스레드에서 불러도
///   되지만, 문서 하나에 수식이 많으면 워커에서 굽는다. 라이선스 고지는 <c>dll\ratex\VENDOR.md</c>.</para>
/// </remarks>
unit SCRaTeX;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.UITypes;
{$ENDREGION}

const
  /// <summary>네이티브 엔진 DLL 이름. 64비트 전용.</summary>
  SC_RATEX_DLL = 'sc_ratex.dll';

type
  /// <summary>굽기 결과.</summary>
  TSCRaTeXStatus = (
    /// <summary>그렸다 — <c>Pixels</c> 에 그림이 있다.</summary>
    srsOk,
    /// <summary>수식이 비어 있다.</summary>
    srsEmpty,
    /// <summary>해석·조판 실패 — <c>Message</c> 에 까닭(문법 오류 등).</summary>
    srsError,
    /// <summary>DLL 을 쓸 수 없다 — <c>Message</c> 에 까닭.</summary>
    srsUnavailable
  );

  /// <summary>굽기 옵션. <see cref="TSCRaTeXOptions.Default"/> 로 시작해 바꾼다.</summary>
  TSCRaTeXOptions = record
    /// <summary>1em 의 크기(CSS px, 96DPI 기준). 본문 글자 크기를 준다.</summary>
    FontSize: Single;
    /// <summary>배율 — 화면 DPI / 96 을 넣으면 그 화면의 픽셀로 굽는다.</summary>
    Scale: Single;
    /// <summary>블록 수식(<c>$$</c>)이면 True — 분수·적분이 크게 놓인다. 문장 속(<c>$</c>)이면 False.</summary>
    Display: Boolean;
    /// <summary>글자색.</summary>
    Color: TColor;
    /// <summary>사방 여백(CSS px).</summary>
    Padding: Single;
    /// <summary>결과 그림의 최대 폭(px). 넘으면 비율을 지켜 줄인다.</summary>
    MaxWidth: Integer;
    /// <summary>결과 그림의 최대 높이(px).</summary>
    MaxHeight: Integer;
    /// <summary>기본값 — 16px, 배율 1, 블록 수식, 검정, 여백 0, 최대 8192×4096.</summary>
    class function Default: TSCRaTeXOptions; static;
    /// <summary>옵션을 DLL 이 받는 JSON 으로.</summary>
    function ToJson: string;
  end;

  /// <summary>구운 수식 한 장 — 어느 스레드에도 묶이지 않는 값이다.</summary>
  TSCRaTeXImage = record
    /// <summary>결과.</summary>
    Status: TSCRaTeXStatus;
    /// <summary>그림 폭(px).</summary>
    Width: Integer;
    /// <summary>그림 높이(px).</summary>
    Height: Integer;
    /// <summary>그림 위쪽에서 베이스라인까지(px) — 문장 속 수식을 글줄에 맞출 때 쓴다.</summary>
    Baseline: Single;
    /// <summary>32bpp PBGRA, 행 패딩 없음(<c>GUID_WICPixelFormat32bppPBGRA</c>·D2D 비트맵과 같은 배치).</summary>
    Pixels: TArray<Cardinal>;
    /// <summary>실패 까닭. 성공이면 빈 글.</summary>
    Message: string;
  end;

  /// <summary>수식 굽기. 인스턴스를 만들지 않는다.</summary>
  TSCRaTeX = class sealed
  public
    /// <summary>DLL 을 (필요하면) 로드하고 진입점이 모두 확보됐는지.</summary>
    /// <returns>쓸 수 있으면 True. 실패는 기억해 두고 다시 시도하지 않는다.</returns>
    class function Available: Boolean; static;
    /// <summary>DLL 로드에 실패한 까닭(성공했거나 시도 전이면 빈 글).</summary>
    class function LoadError: string; static;
    /// <summary>LaTeX 수식을 그림으로 굽는다.</summary>
    /// <param name="ALatex">수식 본문(<c>$</c>·<c>$$</c> 는 빼고).</param>
    /// <param name="AOptions">굽기 옵션.</param>
    /// <returns>결과. 예외를 던지지 않는다 — 실패는 <c>Status</c>·<c>Message</c> 로 돌려준다.</returns>
    class function Render(const ALatex: string; const AOptions: TSCRaTeXOptions): TSCRaTeXImage; static;
    /// <summary>DLL 이 감싼 엔진의 판 글(예: <c>sc_ratex 0.1.0 (ratex 0.1.14)</c>). 쓸 수 없으면 빈 글.</summary>
    class function Version: string; static;
  end;

resourcestring
  SRaTeXEntryMissingFormat = '%s 에 진입점 %s 이(가) 없습니다.';
  SRaTeXLoadFailedFormat = '%s 을(를) 로드하지 못했습니다(오류 %d). 배포 경로를 확인하십시오.';
  SRaTeXBadImage = '그림 크기가 맞지 않습니다(%dx%d, %d 바이트).';
  SRaTeXBadArgs = '수식이나 옵션을 넘기지 못했습니다.';

implementation

{$REGION 'uses'}
uses
  System.SyncObjs,
  Winapi.Windows,
  Vcl.Graphics,
  SCDllLoader,
  SCJson,
  SCLang;
{$ENDREGION}

const
  LOAD_LIBRARY_SEARCH_DEFAULT_DIRS = $00001000;

{ 엔진 DLL 을 현재 폴더를 보지 않고 읽는다.
  주의: 이름만 넘긴 LoadLibrary 는 PATH 보다 현재 폴더를 먼저 본다 — 문서를 연 폴더에 같은 이름의 DLL 이 있으면 그것을
  읽었다. 앱 폴더·System32 를 먼저 보고, 없으면 FB_DLL·PATH 의 절대 경로(TSCDllLoader.ResolvePath)로 읽는다. }
function LoadEngineDll(const AName: string): HMODULE;
begin
  Result := LoadLibraryEx(PChar(AName), 0, LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
  if Result <> 0 then
  begin
    Exit;
  end;

  var LPath := TSCDllLoader.ResolvePath(AName);
  if LPath <> '' then
  begin
    Result := LoadLibraryEx(PChar(LPath), 0, LOAD_WITH_ALTERED_SEARCH_PATH);
  end;
end;

type
  // dll\ratex\src\lib.rs 의 ScRatexImage 와 같은 배치(repr(C)).
  TNativeRaTeXImage = record
    Pixels: PByte;
    Len: NativeUInt;
    Width: Cardinal;
    Height: Cardinal;
    Baseline: Double;
    Message: PAnsiChar;
  end;
  PNativeRaTeXImage = ^TNativeRaTeXImage;

  TScRaTeXRenderFunc = function(ALatex: PByte; ALatexLen: NativeUInt; AOptions: PByte; AOptionsLen: NativeUInt;
    AOut: PNativeRaTeXImage): Integer; cdecl;
  TScRaTeXFreeProc = procedure(AImage: PNativeRaTeXImage); cdecl;
  TScRaTeXVersionFunc = function: PAnsiChar; cdecl;

const
  SC_RATEX_OK = 0;
  SC_RATEX_EMPTY = 1;

var
  GHandle: HMODULE = 0;
  GTried: Boolean = False;
  GAvailable: Boolean = False;
  GLoadError: string = '';
  GLock: TCriticalSection = nil;
  GRender: TScRaTeXRenderFunc = nil;
  GFree: TScRaTeXFreeProc = nil;
  GVersion: TScRaTeXVersionFunc = nil;

function LoadEntry(const AName: string; out AAddr: Pointer): Boolean;
begin
  AAddr := GetProcAddress(GHandle, PChar(AName));
  Result := Assigned(AAddr);

  if not Result then
  begin
    GLoadError := SRes(@SRaTeXEntryMissingFormat, [SC_RATEX_DLL, AName]);
  end;
end;

{$REGION 'TSCRaTeXOptions'}
class function TSCRaTeXOptions.Default: TSCRaTeXOptions;
begin
  Result.FontSize := 16;
  Result.Scale := 1.0;
  Result.Display := True;
  Result.Color := TColors.Black;
  Result.Padding := 0;
  Result.MaxWidth := 8192;
  Result.MaxHeight := 4096;
end;

function TSCRaTeXOptions.ToJson: string;
begin
  var LRgb := ColorToRGB(Color);
  var LRoot := TJsonObject.Create;
  try
    LRoot.F['fontSize'] := FontSize;
    LRoot.F['scale'] := Scale;
    LRoot.B['display'] := Display;
    LRoot.S['color'] := Format('#%.2x%.2x%.2x', [GetRValue(LRgb), GetGValue(LRgb), GetBValue(LRgb)]);
    LRoot.F['padding'] := Padding;
    LRoot.I['maxWidth'] := MaxWidth;
    LRoot.I['maxHeight'] := MaxHeight;
    Result := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
end;
{$ENDREGION}

{$REGION 'TSCRaTeX'}
class function TSCRaTeX.Available: Boolean;
begin
  // GTried 는 진입점을 다 찾은 뒤에만 참이 된다 — 락 밖 빠른 경로에서도 GAvailable 이 완결된 값이다(SCMermaid 와 같은 순서).
  if GTried then
  begin
    Exit(GAvailable);
  end;

  GLock.Enter;
  try
    if GTried then
    begin
      Exit(GAvailable);
    end;

    GHandle := LoadEngineDll(SC_RATEX_DLL);

    if GHandle = 0 then
    begin
      GLoadError := SRes(@SRaTeXLoadFailedFormat, [SC_RATEX_DLL, GetLastError]);
      GAvailable := False;
      GTried := True;

      Exit(False);
    end;

    // 주의: 하나라도 없으면 전부 실패로 굳힌다 — 반쪽 로드 상태로 쓰이면 nil 포인터 호출로 엉뚱한 자리에서 AV 가 난다.
    Result :=
      LoadEntry('sc_ratex_render', Pointer(@GRender)) and
      LoadEntry('sc_ratex_free', Pointer(@GFree)) and
      LoadEntry('sc_ratex_version', Pointer(@GVersion));

    if not Result then
    begin
      GRender := nil;
      GFree := nil;
      GVersion := nil;
      FreeLibrary(GHandle);
      GHandle := 0;
    end;

    GAvailable := Result;
    GTried := True;
  finally
    GLock.Leave;
  end;
end;

class function TSCRaTeX.LoadError: string;
begin
  Result := GLoadError;
end;

class function TSCRaTeX.Render(const ALatex: string; const AOptions: TSCRaTeXOptions): TSCRaTeXImage;
begin
  Result := Default(TSCRaTeXImage);

  if not Available then
  begin
    Result.Status := srsUnavailable;
    Result.Message := GLoadError;

    Exit;
  end;

  var LLatex := TEncoding.UTF8.GetBytes(ALatex);
  var LOptions := TEncoding.UTF8.GetBytes(AOptions.ToJson);
  var LOut := Default(TNativeRaTeXImage);
  var LStatus := GRender(PByte(LLatex), Length(LLatex), PByte(LOptions), Length(LOptions), @LOut);

  try
    case LStatus of
      SC_RATEX_OK:
      begin
        Result.Status := srsOk;
        Result.Width := Integer(LOut.Width);
        Result.Height := Integer(LOut.Height);
        Result.Baseline := LOut.Baseline;
        { 주의: 크기를 64비트로 먼저 맞춰 본다 — Width*Height 를 Integer 로 곱하면 큰 그림에서 넘쳐 SetLength 가
          예외를 내, 「예외를 던지지 않는다」는 약속을 깼다. 어긋나면 까닭을 Message 에 싣는다. }
        var LCount: UInt64 := UInt64(LOut.Width) * LOut.Height;
        if (LCount = 0) or (LCount > UInt64(MaxInt div SizeOf(Cardinal))) or
           (UInt64(LOut.Len) <> LCount * SizeOf(Cardinal)) or not Assigned(LOut.Pixels) then
        begin
          Result.Status := srsError;
          Result.Message := SRes(@SRaTeXBadImage, [Int64(LOut.Width), Int64(LOut.Height), Int64(LOut.Len)]);
        end
        else
        begin
          try
            SetLength(Result.Pixels, Integer(LCount));
            Move(LOut.Pixels^, Result.Pixels[0], LOut.Len);
          except
            on E: Exception do
            begin
              Result.Status := srsError;
              Result.Pixels := nil;
              Result.Message := E.Message;
            end;
          end;
        end;
      end;
      SC_RATEX_EMPTY:
      begin
        Result.Status := srsEmpty;
      end;
    else
      begin
        Result.Status := srsError;

        if Assigned(LOut.Message) then
        begin
          Result.Message := UTF8ToString(LOut.Message);
        end
        else
        begin
          Result.Message := SRes(@SRaTeXBadArgs);
        end;
      end;
    end;
  finally
    GFree(@LOut);
  end;
end;

class function TSCRaTeX.Version: string;
begin
  if not Available then
  begin
    Exit('');
  end;

  Result := UTF8ToString(GVersion);
end;
{$ENDREGION}

initialization
  GLock := TCriticalSection.Create;

finalization
  // 주의: DLL 은 해제하지 않는다 — 언로드 시점에 워커가 굽는 중일 수 있고, 프로세스 종료 때 OS 가 회수한다.
  GAvailable := False;
  GTried := True;
  // 주의: 함수 포인터는 비우지 않는다 — 굽던 워커가 돌아와 finally 의 GFree 를 nil 로 불러 종료 중에 AV 가 났다.
  //   DLL 이 그대로 매핑돼 있으니 포인터는 끝까지 유효하다.
  FreeAndNil(GLock);

end.
