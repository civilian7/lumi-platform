{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Controls.Grid;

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
  SCGrid,
  SCGridCommands,
  SCGridFilterBuilder,
  SCTreeList;
{$ENDREGION}

const
  CSCGridItems: array[0..12] of TSCResStringItem = (
    (Res: @SGridImageFilter; Name: 'SGridImageFilter'),
    (Res: @SGridFilterRebuildFormat; Name: 'SGridFilterRebuildFormat'),
    (Res: @SGridFilterTreeRootNotGroup; Name: 'SGridFilterTreeRootNotGroup'),
    (Res: @SGridLookupKeyFieldNotFoundFormat; Name: 'SGridLookupKeyFieldNotFoundFormat'),
    (Res: @SGridLookupDisplayFieldFallbackFormat; Name: 'SGridLookupDisplayFieldFallbackFormat'),
    (Res: @SGridLookupListTruncatedFormat; Name: 'SGridLookupListTruncatedFormat'),
    (Res: @SGridLookupListEmptyFormat; Name: 'SGridLookupListEmptyFormat'),
    (Res: @SGridLookupListStoppedFormat; Name: 'SGridLookupListStoppedFormat'),
    (Res: @SGridPasteCellsChangedFormat; Name: 'SGridPasteCellsChangedFormat'),
    (Res: @SGridFilterCommitFormat; Name: 'SGridFilterCommitFormat'),
    (Res: @SGridFilterInputFormat; Name: 'SGridFilterInputFormat'),
    (Res: @SGridColorCountMismatch; Name: 'SGridColorCountMismatch'),
    (Res: @SGridPasteOverflowDroppedFormat; Name: 'SGridPasteOverflowDroppedFormat')
  );
  CSCGridCommandsItems: array[0..33] of TSCResStringItem = (
    (Res: @SGridCmdFind; Name: 'SGridCmdFind'),
    (Res: @SGridCmdFilterRow; Name: 'SGridCmdFilterRow'),
    (Res: @SGridCmdFilterPanel; Name: 'SGridCmdFilterPanel'),
    (Res: @SGridCmdFooter; Name: 'SGridCmdFooter'),
    (Res: @SGridCmdClearFilter; Name: 'SGridCmdClearFilter'),
    (Res: @SGridCmdCopy; Name: 'SGridCmdCopy'),
    (Res: @SGridCmdPaste; Name: 'SGridCmdPaste'),
    (Res: @SGridCmdUndo; Name: 'SGridCmdUndo'),
    (Res: @SGridCmdRedo; Name: 'SGridCmdRedo'),
    (Res: @SGridCmdAddRow; Name: 'SGridCmdAddRow'),
    (Res: @SGridCmdDeleteRow; Name: 'SGridCmdDeleteRow'),
    (Res: @SGridCmdSelectAll; Name: 'SGridCmdSelectAll'),
    (Res: @SGridCmdRefresh; Name: 'SGridCmdRefresh'),
    (Res: @SGridCmdExpandAll; Name: 'SGridCmdExpandAll'),
    (Res: @SGridCmdCollapseAll; Name: 'SGridCmdCollapseAll'),
    (Res: @SGridCmdClearGroup; Name: 'SGridCmdClearGroup'),
    (Res: @SGridCmdSaveLayout; Name: 'SGridCmdSaveLayout'),
    (Res: @SGridCmdLoadLayout; Name: 'SGridCmdLoadLayout'),
    (Res: @SGridCmdAutoFit; Name: 'SGridCmdAutoFit'),
    (Res: @SGridCmdExportCsv; Name: 'SGridCmdExportCsv'),
    (Res: @SGridCmdExportHtml; Name: 'SGridCmdExportHtml'),
    (Res: @SGridCmdExportXlsx; Name: 'SGridCmdExportXlsx'),
    (Res: @SGridCmdPrint; Name: 'SGridCmdPrint'),
    (Res: @SGridCmdImportXlsx; Name: 'SGridCmdImportXlsx'),
    (Res: @SGridCmdMoveRowUp; Name: 'SGridCmdMoveRowUp'),
    (Res: @SGridCmdMoveRowDown; Name: 'SGridCmdMoveRowDown'),
    (Res: @SGridCmdMoveRowFirst; Name: 'SGridCmdMoveRowFirst'),
    (Res: @SGridCmdMoveRowLast; Name: 'SGridCmdMoveRowLast'),
    (Res: @SGridCmdExportGroup; Name: 'SGridCmdExportGroup'),
    (Res: @SGridExportFilterCsv; Name: 'SGridExportFilterCsv'),
    (Res: @SGridExportFilterHtml; Name: 'SGridExportFilterHtml'),
    (Res: @SGridExportFilterXlsx; Name: 'SGridExportFilterXlsx'),
    (Res: @SGridImportConfirm; Name: 'SGridImportConfirm'),
    (Res: @SGridLayoutFilter; Name: 'SGridLayoutFilter')
  );
  CSCGridFilterBuilderItems: array[0..2] of TSCResStringItem = (
    (Res: @SGridFilterBuilderTreeNotObject; Name: 'SGridFilterBuilderTreeNotObject'),
    (Res: @SGridFilterBuilderTreeNoKind; Name: 'SGridFilterBuilderTreeNoKind'),
    (Res: @SGridFilterBuilderTreeParseFailedFormat; Name: 'SGridFilterBuilderTreeParseFailedFormat')
  );
  CSCTreeListItems: array[0..4] of TSCResStringItem = (
    (Res: @STreeListJsonNodeEmpty; Name: 'STreeListJsonNodeEmpty'),
    (Res: @STreeListJsonParseFailed; Name: 'STreeListJsonParseFailed'),
    (Res: @STreeListJsonParseFailedGeneric; Name: 'STreeListJsonParseFailedGeneric'),
    (Res: @STreeListJsonRootNotArray; Name: 'STreeListJsonRootNotArray'),
    (Res: @STreeListJsonFileNotFound; Name: 'STreeListJsonFileNotFound')
  );

procedure Register;
begin
  SCRegisterResStrings('SCGrid', CSCGridItems);
  SCRegisterResStrings('SCGridCommands', CSCGridCommandsItems);
  SCRegisterResStrings('SCGridFilterBuilder', CSCGridFilterBuilderItems);
  SCRegisterResStrings('SCTreeList', CSCTreeListItems);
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
