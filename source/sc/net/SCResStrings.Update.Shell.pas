{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Update.Shell;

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
  SCLang,
  SCUpdate.Packages.Forms,
  SCUpdate.Packages;
{$ENDREGION}

const
  CSCUpdatePackagesFormsItems: array[0..0] of TSCResStringItem = (
    (Res: @SUpdatePackagesFormsInUse; Name: 'SUpdatePackagesFormsInUse')
  );
  CSCUpdatePackagesItems: array[0..21] of TSCResStringItem = (
    (Res: @SUpdatePackagesUnknownScreen; Name: 'SUpdatePackagesUnknownScreen'),
    (Res: @SUpdatePackagesNotInstalled; Name: 'SUpdatePackagesNotInstalled'),
    (Res: @SUpdatePackagesNeedsUpdate; Name: 'SUpdatePackagesNeedsUpdate'),
    (Res: @SUpdatePackagesCancelled; Name: 'SUpdatePackagesCancelled'),
    (Res: @SUpdatePackagesNoBpl; Name: 'SUpdatePackagesNoBpl'),
    (Res: @SUpdatePackagesBitness; Name: 'SUpdatePackagesBitness'),
    (Res: @SUpdatePackagesNotPe; Name: 'SUpdatePackagesNotPe'),
    (Res: @SUpdatePackagesRequires; Name: 'SUpdatePackagesRequires'),
    (Res: @SUpdatePackagesCore; Name: 'SUpdatePackagesCore'),
    (Res: @SUpdatePackagesBuild; Name: 'SUpdatePackagesBuild'),
    (Res: @SUpdatePackagesApi; Name: 'SUpdatePackagesApi'),
    (Res: @SUpdatePackagesUnsigned; Name: 'SUpdatePackagesUnsigned'),
    (Res: @SUpdatePackagesNotRegistered; Name: 'SUpdatePackagesNotRegistered'),
    (Res: @SUpdatePackagesLoadFailed; Name: 'SUpdatePackagesLoadFailed'),
    (Res: @SUpdatePackagesUnloadFailed; Name: 'SUpdatePackagesUnloadFailed'),
    (Res: @SUpdatePackagesResidue; Name: 'SUpdatePackagesResidue'),
    (Res: @SUpdatePackagesSignature; Name: 'SUpdatePackagesSignature'),
    (Res: @SUpdatePackagesOffline; Name: 'SUpdatePackagesOffline'),
    (Res: @SUpdatePackagesBusyDependent; Name: 'SUpdatePackagesBusyDependent'),
    (Res: @SUpdatePackagesStartupOnly; Name: 'SUpdatePackagesStartupOnly'),
    (Res: @SUpdatePackagesQuarantined; Name: 'SUpdatePackagesQuarantined'),
    (Res: @SUpdatePackagesInUse; Name: 'SUpdatePackagesInUse')
  );

procedure Register;
begin
  SCRegisterResStrings('SCUpdate.Packages.Forms', CSCUpdatePackagesFormsItems);
  SCRegisterResStrings('SCUpdate.Packages', CSCUpdatePackagesItems);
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
