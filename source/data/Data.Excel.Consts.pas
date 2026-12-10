{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Data.Excel.Consts;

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
  Data.Excel.Template,
  Data.Excel.XLReport.Engine,
  Data.Excel.XLReport;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCExcelTemplateItems: array[0..0] of TResStringItem;
  CSCXLReportEngineItems: array[0..4] of TResStringItem;
  CSCXLReportItems: array[0..0] of TResStringItem;

procedure FillTables;
begin
  CSCExcelTemplateItems[0].Res := @SExcelTemplateFileNotFound; CSCExcelTemplateItems[0].Name := 'SExcelTemplateFileNotFound';
  CSCXLReportEngineItems[0].Res := @SXLRTemplateOpen; CSCXLReportEngineItems[0].Name := 'SXLRTemplateOpen';
  CSCXLReportEngineItems[1].Res := @SXLRBandUnclosed; CSCXLReportEngineItems[1].Name := 'SXLRBandUnclosed';
  CSCXLReportEngineItems[2].Res := @SXLRBandMismatch; CSCXLReportEngineItems[2].Name := 'SXLRBandMismatch';
  CSCXLReportEngineItems[3].Res := @SXLRTooManyRows; CSCXLReportEngineItems[3].Name := 'SXLRTooManyRows';
  CSCXLReportEngineItems[4].Res := @SXLRSaveFailed; CSCXLReportEngineItems[4].Name := 'SXLRSaveFailed';
  CSCXLReportItems[0].Res := @SXLRJsonParse; CSCXLReportItems[0].Name := 'SXLRJsonParse';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Data.Excel.Template', CSCExcelTemplateItems);
  SCRegisterResStrings('Data.Excel.XLReport.Engine', CSCXLReportEngineItems);
  SCRegisterResStrings('Data.Excel.XLReport', CSCXLReportItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCExcelTemplateItems);
  SCUnregisterResStrings(CSCXLReportEngineItems);
  SCUnregisterResStrings(CSCXLReportItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
