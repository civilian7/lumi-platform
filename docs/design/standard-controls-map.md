# SC 클래스 → 표준 이름 대응표 (자동 생성: tools\screname\inventory.py)

SC 클래스 847개, 이 중 델파이 VCL 에 같은 이름(SC 를 뗀)이 있는 것 84개.

## 델파이에 같은 이름이 있는 클래스

빠진 것 = 델파이에 published 로 있고 SC 에 없는 속성·이벤트. 더 있는 것 = SC 에만 있는 것.

| SC 클래스 | 표준 이름 | 델파이 유닛 | SC 유닛 | 빠진 속성·이벤트 | 더 있는 것 |
|---|---|---|---|---|---|
| TSCCustomDropDownButton | TCustomDropDownButton | Vcl.ActnCtrls | SCDropDownButton | 0:  | 49 |
| TSCAction | TAction | Vcl.ActnList | SCActions | 0:  | 1 |
| TSCActionList | TActionList | Vcl.ActnList | SCActions | 1: OnStateChange | 0 |
| TSCButtonGroup | TButtonGroup | Vcl.ButtonGroup | SCButtonGroup | 23: BorderStyle, BorderWidth, ButtonHeight, ButtonOptions, ButtonWidth, Height, ItemIndex, OnAfterDrawButton, OnAlignInsertBefore, OnAlignPosition, OnBeforeDrawButton, OnButtonClicked, OnDrawButton, OnDrawIcon, OnHotButton, OnMouseActivate, OnMouseEnter, OnMouseLeave, OnMouseWheel, OnMouseWheelDown, OnMouseWheelUp, OnReorderButton, Width | 21 |
| TSCSpeedButton | TSpeedButton | Vcl.Buttons | SCButtons | 17: DisabledImageIndex, DisabledImageName, Flat, HotImageIndex, HotImageName, ImageName, Layout, Margin, NumGlyphs, OnMouseActivate, OnMouseEnter, OnMouseLeave, PressedImageIndex, PressedImageName, SelectedImageIndex, SelectedImageName, Spacing | 27 |
| TSCAnimate | TAnimate | Vcl.ComCtrls | SCAnimate | 23: Active, Align, Anchors, AutoSize, BorderWidth, Center, Color, CommonAVI, Constraints, FileName, OnClose, OnOpen, OnStart, OnStop, ParentColor, ParentShowHint, Repetitions, ShowHint, StartFrame, StopFrame, Timers, Transparent, Visible | 0 |
| TSCCustomTreeView | TCustomTreeView | Vcl.ComCtrls | SCTreeView | 0:  | 43 |
| TSCDateTimePicker | TDateTimePicker | Vcl.ComCtrls | SCDateTimePicker | 15: CalAlignment, CalColors, Checked, Color, DateFormat, DateMode, ImeMode, OnCloseUp, OnDropDown, OnMouseEnter, OnMouseLeave, OnUserInput, ParentColor, ParseInput, ShowCheckbox | 24 |
| TSCListColumn | TListColumn | Vcl.ComCtrls | SCDropDownButton | 6: Alignment, AutoSize, ImageIndex, MaxWidth, MinWidth, Tag | 0 |
| TSCListColumns | TListColumns | Vcl.ComCtrls | SCDropDownButton | 0:  | 0 |
| TSCListItem | TListItem | Vcl.ComCtrls | SCListBox | 0:  | 16 |
| TSCListItems | TListItems | Vcl.ComCtrls | SCListBox | 0:  | 0 |
| TSCListView | TListView | Vcl.ComCtrls | SCListView | 89: Action, AllocBy, BorderStyle, BorderWidth, Checkboxes, Color, ColumnClick, Constraints, DragCursor, DragMode, Enabled, FlatScrollBars, Font, FullDrag, GroupHeaderImages, GroupView, Groups, HideSelection, HotTrack, HotTrackStyles, HoverTime, IconOptions, LargeImages, OnAdvancedCustomDraw, OnAdvancedCustomDrawItem, OnAdvancedCustomDrawSubItem, OnCancelEdit, OnChange, OnChanging, OnClick, OnColumnClick, OnColumnDragged, OnColumnRightClick, OnCompare, OnContextPopup, OnCreateItemClass, OnCustomDraw, OnCustomDrawItem, OnCustomDrawSubItem, OnData, OnDataFind, OnDataHint, OnDataStateChange, OnDblClick, OnDeletion, OnDragDrop, OnDragOver, OnDrawItem, OnEdited, OnEditing, OnEndDrag, OnEnter, OnExit, OnGetImageIndex, OnGetSubItemImage, OnInfoTip, OnInsert, OnItemChecked, OnKeyDown, OnKeyPress, OnKeyUp, OnMouseActivate, OnMouseDown, OnMouseEnter, OnMouseLeave, OnMouseMove, OnMouseUp, OnResize, OnSelectItem, OnStartDrag, OwnerData, OwnerDraw, ParentColor, ParentFont, ParentShowHint, PopupMenu, ReadOnly, RowSelect, ShowColumnHeaders, ShowHint, ShowWorkAreas, SmallImages, SortType, StateImages, TabOrder, TabStop, TileColumns, TileOptions, Visible | 15 |
| TSCMonthCalendar | TMonthCalendar | Vcl.ComCtrls | SCMonthCalendar | 15: AutoSize, BorderWidth, CalColors, EndDate, FirstDayOfWeek, ImeMode, MaxSelectRange, MultiSelect, OnChange, OnGetMonthBoldInfo, OnGetMonthInfo, OnMouseEnter, OnMouseLeave, ShowTodayCircle, WeekNumbers | 34 |
| TSCPageControl | TPageControl | Vcl.ComCtrls | SCPageControl | 13: HotTrack, OnChange, OnChanging, OnGetImageIndex, OnMouseActivate, OnMouseEnter, OnMouseLeave, OwnerDraw, RaggedRight, ScrollOpposite, Style, TabHeight, TabWidth | 60 |
| TSCProgressBar | TProgressBar | Vcl.ComCtrls | SCRangeControls | 14: BackgroundColor, BarColor, BorderWidth, MarqueeInterval, OnChange, OnMouseActivate, OnMouseEnter, OnMouseLeave, Orientation, Smooth, SmoothReverse, State, Step, Style | 29 |
| TSCStatusBar | TStatusBar | Vcl.ComCtrls | SCStatusBar | 13: Action, BorderWidth, Color, OnCreatePanelClass, OnDrawPanel, OnHint, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, SimplePanel, SimpleText, UseSystemFont | 31 |
| TSCStatusPanel | TStatusPanel | Vcl.ComCtrls | SCStatusBar | 2: Style, Text | 29 |
| TSCStatusPanels | TStatusPanels | Vcl.ComCtrls | SCStatusBar | 0:  | 0 |
| TSCTabControl | TTabControl | Vcl.ComCtrls | SCTabControl | 15: HotTrack, Images, MultiLine, MultiSelect, OnChanging, OnDrawTab, OnGetImageIndex, OnMouseActivate, OnMouseEnter, OnMouseLeave, OwnerDraw, RaggedRight, ScrollOpposite, Style, TabWidth | 19 |
| TSCToolBar | TToolBar | Vcl.ComCtrls | SCBar | 41: AllowTextButtons, AutoSize, BorderWidth, ButtonHeight, ButtonWidth, Caption, Customizable, DisabledImages, DrawingStyle, EdgeBorders, EdgeInner, EdgeOuter, Flat, GradientDirection, GradientDrawingOptions, GradientEndColor, GradientStartColor, Height, HideClippedButtons, HotImages, HotTrackColor, List, Menu, OnAdvancedCustomDraw, OnAdvancedCustomDrawButton, OnCustomDraw, OnCustomDrawButton, OnCustomizeAdded, OnCustomizeCanDelete, OnCustomizeCanInsert, OnCustomizeDelete, OnCustomizeNewButton, OnCustomizeReset, OnCustomized, OnCustomizing, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, ShowCaptions, Wrapable | 29 |
| TSCTreeNode | TTreeNode | Vcl.ComCtrls | SCTreeView | 0:  | 10 |
| TSCTreeNodes | TTreeNodes | Vcl.ComCtrls | SCTreeView | 0:  | 0 |
| TSCTreeView | TTreeView | Vcl.ComCtrls | SCTreeView | 46: AutoExpand, BorderStyle, BorderWidth, ChangeDelay, CheckBoxes, CheckStyles, HideSelection, HotTrack, Indent, Items, MultiSelectStyle, OnAddition, OnAdvancedCustomDraw, OnAdvancedCustomDrawItem, OnCancelEdit, OnChange, OnChanging, OnCheckStateChanged, OnCheckStateChanging, OnCollapsed, OnCollapsing, OnCompare, OnCreateNodeClass, OnCustomDraw, OnCustomDrawItem, OnDeletion, OnEdited, OnEditing, OnExpanded, OnExpanding, OnGetImageIndex, OnGetSelectedIndex, OnHint, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, ReadOnly, RightClickSelect, RowSelect, ShowButtons, ShowLines, ShowRoot, SortType, StateImages, ToolTips | 48 |
| TSCUpDown | TUpDown | Vcl.ComCtrls | SCUpDown | 7: AlignButton, ArrowKeys, OnChangingEx, OnMouseActivate, OnMouseEnter, OnMouseLeave, Thousands | 24 |
| TSCControlAction | TControlAction | Vcl.Controls | SCActions | 11: AutoCheck, Checked, DropdownMenu, EnableDropdown, GroupIndex, HelpKeyword, HelpType, OnExecute, OnUpdate, PopupMenu, SecondaryShortCuts | 2 |
| TSCCustomControl | TCustomControl | Vcl.Controls | SCBase | 0:  | 41 |
| TSCGraphicControl | TGraphicControl | Vcl.Controls | SCBase | 0:  | 20 |
| TSCHintWindow | THintWindow | Vcl.Controls | SCHintWindow | 0:  | 14 |
| TSCImageList | TImageList | Vcl.Controls | SCImageList | 12: AllocBy, BkColor, BlendColor, ColorDepth, DrawingStyle, GrayscaleFactor, Height, ImageType, Masked, Scaled, ShareImages, Width | 3 |
| TSCPadding | TPadding | Vcl.Controls | SCProperty | 0:  | 1 |
| TSCColorDialog | TColorDialog | Vcl.Dialogs | SCColorDialog | 6: Color, CustomColors, HelpContext, OnClose, OnShow, Options | 7 |
| TSCFontDialog | TFontDialog | Vcl.Dialogs | SCFontDialog | 9: Device, Font, HelpContext, MaxFontSize, MinFontSize, OnApply, OnClose, OnShow, Options | 7 |
| TSCOpenDialog | TOpenDialog | Vcl.Dialogs | SCDialogs | 10: FileName, HelpContext, OnCanClose, OnClose, OnFolderChange, OnIncludeItem, OnSelectionChange, OnShow, OnTypeChange, OptionsEx | 1 |
| TSCPrintDialog | TPrintDialog | Vcl.Dialogs | SCPrintDialog | 12: Collate, Copies, FromPage, HelpContext, MaxPage, MinPage, OnClose, OnShow, Options, PrintRange, PrintToFile, ToPage | 7 |
| TSCPrinterSetupDialog | TPrinterSetupDialog | Vcl.Dialogs | SCPrinterSetupDialog | 3: HelpContext, OnClose, OnShow | 7 |
| TSCSaveDialog | TSaveDialog | Vcl.Dialogs | SCDialogs | 10: FileName, HelpContext, OnCanClose, OnClose, OnFolderChange, OnIncludeItem, OnSelectionChange, OnShow, OnTypeChange, OptionsEx | 1 |
| TSCTaskDialog | TTaskDialog | Vcl.Dialogs | SCTaskDialog | 28: Buttons, Caption, CommonButtons, CustomFooterIcon, CustomMainIcon, DefaultButton, ExpandButtonCaption, ExpandedText, Flags, FooterIcon, FooterText, HelpContext, MainIcon, OnButtonClicked, OnDialogConstructed, OnDialogCreated, OnDialogDestroyed, OnExpanded, OnHyperlinkClicked, OnNavigated, OnRadioButtonClicked, OnTimer, OnVerificationClicked, ProgressBar, RadioButtons, Text, Title, VerificationText | 7 |
| TSCBevel | TBevel | Vcl.ExtCtrls | SCBevel | 0:  | 40 |
| TSCFlowPanel | TFlowPanel | Vcl.ExtCtrls | SCFlowPanel | 16: Alignment, AutoSize, BorderStyle, BorderWidth, Caption, FullRepaint, Locked, OnAlignInsertBefore, OnAlignPosition, OnCanResize, OnConstrainedResize, OnMouseActivate, ParentBackground, ParentColor, ShowCaption, VerticalAlignment | 21 |
| TSCGridPanel | TGridPanel | Vcl.ExtCtrls | SCGridPanel | 16: Alignment, BorderStyle, BorderWidth, Caption, ExpandStyle, FullRepaint, Locked, OnAlignInsertBefore, OnAlignPosition, OnCanResize, OnConstrainedResize, OnMouseActivate, ParentBackground, ParentColor, ShowCaption, VerticalAlignment | 24 |
| TSCImage | TImage | Vcl.ExtCtrls | SCImageBox | 11: AutoSize, Center, IncrementalDisplay, OnFindGraphicClass, OnMouseActivate, OnMouseEnter, OnMouseLeave, OnProgress, Picture, Proportional, Stretch | 28 |
| TSCLinkLabel | TLinkLabel | Vcl.ExtCtrls | SCLabels | 7: Color, OnLinkClick, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, UseVisualStyle | 20 |
| TSCPaintBox | TPaintBox | Vcl.ExtCtrls | SCPaintBox | 4: OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor | 21 |
| TSCPanel | TPanel | Vcl.ExtCtrls | SCPanel | 10: Alignment, BorderStyle, FullRepaint, Locked, OnAlignInsertBefore, OnAlignPosition, OnMouseActivate, ParentBackground, ShowCaption, VerticalAlignment | 26 |
| TSCRadioGroup | TRadioGroup | Vcl.ExtCtrls | SCRadioGroup | 7: Color, DefaultHeaderFont, ParentBackground, ParentColor, RadioTabStop, ShowFrame, WordWrap | 33 |
| TSCShape | TShape | Vcl.ExtCtrls | SCShape | 5: Brush, OnMouseActivate, OnMouseEnter, OnMouseLeave, Pen | 31 |
| TSCSplitter | TSplitter | Vcl.ExtCtrls | SCSplitter | 7: AutoSnap, OnAfterResize, OnBeforeResize, OnCanResize, OnPaint, ParentColor, ResizeStyle | 52 |
| TSCTrayIcon | TTrayIcon | Vcl.ExtCtrls | SCTrayIcon | 12: Animate, BalloonFlags, BalloonHint, BalloonTitle, Icon, IconIndex, Icons, OnAnimate, OnBalloonClick, OnMouseDown, OnMouseMove, OnMouseUp | 19 |
| TSCCustomForm | TCustomForm | Vcl.Forms | SCForm | 4: HorzScrollBar, OnAlignInsertBefore, OnAlignPosition, VertScrollBar | 7 |
| TSCForm | TForm | Vcl.Forms | SCForm | 85: Action, ActiveControl, Align, AlphaBlend, AlphaBlendValue, Anchors, AutoScroll, AutoSize, BorderIcons, BorderStyle, BorderWidth, Caption, ClientHeight, ClientWidth, Color, Constraints, CustomTitleBar, DragMode, Enabled, Font, FormStyle, Height, HelpFile, HorzScrollBar, Icon, KeyPreview, Menu, ObjectMenuItem, OnActivate, OnAfterMonitorDpiChanged, OnAlignInsertBefore, OnAlignPosition, OnBeforeMonitorDpiChanged, OnCanResize, OnClick, OnClose, OnCloseQuery, OnConstrainedResize, OnContextPopup, OnCreate, OnDblClick, OnDeactivate, OnDestroy, OnDragDrop, OnDragOver, OnHelp, OnHide, OnKeyDown, OnKeyPress, OnKeyUp, OnMouseActivate, OnMouseDown, OnMouseEnter, OnMouseLeave, OnMouseMove, OnMouseUp, OnMouseWheel, OnMouseWheelDown, OnMouseWheelUp, OnPaint, OnResize, OnShortCut, OnShow, Padding, ParentFont, PopupMenu, PopupMode, PopupParent, Position, PrintScale, RoundedCorners, Scaled, ScreenSnap, ShowHint, ShowInTaskBar, SnapBuffer, TipMode, TransparentColor, TransparentColorValue, VertScrollBar, Visible, VisualManager, Width, WindowMenu, WindowState | 7 |
| TSCFrame | TFrame | Vcl.Forms | SCFrame | 45: Align, Anchors, AutoScroll, AutoSize, Color, Constraints, DragCursor, DragMode, Enabled, Font, HorzScrollBar, OnAlignInsertBefore, OnAlignPosition, OnCanResize, OnClick, OnConstrainedResize, OnContextPopup, OnDblClick, OnDragDrop, OnDragOver, OnEndDrag, OnEnter, OnExit, OnMouseActivate, OnMouseDown, OnMouseEnter, OnMouseLeave, OnMouseMove, OnMouseUp, OnMouseWheel, OnMouseWheelDown, OnMouseWheelUp, OnResize, OnStartDrag, Padding, ParentBackground, ParentColor, ParentFont, ParentShowHint, PopupMenu, ShowHint, TabOrder, TabStop, VertScrollBar, Visible | 0 |
| TSCScrollBox | TScrollBox | Vcl.Forms | SCScrollBox | 19: AutoScroll, AutoSize, Color, HorzScrollBar, OnAlignInsertBefore, OnAlignPosition, OnCanResize, OnConstrainedResize, OnMouseActivate, OnMouseEnter, OnMouseLeave, OnMouseWheel, OnMouseWheelDown, OnMouseWheelUp, Padding, ParentBackground, ParentColor, UseWheelForScrolling, VertScrollBar | 20 |
| TSCCustomGrid | TCustomGrid | Vcl.Grids | SCGrid | 0:  | 40 |
| TSCImageCollection | TImageCollection | Vcl.ImageCollection | SCImageList | 5: Images, InterpolationMode, OnChange, OnDraw, OnGetBitmap | 0 |
| TSCMaskEdit | TMaskEdit | Vcl.Mask | SCMaskEdit | 6: AutoSize, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, TextHint | 36 |
| TSCMenuItem | TMenuItem | Vcl.Menus | SCBar | 0:  | 24 |
| TSCPopupMenu | TPopupMenu | Vcl.Menus | SCBar | 11: Alignment, AutoHotkeys, AutoLineReduction, AutoPopup, HelpContext, Images, MenuAnimation, OnChange, OnClose, OwnerDraw, TrackButton | 1 |
| TSCGauge | TGauge | Vcl.Samples.Gauges | SCGauge | 9: BackColor, BorderStyle, ForeColor, Kind, MaxValue, MinValue, ParentColor, Progress, ShowText | 69 |
| TSCSpinEdit | TSpinEdit | Vcl.Samples.Spin | SCSpinEdit | 5: AutoSize, EditorEnabled, MaxValue, MinValue, ParentColor | 45 |
| TSCShellListView | TShellListView | Vcl.Shell.ShellCtrls | SCShellListView | 51: AllocBy, AutoContextMenus, AutoNavigate, AutoRefresh, BorderStyle, Color, ColumnClick, DragCursor, DragMode, Enabled, Font, HideSelection, HotTrack, IconOptions, ObjectTypes, OnAddFolder, OnChange, OnChanging, OnClick, OnColumnClick, OnContextPopup, OnDblClick, OnDragDrop, OnDragOver, OnEditing, OnEndDrag, OnEnter, OnExit, OnInsert, OnKeyDown, OnKeyPress, OnKeyUp, OnMouseDown, OnMouseMove, OnMouseUp, OnStartDrag, ParentColor, ParentFont, ParentShowHint, PopupMenu, ReadOnly, Root, RowSelect, ShellComboBox, ShellTreeView, ShowColumnHeaders, ShowHint, Sorted, TabOrder, TabStop, Visible | 26 |
| TSCShellTreeView | TShellTreeView | Vcl.Shell.ShellCtrls | SCShellTreeView | 29: AutoContextMenus, AutoRefresh, BorderStyle, ChangeDelay, Color, Cursor, HideSelection, Indent, ObjectTypes, OnAddFolder, OnChanging, OnCollapsed, OnCollapsing, OnEdited, OnEditing, OnExpanded, OnExpanding, OnGetImageIndex, OnGetSelectedIndex, ParentColor, RightClickSelect, Root, ShellComboBox, ShellListView, ShowButtons, ShowLines, ShowRoot, StateImages, UseShellImages | 26 |
| TSCProcess | TProcess | Vcl.Skia | SCProcess | 0:  | 0 |
| TSCEditAction | TEditAction | Vcl.StdActns | SCActions | 9: AutoCheck, Checked, GroupIndex, HelpKeyword, HelpType, ImageName, OnExecute, OnUpdate, SecondaryShortCuts | 3 |
| TSCButton | TButton | Vcl.StdCtrls | SCButtons | 23: CommandLinkHint, DisabledImageIndex, DisabledImageName, DisabledImages, DropDownMenu, ElevationRequired, HotImageIndex, HotImageName, ImageAlignment, ImageMargins, ImageName, OnDropDownClick, OnMouseActivate, OnMouseEnter, OnMouseLeave, PressedImageIndex, PressedImageName, SelectedImageIndex, SelectedImageName, Style, StylusHotImageIndex, StylusHotImageName, WordWrap | 22 |
| TSCButtonControl | TButtonControl | Vcl.StdCtrls | SCButtons | 0:  | 42 |
| TSCCheckBox | TCheckBox | Vcl.StdCtrls | SCCheckControls | 7: Alignment, Color, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, WordWrap | 20 |
| TSCComboBox | TComboBox | Vcl.StdCtrls | SCComboBox | 15: AutoCloseUp, AutoComplete, AutoCompleteDelay, AutoDropDown, AutoDropDownWidth, CanUndoSelText, ExtendedUI, ItemHeight, OnCloseUp, OnMeasureItem, OnMouseEnter, OnMouseLeave, ParentColor, Sorted, TextHint | 48 |
| TSCCustomEdit | TCustomEdit | Vcl.StdCtrls | SCEdit | 0:  | 73 |
| TSCCustomLabel | TCustomLabel | Vcl.StdCtrls | SCLabels | 0:  | 45 |
| TSCEdit | TEdit | Vcl.StdCtrls | SCEdit | 7: AutoSize, CanUndoSelText, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, TextHint | 31 |
| TSCGroupBox | TGroupBox | Vcl.StdCtrls | SCCheckControls | 11: Color, DefaultHeaderFont, OnAlignInsertBefore, OnAlignPosition, OnMouseActivate, OnMouseEnter, OnMouseLeave, Padding, ParentBackground, ParentColor, ShowFrame | 21 |
| TSCLabel | TLabel | Vcl.StdCtrls | SCLabels | 18: Color, DragCursor, DragMode, EllipsisPosition, FocusControl, GlowSize, Layout, OnContextPopup, OnDragDrop, OnDragOver, OnEndDrag, OnMouseActivate, OnMouseEnter, OnMouseLeave, OnStartDrag, ParentColor, ShowAccelChar, WordWrap | 5 |
| TSCListBox | TListBox | Vcl.StdCtrls | SCListBox | 20: AutoComplete, AutoCompleteDelay, BorderStyle, Color, Columns, ExtendedSelect, ImeMode, IntegralHeight, OnData, OnDataFind, OnDataObject, OnMeasureItem, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, ScrollWidth, Sorted, Style, TabWidth | 45 |
| TSCMemo | TMemo | Vcl.StdCtrls | SCMemo | 11: BorderStyle, CanUndoSelText, CharCase, Color, EditMargins, HideSelection, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, WantReturns | 19 |
| TSCRadioButton | TRadioButton | Vcl.StdCtrls | SCCheckControls | 7: Alignment, Color, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, WordWrap | 16 |
| TSCScrollBar | TScrollBar | Vcl.StdCtrls | SCRangeControls | 3: OnMouseEnter, OnMouseLeave, OnScroll | 21 |
| TSCService | TService | Vcl.SvcMgr | SCService | 23: AfterInstall, AfterUninstall, AllowPause, AllowStop, BeforeInstall, BeforeUninstall, Dependencies, DisplayName, ErrorSeverity, Interactive, LoadGroup, OnContinue, OnExecute, OnPause, OnShutdown, OnStart, OnStop, Password, ServiceStartName, ServiceType, StartType, TagID, WaitHint | 0 |
| TSCTabSet | TTabSet | Vcl.Tabs | SCTabSet | 24: AutoScroll, BackgroundColor, DitherBackground, EndMargin, Images, OnAlignInsertBefore, OnAlignPosition, OnDrawTab, OnGetImageIndex, OnMeasureTab, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentBackground, SelectedColor, ShrinkToFit, SoftTop, StartMargin, Style, TabHeight, TabPosition, Tabs, UnselectedColor, VisibleTabs | 33 |
| TSCStyleManager | TStyleManager | Vcl.Themes | SCStyle | 0:  | 0 |
| TSCCaptionButtonItem | TCaptionButtonItem | Vcl.TitleBarCtrls | SCCaptionBar | 4: ButtonType, OnPaint, ShowHint, Width | 9 |
| TSCVirtualKeyboard | TVirtualKeyboard | Vcl.Touch.KeyboardTypes | SCVirtualKeyboard | 0:  | 56 |
| TSCValueListEditor | TValueListEditor | Vcl.ValEdit | SCValueListEditor | 36: BorderStyle, Color, DefaultColWidth, DefaultDrawing, DefaultRowHeight, DisplayOptions, DrawingStyle, DropDownRows, FixedColor, FixedCols, GradientEndColor, GradientStartColor, GridLineWidth, KeyOptions, OnDrawCell, OnEditButtonClick, OnGetEditMask, OnGetEditText, OnGetPickList, OnMouseActivate, OnMouseEnter, OnMouseLeave, OnMouseWheelDown, OnMouseWheelUp, OnRowMoved, OnSelectCell, OnSetEditText, OnStringsChange, OnStringsChanging, OnTopLeftChanged, OnValidate, Options, ParentColor, ScrollBars, Strings, TitleCaptions | 24 |
| TSCSearchBox | TSearchBox | Vcl.WinXCtrls | SCSearchBox | 22: Alignment, AutoSelect, AutoSize, ButtonWidth, CanUndoSelText, CharCase, Color, HideSelection, ImeMode, MaxLength, NumbersOnly, OnChange, OnInvokeSearch, OnMouseActivate, OnMouseEnter, OnMouseLeave, ParentColor, PasswordChar, ReadOnly, SearchIndicator, Text, TextHint | 29 |

## 델파이에 없는 클래스 (SC 고유)

| SC 클래스 | 표준 이름 | SC 유닛 |
|---|---|---|
| TSCAccordion | TAccordion | SCAccordion |
| TSCAccordionItem | TAccordionItem | SCAccordion |
| TSCAccordionPanel | TAccordionPanel | SCAccordion |
| TSCAccordionPanelDef | TAccordionPanelDef | SCAccordion |
| TSCAccordionPanelDefs | TAccordionPanelDefs | SCAccordion |
| TSCAccordionSection | TAccordionSection | SCAccordion |
| TSCAlternateRows | TAlternateRows | SCScrollControl |
| TSCAnimEngine | TAnimEngine | SCAnimEngine |
| TSCAnimTrack | TAnimTrack | SCAnimEngine |
| TSCApiKeyAuth | TApiKeyAuth | SCHttpServer.Auth |
| TSCAppBarForm | TAppBarForm | SCAppBar |
| TSCApplicationHelper | TApplicationHelper | SCPlatformForms |
| TSCArchive | TArchive | SCCompress |
| TSCArchiveReader | TArchiveReader | SCCompress |
| TSCArchiveWriter | TArchiveWriter | SCCompress |
| TSCArrayExportSource | TArrayExportSource | SCExport.Source |
| TSCAsync | TAsync | SCAsync |
| TSCAtomicFile | TAtomicFile | SCAtomicFile |
| TSCAutoHideStrip | TAutoHideStrip | SCDock.AutoHide |
| TSCAutoStart | TAutoStart | SCAutoStart |
| TSCBackstage | TBackstage | SCBackstage |
| TSCBackstageItem | TBackstageItem | SCBackstage |
| TSCBackstageItems | TBackstageItems | SCBackstage |
| TSCBadge | TBadge | SCButtons |
| TSCBalloonTip | TBalloonTip | SCBalloonTip |
| TSCBandGrid | TBandGrid | SCBandGrid |
| TSCBarBand | TBarBand | SCBarContainer |
| TSCBarBands | TBarBands | SCBarContainer |
| TSCBarcode | TBarcode | SCBarcode |
| TSCBarContainer | TBarContainer | SCBarContainer |
| TSCBarCustomizeDialog | TBarCustomizeDialog | SCBarCustomize |
| TSCBarItem | TBarItem | SCBarBase |
| TSCBarItems | TBarItems | SCBarBase |
| TSCBarPadding | TBarPadding | SCBarBase |
| TSCBarRenderer | TBarRenderer | SCBar |
| TSCBasicAuth | TBasicAuth | SCHttpServer.Auth |
| TSCBearerAuth | TBearerAuth | SCHttpServer.Auth |
| TSCBitmap32 | TBitmap32 | SCImage.Bitmap32 |
| TSCBlinkManager | TBlinkManager | SCBlink |
| TSCBoolInspectorEditor | TBoolInspectorEditor | SCInspector.Editors |
| TSCBorder | TBorder | SCBase |
| TSCBorderedControl | TBorderedControl | SCBase |
| TSCBorderedGraphicControl | TBorderedGraphicControl | SCBase |
| TSCBreadcrumb | TBreadcrumb | SCBreadcrumb |
| TSCBreadcrumbItem | TBreadcrumbItem | SCBreadcrumb |
| TSCBreadcrumbItems | TBreadcrumbItems | SCBreadcrumb |
| TSCBrushComboBox | TBrushComboBox | SCBrushComboBox |
| TSCBusy | TBusy | SCBusy |
| TSCButtonEdit | TButtonEdit | SCButtonEdit |
| TSCButtonEditItem | TButtonEditItem | SCButtonEdit |
| TSCButtonEditItems | TButtonEditItems | SCButtonEdit |
| TSCButtonGroupItem | TButtonGroupItem | SCButtonGroup |
| TSCButtonGroupItems | TButtonGroupItems | SCButtonGroup |
| TSCByteAnimation | TByteAnimation | SCAnimation |
| TSCByteArrayPool | TByteArrayPool | SCBuffer |
| TSCByteBuffer | TByteBuffer | SCBuffer |
| TSCCalcEdit | TCalcEdit | SCCalculator |
| TSCCalcEngine | TCalcEngine | SCCalcEngine |
| TSCCalculator | TCalculator | SCCalculator |
| TSCCalendarLunar | TCalendarLunar | SCMonthCalendar |
| TSCCalendarMark | TCalendarMark | SCMonthCalendar |
| TSCCalendarMarks | TCalendarMarks | SCMonthCalendar |
| TSCCalendarWeekOptions | TCalendarWeekOptions | SCCalendarOptions |
| TSCCanvasBase | TCanvasBase | SCCanvas |
| TSCCanvasBrush | TCanvasBrush | SCCanvas |
| TSCCanvasFont | TCanvasFont | SCCanvas |
| TSCCanvasPen | TCanvasPen | SCCanvas |
| TSCCaptionBar | TCaptionBar | SCCaptionBar |
| TSCCaptionButton | TCaptionButton | SCCaptionButton |
| TSCCaptionButtonItems | TCaptionButtonItems | SCCaptionBar |
| TSCCaptionButtonRenderer | TCaptionButtonRenderer | SCCaptionBar |
| TSCCardView | TCardView | SCCardView |
| TSCChangeTracker | TChangeTracker | SCGridChangeTracker |
| TSCCheckDropList | TCheckDropList | SCDropDownButton |
| TSCCheckGroup | TCheckGroup | SCCheckGroup |
| TSCCheckItem | TCheckItem | SCCheckGroup |
| TSCChip | TChip | SCChip |
| TSCCircuitBreaker | TCircuitBreaker | SCResilience |
| TSCClassInspectorEditor | TClassInspectorEditor | SCInspector.Editors |
| TSCClickOverlay | TClickOverlay | SCClickEffect |
| TSCCodeEditor | TCodeEditor | TextEditor.SCCodeEditor |
| TSCCodeEditorAction | TCodeEditorAction | TextEditor.SCActions |
| TSCCodeEditorCopyAction | TCodeEditorCopyAction | TextEditor.SCActions |
| TSCCodeEditorCutAction | TCodeEditorCutAction | TextEditor.SCActions |
| TSCCodeEditorPasteAction | TCodeEditorPasteAction | TextEditor.SCActions |
| TSCCodeEditorRedoAction | TCodeEditorRedoAction | TextEditor.SCActions |
| TSCCodeEditorSelectAllAction | TCodeEditorSelectAllAction | TextEditor.SCActions |
| TSCCodeEditorUndoAction | TCodeEditorUndoAction | TextEditor.SCActions |
| TSCCollectionInspectorEditor | TCollectionInspectorEditor | SCInspector.Editors |
| TSCColorAnimation | TColorAnimation | SCAnimation |
| TSCColorButton | TColorButton | SCColorButton |
| TSCColorInspectorEditor | TColorInspectorEditor | SCInspector.Editors |
| TSCColorPalette | TColorPalette | SCColorButton |
| TSCColumnFilter | TColumnFilter | SCGrid |
| TSCComboItemData | TComboItemData | SCComboBox |
| TSCComboStrings | TComboStrings | SCComboBox |
| TSCCommand | TCommand | SCCommand |
| TSCCommandAction | TCommandAction | SCCommand |
| TSCCommandItem | TCommandItem | SCCommandList |
| TSCCommandItems | TCommandItems | SCCommandList |
| TSCCommandLine | TCommandLine | SCCommandLine |
| TSCCommandLineSpec | TCommandLineSpec | SCCommandLine |
| TSCCommandLink | TCommandLink | SCTaskDialog |
| TSCCommandList | TCommandList | SCCommandList |
| TSCCommandManager | TCommandManager | SCCommand |
| TSCCommandView | TCommandView | SCCommandView |
| TSCCompactStore | TCompactStore | SCCompactStore |
| TSCCompress | TCompress | SCCompress |
| TSCContainerSection | TContainerSection | SCContainer |
| TSCContentAction | TContentAction | SCActions |
| TSCContentDesc | TContentDesc | SCContentPanel |
| TSCContentFooter | TContentFooter | SCContentPanel |
| TSCContentPanel | TContentPanel | SCContentPanel |
| TSCContentTitle | TContentTitle | SCContentPanel |
| TSCContentToggle | TContentToggle | SCContentPanel |
| TSCContextRegistry | TContextRegistry | SCContextRegistry |
| TSCControlHelper | TControlHelper | SCPlatformControls |
| TSCCrashReport | TCrashReport | SCCrashReport |
| TSCCronBuilderDialog | TCronBuilderDialog | SCCronBuilderDialog |
| TSCCrypt | TCrypt | SCCrypt |
| TSCCsv | TCsv | SCCsv |
| TSCCsvReader | TCsvReader | SCCsv |
| TSCCsvWriter | TCsvWriter | SCCsv |
| TSCCursorInspectorEditor | TCursorInspectorEditor | SCInspector.Editors |
| TSCCustomAnimation | TCustomAnimation | SCAnimation |
| TSCCustomBar | TCustomBar | SCBarBase |
| TSCCustomContainer | TCustomContainer | SCContainer |
| TSCCustomGraphicLabel | TCustomGraphicLabel | SCLabels |
| TSCCustomGridAction | TCustomGridAction | SCGridActions |
| TSCCustomItemGroup | TCustomItemGroup | SCItemGroup |
| TSCCustomObjectInspector | TCustomObjectInspector | SCInspector |
| TSCCustomVerticalGrid | TCustomVerticalGrid | SCVerticalGrid |
| TSCD2DBitmapCanvas | TD2DBitmapCanvas | SCD2DBitmap |
| TSCD2DCanvas | TD2DCanvas | SCDirect2D |
| TSCD2DHwndCanvas | TD2DHwndCanvas | SCD2DHwnd |
| TSCD2DPrinter | TD2DPrinter | SCPrintD2D |
| TSCDataExport | TDataExport | SCExport.Manager |
| TSCDataModule | TDataModule | SCDataModule |
| TSCDataSetCursor | TDataSetCursor | SCDataSetBinding |
| TSCDataSetFieldBinding | TDataSetFieldBinding | SCDataSetBinding |
| TSCDataSetRowBinding | TDataSetRowBinding | SCDataSetBinding |
| TSCDateRangePicker | TDateRangePicker | SCDateRangePicker |
| TSCDbBadge | TDbBadge | SCDbExtraCtrls |
| TSCDbBandGrid | TDbBandGrid | SCDbBandGrid |
| TSCDbBarcode | TDbBarcode | SCDbMoreCtrls |
| TSCDbBoardBinder | TDbBoardBinder | SCDbBoardCtrls |
| TSCDbBoardDataLink | TDbBoardDataLink | SCDbBoardCtrls |
| TSCDbBrushComboBox | TDbBrushComboBox | SCDbMoreCtrls |
| TSCDbButtonEdit | TDbButtonEdit | SCDbCtrls |
| TSCDbCalcEdit | TDbCalcEdit | SCDbExtraCtrls |
| TSCDbCardView | TDbCardView | SCDbListCtrls |
| TSCDbCatalog | TDbCatalog | SCDbTemplate |
| TSCDbCheckBox | TDbCheckBox | SCDbCtrls |
| TSCDbCheckGroup | TDbCheckGroup | SCDbMoreCtrls |
| TSCDbColorButton | TDbColorButton | SCDbCtrls |
| TSCDbColorPalette | TDbColorPalette | SCDbMoreCtrls |
| TSCDbComboBox | TDbComboBox | SCDbCtrls |
| TSCDbComboEdit | TDbComboEdit | SCDbCtrls |
| TSCDbDateRangePicker | TDbDateRangePicker | SCDbExtraCtrls |
| TSCDbDateTimePicker | TDbDateTimePicker | SCDbCtrls |
| TSCDbDirectoryEdit | TDbDirectoryEdit | SCDbExtraCtrls |
| TSCDbDropDownCheckBoxButton | TDbDropDownCheckBoxButton | SCDbMoreCtrls |
| TSCDbDropDownTreeViewButton | TDbDropDownTreeViewButton | SCDbMoreCtrls |
| TSCDbDualListBox | TDbDualListBox | SCDbMoreCtrls |
| TSCDbEdit | TDbEdit | SCDbCtrls |
| TSCDbFileEdit | TDbFileEdit | SCDbExtraCtrls |
| TSCDbFlapDisplay | TDbFlapDisplay | SCDbExtraCtrls |
| TSCDbFontComboBox | TDbFontComboBox | SCDbMoreCtrls |
| TSCDbFontSizeComboBox | TDbFontSizeComboBox | SCDbMoreCtrls |
| TSCDbFontStyleGroup | TDbFontStyleGroup | SCDbMoreCtrls |
| TSCDbGantt | TDbGantt | SCDbBoardCtrls |
| TSCDbGauge | TDbGauge | SCDbMoreCtrls |
| TSCDbGrid | TDbGrid | SCDbGrid |
| TSCDbHexViewer | TDbHexViewer | SCDbExtraCtrls |
| TSCDbHtmlViewer | TDbHtmlViewer | SCDbExtraCtrls |
| TSCDbImage | TDbImage | SCDbCtrls |
| TSCDbKanban | TDbKanban | SCDbBoardCtrls |
| TSCDbKeyCaptureEdit | TDbKeyCaptureEdit | SCDbValueCtrls |
| TSCDbKnob | TDbKnob | SCDbValueCtrls |
| TSCDbLineStyleComboBox | TDbLineStyleComboBox | SCDbMoreCtrls |
| TSCDbLineWidthComboBox | TDbLineWidthComboBox | SCDbMoreCtrls |
| TSCDbLinkLabel | TDbLinkLabel | SCDbExtraCtrls |
| TSCDbListBox | TDbListBox | SCDbCtrls |
| TSCDbListButton | TDbListButton | SCDbMoreCtrls |
| TSCDbListLink | TDbListLink | SCDbListCtrls |
| TSCDbListView | TDbListView | SCDbListCtrls |
| TSCDbLookupCombo | TDbLookupCombo | SCDbLookupCombo |
| TSCDbMarkdownEditor | TDbMarkdownEditor | SCDbMarkdownEditor |
| TSCDbMaskEdit | TDbMaskEdit | SCDbCtrls |
| TSCDbMemo | TDbMemo | SCDbCtrls |
| TSCDbMiniChart | TDbMiniChart | SCDbListCtrls |
| TSCDbMonthCalendar | TDbMonthCalendar | SCDbCtrls |
| TSCDbOrgChart | TDbOrgChart | SCDbBoardCtrls |
| TSCDbOtpInput | TDbOtpInput | SCDbValueCtrls |
| TSCDbPasswordEdit | TDbPasswordEdit | SCDbExtraCtrls |
| TSCDbPivotDataLink | TDbPivotDataLink | SCDbBoardCtrls |
| TSCDbPivotLink | TDbPivotLink | SCDbBoardCtrls |
| TSCDbProgressBar | TDbProgressBar | SCDbValueCtrls |
| TSCDbRadioButton | TDbRadioButton | SCDbMoreCtrls |
| TSCDbRadioGroup | TDbRadioGroup | SCDbCtrls |
| TSCDbRangeSlider | TDbRangeSlider | SCDbValueCtrls |
| TSCDbRating | TDbRating | SCDbCtrls |
| TSCDbScheduler | TDbScheduler | SCDbBoardCtrls |
| TSCDbSchemaExtractor | TDbSchemaExtractor | SCDbSchemaExtractor |
| TSCDbScrollBar | TDbScrollBar | SCDbMoreCtrls |
| TSCDbScrollText | TDbScrollText | SCDbMoreCtrls |
| TSCDbSearchBox | TDbSearchBox | SCDbMoreCtrls |
| TSCDbSegmentedButton | TDbSegmentedButton | SCDbValueCtrls |
| TSCDbShellTreeComboBox | TDbShellTreeComboBox | SCDbMoreCtrls |
| TSCDbSignaturePad | TDbSignaturePad | SCDbExtraCtrls |
| TSCDbSlider | TDbSlider | SCDbCtrls |
| TSCDbSpinEdit | TDbSpinEdit | SCDbCtrls |
| TSCDbStepper | TDbStepper | SCDbValueCtrls |
| TSCDbSwitch | TDbSwitch | SCDbCtrls |
| TSCDbTagEdit | TDbTagEdit | SCDbValueCtrls |
| TSCDbTemplateApplier | TDbTemplateApplier | SCDbTemplate |
| TSCDbText | TDbText | SCDbCtrls |
| TSCDbTextViewer | TDbTextViewer | SCDbExtraCtrls |
| TSCDbThumbView | TDbThumbView | SCDbListCtrls |
| TSCDbTimeLine | TDbTimeLine | SCDbListCtrls |
| TSCDbToggleButton | TDbToggleButton | SCDbValueCtrls |
| TSCDbTreeList | TDbTreeList | SCDbTreeList |
| TSCDbTreeListDataLink | TDbTreeListDataLink | SCDbTreeList |
| TSCDbTreeView | TDbTreeView | SCDbBoardCtrls |
| TSCDbUpDown | TDbUpDown | SCDbMoreCtrls |
| TSCDbValueListEditor | TDbValueListEditor | SCDbMoreCtrls |
| TSCDbVertGridDataLink | TDbVertGridDataLink | SCDbVerticalGrid |
| TSCDbVerticalGrid | TDbVerticalGrid | SCDbVerticalGrid |
| TSCDbVolumeControl | TDbVolumeControl | SCDbValueCtrls |
| TSCDbWaveProgressBar | TDbWaveProgressBar | SCDbValueCtrls |
| TSCDebouncer | TDebouncer | SCResilience |
| TSCDeployClient | TDeployClient | SCUpdate.Http |
| TSCDeployStore | TDeployStore | SCDeploy.Store |
| TSCDesktopForm | TDesktopForm | SCAppBar |
| TSCDialog | TDialog | SCForm |
| TSCDialogFooter | TDialogFooter | SCDialogFooter |
| TSCDialogService | TDialogService | SCDialogService |
| TSCDiffConnector | TDiffConnector | TextEditor.SCDiffViewer |
| TSCDiffViewer | TDiffViewer | TextEditor.SCDiffViewer |
| TSCDirectoryEdit | TDirectoryEdit | SCButtonEdit |
| TSCDivider | TDivider | SCDivider |
| TSCDividerLine | TDividerLine | SCDivider |
| TSCDockDragGhost | TDockDragGhost | SCDock.DragGhost |
| TSCDockFloatForm | TDockFloatForm | SCDock.Float |
| TSCDockGuides | TDockGuides | SCDock.Guides |
| TSCDockHost | TDockHost | SCDock.Host |
| TSCDockLayout | TDockLayout | SCDock.Layout |
| TSCDockManager | TDockManager | SCDock.Manager |
| TSCDockNode | TDockNode | SCDock.Layout |
| TSCDockPanel | TDockPanel | SCDock.Panel |
| TSCDockSite | TDockSite | SCDock.Site |
| TSCDockSplitter | TDockSplitter | SCDock.Splitter |
| TSCDockTabControl | TDockTabControl | SCDock.TabControl |
| TSCDocumentRuler | TDocumentRuler | SCDocumentRuler |
| TSCDownloadDialog | TDownloadDialog | SCDownloadDialog |
| TSCDownloader | TDownloader | SCDownloader |
| TSCDropDownButton | TDropDownButton | SCDropDownButton |
| TSCDropDownCheckBoxButton | TDropDownCheckBoxButton | SCDropDownButton |
| TSCDropDownContent | TDropDownContent | SCDropDownButton |
| TSCDropdownEdit | TDropdownEdit | SCButtonEdit |
| TSCDropdownFrame | TDropdownFrame | SCDropdownFrame |
| TSCDropDownItem | TDropDownItem | SCDropDownButton |
| TSCDropDownItems | TDropDownItems | SCDropDownButton |
| TSCDropDownList | TDropDownList | SCDropDownButton |
| TSCDropDownTreeViewButton | TDropDownTreeViewButton | SCDropDownButton |
| TSCDualListBox | TDualListBox | SCDualListBox |
| TSCEdgeHit | TEdgeHit | SCResizeGrip |
| TSCEdgeLine | TEdgeLine | SCResizeGrip |
| TSCEditorFindController | TEditorFindController | TextEditor.SCFind |
| TSCEditorFindDialog | TEditorFindDialog | TextEditor.SCFindDialog |
| TSCEditorKeymapDialog | TEditorKeymapDialog | TextEditor.SCKeymapDialog |
| TSCEditorKeymapEditor | TEditorKeymapEditor | TextEditor.SCKeymapEditor |
| TSCEditorStatusBar | TEditorStatusBar | TextEditor.SCStatusBar |
| TSCEditorStatusPanel | TEditorStatusPanel | TextEditor.SCStatusBar |
| TSCEditorStatusPanels | TEditorStatusPanels | TextEditor.SCStatusBar |
| TSCElevate | TElevate | SCElevate |
| TSCEmail | TEmail | SCEmail |
| TSCEnum | TEnum | SCEnumerable |
| TSCEnumHelper | TEnumHelper | SCEnumHelper |
| TSCEnumInspectorEditor | TEnumInspectorEditor | SCInspector.Editors |
| TSCEventBus | TEventBus | SCEventBus |
| TSCEventLog | TEventLog | SCService.EventLog |
| TSCExcelAnalyzer | TExcelAnalyzer | SCExcelAnalyzer |
| TSCExcelDiffer | TExcelDiffer | SCExcelDiffer |
| TSCExcelImportManifest | TExcelImportManifest | SCExcelImportManifest |
| TSCExcelImportRunner | TExcelImportRunner | SCExcelImportRunner |
| TSCExcelLinkRegistry | TExcelLinkRegistry | SCExcelLinkRegistry |
| TSCExcelLinkRunner | TExcelLinkRunner | SCExcelLinkRunner |
| TSCExcelMerge | TExcelMerge | SCExcelMerge |
| TSCExcelSnapshotMgr | TExcelSnapshotMgr | SCExcelSnapshot |
| TSCExcelSyncRunner | TExcelSyncRunner | SCExcelSyncRunner |
| TSCExcelTemplate | TExcelTemplate | SCExcelTemplate |
| TSCExcelTransform | TExcelTransform | SCExcelTransform |
| TSCExcelTwoWayRunner | TExcelTwoWayRunner | SCExcelTwoWayRunner |
| TSCExcelValidator | TExcelValidator | SCExcelValidator |
| TSCExceptionDialog | TExceptionDialog | SCExceptionDialog |
| TSCExportAction | TExportAction | SCActions |
| TSCExportFormatBase | TExportFormatBase | SCExport.Base |
| TSCFileEdit | TFileEdit | SCButtonEdit |
| TSCFileShareServer | TFileShareServer | SCFileShare |
| TSCFileStorage | TFileStorage | SCStorage |
| TSCFileTreeView | TFileTreeView | SCFileTreeView |
| TSCFileWatcher | TFileWatcher | SCFileWatcher |
| TSCFilterBuilderForm | TFilterBuilderForm | SCGridFilterBuilderDlg |
| TSCFilterEditor | TFilterEditor | SCFilterEditor |
| TSCFilterNode | TFilterNode | SCGridFilterBuilder |
| TSCFindAction | TFindAction | SCActions |
| TSCFlapColors | TFlapColors | SCFlapDisplay |
| TSCFlapDisplay | TFlapDisplay | SCFlapDisplay |
| TSCFlapTiles | TFlapTiles | SCFlapDisplay |
| TSCFlatButton | TFlatButton | SCButtons |
| TSCFloatAnimation | TFloatAnimation | SCAnimation |
| TSCFloatingBar | TFloatingBar | SCBar.Floating |
| TSCFolderBlobSource | TFolderBlobSource | SCUpdate.Engine |
| TSCFolderUpdateProvider | TFolderUpdateProvider | SCUpdate.Packages |
| TSCFontComboBox | TFontComboBox | SCFontComboBox |
| TSCFontInspectorEditor | TFontInspectorEditor | SCInspector.Editors |
| TSCFontSizeComboBox | TFontSizeComboBox | SCFontComboBox |
| TSCFontStyleGroup | TFontStyleGroup | SCFontStyleGroup |
| TSCFormat | TFormat | SCFormat |
| TSCFormHelper | TFormHelper | SCPlatformForms |
| TSCFormManager | TFormManager | SCModuleManager |
| TSCFormManagerPackageHost | TFormManagerPackageHost | SCUpdate.Packages.Forms |
| TSCFormPageControl | TFormPageControl | SCFormContainer |
| TSCFramelessForm | TFramelessForm | SCForm |
| TSCGantt | TGantt | SCGantt |
| TSCGanttTask | TGanttTask | SCGantt |
| TSCGanttTasks | TGanttTasks | SCGantt |
| TSCGaugeRange | TGaugeRange | SCGauge |
| TSCGaugeRanges | TGaugeRanges | SCGauge |
| TSCGeoJson | TGeoJson | SCGeoJson |
| TSCGhostWindow | TGhostWindow | SCGhostWindow |
| TSCGlobal | TGlobal | SCGlobal |
| TSCGlyphs | TGlyphs | SCGlyphs |
| TSCGraphEdgeItem | TGraphEdgeItem | SCGraphView |
| TSCGraphEdges | TGraphEdges | SCGraphView |
| TSCGraphicInspectorEditor | TGraphicInspectorEditor | SCInspector.Editors |
| TSCGraphLayout | TGraphLayout | SCGraphLayout |
| TSCGraphNodeItem | TGraphNodeItem | SCGraphView |
| TSCGraphNodes | TGraphNodes | SCGraphView |
| TSCGraphView | TGraphView | SCGraphView |
| TSCGrey | TGrey | SCColor |
| TSCGrid | TGrid | SCGrid |
| TSCGridAction | TGridAction | SCGridActions |
| TSCGridBand | TGridBand | SCBandGrid |
| TSCGridBands | TGridBands | SCBandGrid |
| TSCGridBinderDataLink | TGridBinderDataLink | SCGridDataBinder |
| TSCGridBox | TGridBox | SCGridBox |
| TSCGridClearFiltersAction | TGridClearFiltersAction | SCGridActions |
| TSCGridColorInplaceEdit | TGridColorInplaceEdit | SCGridEditorAdapters |
| TSCGridColumn | TGridColumn | SCGrid |
| TSCGridColumns | TGridColumns | SCGrid |
| TSCGridComboInplaceEdit | TGridComboInplaceEdit | SCGridEditors |
| TSCGridCommandSet | TGridCommandSet | SCGridCommands |
| TSCGridDataBinder | TGridDataBinder | SCGridDataBinder |
| TSCGridDateInplaceEdit | TGridDateInplaceEdit | SCGridEditors |
| TSCGridEditors | TGridEditors | SCGrid |
| TSCGridFilterContent | TGridFilterContent | SCGridFilter |
| TSCGridFilterFooter | TGridFilterFooter | SCGridFilter |
| TSCGridFilterPopup | TGridFilterPopup | SCGridFilter |
| TSCGridFontInplaceEdit | TGridFontInplaceEdit | SCGridEditorAdapters |
| TSCGridFontSizeInplaceEdit | TGridFontSizeInplaceEdit | SCGridEditorAdapters |
| TSCGridGrouping | TGridGrouping | SCGrid |
| TSCGridMemoInplaceEdit | TGridMemoInplaceEdit | SCGridEditors |
| TSCGridMenuItem | TGridMenuItem | SCGrid |
| TSCGridMenuItems | TGridMenuItems | SCGrid |
| TSCGridPlacementItem | TGridPlacementItem | SCGridPanel |
| TSCGridPlacements | TGridPlacements | SCGridPanel |
| TSCGridPrintAction | TGridPrintAction | SCGridActions |
| TSCGridRowList | TGridRowList | SCGrid |
| TSCGridSelectAllAction | TGridSelectAllAction | SCGridActions |
| TSCGridSelection | TGridSelection | SCGridSelection |
| TSCGridSpinInplaceEdit | TGridSpinInplaceEdit | SCGridEditors |
| TSCGridStyleRule | TGridStyleRule | SCGridStyleRules |
| TSCGridStyleRules | TGridStyleRules | SCGridStyleRules |
| TSCGridTextEdit | TGridTextEdit | SCGridEditors |
| TSCGridToolBar | TGridToolBar | SCGridToolBar |
| TSCGridUndoStack | TGridUndoStack | SCGridUndo |
| TSCHash | THash | SCHash |
| TSCHelpDoc | THelpDoc | SCHelp.Doc |
| TSCHelpLabel | THelpLabel | SCLabels |
| TSCHelpMap | THelpMap | SCHelp.Map |
| TSCHelpMode | THelpMode | SCHelp |
| TSCHelpWebPopup | THelpWebPopup | SCHelp.WebViewer |
| TSCHelpWebViewer | THelpWebViewer | SCHelp.WebViewer |
| TSCHexViewer | THexViewer | SCHexViewer |
| TSCHighlighterItem | THighlighterItem | TextEditor.SCHighlighterLibrary |
| TSCHighlighterItems | THighlighterItems | TextEditor.SCHighlighterLibrary |
| TSCHighlighterLibrary | THighlighterLibrary | TextEditor.SCHighlighterLibrary |
| TSCHintPolicy | THintPolicy | SCHintWindow |
| TSCHtmlRenderer | THtmlRenderer | SCHtmlText |
| TSCHtmlViewer | THtmlViewer | SCHtmlViewer |
| TSCHttpBlobSource | THttpBlobSource | SCUpdate.Http |
| TSCHttpUpdateProvider | THttpUpdateProvider | SCUpdate.Packages |
| TSCHueSatField | THueSatField | SCColorPicker |
| TSCIconButton | TIconButton | SCButtons |
| TSCIdleLock | TIdleLock | SCIdleLock |
| TSCIdleLockCover | TIdleLockCover | SCIdleLock |
| TSCImageBitmapBridge | TImageBitmapBridge | SCImage.VclBridge |
| TSCImageButton | TImageButton | SCButtons |
| TSCImageGraphic | TImageGraphic | SCImage.VclBridge.Graphic |
| TSCImageItem | TImageItem | SCImageList |
| TSCImageListLink | TImageListLink | SCImageList |
| TSCImageOverlay | TImageOverlay | SCImageBox |
| TSCImapClient | TImapClient | SCEmail |
| TSCIndicator | TIndicator | SCGrid |
| TSCInfoBar | TInfoBar | SCInfoBar |
| TSCInlineDialog | TInlineDialog | SCInlineDialog |
| TSCInputBox | TInputBox | SCInputBox |
| TSCInputDialog | TInputDialog | SCInputDialog |
| TSCInspectorCollectionDialog | TInspectorCollectionDialog | SCInspector.Dialogs |
| TSCInspectorComboEdit | TInspectorComboEdit | SCInspector |
| TSCInspectorEditor | TInspectorEditor | SCInspector.Editors |
| TSCInspectorGraphicDialog | TInspectorGraphicDialog | SCInspector.Dialogs |
| TSCInspectorItem | TInspectorItem | SCInspector.Types |
| TSCInspectorStringsDialog | TInspectorStringsDialog | SCInspector.Dialogs |
| TSCIntAnimation | TIntAnimation | SCAnimation |
| TSCIpcPipeClient | TIpcPipeClient | SCIpc.Pipe |
| TSCIpcPipeConnection | TIpcPipeConnection | SCIpc.Pipe |
| TSCIpcPipeServer | TIpcPipeServer | SCIpc.Pipe |
| TSCItem | TItem | SCItems |
| TSCItemActionLink | TItemActionLink | SCItemAction |
| TSCItems | TItems | SCItems |
| TSCJsonArrayHelper | TJsonArrayHelper | SCJsonHelpers |
| TSCJsonFieldBinding | TJsonFieldBinding | SCJsonBinding |
| TSCJsonHelper | TJsonHelper | SCJsonHelpers |
| TSCJsonObjectHelper | TJsonObjectHelper | SCJsonHelpers |
| TSCJsonRpcClient | TJsonRpcClient | SCJsonRpc.Client |
| TSCJsonRpcDispatcher | TJsonRpcDispatcher | SCIpc.JsonRpc |
| TSCJsonRpcHttpTransport | TJsonRpcHttpTransport | SCJsonRpc.Http |
| TSCJsonSource | TJsonSource | SCJsonBinding |
| TSCKanban | TKanban | SCKanban |
| TSCKanbanCard | TKanbanCard | SCKanban |
| TSCKanbanCards | TKanbanCards | SCKanban |
| TSCKanbanCardStyle | TKanbanCardStyle | SCKanban |
| TSCKanbanColumn | TKanbanColumn | SCKanban |
| TSCKanbanColumns | TKanbanColumns | SCKanban |
| TSCKanbanLane | TKanbanLane | SCKanban |
| TSCKanbanLanes | TKanbanLanes | SCKanban |
| TSCKeyBindings | TKeyBindings | SCEvents |
| TSCKeyCaptureEdit | TKeyCaptureEdit | SCKeyCaptureEdit |
| TSCKeymap | TKeymap | SCKeymap |
| TSCKeymapEditorDialog | TKeymapEditorDialog | SCKeymapEditor |
| TSCKeymapRegistry | TKeymapRegistry | SCKeymap |
| TSCKnob | TKnob | SCKnob |
| TSCKoreanHolidays | TKoreanHolidays | SCHoliday |
| TSCLang | TLang | SCLang |
| TSCLayoutOverlay | TLayoutOverlay | SCLayoutPanel |
| TSCLayoutPanel | TLayoutPanel | SCLayoutPanel |
| TSCLine | TLine | SCLine |
| TSCLineStyleComboBox | TLineStyleComboBox | SCLineCombos |
| TSCLineWidthComboBox | TLineWidthComboBox | SCLineCombos |
| TSCLink | TLink | SCLink |
| TSCLinkDispatcher | TLinkDispatcher | SCLink |
| TSCLinkManager | TLinkManager | SCLink |
| TSCListBoxStrings | TListBoxStrings | SCListBox |
| TSCListButton | TListButton | SCDropDownButton |
| TSCListRow | TListRow | SCDropDownButton |
| TSCListRows | TListRows | SCDropDownButton |
| TSCLogContext | TLogContext | SCLogContext |
| TSCLogFilter | TLogFilter | SCLogViewer |
| TSCLogHighlighter | TLogHighlighter | SCLogHighlighter |
| TSCLogHighlightRule | TLogHighlightRule | SCLogHighlighter |
| TSCLogHighlightRules | TLogHighlightRules | SCLogHighlighter |
| TSCLoginCaption | TLoginCaption | SCShellLogin.Caption |
| TSCLoginDialog | TLoginDialog | SCShellLogin |
| TSCLogObjectHelper | TLogObjectHelper | SCLog.Objects |
| TSCLogRelay | TLogRelay | SCLog.Relay |
| TSCLogSink | TLogSink | SCLogSink |
| TSCLogViewer | TLogViewer | SCLogViewer |
| TSCLogVisibility | TLogVisibility | SCLogViewer |
| TSCLookupListLink | TLookupListLink | SCDbLookupCombo |
| TSCLottieAnimation | TLottieAnimation | SCLottie |
| TSCLottieButton | TLottieButton | SCLottie |
| TSCLottieControl | TLottieControl | SCLottie |
| TSCLottieViewer | TLottieViewer | SCLottie |
| TSCLuminanceBar | TLuminanceBar | SCColorPicker |
| TSCMainForm | TMainForm | SCMainForm |
| TSCManifest | TManifest | SCManifest |
| TSCManifestSigner | TManifestSigner | SCUpdate.Manifest |
| TSCManual | TManual | SCManual |
| TSCManualInspectorEditor | TManualInspectorEditor | SCInspector.Manual |
| TSCManualInspectorSource | TManualInspectorSource | SCInspector.Manual |
| TSCManualValue | TManualValue | SCInspector.Manual |
| TSCMarkdownAst | TMarkdownAst | TextEditor.SCMarkdownLint |
| TSCMarkdownEditor | TMarkdownEditor | SCMarkdownEditor |
| TSCMarkdownLinter | TMarkdownLinter | TextEditor.SCMarkdownLint |
| TSCMarkdownSourceEditor | TMarkdownSourceEditor | TextEditor.SCMarkdownSource |
| TSCMarkdownViewer | TMarkdownViewer | SCMarkdownViewer |
| TSCMarkdownViewerCover | TMarkdownViewerCover | SCMarkdownViewer |
| TSCMcpAppServerHost | TMcpAppServerHost | SCMcpAppServerHost |
| TSCMcpAutoTools | TMcpAutoTools | SCMcp.AutoTools |
| TSCMcpClient | TMcpClient | SCHttp.Mcp |
| TSCMcpClientBase | TMcpClientBase | SCHttp.Mcp |
| TSCMcpClientPool | TMcpClientPool | SCMcp.ClientPool |
| TSCMcpContext | TMcpContext | SCMcp.Protocol |
| TSCMcpHttpBridge | TMcpHttpBridge | SCMcp.HttpBridge |
| TSCMcpProtocol | TMcpProtocol | SCMcp.Protocol |
| TSCMcpRegistry | TMcpRegistry | SCMcp.Registry |
| TSCMcpServer | TMcpServer | SCMcp.Server |
| TSCMcpStdioServer | TMcpStdioServer | SCMcp.StdioServer |
| TSCMcpSubscription | TMcpSubscription | SCMcp.Protocol |
| TSCMcpTask | TMcpTask | SCMcp.Protocol |
| TSCMcpTool | TMcpTool | SCMcp.Protocol |
| TSCMcpToolCatalog | TMcpToolCatalog | SCMcp.ToolCatalog |
| TSCMcpToolRegistry | TMcpToolRegistry | SCMcp.ToolRegistry |
| TSCMediaAction | TMediaAction | SCActions |
| TSCMemoize | TMemoize | SCCache |
| TSCMemoryStorage | TMemoryStorage | SCStorage |
| TSCMemoStrings | TMemoStrings | SCMemo |
| TSCMenuBar | TMenuBar | SCBar |
| TSCMenuButton | TMenuButton | SCButtons |
| TSCMenuItems | TMenuItems | SCBar |
| TSCMenuKeys | TMenuKeys | SCBar |
| TSCMermaid | TMermaid | SCMermaid |
| TSCMessageDialog | TMessageDialog | SCMessageDialog |
| TSCMethodInspectorEditor | TMethodInspectorEditor | SCInspector.Editors |
| TSCMiniChart | TMiniChart | SCMiniChart |
| TSCMiniSeries | TMiniSeries | SCMiniChart |
| TSCMiniSeriesList | TMiniSeriesList | SCMiniChart |
| TSCModulePackage | TModulePackage | SCModuleManager |
| TSCModuleResidents | TModuleResidents | SCModuleResidents |
| TSCMultiColumnList | TMultiColumnList | SCDropDownButton |
| TSCNavHeader | TNavHeader | SCNavView |
| TSCNavigateAction | TNavigateAction | SCActions |
| TSCNavItem | TNavItem | SCNavView |
| TSCNavItems | TNavItems | SCNavView |
| TSCNavView | TNavView | SCNavView |
| TSCNotifyObserver | TNotifyObserver | SCDataBinding |
| TSCObjectInspector | TObjectInspector | SCInspector |
| TSCOrgChart | TOrgChart | SCOrgChart |
| TSCOrgNode | TOrgNode | SCOrgChart |
| TSCOrgNodes | TOrgNodes | SCOrgChart |
| TSCOtpInput | TOtpInput | SCOtpInput |
| TSCOwnedCollection | TOwnedCollection | SCBase |
| TSCOwnedValue | TOwnedValue | SCValue |
| TSCPackageManager | TPackageManager | SCUpdate.Packages |
| TSCPackageOperation | TPackageOperation | SCUpdate.Packages |
| TSCPackageResolver | TPackageResolver | SCUpdate.Resolver |
| TSCPageTabSheet | TPageTabSheet | SCPageControl |
| TSCPartTransition | TPartTransition | SCAnimEngine |
| TSCPasswordDialog | TPasswordDialog | SCPasswordDialog |
| TSCPasswordEdit | TPasswordEdit | SCButtonEdit |
| TSCPasswordLoginDialog | TPasswordLoginDialog | SCShellLogin |
| TSCPath | TPath | SCGlobal |
| TSCPerfMonitor | TPerfMonitor | SCPerfMonitor |
| TSCPersistent | TPersistent | SCPersistent |
| TSCPivotAreaBox | TPivotAreaBox | SCPivotFieldList |
| TSCPivotAvailableList | TPivotAvailableList | SCPivotFieldList |
| TSCPivotDataSetSource | TPivotDataSetSource | SCPivotDataSetSource |
| TSCPivotFieldList | TPivotFieldList | SCPivotFieldList |
| TSCPivotGrid | TPivotGrid | SCPivotGrid |
| TSCPivotValueDlgForm | TPivotValueDlgForm | SCPivotValueDlg |
| TSCPixelBuffer | TPixelBuffer | SCPixelBuffer |
| TSCPop3Client | TPop3Client | SCEmail |
| TSCPopupControl | TPopupControl | SCPopupControl |
| TSCPreviewSheet | TPreviewSheet | SCPrintPreview |
| TSCPrintAction | TPrintAction | SCActions |
| TSCPrinterDefaults | TPrinterDefaults | SCPrinterSetupDialog |
| TSCPrintExport | TPrintExport | SCPrintExport |
| TSCPrintJob | TPrintJob | SCPrint |
| TSCPrintPreviewForm | TPrintPreviewForm | SCPrintPreview |
| TSCProperty | TProperty | SCProperty |
| TSCQJSDebugger | TQJSDebugger | SCQuickJS.Debugger |
| TSCRadioButtonGroup | TRadioButtonGroup | SCCheckControls |
| TSCRangeExportSource | TRangeExportSource | SCExport.Source |
| TSCRangeSlider | TRangeSlider | SCRangeSlider |
| TSCRateLimiter | TRateLimiter | SCResilience |
| TSCRaTeX | TRaTeX | SCRaTeX |
| TSCRating | TRating | SCRating |
| TSCRawPackageLoader | TRawPackageLoader | SCUpdate.Packages |
| TSCReadWriteLock | TReadWriteLock | SCSyncObjs |
| TSCRecurrence | TRecurrence | SCScheduler |
| TScreen | Treen | SCPlatformForms |
| TSCRegEx | TRegEx | SCRegEx |
| TSCRegexMask | TRegexMask | SCRegexMask |
| TSCRegistry | TRegistry | SCRegistry |
| TSCRejectedKey | TRejectedKey | SCKeyCaptureEdit |
| TSCRejectedKeys | TRejectedKeys | SCKeyCaptureEdit |
| TSCReportCatalog | TReportCatalog | SCReportTemplate |
| TSCReportRenderer | TReportRenderer | SCReportRenderer |
| TSCReportSnapshotIO | TReportSnapshotIO | SCReportSnapshot |
| TSCResizeGrip | TResizeGrip | SCResizeGrip |
| TSCRestClient | TRestClient | SCHttp.Rest |
| TSCRetry | TRetry | SCResilience |
| TSCRibbon | TRibbon | SCRibbon |
| TSCRibbonCaptionForm | TRibbonCaptionForm | SCRibbon |
| TSCRibbonForm | TRibbonForm | SCRibbon |
| TSCRibbonGroup | TRibbonGroup | SCRibbon |
| TSCRibbonGroups | TRibbonGroups | SCRibbon |
| TSCRibbonItem | TRibbonItem | SCRibbon |
| TSCRibbonItems | TRibbonItems | SCRibbon |
| TSCRibbonTab | TRibbonTab | SCRibbon |
| TSCRibbonTabs | TRibbonTabs | SCRibbon |
| TSCRttiInspectorSource | TRttiInspectorSource | SCInspector.Rtti |
| TSCRuler | TRuler | SCRuler |
| TSCRulerCorner | TRulerCorner | SCRuler |
| TSCRulerMargins | TRulerMargins | SCDocumentRuler |
| TSCRulerTick | TRulerTick | SCRuler |
| TSCSafeObject | TSafeObject | SCSyncObjs |
| TSCScheduler | TScheduler | SCScheduler |
| TSCSchedulerEvent | TSchedulerEvent | SCScheduler |
| TSCSchedulerEvents | TSchedulerEvents | SCScheduler |
| TSCSchedulerResource | TSchedulerResource | SCScheduler |
| TSCSchedulerResources | TSchedulerResources | SCScheduler |
| TSCSchemaInferrer | TSchemaInferrer | SCSchemaInferrer |
| TSCScriptPaintBox | TScriptPaintBox | SCPaintBox.Script |
| TSCScrollAction | TScrollAction | SCActions |
| TSCScrollBackground | TScrollBackground | SCScrollBox |
| TSCScrollBarRenderer | TScrollBarRenderer | SCScrollBarRenderer |
| TSCScrollControl | TScrollControl | SCScrollControl |
| TSCScrollController | TScrollController | SCScrollController |
| TSCScrollEndAction | TScrollEndAction | SCActions |
| TSCScrollHomeAction | TScrollHomeAction | SCActions |
| TSCScrollPageDownAction | TScrollPageDownAction | SCActions |
| TSCScrollPageUpAction | TScrollPageUpAction | SCActions |
| TSCScrollRepeater | TScrollRepeater | SCScrollController |
| TSCScrollStrip | TScrollStrip | SCScrollControl |
| TSCScrollText | TScrollText | SCScrollText |
| TSCSearchHistory | TSearchHistory | SCSearchHistory |
| TSCSegmentedButton | TSegmentedButton | SCButtons |
| TSCSegmentItem | TSegmentItem | SCButtons |
| TSCSegmentItems | TSegmentItems | SCButtons |
| TSCSelectorContent | TSelectorContent | SCThemeSelector |
| TSCServiceControl | TServiceControl | SCService.Install |
| TSCServiceControlChannel | TServiceControlChannel | SCService.Ipc |
| TSCServiceElevate | TServiceElevate | SCService.Install |
| TSCServiceInstaller | TServiceInstaller | SCService.Install |
| TSCSetElementInspectorEditor | TSetElementInspectorEditor | SCInspector.Editors |
| TSCSettings | TSettings | SCSettings |
| TSCSettingsBuilder | TSettingsBuilder | SCSettingsModel |
| TSCSettingsForm | TSettingsForm | SCSettingsForm |
| TSCSharedEditorGroup | TSharedEditorGroup | TextEditor.SCSharedEditors |
| TSCShellContext | TShellContext | SCShellContext |
| TSCShellIconCache | TShellIconCache | SCShellCore |
| TSCShellNode | TShellNode | SCShellCore |
| TSCShellTreeComboBox | TShellTreeComboBox | SCShellTreeComboBox |
| TSCShellVisibility | TShellVisibility | SCShellTreeView |
| TSCShortCutInspectorEditor | TShortCutInspectorEditor | SCInspector.Editors |
| TSCSignatureDialog | TSignatureDialog | SCSignatureDialog |
| TSCSignaturePad | TSignaturePad | SCSignaturePad |
| TSCSlider | TSlider | SCRangeControls |
| TSCSliderDecor | TSliderDecor | SCSliderDecor |
| TSCSlideShow | TSlideShow | SCSlideShow |
| TSCSmtpClient | TSmtpClient | SCEmail |
| TSCSnippetSession | TSnippetSession | TextEditor.SCSnippet |
| TSCSpellChecker | TSpellChecker | SCSpellCheck |
| TSCSpinner | TSpinner | SCSpinner |
| TSCSplitButton | TSplitButton | SCButtons |
| TSCSplitEditorHost | TSplitEditorHost | TextEditor.SCSplitHost |
| TSCSplitFooter | TSplitFooter | SCSplitPanel |
| TSCSplitHeader | TSplitHeader | SCSplitPanel |
| TSCSplitPanel | TSplitPanel | SCSplitPanel |
| TSCSplitterGrip | TSplitterGrip | SCSplitter |
| TSCStdCommands | TStdCommands | SCStdCommands |
| TSCStepper | TStepper | SCStepper |
| TSCStickyScroll | TStickyScroll | TextEditor.SCStickyScroll |
| TSCStorage | TStorage | SCStorage |
| TSCStrings | TStrings | SCStrings |
| TSCStringsInspectorEditor | TStringsInspectorEditor | SCInspector.Editors |
| TSCStyleSheet | TStyleSheet | SCStyle |
| TSCSuggestView | TSuggestView | SCSearchSuggest |
| TSCSvgBuilder | TSvgBuilder | SCSvgBuilder |
| TSCSvgCanvas | TSvgCanvas | SCSvgCanvas |
| TSCSvgGraphic | TSvgGraphic | SCSvgGraphic |
| TSCSvgIcon | TSvgIcon | SCSvg |
| TSCSvgIconRegistry | TSvgIconRegistry | SCSvg |
| TSCSwatchGrid | TSwatchGrid | SCColorPicker |
| TSCSwitch | TSwitch | SCSwitch |
| TSCSymbolDialog | TSymbolDialog | TextEditor.SCSymbolDialog |
| TSCSymbolGrid | TSymbolGrid | TextEditor.SCSymbolDialog |
| TSCSymbolResolver | TSymbolResolver | SCSymbolResolver |
| TSCSyntaxMemo | TSyntaxMemo | SCMemo.Syntax |
| TSCSysInfo | TSysInfo | SCSysInfo |
| TSCSystemToast | TSystemToast | SCToast.Native |
| TSCTabItem | TTabItem | SCTabControl |
| TSCTabItems | TTabItems | SCTabControl |
| TSCTableSizePicker | TTableSizePicker | SCTableSizePicker |
| TSCTabOptions | TTabOptions | SCPageControl |
| TSCTabStyleRenderer | TTabStyleRenderer | SCTabStyleRenderer |
| TSCTagEdit | TTagEdit | SCTagEdit |
| TSCTargetAction | TTargetAction | SCActions |
| TSCTaskScheduler | TTaskScheduler | SCTaskScheduler |
| TSCTemplate | TTemplate | SCTemplate |
| TSCTemplateNode | TTemplateNode | SCTemplate |
| TSCTerminal | TTerminal | SCTerminal |
| TSCTextBlock | TTextBlock | SCTextBlock |
| TSCTextInspectorEditor | TTextInspectorEditor | SCInspector.Editors |
| TSCTextLayout | TTextLayout | SCDirect2D |
| TSCTextViewer | TTextViewer | SCTextViewer |
| TSCThemeManager | TThemeManager | SCTheme |
| TSCThemeSelector | TThemeSelector | SCThemeSelector |
| TSCThemeViewer | TThemeViewer | SCThemeViewer |
| TSCThreadPool | TThreadPool | SCThreadPool |
| TSCThrottler | TThrottler | SCResilience |
| TSCThumbView | TThumbView | SCThumbView |
| TSCTimeLine | TTimeLine | SCTimeLine |
| TSCTimeLineEntries | TTimeLineEntries | SCTimeLine |
| TSCTimeLineEntry | TTimeLineEntry | SCTimeLine |
| TSCTimerQueue | TTimerQueue | SCTimerQueue |
| TSCToast | TToast | SCToast |
| TSCToastWindow | TToastWindow | SCToast |
| TSCToggleButton | TToggleButton | SCButtons |
| TSCToolbarItem | TToolbarItem | SCPageControl |
| TSCToolbarItems | TToolbarItems | SCPageControl |
| TSCToolItem | TToolItem | SCBar |
| TSCToolItems | TToolItems | SCBar |
| TSCToolSubItem | TToolSubItem | SCBar |
| TSCToolSubItems | TToolSubItems | SCBar |
| TSCTopMostGuard | TTopMostGuard | SCTopMostGuard |
| TSCTrayFrame | TTrayFrame | SCTrayIcon |
| TSCTrayFrames | TTrayFrames | SCTrayIcon |
| TSCTrayGlyph | TTrayGlyph | SCTrayIcon |
| TSCTrayToastWindow | TTrayToastWindow | SCTrayIcon |
| TSCTreeDropContent | TTreeDropContent | SCDropDownButton |
| TSCTreeList | TTreeList | SCTreeList |
| TSCTreeListNode | TTreeListNode | SCTreeList |
| TSCTreeListNodeDef | TTreeListNodeDef | SCTreeList |
| TSCTreeListNodeDefs | TTreeListNodeDefs | SCTreeList |
| TSCTreeListNodes | TTreeListNodes | SCTreeList |
| TSCTreePanel | TTreePanel | SCTreePanel |
| TSCUIAFormProvider | TUIAFormProvider | SCUIAProvider |
| TSCUIAFragment | TUIAFragment | SCUIAProvider |
| TSCUIAProvider | TUIAProvider | SCUIAProvider |
| TSCUIARootProvider | TUIARootProvider | SCUIAProvider |
| TSCUpdateCheck | TUpdateCheck | SCUpdateCheck |
| TSCUpdateDialog | TUpdateDialog | SCUpdateDialog |
| TSCUpdateEngine | TUpdateEngine | SCUpdate.Engine |
| TSCUpdateManifest | TUpdateManifest | SCUpdate.Manifest |
| TSCUserConsent | TUserConsent | SCUserConsent |
| TSCUuid | TUuid | SCUuid |
| TSCValidationRules | TValidationRules | SCValidationRules |
| TSCValidator | TValidator | SCValidator |
| TSCValue | TValue | SCValue |
| TSCValueItem | TValueItem | SCValueListEditor |
| TSCValueItems | TValueItems | SCValueListEditor |
| TSCValues | TValues | SCValue |
| TSCVertGridRow | TVertGridRow | SCVerticalGrid |
| TSCVertGridRows | TVertGridRows | SCVerticalGrid |
| TSCVerticalGrid | TVerticalGrid | SCVerticalGrid |
| TSCViewAction | TViewAction | SCActions |
| TSCVKColors | TVKColors | SCVirtualKeyboard |
| TSCVKVisibility | TVKVisibility | SCVirtualKeyboard |
| TSCVolumeControl | TVolumeControl | SCVolumeControl |
| TSCVScrollBox | TVScrollBox | SCSettingsForm |
| TSCWaveProgressBar | TWaveProgressBar | SCWaveProgressBar |
| TSCWebView | TWebView | SCWebView |
| TSCWic | TWic | SCWic |
| TSCWicImageView | TWicImageView | SCWicImageView |
| TSCWinControlFocusHelper | TWinControlFocusHelper | SCBase |
| TSCWinCred | TWinCred | SCWinCred |
| TSCWizard | TWizard | SCWizard |
| TSCWizardPage | TWizardPage | SCWizard |
| TSCWorkbench | TWorkbench | SCWorkbench |
| TSCWorkbenchPanel | TWorkbenchPanel | SCWorkbench |
| TSCXLReport | TXLReport | SCXLReport |
| TSCXLReportData | TXLReportData | SCXLReport |
| TSCXlsxImport | TXlsxImport | SCImport.Xlsx |
| TSCXMLDocument | TXMLDocument | SCXml |
| TSCYaml | TYaml | SCYaml |
| TSCYamlDoc | TYamlDoc | SCYaml |
| TSCYamlNode | TYamlNode | SCYaml |
| TSCZoomBar | TZoomBar | SCGraphView |
