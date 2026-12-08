{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Vcl.Consts.Controls;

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
  Vcl.Animate,
  Vcl.Bar,
  Vcl.BarBase,
  Vcl.Controls,
  Vcl.ButtonEdit,
  Vcl.Buttons,
  Vcl.ColorPicker,
  Vcl.CommandManager,
  Vcl.Commands,
  Vcl.Direct2D,
  Vcl.DateTimePicker,
  Vcl.DialogFooter,
  Vcl.EditMenu,
  Vcl.FontDialog,
  Vcl.Forms,
  Vcl.GhostWindow,
  Vcl.Help.Doc,
  Vcl.ImageBox,
  Vcl.Labels,
  Vcl.Manual,
  Vcl.Mermaid,
  Vcl.MonthCalendar,
  Vcl.Printers,
  Vcl.PrintExport,
  Vcl.PrintPreview,
  Vcl.RaTeX,
  Vcl.WinXCtrls,
  Vcl.SearchSuggest,
  Vcl.ShellLogin.Caption,
  Vcl.ShellLogin,
  Vcl.StatusBar,
  Vcl.Style,
  Vcl.TableSizePicker,
  Vcl.Themes;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCAnimateItems: array[0..3] of TResStringItem;
  CSCBarItems: array[0..0] of TResStringItem;
  CSCBarBaseItems: array[0..0] of TResStringItem;
  CSCBaseItems: array[0..5] of TResStringItem;
  CSCButtonEditItems: array[0..0] of TResStringItem;
  CSCButtonsItems: array[0..15] of TResStringItem;
  CSCColorPickerItems: array[0..2] of TResStringItem;
  CSCCommandItems: array[0..3] of TResStringItem;
  CSCCommandsItems: array[0..1] of TResStringItem;
  CSCD2DBitmapItems: array[0..11] of TResStringItem;
  CSCD2DHwndItems: array[0..1] of TResStringItem;
  CSCDateTimePickerItems: array[0..5] of TResStringItem;
  CSCDialogFooterItems: array[0..3] of TResStringItem;
  CSCDirect2DItems: array[0..40] of TResStringItem;
  CSCEditMenuItems: array[0..5] of TResStringItem;
  CSCFontDialogItems: array[0..0] of TResStringItem;
  CSCFormItems: array[0..3] of TResStringItem;
  CSCGhostWindowItems: array[0..2] of TResStringItem;
  CSCHelpDocItems: array[0..8] of TResStringItem;
  CSCImageBoxItems: array[0..6] of TResStringItem;
  CSCLabelsItems: array[0..0] of TResStringItem;
  CSCManualItems: array[0..5] of TResStringItem;
  CSCMermaidItems: array[0..3] of TResStringItem;
  CSCMonthCalendarItems: array[0..13] of TResStringItem;
  CSCPrintItems: array[0..5] of TResStringItem;
  CSCPrintExportItems: array[0..3] of TResStringItem;
  CSCPrintPreviewItems: array[0..2] of TResStringItem;
  CSCRaTeXItems: array[0..3] of TResStringItem;
  CSCSearchBoxItems: array[0..1] of TResStringItem;
  CSCSearchSuggestItems: array[0..0] of TResStringItem;
  CSCShellLoginCaptionItems: array[0..3] of TResStringItem;
  CSCShellLoginItems: array[0..7] of TResStringItem;
  CSCStatusBarItems: array[0..1] of TResStringItem;
  CSCStyleItems: array[0..24] of TResStringItem;
  CSCTableSizePickerItems: array[0..2] of TResStringItem;
  CSCThemeItems: array[0..125] of TResStringItem;

procedure FillTables;
begin
  CSCAnimateItems[0].Res := @SAnimPropIntNotFound; CSCAnimateItems[0].Name := 'SAnimPropIntNotFound';
  CSCAnimateItems[1].Res := @SAnimPropByteNotFound; CSCAnimateItems[1].Name := 'SAnimPropByteNotFound';
  CSCAnimateItems[2].Res := @SAnimPropColorNotFound; CSCAnimateItems[2].Name := 'SAnimPropColorNotFound';
  CSCAnimateItems[3].Res := @SAnimPropFloatNotFound; CSCAnimateItems[3].Name := 'SAnimPropFloatNotFound';
  CSCBarItems[0].Res := @SBarCommandNotFoundMenuItemSkippedFormat; CSCBarItems[0].Name := 'SBarCommandNotFoundMenuItemSkippedFormat';
  CSCBarBaseItems[0].Res := @SBarBaseCommandNotFoundClickIgnoredFormat; CSCBarBaseItems[0].Name := 'SBarBaseCommandNotFoundClickIgnoredFormat';
  CSCBaseItems[0].Res := @SBaseContextMenuUnsupportedFormat; CSCBaseItems[0].Name := 'SBaseContextMenuUnsupportedFormat';
  CSCBaseItems[1].Res := @SBaseDesign_Front; CSCBaseItems[1].Name := 'SBaseDesign_Front';
  CSCBaseItems[2].Res := @SBaseDesign_Back; CSCBaseItems[2].Name := 'SBaseDesign_Back';
  CSCBaseItems[3].Res := @SBaseDesign_Delete; CSCBaseItems[3].Name := 'SBaseDesign_Delete';
  CSCBaseItems[4].Res := @SBaseDesign_Edit; CSCBaseItems[4].Name := 'SBaseDesign_Edit';
  CSCBaseItems[5].Res := @SBaseDisplayTextNotAcceptedFormat; CSCBaseItems[5].Name := 'SBaseDisplayTextNotAcceptedFormat';
  CSCButtonEditItems[0].Res := @SButtonEditPasswordSyncAssumptionViolated; CSCButtonEditItems[0].Name := 'SButtonEditPasswordSyncAssumptionViolated';
  CSCButtonsItems[0].Res := @SButtonKindOkDefault; CSCButtonsItems[0].Name := 'SButtonKindOkDefault';
  CSCButtonsItems[1].Res := @SButtonKindCancelDefault; CSCButtonsItems[1].Name := 'SButtonKindCancelDefault';
  CSCButtonsItems[2].Res := @SButtonKindYesDefault; CSCButtonsItems[2].Name := 'SButtonKindYesDefault';
  CSCButtonsItems[3].Res := @SButtonKindNoDefault; CSCButtonsItems[3].Name := 'SButtonKindNoDefault';
  CSCButtonsItems[4].Res := @SButtonKindCloseDefault; CSCButtonsItems[4].Name := 'SButtonKindCloseDefault';
  CSCButtonsItems[5].Res := @SButtonKindSaveDefault; CSCButtonsItems[5].Name := 'SButtonKindSaveDefault';
  CSCButtonsItems[6].Res := @SButtonKindDeleteDefault; CSCButtonsItems[6].Name := 'SButtonKindDeleteDefault';
  CSCButtonsItems[7].Res := @SButtonKindAddDefault; CSCButtonsItems[7].Name := 'SButtonKindAddDefault';
  CSCButtonsItems[8].Res := @SButtonKindEditDefault; CSCButtonsItems[8].Name := 'SButtonKindEditDefault';
  CSCButtonsItems[9].Res := @SButtonKindApplyDefault; CSCButtonsItems[9].Name := 'SButtonKindApplyDefault';
  CSCButtonsItems[10].Res := @SButtonKindRefreshDefault; CSCButtonsItems[10].Name := 'SButtonKindRefreshDefault';
  CSCButtonsItems[11].Res := @SButtonKindExportDefault; CSCButtonsItems[11].Name := 'SButtonKindExportDefault';
  CSCButtonsItems[12].Res := @SButtonKindSearchDefault; CSCButtonsItems[12].Name := 'SButtonKindSearchDefault';
  CSCButtonsItems[13].Res := @SButtonKindCopyDefault; CSCButtonsItems[13].Name := 'SButtonKindCopyDefault';
  CSCButtonsItems[14].Res := @SButtonKindSettingsDefault; CSCButtonsItems[14].Name := 'SButtonKindSettingsDefault';
  CSCButtonsItems[15].Res := @SButtonKindHelpDefault; CSCButtonsItems[15].Name := 'SButtonKindHelpDefault';
  CSCColorPickerItems[0].Res := @SColorPickerUIAHueSaturationName; CSCColorPickerItems[0].Name := 'SColorPickerUIAHueSaturationName';
  CSCColorPickerItems[1].Res := @SColorPickerUIAHueSaturationValueFormat; CSCColorPickerItems[1].Name := 'SColorPickerUIAHueSaturationValueFormat';
  CSCColorPickerItems[2].Res := @SColorPickerUIABrightnessName; CSCColorPickerItems[2].Name := 'SColorPickerUIABrightnessName';
  CSCCommandItems[0].Res := @SCommandUnregisteredCommandFormat; CSCCommandItems[0].Name := 'SCommandUnregisteredCommandFormat';
  CSCCommandItems[1].Res := @SCommandAddDuplicateIgnoredFormat; CSCCommandItems[1].Name := 'SCommandAddDuplicateIgnoredFormat';
  CSCCommandItems[2].Res := @SCommandShortcutConflictFormat; CSCCommandItems[2].Name := 'SCommandShortcutConflictFormat';
  CSCCommandItems[3].Res := @SCommandSecondaryShortcutUnresolvedFormat; CSCCommandItems[3].Name := 'SCommandSecondaryShortcutUnresolvedFormat';
  CSCCommandsItems[0].Res := @SCommandAsyncOnDisposedFailedFormat; CSCCommandsItems[0].Name := 'SCommandAsyncOnDisposedFailedFormat';
  CSCCommandsItems[1].Res := @SCommandExecuteFailedFormat; CSCCommandsItems[1].Name := 'SCommandExecuteFailedFormat';
  CSCD2DBitmapItems[0].Res := @SBitmapCanvasSizeInvalid; CSCD2DBitmapItems[0].Name := 'SBitmapCanvasSizeInvalid';
  CSCD2DBitmapItems[1].Res := @SWicFactoryCreateFailed; CSCD2DBitmapItems[1].Name := 'SWicFactoryCreateFailed';
  CSCD2DBitmapItems[2].Res := @SWicBitmapCreateFailed; CSCD2DBitmapItems[2].Name := 'SWicBitmapCreateFailed';
  CSCD2DBitmapItems[3].Res := @SPngSaveFailedNoWicBitmap; CSCD2DBitmapItems[3].Name := 'SPngSaveFailedNoWicBitmap';
  CSCD2DBitmapItems[4].Res := @SPngStreamCreateFailed; CSCD2DBitmapItems[4].Name := 'SPngStreamCreateFailed';
  CSCD2DBitmapItems[5].Res := @SPngEncoderCreateFailed; CSCD2DBitmapItems[5].Name := 'SPngEncoderCreateFailed';
  CSCD2DBitmapItems[6].Res := @SPngFrameCreateFailed; CSCD2DBitmapItems[6].Name := 'SPngFrameCreateFailed';
  CSCD2DBitmapItems[7].Res := @SPngWriteFailed; CSCD2DBitmapItems[7].Name := 'SPngWriteFailed';
  CSCD2DBitmapItems[8].Res := @SPngSaveFailedReplaceStep; CSCD2DBitmapItems[8].Name := 'SPngSaveFailedReplaceStep';
  CSCD2DBitmapItems[9].Res := @SPngEncodeFailed; CSCD2DBitmapItems[9].Name := 'SPngEncodeFailed';
  CSCD2DBitmapItems[10].Res := @SPngStreamNil; CSCD2DBitmapItems[10].Name := 'SPngStreamNil';
  CSCD2DBitmapItems[11].Res := @SD2DBitmapCreateWicRenderTargetFailed; CSCD2DBitmapItems[11].Name := 'SD2DBitmapCreateWicRenderTargetFailed';
  CSCD2DHwndItems[0].Res := @SD2DHwndCreateRenderTargetFailed; CSCD2DHwndItems[0].Name := 'SD2DHwndCreateRenderTargetFailed';
  CSCD2DHwndItems[1].Res := @SD2DHwndForeignDcIgnored; CSCD2DHwndItems[1].Name := 'SD2DHwndForeignDcIgnored';
  CSCDateTimePickerItems[0].Res := @SDateTimePickerSegYear; CSCDateTimePickerItems[0].Name := 'SDateTimePickerSegYear';
  CSCDateTimePickerItems[1].Res := @SDateTimePickerSegMonth; CSCDateTimePickerItems[1].Name := 'SDateTimePickerSegMonth';
  CSCDateTimePickerItems[2].Res := @SDateTimePickerSegDay; CSCDateTimePickerItems[2].Name := 'SDateTimePickerSegDay';
  CSCDateTimePickerItems[3].Res := @SDateTimePickerSegHour; CSCDateTimePickerItems[3].Name := 'SDateTimePickerSegHour';
  CSCDateTimePickerItems[4].Res := @SDateTimePickerSegMinute; CSCDateTimePickerItems[4].Name := 'SDateTimePickerSegMinute';
  CSCDateTimePickerItems[5].Res := @SDateTimePickerSegSecond; CSCDateTimePickerItems[5].Name := 'SDateTimePickerSegSecond';
  CSCDialogFooterItems[0].Res := @SDialogFooterBtnNo; CSCDialogFooterItems[0].Name := 'SDialogFooterBtnNo';
  CSCDialogFooterItems[1].Res := @SDialogFooterBtnTest; CSCDialogFooterItems[1].Name := 'SDialogFooterBtnTest';
  CSCDialogFooterItems[2].Res := @SDialogFooterBtnApply; CSCDialogFooterItems[2].Name := 'SDialogFooterBtnApply';
  CSCDialogFooterItems[3].Res := @SDialogFooterBtnSave; CSCDialogFooterItems[3].Name := 'SDialogFooterBtnSave';
  CSCDirect2DItems[0].Res := @SDirect2DEndDrawFailedFormat; CSCDirect2DItems[0].Name := 'SDirect2DEndDrawFailedFormat';
  CSCDirect2DItems[1].Res := @SDirect2DBeginOffscreenNested; CSCDirect2DItems[1].Name := 'SDirect2DBeginOffscreenNested';
  CSCDirect2DItems[2].Res := @SDirect2DCreateCompatibleRenderTargetFailed; CSCDirect2DItems[2].Name := 'SDirect2DCreateCompatibleRenderTargetFailed';
  CSCDirect2DItems[3].Res := @SDirect2DEndOffscreenEndDrawFailedFormat; CSCDirect2DItems[3].Name := 'SDirect2DEndOffscreenEndDrawFailedFormat';
  CSCDirect2DItems[4].Res := @SDirect2DEndOffscreenFailedFormat; CSCDirect2DItems[4].Name := 'SDirect2DEndOffscreenFailedFormat';
  CSCDirect2DItems[5].Res := @SDirect2DBitmapToBufferQIFailed; CSCDirect2DItems[5].Name := 'SDirect2DBitmapToBufferQIFailed';
  CSCDirect2DItems[6].Res := @SDirect2DBitmapToBufferCreateBitmapFailed; CSCDirect2DItems[6].Name := 'SDirect2DBitmapToBufferCreateBitmapFailed';
  CSCDirect2DItems[7].Res := @SDirect2DBitmapToBufferCopyFailed; CSCDirect2DItems[7].Name := 'SDirect2DBitmapToBufferCopyFailed';
  CSCDirect2DItems[8].Res := @SDirect2DBitmapToBufferMapFailed; CSCDirect2DItems[8].Name := 'SDirect2DBitmapToBufferMapFailed';
  CSCDirect2DItems[9].Res := @SDirect2DCreateStrokeStyleFailed; CSCDirect2DItems[9].Name := 'SDirect2DCreateStrokeStyleFailed';
  CSCDirect2DItems[10].Res := @SDirect2DBindDCOffscreenOpenIgnored; CSCDirect2DItems[10].Name := 'SDirect2DBindDCOffscreenOpenIgnored';
  CSCDirect2DItems[11].Res := @SDirect2DBeginDrawOffscreenOpenIgnored; CSCDirect2DItems[11].Name := 'SDirect2DBeginDrawOffscreenOpenIgnored';
  CSCDirect2DItems[12].Res := @SDirect2DEndDrawOffscreenOpenIgnored; CSCDirect2DItems[12].Name := 'SDirect2DEndDrawOffscreenOpenIgnored';
  CSCDirect2DItems[13].Res := @SDirect2DEndDrawUnreleasedTransformFormat; CSCDirect2DItems[13].Name := 'SDirect2DEndDrawUnreleasedTransformFormat';
  CSCDirect2DItems[14].Res := @SDirect2DMakeStopCollectionTooFewStops; CSCDirect2DItems[14].Name := 'SDirect2DMakeStopCollectionTooFewStops';
  CSCDirect2DItems[15].Res := @SDirect2DCreateGradientStopCollectionFailed; CSCDirect2DItems[15].Name := 'SDirect2DCreateGradientStopCollectionFailed';
  CSCDirect2DItems[16].Res := @SDirect2DCreateLinearGradientBrushFailed; CSCDirect2DItems[16].Name := 'SDirect2DCreateLinearGradientBrushFailed';
  CSCDirect2DItems[17].Res := @SDirect2DCreateRadialGradientBrushFailed; CSCDirect2DItems[17].Name := 'SDirect2DCreateRadialGradientBrushFailed';
  CSCDirect2DItems[18].Res := @SDirect2DNoDWriteFactoryFontMetricsZero; CSCDirect2DItems[18].Name := 'SDirect2DNoDWriteFactoryFontMetricsZero';
  CSCDirect2DItems[19].Res := @SDirect2DSystemFontCollectionFailedFontMetricsZero; CSCDirect2DItems[19].Name := 'SDirect2DSystemFontCollectionFailedFontMetricsZero';
  CSCDirect2DItems[20].Res := @SDirect2DFontFamilyNotFoundFallbackFormat; CSCDirect2DItems[20].Name := 'SDirect2DFontFamilyNotFoundFallbackFormat';
  CSCDirect2DItems[21].Res := @SDirect2DFontFamilyLookupFailedFormat; CSCDirect2DItems[21].Name := 'SDirect2DFontFamilyLookupFailedFormat';
  CSCDirect2DItems[22].Res := @SDirect2DNoMatchingFontFormat; CSCDirect2DItems[22].Name := 'SDirect2DNoMatchingFontFormat';
  CSCDirect2DItems[23].Res := @SDirect2DCreateFontFaceFailedFormat; CSCDirect2DItems[23].Name := 'SDirect2DCreateFontFaceFailedFormat';
  CSCDirect2DItems[24].Res := @SDirect2DCreateTextFormatFailedForHitTest; CSCDirect2DItems[24].Name := 'SDirect2DCreateTextFormatFailedForHitTest';
  CSCDirect2DItems[25].Res := @SDirect2DCreateTextLayoutFailedFormat; CSCDirect2DItems[25].Name := 'SDirect2DCreateTextLayoutFailedFormat';
  CSCDirect2DItems[26].Res := @SDirect2DHitTestPointFailedFormat; CSCDirect2DItems[26].Name := 'SDirect2DHitTestPointFailedFormat';
  CSCDirect2DItems[27].Res := @SDirect2DHitTestTextPositionFailedFormat; CSCDirect2DItems[27].Name := 'SDirect2DHitTestTextPositionFailedFormat';
  CSCDirect2DItems[28].Res := @SDirect2DHitTestTextRangeProbeFailedFormat; CSCDirect2DItems[28].Name := 'SDirect2DHitTestTextRangeProbeFailedFormat';
  CSCDirect2DItems[29].Res := @SDirect2DHitTestTextRangeFailedFormat; CSCDirect2DItems[29].Name := 'SDirect2DHitTestTextRangeFailedFormat';
  CSCDirect2DItems[30].Res := @SDirect2DCreateRoundedRectGeometryFailedFallback; CSCDirect2DItems[30].Name := 'SDirect2DCreateRoundedRectGeometryFailedFallback';
  CSCDirect2DItems[31].Res := @SDirect2DCreateLayerFailedSkip; CSCDirect2DItems[31].Name := 'SDirect2DCreateLayerFailedSkip';
  CSCDirect2DItems[32].Res := @SDirect2DOpenImageFileFailedFormat; CSCDirect2DItems[32].Name := 'SDirect2DOpenImageFileFailedFormat';
  CSCDirect2DItems[33].Res := @SDirect2DStreamSeekFailedFormat; CSCDirect2DItems[33].Name := 'SDirect2DStreamSeekFailedFormat';
  CSCDirect2DItems[34].Res := @SDirect2DResourceNotFoundFormat; CSCDirect2DItems[34].Name := 'SDirect2DResourceNotFoundFormat';
  CSCDirect2DItems[35].Res := @SDirect2DFillRectBitmapCreateBrushFailed; CSCDirect2DItems[35].Name := 'SDirect2DFillRectBitmapCreateBrushFailed';
  CSCDirect2DItems[36].Res := @SDirect2DFillRectBitmapTiledCreateBrushFailed; CSCDirect2DItems[36].Name := 'SDirect2DFillRectBitmapTiledCreateBrushFailed';
  CSCDirect2DItems[37].Res := @SDirect2DBuildShadowBitmapEndDrawFailedFormat; CSCDirect2DItems[37].Name := 'SDirect2DBuildShadowBitmapEndDrawFailedFormat';
  CSCDirect2DItems[38].Res := @SDirect2DShadowBitmapBakeFailedFormat; CSCDirect2DItems[38].Name := 'SDirect2DShadowBitmapBakeFailedFormat';
  CSCDirect2DItems[39].Res := @SDirect2DTextLayoutCreateFormatFailedFormat; CSCDirect2DItems[39].Name := 'SDirect2DTextLayoutCreateFormatFailedFormat';
  CSCDirect2DItems[40].Res := @SDirect2DTextLayoutCreateLayoutFailed; CSCDirect2DItems[40].Name := 'SDirect2DTextLayoutCreateLayoutFailed';
  CSCEditMenuItems[0].Res := @SEditMenuUndo; CSCEditMenuItems[0].Name := 'SEditMenuUndo';
  CSCEditMenuItems[1].Res := @SEditMenuCut; CSCEditMenuItems[1].Name := 'SEditMenuCut';
  CSCEditMenuItems[2].Res := @SEditMenuCopy; CSCEditMenuItems[2].Name := 'SEditMenuCopy';
  CSCEditMenuItems[3].Res := @SEditMenuPaste; CSCEditMenuItems[3].Name := 'SEditMenuPaste';
  CSCEditMenuItems[4].Res := @SEditMenuDelete; CSCEditMenuItems[4].Name := 'SEditMenuDelete';
  CSCEditMenuItems[5].Res := @SEditMenuSelectAll; CSCEditMenuItems[5].Name := 'SEditMenuSelectAll';
  CSCFontDialogItems[0].Res := @SFontDialogPreviewText; CSCFontDialogItems[0].Name := 'SFontDialogPreviewText';
  CSCFormItems[0].Res := @SFormAccMoreItemsFormat; CSCFormItems[0].Name := 'SFormAccMoreItemsFormat';
  CSCFormItems[1].Res := @SFormAccValueNo; CSCFormItems[1].Name := 'SFormAccValueNo';
  CSCFormItems[2].Res := @SFormAccValueEmpty; CSCFormItems[2].Name := 'SFormAccValueEmpty';
  CSCFormItems[3].Res := @SFormCaptionButtonsUnsupportedFormat; CSCFormItems[3].Name := 'SFormCaptionButtonsUnsupportedFormat';
  CSCGhostWindowItems[0].Res := @SGhostWindowCreateDIBFailed; CSCGhostWindowItems[0].Name := 'SGhostWindowCreateDIBFailed';
  CSCGhostWindowItems[1].Res := @SGhostWindowCreateDCFailed; CSCGhostWindowItems[1].Name := 'SGhostWindowCreateDCFailed';
  CSCGhostWindowItems[2].Res := @SGhostWindowCreateWindowFailed; CSCGhostWindowItems[2].Name := 'SGhostWindowCreateWindowFailed';
  CSCHelpDocItems[0].Res := @SC_HELP_SEE_CAPTION; CSCHelpDocItems[0].Name := 'SC_HELP_SEE_CAPTION';
  CSCHelpDocItems[1].Res := @SHelpDocReadFailedFormat; CSCHelpDocItems[1].Name := 'SHelpDocReadFailedFormat';
  CSCHelpDocItems[2].Res := @SHelpDocNoEntriesFormat; CSCHelpDocItems[2].Name := 'SHelpDocNoEntriesFormat';
  CSCHelpDocItems[3].Res := @SHelpDocEntryNotObjectFormat; CSCHelpDocItems[3].Name := 'SHelpDocEntryNotObjectFormat';
  CSCHelpDocItems[4].Res := @SHelpDocEntryTextNotStringFormat; CSCHelpDocItems[4].Name := 'SHelpDocEntryTextNotStringFormat';
  CSCHelpDocItems[5].Res := @SHelpDocEntrySeeNotStringFormat; CSCHelpDocItems[5].Name := 'SHelpDocEntrySeeNotStringFormat';
  CSCHelpDocItems[6].Res := @SHelpDocEntryUpdatedNotStringFormat; CSCHelpDocItems[6].Name := 'SHelpDocEntryUpdatedNotStringFormat';
  CSCHelpDocItems[7].Res := @SHelpDocEntryUnknownStateFormat; CSCHelpDocItems[7].Name := 'SHelpDocEntryUnknownStateFormat';
  CSCHelpDocItems[8].Res := @SHelpDocEntryUnknownSourceFormat; CSCHelpDocItems[8].Name := 'SHelpDocEntryUnknownSourceFormat';
  CSCImageBoxItems[0].Res := @SImageBoxReencodeFailedFormat; CSCImageBoxItems[0].Name := 'SImageBoxReencodeFailedFormat';
  CSCImageBoxItems[1].Res := @SImageBoxFilter; CSCImageBoxItems[1].Name := 'SImageBoxFilter';
  CSCImageBoxItems[2].Res := @SImageBoxUrlLoadHttpFailedFormat; CSCImageBoxItems[2].Name := 'SImageBoxUrlLoadHttpFailedFormat';
  CSCImageBoxItems[3].Res := @SImageBoxUrlLoadEmptyBodyFormat; CSCImageBoxItems[3].Name := 'SImageBoxUrlLoadEmptyBodyFormat';
  CSCImageBoxItems[4].Res := @SImageBoxUrlLoadFailedFormat; CSCImageBoxItems[4].Name := 'SImageBoxUrlLoadFailedFormat';
  CSCImageBoxItems[5].Res := @SImageBoxClipboardCopyFailedFormat; CSCImageBoxItems[5].Name := 'SImageBoxClipboardCopyFailedFormat';
  CSCImageBoxItems[6].Res := @SImageBoxClipboardPasteFailedFormat; CSCImageBoxItems[6].Name := 'SImageBoxClipboardPasteFailedFormat';
  CSCLabelsItems[0].Res := @SLabelsHelpKindInternalFormat; CSCLabelsItems[0].Name := 'SLabelsHelpKindInternalFormat';
  CSCManualItems[0].Res := @SManualAnchorMapReadFailedFormat; CSCManualItems[0].Name := 'SManualAnchorMapReadFailedFormat';
  CSCManualItems[1].Res := @SManualViewerLaunchFailedFormat; CSCManualItems[1].Name := 'SManualViewerLaunchFailedFormat';
  CSCManualItems[2].Res := @SManualNotInstalledFormat; CSCManualItems[2].Name := 'SManualNotInstalledFormat';
  CSCManualItems[3].Res := @SManualNoViewerOpenBrowser; CSCManualItems[3].Name := 'SManualNoViewerOpenBrowser';
  CSCManualItems[4].Res := @SManualOpenFormat; CSCManualItems[4].Name := 'SManualOpenFormat';
  CSCManualItems[5].Res := @SManualFindFormat; CSCManualItems[5].Name := 'SManualFindFormat';
  CSCMermaidItems[0].Res := @SMermaidEntryMissingFormat; CSCMermaidItems[0].Name := 'SMermaidEntryMissingFormat';
  CSCMermaidItems[1].Res := @SMermaidLoadFailedFormat; CSCMermaidItems[1].Name := 'SMermaidLoadFailedFormat';
  CSCMermaidItems[2].Res := @SMermaidBadImage; CSCMermaidItems[2].Name := 'SMermaidBadImage';
  CSCMermaidItems[3].Res := @SMermaidBadArgs; CSCMermaidItems[3].Name := 'SMermaidBadArgs';
  CSCMonthCalendarItems[0].Res := @SMonthCalendarInfoCaptionFormat; CSCMonthCalendarItems[0].Name := 'SMonthCalendarInfoCaptionFormat';
  CSCMonthCalendarItems[1].Res := @SMonthCalendarYearMonthTitleFormat; CSCMonthCalendarItems[1].Name := 'SMonthCalendarYearMonthTitleFormat';
  CSCMonthCalendarItems[2].Res := @SMonthCalendarYearTitleFormat; CSCMonthCalendarItems[2].Name := 'SMonthCalendarYearTitleFormat';
  CSCMonthCalendarItems[3].Res := @SMonthCalendarMonthCellFormat; CSCMonthCalendarItems[3].Name := 'SMonthCalendarMonthCellFormat';
  CSCMonthCalendarItems[4].Res := @SMonthCalendarLunarMonthFormat; CSCMonthCalendarItems[4].Name := 'SMonthCalendarLunarMonthFormat';
  CSCMonthCalendarItems[5].Res := @SMonthCalendarLunarLeapMonthFormat; CSCMonthCalendarItems[5].Name := 'SMonthCalendarLunarLeapMonthFormat';
  CSCMonthCalendarItems[6].Res := @SMonthCalendarTodaySuffix; CSCMonthCalendarItems[6].Name := 'SMonthCalendarTodaySuffix';
  CSCMonthCalendarItems[7].Res := @SMonthCalendarWeekDaySun; CSCMonthCalendarItems[7].Name := 'SMonthCalendarWeekDaySun';
  CSCMonthCalendarItems[8].Res := @SMonthCalendarWeekDayMon; CSCMonthCalendarItems[8].Name := 'SMonthCalendarWeekDayMon';
  CSCMonthCalendarItems[9].Res := @SMonthCalendarWeekDayTue; CSCMonthCalendarItems[9].Name := 'SMonthCalendarWeekDayTue';
  CSCMonthCalendarItems[10].Res := @SMonthCalendarWeekDayWed; CSCMonthCalendarItems[10].Name := 'SMonthCalendarWeekDayWed';
  CSCMonthCalendarItems[11].Res := @SMonthCalendarWeekDayThu; CSCMonthCalendarItems[11].Name := 'SMonthCalendarWeekDayThu';
  CSCMonthCalendarItems[12].Res := @SMonthCalendarWeekDayFri; CSCMonthCalendarItems[12].Name := 'SMonthCalendarWeekDayFri';
  CSCMonthCalendarItems[13].Res := @SMonthCalendarWeekDaySat; CSCMonthCalendarItems[13].Name := 'SMonthCalendarWeekDaySat';
  CSCPrintItems[0].Res := @SPrintPageRenderFailedBeginDrawRejected; CSCPrintItems[0].Name := 'SPrintPageRenderFailedBeginDrawRejected';
  CSCPrintItems[1].Res := @SPrintNoPermissionProviderUnverified; CSCPrintItems[1].Name := 'SPrintNoPermissionProviderUnverified';
  CSCPrintItems[2].Res := @SPrintPermissionDeniedFormat; CSCPrintItems[2].Name := 'SPrintPermissionDeniedFormat';
  CSCPrintItems[3].Res := @SPrintPermissionQueryFailedFormat; CSCPrintItems[3].Name := 'SPrintPermissionQueryFailedFormat';
  CSCPrintItems[4].Res := @SPrintPolicyWatermarkSetFormat; CSCPrintItems[4].Name := 'SPrintPolicyWatermarkSetFormat';
  CSCPrintItems[5].Res := @SPrintPolicyWatermarkOverridesJobFormat; CSCPrintItems[5].Name := 'SPrintPolicyWatermarkOverridesJobFormat';
  CSCPrintExportItems[0].Res := @SPrintExportNoPages; CSCPrintExportItems[0].Name := 'SPrintExportNoPages';
  CSCPrintExportItems[1].Res := @SPrintExportDoneFormat; CSCPrintExportItems[1].Name := 'SPrintExportDoneFormat';
  CSCPrintExportItems[2].Res := @SPrintExportImagePngCaption; CSCPrintExportItems[2].Name := 'SPrintExportImagePngCaption';
  CSCPrintExportItems[3].Res := @SPrintExportDialogFilter; CSCPrintExportItems[3].Name := 'SPrintExportDialogFilter';
  CSCPrintPreviewItems[0].Res := @SPrintPreviewExpandHookFailedFormat; CSCPrintPreviewItems[0].Name := 'SPrintPreviewExpandHookFailedFormat';
  CSCPrintPreviewItems[1].Res := @SPrintPreviewPageViewDescriptionFormat; CSCPrintPreviewItems[1].Name := 'SPrintPreviewPageViewDescriptionFormat';
  CSCPrintPreviewItems[2].Res := @SPrintPreviewThumbViewDescriptionFormat; CSCPrintPreviewItems[2].Name := 'SPrintPreviewThumbViewDescriptionFormat';
  CSCRaTeXItems[0].Res := @SRaTeXEntryMissingFormat; CSCRaTeXItems[0].Name := 'SRaTeXEntryMissingFormat';
  CSCRaTeXItems[1].Res := @SRaTeXLoadFailedFormat; CSCRaTeXItems[1].Name := 'SRaTeXLoadFailedFormat';
  CSCRaTeXItems[2].Res := @SRaTeXBadImage; CSCRaTeXItems[2].Name := 'SRaTeXBadImage';
  CSCRaTeXItems[3].Res := @SRaTeXBadArgs; CSCRaTeXItems[3].Name := 'SRaTeXBadArgs';
  CSCSearchBoxItems[0].Res := @SSearchBoxAutoCompleteDebugFormat; CSCSearchBoxItems[0].Name := 'SSearchBoxAutoCompleteDebugFormat';
  CSCSearchBoxItems[1].Res := @SSearchBoxAutoCompleteShowFailedFormat; CSCSearchBoxItems[1].Name := 'SSearchBoxAutoCompleteShowFailedFormat';
  CSCSearchSuggestItems[0].Res := @SSearchSuggestPopupShowDebugFormat; CSCSearchSuggestItems[0].Name := 'SSearchSuggestPopupShowDebugFormat';
  CSCShellLoginCaptionItems[0].Res := @SLoginCaptionSignInItem; CSCShellLoginCaptionItems[0].Name := 'SLoginCaptionSignInItem';
  CSCShellLoginCaptionItems[1].Res := @SLoginCaptionManageButton; CSCShellLoginCaptionItems[1].Name := 'SLoginCaptionManageButton';
  CSCShellLoginCaptionItems[2].Res := @SLoginCaptionLogoutButton; CSCShellLoginCaptionItems[2].Name := 'SLoginCaptionLogoutButton';
  CSCShellLoginCaptionItems[3].Res := @SLoginCaptionAccountKeyFormat; CSCShellLoginCaptionItems[3].Name := 'SLoginCaptionAccountKeyFormat';
  CSCShellLoginItems[0].Res := @SLoginDialogTitle; CSCShellLoginItems[0].Name := 'SLoginDialogTitle';
  CSCShellLoginItems[1].Res := @SLoginDialogUserId; CSCShellLoginItems[1].Name := 'SLoginDialogUserId';
  CSCShellLoginItems[2].Res := @SLoginDialogPassword; CSCShellLoginItems[2].Name := 'SLoginDialogPassword';
  CSCShellLoginItems[3].Res := @SLoginDialogUserIdEmpty; CSCShellLoginItems[3].Name := 'SLoginDialogUserIdEmpty';
  CSCShellLoginItems[4].Res := @SLoginDialogPasswordEmpty; CSCShellLoginItems[4].Name := 'SLoginDialogPasswordEmpty';
  CSCShellLoginItems[5].Res := @SLoginDialogRejected; CSCShellLoginItems[5].Name := 'SLoginDialogRejected';
  CSCShellLoginItems[6].Res := @SLoginAuthenticateMissing; CSCShellLoginItems[6].Name := 'SLoginAuthenticateMissing';
  CSCShellLoginItems[7].Res := @SLoginDialogClassMissing; CSCShellLoginItems[7].Name := 'SLoginDialogClassMissing';
  CSCStatusBarItems[0].Res := @SStatusBarZoomResetToFormat; CSCStatusBarItems[0].Name := 'SStatusBarZoomResetToFormat';
  CSCStatusBarItems[1].Res := @SStatusBarZoomResetTo100; CSCStatusBarItems[1].Name := 'SStatusBarZoomResetTo100';
  CSCStyleItems[0].Res := @SStylePartAlphaUnsupportedFormat; CSCStyleItems[0].Name := 'SStylePartAlphaUnsupportedFormat';
  CSCStyleItems[1].Res := @SStyleUnknownBackgroundFormat; CSCStyleItems[1].Name := 'SStyleUnknownBackgroundFormat';
  CSCStyleItems[2].Res := @SStyleUnknownColorFormat; CSCStyleItems[2].Name := 'SStyleUnknownColorFormat';
  CSCStyleItems[3].Res := @SStyleUnknownBorderColorFormat; CSCStyleItems[3].Name := 'SStyleUnknownBorderColorFormat';
  CSCStyleItems[4].Res := @SStyleUnknownBorderWidthFormat; CSCStyleItems[4].Name := 'SStyleUnknownBorderWidthFormat';
  CSCStyleItems[5].Res := @SStyleUnknownBorderRadiusFormat; CSCStyleItems[5].Name := 'SStyleUnknownBorderRadiusFormat';
  CSCStyleItems[6].Res := @SStyleUnknownFontSizeFormat; CSCStyleItems[6].Name := 'SStyleUnknownFontSizeFormat';
  CSCStyleItems[7].Res := @SStyleUnsupportedFontWeightFormat; CSCStyleItems[7].Name := 'SStyleUnsupportedFontWeightFormat';
  CSCStyleItems[8].Res := @SStyleUnsupportedFontStyleFormat; CSCStyleItems[8].Name := 'SStyleUnsupportedFontStyleFormat';
  CSCStyleItems[9].Res := @SStylePaddingNotRenderedYet; CSCStyleItems[9].Name := 'SStylePaddingNotRenderedYet';
  CSCStyleItems[10].Res := @SStyleUnknownPaddingFormat; CSCStyleItems[10].Name := 'SStyleUnknownPaddingFormat';
  CSCStyleItems[11].Res := @SStyleUnknownPaddingLeftFormat; CSCStyleItems[11].Name := 'SStyleUnknownPaddingLeftFormat';
  CSCStyleItems[12].Res := @SStyleUnknownPaddingTopFormat; CSCStyleItems[12].Name := 'SStyleUnknownPaddingTopFormat';
  CSCStyleItems[13].Res := @SStyleUnknownPaddingRightFormat; CSCStyleItems[13].Name := 'SStyleUnknownPaddingRightFormat';
  CSCStyleItems[14].Res := @SStyleUnknownPaddingBottomFormat; CSCStyleItems[14].Name := 'SStyleUnknownPaddingBottomFormat';
  CSCStyleItems[15].Res := @SStyleUnknownPropertyFormat; CSCStyleItems[15].Name := 'SStyleUnknownPropertyFormat';
  CSCStyleItems[16].Res := @SStyleCompoundSelectorUnsupportedFormat; CSCStyleItems[16].Name := 'SStyleCompoundSelectorUnsupportedFormat';
  CSCStyleItems[17].Res := @SStyleCombinatorSelectorUnsupportedFormat; CSCStyleItems[17].Name := 'SStyleCombinatorSelectorUnsupportedFormat';
  CSCStyleItems[18].Res := @SStyleEmptyPartNameFormat; CSCStyleItems[18].Name := 'SStyleEmptyPartNameFormat';
  CSCStyleItems[19].Res := @SStyleDuplicatePartSeparatorFormat; CSCStyleItems[19].Name := 'SStyleDuplicatePartSeparatorFormat';
  CSCStyleItems[20].Res := @SStyleInvalidPartNameFormat; CSCStyleItems[20].Name := 'SStyleInvalidPartNameFormat';
  CSCStyleItems[21].Res := @SStyleUnknownStateFormat; CSCStyleItems[21].Name := 'SStyleUnknownStateFormat';
  CSCStyleItems[22].Res := @SStyleInvalidTypeNameFormat; CSCStyleItems[22].Name := 'SStyleInvalidTypeNameFormat';
  CSCStyleItems[23].Res := @SStyleInvalidClassNameFormat; CSCStyleItems[23].Name := 'SStyleInvalidClassNameFormat';
  CSCStyleItems[24].Res := @SStyleUnregisteredPresetFormat; CSCStyleItems[24].Name := 'SStyleUnregisteredPresetFormat';
  CSCTableSizePickerItems[0].Res := @STableSizePickerTitle; CSCTableSizePickerItems[0].Name := 'STableSizePickerTitle';
  CSCTableSizePickerItems[1].Res := @STableSizePickerSizeFormat; CSCTableSizePickerItems[1].Name := 'STableSizePickerSizeFormat';
  CSCTableSizePickerItems[2].Res := @STableSizePickerUIAName; CSCTableSizePickerItems[2].Name := 'STableSizePickerUIAName';
  CSCThemeItems[0].Res := @SThemeTokenCanvasBg; CSCThemeItems[0].Name := 'SThemeTokenCanvasBg';
  CSCThemeItems[1].Res := @SThemeTokenDiffAddedLine; CSCThemeItems[1].Name := 'SThemeTokenDiffAddedLine';
  CSCThemeItems[2].Res := @SThemeTokenDiffAddedText; CSCThemeItems[2].Name := 'SThemeTokenDiffAddedText';
  CSCThemeItems[3].Res := @SThemeTokenDiffChanged; CSCThemeItems[3].Name := 'SThemeTokenDiffChanged';
  CSCThemeItems[4].Res := @SThemeTokenDiffHatch; CSCThemeItems[4].Name := 'SThemeTokenDiffHatch';
  CSCThemeItems[5].Res := @SThemeTokenDiffMoved; CSCThemeItems[5].Name := 'SThemeTokenDiffMoved';
  CSCThemeItems[6].Res := @SThemeTokenDiffRemovedLine; CSCThemeItems[6].Name := 'SThemeTokenDiffRemovedLine';
  CSCThemeItems[7].Res := @SThemeTokenDiffRemovedText; CSCThemeItems[7].Name := 'SThemeTokenDiffRemovedText';
  CSCThemeItems[8].Res := @SThemeTokenDockCaptionBg; CSCThemeItems[8].Name := 'SThemeTokenDockCaptionBg';
  CSCThemeItems[9].Res := @SThemeTokenCaptionBgInactive; CSCThemeItems[9].Name := 'SThemeTokenCaptionBgInactive';
  CSCThemeItems[10].Res := @SThemeTokenGridBg; CSCThemeItems[10].Name := 'SThemeTokenGridBg';
  CSCThemeItems[11].Res := @SThemeTokenGridRowAltBg; CSCThemeItems[11].Name := 'SThemeTokenGridRowAltBg';
  CSCThemeItems[12].Res := @SThemeTokenGridRowHoverBg; CSCThemeItems[12].Name := 'SThemeTokenGridRowHoverBg';
  CSCThemeItems[13].Res := @SThemeTokenGridRowSelectedBg; CSCThemeItems[13].Name := 'SThemeTokenGridRowSelectedBg';
  CSCThemeItems[14].Res := @SThemeTokenGridRowSelectedFg; CSCThemeItems[14].Name := 'SThemeTokenGridRowSelectedFg';
  CSCThemeItems[15].Res := @SThemeTokenGridRowInsertedBg; CSCThemeItems[15].Name := 'SThemeTokenGridRowInsertedBg';
  CSCThemeItems[16].Res := @SThemeTokenGridCellFg; CSCThemeItems[16].Name := 'SThemeTokenGridCellFg';
  CSCThemeItems[17].Res := @SThemeTokenGridCellDeletedFg; CSCThemeItems[17].Name := 'SThemeTokenGridCellDeletedFg';
  CSCThemeItems[18].Res := @SThemeTokenGridCellModifiedBg; CSCThemeItems[18].Name := 'SThemeTokenGridCellModifiedBg';
  CSCThemeItems[19].Res := @SThemeTokenGridCellNullBg; CSCThemeItems[19].Name := 'SThemeTokenGridCellNullBg';
  CSCThemeItems[20].Res := @SThemeTokenGridCellNullFg; CSCThemeItems[20].Name := 'SThemeTokenGridCellNullFg';
  CSCThemeItems[21].Res := @SThemeTokenGridLine; CSCThemeItems[21].Name := 'SThemeTokenGridLine';
  CSCThemeItems[22].Res := @SThemeTokenGridHeaderBg; CSCThemeItems[22].Name := 'SThemeTokenGridHeaderBg';
  CSCThemeItems[23].Res := @SThemeTokenGridHeaderFg; CSCThemeItems[23].Name := 'SThemeTokenGridHeaderFg';
  CSCThemeItems[24].Res := @SThemeTokenGridHeaderLine; CSCThemeItems[24].Name := 'SThemeTokenGridHeaderLine';
  CSCThemeItems[25].Res := @SThemeTokenGridFocusBorder; CSCThemeItems[25].Name := 'SThemeTokenGridFocusBorder';
  CSCThemeItems[26].Res := @SThemeTokenGridIndicatorModified; CSCThemeItems[26].Name := 'SThemeTokenGridIndicatorModified';
  CSCThemeItems[27].Res := @SThemeTokenGridEditorBg; CSCThemeItems[27].Name := 'SThemeTokenGridEditorBg';
  CSCThemeItems[28].Res := @SThemeTokenGridEditorFg; CSCThemeItems[28].Name := 'SThemeTokenGridEditorFg';
  CSCThemeItems[29].Res := @SThemeTokenGridNavbarBg; CSCThemeItems[29].Name := 'SThemeTokenGridNavbarBg';
  CSCThemeItems[30].Res := @SThemeTokenGridNavbarBorder; CSCThemeItems[30].Name := 'SThemeTokenGridNavbarBorder';
  CSCThemeItems[31].Res := @SThemeTokenGridNavbarFg; CSCThemeItems[31].Name := 'SThemeTokenGridNavbarFg';
  CSCThemeItems[32].Res := @SThemeTokenNavBg; CSCThemeItems[32].Name := 'SThemeTokenNavBg';
  CSCThemeItems[33].Res := @SThemeTokenNavItemFg; CSCThemeItems[33].Name := 'SThemeTokenNavItemFg';
  CSCThemeItems[34].Res := @SThemeTokenNavItemHoverBg; CSCThemeItems[34].Name := 'SThemeTokenNavItemHoverBg';
  CSCThemeItems[35].Res := @SThemeTokenNavItemSelectedBg; CSCThemeItems[35].Name := 'SThemeTokenNavItemSelectedBg';
  CSCThemeItems[36].Res := @SThemeTokenNavItemSelectedFg; CSCThemeItems[36].Name := 'SThemeTokenNavItemSelectedFg';
  CSCThemeItems[37].Res := @SThemeTokenNavGroupFg; CSCThemeItems[37].Name := 'SThemeTokenNavGroupFg';
  CSCThemeItems[38].Res := @SThemeTokenNavAccent; CSCThemeItems[38].Name := 'SThemeTokenNavAccent';
  CSCThemeItems[39].Res := @SThemeTokenNavBadgeBg; CSCThemeItems[39].Name := 'SThemeTokenNavBadgeBg';
  CSCThemeItems[40].Res := @SThemeTokenNavBadgeFg; CSCThemeItems[40].Name := 'SThemeTokenNavBadgeFg';
  CSCThemeItems[41].Res := @SThemeTokenNavSearchBg; CSCThemeItems[41].Name := 'SThemeTokenNavSearchBg';
  CSCThemeItems[42].Res := @SThemeTokenNavSearchMatch; CSCThemeItems[42].Name := 'SThemeTokenNavSearchMatch';
  CSCThemeItems[43].Res := @SThemeTokenNavResizeBar; CSCThemeItems[43].Name := 'SThemeTokenNavResizeBar';
  CSCThemeItems[44].Res := @SThemeTokenTabActiveFg; CSCThemeItems[44].Name := 'SThemeTokenTabActiveFg';
  CSCThemeItems[45].Res := @SThemeTokenTabInactiveFg; CSCThemeItems[45].Name := 'SThemeTokenTabInactiveFg';
  CSCThemeItems[46].Res := @SThemeTokenTabBorder; CSCThemeItems[46].Name := 'SThemeTokenTabBorder';
  CSCThemeItems[47].Res := @SThemeTokenSplitterLine; CSCThemeItems[47].Name := 'SThemeTokenSplitterLine';
  CSCThemeItems[48].Res := @SThemeTokenSplitterHover; CSCThemeItems[48].Name := 'SThemeTokenSplitterHover';
  CSCThemeItems[49].Res := @SThemeTokenScrollbarTrack; CSCThemeItems[49].Name := 'SThemeTokenScrollbarTrack';
  CSCThemeItems[50].Res := @SThemeTokenScrollbarThumb; CSCThemeItems[50].Name := 'SThemeTokenScrollbarThumb';
  CSCThemeItems[51].Res := @SThemeTokenScrollbarThumbHover; CSCThemeItems[51].Name := 'SThemeTokenScrollbarThumbHover';
  CSCThemeItems[52].Res := @SThemeTokenScrollbarButton; CSCThemeItems[52].Name := 'SThemeTokenScrollbarButton';
  CSCThemeItems[53].Res := @SThemeTokenScrollbarThumbPressed; CSCThemeItems[53].Name := 'SThemeTokenScrollbarThumbPressed';
  CSCThemeItems[54].Res := @SThemeTokenMenuBg; CSCThemeItems[54].Name := 'SThemeTokenMenuBg';
  CSCThemeItems[55].Res := @SThemeTokenMenuItemFg; CSCThemeItems[55].Name := 'SThemeTokenMenuItemFg';
  CSCThemeItems[56].Res := @SThemeTokenMenuItemHoverBg; CSCThemeItems[56].Name := 'SThemeTokenMenuItemHoverBg';
  CSCThemeItems[57].Res := @SThemeTokenMenuItemDisabledFg; CSCThemeItems[57].Name := 'SThemeTokenMenuItemDisabledFg';
  CSCThemeItems[58].Res := @SThemeTokenMenuSeparator; CSCThemeItems[58].Name := 'SThemeTokenMenuSeparator';
  CSCThemeItems[59].Res := @SThemeTokenInputBg; CSCThemeItems[59].Name := 'SThemeTokenInputBg';
  CSCThemeItems[60].Res := @SThemeTokenInputFg; CSCThemeItems[60].Name := 'SThemeTokenInputFg';
  CSCThemeItems[61].Res := @SThemeTokenInputBorder; CSCThemeItems[61].Name := 'SThemeTokenInputBorder';
  CSCThemeItems[62].Res := @SThemeTokenInputBorderFocus; CSCThemeItems[62].Name := 'SThemeTokenInputBorderFocus';
  CSCThemeItems[63].Res := @SThemeTokenInputBorderHover; CSCThemeItems[63].Name := 'SThemeTokenInputBorderHover';
  CSCThemeItems[64].Res := @SThemeTokenInputPlaceholder; CSCThemeItems[64].Name := 'SThemeTokenInputPlaceholder';
  CSCThemeItems[65].Res := @SThemeTokenButtonFg; CSCThemeItems[65].Name := 'SThemeTokenButtonFg';
  CSCThemeItems[66].Res := @SThemeTokenButtonBorder; CSCThemeItems[66].Name := 'SThemeTokenButtonBorder';
  CSCThemeItems[67].Res := @SThemeTokenButtonDisabledBg; CSCThemeItems[67].Name := 'SThemeTokenButtonDisabledBg';
  CSCThemeItems[68].Res := @SThemeTokenButtonDisabledFg; CSCThemeItems[68].Name := 'SThemeTokenButtonDisabledFg';
  CSCThemeItems[69].Res := @SThemeTokenButtonDefaultBg; CSCThemeItems[69].Name := 'SThemeTokenButtonDefaultBg';
  CSCThemeItems[70].Res := @SThemeTokenButtonDefaultFg; CSCThemeItems[70].Name := 'SThemeTokenButtonDefaultFg';
  CSCThemeItems[71].Res := @SThemeTokenButtonDefaultBorder; CSCThemeItems[71].Name := 'SThemeTokenButtonDefaultBorder';
  CSCThemeItems[72].Res := @SThemeTokenFocus; CSCThemeItems[72].Name := 'SThemeTokenFocus';
  CSCThemeItems[73].Res := @SThemeTokenRequiredMark; CSCThemeItems[73].Name := 'SThemeTokenRequiredMark';
  CSCThemeItems[74].Res := @SThemeTokenRequiredBorder; CSCThemeItems[74].Name := 'SThemeTokenRequiredBorder';
  CSCThemeItems[75].Res := @SThemeTokenStatusbarBg; CSCThemeItems[75].Name := 'SThemeTokenStatusbarBg';
  CSCThemeItems[76].Res := @SThemeTokenStatusbarFg; CSCThemeItems[76].Name := 'SThemeTokenStatusbarFg';
  CSCThemeItems[77].Res := @SThemeTokenStatusbarFgDim; CSCThemeItems[77].Name := 'SThemeTokenStatusbarFgDim';
  CSCThemeItems[78].Res := @SThemeTokenStatusbarBorder; CSCThemeItems[78].Name := 'SThemeTokenStatusbarBorder';
  CSCThemeItems[79].Res := @SThemeTokenTooltipBg; CSCThemeItems[79].Name := 'SThemeTokenTooltipBg';
  CSCThemeItems[80].Res := @SThemeTokenTooltipFg; CSCThemeItems[80].Name := 'SThemeTokenTooltipFg';
  CSCThemeItems[81].Res := @SThemeTokenTooltipBorder; CSCThemeItems[81].Name := 'SThemeTokenTooltipBorder';
  CSCThemeItems[82].Res := @SThemeTokenInspectorBg; CSCThemeItems[82].Name := 'SThemeTokenInspectorBg';
  CSCThemeItems[83].Res := @SThemeTokenInspectorSplitter; CSCThemeItems[83].Name := 'SThemeTokenInspectorSplitter';
  CSCThemeItems[84].Res := @SThemeTokenInspectorGrid; CSCThemeItems[84].Name := 'SThemeTokenInspectorGrid';
  CSCThemeItems[85].Res := @SThemeTokenInspectorGutter; CSCThemeItems[85].Name := 'SThemeTokenInspectorGutter';
  CSCThemeItems[86].Res := @SThemeTokenInspectorGutterEdge; CSCThemeItems[86].Name := 'SThemeTokenInspectorGutterEdge';
  CSCThemeItems[87].Res := @SThemeTokenInspectorHeaderBg; CSCThemeItems[87].Name := 'SThemeTokenInspectorHeaderBg';
  CSCThemeItems[88].Res := @SThemeTokenInspectorHeaderFg; CSCThemeItems[88].Name := 'SThemeTokenInspectorHeaderFg';
  CSCThemeItems[89].Res := @SThemeTokenInspectorCategory; CSCThemeItems[89].Name := 'SThemeTokenInspectorCategory';
  CSCThemeItems[90].Res := @SThemeTokenInspectorSelected; CSCThemeItems[90].Name := 'SThemeTokenInspectorSelected';
  CSCThemeItems[91].Res := @SThemeTokenInspectorHot; CSCThemeItems[91].Name := 'SThemeTokenInspectorHot';
  CSCThemeItems[92].Res := @SThemeTokenInspectorName; CSCThemeItems[92].Name := 'SThemeTokenInspectorName';
  CSCThemeItems[93].Res := @SThemeTokenInspectorReadonly; CSCThemeItems[93].Name := 'SThemeTokenInspectorReadonly';
  CSCThemeItems[94].Res := @SThemeTokenInspectorSubprop; CSCThemeItems[94].Name := 'SThemeTokenInspectorSubprop';
  CSCThemeItems[95].Res := @SThemeTokenInspectorValue; CSCThemeItems[95].Name := 'SThemeTokenInspectorValue';
  CSCThemeItems[96].Res := @SThemeTokenInspectorValueNondefault; CSCThemeItems[96].Name := 'SThemeTokenInspectorValueNondefault';
  CSCThemeItems[97].Res := @SThemeTokenInspectorChipBorder; CSCThemeItems[97].Name := 'SThemeTokenInspectorChipBorder';
  CSCThemeItems[98].Res := @SThemeTokenInspectorTabActive; CSCThemeItems[98].Name := 'SThemeTokenInspectorTabActive';
  CSCThemeItems[99].Res := @SThemeTokenInspectorTabInactive; CSCThemeItems[99].Name := 'SThemeTokenInspectorTabInactive';
  CSCThemeItems[100].Res := @SThemeTokenInspectorTabFg; CSCThemeItems[100].Name := 'SThemeTokenInspectorTabFg';
  CSCThemeItems[101].Res := @SThemeTokenChartPaperBg; CSCThemeItems[101].Name := 'SThemeTokenChartPaperBg';
  CSCThemeItems[102].Res := @SThemeTokenChartPlotBg; CSCThemeItems[102].Name := 'SThemeTokenChartPlotBg';
  CSCThemeItems[103].Res := @SThemeTokenChartAxis; CSCThemeItems[103].Name := 'SThemeTokenChartAxis';
  CSCThemeItems[104].Res := @SThemeTokenChartGrid; CSCThemeItems[104].Name := 'SThemeTokenChartGrid';
  CSCThemeItems[105].Res := @SThemeTokenChartLabel; CSCThemeItems[105].Name := 'SThemeTokenChartLabel';
  CSCThemeItems[106].Res := @SThemeTokenChartTitle; CSCThemeItems[106].Name := 'SThemeTokenChartTitle';
  CSCThemeItems[107].Res := @SThemeTokenChartSubtitle; CSCThemeItems[107].Name := 'SThemeTokenChartSubtitle';
  CSCThemeItems[108].Res := @SThemeTokenChartBorder; CSCThemeItems[108].Name := 'SThemeTokenChartBorder';
  CSCThemeItems[109].Res := @SThemeTokenChartLegendFg; CSCThemeItems[109].Name := 'SThemeTokenChartLegendFg';
  CSCThemeItems[110].Res := @SThemeTokenChartLegendBorder; CSCThemeItems[110].Name := 'SThemeTokenChartLegendBorder';
  CSCThemeItems[111].Res := @SThemeTokenContentBg; CSCThemeItems[111].Name := 'SThemeTokenContentBg';
  CSCThemeItems[112].Res := @SThemeTokenContentTitleBg; CSCThemeItems[112].Name := 'SThemeTokenContentTitleBg';
  CSCThemeItems[113].Res := @SThemeTokenContentTitleFg; CSCThemeItems[113].Name := 'SThemeTokenContentTitleFg';
  CSCThemeItems[114].Res := @SThemeTokenContentDescFg; CSCThemeItems[114].Name := 'SThemeTokenContentDescFg';
  CSCThemeItems[115].Res := @SThemeTokenContentDivider; CSCThemeItems[115].Name := 'SThemeTokenContentDivider';
  CSCThemeItems[116].Res := @SThemeTokenToggleFg; CSCThemeItems[116].Name := 'SThemeTokenToggleFg';
  CSCThemeItems[117].Res := @SThemeTokenToggleBorder; CSCThemeItems[117].Name := 'SThemeTokenToggleBorder';
  CSCThemeItems[118].Res := @SThemeTokenToggleHoverBg; CSCThemeItems[118].Name := 'SThemeTokenToggleHoverBg';
  CSCThemeItems[119].Res := @SThemeTokenSplitpanelHeaderBg; CSCThemeItems[119].Name := 'SThemeTokenSplitpanelHeaderBg';
  CSCThemeItems[120].Res := @SThemeTokenSplitpanelHeaderFg; CSCThemeItems[120].Name := 'SThemeTokenSplitpanelHeaderFg';
  CSCThemeItems[121].Res := @SThemeTokenSplitpanelFooterBg; CSCThemeItems[121].Name := 'SThemeTokenSplitpanelFooterBg';
  CSCThemeItems[122].Res := @SThemeTokenSplitpanelFooterFg; CSCThemeItems[122].Name := 'SThemeTokenSplitpanelFooterFg';
  CSCThemeItems[123].Res := @SThemeTokenSplitpanelDivider; CSCThemeItems[123].Name := 'SThemeTokenSplitpanelDivider';
  CSCThemeItems[124].Res := @SThemeTokenSplitpanelPaneBg; CSCThemeItems[124].Name := 'SThemeTokenSplitpanelPaneBg';
  CSCThemeItems[125].Res := @SThemeVariantRegisterFailedFormat; CSCThemeItems[125].Name := 'SThemeVariantRegisterFailedFormat';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.Animate', CSCAnimateItems);
  SCRegisterResStrings('Vcl.Bar', CSCBarItems);
  SCRegisterResStrings('Vcl.BarBase', CSCBarBaseItems);
  SCRegisterResStrings('Vcl.Controls', CSCBaseItems);
  SCRegisterResStrings('Vcl.ButtonEdit', CSCButtonEditItems);
  SCRegisterResStrings('Vcl.Buttons', CSCButtonsItems);
  SCRegisterResStrings('Vcl.ColorPicker', CSCColorPickerItems);
  SCRegisterResStrings('Vcl.CommandManager', CSCCommandItems);
  SCRegisterResStrings('Vcl.Commands', CSCCommandsItems);
  SCRegisterResStrings('Vcl.Direct2D', CSCD2DBitmapItems);
  SCRegisterResStrings('Vcl.Direct2D', CSCD2DHwndItems);
  SCRegisterResStrings('Vcl.DateTimePicker', CSCDateTimePickerItems);
  SCRegisterResStrings('Vcl.DialogFooter', CSCDialogFooterItems);
  SCRegisterResStrings('Vcl.Direct2D', CSCDirect2DItems);
  SCRegisterResStrings('Vcl.EditMenu', CSCEditMenuItems);
  SCRegisterResStrings('Vcl.FontDialog', CSCFontDialogItems);
  SCRegisterResStrings('Vcl.Forms', CSCFormItems);
  SCRegisterResStrings('Vcl.GhostWindow', CSCGhostWindowItems);
  SCRegisterResStrings('Vcl.Help.Doc', CSCHelpDocItems);
  SCRegisterResStrings('Vcl.ImageBox', CSCImageBoxItems);
  SCRegisterResStrings('Vcl.Labels', CSCLabelsItems);
  SCRegisterResStrings('Vcl.Manual', CSCManualItems);
  SCRegisterResStrings('Vcl.Mermaid', CSCMermaidItems);
  SCRegisterResStrings('Vcl.MonthCalendar', CSCMonthCalendarItems);
  SCRegisterResStrings('Vcl.Printers', CSCPrintItems);
  SCRegisterResStrings('Vcl.PrintExport', CSCPrintExportItems);
  SCRegisterResStrings('Vcl.PrintPreview', CSCPrintPreviewItems);
  SCRegisterResStrings('Vcl.RaTeX', CSCRaTeXItems);
  SCRegisterResStrings('Vcl.WinXCtrls', CSCSearchBoxItems);
  SCRegisterResStrings('Vcl.SearchSuggest', CSCSearchSuggestItems);
  SCRegisterResStrings('Vcl.ShellLogin.Caption', CSCShellLoginCaptionItems);
  SCRegisterResStrings('Vcl.ShellLogin', CSCShellLoginItems);
  SCRegisterResStrings('Vcl.StatusBar', CSCStatusBarItems);
  SCRegisterResStrings('Vcl.Style', CSCStyleItems);
  SCRegisterResStrings('Vcl.TableSizePicker', CSCTableSizePickerItems);
  SCRegisterResStrings('Vcl.Themes', CSCThemeItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCAnimateItems);
  SCUnregisterResStrings(CSCBarItems);
  SCUnregisterResStrings(CSCBarBaseItems);
  SCUnregisterResStrings(CSCBaseItems);
  SCUnregisterResStrings(CSCButtonEditItems);
  SCUnregisterResStrings(CSCButtonsItems);
  SCUnregisterResStrings(CSCColorPickerItems);
  SCUnregisterResStrings(CSCCommandItems);
  SCUnregisterResStrings(CSCCommandsItems);
  SCUnregisterResStrings(CSCD2DBitmapItems);
  SCUnregisterResStrings(CSCD2DHwndItems);
  SCUnregisterResStrings(CSCDateTimePickerItems);
  SCUnregisterResStrings(CSCDialogFooterItems);
  SCUnregisterResStrings(CSCDirect2DItems);
  SCUnregisterResStrings(CSCEditMenuItems);
  SCUnregisterResStrings(CSCFontDialogItems);
  SCUnregisterResStrings(CSCFormItems);
  SCUnregisterResStrings(CSCGhostWindowItems);
  SCUnregisterResStrings(CSCHelpDocItems);
  SCUnregisterResStrings(CSCImageBoxItems);
  SCUnregisterResStrings(CSCLabelsItems);
  SCUnregisterResStrings(CSCManualItems);
  SCUnregisterResStrings(CSCMermaidItems);
  SCUnregisterResStrings(CSCMonthCalendarItems);
  SCUnregisterResStrings(CSCPrintItems);
  SCUnregisterResStrings(CSCPrintExportItems);
  SCUnregisterResStrings(CSCPrintPreviewItems);
  SCUnregisterResStrings(CSCRaTeXItems);
  SCUnregisterResStrings(CSCSearchBoxItems);
  SCUnregisterResStrings(CSCSearchSuggestItems);
  SCUnregisterResStrings(CSCShellLoginCaptionItems);
  SCUnregisterResStrings(CSCShellLoginItems);
  SCUnregisterResStrings(CSCStatusBarItems);
  SCUnregisterResStrings(CSCStyleItems);
  SCUnregisterResStrings(CSCTableSizePickerItems);
  SCUnregisterResStrings(CSCThemeItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
