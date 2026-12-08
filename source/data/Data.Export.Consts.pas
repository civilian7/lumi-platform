{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Data.Export.Consts;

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
  Data.Export.Manager,
  Data.Export.Xlsx;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCExportManagerItems: array[0..0] of TResStringItem;
  CSCExportXlsxItems: array[0..4] of TResStringItem;

procedure FillTables;
begin
  CSCExportManagerItems[0].Res := @SExportUnsupportedFormat; CSCExportManagerItems[0].Name := 'SExportUnsupportedFormat';
  CSCExportXlsxItems[0].Res := @SXlsxEngineLoadFailed; CSCExportXlsxItems[0].Name := 'SXlsxEngineLoadFailed';
  CSCExportXlsxItems[1].Res := @SXlsxWorkbookCreateFailed; CSCExportXlsxItems[1].Name := 'SXlsxWorkbookCreateFailed';
  CSCExportXlsxItems[2].Res := @SXlsxSheetOpenFailed; CSCExportXlsxItems[2].Name := 'SXlsxSheetOpenFailed';
  CSCExportXlsxItems[3].Res := @SXlsxSaveFailed; CSCExportXlsxItems[3].Name := 'SXlsxSaveFailed';
  CSCExportXlsxItems[4].Res := @SXlsxCellWriteFailed; CSCExportXlsxItems[4].Name := 'SXlsxCellWriteFailed';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Data.Export.Manager', CSCExportManagerItems);
  SCRegisterResStrings('Data.Export.Xlsx', CSCExportXlsxItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCExportManagerItems);
  SCUnregisterResStrings(CSCExportXlsxItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
