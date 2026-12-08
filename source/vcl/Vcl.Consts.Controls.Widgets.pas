{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Vcl.Consts.Controls.Widgets;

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
  Vcl.BarContainer,
  Vcl.BarCustomize,
  Vcl.Dock.Layout,
  Vcl.Dock.Manager,
  Vcl.Downloader,
  Vcl.FormContainer,
  Vcl.MainForm,
  Vcl.MarkdownViewer,
  Vcl.ModuleManager,
  Vcl.NavView,
  Vcl.PaintBox,
  Vcl.PaintBox.Script,
  Vcl.RangeSlider,
  Vcl.SettingsModel,
  Vcl.Shell.ShellCtrls,
  Vcl.ThumbView,
  Vcl.TreeView,
  Vcl.Edge,
  Vcl.Workbench;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCBarContainerItems: array[0..0] of TResStringItem;
  CSCBarCustomizeItems: array[0..5] of TResStringItem;
  CSCDockLayoutItems: array[0..11] of TResStringItem;
  CSCDockManagerItems: array[0..3] of TResStringItem;
  CSCDownloaderItems: array[0..3] of TResStringItem;
  CSCFormContainerItems: array[0..3] of TResStringItem;
  CSCMainFormItems: array[0..2] of TResStringItem;
  CSCMarkdownViewerItems: array[0..23] of TResStringItem;
  CSCModuleManagerItems: array[0..2] of TResStringItem;
  CSCNavViewItems: array[0..3] of TResStringItem;
  CSCPaintBoxItems: array[0..1] of TResStringItem;
  CSCPaintBoxScriptItems: array[0..4] of TResStringItem;
  CSCRangeSliderItems: array[0..1] of TResStringItem;
  CSCSettingsModelItems: array[0..0] of TResStringItem;
  CSCShellCoreItems: array[0..0] of TResStringItem;
  CSCThumbViewItems: array[0..1] of TResStringItem;
  CSCTreeViewItems: array[0..4] of TResStringItem;
  CSCWebViewItems: array[0..13] of TResStringItem;
  CSCWorkbenchItems: array[0..8] of TResStringItem;

procedure FillTables;
begin
  CSCBarContainerItems[0].Res := @SBarContainerToolbarNoNameExcludedFormat; CSCBarContainerItems[0].Name := 'SBarContainerToolbarNoNameExcludedFormat';
  CSCBarCustomizeItems[0].Res := @SBarCustomizeTitle; CSCBarCustomizeItems[0].Name := 'SBarCustomizeTitle';
  CSCBarCustomizeItems[1].Res := @SBarCustomizeResetToDefaultCaption; CSCBarCustomizeItems[1].Name := 'SBarCustomizeResetToDefaultCaption';
  CSCBarCustomizeItems[2].Res := @SBarCustomizeLeftCapCaption; CSCBarCustomizeItems[2].Name := 'SBarCustomizeLeftCapCaption';
  CSCBarCustomizeItems[3].Res := @SBarCustomizeUpButtonHint; CSCBarCustomizeItems[3].Name := 'SBarCustomizeUpButtonHint';
  CSCBarCustomizeItems[4].Res := @SBarCustomizeDownButtonHint; CSCBarCustomizeItems[4].Name := 'SBarCustomizeDownButtonHint';
  CSCBarCustomizeItems[5].Res := @SBarCustomizeRightCapCaption; CSCBarCustomizeItems[5].Name := 'SBarCustomizeRightCapCaption';
  CSCDockLayoutItems[0].Res := @SDockChildNodeNil; CSCDockLayoutItems[0].Name := 'SDockChildNodeNil';
  CSCDockLayoutItems[1].Res := @SDockRootAlreadySplit; CSCDockLayoutItems[1].Name := 'SDockRootAlreadySplit';
  CSCDockLayoutItems[2].Res := @SDockAnchorNodeNil; CSCDockLayoutItems[2].Name := 'SDockAnchorNodeNil';
  CSCDockLayoutItems[3].Res := @SDockAnchorMustBeLeaf; CSCDockLayoutItems[3].Name := 'SDockAnchorMustBeLeaf';
  CSCDockLayoutItems[4].Res := @SDockEdgeAreaRequired; CSCDockLayoutItems[4].Name := 'SDockEdgeAreaRequired';
  CSCDockLayoutItems[5].Res := @SLayoutJsonNodeEmpty; CSCDockLayoutItems[5].Name := 'SLayoutJsonNodeEmpty';
  CSCDockLayoutItems[6].Res := @SLayoutSplitNodeNoChildren; CSCDockLayoutItems[6].Name := 'SLayoutSplitNodeNoChildren';
  CSCDockLayoutItems[7].Res := @SLayoutJsonEmpty; CSCDockLayoutItems[7].Name := 'SLayoutJsonEmpty';
  CSCDockLayoutItems[8].Res := @SLayoutJsonNoRoot; CSCDockLayoutItems[8].Name := 'SLayoutJsonNoRoot';
  CSCDockLayoutItems[9].Res := @SLayoutJsonParseFailed; CSCDockLayoutItems[9].Name := 'SLayoutJsonParseFailed';
  CSCDockLayoutItems[10].Res := @SLayoutJsonParseFailedGeneric; CSCDockLayoutItems[10].Name := 'SLayoutJsonParseFailedGeneric';
  CSCDockLayoutItems[11].Res := @SLayoutJsonRootNotObject; CSCDockLayoutItems[11].Name := 'SLayoutJsonRootNotObject';
  CSCDockManagerItems[0].Res := @SDockHostNil; CSCDockManagerItems[0].Name := 'SDockHostNil';
  CSCDockManagerItems[1].Res := @SDockPanelIdEmpty; CSCDockManagerItems[1].Name := 'SDockPanelIdEmpty';
  CSCDockManagerItems[2].Res := @SDockAnchorPanelNotFound; CSCDockManagerItems[2].Name := 'SDockAnchorPanelNotFound';
  CSCDockManagerItems[3].Res := @SDockLayoutsParseFailed; CSCDockManagerItems[3].Name := 'SDockLayoutsParseFailed';
  CSCDownloaderItems[0].Res := @SDownloadDirCreateFailed; CSCDownloaderItems[0].Name := 'SDownloadDirCreateFailed';
  CSCDownloaderItems[1].Res := @SDownloadFailed; CSCDownloaderItems[1].Name := 'SDownloadFailed';
  CSCDownloaderItems[2].Res := @SDownloadSha256Mismatch; CSCDownloaderItems[2].Name := 'SDownloadSha256Mismatch';
  CSCDownloaderItems[3].Res := @SDownloadReplaceFailed; CSCDownloaderItems[3].Name := 'SDownloadReplaceFailed';
  CSCFormContainerItems[0].Res := @SClassNameEmpty; CSCFormContainerItems[0].Name := 'SClassNameEmpty';
  CSCFormContainerItems[1].Res := @SClassNotRegistered; CSCFormContainerItems[1].Name := 'SClassNotRegistered';
  CSCFormContainerItems[2].Res := @SNotDescendantOf; CSCFormContainerItems[2].Name := 'SNotDescendantOf';
  CSCFormContainerItems[3].Res := @SNotFormOrFrame; CSCFormContainerItems[3].Name := 'SNotFormOrFrame';
  CSCMainFormItems[0].Res := @SMainFormSettingsButtonHint; CSCMainFormItems[0].Name := 'SMainFormSettingsButtonHint';
  CSCMainFormItems[1].Res := @SMainFormHelpButton; CSCMainFormItems[1].Name := 'SMainFormHelpButton';
  CSCMainFormItems[2].Res := @SMainFormHelpButtonDesc; CSCMainFormItems[2].Name := 'SMainFormHelpButtonDesc';
  CSCMarkdownViewerItems[0].Res := @SMarkdownViewerBundleReadFailedFormat; CSCMarkdownViewerItems[0].Name := 'SMarkdownViewerBundleReadFailedFormat';
  CSCMarkdownViewerItems[1].Res := @SMarkdownViewerNoWebView2Runtime; CSCMarkdownViewerItems[1].Name := 'SMarkdownViewerNoWebView2Runtime';
  CSCMarkdownViewerItems[2].Res := @SMarkdownViewerPageReady; CSCMarkdownViewerItems[2].Name := 'SMarkdownViewerPageReady';
  CSCMarkdownViewerItems[3].Res := @SMarkdownViewerBundleProbeSucceeded; CSCMarkdownViewerItems[3].Name := 'SMarkdownViewerBundleProbeSucceeded';
  CSCMarkdownViewerItems[4].Res := @SMarkdownViewerBundleProbeFailedFormat; CSCMarkdownViewerItems[4].Name := 'SMarkdownViewerBundleProbeFailedFormat';
  CSCMarkdownViewerItems[5].Res := @SMarkdownViewerMessageParseFailedIgnored; CSCMarkdownViewerItems[5].Name := 'SMarkdownViewerMessageParseFailedIgnored';
  CSCMarkdownViewerItems[6].Res := @SMarkdownViewerDrawImageFailedFormat; CSCMarkdownViewerItems[6].Name := 'SMarkdownViewerDrawImageFailedFormat';
  CSCMarkdownViewerItems[7].Res := @SMarkdownViewerPageRenderFailedFormat; CSCMarkdownViewerItems[7].Name := 'SMarkdownViewerPageRenderFailedFormat';
  CSCMarkdownViewerItems[8].Res := @SMarkdownViewerDocumentRenderFailed; CSCMarkdownViewerItems[8].Name := 'SMarkdownViewerDocumentRenderFailed';
  CSCMarkdownViewerItems[9].Res := @SMarkdownViewerRenderDoneFormat; CSCMarkdownViewerItems[9].Name := 'SMarkdownViewerRenderDoneFormat';
  CSCMarkdownViewerItems[10].Res := @SMarkdownViewerImageBase64DecodeFailedFormat; CSCMarkdownViewerItems[10].Name := 'SMarkdownViewerImageBase64DecodeFailedFormat';
  CSCMarkdownViewerItems[11].Res := @SMarkdownViewerMessageHandlerExceptionFormat; CSCMarkdownViewerItems[11].Name := 'SMarkdownViewerMessageHandlerExceptionFormat';
  CSCMarkdownViewerItems[12].Res := @SMarkdownViewerBundleLoadBytesFormat; CSCMarkdownViewerItems[12].Name := 'SMarkdownViewerBundleLoadBytesFormat';
  CSCMarkdownViewerItems[13].Res := @SMarkdownViewerBundleResourceReadFailedFormat; CSCMarkdownViewerItems[13].Name := 'SMarkdownViewerBundleResourceReadFailedFormat';
  CSCMarkdownViewerItems[14].Res := @SMarkdownViewerEngineReadFailed; CSCMarkdownViewerItems[14].Name := 'SMarkdownViewerEngineReadFailed';
  CSCMarkdownViewerItems[15].Res := @SMarkdownViewerReinstallHint; CSCMarkdownViewerItems[15].Name := 'SMarkdownViewerReinstallHint';
  CSCMarkdownViewerItems[16].Res := @SMarkdownViewerImageBaseFormat; CSCMarkdownViewerItems[16].Name := 'SMarkdownViewerImageBaseFormat';
  CSCMarkdownViewerItems[17].Res := @SMarkdownViewerPreviewLaunchFailed; CSCMarkdownViewerItems[17].Name := 'SMarkdownViewerPreviewLaunchFailed';
  CSCMarkdownViewerItems[18].Res := @SMarkdownViewerEngineCrashedReopenHint; CSCMarkdownViewerItems[18].Name := 'SMarkdownViewerEngineCrashedReopenHint';
  CSCMarkdownViewerItems[19].Res := @SMarkdownViewerReloadingAfterCrash; CSCMarkdownViewerItems[19].Name := 'SMarkdownViewerReloadingAfterCrash';
  CSCMarkdownViewerItems[20].Res := @SMarkdownViewerRenderFailedNoticeFormat; CSCMarkdownViewerItems[20].Name := 'SMarkdownViewerRenderFailedNoticeFormat';
  CSCMarkdownViewerItems[21].Res := @SMarkdownViewerBundleDirIndexNotFoundFormat; CSCMarkdownViewerItems[21].Name := 'SMarkdownViewerBundleDirIndexNotFoundFormat';
  CSCMarkdownViewerItems[22].Res := @SMarkdownViewerReadyTimeoutFormat; CSCMarkdownViewerItems[22].Name := 'SMarkdownViewerReadyTimeoutFormat';
  CSCMarkdownViewerItems[23].Res := @SMarkdownViewerEngineTimeoutDetail; CSCMarkdownViewerItems[23].Name := 'SMarkdownViewerEngineTimeoutDetail';
  CSCModuleManagerItems[0].Res := @SModulePackageNotFound; CSCModuleManagerItems[0].Name := 'SModulePackageNotFound';
  CSCModuleManagerItems[1].Res := @SFormClassNotFound; CSCModuleManagerItems[1].Name := 'SFormClassNotFound';
  CSCModuleManagerItems[2].Res := @SScreenIdNotRegistered; CSCModuleManagerItems[2].Name := 'SScreenIdNotRegistered';
  CSCNavViewItems[0].Res := @SNavViewLoadFromJsonRootNotObject; CSCNavViewItems[0].Name := 'SNavViewLoadFromJsonRootNotObject';
  CSCNavViewItems[1].Res := @SNavViewLayoutJsonReadFailedFormat; CSCNavViewItems[1].Name := 'SNavViewLayoutJsonReadFailedFormat';
  CSCNavViewItems[2].Res := @SNavViewExpandCaption; CSCNavViewItems[2].Name := 'SNavViewExpandCaption';
  CSCNavViewItems[3].Res := @SNavViewCollapseCaption; CSCNavViewItems[3].Name := 'SNavViewCollapseCaption';
  CSCPaintBoxItems[0].Res := @SPaintBoxOffscreenRenderFailed; CSCPaintBoxItems[0].Name := 'SPaintBoxOffscreenRenderFailed';
  CSCPaintBoxItems[1].Res := @SPaintBoxPixelReadFailed; CSCPaintBoxItems[1].Name := 'SPaintBoxPixelReadFailed';
  CSCPaintBoxScriptItems[0].Res := @SScriptRuntimeCreateFailed; CSCPaintBoxScriptItems[0].Name := 'SScriptRuntimeCreateFailed';
  CSCPaintBoxScriptItems[1].Res := @SScriptContextCreateFailed; CSCPaintBoxScriptItems[1].Name := 'SScriptContextCreateFailed';
  CSCPaintBoxScriptItems[2].Res := @SScriptUnknownError; CSCPaintBoxScriptItems[2].Name := 'SScriptUnknownError';
  CSCPaintBoxScriptItems[3].Res := @SScriptNoShapeArray; CSCPaintBoxScriptItems[3].Name := 'SScriptNoShapeArray';
  CSCPaintBoxScriptItems[4].Res := @SScriptErrorPrefix; CSCPaintBoxScriptItems[4].Name := 'SScriptErrorPrefix';
  CSCRangeSliderItems[0].Res := @SRangeSliderLowName; CSCRangeSliderItems[0].Name := 'SRangeSliderLowName';
  CSCRangeSliderItems[1].Res := @SRangeSliderHighName; CSCRangeSliderItems[1].Name := 'SRangeSliderHighName';
  CSCSettingsModelItems[0].Res := @SSettingsBuilderSectionRequiredBeforeField; CSCSettingsModelItems[0].Name := 'SSettingsBuilderSectionRequiredBeforeField';
  CSCShellCoreItems[0].Res := @SShellCoreEnumFailedFormat; CSCShellCoreItems[0].Name := 'SShellCoreEnumFailedFormat';
  CSCThumbViewItems[0].Res := @SThumbViewDecodeFailedFormat; CSCThumbViewItems[0].Name := 'SThumbViewDecodeFailedFormat';
  CSCThumbViewItems[1].Res := @SThumbViewDirScanFailedFormat; CSCThumbViewItems[1].Name := 'SThumbViewDirScanFailedFormat';
  CSCTreeViewItems[0].Res := @STreeViewJsonNodeEmpty; CSCTreeViewItems[0].Name := 'STreeViewJsonNodeEmpty';
  CSCTreeViewItems[1].Res := @STreeViewJsonParseFailed; CSCTreeViewItems[1].Name := 'STreeViewJsonParseFailed';
  CSCTreeViewItems[2].Res := @STreeViewJsonParseFailedGeneric; CSCTreeViewItems[2].Name := 'STreeViewJsonParseFailedGeneric';
  CSCTreeViewItems[3].Res := @STreeViewJsonRootNotArray; CSCTreeViewItems[3].Name := 'STreeViewJsonRootNotArray';
  CSCTreeViewItems[4].Res := @STreeViewJsonFileNotFound; CSCTreeViewItems[4].Name := 'STreeViewJsonFileNotFound';
  CSCWebViewItems[0].Res := @SWebViewAbiMismatchFormat; CSCWebViewItems[0].Name := 'SWebViewAbiMismatchFormat';
  CSCWebViewItems[1].Res := @SWebViewRevealTimedOut; CSCWebViewItems[1].Name := 'SWebViewRevealTimedOut';
  CSCWebViewItems[2].Res := @SWebViewCleanupFailedFormat; CSCWebViewItems[2].Name := 'SWebViewCleanupFailedFormat';
  CSCWebViewItems[3].Res := @SWebViewProcessDiedFormat; CSCWebViewItems[3].Name := 'SWebViewProcessDiedFormat';
  CSCWebViewItems[4].Res := @SWebViewReadyNotificationDiscardedDuringDispose; CSCWebViewItems[4].Name := 'SWebViewReadyNotificationDiscardedDuringDispose';
  CSCWebViewItems[5].Res := @SWebViewCrossOriginSettingFailedFormat; CSCWebViewItems[5].Name := 'SWebViewCrossOriginSettingFailedFormat';
  CSCWebViewItems[6].Res := @SWebViewMenuUndo; CSCWebViewItems[6].Name := 'SWebViewMenuUndo';
  CSCWebViewItems[7].Res := @SWebViewMenuRedo; CSCWebViewItems[7].Name := 'SWebViewMenuRedo';
  CSCWebViewItems[8].Res := @SWebViewMenuCut; CSCWebViewItems[8].Name := 'SWebViewMenuCut';
  CSCWebViewItems[9].Res := @SWebViewMenuCopy; CSCWebViewItems[9].Name := 'SWebViewMenuCopy';
  CSCWebViewItems[10].Res := @SWebViewMenuPaste; CSCWebViewItems[10].Name := 'SWebViewMenuPaste';
  CSCWebViewItems[11].Res := @SWebViewMenuSelectAll; CSCWebViewItems[11].Name := 'SWebViewMenuSelectAll';
  CSCWebViewItems[12].Res := @SWebViewMenuCopyLink; CSCWebViewItems[12].Name := 'SWebViewMenuCopyLink';
  CSCWebViewItems[13].Res := @SWebViewMenuCopyImage; CSCWebViewItems[13].Name := 'SWebViewMenuCopyImage';
  CSCWorkbenchItems[0].Res := @SWorkbenchCmdHideAll; CSCWorkbenchItems[0].Name := 'SWorkbenchCmdHideAll';
  CSCWorkbenchItems[1].Res := @SWorkbenchCmdLayoutLock; CSCWorkbenchItems[1].Name := 'SWorkbenchCmdLayoutLock';
  CSCWorkbenchItems[2].Res := @SWorkbenchCmdLayoutReset; CSCWorkbenchItems[2].Name := 'SWorkbenchCmdLayoutReset';
  CSCWorkbenchItems[3].Res := @SWorkbenchPanelIdEmpty; CSCWorkbenchItems[3].Name := 'SWorkbenchPanelIdEmpty';
  CSCWorkbenchItems[4].Res := @SWorkbenchPanelIdDuplicate; CSCWorkbenchItems[4].Name := 'SWorkbenchPanelIdDuplicate';
  CSCWorkbenchItems[5].Res := @SWorkbenchPanelIdUnknown; CSCWorkbenchItems[5].Name := 'SWorkbenchPanelIdUnknown';
  CSCWorkbenchItems[6].Res := @SWorkbenchCommandNameTaken; CSCWorkbenchItems[6].Name := 'SWorkbenchCommandNameTaken';
  CSCWorkbenchItems[7].Res := @SWorkbenchLayoutLoadFailed; CSCWorkbenchItems[7].Name := 'SWorkbenchLayoutLoadFailed';
  CSCWorkbenchItems[8].Res := @SWorkbenchPanelRegistered; CSCWorkbenchItems[8].Name := 'SWorkbenchPanelRegistered';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.BarContainer', CSCBarContainerItems);
  SCRegisterResStrings('Vcl.BarCustomize', CSCBarCustomizeItems);
  SCRegisterResStrings('Vcl.Dock.Layout', CSCDockLayoutItems);
  SCRegisterResStrings('Vcl.Dock.Manager', CSCDockManagerItems);
  SCRegisterResStrings('Vcl.Downloader', CSCDownloaderItems);
  SCRegisterResStrings('Vcl.FormContainer', CSCFormContainerItems);
  SCRegisterResStrings('Vcl.MainForm', CSCMainFormItems);
  SCRegisterResStrings('Vcl.MarkdownViewer', CSCMarkdownViewerItems);
  SCRegisterResStrings('Vcl.ModuleManager', CSCModuleManagerItems);
  SCRegisterResStrings('Vcl.NavView', CSCNavViewItems);
  SCRegisterResStrings('Vcl.PaintBox', CSCPaintBoxItems);
  SCRegisterResStrings('Vcl.PaintBox.Script', CSCPaintBoxScriptItems);
  SCRegisterResStrings('Vcl.RangeSlider', CSCRangeSliderItems);
  SCRegisterResStrings('Vcl.SettingsModel', CSCSettingsModelItems);
  SCRegisterResStrings('Vcl.Shell.ShellCtrls', CSCShellCoreItems);
  SCRegisterResStrings('Vcl.ThumbView', CSCThumbViewItems);
  SCRegisterResStrings('Vcl.TreeView', CSCTreeViewItems);
  SCRegisterResStrings('Vcl.Edge', CSCWebViewItems);
  SCRegisterResStrings('Vcl.Workbench', CSCWorkbenchItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCBarContainerItems);
  SCUnregisterResStrings(CSCBarCustomizeItems);
  SCUnregisterResStrings(CSCDockLayoutItems);
  SCUnregisterResStrings(CSCDockManagerItems);
  SCUnregisterResStrings(CSCDownloaderItems);
  SCUnregisterResStrings(CSCFormContainerItems);
  SCUnregisterResStrings(CSCMainFormItems);
  SCUnregisterResStrings(CSCMarkdownViewerItems);
  SCUnregisterResStrings(CSCModuleManagerItems);
  SCUnregisterResStrings(CSCNavViewItems);
  SCUnregisterResStrings(CSCPaintBoxItems);
  SCUnregisterResStrings(CSCPaintBoxScriptItems);
  SCUnregisterResStrings(CSCRangeSliderItems);
  SCUnregisterResStrings(CSCSettingsModelItems);
  SCUnregisterResStrings(CSCShellCoreItems);
  SCUnregisterResStrings(CSCThumbViewItems);
  SCUnregisterResStrings(CSCTreeViewItems);
  SCUnregisterResStrings(CSCWebViewItems);
  SCUnregisterResStrings(CSCWorkbenchItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
