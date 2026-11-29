{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Controls.Widgets;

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
  SCBarContainer,
  SCBarCustomize,
  SCDock.Layout,
  SCDock.Manager,
  SCDownloader,
  SCFormContainer,
  SCMainForm,
  SCMarkdownViewer,
  SCModuleManager,
  SCNavView,
  SCPaintBox,
  SCPaintBox.Script,
  SCRangeSlider,
  SCSettingsModel,
  SCShellCore,
  SCThumbView,
  SCTreeView,
  SCWebView,
  SCWorkbench;
{$ENDREGION}

const
  CSCBarContainerItems: array[0..0] of TSCResStringItem = (
    (Res: @SBarContainerToolbarNoNameExcludedFormat; Name: 'SBarContainerToolbarNoNameExcludedFormat')
  );
  CSCBarCustomizeItems: array[0..5] of TSCResStringItem = (
    (Res: @SBarCustomizeTitle; Name: 'SBarCustomizeTitle'),
    (Res: @SBarCustomizeResetToDefaultCaption; Name: 'SBarCustomizeResetToDefaultCaption'),
    (Res: @SBarCustomizeLeftCapCaption; Name: 'SBarCustomizeLeftCapCaption'),
    (Res: @SBarCustomizeUpButtonHint; Name: 'SBarCustomizeUpButtonHint'),
    (Res: @SBarCustomizeDownButtonHint; Name: 'SBarCustomizeDownButtonHint'),
    (Res: @SBarCustomizeRightCapCaption; Name: 'SBarCustomizeRightCapCaption')
  );
  CSCDockLayoutItems: array[0..11] of TSCResStringItem = (
    (Res: @SDockChildNodeNil; Name: 'SDockChildNodeNil'),
    (Res: @SDockRootAlreadySplit; Name: 'SDockRootAlreadySplit'),
    (Res: @SDockAnchorNodeNil; Name: 'SDockAnchorNodeNil'),
    (Res: @SDockAnchorMustBeLeaf; Name: 'SDockAnchorMustBeLeaf'),
    (Res: @SDockEdgeAreaRequired; Name: 'SDockEdgeAreaRequired'),
    (Res: @SLayoutJsonNodeEmpty; Name: 'SLayoutJsonNodeEmpty'),
    (Res: @SLayoutSplitNodeNoChildren; Name: 'SLayoutSplitNodeNoChildren'),
    (Res: @SLayoutJsonEmpty; Name: 'SLayoutJsonEmpty'),
    (Res: @SLayoutJsonNoRoot; Name: 'SLayoutJsonNoRoot'),
    (Res: @SLayoutJsonParseFailed; Name: 'SLayoutJsonParseFailed'),
    (Res: @SLayoutJsonParseFailedGeneric; Name: 'SLayoutJsonParseFailedGeneric'),
    (Res: @SLayoutJsonRootNotObject; Name: 'SLayoutJsonRootNotObject')
  );
  CSCDockManagerItems: array[0..3] of TSCResStringItem = (
    (Res: @SDockHostNil; Name: 'SDockHostNil'),
    (Res: @SDockPanelIdEmpty; Name: 'SDockPanelIdEmpty'),
    (Res: @SDockAnchorPanelNotFound; Name: 'SDockAnchorPanelNotFound'),
    (Res: @SDockLayoutsParseFailed; Name: 'SDockLayoutsParseFailed')
  );
  CSCDownloaderItems: array[0..3] of TSCResStringItem = (
    (Res: @SDownloadDirCreateFailed; Name: 'SDownloadDirCreateFailed'),
    (Res: @SDownloadFailed; Name: 'SDownloadFailed'),
    (Res: @SDownloadSha256Mismatch; Name: 'SDownloadSha256Mismatch'),
    (Res: @SDownloadReplaceFailed; Name: 'SDownloadReplaceFailed')
  );
  CSCFormContainerItems: array[0..3] of TSCResStringItem = (
    (Res: @SClassNameEmpty; Name: 'SClassNameEmpty'),
    (Res: @SClassNotRegistered; Name: 'SClassNotRegistered'),
    (Res: @SNotDescendantOf; Name: 'SNotDescendantOf'),
    (Res: @SNotFormOrFrame; Name: 'SNotFormOrFrame')
  );
  CSCMainFormItems: array[0..2] of TSCResStringItem = (
    (Res: @SMainFormSettingsButtonHint; Name: 'SMainFormSettingsButtonHint'),
    (Res: @SMainFormHelpButton; Name: 'SMainFormHelpButton'),
    (Res: @SMainFormHelpButtonDesc; Name: 'SMainFormHelpButtonDesc')
  );
  CSCMarkdownViewerItems: array[0..23] of TSCResStringItem = (
    (Res: @SMarkdownViewerBundleReadFailedFormat; Name: 'SMarkdownViewerBundleReadFailedFormat'),
    (Res: @SMarkdownViewerNoWebView2Runtime; Name: 'SMarkdownViewerNoWebView2Runtime'),
    (Res: @SMarkdownViewerPageReady; Name: 'SMarkdownViewerPageReady'),
    (Res: @SMarkdownViewerBundleProbeSucceeded; Name: 'SMarkdownViewerBundleProbeSucceeded'),
    (Res: @SMarkdownViewerBundleProbeFailedFormat; Name: 'SMarkdownViewerBundleProbeFailedFormat'),
    (Res: @SMarkdownViewerMessageParseFailedIgnored; Name: 'SMarkdownViewerMessageParseFailedIgnored'),
    (Res: @SMarkdownViewerDrawImageFailedFormat; Name: 'SMarkdownViewerDrawImageFailedFormat'),
    (Res: @SMarkdownViewerPageRenderFailedFormat; Name: 'SMarkdownViewerPageRenderFailedFormat'),
    (Res: @SMarkdownViewerDocumentRenderFailed; Name: 'SMarkdownViewerDocumentRenderFailed'),
    (Res: @SMarkdownViewerRenderDoneFormat; Name: 'SMarkdownViewerRenderDoneFormat'),
    (Res: @SMarkdownViewerImageBase64DecodeFailedFormat; Name: 'SMarkdownViewerImageBase64DecodeFailedFormat'),
    (Res: @SMarkdownViewerMessageHandlerExceptionFormat; Name: 'SMarkdownViewerMessageHandlerExceptionFormat'),
    (Res: @SMarkdownViewerBundleLoadBytesFormat; Name: 'SMarkdownViewerBundleLoadBytesFormat'),
    (Res: @SMarkdownViewerBundleResourceReadFailedFormat; Name: 'SMarkdownViewerBundleResourceReadFailedFormat'),
    (Res: @SMarkdownViewerEngineReadFailed; Name: 'SMarkdownViewerEngineReadFailed'),
    (Res: @SMarkdownViewerReinstallHint; Name: 'SMarkdownViewerReinstallHint'),
    (Res: @SMarkdownViewerImageBaseFormat; Name: 'SMarkdownViewerImageBaseFormat'),
    (Res: @SMarkdownViewerPreviewLaunchFailed; Name: 'SMarkdownViewerPreviewLaunchFailed'),
    (Res: @SMarkdownViewerEngineCrashedReopenHint; Name: 'SMarkdownViewerEngineCrashedReopenHint'),
    (Res: @SMarkdownViewerReloadingAfterCrash; Name: 'SMarkdownViewerReloadingAfterCrash'),
    (Res: @SMarkdownViewerRenderFailedNoticeFormat; Name: 'SMarkdownViewerRenderFailedNoticeFormat'),
    (Res: @SMarkdownViewerBundleDirIndexNotFoundFormat; Name: 'SMarkdownViewerBundleDirIndexNotFoundFormat'),
    (Res: @SMarkdownViewerReadyTimeoutFormat; Name: 'SMarkdownViewerReadyTimeoutFormat'),
    (Res: @SMarkdownViewerEngineTimeoutDetail; Name: 'SMarkdownViewerEngineTimeoutDetail')
  );
  CSCModuleManagerItems: array[0..2] of TSCResStringItem = (
    (Res: @SModulePackageNotFound; Name: 'SModulePackageNotFound'),
    (Res: @SFormClassNotFound; Name: 'SFormClassNotFound'),
    (Res: @SScreenIdNotRegistered; Name: 'SScreenIdNotRegistered')
  );
  CSCNavViewItems: array[0..3] of TSCResStringItem = (
    (Res: @SNavViewLoadFromJsonRootNotObject; Name: 'SNavViewLoadFromJsonRootNotObject'),
    (Res: @SNavViewLayoutJsonReadFailedFormat; Name: 'SNavViewLayoutJsonReadFailedFormat'),
    (Res: @SNavViewExpandCaption; Name: 'SNavViewExpandCaption'),
    (Res: @SNavViewCollapseCaption; Name: 'SNavViewCollapseCaption')
  );
  CSCPaintBoxItems: array[0..1] of TSCResStringItem = (
    (Res: @SPaintBoxOffscreenRenderFailed; Name: 'SPaintBoxOffscreenRenderFailed'),
    (Res: @SPaintBoxPixelReadFailed; Name: 'SPaintBoxPixelReadFailed')
  );
  CSCPaintBoxScriptItems: array[0..4] of TSCResStringItem = (
    (Res: @SScriptRuntimeCreateFailed; Name: 'SScriptRuntimeCreateFailed'),
    (Res: @SScriptContextCreateFailed; Name: 'SScriptContextCreateFailed'),
    (Res: @SScriptUnknownError; Name: 'SScriptUnknownError'),
    (Res: @SScriptNoShapeArray; Name: 'SScriptNoShapeArray'),
    (Res: @SScriptErrorPrefix; Name: 'SScriptErrorPrefix')
  );
  CSCRangeSliderItems: array[0..1] of TSCResStringItem = (
    (Res: @SRangeSliderLowName; Name: 'SRangeSliderLowName'),
    (Res: @SRangeSliderHighName; Name: 'SRangeSliderHighName')
  );
  CSCSettingsModelItems: array[0..0] of TSCResStringItem = (
    (Res: @SSettingsBuilderSectionRequiredBeforeField; Name: 'SSettingsBuilderSectionRequiredBeforeField')
  );
  CSCShellCoreItems: array[0..0] of TSCResStringItem = (
    (Res: @SShellCoreEnumFailedFormat; Name: 'SShellCoreEnumFailedFormat')
  );
  CSCThumbViewItems: array[0..1] of TSCResStringItem = (
    (Res: @SThumbViewDecodeFailedFormat; Name: 'SThumbViewDecodeFailedFormat'),
    (Res: @SThumbViewDirScanFailedFormat; Name: 'SThumbViewDirScanFailedFormat')
  );
  CSCTreeViewItems: array[0..4] of TSCResStringItem = (
    (Res: @STreeViewJsonNodeEmpty; Name: 'STreeViewJsonNodeEmpty'),
    (Res: @STreeViewJsonParseFailed; Name: 'STreeViewJsonParseFailed'),
    (Res: @STreeViewJsonParseFailedGeneric; Name: 'STreeViewJsonParseFailedGeneric'),
    (Res: @STreeViewJsonRootNotArray; Name: 'STreeViewJsonRootNotArray'),
    (Res: @STreeViewJsonFileNotFound; Name: 'STreeViewJsonFileNotFound')
  );
  CSCWebViewItems: array[0..13] of TSCResStringItem = (
    (Res: @SWebViewAbiMismatchFormat; Name: 'SWebViewAbiMismatchFormat'),
    (Res: @SWebViewRevealTimedOut; Name: 'SWebViewRevealTimedOut'),
    (Res: @SWebViewCleanupFailedFormat; Name: 'SWebViewCleanupFailedFormat'),
    (Res: @SWebViewProcessDiedFormat; Name: 'SWebViewProcessDiedFormat'),
    (Res: @SWebViewReadyNotificationDiscardedDuringDispose; Name: 'SWebViewReadyNotificationDiscardedDuringDispose'),
    (Res: @SWebViewCrossOriginSettingFailedFormat; Name: 'SWebViewCrossOriginSettingFailedFormat'),
    (Res: @SWebViewMenuUndo; Name: 'SWebViewMenuUndo'),
    (Res: @SWebViewMenuRedo; Name: 'SWebViewMenuRedo'),
    (Res: @SWebViewMenuCut; Name: 'SWebViewMenuCut'),
    (Res: @SWebViewMenuCopy; Name: 'SWebViewMenuCopy'),
    (Res: @SWebViewMenuPaste; Name: 'SWebViewMenuPaste'),
    (Res: @SWebViewMenuSelectAll; Name: 'SWebViewMenuSelectAll'),
    (Res: @SWebViewMenuCopyLink; Name: 'SWebViewMenuCopyLink'),
    (Res: @SWebViewMenuCopyImage; Name: 'SWebViewMenuCopyImage')
  );
  CSCWorkbenchItems: array[0..8] of TSCResStringItem = (
    (Res: @SWorkbenchCmdHideAll; Name: 'SWorkbenchCmdHideAll'),
    (Res: @SWorkbenchCmdLayoutLock; Name: 'SWorkbenchCmdLayoutLock'),
    (Res: @SWorkbenchCmdLayoutReset; Name: 'SWorkbenchCmdLayoutReset'),
    (Res: @SWorkbenchPanelIdEmpty; Name: 'SWorkbenchPanelIdEmpty'),
    (Res: @SWorkbenchPanelIdDuplicate; Name: 'SWorkbenchPanelIdDuplicate'),
    (Res: @SWorkbenchPanelIdUnknown; Name: 'SWorkbenchPanelIdUnknown'),
    (Res: @SWorkbenchCommandNameTaken; Name: 'SWorkbenchCommandNameTaken'),
    (Res: @SWorkbenchLayoutLoadFailed; Name: 'SWorkbenchLayoutLoadFailed'),
    (Res: @SWorkbenchPanelRegistered; Name: 'SWorkbenchPanelRegistered')
  );

procedure Register;
begin
  SCRegisterResStrings('SCBarContainer', CSCBarContainerItems);
  SCRegisterResStrings('SCBarCustomize', CSCBarCustomizeItems);
  SCRegisterResStrings('SCDock.Layout', CSCDockLayoutItems);
  SCRegisterResStrings('SCDock.Manager', CSCDockManagerItems);
  SCRegisterResStrings('SCDownloader', CSCDownloaderItems);
  SCRegisterResStrings('SCFormContainer', CSCFormContainerItems);
  SCRegisterResStrings('SCMainForm', CSCMainFormItems);
  SCRegisterResStrings('SCMarkdownViewer', CSCMarkdownViewerItems);
  SCRegisterResStrings('SCModuleManager', CSCModuleManagerItems);
  SCRegisterResStrings('SCNavView', CSCNavViewItems);
  SCRegisterResStrings('SCPaintBox', CSCPaintBoxItems);
  SCRegisterResStrings('SCPaintBox.Script', CSCPaintBoxScriptItems);
  SCRegisterResStrings('SCRangeSlider', CSCRangeSliderItems);
  SCRegisterResStrings('SCSettingsModel', CSCSettingsModelItems);
  SCRegisterResStrings('SCShellCore', CSCShellCoreItems);
  SCRegisterResStrings('SCThumbView', CSCThumbViewItems);
  SCRegisterResStrings('SCTreeView', CSCTreeViewItems);
  SCRegisterResStrings('SCWebView', CSCWebViewItems);
  SCRegisterResStrings('SCWorkbench', CSCWorkbenchItems);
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
