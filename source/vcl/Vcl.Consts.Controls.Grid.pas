{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Vcl.Consts.Controls.Grid;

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
  Vcl.Grid,
  Vcl.GridCommands,
  Vcl.GridFilterBuilder,
  Vcl.TreeList;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCGridItems: array[0..12] of TResStringItem;
  CSCGridCommandsItems: array[0..33] of TResStringItem;
  CSCGridFilterBuilderItems: array[0..2] of TResStringItem;
  CSCTreeListItems: array[0..4] of TResStringItem;

procedure FillTables;
begin
  CSCGridItems[0].Res := @SGridImageFilter; CSCGridItems[0].Name := 'SGridImageFilter';
  CSCGridItems[1].Res := @SGridFilterRebuildFormat; CSCGridItems[1].Name := 'SGridFilterRebuildFormat';
  CSCGridItems[2].Res := @SGridFilterTreeRootNotGroup; CSCGridItems[2].Name := 'SGridFilterTreeRootNotGroup';
  CSCGridItems[3].Res := @SGridLookupKeyFieldNotFoundFormat; CSCGridItems[3].Name := 'SGridLookupKeyFieldNotFoundFormat';
  CSCGridItems[4].Res := @SGridLookupDisplayFieldFallbackFormat; CSCGridItems[4].Name := 'SGridLookupDisplayFieldFallbackFormat';
  CSCGridItems[5].Res := @SGridLookupListTruncatedFormat; CSCGridItems[5].Name := 'SGridLookupListTruncatedFormat';
  CSCGridItems[6].Res := @SGridLookupListEmptyFormat; CSCGridItems[6].Name := 'SGridLookupListEmptyFormat';
  CSCGridItems[7].Res := @SGridLookupListStoppedFormat; CSCGridItems[7].Name := 'SGridLookupListStoppedFormat';
  CSCGridItems[8].Res := @SGridPasteCellsChangedFormat; CSCGridItems[8].Name := 'SGridPasteCellsChangedFormat';
  CSCGridItems[9].Res := @SGridFilterCommitFormat; CSCGridItems[9].Name := 'SGridFilterCommitFormat';
  CSCGridItems[10].Res := @SGridFilterInputFormat; CSCGridItems[10].Name := 'SGridFilterInputFormat';
  CSCGridItems[11].Res := @SGridColorCountMismatch; CSCGridItems[11].Name := 'SGridColorCountMismatch';
  CSCGridItems[12].Res := @SGridPasteOverflowDroppedFormat; CSCGridItems[12].Name := 'SGridPasteOverflowDroppedFormat';
  CSCGridCommandsItems[0].Res := @SGridCmdFind; CSCGridCommandsItems[0].Name := 'SGridCmdFind';
  CSCGridCommandsItems[1].Res := @SGridCmdFilterRow; CSCGridCommandsItems[1].Name := 'SGridCmdFilterRow';
  CSCGridCommandsItems[2].Res := @SGridCmdFilterPanel; CSCGridCommandsItems[2].Name := 'SGridCmdFilterPanel';
  CSCGridCommandsItems[3].Res := @SGridCmdFooter; CSCGridCommandsItems[3].Name := 'SGridCmdFooter';
  CSCGridCommandsItems[4].Res := @SGridCmdClearFilter; CSCGridCommandsItems[4].Name := 'SGridCmdClearFilter';
  CSCGridCommandsItems[5].Res := @SGridCmdCopy; CSCGridCommandsItems[5].Name := 'SGridCmdCopy';
  CSCGridCommandsItems[6].Res := @SGridCmdPaste; CSCGridCommandsItems[6].Name := 'SGridCmdPaste';
  CSCGridCommandsItems[7].Res := @SGridCmdUndo; CSCGridCommandsItems[7].Name := 'SGridCmdUndo';
  CSCGridCommandsItems[8].Res := @SGridCmdRedo; CSCGridCommandsItems[8].Name := 'SGridCmdRedo';
  CSCGridCommandsItems[9].Res := @SGridCmdAddRow; CSCGridCommandsItems[9].Name := 'SGridCmdAddRow';
  CSCGridCommandsItems[10].Res := @SGridCmdDeleteRow; CSCGridCommandsItems[10].Name := 'SGridCmdDeleteRow';
  CSCGridCommandsItems[11].Res := @SGridCmdSelectAll; CSCGridCommandsItems[11].Name := 'SGridCmdSelectAll';
  CSCGridCommandsItems[12].Res := @SGridCmdRefresh; CSCGridCommandsItems[12].Name := 'SGridCmdRefresh';
  CSCGridCommandsItems[13].Res := @SGridCmdExpandAll; CSCGridCommandsItems[13].Name := 'SGridCmdExpandAll';
  CSCGridCommandsItems[14].Res := @SGridCmdCollapseAll; CSCGridCommandsItems[14].Name := 'SGridCmdCollapseAll';
  CSCGridCommandsItems[15].Res := @SGridCmdClearGroup; CSCGridCommandsItems[15].Name := 'SGridCmdClearGroup';
  CSCGridCommandsItems[16].Res := @SGridCmdSaveLayout; CSCGridCommandsItems[16].Name := 'SGridCmdSaveLayout';
  CSCGridCommandsItems[17].Res := @SGridCmdLoadLayout; CSCGridCommandsItems[17].Name := 'SGridCmdLoadLayout';
  CSCGridCommandsItems[18].Res := @SGridCmdAutoFit; CSCGridCommandsItems[18].Name := 'SGridCmdAutoFit';
  CSCGridCommandsItems[19].Res := @SGridCmdExportCsv; CSCGridCommandsItems[19].Name := 'SGridCmdExportCsv';
  CSCGridCommandsItems[20].Res := @SGridCmdExportHtml; CSCGridCommandsItems[20].Name := 'SGridCmdExportHtml';
  CSCGridCommandsItems[21].Res := @SGridCmdExportXlsx; CSCGridCommandsItems[21].Name := 'SGridCmdExportXlsx';
  CSCGridCommandsItems[22].Res := @SGridCmdPrint; CSCGridCommandsItems[22].Name := 'SGridCmdPrint';
  CSCGridCommandsItems[23].Res := @SGridCmdImportXlsx; CSCGridCommandsItems[23].Name := 'SGridCmdImportXlsx';
  CSCGridCommandsItems[24].Res := @SGridCmdMoveRowUp; CSCGridCommandsItems[24].Name := 'SGridCmdMoveRowUp';
  CSCGridCommandsItems[25].Res := @SGridCmdMoveRowDown; CSCGridCommandsItems[25].Name := 'SGridCmdMoveRowDown';
  CSCGridCommandsItems[26].Res := @SGridCmdMoveRowFirst; CSCGridCommandsItems[26].Name := 'SGridCmdMoveRowFirst';
  CSCGridCommandsItems[27].Res := @SGridCmdMoveRowLast; CSCGridCommandsItems[27].Name := 'SGridCmdMoveRowLast';
  CSCGridCommandsItems[28].Res := @SGridCmdExportGroup; CSCGridCommandsItems[28].Name := 'SGridCmdExportGroup';
  CSCGridCommandsItems[29].Res := @SGridExportFilterCsv; CSCGridCommandsItems[29].Name := 'SGridExportFilterCsv';
  CSCGridCommandsItems[30].Res := @SGridExportFilterHtml; CSCGridCommandsItems[30].Name := 'SGridExportFilterHtml';
  CSCGridCommandsItems[31].Res := @SGridExportFilterXlsx; CSCGridCommandsItems[31].Name := 'SGridExportFilterXlsx';
  CSCGridCommandsItems[32].Res := @SGridImportConfirm; CSCGridCommandsItems[32].Name := 'SGridImportConfirm';
  CSCGridCommandsItems[33].Res := @SGridLayoutFilter; CSCGridCommandsItems[33].Name := 'SGridLayoutFilter';
  CSCGridFilterBuilderItems[0].Res := @SGridFilterBuilderTreeNotObject; CSCGridFilterBuilderItems[0].Name := 'SGridFilterBuilderTreeNotObject';
  CSCGridFilterBuilderItems[1].Res := @SGridFilterBuilderTreeNoKind; CSCGridFilterBuilderItems[1].Name := 'SGridFilterBuilderTreeNoKind';
  CSCGridFilterBuilderItems[2].Res := @SGridFilterBuilderTreeParseFailedFormat; CSCGridFilterBuilderItems[2].Name := 'SGridFilterBuilderTreeParseFailedFormat';
  CSCTreeListItems[0].Res := @STreeListJsonNodeEmpty; CSCTreeListItems[0].Name := 'STreeListJsonNodeEmpty';
  CSCTreeListItems[1].Res := @STreeListJsonParseFailed; CSCTreeListItems[1].Name := 'STreeListJsonParseFailed';
  CSCTreeListItems[2].Res := @STreeListJsonParseFailedGeneric; CSCTreeListItems[2].Name := 'STreeListJsonParseFailedGeneric';
  CSCTreeListItems[3].Res := @STreeListJsonRootNotArray; CSCTreeListItems[3].Name := 'STreeListJsonRootNotArray';
  CSCTreeListItems[4].Res := @STreeListJsonFileNotFound; CSCTreeListItems[4].Name := 'STreeListJsonFileNotFound';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.Grid', CSCGridItems);
  SCRegisterResStrings('Vcl.GridCommands', CSCGridCommandsItems);
  SCRegisterResStrings('Vcl.GridFilterBuilder', CSCGridFilterBuilderItems);
  SCRegisterResStrings('Vcl.TreeList', CSCTreeListItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCGridItems);
  SCUnregisterResStrings(CSCGridCommandsItems);
  SCUnregisterResStrings(CSCGridFilterBuilderItems);
  SCUnregisterResStrings(CSCTreeListItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
