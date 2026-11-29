{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Controls;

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
  SCAnimate,
  SCBar,
  SCBarBase,
  SCBase,
  SCButtonEdit,
  SCButtons,
  SCColorPicker,
  SCCommand,
  SCD2DBitmap,
  SCD2DHwnd,
  SCDateTimePicker,
  SCDialogFooter,
  SCDirect2D,
  SCEditMenu,
  SCFontDialog,
  SCForm,
  SCGhostWindow,
  SCHelp.Doc,
  SCImageBox,
  SCLabels,
  SCManual,
  SCMermaid,
  SCMonthCalendar,
  SCPrint,
  SCPrintExport,
  SCPrintPreview,
  SCRaTeX,
  SCSearchBox,
  SCSearchSuggest,
  SCShellLogin.Caption,
  SCShellLogin,
  SCStatusBar,
  SCStyle,
  SCTableSizePicker,
  SCTheme;
{$ENDREGION}

const
  CSCAnimateItems: array[0..3] of TSCResStringItem = (
    (Res: @SAnimPropIntNotFound; Name: 'SAnimPropIntNotFound'),
    (Res: @SAnimPropByteNotFound; Name: 'SAnimPropByteNotFound'),
    (Res: @SAnimPropColorNotFound; Name: 'SAnimPropColorNotFound'),
    (Res: @SAnimPropFloatNotFound; Name: 'SAnimPropFloatNotFound')
  );
  CSCBarItems: array[0..0] of TSCResStringItem = (
    (Res: @SBarCommandNotFoundMenuItemSkippedFormat; Name: 'SBarCommandNotFoundMenuItemSkippedFormat')
  );
  CSCBarBaseItems: array[0..0] of TSCResStringItem = (
    (Res: @SBarBaseCommandNotFoundClickIgnoredFormat; Name: 'SBarBaseCommandNotFoundClickIgnoredFormat')
  );
  CSCBaseItems: array[0..5] of TSCResStringItem = (
    (Res: @SBaseContextMenuUnsupportedFormat; Name: 'SBaseContextMenuUnsupportedFormat'),
    (Res: @SBaseDesign_Front; Name: 'SBaseDesign_Front'),
    (Res: @SBaseDesign_Back; Name: 'SBaseDesign_Back'),
    (Res: @SBaseDesign_Delete; Name: 'SBaseDesign_Delete'),
    (Res: @SBaseDesign_Edit; Name: 'SBaseDesign_Edit'),
    (Res: @SBaseDisplayTextNotAcceptedFormat; Name: 'SBaseDisplayTextNotAcceptedFormat')
  );
  CSCButtonEditItems: array[0..0] of TSCResStringItem = (
    (Res: @SButtonEditPasswordSyncAssumptionViolated; Name: 'SButtonEditPasswordSyncAssumptionViolated')
  );
  CSCButtonsItems: array[0..15] of TSCResStringItem = (
    (Res: @SButtonKindOkDefault; Name: 'SButtonKindOkDefault'),
    (Res: @SButtonKindCancelDefault; Name: 'SButtonKindCancelDefault'),
    (Res: @SButtonKindYesDefault; Name: 'SButtonKindYesDefault'),
    (Res: @SButtonKindNoDefault; Name: 'SButtonKindNoDefault'),
    (Res: @SButtonKindCloseDefault; Name: 'SButtonKindCloseDefault'),
    (Res: @SButtonKindSaveDefault; Name: 'SButtonKindSaveDefault'),
    (Res: @SButtonKindDeleteDefault; Name: 'SButtonKindDeleteDefault'),
    (Res: @SButtonKindAddDefault; Name: 'SButtonKindAddDefault'),
    (Res: @SButtonKindEditDefault; Name: 'SButtonKindEditDefault'),
    (Res: @SButtonKindApplyDefault; Name: 'SButtonKindApplyDefault'),
    (Res: @SButtonKindRefreshDefault; Name: 'SButtonKindRefreshDefault'),
    (Res: @SButtonKindExportDefault; Name: 'SButtonKindExportDefault'),
    (Res: @SButtonKindSearchDefault; Name: 'SButtonKindSearchDefault'),
    (Res: @SButtonKindCopyDefault; Name: 'SButtonKindCopyDefault'),
    (Res: @SButtonKindSettingsDefault; Name: 'SButtonKindSettingsDefault'),
    (Res: @SButtonKindHelpDefault; Name: 'SButtonKindHelpDefault')
  );
  CSCColorPickerItems: array[0..2] of TSCResStringItem = (
    (Res: @SColorPickerUIAHueSaturationName; Name: 'SColorPickerUIAHueSaturationName'),
    (Res: @SColorPickerUIAHueSaturationValueFormat; Name: 'SColorPickerUIAHueSaturationValueFormat'),
    (Res: @SColorPickerUIABrightnessName; Name: 'SColorPickerUIABrightnessName')
  );
  CSCCommandItems: array[0..5] of TSCResStringItem = (
    (Res: @SCommandUnregisteredCommandFormat; Name: 'SCommandUnregisteredCommandFormat'),
    (Res: @SCommandAsyncOnDisposedFailedFormat; Name: 'SCommandAsyncOnDisposedFailedFormat'),
    (Res: @SCommandExecuteFailedFormat; Name: 'SCommandExecuteFailedFormat'),
    (Res: @SCommandAddDuplicateIgnoredFormat; Name: 'SCommandAddDuplicateIgnoredFormat'),
    (Res: @SCommandShortcutConflictFormat; Name: 'SCommandShortcutConflictFormat'),
    (Res: @SCommandSecondaryShortcutUnresolvedFormat; Name: 'SCommandSecondaryShortcutUnresolvedFormat')
  );
  CSCD2DBitmapItems: array[0..11] of TSCResStringItem = (
    (Res: @SBitmapCanvasSizeInvalid; Name: 'SBitmapCanvasSizeInvalid'),
    (Res: @SWicFactoryCreateFailed; Name: 'SWicFactoryCreateFailed'),
    (Res: @SWicBitmapCreateFailed; Name: 'SWicBitmapCreateFailed'),
    (Res: @SPngSaveFailedNoWicBitmap; Name: 'SPngSaveFailedNoWicBitmap'),
    (Res: @SPngStreamCreateFailed; Name: 'SPngStreamCreateFailed'),
    (Res: @SPngEncoderCreateFailed; Name: 'SPngEncoderCreateFailed'),
    (Res: @SPngFrameCreateFailed; Name: 'SPngFrameCreateFailed'),
    (Res: @SPngWriteFailed; Name: 'SPngWriteFailed'),
    (Res: @SPngSaveFailedReplaceStep; Name: 'SPngSaveFailedReplaceStep'),
    (Res: @SPngEncodeFailed; Name: 'SPngEncodeFailed'),
    (Res: @SPngStreamNil; Name: 'SPngStreamNil'),
    (Res: @SD2DBitmapCreateWicRenderTargetFailed; Name: 'SD2DBitmapCreateWicRenderTargetFailed')
  );
  CSCD2DHwndItems: array[0..1] of TSCResStringItem = (
    (Res: @SD2DHwndCreateRenderTargetFailed; Name: 'SD2DHwndCreateRenderTargetFailed'),
    (Res: @SD2DHwndForeignDcIgnored; Name: 'SD2DHwndForeignDcIgnored')
  );
  CSCDateTimePickerItems: array[0..5] of TSCResStringItem = (
    (Res: @SDateTimePickerSegYear; Name: 'SDateTimePickerSegYear'),
    (Res: @SDateTimePickerSegMonth; Name: 'SDateTimePickerSegMonth'),
    (Res: @SDateTimePickerSegDay; Name: 'SDateTimePickerSegDay'),
    (Res: @SDateTimePickerSegHour; Name: 'SDateTimePickerSegHour'),
    (Res: @SDateTimePickerSegMinute; Name: 'SDateTimePickerSegMinute'),
    (Res: @SDateTimePickerSegSecond; Name: 'SDateTimePickerSegSecond')
  );
  CSCDialogFooterItems: array[0..3] of TSCResStringItem = (
    (Res: @SDialogFooterBtnNo; Name: 'SDialogFooterBtnNo'),
    (Res: @SDialogFooterBtnTest; Name: 'SDialogFooterBtnTest'),
    (Res: @SDialogFooterBtnApply; Name: 'SDialogFooterBtnApply'),
    (Res: @SDialogFooterBtnSave; Name: 'SDialogFooterBtnSave')
  );
  CSCDirect2DItems: array[0..40] of TSCResStringItem = (
    (Res: @SDirect2DEndDrawFailedFormat; Name: 'SDirect2DEndDrawFailedFormat'),
    (Res: @SDirect2DBeginOffscreenNested; Name: 'SDirect2DBeginOffscreenNested'),
    (Res: @SDirect2DCreateCompatibleRenderTargetFailed; Name: 'SDirect2DCreateCompatibleRenderTargetFailed'),
    (Res: @SDirect2DEndOffscreenEndDrawFailedFormat; Name: 'SDirect2DEndOffscreenEndDrawFailedFormat'),
    (Res: @SDirect2DEndOffscreenFailedFormat; Name: 'SDirect2DEndOffscreenFailedFormat'),
    (Res: @SDirect2DBitmapToBufferQIFailed; Name: 'SDirect2DBitmapToBufferQIFailed'),
    (Res: @SDirect2DBitmapToBufferCreateBitmapFailed; Name: 'SDirect2DBitmapToBufferCreateBitmapFailed'),
    (Res: @SDirect2DBitmapToBufferCopyFailed; Name: 'SDirect2DBitmapToBufferCopyFailed'),
    (Res: @SDirect2DBitmapToBufferMapFailed; Name: 'SDirect2DBitmapToBufferMapFailed'),
    (Res: @SDirect2DCreateStrokeStyleFailed; Name: 'SDirect2DCreateStrokeStyleFailed'),
    (Res: @SDirect2DBindDCOffscreenOpenIgnored; Name: 'SDirect2DBindDCOffscreenOpenIgnored'),
    (Res: @SDirect2DBeginDrawOffscreenOpenIgnored; Name: 'SDirect2DBeginDrawOffscreenOpenIgnored'),
    (Res: @SDirect2DEndDrawOffscreenOpenIgnored; Name: 'SDirect2DEndDrawOffscreenOpenIgnored'),
    (Res: @SDirect2DEndDrawUnreleasedTransformFormat; Name: 'SDirect2DEndDrawUnreleasedTransformFormat'),
    (Res: @SDirect2DMakeStopCollectionTooFewStops; Name: 'SDirect2DMakeStopCollectionTooFewStops'),
    (Res: @SDirect2DCreateGradientStopCollectionFailed; Name: 'SDirect2DCreateGradientStopCollectionFailed'),
    (Res: @SDirect2DCreateLinearGradientBrushFailed; Name: 'SDirect2DCreateLinearGradientBrushFailed'),
    (Res: @SDirect2DCreateRadialGradientBrushFailed; Name: 'SDirect2DCreateRadialGradientBrushFailed'),
    (Res: @SDirect2DNoDWriteFactoryFontMetricsZero; Name: 'SDirect2DNoDWriteFactoryFontMetricsZero'),
    (Res: @SDirect2DSystemFontCollectionFailedFontMetricsZero; Name: 'SDirect2DSystemFontCollectionFailedFontMetricsZero'),
    (Res: @SDirect2DFontFamilyNotFoundFallbackFormat; Name: 'SDirect2DFontFamilyNotFoundFallbackFormat'),
    (Res: @SDirect2DFontFamilyLookupFailedFormat; Name: 'SDirect2DFontFamilyLookupFailedFormat'),
    (Res: @SDirect2DNoMatchingFontFormat; Name: 'SDirect2DNoMatchingFontFormat'),
    (Res: @SDirect2DCreateFontFaceFailedFormat; Name: 'SDirect2DCreateFontFaceFailedFormat'),
    (Res: @SDirect2DCreateTextFormatFailedForHitTest; Name: 'SDirect2DCreateTextFormatFailedForHitTest'),
    (Res: @SDirect2DCreateTextLayoutFailedFormat; Name: 'SDirect2DCreateTextLayoutFailedFormat'),
    (Res: @SDirect2DHitTestPointFailedFormat; Name: 'SDirect2DHitTestPointFailedFormat'),
    (Res: @SDirect2DHitTestTextPositionFailedFormat; Name: 'SDirect2DHitTestTextPositionFailedFormat'),
    (Res: @SDirect2DHitTestTextRangeProbeFailedFormat; Name: 'SDirect2DHitTestTextRangeProbeFailedFormat'),
    (Res: @SDirect2DHitTestTextRangeFailedFormat; Name: 'SDirect2DHitTestTextRangeFailedFormat'),
    (Res: @SDirect2DCreateRoundedRectGeometryFailedFallback; Name: 'SDirect2DCreateRoundedRectGeometryFailedFallback'),
    (Res: @SDirect2DCreateLayerFailedSkip; Name: 'SDirect2DCreateLayerFailedSkip'),
    (Res: @SDirect2DOpenImageFileFailedFormat; Name: 'SDirect2DOpenImageFileFailedFormat'),
    (Res: @SDirect2DStreamSeekFailedFormat; Name: 'SDirect2DStreamSeekFailedFormat'),
    (Res: @SDirect2DResourceNotFoundFormat; Name: 'SDirect2DResourceNotFoundFormat'),
    (Res: @SDirect2DFillRectBitmapCreateBrushFailed; Name: 'SDirect2DFillRectBitmapCreateBrushFailed'),
    (Res: @SDirect2DFillRectBitmapTiledCreateBrushFailed; Name: 'SDirect2DFillRectBitmapTiledCreateBrushFailed'),
    (Res: @SDirect2DBuildShadowBitmapEndDrawFailedFormat; Name: 'SDirect2DBuildShadowBitmapEndDrawFailedFormat'),
    (Res: @SDirect2DShadowBitmapBakeFailedFormat; Name: 'SDirect2DShadowBitmapBakeFailedFormat'),
    (Res: @SDirect2DTextLayoutCreateFormatFailedFormat; Name: 'SDirect2DTextLayoutCreateFormatFailedFormat'),
    (Res: @SDirect2DTextLayoutCreateLayoutFailed; Name: 'SDirect2DTextLayoutCreateLayoutFailed')
  );
  CSCEditMenuItems: array[0..5] of TSCResStringItem = (
    (Res: @SEditMenuUndo; Name: 'SEditMenuUndo'),
    (Res: @SEditMenuCut; Name: 'SEditMenuCut'),
    (Res: @SEditMenuCopy; Name: 'SEditMenuCopy'),
    (Res: @SEditMenuPaste; Name: 'SEditMenuPaste'),
    (Res: @SEditMenuDelete; Name: 'SEditMenuDelete'),
    (Res: @SEditMenuSelectAll; Name: 'SEditMenuSelectAll')
  );
  CSCFontDialogItems: array[0..0] of TSCResStringItem = (
    (Res: @SFontDialogPreviewText; Name: 'SFontDialogPreviewText')
  );
  CSCFormItems: array[0..3] of TSCResStringItem = (
    (Res: @SFormAccMoreItemsFormat; Name: 'SFormAccMoreItemsFormat'),
    (Res: @SFormAccValueNo; Name: 'SFormAccValueNo'),
    (Res: @SFormAccValueEmpty; Name: 'SFormAccValueEmpty'),
    (Res: @SFormCaptionButtonsUnsupportedFormat; Name: 'SFormCaptionButtonsUnsupportedFormat')
  );
  CSCGhostWindowItems: array[0..2] of TSCResStringItem = (
    (Res: @SGhostWindowCreateDIBFailed; Name: 'SGhostWindowCreateDIBFailed'),
    (Res: @SGhostWindowCreateDCFailed; Name: 'SGhostWindowCreateDCFailed'),
    (Res: @SGhostWindowCreateWindowFailed; Name: 'SGhostWindowCreateWindowFailed')
  );
  CSCHelpDocItems: array[0..8] of TSCResStringItem = (
    (Res: @SC_HELP_SEE_CAPTION; Name: 'SC_HELP_SEE_CAPTION'),
    (Res: @SHelpDocReadFailedFormat; Name: 'SHelpDocReadFailedFormat'),
    (Res: @SHelpDocNoEntriesFormat; Name: 'SHelpDocNoEntriesFormat'),
    (Res: @SHelpDocEntryNotObjectFormat; Name: 'SHelpDocEntryNotObjectFormat'),
    (Res: @SHelpDocEntryTextNotStringFormat; Name: 'SHelpDocEntryTextNotStringFormat'),
    (Res: @SHelpDocEntrySeeNotStringFormat; Name: 'SHelpDocEntrySeeNotStringFormat'),
    (Res: @SHelpDocEntryUpdatedNotStringFormat; Name: 'SHelpDocEntryUpdatedNotStringFormat'),
    (Res: @SHelpDocEntryUnknownStateFormat; Name: 'SHelpDocEntryUnknownStateFormat'),
    (Res: @SHelpDocEntryUnknownSourceFormat; Name: 'SHelpDocEntryUnknownSourceFormat')
  );
  CSCImageBoxItems: array[0..6] of TSCResStringItem = (
    (Res: @SImageBoxReencodeFailedFormat; Name: 'SImageBoxReencodeFailedFormat'),
    (Res: @SImageBoxFilter; Name: 'SImageBoxFilter'),
    (Res: @SImageBoxUrlLoadHttpFailedFormat; Name: 'SImageBoxUrlLoadHttpFailedFormat'),
    (Res: @SImageBoxUrlLoadEmptyBodyFormat; Name: 'SImageBoxUrlLoadEmptyBodyFormat'),
    (Res: @SImageBoxUrlLoadFailedFormat; Name: 'SImageBoxUrlLoadFailedFormat'),
    (Res: @SImageBoxClipboardCopyFailedFormat; Name: 'SImageBoxClipboardCopyFailedFormat'),
    (Res: @SImageBoxClipboardPasteFailedFormat; Name: 'SImageBoxClipboardPasteFailedFormat')
  );
  CSCLabelsItems: array[0..0] of TSCResStringItem = (
    (Res: @SLabelsHelpKindInternalFormat; Name: 'SLabelsHelpKindInternalFormat')
  );
  CSCManualItems: array[0..5] of TSCResStringItem = (
    (Res: @SManualAnchorMapReadFailedFormat; Name: 'SManualAnchorMapReadFailedFormat'),
    (Res: @SManualViewerLaunchFailedFormat; Name: 'SManualViewerLaunchFailedFormat'),
    (Res: @SManualNotInstalledFormat; Name: 'SManualNotInstalledFormat'),
    (Res: @SManualNoViewerOpenBrowser; Name: 'SManualNoViewerOpenBrowser'),
    (Res: @SManualOpenFormat; Name: 'SManualOpenFormat'),
    (Res: @SManualFindFormat; Name: 'SManualFindFormat')
  );
  CSCMermaidItems: array[0..3] of TSCResStringItem = (
    (Res: @SMermaidEntryMissingFormat; Name: 'SMermaidEntryMissingFormat'),
    (Res: @SMermaidLoadFailedFormat; Name: 'SMermaidLoadFailedFormat'),
    (Res: @SMermaidBadImage; Name: 'SMermaidBadImage'),
    (Res: @SMermaidBadArgs; Name: 'SMermaidBadArgs')
  );
  CSCMonthCalendarItems: array[0..13] of TSCResStringItem = (
    (Res: @SMonthCalendarInfoCaptionFormat; Name: 'SMonthCalendarInfoCaptionFormat'),
    (Res: @SMonthCalendarYearMonthTitleFormat; Name: 'SMonthCalendarYearMonthTitleFormat'),
    (Res: @SMonthCalendarYearTitleFormat; Name: 'SMonthCalendarYearTitleFormat'),
    (Res: @SMonthCalendarMonthCellFormat; Name: 'SMonthCalendarMonthCellFormat'),
    (Res: @SMonthCalendarLunarMonthFormat; Name: 'SMonthCalendarLunarMonthFormat'),
    (Res: @SMonthCalendarLunarLeapMonthFormat; Name: 'SMonthCalendarLunarLeapMonthFormat'),
    (Res: @SMonthCalendarTodaySuffix; Name: 'SMonthCalendarTodaySuffix'),
    (Res: @SMonthCalendarWeekDaySun; Name: 'SMonthCalendarWeekDaySun'),
    (Res: @SMonthCalendarWeekDayMon; Name: 'SMonthCalendarWeekDayMon'),
    (Res: @SMonthCalendarWeekDayTue; Name: 'SMonthCalendarWeekDayTue'),
    (Res: @SMonthCalendarWeekDayWed; Name: 'SMonthCalendarWeekDayWed'),
    (Res: @SMonthCalendarWeekDayThu; Name: 'SMonthCalendarWeekDayThu'),
    (Res: @SMonthCalendarWeekDayFri; Name: 'SMonthCalendarWeekDayFri'),
    (Res: @SMonthCalendarWeekDaySat; Name: 'SMonthCalendarWeekDaySat')
  );
  CSCPrintItems: array[0..5] of TSCResStringItem = (
    (Res: @SPrintPageRenderFailedBeginDrawRejected; Name: 'SPrintPageRenderFailedBeginDrawRejected'),
    (Res: @SPrintNoPermissionProviderUnverified; Name: 'SPrintNoPermissionProviderUnverified'),
    (Res: @SPrintPermissionDeniedFormat; Name: 'SPrintPermissionDeniedFormat'),
    (Res: @SPrintPermissionQueryFailedFormat; Name: 'SPrintPermissionQueryFailedFormat'),
    (Res: @SPrintPolicyWatermarkSetFormat; Name: 'SPrintPolicyWatermarkSetFormat'),
    (Res: @SPrintPolicyWatermarkOverridesJobFormat; Name: 'SPrintPolicyWatermarkOverridesJobFormat')
  );
  CSCPrintExportItems: array[0..3] of TSCResStringItem = (
    (Res: @SPrintExportNoPages; Name: 'SPrintExportNoPages'),
    (Res: @SPrintExportDoneFormat; Name: 'SPrintExportDoneFormat'),
    (Res: @SPrintExportImagePngCaption; Name: 'SPrintExportImagePngCaption'),
    (Res: @SPrintExportDialogFilter; Name: 'SPrintExportDialogFilter')
  );
  CSCPrintPreviewItems: array[0..2] of TSCResStringItem = (
    (Res: @SPrintPreviewExpandHookFailedFormat; Name: 'SPrintPreviewExpandHookFailedFormat'),
    (Res: @SPrintPreviewPageViewDescriptionFormat; Name: 'SPrintPreviewPageViewDescriptionFormat'),
    (Res: @SPrintPreviewThumbViewDescriptionFormat; Name: 'SPrintPreviewThumbViewDescriptionFormat')
  );
  CSCRaTeXItems: array[0..3] of TSCResStringItem = (
    (Res: @SRaTeXEntryMissingFormat; Name: 'SRaTeXEntryMissingFormat'),
    (Res: @SRaTeXLoadFailedFormat; Name: 'SRaTeXLoadFailedFormat'),
    (Res: @SRaTeXBadImage; Name: 'SRaTeXBadImage'),
    (Res: @SRaTeXBadArgs; Name: 'SRaTeXBadArgs')
  );
  CSCSearchBoxItems: array[0..1] of TSCResStringItem = (
    (Res: @SSearchBoxAutoCompleteDebugFormat; Name: 'SSearchBoxAutoCompleteDebugFormat'),
    (Res: @SSearchBoxAutoCompleteShowFailedFormat; Name: 'SSearchBoxAutoCompleteShowFailedFormat')
  );
  CSCSearchSuggestItems: array[0..0] of TSCResStringItem = (
    (Res: @SSearchSuggestPopupShowDebugFormat; Name: 'SSearchSuggestPopupShowDebugFormat')
  );
  CSCShellLoginCaptionItems: array[0..3] of TSCResStringItem = (
    (Res: @SLoginCaptionSignInItem; Name: 'SLoginCaptionSignInItem'),
    (Res: @SLoginCaptionManageButton; Name: 'SLoginCaptionManageButton'),
    (Res: @SLoginCaptionLogoutButton; Name: 'SLoginCaptionLogoutButton'),
    (Res: @SLoginCaptionAccountKeyFormat; Name: 'SLoginCaptionAccountKeyFormat')
  );
  CSCShellLoginItems: array[0..7] of TSCResStringItem = (
    (Res: @SLoginDialogTitle; Name: 'SLoginDialogTitle'),
    (Res: @SLoginDialogUserId; Name: 'SLoginDialogUserId'),
    (Res: @SLoginDialogPassword; Name: 'SLoginDialogPassword'),
    (Res: @SLoginDialogUserIdEmpty; Name: 'SLoginDialogUserIdEmpty'),
    (Res: @SLoginDialogPasswordEmpty; Name: 'SLoginDialogPasswordEmpty'),
    (Res: @SLoginDialogRejected; Name: 'SLoginDialogRejected'),
    (Res: @SLoginAuthenticateMissing; Name: 'SLoginAuthenticateMissing'),
    (Res: @SLoginDialogClassMissing; Name: 'SLoginDialogClassMissing')
  );
  CSCStatusBarItems: array[0..1] of TSCResStringItem = (
    (Res: @SStatusBarZoomResetToFormat; Name: 'SStatusBarZoomResetToFormat'),
    (Res: @SStatusBarZoomResetTo100; Name: 'SStatusBarZoomResetTo100')
  );
  CSCStyleItems: array[0..24] of TSCResStringItem = (
    (Res: @SStylePartAlphaUnsupportedFormat; Name: 'SStylePartAlphaUnsupportedFormat'),
    (Res: @SStyleUnknownBackgroundFormat; Name: 'SStyleUnknownBackgroundFormat'),
    (Res: @SStyleUnknownColorFormat; Name: 'SStyleUnknownColorFormat'),
    (Res: @SStyleUnknownBorderColorFormat; Name: 'SStyleUnknownBorderColorFormat'),
    (Res: @SStyleUnknownBorderWidthFormat; Name: 'SStyleUnknownBorderWidthFormat'),
    (Res: @SStyleUnknownBorderRadiusFormat; Name: 'SStyleUnknownBorderRadiusFormat'),
    (Res: @SStyleUnknownFontSizeFormat; Name: 'SStyleUnknownFontSizeFormat'),
    (Res: @SStyleUnsupportedFontWeightFormat; Name: 'SStyleUnsupportedFontWeightFormat'),
    (Res: @SStyleUnsupportedFontStyleFormat; Name: 'SStyleUnsupportedFontStyleFormat'),
    (Res: @SStylePaddingNotRenderedYet; Name: 'SStylePaddingNotRenderedYet'),
    (Res: @SStyleUnknownPaddingFormat; Name: 'SStyleUnknownPaddingFormat'),
    (Res: @SStyleUnknownPaddingLeftFormat; Name: 'SStyleUnknownPaddingLeftFormat'),
    (Res: @SStyleUnknownPaddingTopFormat; Name: 'SStyleUnknownPaddingTopFormat'),
    (Res: @SStyleUnknownPaddingRightFormat; Name: 'SStyleUnknownPaddingRightFormat'),
    (Res: @SStyleUnknownPaddingBottomFormat; Name: 'SStyleUnknownPaddingBottomFormat'),
    (Res: @SStyleUnknownPropertyFormat; Name: 'SStyleUnknownPropertyFormat'),
    (Res: @SStyleCompoundSelectorUnsupportedFormat; Name: 'SStyleCompoundSelectorUnsupportedFormat'),
    (Res: @SStyleCombinatorSelectorUnsupportedFormat; Name: 'SStyleCombinatorSelectorUnsupportedFormat'),
    (Res: @SStyleEmptyPartNameFormat; Name: 'SStyleEmptyPartNameFormat'),
    (Res: @SStyleDuplicatePartSeparatorFormat; Name: 'SStyleDuplicatePartSeparatorFormat'),
    (Res: @SStyleInvalidPartNameFormat; Name: 'SStyleInvalidPartNameFormat'),
    (Res: @SStyleUnknownStateFormat; Name: 'SStyleUnknownStateFormat'),
    (Res: @SStyleInvalidTypeNameFormat; Name: 'SStyleInvalidTypeNameFormat'),
    (Res: @SStyleInvalidClassNameFormat; Name: 'SStyleInvalidClassNameFormat'),
    (Res: @SStyleUnregisteredPresetFormat; Name: 'SStyleUnregisteredPresetFormat')
  );
  CSCTableSizePickerItems: array[0..2] of TSCResStringItem = (
    (Res: @STableSizePickerTitle; Name: 'STableSizePickerTitle'),
    (Res: @STableSizePickerSizeFormat; Name: 'STableSizePickerSizeFormat'),
    (Res: @STableSizePickerUIAName; Name: 'STableSizePickerUIAName')
  );
  CSCThemeItems: array[0..125] of TSCResStringItem = (
    (Res: @SThemeTokenCanvasBg; Name: 'SThemeTokenCanvasBg'),
    (Res: @SThemeTokenDiffAddedLine; Name: 'SThemeTokenDiffAddedLine'),
    (Res: @SThemeTokenDiffAddedText; Name: 'SThemeTokenDiffAddedText'),
    (Res: @SThemeTokenDiffChanged; Name: 'SThemeTokenDiffChanged'),
    (Res: @SThemeTokenDiffHatch; Name: 'SThemeTokenDiffHatch'),
    (Res: @SThemeTokenDiffMoved; Name: 'SThemeTokenDiffMoved'),
    (Res: @SThemeTokenDiffRemovedLine; Name: 'SThemeTokenDiffRemovedLine'),
    (Res: @SThemeTokenDiffRemovedText; Name: 'SThemeTokenDiffRemovedText'),
    (Res: @SThemeTokenDockCaptionBg; Name: 'SThemeTokenDockCaptionBg'),
    (Res: @SThemeTokenCaptionBgInactive; Name: 'SThemeTokenCaptionBgInactive'),
    (Res: @SThemeTokenGridBg; Name: 'SThemeTokenGridBg'),
    (Res: @SThemeTokenGridRowAltBg; Name: 'SThemeTokenGridRowAltBg'),
    (Res: @SThemeTokenGridRowHoverBg; Name: 'SThemeTokenGridRowHoverBg'),
    (Res: @SThemeTokenGridRowSelectedBg; Name: 'SThemeTokenGridRowSelectedBg'),
    (Res: @SThemeTokenGridRowSelectedFg; Name: 'SThemeTokenGridRowSelectedFg'),
    (Res: @SThemeTokenGridRowInsertedBg; Name: 'SThemeTokenGridRowInsertedBg'),
    (Res: @SThemeTokenGridCellFg; Name: 'SThemeTokenGridCellFg'),
    (Res: @SThemeTokenGridCellDeletedFg; Name: 'SThemeTokenGridCellDeletedFg'),
    (Res: @SThemeTokenGridCellModifiedBg; Name: 'SThemeTokenGridCellModifiedBg'),
    (Res: @SThemeTokenGridCellNullBg; Name: 'SThemeTokenGridCellNullBg'),
    (Res: @SThemeTokenGridCellNullFg; Name: 'SThemeTokenGridCellNullFg'),
    (Res: @SThemeTokenGridLine; Name: 'SThemeTokenGridLine'),
    (Res: @SThemeTokenGridHeaderBg; Name: 'SThemeTokenGridHeaderBg'),
    (Res: @SThemeTokenGridHeaderFg; Name: 'SThemeTokenGridHeaderFg'),
    (Res: @SThemeTokenGridHeaderLine; Name: 'SThemeTokenGridHeaderLine'),
    (Res: @SThemeTokenGridFocusBorder; Name: 'SThemeTokenGridFocusBorder'),
    (Res: @SThemeTokenGridIndicatorModified; Name: 'SThemeTokenGridIndicatorModified'),
    (Res: @SThemeTokenGridEditorBg; Name: 'SThemeTokenGridEditorBg'),
    (Res: @SThemeTokenGridEditorFg; Name: 'SThemeTokenGridEditorFg'),
    (Res: @SThemeTokenGridNavbarBg; Name: 'SThemeTokenGridNavbarBg'),
    (Res: @SThemeTokenGridNavbarBorder; Name: 'SThemeTokenGridNavbarBorder'),
    (Res: @SThemeTokenGridNavbarFg; Name: 'SThemeTokenGridNavbarFg'),
    (Res: @SThemeTokenNavBg; Name: 'SThemeTokenNavBg'),
    (Res: @SThemeTokenNavItemFg; Name: 'SThemeTokenNavItemFg'),
    (Res: @SThemeTokenNavItemHoverBg; Name: 'SThemeTokenNavItemHoverBg'),
    (Res: @SThemeTokenNavItemSelectedBg; Name: 'SThemeTokenNavItemSelectedBg'),
    (Res: @SThemeTokenNavItemSelectedFg; Name: 'SThemeTokenNavItemSelectedFg'),
    (Res: @SThemeTokenNavGroupFg; Name: 'SThemeTokenNavGroupFg'),
    (Res: @SThemeTokenNavAccent; Name: 'SThemeTokenNavAccent'),
    (Res: @SThemeTokenNavBadgeBg; Name: 'SThemeTokenNavBadgeBg'),
    (Res: @SThemeTokenNavBadgeFg; Name: 'SThemeTokenNavBadgeFg'),
    (Res: @SThemeTokenNavSearchBg; Name: 'SThemeTokenNavSearchBg'),
    (Res: @SThemeTokenNavSearchMatch; Name: 'SThemeTokenNavSearchMatch'),
    (Res: @SThemeTokenNavResizeBar; Name: 'SThemeTokenNavResizeBar'),
    (Res: @SThemeTokenTabActiveFg; Name: 'SThemeTokenTabActiveFg'),
    (Res: @SThemeTokenTabInactiveFg; Name: 'SThemeTokenTabInactiveFg'),
    (Res: @SThemeTokenTabBorder; Name: 'SThemeTokenTabBorder'),
    (Res: @SThemeTokenSplitterLine; Name: 'SThemeTokenSplitterLine'),
    (Res: @SThemeTokenSplitterHover; Name: 'SThemeTokenSplitterHover'),
    (Res: @SThemeTokenScrollbarTrack; Name: 'SThemeTokenScrollbarTrack'),
    (Res: @SThemeTokenScrollbarThumb; Name: 'SThemeTokenScrollbarThumb'),
    (Res: @SThemeTokenScrollbarThumbHover; Name: 'SThemeTokenScrollbarThumbHover'),
    (Res: @SThemeTokenScrollbarButton; Name: 'SThemeTokenScrollbarButton'),
    (Res: @SThemeTokenScrollbarThumbPressed; Name: 'SThemeTokenScrollbarThumbPressed'),
    (Res: @SThemeTokenMenuBg; Name: 'SThemeTokenMenuBg'),
    (Res: @SThemeTokenMenuItemFg; Name: 'SThemeTokenMenuItemFg'),
    (Res: @SThemeTokenMenuItemHoverBg; Name: 'SThemeTokenMenuItemHoverBg'),
    (Res: @SThemeTokenMenuItemDisabledFg; Name: 'SThemeTokenMenuItemDisabledFg'),
    (Res: @SThemeTokenMenuSeparator; Name: 'SThemeTokenMenuSeparator'),
    (Res: @SThemeTokenInputBg; Name: 'SThemeTokenInputBg'),
    (Res: @SThemeTokenInputFg; Name: 'SThemeTokenInputFg'),
    (Res: @SThemeTokenInputBorder; Name: 'SThemeTokenInputBorder'),
    (Res: @SThemeTokenInputBorderFocus; Name: 'SThemeTokenInputBorderFocus'),
    (Res: @SThemeTokenInputBorderHover; Name: 'SThemeTokenInputBorderHover'),
    (Res: @SThemeTokenInputPlaceholder; Name: 'SThemeTokenInputPlaceholder'),
    (Res: @SThemeTokenButtonFg; Name: 'SThemeTokenButtonFg'),
    (Res: @SThemeTokenButtonBorder; Name: 'SThemeTokenButtonBorder'),
    (Res: @SThemeTokenButtonDisabledBg; Name: 'SThemeTokenButtonDisabledBg'),
    (Res: @SThemeTokenButtonDisabledFg; Name: 'SThemeTokenButtonDisabledFg'),
    (Res: @SThemeTokenButtonDefaultBg; Name: 'SThemeTokenButtonDefaultBg'),
    (Res: @SThemeTokenButtonDefaultFg; Name: 'SThemeTokenButtonDefaultFg'),
    (Res: @SThemeTokenButtonDefaultBorder; Name: 'SThemeTokenButtonDefaultBorder'),
    (Res: @SThemeTokenFocus; Name: 'SThemeTokenFocus'),
    (Res: @SThemeTokenRequiredMark; Name: 'SThemeTokenRequiredMark'),
    (Res: @SThemeTokenRequiredBorder; Name: 'SThemeTokenRequiredBorder'),
    (Res: @SThemeTokenStatusbarBg; Name: 'SThemeTokenStatusbarBg'),
    (Res: @SThemeTokenStatusbarFg; Name: 'SThemeTokenStatusbarFg'),
    (Res: @SThemeTokenStatusbarFgDim; Name: 'SThemeTokenStatusbarFgDim'),
    (Res: @SThemeTokenStatusbarBorder; Name: 'SThemeTokenStatusbarBorder'),
    (Res: @SThemeTokenTooltipBg; Name: 'SThemeTokenTooltipBg'),
    (Res: @SThemeTokenTooltipFg; Name: 'SThemeTokenTooltipFg'),
    (Res: @SThemeTokenTooltipBorder; Name: 'SThemeTokenTooltipBorder'),
    (Res: @SThemeTokenInspectorBg; Name: 'SThemeTokenInspectorBg'),
    (Res: @SThemeTokenInspectorSplitter; Name: 'SThemeTokenInspectorSplitter'),
    (Res: @SThemeTokenInspectorGrid; Name: 'SThemeTokenInspectorGrid'),
    (Res: @SThemeTokenInspectorGutter; Name: 'SThemeTokenInspectorGutter'),
    (Res: @SThemeTokenInspectorGutterEdge; Name: 'SThemeTokenInspectorGutterEdge'),
    (Res: @SThemeTokenInspectorHeaderBg; Name: 'SThemeTokenInspectorHeaderBg'),
    (Res: @SThemeTokenInspectorHeaderFg; Name: 'SThemeTokenInspectorHeaderFg'),
    (Res: @SThemeTokenInspectorCategory; Name: 'SThemeTokenInspectorCategory'),
    (Res: @SThemeTokenInspectorSelected; Name: 'SThemeTokenInspectorSelected'),
    (Res: @SThemeTokenInspectorHot; Name: 'SThemeTokenInspectorHot'),
    (Res: @SThemeTokenInspectorName; Name: 'SThemeTokenInspectorName'),
    (Res: @SThemeTokenInspectorReadonly; Name: 'SThemeTokenInspectorReadonly'),
    (Res: @SThemeTokenInspectorSubprop; Name: 'SThemeTokenInspectorSubprop'),
    (Res: @SThemeTokenInspectorValue; Name: 'SThemeTokenInspectorValue'),
    (Res: @SThemeTokenInspectorValueNondefault; Name: 'SThemeTokenInspectorValueNondefault'),
    (Res: @SThemeTokenInspectorChipBorder; Name: 'SThemeTokenInspectorChipBorder'),
    (Res: @SThemeTokenInspectorTabActive; Name: 'SThemeTokenInspectorTabActive'),
    (Res: @SThemeTokenInspectorTabInactive; Name: 'SThemeTokenInspectorTabInactive'),
    (Res: @SThemeTokenInspectorTabFg; Name: 'SThemeTokenInspectorTabFg'),
    (Res: @SThemeTokenChartPaperBg; Name: 'SThemeTokenChartPaperBg'),
    (Res: @SThemeTokenChartPlotBg; Name: 'SThemeTokenChartPlotBg'),
    (Res: @SThemeTokenChartAxis; Name: 'SThemeTokenChartAxis'),
    (Res: @SThemeTokenChartGrid; Name: 'SThemeTokenChartGrid'),
    (Res: @SThemeTokenChartLabel; Name: 'SThemeTokenChartLabel'),
    (Res: @SThemeTokenChartTitle; Name: 'SThemeTokenChartTitle'),
    (Res: @SThemeTokenChartSubtitle; Name: 'SThemeTokenChartSubtitle'),
    (Res: @SThemeTokenChartBorder; Name: 'SThemeTokenChartBorder'),
    (Res: @SThemeTokenChartLegendFg; Name: 'SThemeTokenChartLegendFg'),
    (Res: @SThemeTokenChartLegendBorder; Name: 'SThemeTokenChartLegendBorder'),
    (Res: @SThemeTokenContentBg; Name: 'SThemeTokenContentBg'),
    (Res: @SThemeTokenContentTitleBg; Name: 'SThemeTokenContentTitleBg'),
    (Res: @SThemeTokenContentTitleFg; Name: 'SThemeTokenContentTitleFg'),
    (Res: @SThemeTokenContentDescFg; Name: 'SThemeTokenContentDescFg'),
    (Res: @SThemeTokenContentDivider; Name: 'SThemeTokenContentDivider'),
    (Res: @SThemeTokenToggleFg; Name: 'SThemeTokenToggleFg'),
    (Res: @SThemeTokenToggleBorder; Name: 'SThemeTokenToggleBorder'),
    (Res: @SThemeTokenToggleHoverBg; Name: 'SThemeTokenToggleHoverBg'),
    (Res: @SThemeTokenSplitpanelHeaderBg; Name: 'SThemeTokenSplitpanelHeaderBg'),
    (Res: @SThemeTokenSplitpanelHeaderFg; Name: 'SThemeTokenSplitpanelHeaderFg'),
    (Res: @SThemeTokenSplitpanelFooterBg; Name: 'SThemeTokenSplitpanelFooterBg'),
    (Res: @SThemeTokenSplitpanelFooterFg; Name: 'SThemeTokenSplitpanelFooterFg'),
    (Res: @SThemeTokenSplitpanelDivider; Name: 'SThemeTokenSplitpanelDivider'),
    (Res: @SThemeTokenSplitpanelPaneBg; Name: 'SThemeTokenSplitpanelPaneBg'),
    (Res: @SThemeVariantRegisterFailedFormat; Name: 'SThemeVariantRegisterFailedFormat')
  );

procedure Register;
begin
  SCRegisterResStrings('SCAnimate', CSCAnimateItems);
  SCRegisterResStrings('SCBar', CSCBarItems);
  SCRegisterResStrings('SCBarBase', CSCBarBaseItems);
  SCRegisterResStrings('SCBase', CSCBaseItems);
  SCRegisterResStrings('SCButtonEdit', CSCButtonEditItems);
  SCRegisterResStrings('SCButtons', CSCButtonsItems);
  SCRegisterResStrings('SCColorPicker', CSCColorPickerItems);
  SCRegisterResStrings('SCCommand', CSCCommandItems);
  SCRegisterResStrings('SCD2DBitmap', CSCD2DBitmapItems);
  SCRegisterResStrings('SCD2DHwnd', CSCD2DHwndItems);
  SCRegisterResStrings('SCDateTimePicker', CSCDateTimePickerItems);
  SCRegisterResStrings('SCDialogFooter', CSCDialogFooterItems);
  SCRegisterResStrings('SCDirect2D', CSCDirect2DItems);
  SCRegisterResStrings('SCEditMenu', CSCEditMenuItems);
  SCRegisterResStrings('SCFontDialog', CSCFontDialogItems);
  SCRegisterResStrings('SCForm', CSCFormItems);
  SCRegisterResStrings('SCGhostWindow', CSCGhostWindowItems);
  SCRegisterResStrings('SCHelp.Doc', CSCHelpDocItems);
  SCRegisterResStrings('SCImageBox', CSCImageBoxItems);
  SCRegisterResStrings('SCLabels', CSCLabelsItems);
  SCRegisterResStrings('SCManual', CSCManualItems);
  SCRegisterResStrings('SCMermaid', CSCMermaidItems);
  SCRegisterResStrings('SCMonthCalendar', CSCMonthCalendarItems);
  SCRegisterResStrings('SCPrint', CSCPrintItems);
  SCRegisterResStrings('SCPrintExport', CSCPrintExportItems);
  SCRegisterResStrings('SCPrintPreview', CSCPrintPreviewItems);
  SCRegisterResStrings('SCRaTeX', CSCRaTeXItems);
  SCRegisterResStrings('SCSearchBox', CSCSearchBoxItems);
  SCRegisterResStrings('SCSearchSuggest', CSCSearchSuggestItems);
  SCRegisterResStrings('SCShellLogin.Caption', CSCShellLoginCaptionItems);
  SCRegisterResStrings('SCShellLogin', CSCShellLoginItems);
  SCRegisterResStrings('SCStatusBar', CSCStatusBarItems);
  SCRegisterResStrings('SCStyle', CSCStyleItems);
  SCRegisterResStrings('SCTableSizePicker', CSCTableSizePickerItems);
  SCRegisterResStrings('SCTheme', CSCThemeItems);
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
