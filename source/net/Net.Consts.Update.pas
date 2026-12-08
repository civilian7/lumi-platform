{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Net.Consts.Update;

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
  Net.Update.Manifest;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCUpdateManifestItems: array[0..9] of TResStringItem;

procedure FillTables;
begin
  CSCUpdateManifestItems[0].Res := @SUpdateManifestText1; CSCUpdateManifestItems[0].Name := 'SUpdateManifestText1';
  CSCUpdateManifestItems[1].Res := @SUpdateManifestText2; CSCUpdateManifestItems[1].Name := 'SUpdateManifestText2';
  CSCUpdateManifestItems[2].Res := @SUpdateManifestText3; CSCUpdateManifestItems[2].Name := 'SUpdateManifestText3';
  CSCUpdateManifestItems[3].Res := @SUpdateManifestText4; CSCUpdateManifestItems[3].Name := 'SUpdateManifestText4';
  CSCUpdateManifestItems[4].Res := @SUpdateManifestText5; CSCUpdateManifestItems[4].Name := 'SUpdateManifestText5';
  CSCUpdateManifestItems[5].Res := @SUpdateManifestText6; CSCUpdateManifestItems[5].Name := 'SUpdateManifestText6';
  CSCUpdateManifestItems[6].Res := @SUpdateManifestText7; CSCUpdateManifestItems[6].Name := 'SUpdateManifestText7';
  CSCUpdateManifestItems[7].Res := @SUpdateManifestText8; CSCUpdateManifestItems[7].Name := 'SUpdateManifestText8';
  CSCUpdateManifestItems[8].Res := @SUpdateManifestText9; CSCUpdateManifestItems[8].Name := 'SUpdateManifestText9';
  CSCUpdateManifestItems[9].Res := @SUpdateManifestError; CSCUpdateManifestItems[9].Name := 'SUpdateManifestError';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Net.Update.Manifest', CSCUpdateManifestItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCUpdateManifestItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
