{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Vcl.Consts.Graphics;

interface

/// <summary>이 유닛의 resourcestring 을 번역 등록표에 올린다. initialization 이 스스로 부르며, 다시 불러도 안전하다.</summary>
procedure Register;
/// <summary>등록표에서 이 유닛의 항목을 내린다. finalization 이 스스로 부른다.</summary>
/// <remarks>주의: 등록표의 키가 주소 자체라, 이 유닛이 담긴 BPL 이 언로드된 뒤에도 항목이 남으면
/// 같은 주소를 쓰는 다른 모듈의 문자열이 엉뚱한 키로 해석된다.</remarks>
procedure Unregister;

implementation

{$REGION 'uses'}
uses
  Vcl.Lang,
  Vcl.Image.Bitmap32,
  Vcl.Image;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCImageBitmap32Items: array[0..1] of TResStringItem;
  CSCImageItems: array[0..1] of TResStringItem;

procedure FillTables;
begin
  CSCImageBitmap32Items[0].Res := @SBitmap32LoadFromFileFailed; CSCImageBitmap32Items[0].Name := 'SBitmap32LoadFromFileFailed';
  CSCImageBitmap32Items[1].Res := @SBitmap32SaveToFileFailed; CSCImageBitmap32Items[1].Name := 'SBitmap32SaveToFileFailed';
  CSCImageItems[0].Res := @SImageCreateBlankUnknownFormat; CSCImageItems[0].Name := 'SImageCreateBlankUnknownFormat';
  CSCImageItems[1].Res := @SImageFromPixelsUnknownFormat; CSCImageItems[1].Name := 'SImageFromPixelsUnknownFormat';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.Image.Bitmap32', CSCImageBitmap32Items);
  SCRegisterResStrings('Vcl.Image', CSCImageItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCImageBitmap32Items);
  SCUnregisterResStrings(CSCImageItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
