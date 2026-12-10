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
  Data.Excel.Import.Xlsx,
  Data.Excel.Xlsx.Book,
  Data.Excel.Xlsx.Xml;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCImportXlsxItems: array[0..4] of TResStringItem;
  CSCXlsxBookItems: array[0..7] of TResStringItem;
  CSCXlsxXmlItems: array[0..0] of TResStringItem;

procedure FillTables;
begin
  CSCImportXlsxItems[0].Res := @SXlsxOpenFailed; CSCImportXlsxItems[0].Name := 'SXlsxOpenFailed';
  CSCImportXlsxItems[1].Res := @SXlsxOpenFailedReason; CSCImportXlsxItems[1].Name := 'SXlsxOpenFailedReason';
  CSCImportXlsxItems[2].Res := @SXlsxFileNotFound; CSCImportXlsxItems[2].Name := 'SXlsxFileNotFound';
  CSCImportXlsxItems[3].Res := @SXlsxSheetNotFound; CSCImportXlsxItems[3].Name := 'SXlsxSheetNotFound';
  CSCImportXlsxItems[4].Res := @SXlsxTooManyCells; CSCImportXlsxItems[4].Name := 'SXlsxTooManyCells';
  CSCXlsxBookItems[0].Res := @SXlsxPartMissing; CSCXlsxBookItems[0].Name := 'SXlsxPartMissing';
  CSCXlsxBookItems[1].Res := @SXlsxNotWorksheet; CSCXlsxBookItems[1].Name := 'SXlsxNotWorksheet';
  CSCXlsxBookItems[2].Res := @SXlsxSheetNameInvalid; CSCXlsxBookItems[2].Name := 'SXlsxSheetNameInvalid';
  CSCXlsxBookItems[3].Res := @SXlsxSheetNameTaken; CSCXlsxBookItems[3].Name := 'SXlsxSheetNameTaken';
  CSCXlsxBookItems[4].Res := @SXlsxSheetMissing; CSCXlsxBookItems[4].Name := 'SXlsxSheetMissing';
  CSCXlsxBookItems[5].Res := @SXlsxLastSheet; CSCXlsxBookItems[5].Name := 'SXlsxLastSheet';
  CSCXlsxBookItems[6].Res := @SXlsxStructureReadOnly; CSCXlsxBookItems[6].Name := 'SXlsxStructureReadOnly';
  CSCXlsxBookItems[7].Res := @SXlsxBadCellRef; CSCXlsxBookItems[7].Name := 'SXlsxBadCellRef';
  CSCXlsxXmlItems[0].Res := @SXmlBroken; CSCXlsxXmlItems[0].Name := 'SXmlBroken';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Data.Excel.Import.Xlsx', CSCImportXlsxItems);
  SCRegisterResStrings('Data.Excel.Xlsx.Book', CSCXlsxBookItems);
  SCRegisterResStrings('Data.Excel.Xlsx.Xml', CSCXlsxXmlItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCImportXlsxItems);
  SCUnregisterResStrings(CSCXlsxBookItems);
  SCUnregisterResStrings(CSCXlsxXmlItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
