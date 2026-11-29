unit SCImage.VclBridge.Registrar;

(*
  TPicture.RegisterFileFormat 자동 등록
  uses 절에 추가하기만 하면 TImage.Picture.LoadFromFile이 SCImage 디코딩 사용
*)

interface

implementation

uses
  System.Classes,
  Vcl.Graphics,
  SCImage.VclBridge.Graphic;

procedure RegisterAll;
begin
  // 표준 포맷
  TPicture.RegisterFileFormat('jpg',  'JPEG Image (SCImage)',  TSCImageGraphic);
  TPicture.RegisterFileFormat('jpeg', 'JPEG Image (SCImage)',  TSCImageGraphic);
  TPicture.RegisterFileFormat('png',  'PNG Image (SCImage)',   TSCImageGraphic);
  TPicture.RegisterFileFormat('tga',  'TGA Image (SCImage)',   TSCImageGraphic);
  TPicture.RegisterFileFormat('gif',  'GIF Image (SCImage)',   TSCImageGraphic);

  // v0.8+ 추가 포맷
  TPicture.RegisterFileFormat('webp', 'WebP Image',            TSCImageGraphic);
  TPicture.RegisterFileFormat('tif',  'TIFF Image',            TSCImageGraphic);
  TPicture.RegisterFileFormat('tiff', 'TIFF Image',            TSCImageGraphic);
  TPicture.RegisterFileFormat('avif', 'AVIF Image',            TSCImageGraphic);

  { 주의: <b>'bmp' 는 등록하지 않는다</b> — VCL 의 기본이 <c>TBitmap</c> 이라 <c>Picture.LoadFromFile</c> 뒤
    <c>Picture.Bitmap.Canvas</c> 로 그리는 흔한 코드가 있다. 여기서 가져가면 <c>Picture.Bitmap</c> 이 형식을 바꾸며
    그림을 버리고 빈 비트맵을 돌려준다(이 유닛을 링크한 것만으로 그림이 사라진다). }

  { 주의: <b>'svg' 를 여기서 등록하지 않는다.</b> <c>SCSvgGraphic</c>(FBControls)이 같은
    확장자를 등록해 <b>둘이 겹쳐 있었다</b> — VCL 의 <c>FindExt</c> 는 뒤에서부터 찾으므로
    <u>나중에 초기화된 쪽이 이긴다</u>. FBControls 가 FBGraphics 를 requires 하니 지금은
    <c>TSCSvgGraphic</c> 이 이기고 있지만, 그것은 <b>패키지 의존 순서가 우연히 그런 것</b>이지
    누가 정한 것이 아니었다 — uses 차례가 달라지는 앱에서는 뒤집힐 수 있었다.
    SVG 는 전용 렌더러(ThorVG)를 가진 <c>TSCSvgGraphic</c> 이 맡는 것이 맞으므로,
    <b>지금 동작을 그대로 두되 그것을 명시로</b> 바꾼다. }

  System.Classes.RegisterClass(TSCImageGraphic);
end;

procedure UnregisterAll;
begin
  TPicture.UnregisterGraphicClass(TSCImageGraphic);
  System.Classes.UnRegisterClass(TSCImageGraphic);
end;

initialization
  RegisterAll;

finalization
  UnregisterAll;

end.
