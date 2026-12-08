{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Data.Excel.Consts.Xlsx;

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
  Data.Excel.Import.Xlsx;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCImportXlsxItems: array[0..5] of TResStringItem;

procedure FillTables;
begin
  CSCImportXlsxItems[0].Res := @SXlsxReadEngineLoadFailed; CSCImportXlsxItems[0].Name := 'SXlsxReadEngineLoadFailed';
  CSCImportXlsxItems[1].Res := @SXlsxOpenFailed; CSCImportXlsxItems[1].Name := 'SXlsxOpenFailed';
  CSCImportXlsxItems[2].Res := @SXlsxOpenFailedReason; CSCImportXlsxItems[2].Name := 'SXlsxOpenFailedReason';
  CSCImportXlsxItems[3].Res := @SXlsxFileNotFound; CSCImportXlsxItems[3].Name := 'SXlsxFileNotFound';
  CSCImportXlsxItems[4].Res := @SXlsxSheetNotFound; CSCImportXlsxItems[4].Name := 'SXlsxSheetNotFound';
  CSCImportXlsxItems[5].Res := @SXlsxTooManyCells; CSCImportXlsxItems[5].Name := 'SXlsxTooManyCells';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Data.Excel.Import.Xlsx', CSCImportXlsxItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCImportXlsxItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
