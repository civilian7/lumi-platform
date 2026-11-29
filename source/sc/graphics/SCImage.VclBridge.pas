unit SCImage.VclBridge;

interface

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Vcl.Graphics,

  SCImage,
  SCImage.Types;

type
  /// <summary>ISCImage 와 VCL 의 TBitmap 사이를 픽셀 복사로 옮기는 변환기.</summary>
  TSCImageBitmapBridge = class
  public
    /// ISCImage → TBitmap (BGRA8 또는 BGR8 변환 후 ScanLine 복사)
    class procedure CopyToBitmap(const ASource: ISCImage; ABitmap: TBitmap); static;

    /// 새 TBitmap 생성하여 반환 (호출자 소유)
    class function ToBitmap(const ASource: ISCImage): TBitmap; static;
  end;

implementation

class procedure TSCImageBitmapBridge.CopyToBitmap(const ASource: ISCImage; ABitmap: TBitmap);
var
  LInfo: TSCLockInfo;
  LSrcRow, LDstRow: PByte;
  LBytesPerPixel: Integer;
begin
  if (ASource = nil) or ASource.IsEmpty or (ABitmap = nil) then
  begin
    Exit;
  end;


  // BGRA8로 통일
  ASource.ConvertTo(pfBGRA8);
  ABitmap.PixelFormat := pf32bit;
  ABitmap.AlphaFormat := afDefined;
  ABitmap.SetSize(ASource.Width, ASource.Height);

  LInfo := ASource.&Lock;
  try
    LBytesPerPixel := 4;

    { 주의: 폭·Stride 는 부호 없는 타입이고 루프 변수는 Integer 라, 섞어 곱하면 컴파일러가
      양쪽을 넓히며 W1024 를 낸다. 포인터 산술이니 NativeInt 로 통일한다. }
    for var I := 0 to LInfo.Height - 1 do
    begin
      LSrcRow := LInfo.Pixels;
      Inc(LSrcRow, NativeInt(I) * NativeInt(LInfo.Stride));
      LDstRow := ABitmap.ScanLine[I];
      Move(LSrcRow^, LDstRow^, NativeInt(LInfo.Width) * NativeInt(LBytesPerPixel));
    end;
  finally
    ASource.Unlock;
  end;
end;

class function TSCImageBitmapBridge.ToBitmap(const ASource: ISCImage): TBitmap;
begin
  Result := TBitmap.Create;
  try
    CopyToBitmap(ASource, Result);
  except
    Result.Free;
    raise;
  end;
end;

end.
