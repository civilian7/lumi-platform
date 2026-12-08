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
  System.Lang,
  Vcl.Image;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCImageItems: array[0..9] of TResStringItem;

procedure FillTables;
begin
  CSCImageItems[0].Res := @SImageCreateBlankUnknownFormat; CSCImageItems[0].Name := 'SImageCreateBlankUnknownFormat';
  CSCImageItems[1].Res := @SImageFromPixelsUnknownFormat; CSCImageItems[1].Name := 'SImageFromPixelsUnknownFormat';
  CSCImageItems[2].Res := @SImageNoWic; CSCImageItems[2].Name := 'SImageNoWic';
  CSCImageItems[3].Res := @SImageDecodeFailed; CSCImageItems[3].Name := 'SImageDecodeFailed';
  CSCImageItems[4].Res := @SImageEncodeFailed; CSCImageItems[4].Name := 'SImageEncodeFailed';
  CSCImageItems[5].Res := @SImageFormatNotSupported; CSCImageItems[5].Name := 'SImageFormatNotSupported';
  CSCImageItems[6].Res := @SImageEmpty; CSCImageItems[6].Name := 'SImageEmpty';
  CSCImageItems[7].Res := @SImageLocked; CSCImageItems[7].Name := 'SImageLocked';
  CSCImageItems[8].Res := @SImageBadSize; CSCImageItems[8].Name := 'SImageBadSize';
  CSCImageItems[9].Res := @SImageBadRect; CSCImageItems[9].Name := 'SImageBadRect';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.Image', CSCImageItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCImageItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
