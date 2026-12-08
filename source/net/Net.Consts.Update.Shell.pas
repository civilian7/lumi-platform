{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Net.Consts.Update.Shell;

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
  Net.Update.Packages.Forms,
  Net.Update.Packages;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCUpdatePackagesFormsItems: array[0..0] of TResStringItem;
  CSCUpdatePackagesItems: array[0..21] of TResStringItem;

procedure FillTables;
begin
  CSCUpdatePackagesFormsItems[0].Res := @SUpdatePackagesFormsInUse; CSCUpdatePackagesFormsItems[0].Name := 'SUpdatePackagesFormsInUse';
  CSCUpdatePackagesItems[0].Res := @SUpdatePackagesUnknownScreen; CSCUpdatePackagesItems[0].Name := 'SUpdatePackagesUnknownScreen';
  CSCUpdatePackagesItems[1].Res := @SUpdatePackagesNotInstalled; CSCUpdatePackagesItems[1].Name := 'SUpdatePackagesNotInstalled';
  CSCUpdatePackagesItems[2].Res := @SUpdatePackagesNeedsUpdate; CSCUpdatePackagesItems[2].Name := 'SUpdatePackagesNeedsUpdate';
  CSCUpdatePackagesItems[3].Res := @SUpdatePackagesCancelled; CSCUpdatePackagesItems[3].Name := 'SUpdatePackagesCancelled';
  CSCUpdatePackagesItems[4].Res := @SUpdatePackagesNoBpl; CSCUpdatePackagesItems[4].Name := 'SUpdatePackagesNoBpl';
  CSCUpdatePackagesItems[5].Res := @SUpdatePackagesBitness; CSCUpdatePackagesItems[5].Name := 'SUpdatePackagesBitness';
  CSCUpdatePackagesItems[6].Res := @SUpdatePackagesNotPe; CSCUpdatePackagesItems[6].Name := 'SUpdatePackagesNotPe';
  CSCUpdatePackagesItems[7].Res := @SUpdatePackagesRequires; CSCUpdatePackagesItems[7].Name := 'SUpdatePackagesRequires';
  CSCUpdatePackagesItems[8].Res := @SUpdatePackagesCore; CSCUpdatePackagesItems[8].Name := 'SUpdatePackagesCore';
  CSCUpdatePackagesItems[9].Res := @SUpdatePackagesBuild; CSCUpdatePackagesItems[9].Name := 'SUpdatePackagesBuild';
  CSCUpdatePackagesItems[10].Res := @SUpdatePackagesApi; CSCUpdatePackagesItems[10].Name := 'SUpdatePackagesApi';
  CSCUpdatePackagesItems[11].Res := @SUpdatePackagesUnsigned; CSCUpdatePackagesItems[11].Name := 'SUpdatePackagesUnsigned';
  CSCUpdatePackagesItems[12].Res := @SUpdatePackagesNotRegistered; CSCUpdatePackagesItems[12].Name := 'SUpdatePackagesNotRegistered';
  CSCUpdatePackagesItems[13].Res := @SUpdatePackagesLoadFailed; CSCUpdatePackagesItems[13].Name := 'SUpdatePackagesLoadFailed';
  CSCUpdatePackagesItems[14].Res := @SUpdatePackagesUnloadFailed; CSCUpdatePackagesItems[14].Name := 'SUpdatePackagesUnloadFailed';
  CSCUpdatePackagesItems[15].Res := @SUpdatePackagesResidue; CSCUpdatePackagesItems[15].Name := 'SUpdatePackagesResidue';
  CSCUpdatePackagesItems[16].Res := @SUpdatePackagesSignature; CSCUpdatePackagesItems[16].Name := 'SUpdatePackagesSignature';
  CSCUpdatePackagesItems[17].Res := @SUpdatePackagesOffline; CSCUpdatePackagesItems[17].Name := 'SUpdatePackagesOffline';
  CSCUpdatePackagesItems[18].Res := @SUpdatePackagesBusyDependent; CSCUpdatePackagesItems[18].Name := 'SUpdatePackagesBusyDependent';
  CSCUpdatePackagesItems[19].Res := @SUpdatePackagesStartupOnly; CSCUpdatePackagesItems[19].Name := 'SUpdatePackagesStartupOnly';
  CSCUpdatePackagesItems[20].Res := @SUpdatePackagesQuarantined; CSCUpdatePackagesItems[20].Name := 'SUpdatePackagesQuarantined';
  CSCUpdatePackagesItems[21].Res := @SUpdatePackagesInUse; CSCUpdatePackagesItems[21].Name := 'SUpdatePackagesInUse';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Net.Update.Packages.Forms', CSCUpdatePackagesFormsItems);
  SCRegisterResStrings('Net.Update.Packages', CSCUpdatePackagesItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCUpdatePackagesFormsItems);
  SCUnregisterResStrings(CSCUpdatePackagesItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
