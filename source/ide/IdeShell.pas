unit IdeShell;

{ lumiStudio's shell: the main window (TIdeShell) and what it is made of - moved out of lumiStudio.dpr,
  which keeps the start and the self-check }

interface

uses
  SCDock.Manager, SCMarkdownViewer, SysUtils, Classes, IOUtils, Winapi.ShellAPI, Math, System.UITypes, SCTabStyleRenderer, Process, Winapi.Windows, Messages, Vcl.Forms, Vcl.Controls,
  SCBase, SCJson, SCTreeView, SCMemo, SCListBox, SCPageControl, SCDock.Types, SCDock.Layout,
  SCDock.Panel, SCDock.Host, SCDock.Splitter, SCPanel, SCComboBox, SCEdit, SCRadioGroup, SCButtons, SCSpinEdit, SCLabels, SCCheckControls, SCRangeControls, SCHintWindow, RegExpr, Masks, IdeToolPalette, IdeDesignArea, IdeWelcomePage, IdeSplash, IdeFormPositioner, Insight.Lexer, Insight.Outline, Insight.Format, Insight.Metrics, SCTabSet, SCInspector, SCInspector.Editors, SCInspector.Types, SCInspector.Rtti, SCLang, SCTheme, SCBar, SCTerminal, UI.Dialogs, TextEditor.SCCodeEditor, TextEditor.SCFindDialog, TextEditor.SCSharedEditors, TextEditor.SCStickyScroll, TextEditor.Types, TextEditor.Utils, TextEditor.KeyCommands, SCDirect2D,
  IdeStrings, IdeMenus, UI.Commands, SCActionTargets, SCInputDialog, UI.Styles, UI.Graphics, UI.Forms, UI.StdCtrls, UI.ExtCtrls, UI.Icons, UI.Grids, UI.FormFile, UI.Designer, UI.Timers, SCStatusBar, SCBar.Popup, SCPopupControl,
  Win32.System.Memory, Win32.System.Threading, IdeDelphiSettings, Insight.Syntax, Insight.Inspections, Insight.Docs, Insight.Diagram, SCMermaid, SCImageBox, LumiPe, UI.CommandServer, UI.IdeServices, UI.Clipboard, Net.Json, SCHttp.Client, TypInfo, Win32.UI.Shell, Win32.Storage.FileSystem, Win32.UI.WindowsAndMessaging, Win32.Graphics.Gdi, TextEditor.CodeFolding.Ranges,
  { SC's own screen text in the current language: the packages' resourcestring
    registrations (a package build links them; a static program names them) }
  SCResStrings.Core, SCResStrings.System, SCResStrings.Graphics, SCResStrings.Controls,
  SCResStrings.Controls.Widgets, SCResStrings.Controls.Grid, SCResStrings.Inspector;

{ the formatter's options and a file's text (defined with Options > Formatter's page) }
function FormatOptionsToJson(const AOptions: TFormatOptions): string;
function FormatOptionsFromJson(const AJson: string; var AOptions: TFormatOptions): Boolean;
{ a debugger value shown as a string list (the TStrings Visualizer offered) }
function IsStringListValue(const AText: string): Boolean;

type
  { a data window of the project's forms (View > Data Explorer): its form file, name, resource and columns }
  TDataSource = record
    FileName, Name, Url, Columns: string;
  end;

  { a resource string of the project's units (Project > Languages): the unit, its name and the text compiled in }
  TProjectResString = record
    UnitName, Name, Text: string;
  end;

  { View > New Edit Window: a window of its own on an open file's text, freed when it is closed }
  TEditWindow = class(Vcl.Forms.TForm)
  public
    View: TSCCodeEditor;
    procedure WindowClose(ASender: TObject; var AAction: TCloseAction);
  end;

  { a running program (Run > Attach to Process) }
  TRunningProgram = record
    Id: Cardinal;
    FileName: string;
  end;

  TDiagnostic = record
    FileName: string;
    Line, Column: Integer;
    Severity, Message: string;
    { lumi's code (LUMI0010 ...), an inspection's kind (Insight.Inspections) }
    Code: string;
  end;

  { Tools | Options: what the user sets for the IDE (%LOCALAPPDATA%\Lumi\lumiStudio\options.json) }
  { Delphi's Configure Tools: an external program the Tools menu runs }
  TExternalTool = record
    Title, Program_, Parameters: string;
  end;

  { a lumi.json resource (Delphi's Resources and Images): its file (from the project), name and type }
  TProjectResource = record
    FileName, Name, Kind: string;
  end;

  TIdeOptions = record
    GridSize: Integer;
    ShowGrid: Boolean;
    SnapLines: Boolean;
    { the Compiling window closes by itself when the build succeeded (Delphi's option) }
    CloseOnSuccess: Boolean;
    { the designer shows the non-visual components (Delphi's option) }
    ShowNonVisual: Boolean;
    { the palette's sort (TIdePaletteSort) and what was used: its counts and the recent ones }
    PaletteSort: Integer;
    PaletteUsage, PaletteRecent, PaletteFavorites, PaletteHidden: string;
    { the keymap: '' Delphi's (the default), 'visualStudio' }
    Keymap: string;
    { the installed design packages (Component > Install Packages): their files, ';' between }
    Packages: string;
    { the tool bar's buttons left out: ids, "bar:<name>" for a whole bar (comma separated) }
    HiddenTools: string;
    { View > Desktops > Set Startup Desktop: the saved desktop the IDE starts with ('' the last session's) }
    StartupDesktop: string;
    { View > Desktops > Set Debug Desktop: the desktop Debug Layout puts back ('': the one named Debug) }
    DebugDesktop: string;
    { Tools > Options > Compiling and Running: the Compiling window (off: the build runs without it) }
    ShowBuildProgress: Boolean;
    { Tools > Options > Environment Variables (Delphi's user overrides): NAME=value lines, given to the programs
      run and debugged }
    EnvironmentOverrides: string;
    { Tools > Options > Code Insight: the completion's delay after a dot (ms), the parameter hint after ( and , }
    CompletionDelay: Integer;
    AutoParameterHints: Boolean;
    { Tools > Options > Object Inspector (Delphi's): the instance list, the status bar, the grid, the gutter, hints }
    InspectorInstances, InspectorStatusBar, InspectorGridLines, InspectorGutter, InspectorHints: Boolean;
    { Tools > Options > Autorecover (Delphi's): unsaved edits kept every AutoRecoverMinutes, offered back after a
      start that followed no normal close }
    AutoRecover: Boolean;
    AutoRecoverMinutes: Integer;
    { Tools > Options > Editor Display (Delphi's Editor > Display and Source Options): the Tab key's spaces, the smart
      tab, the cursor past a line's end, the right margin and its column, the current line's highlight }
    EditorTabsToSpaces, EditorSmartTabs, EditorPastEndOfLine, EditorRightMargin, EditorActiveLine: Boolean;
    EditorRightMarginColumn: Integer;
    { Tools > Options > IDE Environment (Delphi's): the Welcome Page at startup, the Reopen menu's length }
    WelcomeAtStart: Boolean;
    RecentCount: Integer;
    { Tools > Options > Line Endings (Delphi's): the files the IDE makes ('crlf', 'lf'); a file whose lines end in
      different ways made the same (its most common one) when it is opened }
    NewLineEnding: string;
    UnifyLineEndings: Boolean;
    { Tools > Options > Source Options (Delphi's Editor > Language > Source Options): a language's own tab width and
      tab character, "Pascal=2,spaces;CSS=4,tabs" (a language not listed: the editor's) }
    LanguageTabs: string;
    { Tools > Options > Search: what Search > Find starts with in an editor (its dialog changes them for that editor) }
    SearchCase, SearchWholeWords, SearchWrap, SearchHighlight: Boolean;
    { Tools > Options > Status Bar: the editor's status bar parts left out (their names, ',' around each: ',zoom,') }
    HiddenStatusParts: string;
    { Tools > Options > Zen Mode (Delphi's): what View > Zen Mode hides besides the panels, the window maximized }
    ZenHideMenu, ZenHideTools, ZenHideStatus, ZenMaximize: Boolean;
    { Tools > Options > IDE Insight: the kinds left out (',files,'), the ones chosen last first, those last ('|') }
    HiddenInsight: string;
    InsightRecentFirst: Boolean;
    InsightRecent: string;
    { Tools > Options > Event Log (Delphi's Debugger > Event Log): cleared on run, its length (0 unlimited), the
      kinds left out (',thread,module,') }
    EventClearOnRun: Boolean;
    EventLength: Integer;
    HiddenEvents: string;
    { Tools > Options > Visualizers: the TStrings visualizer offered }
    StringsVisualizer: Boolean;
    { Tools > Options > Symbol Tables: the packages' line information read too, the folders their .dbg files are in }
    LoadAllSymbols: Boolean;
    SymbolPath: string;
    { File > Open Favorite: project folders, '|' between them }
    FavoriteProjects: string;
    { the code editor (Tools > Options > Editor): its font, the tab width, completion after a dot by itself }
    EditorFont: string;
    EditorFontSize, TabWidth: Integer;
    { the IDE's own font (its panels, menus' owner): empty and 0 for the default }
    UIFont: string;
    UIFontSize: Integer;
    { the dock: the bottom group under the side ones too (Delphi's Dock Bottom (Full Width)); the tabs' side of the left,
      right and bottom groups ('top', 'bottom', 'left', 'right'; empty for the top) }
    BottomFullWidth: Boolean;
    LeftTabs, RightTabs, BottomTabs: string;
    { the file explorer: the folders pinned beside the project's (';' between them), its Show switches, Follow the Editor }
    FilesPinned: string;
    { Install Packages' unchecked packages: listed, not loaded (';' between them) }
    DisabledPackages: string;
    FilesSourceOnly, FilesBuildOutput, FilesHidden, FilesFollow: Boolean;
    AutoCompletion: Boolean;
    { what nothing uses (the compiler's hints: local variables, private members, local routines, units of uses) drawn
      faded, not underlined }
    FadeUnused: Boolean;
    { code that compiles but is likely wrong (Insight.Inspections): warnings as it is typed }
    Inspections: Boolean;
    { the inspections turned off, by kind: ',with,format,' }
    DisabledInspections: string;
    { the formatter (Insight.Format's options): its step, blank lines, spaces, reserved words' case ('', 'lower',
      'upper'); a Pascal file formatted when it is saved }
    FormatIndent, FormatBlankLines: Integer;
    FormatCommaSpace, FormatAssignSpace: Boolean;
    FormatKeywords: string;
    FormatOnSave: Boolean;
    { the debugger (Tools > Options > Debugger, Delphi's Language Exceptions): stop at a language exception; the
      exception classes it runs on past ('EAbort;EMine') }
    NotifyExceptions: Boolean;
    { Delphi's Debug spawned processes: the processes the program starts are debugged too (LUMIDBG_CHILDREN) }
    DebugChildren: Boolean;
    IgnoredExceptions: string;
    { the IDE's colours (Tools > Options > Theme, Delphi's Theme Manager): 'light' or 'dark' (SC's themes) }
    Theme: string;
    { the IDE's language (Tools > Language, the caption bar's button): 'ko', 'en'; '' the system's }
    Language: string;
    { the main window's place when it closed: left, top, right, bottom of its normal place and 1 when it was
      maximized ('' the first time) }
    WindowPlace: string;
    class function Defaults: TIdeOptions; static;
    function FormatOptions: TFormatOptions;
    function ToJson: string;
    class function FromJson(const AJson: string): TIdeOptions; static;
  end;

  { Project > Options' compiler, hints and linker pages (Delphi's): lumi.json's keys lumi build reads - "optimization"
    0..4, the run-time checks, "assertions", "hideHints", "hideWarnings", "disabledMessages", "mapFile",
    "stripSymbols", "stackSize" (bytes) }
  TProjectDetails = record
    { the defines (';' between them; a build configuration's are added to the project's) and debug information }
    Defines: string;
    DebugInfo: Boolean;
    Optimization: Integer;
    RangeChecks, OverflowChecks, IOChecks, StackChecks, Assertions: Boolean;
    HideHints, HideWarnings: Boolean;
    { the message numbers, ';' between them }
    DisabledMessages: string;
    MapFile, StripSymbols: Boolean;
    StackSize: Integer;
  end;

  { a form file open in the designer: a window of its own (Delphi 7's floating designer) }
  TDesign = class
    FileName: string;
    Surface: UI.Forms.TForm;
    Designed: TDesignedForm;
    Designer: TFormDesigner;
    Modified: Boolean;
    { its unit's editor tab (Delphi: one tab per unit, Code and Design at its foot), and the window
      over the tab's area the surface lives in; Showing: the design is in front, not the code }
    Page: TPageTabSheet;
    Showing: Boolean;
    { View as Text (Alt+F12): the form file in an editor on the tab, instead of the design }
    TextEditor: TSCCodeEditor;
    { undo and redo (Ctrl+Z, Shift+Ctrl+Z; d7studio's way): the form text before each change, the form
      remade from it; SavedText is the text now }
    UndoTexts, RedoTexts: TStringList;
    SavedText: string;
    { Delphi's design area on the unit's tab, over its code: its background, the form's frame and title bar
      around the surface (the form at its own size). A control, not a window: the form is drawn by the IDE's
      window, so menus, lists and hints drop over it (GPUI's way) }
    Backdrop: TDesignBackdrop;
    { a data module's design: no controls on it (its unit's class is a TDataModule) }
    IsDataModule: Boolean;
    destructor Destroy; override;
  end;

  { the inspector's event column for a designed form: the handler's name from the form file's
    event table (the designed form has no code to point at), typing a name makes that handler }
  { StyleClass: the classes the project's style sheet (app.css) has, to pick from or type }
  TStyleClassEditor = class(TSCInspectorEditor)
  public
    function GetEditKind: TSCInspectorEditKind; override;
    procedure GetValues(AList: TStrings); override;
  end;

  { Style: its CSS declarations edited one a line (the ... button), kept as "a: b; c: d" }
  TStyleTextEditor = class(TSCInspectorEditor)
  public
    function GetAttributes: TSCInspectorEditorAttributes; override;
    function Edit: Boolean; override;
  end;

  TDesignEventEditor = class(TSCMethodInspectorEditor)
  public
    function GetValueText: string; override;
    function SetValueText(const AText: string): Boolean; override;
    function GetEditKind: TSCInspectorEditKind; override;
    { Delphi's event dropdown: the form's methods whose parameters are the event's }
    procedure GetValues(AList: TStrings); override;
  end;

  { TImage's editor: Load Picture... (its first verb, a double click too) }
  TImageEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  { a code template (Delphi's live templates, Ctrl+J): its keyword, what it is, its text ('|' the caret) }
  TCodeTemplate = record
    Name: string;
    Description: string;
    Text: string;
  end;

  { what the code insight resolves names in: a text's lines and the outlines it can see (its own first) - an
    editor's, or a file's that is not open (rename looks through them all) }
  TCodeContext = record
    Lines: TArray<string>;
    Known: TArray<TOutline>;
  end;

  { Delphi's navigation bar over a unit's editor: its types on the left, the chosen type's members (its
    methods' bodies first) or the unit's routines on the right; the caret's place shown, a choice jumps }
  TNavBar = class(TComponent)
  public
    Panel: TSCPanel;
    Types, Members: TComboBox;
    Editor: TSCCodeEditor;
    FileName: string;
    { the lines the items go to (1-based) and the types' names }
    TypeNames: TArray<string>;
    MemberLines: TArray<Integer>;
    TypeLines: TArray<Integer>;
    Signature: string;
    Filling: Boolean;
    Shell: TObject;
    procedure TypesChange(Sender: TObject);
    procedure MembersChange(Sender: TObject);
  end;

  { a place in the code: back / forward, the symbols' list }
const
  { the IDE's version (SemVer, from 0.1.0 - the user's decision 2026-12-02): About shows it, Check for Updates
    compares it with the latest GitHub release's tag (vX.Y.Z) }
  IdeVersion = '0.1.0';
  { where its releases are }
  IdeReleasesUrl = 'https://api.github.com/repos/civilian7/lumi-platform/releases/latest';
  { Help > What's New: the releases' notes }
  IdeReleaseNotesUrl = 'https://github.com/civilian7/lumi-platform/releases';

type
  { a package's REGPROCS export: its units' Register procedures (Delphi's install step runs them) }
  TRegProc = record
    Proc: procedure;
    UnitName: PShortString;
  end;
  PRegProcs = ^TRegProcs;
  TRegProcs = record
    Count: PtrUInt;
    Procs: array[1..MaxInt div SizeOf(TRegProc)] of TRegProc;
  end;
  { an installed design package }
  TInstalledPackage = record
    FileName: string;
    Handle: HMODULE;
  end;

  { the self-test's frame and a form it is placed on: the frame's own file read where it is placed }
  TCheckFrame = class(UI.ExtCtrls.TFrame)
  published
    FrameEdit: UI.StdCtrls.TEdit;
  end;
  TCheckFrameHost = class(UI.Forms.TForm)
  published
    PlacedFrame: TCheckFrame;
  end;

  { a source file and its text }
  TSourceText = record
    FileName, Text: string;
  end;

  TCodePlace = record
    FileName: string;
    Line, Column: Integer;
  end;

  { a place rename changes: the file, the line and column (from 1) of the name, the line's text }
  { a change waiting in Refactorings (Replace in Files): a line of a file, as it is and as it becomes }
  TPendingEdit = record
    FileName: string;
    Line0: Integer;
    OldText, NewText: string;
  end;

  { a method's overrides at a line of a file (the gutter's override marks): the ancestors' methods it overrides, the
    descendants' that override it }
  TOverrideMark = record
    Line0: Integer;
    TypeName: string;
    Overrides, Overridden: TArray<string>;
    OverridePlaces, OverriddenPlaces: TArray<TCodePlace>;
  end;

  TRenameSpot = record
    FileName: string;
    Line, Column: Integer;
    Text: string;
  end;

  { IDE Insight's entries: what is shown, and what choosing it does }
  TInsightKind = (ikCommand, ikFile, ikComponent, ikSetting, ikRecent);
  TInsightEntry = record
    Text: string;
    Kind: TInsightKind;
    Value: string;
  end;

  { a list to choose from (View | Units, Forms): double click or Enter chooses, Esc cancels }
  TListChoice = class
    Dialog: Vcl.Forms.TForm;
    Filter: TSCEdit;
    List: TListBox;
    Chosen: Integer;
    { every item, and the indexes of the ones the filter lets through (the list's rows) }
    Names: TArray<string>;
    Shown: TArray<Integer>;
    procedure Refill;
    procedure FilterChange(Sender: TObject);
    procedure ItemDblClick(ASender: TObject; AIndex: Integer);
    procedure DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  end;

  { a dock panel's own items in its menu (the docking items come after them) }
  TPanelMenuBuild = reference to procedure(APopup: TSCPopupMenu);

  { the IDE's caption bar (UI.Forms' own title bar, the window's top): the caption on the left, the IDE's buttons
    (command search, notifications, language, theme) to the left of the window buttons }
  TIdeTitleBar = class(UI.Forms.TTitleBar)
  protected
    procedure LayoutChildren; override;
    procedure Paint(ACanvas: UI.Graphics.TCanvas); override;
  public
    { left to right }
    Tools: TArray<UI.Controls.TControl>;
  end;

  { a button of the caption bar (the platform's, styled by CSS: Button.title-tool in data\ide.css): an icon of
    Segoe Fluent Icons, a text, or the text with the icon after it }
  TIdeTitleTool = class(UI.StdCtrls.TButton)
  protected
    procedure Paint(ACanvas: UI.Graphics.TCanvas); override;
  public
    Glyph: string;
  end;

  { the inspector's rows and in-place editing (protected in SC): the open API's inspector.valueRect, the self-test }
  TInspectorAccess = class(TSCObjectInspector);
  TTreeAccess = class(TTreeView);

  TIdeShell = class(Vcl.Forms.TForm)
  public
    FFolder: string;
    FDiagnostics: TArray<TDiagnostic>;
    procedure TreeNodeDblClick(ANode: TTreeNode);
    procedure ErrorDblClick(ASender: TObject; AIndex: Integer);
    function DependenciesOf(const AProject: string): TArray<string>;
    { the projects with what they need before them, each once (a cycle broken where it closes) }
    function BuildOrder(const AProjects: TArray<string>): TArray<string>;
    procedure ProjectDependenciesDialog;
    { Project > Options for a project folder (or the defaults' folder) }
    procedure ProjectOptionsDialogFor(const AFolder, ACaption: string; APage: Integer = 0);
    { the project's (AConfig '') or a build configuration's (its keys over the project's) }
    function ReadProjectDetails(const AFolder: string; const AConfig: string = ''): TProjectDetails;
    { the project's, or a build configuration's: every key written (a configuration's false overrides the project's
      true) }
    procedure WriteProjectDetails(const AFolder: string; const ADetails: TProjectDetails; const AConfig: string = '');
    { Delphi's build configurations: lumi.json "configurations", the active one "configuration" ('' none) }
    function ProjectConfigurations(const AFolder: string): TArray<string>;
    function ActiveConfiguration(const AFolder: string): string;
    { the active one set (Debug and Release made first when the project has none) }
    procedure SetActiveConfiguration(const AFolder, AName: string);
    procedure UpdateConfigurationMenu;
    procedure DefaultProjectOptionsDialog;
    { the unsaved edits (code editors, forms) as recover.json's text: "files", each a file and its text; '' when none }
    function RecoveryText: string;
    procedure SaveRecovery;
    { the edits of recover.json put back (files opened, their text the kept one, modified); the count }
    function RestoreRecovery(const AText: string): Integer;
    { at the start: recover.json there - asked, put back or not, then removed }
    procedure OfferRecovery;
    procedure RemoveRecovery;
    { a new project's lumi.json: the default options with its main file }
    function NewProjectSettings(const AMain: string): string;
    { the active project after the ones it needs (Compile, Build) }
    procedure BuildWithDependencies;
    procedure ShellKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    { a focused text box's own editing keys, before the menu bar takes them for its items }
    procedure ShellShortCut(var Msg: TWMKey; var Handled: Boolean);
    function TextBoxFocused: Boolean;
    function NewPanel(const AId: string; AContent: TControl; AHost: TDockHost): TDockPanel;
    { the panel with the keyboard focus: its caption in the accent colour (Delphi's active window title); the others plain }
    procedure HighlightFocusedPanel;
    { Options' dock settings: the bottom group's width, each group's tab side }
    procedure ApplyDockOptions;
    { the tab side menu item's action (made here: a loop's closures would share its variable) }
    function TabSideHandler(AHost: TDockHost; const ASide: string): TMenuClickEvent;
    { the dock a panel is in (left, right, bottom), or nil }
    function HostOfPanel(const AId: string): TDockHost;
    { a panel moved to another dock, beside what is there (tabbed) or alone }
    procedure MoveDockPanel(const AId: string; ATarget: TDockHost);
    { the caption's menu: dock left, right, bottom; float; auto hide; close }
    procedure PanelCaptionMenu(ASender: TDockPanel; const AScreenPos: TPoint);
    { a panel's menu, the same on its caption and its body (as d7studio's): the panel's own items (SetPanelMenu),
      then the docking ones }
    procedure ShowPanelMenu(APanel: TDockPanel; const AScreenPos: TPoint);
    { the right button in a panel's body that no control there took }
    procedure PanelContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure SetPanelMenu(const AId: string; const ABuild: TPanelMenuBuild);
    { a list panel's menu (d7studio's MsgPopup and the debugger views'): the commands ACommands first, View Source
      (AOpen with the selected line) when it has one, Copy, Copy All, and Clear when AClear }
    procedure SetListPanelMenu(const AId: string; AList: TListBox; AOpen: TListBoxItemEvent; AClear: Boolean;
      const ACommands: TArray<string> = nil);
    procedure SetListPanelMenus;
    { breakpoints ("file|line") removed: from the debugger too while a program runs }
    procedure DeleteBreakpoints(const AKeys: TArray<string>);
    function BreakpointEnabled(const AKey: string): Boolean;
    { a breakpoint switched on or off (Delphi's Enabled): the debugger told while a program runs }
    procedure SetBreakpointEnabled(const AKey: string; AEnabled: Boolean);
    procedure BreakpointCheckClick(ASender: TObject; AIndex: Integer);
    { a tree panel's menu: Open (AOpen with the selected node) and Copy Path when its nodes are files, then the
      commands ACommands (the project manager's: d7studio's ProjPopup) }
    procedure SetTreePanelMenu(const AId: string; ATree: TTreeView; AOpen: TTreeNodeEvent;
      const ACommands: TArray<string> = nil);
    function PanelById(const AId: string): TDockPanel;
    procedure ViewTabChange(Sender: TObject; ANewIndex: Integer; var AAllow: Boolean);
    { Delphi's Welcome Page: a tab of links - new, open, the recent projects }
    procedure ShowWelcome;
    procedure FillWelcome;
    procedure WelcomeItem(ASender: TObject; const AItem: TIdeWelcomeItem);
    { the recent projects (folders), the last opened first: %LOCALAPPDATA%\Lumi\lumiStudio\recent.txt }
    function RecentFile: string;
    function RecentProjects: TArray<string>;
    procedure AddRecent(const AFolder: string);
    { the last session (%LOCALAPPDATA%\Lumi\lumiStudio\session.txt): the folder, then the open files,
      the one in front marked with '>' }
    procedure SaveSession;
    function RestoreSession: Boolean;
    { the welcome page is a file the user changes (not closed like Delphi's): welcome.json }
    function WelcomeUserFile: string;
    function WelcomeSpecFile: string;
    procedure CustomizeWelcome;
    { the editor area resized (the window, a dock's split): the design windows follow at once }
    procedure EditorAreaResized(Sender: TObject);
    procedure FillInstances;
    { a tab's close button: the IDE's close (asks to save, lets its design go) }
    procedure TabBeforeClose(ASender: TObject; AIndex: Integer; var AAllow: Boolean);
    procedure InstancesChange(Sender: TObject);
  public
    { the panels by id, for the language: their titles come from IdeStrings }
    Panels: TArray<TDockPanel>;
    { Delphi's main window: the tool windows dock at the left, the right and under the editor;
      the editor window itself is not a dock panel - the client area, its file tabs on top and
      its own line below (position, insert, modified | Code, Design, History) }
    LeftDock, RightDock, BottomDock: TDockHost;
    { Delphi's desktops: the docks' layout (SC's layout JSON) - the one the IDE starts with, saved ones by
      name in %LOCALAPPDATA%\Lumi\lumiStudio\desktops, the last one put back at the next start }
    DefaultDesktop: string;
    { Delphi's To-Do List: the project's "TODO" / "DONE" comments, double click: there }
    ToDoList: TListBox;
    ToDoPlaces: TArray<TCodePlace>;
    { Delphi's Class Explorer: the project's classes by unit, their members; double click: the declaration }
    ClassTree: TTreeView;
    { Call Hierarchy / Type Hierarchy (d7studio's views): one tree, filled by the last of the two asked }
    HierarchyTree: TTreeView;
    { the IDE's font as it started (Options' empty font and size go back to it) }
    DefaultUIFont, AppliedUIFont: string;
    DefaultUIFontSize, AppliedUIFontSize: Integer;
    { Peek Definition: the declaration under a line of an editor, in its code (a view zone): the file, its line, the
      lines shown }
    PeekHost: TSCCodeEditor;
    { the name at the caret whose places are marked, in which editor (marked again only when it changes) }
    NameSpotsEditor: TSCCodeEditor;
    NameSpotsWord: string;
    NameSpotsLength: Integer;
    PeekLine0, PeekTargetLine: Integer;
    PeekFile: string;
    PeekLines: TArray<string>;
    { what the call hierarchy shows: the routine, callers or callees (its panel's menu switches) }
    HierarchyRoutine: string;
    HierarchyCallees: Boolean;
    { Delphi's Form Positioner: where the form in front will appear on the screen }
    Positioner: TFormPositioner;
    { the project folder as it is on disk (every file but .git and the build output), double click: open }
    FileTree: TTreeView;
    { the file explorer's filter: a part of the names shown }
    FileFilter: TSCEdit;
    { Find in Files' folder when not the project's (the file explorer's Find in Folder) }
    FindInFilesFolder: string;
    { the tab Follow the Editor followed last }
    FollowedPage: TObject;
    { the project folder's changes on the disk (made, renamed, deleted): the file explorer again, a moment after }
    FilesWatch: THandle;
    FilesWatchFolder: string;
    FilesWatchDue: UInt64;
    { the Tools menu's programs (%LOCALAPPDATA%\Lumi\lumiStudio\tools.json) }
    ExternalTools: TArray<TExternalTool>;
    { code metrics: each routine's lines and decisions (most complex first); the units' uses among themselves }
    MetricsTree: TTreeView;
    { Run with Profiler: the sampled routines (their lines under them); the run's profile events until its total }
    ProfileTree: TTreeView;
    ProfileEvents: TStringList;
    ProfiledProgram: string;
    { the CSV rows of the last measure (Export), only what breaks a limit when MetricsOutsideOnly }
    MetricsRows: TArray<string>;
    MetricsOutsideOnly: Boolean;
    DependencyTree: TTreeView;
    { Delphi's Event Log: what the debugger told (start, stops, exceptions, output, the end), timed }
    EventLog: TListBox;
    { the debugged program's threads (ids) and modules (paths, load addresses) }
    ThreadList, ModuleList: TListBox;
    { Delphi's CPU window (its registers, the code bytes at RIP, the stack - no disassembly yet) }
    CpuList: TListBox;
    { names by kind for the editor's colours (upper case name=t type, r routine, f field or property): the
      editor and the text they were made for }
    NameKinds: TStringList;
    NameKindsEditor: TObject;
    { the routines of that editor's unit: their lines (1-based) and their parameters and locals (upper case) }
    LocalStarts, LocalStops: TArray<Integer>;
    LocalNames: TArray<TStringList>;
    EditorArea, EditorBar: TSCPanel;
    EditorStatus: TStatusBar;
    ViewTabs: TTabSet;
    SyncingViewTabs: Boolean;
    Welcome: TIdeWelcomePage;
    { the object inspector's instance list on top (Delphi): the design's form and components }
    InspectorHost: TSCPanel;
    Instances: TComboBox;
    InstanceNames: TArray<string>;
    FillingInstances: Boolean;
    ClosingTab: Boolean;
    { how many objects the inspector shows (several: their common properties) }
    InspectedCount: Integer;
    { Find in Files: its results (a panel under the editor, as Delphi's Search Results) }
    SearchResults: TListBox;
    { Refactorings: the changes waiting, a box each, nothing changed before Apply }
    PendingTree: TTreeView;
    PendingEdits: TArray<TPendingEdit>;
    FoundAt: TArray<TDiagnostic>;
    { the bookmarks of the open files (Ctrl+Shift+digit), a panel beside Search Results }
    Bookmarks: TListBox;
    BookmarkAt: TArray<TDiagnostic>;
    { each listed bookmark's number (0-9) }
    BookmarkNumbers: TArray<Integer>;
    Options: TIdeOptions;
    RemakingDesign: Boolean;
    WelcomeTab: TPageTabSheet;
    Tree: TTreeView;
    Tabs: TPageControl;
    Inspector: TSCObjectInspector;
    Output: TMemo;
    Errors: TListBox;
    { its rows' diagnostics }
    ErrorRows: TArray<TDiagnostic>;
    Menu: TMenuBar;
    Tools: TToolBar;
    Terminal: TSCTerminal;
    Structure: TTreeView;
    Palette: TIdeToolPalette;
    { Delphi's status bar: the last message, line: column, modified, insert or overwrite }
    StatusBar: TStatusBar;
    { on while View > Zen Mode is: the chrome kept, to show again }
    ZenOn: Boolean;
    ZenKept: TArray<Boolean>;
    ZenKeptState: TWindowState;
    StatusTimer: UI.Timers.TTimer;
    { Error Insight: the check after typing stops, one at a time; the errors it found }
    InsightTimer: UI.Timers.TTimer;
    InsightRunning: Boolean;
    InsightErrors: Integer;
    { the last check's diagnostics (lumi check, a build) with the folder they name files in and where that
      is, and the quick syntax check's of the edited units (Insight.Syntax: at once, without the compiler) }
    CheckedDiagnostics: TArray<TDiagnostic>;
    CheckedFrom, CheckedTo: string;
    QuickDiagnostics: TArray<TDiagnostic>;
    { the code insight's outlines of the open and the project's units (parsed again only when changed) }
    Outlines: TOutlineCache;
    { the parameter hint over the caret }
    ParameterHintWindow: TSCHintWindow;
    { the user overrides' earlier values (NAME=value) while a started program inherits them }
    SavedEnvironment: TArray<string>;
    { the platform library's symbols (upper-case name -> units), read once }
    LibrarySymbols: TStringList;
    NavBars: TArray<TNavBar>;
    { the debugger (bin\lumidbg): its process, the events its reader thread hands over, the breakpoints
      ("file|line", the file in lower case), where it stopped }
    Debugger: TProcess;
    DebugEvents: TThreadList;
    DebugTimer: UI.Timers.TTimer;
    DebugBreakpoints: TStringList;
    DebugPaused: Boolean;
    { the call stack's frame chosen (0 the innermost): locals, watches and evaluation are its (Delphi) }
    DebugFrame: Integer;
    ExecutionFile: string;
    ExecutionLine: Integer;
    BuildForDebugging: Boolean;
    CallStack: TListBox;
    CallStackPlaces: TArray<TCodePlace>;
    { Local Variables and Watches: trees of "name = value" (Delphi's), a node's Hint its expression; a record, an
      object or an array opens to its members (the debugger's members command, when it is opened). The answers to
      evaluations by their ids }
    LocalVariables: TTreeView;
    Watches: TTreeView;
    WatchExpressions: TStringList;
    DebugValues: TStringList;
    DebugSerial: Integer;
    LastDebugError: string;
    { Expand Selection's steps (the ranges before each, offsets in the text with LF line ends) for Shrink Selection,
      in this editor while the selection is the last step's }
    ExpandHistory: TArray<TPoint>;
    ExpandEditor: TSCCodeEditor;
    ExpandLast: TPoint;
    { the last exception lumidbg told of: a language exception's class and message ('' another's) }
    LastExceptionClass, LastExceptionMessage: string;
    { the breakpoints' conditions ("file|line=condition"), the Breakpoints panel; F4 before the program runs }
    BreakpointConditions: TStringList;
    { a breakpoint's other properties (Delphi's): its key = a JSON object - passCount, group, break, log, eval }
    BreakpointExtras: TStringList;
    { module load breakpoints: the modules' file names (Delphi's; kept with the project's breakpoints) }
    ModuleBreakpoints: TStringList;
    { the watches switched off (their expressions): not evaluated, shown <disabled> (Delphi's Disable Watch) }
    DisabledWatches: TStringList;
    { Delphi's watch groups: a watch's group (expression=group; none: the first tab), the tabs under the list, and
      which watch each shown row is (the list shows the chosen group's) }
    WatchGroups: TStringList;
    WatchTabs: TTabSet;
    WatchPanel: TSCPanel;
    WatchRows: TArray<Integer>;
    { the debugged program's threads' names (id=name; Delphi's Threads window shows them) }
    ThreadNames: TStringList;
    { the project's breakpoints and watches being read back: not written meanwhile }
    LoadingDesktop: Boolean;
    { the breakpoints switched off ("file|line"): kept in the list, not given to the debugger }
    DisabledBreakpoints: TStringList;
    BreakpointList: TListBox;
    PendingRunTo: string;
    { git (status, diff, commit): the changes panel (checked files are committed), the repository's root, the
      branch in the status bar; nothing when the project is not in a repository }
    GitPanel: TSCPanel;
    { View > AI Assistant: the claude CLI started in the terminal (it reaches the IDE through lumi mcp) }
    AssistantStarted: Boolean;
    { Help (F1): the name under the caret - its declaration and the comment over it; the viewer (a web view)
      made in its panel the first time it is needed }
    HelpHost: TSCPanel;
    { View > Model View: the project's classes or units drawn (Mermaid); the text drawn last }
    DiagramPanel: TSCPanel;
    DiagramImage: TSCImage;
    DiagramUnits: Boolean;
    DiagramSource: string;
    { View > Data Explorer: the project's data windows (their REST resources); a resource's rows below }
    DataPanel: TSCPanel;
    DataTree: TTreeView;
    TestTree: TTreeView;
    { Memory Leaks: the last run's report (the program and its file) }
    LeakTree: TTreeView;
    { View > Additional Message Info (Delphi's Message Hints): each build message with the compiler's explanation of
      its number (the toolchain's msg\errore.msg), read once }
    MessageInfoTree: TTreeView;
    MessageExplanations: TStringList;
    LeakProgram, LeakReport: string;
    { the tests found ("unit|class|method"), their results ("Class.Method=status|ms|message"), the test project
      (empty: the group's first program that uses LumiTests) }
    TestsFound: TArray<string>;
    TestResults: TStringList;
    { the status bar's last menu }
    StatusPopup: TSCPopupMenu;
    { the caption bar and its buttons }
    TitleBar: TIdeTitleBar;
    TitleSearch, TitleNotices, TitleLanguage, TitleTheme: TIdeTitleTool;
    NoticePopup: TSCPopupMenu;
    { what the IDE told (a build's, the tests' end), the newest last: 'hh:nn  text'; how many are not seen yet }
    Notices: TArray<string>;
    UnreadNotices: Integer;
    procedure BuildTitleBar;
    { the caption bar's colours (the IDE's theme), its buttons' icons, texts and hints }
    procedure UpdateTitleBar;
    { Tools > Import Delphi Settings: an installed Delphi's settings lumiStudio has too, the parts checked }
    procedure ImportDelphiSettings;
    { AParts: editor, designer, theme, tools, recent projects }
    procedure ApplyDelphiSettings(const ASettings: TDelphiSettings; const AParts: TArray<Boolean>);
    { the formatter's options for a file: a project's .formatter.json (in its folder or above, up to the
      project's), else Tools > Options' }
    function FormatOptionsFor(const AFileName: string): TFormatOptions;
    { Project > Format Project Sources: every source in AFolder formatted (an open one in its editor, the others on
      disk - AAsk: asked first); [changed, unchanged, skipped - the code would have changed] }
    function FormatSources(const AFolder: string; AAsk: Boolean): TArray<Integer>;
    { the theme (Options.Theme) as the platform's colour scheme: the SC controls follow it (SCPlatformTheme), the
      platform's (the caption bar) too - set on SC alone, the next style change took it back }
    procedure ApplyColorScheme;
    procedure Notify(const AText: string);
    { the notices, the newest first (one shows the messages), and Clear All }
    function NoticeMenu: TSCPopupMenu;
    procedure NoticesClick(Sender: TObject);
    procedure TitleSearchClick(Sender: TObject);
    procedure LanguageToggleClick(Sender: TObject);
    procedure ThemeToggleClick(Sender: TObject);
  public
    { the last coverage run's lines: "file|line:h" (ran) or ":m" (did not), the file in lower case; sorted }
    CoverageLines: TStringList;
    TestFolder: string;
    DataRows: TMemo;
    HelpView: TMarkdownViewer;
    GitList: TListBox;
    { Git History: the commits (of the repository, or of a file), each "hash date author subject" }
    GitHistoryList: TListBox;
    GitHistoryHashes: TArray<string>;
    GitHistoryFile: string;
    GitPaths: TArray<string>;
    GitCodes: TArray<string>;
    GitRoot: string;
    GitBranch: string;
    GitError: string;
    History: TArray<TCodePlace>;
    HistoryIndex: Integer;
    LastBuildOk: Boolean;
    { the last build's program, the one running (F9) and how it ended }
    LastOutput: string;
    Running: TProcess;
    LastRunExitCode: Integer;
    procedure RunProgram;
    { Alt+G: the line number asked, the caret there }
    procedure GoToLineAsked;
    { the project's units, and the units that have a form file (Ctrl+F12, Shift+F12) }
    function ProjectUnits: TArray<string>;
    function ProjectForms: TArray<string>;
    function ChooseFrom(const ACaption: string; const AItems: TArray<string>): Integer;
    { Delphi's IDE Insight (Ctrl+.): the commands (with their keys), the project's files and the palette's
      components in one list, filtered as typed; the chosen one runs, opens or is picked for the form }
    function InsightEntries: TArray<TInsightEntry>;
    { Tools > Options' pages, in the tree's order (IDE Insight lists them too) }
    function OptionsPageTitles: TArray<string>;
    { View > Zen Mode (Delphi's): the panels hidden, and what the options say; again: all as it was }
    procedure ToggleZen;
    procedure RunInsight(const AEntry: TInsightEntry);
    procedure ShowInsight;
    { the code templates: data\templates.json beside the IDE, then the user's file of the same name in the
      IDE's settings folder (its entries add to or replace those by name) }
    function CodeTemplates: TArray<TCodeTemplate>;
    { a template's text at the editor's caret, indented as the line, the caret at its '|'; AWordToo: the
      keyword just typed before the caret is replaced }
    procedure InsertTemplate(AEditor: TSCCodeEditor; const ATemplate: TCodeTemplate; AWordToo: Boolean);
    { Ctrl+J: the keyword before the caret expands; without one, the list to choose from }
    procedure CodeTemplateCommand;
    procedure CodeTemplateIn(AEditor: TSCCodeEditor);
    { Delphi's block completion: Enter after a begin (case ... of, record, class) that nothing closes below
      puts its end; under it at the same indent; True when it did }
    function CompleteBlockEnd(AEditor: TSCCodeEditor): Boolean;
    procedure EditorKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    { Delphi's Error Insight: the diagnostics as wavy underlines in the open editors (errors red, warnings
      amber) - after a build, and after typing stops (a check of the project with the unsaved texts, in a
      copy of the folder, beside the IDE); AFrom..ATo maps a copy's paths back to the project's }
    procedure MarkDiagnostics(const ADiagnostics: TArray<TDiagnostic>; const AFrom: string = ''; const ATo: string = '');
    { the marks again: the last check's and the quick ones (a line the check marked is not marked twice) }
    procedure ShowDiagnostics;
    { the Error List: the build's diagnostics, then the quick ones }
    procedure RefillErrors;
    { an editor's text through the quick syntax check (a Pascal source); its marks shown }
    procedure QuickCheck(AEditor: TSCCodeEditor; const AFileName: string);
    procedure EditorChanged(Sender: TObject);
    procedure InsightTick(Sender: TObject);
    function InsightShadow: string;
    procedure ViewUnits;
    procedure ViewForms;
    { Ctrl+Space: the editor's words and keywords, and the project's unit names, the component
      classes, the types and routines of the other open units }
    procedure CompletionExecute(const ASender: TObject; var AParams: TCompletionProposalParams);
    { the code insight's outlines the editor's text can see: its own, the other open units', the project's
      units' (from disk) - each parsed again only when changed }
    function KnownOutlines(AEditor: TSCCodeEditor): TArray<TOutline>;
    { the type AName names for the code at ALine (1-based) of AEditor: a type itself, a unit variable or
      constant, a field or property of a type there, a parameter of the routine around the line, an inline
      var (typed, or := T.Create); '' when unknown }
    function TypeNameOf(AEditor: TSCCodeEditor; const AName: string; ALine: Integer): string;
    { Delphi's member completion after "X.": the members of X's type and its ancestors, "Name|description" }
    function MemberCompletions(AEditor: TSCCodeEditor; const AQualifier: string; ALine: Integer): TArray<string>;
    { the type a chain names: A.B.C (calls' and indexes' arguments ignored: A.Items[1].Name, A.Get(2).X) -
      A as TypeNameOf, then each member's type (a field's or property's, a function's result) }
    function ChainTypeOf(AEditor: TSCCodeEditor; const AChain: string; ALine: Integer): string;
    { the resolver on a context: an editor's (its text and the outlines it sees), a file's (open or not) }
    function ContextOf(AEditor: TSCCodeEditor): TCodeContext;
    function ContextOfFile(const AFileName: string): TCodeContext;
    function TypeNameIn(const AContext: TCodeContext; const AName: string; ALine: Integer): string;
    function MemberOfIn(const AContext: TCodeContext; const ATypeName, AName: string): TOutlineNode;
    function ChainTypeIn(const AContext: TCodeContext; const AChain: string; ALine: Integer): string;
    { a type's member named AName (its ancestors too), or nil }
    function MemberOf(AEditor: TSCCodeEditor; const ATypeName, AName: string): TOutlineNode;
    { Delphi's Find Declaration (Alt+Up): the declaration of the name at the caret - a type, routine,
      variable, constant, or X.Member through X's type and its ancestors; the unit's file and the place
      (line, column from 1), False when not found }
    function FindDeclaration(AEditor: TSCCodeEditor; const AFileName: string; out ATargetFile: string;
      out ALine, AColumn: Integer): Boolean;
    { the same for the name at APosition (the mouse's, a test's), the declaration's outline node too }
    function DeclarationAt(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition; out ATargetFile: string;
      out ALine, AColumn: Integer; out ANode: TOutlineNode): Boolean;
    { Delphi's declaration tip: over a name, what it is (type, routine with its parameters, property, variable
      with its type) and where (unit, line) }
    function DeclarationTip(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition): string;
    procedure EditorHoverInfo(ASender: TObject; const APosition: TTextEditorTextPosition; AProbe: Boolean; var AInfo: string);
    procedure GoToDeclaration;
    { Delphi's parameter hint (Ctrl+Shift+Space, and after typing ( or ,): the routine or method the caret's
      call names, its parameters with the one the caret is in marked (in AMarked between ** **); False when
      the caret is in no known call }
    function ParameterHint(AEditor: TSCCodeEditor; out ASignature, AMarked: string; out AArgument: Integer): Boolean;
    procedure ShowParameterHint(AEditor: TSCCodeEditor);
    procedure HideParameterHint;
    { Delphi's Find Unit (Shift+Ctrl+A): the units that declare AName - the project's (their outlines) and
      the platform library's (lumi's symbol index, lib\win64\symbols.txt) }
    function UnitsDeclaring(AEditor: TSCCodeEditor; const AName: string): TArray<string>;
    { Delphi's Clean Uses: the units in the editor's uses clauses that nothing in it uses - a unit the index knows
      (a project unit, a library unit in symbols.txt) none of whose names the text has; a unit it does not know
      stays (it cannot tell) }
    function UnusedUnits(AEditor: TSCCodeEditor): TArray<string>;
    { those units taken out of the uses clauses (a clause left empty goes) }
    function RemoveUsesUnits(AEditor: TSCCodeEditor; const AUnits: TArray<string>): Boolean;
    procedure CleanUsesCommand;
    { Delphi's Complete Case: the case statement at the caret over an enumerated value gets a branch for each value
      it does not have yet (before its else, or its end) }
    function CompleteCase(AEditor: TSCCodeEditor): Boolean;
    { Delphi's Remove With: the "with X do" at the caret goes, X. written before each of its type's members in the
      statement it covered (a class or record of this unit or the project; one subject) }
    function RemoveWith(AEditor: TSCCodeEditor): Boolean;
    { AUnit into the editor's uses: the implementation's when there is one, else the interface's (a
      program's); a clause made when there is none; False when it was there already }
    function AddUsesUnit(AEditor: TSCCodeEditor; const AUnit: string): Boolean;
    procedure FindUnitCommand;
    { Delphi's Open File at Cursor (Ctrl+Enter): the unit named at the caret (a uses clause's, dotted names too) or
      the file of an include directive - beside the file, in the project, in the platform's sources; the file
      opened, '' when not found }
    function OpenFileAtCursor: string;
    { the file a name stands for, looked for beside AFromFile, in the project, in the platform's sources }
    function FindSourceFile(const AName, AFromFile: string): string;
    { Delphi's Toggle Case: the selection's letters (none: the word at the caret's) upper for lower and back }
    procedure ToggleCaseCommand;
    { Delphi's Rename (Shift+Ctrl+E): the places of the name at APosition across the project's units - a
      global one (type, routine, variable, constant) wherever it is not a member; a member of a class in the
      class, in TClass.Name, after a chain that is the class or a descendant, bare in their methods.
      AOldName the name; AFormHandler: a method some form names as an event handler }
    function RenameSpots(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition; out AOldName: string;
      out AFormHandler: Boolean): TArray<TRenameSpot>;
    { the spots renamed (open units in their editors, the others on disk) and the forms' handlers; how many }
    function ApplyRename(const ASpots: TArray<TRenameSpot>; const AOldName, ANewName: string; AFormHandler: Boolean): Integer;
    procedure RenameCommand;
    { Delphi's debugging: F9 runs under the debugger (built with line information), F5 a breakpoint on the
      caret's line, F7 / F8 a step into / over, Ctrl+F2 the end; the line it stopped on and the breakpoints in
      color, the call stack in its panel, the program's output in the messages }
    procedure DebugRun;
    procedure DebugSend(const AJson: string);
    procedure DebugWatch(const AExpression: string);
    procedure DebugStep(AInto: Boolean);
    { the debugger (lumidbg) with these arguments - run <exe> or attach <id> - its events read }
    procedure StartDebugger(const AArguments: TArray<string>; const AProgram: string);
    { Run > Attach to Process: the programs this user runs (but the IDE), the one chosen under the debugger }
    function RunningPrograms: TArray<TRunningProgram>;
    procedure DebugAttach;
    { File > Open From Version Control: a repository cloned into a folder under AParent (its name from the URL);
      '' or git's words when it failed - AFolder the clone }
    function CloneRepository(const AUrl, AParent: string; out AFolder: string): string;
    { the comment written over a declaration (Insight.Docs), from its editor when it is open }
    function CommentAt(const AFileName: string; ALine: Integer): string;
    { Help > Help (F1): the name under the caret in the help panel - its declaration, its comment, where it is;
      else the platform's documents to choose from (docs\*.md); False when there was nothing to show }
    function ShowHelp: Boolean;
    { File > Save Project As: the project's files (not its build output, lib, .git) copied into AFolder, which
      is opened then; '' or why not }
    function SaveProjectAs(const AFolder: string): string;
    { File > New > Package: a package project (lumi.json, PackageN.dpk requiring rtl, rtlwin, ui) in a new
      folder under AParent; the folder }
    function NewPackageIn(const AParent: string): string;
    { the active project's package (its main a .dpk), or '' }
    function ActivePackageFile: string;
    { a unit into a package's contains (from another folder: that folder into the project's paths); False when
      it is there already or the package cannot be read }
    function AddUnitToPackage(const APackageFile, AUnitFile: string): Boolean;
    { Component > New Component: a unit with AClassName descending from AAncestor, registered on APage by its
      Register (Delphi's), in AFolder; the unit's file }
    function NewComponentUnit(AAncestor: TClass; const AClassName, APage, AFolder: string): string;
    { the model view's Mermaid text: the project's classes, or its units and their uses }
    function ModelSource(AUnits: Boolean): string;
    { it drawn (on a worker thread) into the model view; the engine missing: its words in the messages }
    procedure RefreshModelView;
    { the data windows declared in the project's forms (Name: TDataWindow with its Url and Columns) }
    function ProjectDataSources: TArray<TDataSource>;
    procedure RefreshDataExplorer;
    { the Test Explorer (d7studio's; Delphi has TestInsight): the tests of the test project - a program of the group
      that uses LumiTests (the testing package: fpcunit's TTestCase) - by unit and class, their last results; built
      and asked (--list) to refresh, run all, the failed ones or the chosen ones (--only) }
    function TestProjectFolder: string;
    { File > New > Other: a test project beside the project (its units on the path), a test case for a unit (a
      test a public method of its first class - or a routine of its interface - SetUp making the object), put into
      the test program's uses; the new unit's file }
    function NewTestProjectIn(const AParent, ATested: string): string;
    function NewTestCase(const AUnitFile, ATestFolder: string): string;
    function BuildTestProgram(const AFolder: string; out AProgram: string; ADebug: Boolean = False): Boolean;
    function TestProgramLines(const AProgram: string; const AArgs: TArray<string>): TArray<string>;
    procedure RefreshTests;
    procedure RunTests(const AOnly: string);
    { the test program's JSON lines: the results in the tree, the summary in the log }
    procedure ApplyTestOutput(const ALines: TArray<string>);
    { all tests under lumidbg cover: the results, and each line of the project's files that ran or did not (the
      editor's line colours, a summary per file in the log) }
    procedure RunTestsCovered;
    { the tests named (all: '') under the debugger: its breakpoints stop them }
    procedure DebugTest(const AOnly: string);
    { d7studio's Run / Debug Test at the caret: the test method (Class.Method) whose implementation the caret is in,
      else its class - one the test project has; '' none }
    function TestAtCaret(AEditor: TSCCodeEditor): string;
    procedure FillTestTree;
    procedure OpenTest(ANode: TTreeNode);
    function FailedTestNames: string;
    function SelectedTestNames: string;
    { Project > Deployment: what a built program needs beside it - its folder's files (not the compiler's
      units), the packages it imports (and theirs) and the native libraries they load, from the IDE's bin }
    function DeploymentFiles(const AProgram: string): TArray<string>;
    { Project > Languages (Delphi's resource DLLs, here SCLang's language files): the resource strings of the
      project's units' interfaces; the languages in data\lang\<code>; adding one writes its file (each string
      with the text compiled in, for the translator) and ProjectLanguages.pas, which registers the strings
      (the main file uses it); updating adds the strings new since, keeping what is translated }
    function ProjectResourceStrings: TArray<TProjectResString>;
    function ProjectLanguageCodes: TArray<string>;
    function ProjectLanguageFile(const ACode: string): string;
    procedure UpdateProjectLanguages;
    function AddProjectLanguage(const ACode: string): Boolean;
    function RemoveProjectLanguage(const ACode: string): Boolean;
    { a resource's rows: GET on a worker thread, the JSON shown below the tree }
    procedure ShowDataRows(const AUrl: string);
    procedure DebugStop;
    procedure ToggleBreakpoint;
    function HasBreakpoint(const AFile: string; ALine: Integer): Boolean;
    procedure DebugTick(Sender: TObject);
    procedure DebugEvent(const ALine: string);
    { Options > Symbol Tables for lumidbg (it inherits the IDE's environment) }
    procedure ApplyDebuggerEnvironment;
    procedure EditorLineColors(const ASender: TObject; const ALine: Integer; var AUseColors: Boolean; var AForeground: System.UITypes.TColor;
      var ABackground: System.UITypes.TColor);
    procedure CallStackDblClick(ASender: TObject; AIndex: Integer);
    { a frame chosen: the Local Variables window shows its (Delphi) }
    procedure CallStackSelect(ASender: TObject; AIndex: Integer);
    { a thread chosen while the program is stopped: the current one (Delphi's Threads window) - its call stack,
      locals and watches }
    procedure ThreadSelect(ASender: TObject; AIndex: Integer);
    { the Threads window's lines: the current thread marked }
    procedure MarkCurrentThread(AThread: Cardinal);
    { a Threads line: its id, its name, '*' on the current one; and its id back }
    function ThreadLine(const AId: string; ACurrent: Boolean): string;
    function ThreadLineId(const ALine: string): string;
    function DebugRunning: Boolean;
    { an expression's value in the paused program ("" running; the error's text when it has none), waiting
      for the debugger's answer up to a second }
    function DebugEvaluate(const AExpression: string): string;
    { "Name := value" (Delphi's Modify): the value read back, or the error; the panels refreshed }
    function DebugAssign(const AExpression, AValue: string): string;
    function DebugAnswer(const ACommand, AId: string): string;
    procedure RefreshWatches;
    procedure AddWatch(const AExpression: string);
    procedure WatchDblClick(ASender: TObject; AIndex: Integer);
    procedure WatchNodeDblClick(ANode: TTreeNode);
    { a variables tree's node: its members under it (once, or again with AReload), a placeholder child until then }
    procedure DebugNodeExpand(ANode: TTreeNode);
    { Edit > Selection: Expand Selection (Shift+Alt+=), Shrink Selection (Shift+Alt+-) }
    procedure ExpandSelection(AEditor: TSCCodeEditor);
    procedure ShrinkSelection(AEditor: TSCCodeEditor);
    procedure LoadDebugMembers(ANode: TTreeNode; AReload: Boolean);
    { the debugger's TStrings Visualizer (Delphi's): a string list's strings in a window of their own }
    procedure ShowStringsVisualizer(const AExpression: string);
    { a string list's strings from the paused program (the visualizer's); False: no answer }
    function DebugStrings(const AExpression: string; out AStrings: TArray<string>): Boolean;
    procedure SetDebugNodeValue(ANode: TTreeNode; const AName, AExpression, AValue: string; AExpandable: Boolean;
      const AType: string = '');
    { the debugger's members answer (its items), nil when there is none; the caller frees it }
    function DebugMembers(const AExpression: string): TJsonObject;
    { the opened nodes' expressions, to open them again after the next stop }
    procedure KeepOpened(ANodes: TTreeNodes; AOpened: TStringList);
    procedure OpenAgain(ANodes: TTreeNodes; AOpened: TStringList);
    function WatchIndexOf(ANode: TTreeNode): Integer;
    function ExpressionAtCaret: string;
    function BreakpointCommand(const AKey: string): string;
    procedure RefreshBreakpointList;
    procedure BreakpointDblClick(ASender: TObject; AIndex: Integer);
    procedure RunToCursor;
    function GitRun(const AArguments: array of string; out AOutput: string): Boolean;
    procedure GitRefresh;
    function GitRelative(const APath: string): string;
    { the editor's margin: the lines that differ from the last commit (git diff -U0 HEAD; a new file: all) }
    procedure GitMarkLines(AEditor: TSCCodeEditor; const AFileName: string);
    procedure GitShowDiff(AIndex: Integer);
    function GitCommit(const AMessage: string): Boolean;
    { the local branches (the current one marked by GitBranch's start) }
    function GitBranches: TArray<string>;
    { on to a branch (ANew: made first, from where it is) - git switch; the status again }
    function GitSwitch(const ABranch: string; ANew: Boolean = False): Boolean;
    { git pull / git push of the current branch (the user's remote, as configured); the output into the log }
    procedure GitPullPush(APush: Boolean);
    { git blame of AFile's line ALine (1-based): 'hash author date: summary' ('' when it has none - not committed) }
    function GitBlameLine(const AFile: string; ALine: Integer): string;
    procedure GitListDblClick(ASender: TObject; AIndex: Integer);
    { the commits (AFile's only when given), the newest first, 200 at most; a commit's changes in a diff tab }
    procedure RefreshGitHistory(const AFile: string = '');
    procedure GitShowCommit(AIndex: Integer);
    procedure GitHistoryDblClick(ASender: TObject; AIndex: Integer);
    procedure GitCommitClick(ASender: TObject);
    procedure GitRefreshClick(ASender: TObject);
    { Delphi's Find Symbol (Ctrl+T): the project's types, routines and members in one list ("TX.Member",
      "Routine", with the unit), filtered as typed; the chosen one's place }
    function ProjectSymbols(out APlaces: TArray<TCodePlace>): TArray<string>;
    procedure FindSymbolCommand;
    { back / forward (Alt+Left / Alt+Right): where a jump left from, recorded by the jumps (declaration,
      declaration/implementation, symbol, structure, error and search lists) }
    procedure RecordPlace;
    procedure GoToPlace(const APlace: TCodePlace);
    procedure NavigateHistory(AStep: Integer);
    { Delphi's Shift+Ctrl+Up/Down: from a method's (unit routine's) declaration to its body and back; the
      line (1-based) to go to, 0 when there is no other side }
    function OtherSideLine(AEditor: TSCCodeEditor): Integer;
    procedure ToggleDeclarationCommand;
    { Delphi's class completion (Shift+Ctrl+C) for the class at the caret (or whose method it is in): empty
      bodies for its methods without one; for properties, the F fields and Get/Set methods their read and
      write name and the class lacks. How many things were added }
    function CompleteClass(AEditor: TSCCodeEditor): Integer;
    { the navigation bars of the open units }
    function NavBarOf(AEditor: TSCCodeEditor): TNavBar;
    { the bar's lists from the unit's outline, and the caret's type and member chosen (only when the text or
      the caret's line changed) }
    procedure UpdateNavBar(ABar: TNavBar);
    { the right list for the left's choice (-1: the unit's routines) }
    procedure FillNavMembers(ABar: TNavBar; ATypeIndex: Integer);
    { the type an undeclared name gets: from "Name := expression" in the routine around ALine (a string, a
      whole or real number, True/False, T.Create, a chain's type); '' when it cannot tell }
    function GuessType(AEditor: TSCCodeEditor; const AName: string; ALine: Integer): string;
    { Delphi's Declare Variable (Shift+Ctrl+V), in the dialect's way: "Name := ..." on the caret's line becomes
      an inline "var Name := ..." (its type inferred); otherwise "var Name: AType;" above the line. True when done }
    function DeclareVariable(AEditor: TSCCodeEditor; const AName, AType: string): Boolean;
    { Delphi's Declare Field (Shift+Ctrl+D): "Name: AType;" in the private part of the class whose method the
      caret is in (a private part made when there is none). True when done }
    function DeclareField(AEditor: TSCCodeEditor; const AName, AType: string): Boolean;
    { Delphi's Extract Method: the selected lines into a new routine above the one they are in (a method of
      its class, declared in its private part), called where they were; the routine's parameters and locals
      they use become parameters (var when they are assigned). One undo step }
    function ExtractMethod(AEditor: TSCCodeEditor; const AName: string): Boolean;
    procedure ExtractMethodCommand;
    { Alt+Enter: what can be done for the name at the caret - "uses:<Unit>" for each unit that declares it,
      "var" and "field" (declare it); the menu runs the chosen one }
    function QuickFixes(AEditor: TSCCodeEditor): TArray<string>;
    procedure ApplyQuickFix(AEditor: TSCCodeEditor; const AFix: string);
    procedure QuickFixCommand;
    { a diagnostic's quick fixes (the editor's marker fixes): text the editor puts, or a refactoring the IDE makes (#1 id) }
    function DiagnosticFixes(AEditor: TSCCodeEditor; const ADiagnostic: TDiagnostic; ALine0, AColumn0: Integer;
      ASole: Boolean): TArray<TEditorMarkerFix>;
    procedure ApplyEditorFix(AEditor: TSCCodeEditor; const AFix: TEditorMarkerFix);
    procedure EditorLightBulbClick(ASender: TObject);
    { Delphi's Extract Resource String: the quoted text at the caret becomes a resourcestring of the unit's
      implementation (its section when it has one), the text replaced by the name }
    function StringLiteralAt(AEditor: TSCCodeEditor; out AStart, AStop: Integer): string;
    function ExtractResourceString(AEditor: TSCCodeEditor; const AName: string;
      const ASection: string = 'resourcestring'): Boolean;
    { Delphi's Extract Constant: the selection (one line) or the string literal at the caret, as a constant in the
      implementation's const section }
    procedure ExtractConstantCommand;
    { Delphi's Encapsulate Field: the field at the caret (FName: T) gets a property Name: T read FName write FName
      in its class's public section (made at the class's end when it has none) }
    function EncapsulateField(AEditor: TSCCodeEditor): Boolean;
    { Delphi's Rename Unit: AUnitFile (and its .form) renamed on disk, its unit line, and the name in every
      project file's uses clauses and Name. qualifiers; an open page follows it. The new file, '' when not done }
    function RenameUnit(const AUnitFile, ANewName: string): string;
    { Delphi's Convert to Format: the selected concatenation ('a' + X + 'b') as Format('a%sb', [X]) }
    function ConvertToFormat(AEditor: TSCCodeEditor): Boolean;
    { Delphi's Const Parameters: the routine at the caret, its declaration and body header both, gets const on its
      value parameters of a managed type (string, Variant, a dynamic array, an interface I...) }
    function ConstParameters(AEditor: TSCCodeEditor): Boolean;
    procedure ExtractResourceStringCommand;
    { Introduce Variable: the selected expression into "var Name := ..." on the line above, the name in its place }
    function IntroduceVariable(AEditor: TSCCodeEditor; const AName: string): Boolean;
    { Inline Variable: a variable set once ("var X := ..."): its uses take the expression (in brackets when an
      operator is beside them), its line goes }
    function InlineVariable(AEditor: TSCCodeEditor): Boolean;
    { Safe Delete: the routine at the caret, its declaration and its body, when nothing else in the project
      uses it (else the uses are told, nothing goes) }
    function SafeDelete(AEditor: TSCCodeEditor): Boolean;
    { Introduce Field: the selected expression set into a new private field of the method's class on the line
      above ("FName := ..."), the field in its place; its type from the expression }
    function IntroduceField(AEditor: TSCCodeEditor; const AName: string): Boolean;
    { the class the caret is in (its declaration, or one of its methods' bodies) }
    function ClassAtCaret(AEditor: TSCCodeEditor; AOutline: TOutline): TOutlineNode;
    { Extract Interface: the class's public methods into IName (a GUID of its own) above it; the class implements it }
    function ExtractInterface(AEditor: TSCCodeEditor; const AName: string): Boolean;
    { Pull Members Up / Push Members Down: the method at the caret (its declaration line) into the ancestor (the one
      subclass) in this unit, the same visibility; its body's heading named for that class }
    function MoveMember(AEditor: TSCCodeEditor; AUp: Boolean): Boolean;
    { Extract Superclass: a new class between the class and its ancestor; the class's public methods (not the
      overrides) go up into it }
    function ExtractSuperclass(AEditor: TSCCodeEditor; const AName: string): Boolean;
    { Change Parameters: the routine at the caret gets ANewParams ("A: Integer; B: string = ''"; empty: none) in
      its declaration and body; each call's arguments follow the parameters by name, a new one takes its default }
    function ChangeParams(AEditor: TSCCodeEditor; const ANewParams: string): Boolean;
    function RoutineParamsAt(AEditor: TSCCodeEditor): string;
    procedure ChangeParamsCommand;
    function DesktopText: string;
    procedure ApplyDesktop(const AText: string);
    function DesktopFolder: string;
    { the saved desktops (View > Desktops lists them, commands view.desktops.item.1 .. 20; not Last, the one the IDE
      keeps for itself), and Delete Desktop }
    function SavedDesktops: TArray<string>;
    procedure DeleteDesktop(const AName: string);
    procedure DeleteDesktopsDialog;
    procedure SaveDesktop(const AName: string);
    function LoadDesktop(const AName: string): Boolean;
    { Move: the global routine at the caret into ATargetFile (declared in its interface, its body before the
      unit's end); this unit uses the target when it still calls it; other units that call it are told }
    function MoveRoutine(AEditor: TSCCodeEditor; const ATargetFile: string): Boolean;
    procedure MoveRoutineCommand;
    procedure DeclareCommand(AField: Boolean);
    { a name chosen from the completion list that one other unit declares: that unit into uses (Delphi);
      not a member after a dot, nor a name this unit declares; the unit added, or '' }
    function CompletionUsesUnit(AEditor: TSCCodeEditor; const AKeyword: string): string;
    procedure CompletionInserted(const ASender: TObject; const AKeyword: string);
    { File: close (asking to save a changed file), save as, a new unit or form }
    function CloseActive: Boolean;
    procedure CloseAll;
    procedure SaveActiveAs;
    procedure NewUnit;
    procedure NewForm;
    { File > New > Data Module: a TDataModule unit and its .form file, opened in the designer (non-visual
      components only) }
    procedure NewDataModule;
    { File > New > Windows VCL Application, Project > Add New Project (Delphi's): a new project folder beside the
      open one (asked for when none is open) - its lumi.json, its program and a first form; in the group with the
      open project, then the active one }
    procedure NewVclApplication;
    function NewConsoleApplication: string;
    { a new project's parent folder: the open project's, else the one the user picks ('' none) }
    function NewProjectParent: string;
    { Project > Clean (AUnitsOnly: Clear Unit Cache): the project's build output (out\, its units out\dcu\) deleted }
    procedure CleanProject(AUnitsOnly: Boolean);
    { Search > Go to Implementation: the declaration of the name at the caret, then its body when it has one }
    procedure GoToImplementation;
    { View > Desktops > Set Startup Desktop }
    procedure StartupDesktopDialog;
    { Delphi's Set Debug Desktop: which saved desktop Debug Layout puts back }
    procedure DebugDesktopDialog;
    { File > Open Favorite: the favorite projects, made as the menu opens; Properties: add the open one, remove }
    function FavoriteMenuItem: TSCMenuItem;
    procedure FavoriteMenuPopup(Sender: TObject);
    procedure FavoritesDialog;
    { File > New > Frame: a TFrame unit and its .form file, opened in the designer }
    procedure NewFrame;
    function FreeName(const APrefix, AExtension: string): string;
    { Delphi adds a new form to the project: the program's uses (and its form check) }
    procedure AddToProgram(const AUnitName: string);
    { lumi.json's main: the program file ('' without a project) }
    function ProjectMainFile: string;
    procedure SaveGroup;
    procedure OpenGroup(const AGroupFile: string);
    { a project folder (one with lumi.json) into the group - a group beside it made first when there is none }
    function AddProjectToGroup(const AFolder: string): Boolean;
    { a project out of the group (its files stay) }
    function RemoveProjectFromGroup(const AFolder: string): Boolean;
    { the project tree: the group, its projects, the active one's files; without a group the project's files }
    procedure FillProjectTree;
    { the project tree's selected project folder ('' none) }
    function SelectedProjectFolder: string;
    { the File > New commands the IDE does (New Items lists them) }
    function NewItemIds: TArray<string>;
    { Run > Parameters: the program's command line, kept in lumi.json ("runParameters") }
    function RunParameters: string;
    procedure SetRunParameters(const AText: string);
    procedure ResetProgram;
    procedure WatchProgram;
    { the memory leak report of a program the IDE runs: the RTL's (leaktrack) when LUMI_LEAKS names a file - set
      while it starts, read when it ended, into Memory Leaks (each kind of block, the lines that made it) }
    procedure StartLeakReport(const AProgram: string);
    procedure StopLeakReport;
    procedure ShowLeaks;
    procedure LeakNodeDblClick(ANode: TTreeNode);
    procedure UpdateStatus(Sender: TObject);
    { a development tool's tabs: flat and low (SC's default is a business application's) }
    procedure ApplyTabLook(AParent: TWinControl);
    { the IDE's open API: commands with arguments, for other programs (UI.CommandServer) }
    procedure RegisterApiCommands;
    { editor.bookmark.toggle.N / goto.N, and editor.encoding.* - one call each, so each closure has its own value }
    procedure RegisterBookmarkCommands(ANumber: Integer);
    procedure RegisterEncodingCommand(AIndex: Integer);
    { the encodings' order of the Encoding menus: UTF-8, UTF-8 BOM, UTF-16 LE, UTF-16 BE, ANSI }
    function EncodingOfIndex(AIndex: Integer): TEncoding;
    { File's Reopen with Encoding (d7studio's): the file's bytes read again as AIndex's encoding - an editor without
      unsaved changes; false: not reopened }
    function ReopenWithEncoding(AEditor: TSCCodeEditor; const AFileName: string; AIndex: Integer): Boolean;
    { Edit > Line Endings: editor.lineEnding.crlf (0), .lf (1) - every line of the file changed }
    procedure RegisterLineEndingCommand(AIndex: Integer);
    { a file the IDE makes (a new unit, form, program): its text with Options' line ending }
    procedure WriteSourceFile(const AFileName, AText: string);
    { plugins: <exe>\plugins\*.dll (Ide.ToolsApi), and their menu items in the menus }
    procedure LoadPlugins;
    procedure AddPluginMenuItems;
    function DiagnosticsDoc: TJsonArray;
    procedure BuildMenu;
    procedure BuildToolBar;
    procedure ChooseFolder;
    procedure ChooseFile;
    { the message loop's look at each message: WM_DROPFILES on the IDE's window }
    procedure ApplicationMessage(var Msg: Win32.UI.WindowsAndMessaging.MSG; var Handled: Boolean);
    { dropped files at a point on the screen: over the project manager into the project, else opened }
    procedure DropFiles(const AFiles: TArray<string>; const AScreenPoint: TPoint);
    { File > Reopen: filled with the recent projects as it opens (Delphi's) }
    procedure ReopenMenuPopup(Sender: TObject);
    { Window: its commands, then the open tabs (numbered, the one in front checked) - made as it opens }
    procedure WindowMenuPopup(Sender: TObject);
    function WindowMenuItem: TSCMenuItem;
    { how many items the Window menu has of its own (the tabs come after them) }
    function WindowOwnItems: Integer;
    { the File > Reopen item of the main menu (nil before the menu is made) }
    function ReopenMenuItem: TSCMenuItem;
    { Project > Add to Project (Shift+F11): files copied into the project's folder (a lumi project is its folder) }
    function AddFilesToProject(const AFiles: TArray<string>): Integer;
  public
    { the designs open now }
    Designs: TArray<TDesign>;
    { a .form file in the designer (its base forms' files from the same folder) }
    function OpenDesign(const AFileName: string): TDesign;
    function ActiveDesign: TDesign;
    { a form file's design from its text (OpenDesign: the file's) }
    function OpenDesignText(const AFileName, AText: string): TDesign;
    { Alt+F12: the design as its form file text and back (Delphi's View as Text / View as Form) }
    procedure ToggleFormText;
    { the design made again from AText on its tab, its undo and redo kept; the new design }
    function RemakeDesign(ADesign: TDesign; const AText: string): TDesign;
    procedure UndoDesign(ADesign: TDesign);
    procedure RedoDesign(ADesign: TDesign);
    procedure SelectAllInDesign(ADesign: TDesign);
    { Delphi's Find in Files: the lines of the files under AFolder that match AMasks (';'-separated) and
      have AText (ACaseSensitive or not), into the Search Results panel; the count }
    function FindInFiles(const AText, AMasks, AFolder: string; ACaseSensitive: Boolean; ARegex: Boolean = False): Integer;
    { the same files with AText (or the pattern) replaced: open ones in their editors (to save or undo),
      the others on disk; the count of lines changed, listed in Search Results }
    function ReplaceInFiles(const AText, AReplacement, AMasks, AFolder: string; ACaseSensitive, ARegex: Boolean): Integer;
    { the changes in Refactorings: shown (each checked), made (the checked ones: an open file's in its editor, one undo
      step), dropped }
    procedure ShowPendingEdits(const AEdits: TArray<TPendingEdit>; const AFolder: string);
    function ApplyPendingEdits: Integer;
    procedure DiscardPendingEdits;
    procedure PendingApplyClick(ASender: TObject);
    procedure PendingNodeDblClick(ANode: TTreeNode);
    { the files under AFolder matching AMasks, compiler output left out }
    function SearchFiles(const AMasks, AFolder: string): TArray<string>;
    { the bookmarks panel filled again and brought forward; the count }
    function ShowBookmarks: Integer;
    { the bookmarks list filled again (the panel left where it is); the count }
    function RefreshBookmarks: Integer;
    { a to-do comment at the caret's line (a brace comment TODO : text, Delphi's Add To-Do Item), above it }
    procedure AddToDo(const AText: string);
    { the listed to-do's comment written again as a brace comment TODO : AText ('' takes the comment away, its line
      too when it held nothing else) }
    procedure ChangeToDo(AIndex: Integer; const AText: string);
    procedure BookmarkDblClick(ASender: TObject; AIndex: Integer);
    procedure FindInFilesDialog;
    { the options: read at start, written when the dialog changes them (not in a test run), put on every
      design }
    function OptionsFile: string;
    procedure LoadOptions;
    procedure SaveOptions;
    { the commands' shortcuts as the keymap has them (Tools > Keymap): Delphi's are kept to go back to }
    procedure ApplyKeymap(const AKeymap: string);
    procedure ApplyOptions;
    { the options on an editor; AFileName: its language's Source Options }
    procedure ApplyEditorOptions(AEditor: TSCCodeEditor; const AFileName: string = '');
    { Options > Search on an editor's Find (made, or the options changed) }
    procedure ApplySearchOptions(AEditor: TSCCodeEditor);
    { Options > Status Bar: the editor's status bar parts shown or left out }
    procedure ApplyStatusParts;
    { Tools > Options (APage: the page shown first - Editor 2, Formatter 4, Debugger 5: d7studio's commands) }
    procedure OptionsDialog(APage: Integer = 0);
    { Project | Options: lumi.json's program, unit paths and unit scopes (other keys kept) }
    function ReadProjectSetting(const AFolder, AName: string): string;
    procedure WriteProjectSettings(const AFolder, AMain, APaths, AScopes: string);
    procedure ProjectOptionsDialog;
    { the compiler options in lumi.json: "defines" (';'-separated here), "optimize", "debugInfo" }
    function ReadProjectFlag(const AFolder, AName: string): Boolean;
    procedure WriteCompilerOptions(const AFolder, ADefines: string; AOptimize, ADebugInfo: Boolean);
    { the project's leak report on exit (lumi.json "leakReport", on unless false) }
    function LeakReportWanted(const AFolder: string): Boolean;
    procedure WriteLeakReportWanted(const AFolder: string; AWanted: Boolean);
    { Delphi's Project | Information: the project's source lines and units, the last build's state and
      program size; as name/value lines (for the dialog and for tests) }
    function ProjectInformation: TArray<string>;
    procedure ProjectInformationDialog;
    { Delphi on save: an event handler the form names whose body is still empty goes (its declaration,
      its body, the form's link to it); the unit's open text is changed, the form too }
    procedure RemoveEmptyHandlers(AEditor: TSCCodeEditor; const AUnitFile: string);
    { the editor a file is open in, or nil }
    function EditorForFile(const AFileName: string): TSCCodeEditor;
    { a unit's text: its editor's when open, else the file's }
    function UnitText(const AUnitFile: string): string;
    { a unit's text changed: in its editor when open (and on disk too with AToDisk), else on disk }
    procedure SetUnitText(const AUnitFile, AText: string; AToDisk: Boolean);
    { an undo step that changed the unit as well as the form: the form text before, the unit before and
      after (Delphi undoes the code the designer wrote with the form) }
    procedure AddUnitUndoStep(ADesign: TDesign; const AFormBefore, AUnitBefore, AUnitAfter: string);
    { the methods of a design's form class that take (Sender: TObject), as its unit declares them }
    function HandlerMethods(ADesign: TDesign; const AParams: string = ''): TArray<string>;
    { Delphi: typing a new name over a handler only this event uses renames the method (declaration and
      body) instead of making another; True when it did }
    function RenameEventHandler(ADesign: TDesign; const AKey, ANewName: string): Boolean;
    procedure SearchResultDblClick(ASender: TObject; AIndex: Integer);
    { Delphi's designer menu (right button): Edit, Control, Position, Flip Children, Tab Order, Lock
      Controls, View as Text - the same commands as the Edit menu }
    procedure DesignContextMenu(AScreenX, AScreenY: Integer);
    { a menu's items from a layout (DesignMenuLayout's form): command ids (a command it does not have is left
      out; one that cannot run now is grey), '-' a separator, '>Name' a submenu until '<' }
    procedure AddCommandItems(APopup: TSCPopupMenu; const ALayout: TArray<string>);
    { the code editor's menu (Delphi's, d7studio's EditorLocalMenu): the debugger's items first while a program
      is debugged }
    function EditorMenuLayout: TArray<string>;
    procedure EditorContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    { the status bars' menus: the editor's line (Go to Line | Insert, Overwrite | Encoding > | zoom | wrap, minimap),
      the window's (Copy | Branches >, Pull, Push | Git History, Refresh) }
    procedure AddBranchMenu(APopup: TSCPopupMenu);
    function EditorStatusMenu: TSCPopupMenu;
    function MainStatusMenu: TSCPopupMenu;
    procedure StatusContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure TabMenuPopup(Sender: TObject);
    { the open editors get the View menu's minimap and word wrap }
    procedure ApplyEditorView;
    { the CPU window from the debugger's cpu event: registers two a line, the code bytes at RIP, the stack }
    procedure FillCpu(AEvent: TJsonObject);
    { Code Lens over each routine of AEditor's unit: "N references" (whole-word uses of its name in the project's
      sources, its headers not counted), a click finds them; cleared when the view is off }
    procedure RefreshCodeLens(AEditor: TSCCodeEditor; const AFileName: string);
    { the override marks: the methods of the file's classes that override an ancestor's or a descendant overrides, at
      their declarations and implementations; a click: a menu to each of them and the type hierarchy }
    function OverrideMarks(AEditor: TSCCodeEditor; const AFileName: string): TArray<TOverrideMark>;
    { Peek Definition (Alt+F12): the declaration of the name at the caret under its line, again or Esc closes it }
    procedure PeekDefinition;
    { the places of the name at the caret (outside strings and comments), and the scroll bar's marks: those places,
      the breakpoints, the line it stopped on }
    procedure EditorCaretChanged(const ASender: TObject; const X, Y: Integer; const AOffset: Integer);
    procedure RefreshNameSpots(AEditor: TSCCodeEditor; AForce: Boolean = False);
    procedure RefreshOverviewMarks(AEditor: TSCCodeEditor; const AFileName: string);
    procedure ClosePeek;
    procedure AddPeekZone(AEditor: TSCCodeEditor);
    procedure RefreshOverrideMarks(AEditor: TSCCodeEditor; const AFileName: string);
    procedure OverrideMarkClick(ASender: TObject; ALine: Integer; const AScreenPoint: TPoint);
    { the hints at the end of each line that calls one of the project's routines: "Name(A, B)" - its parameters'
      names; cleared when the view is off }
    procedure RefreshParameterHints(AEditor: TSCCodeEditor; const AFileName: string);
    { the editor's sticky scroll made or taken away (View > Sticky Scroll) }
    procedure ApplyStickyScroll(AEditor: TSCCodeEditor);
    { how often AName is used as a whole word in ASources (routine header lines not counted) }
    function ReferenceCount(const ASources: TArray<TSourceText>; const AName: string): Integer;
    { the page in front zoomed (as Ctrl+wheel): its design when it shows one, else its editor; 1 in, -1 out,
      0 back to 100% }
    procedure ZoomActive(AStep: Integer);
    { the designer menu's items, for the menu and for tests: command ids, '-' a separator, '>Name' a
      submenu begins, '<' it ends }
    function DesignMenuLayout: TArray<string>;
    { Delphi's Revert to Inherited: the selected component of an inherited form gets its base form's values
      back (its "inherited" block's properties go; components put in it stay) - one undo step }
    procedure RevertToInherited;
    { the verbs of the design's selected component (its editor's), for the menu and tests }
    function DesignVerbs(ADesign: TDesign): TArray<string>;
    { Delphi's Edit menu dialogs on the design in front: Align (across and down), Size (width and height),
      Scale (percent), Tab Order (the tab stops in order); the choices applied by the Apply* methods }
    procedure AlignDialog;
    procedure SizeDialog;
    procedure ScaleDialog;
    procedure CreationOrderDialog;
    procedure TabOrderDialog;
    { the Align dialog's choice: 0 no change; across 1 lefts 2 centers 3 rights 4 space equally 5 center in
      window; down 1 tops 2 centers 3 bottoms 4 space equally 5 center in window }
    procedure ApplyAlign(AAcross, ADown: Integer);
    { the Size dialog's: 0 no change, 1 shrink to smallest, 2 grow to largest, 3 the value }
    procedure ApplySize(AWidthHow: Integer; AWidth: Single; AHeightHow: Integer; AHeight: Single);
    { the tab stops of a container in their tab order, and that order set }
    function TabStops(AParent: UI.Controls.TControl): TArray<UI.Controls.TControl>;
    procedure ApplyTabOrder(const AOrder: TArray<UI.Controls.TControl>);
    function ModalDialog(const ACaption: string; AWidth, AHeight: Integer): Vcl.Forms.TForm;
    { Help > About (Delphi's): the splash's picture with the version, then what this IDE is made of - its
      program, its build, the packages it loaded - to read or copy }
    procedure AboutDialog;
    { a Markdown preview's link: a web address in the browser, a file or a wiki page (beside the document) in the
      editor }
    procedure MarkdownLinkClick(ASender: TObject; const AHref, AKind: string; ACtrl: Boolean);
    { the file a preview's link names, from the document AFromFile ('' a web address or none) }
    function MarkdownLinkFile(const AHref, AKind, AFromFile: string): string;
    { Delphi's Messages > Clear All Messages: the build's messages, the search results, the message information,
      the output }
    procedure ClearAllMessages;
    { the Event Log's Add Comment (d7studio's): the user's line among the events }
    procedure AddEventComment(const AText: string);
    { Additional Message Info as text: each message, its explanation indented; AOnlySelected: the chosen message's }
    function MessageInfoText(AOnlySelected: Boolean): string;
    { Help > Create Bug Report: the About text, Windows' version and the newest of the error windows' log
      (%LOCALAPPDATA%\Lumi\lumiStudio\errors.log, UI.Forms) as bugreport.txt beside it, opened in the editor;
      the file's name }
    function CreateBugReport: string;
    function BugReportText: string;
    procedure RefreshMessageInfo;
    { a compiler message number's explanation ('' none) }
    function MessageExplanation(const ANumber: string): string;
    { Search > Find Error (Delphi's): a run-time error's address in the program last built - its source line
      (lumidbg where); false: none found }
    function FindErrorAt(const AAddress: string): Boolean;
    function AboutText: string;
    { a breakpoint's properties (Delphi's): its extras' object (the caller frees it), one of them set }
    function BreakpointExtra(const AKey: string): TJsonObject;
    { the breakpoint properties dialog: condition, pass count, group, break, log message, eval expression }
    function BreakpointPropertiesDialog(const AKey: string): Boolean;
    { the breakpoints of a group, all on or off (Delphi's Enable Group / Disable Group) }
    procedure SetBreakpointGroupEnabled(const AGroup: string; AEnabled: Boolean);
    { a module load breakpoint on or off (the debugger told when it runs) }
    procedure SetModuleBreakpoint(const AModule: string; AOn: Boolean);
    { a watch on or off (Delphi's Enable Watch / Disable Watch) }
    procedure SetWatchEnabled(const AExpression: string; AEnabled: Boolean);
    { the group the chosen tab shows ('' the first) }
    function CurrentWatchGroup: string;
    procedure WatchTabChange(Sender: TObject; ANewIndex: Integer; var AAllow: Boolean);
    { a watch into a group ('' the first) }
    procedure MoveWatchToGroup(const AExpression, AGroup: string);
    { the project's breakpoints (with their properties, on or off) and watches as JSON, and back (Delphi keeps
      them in the project's desktop file) }
    function DesktopJson: string;
    procedure ApplyDesktopJson(const AText: string);
    { where they are kept: the IDE's folder, one file a project }
    function ProjectDesktopFile: string;
    procedure SaveProjectDesktop;
    procedure LoadProjectDesktop;
    procedure DialogButtons(ADialog: Vcl.Forms.TForm);
    { the design on a tab, in front or not }
    function DesignOnPage(APage: TPageTabSheet): TDesign;
    procedure PlaceDesigns;
    { another editor tab: its design shows or hides at once }
    procedure EditorTabChanged(ASender: TObject; ATabIndex: Integer);
    procedure ToggleFormUnit;
    { the tab's form shown as text (Alt+F12) and in front of its code: the design side, as Delphi's }
    function FormTextShowing: Boolean;
    procedure SaveDesign(ADesign: TDesign);
    procedure DesignSelected(Sender: TObject);
    procedure DesignChanged(Sender: TObject);
    { double click on a component: its default event's handler (Delphi) - declared in the
      form class, an empty body in the unit, the event in the form file, the caret in the body }
    procedure DesignDefaultAction(Sender: TObject);
    { an event's handler (AMethodName: the given one, '' the table's or Button1Click): declared in
      the form class, a body in the unit, the event in the form file, the caret in the body }
    procedure CreateEventHandler(ADesign: TDesign; AComponent: TComponent; const AEventName: string;
      const AMethodName: string = '');
    function DesignOf(AComponent: TComponent): TDesign;
    procedure InspectorEventDblClick(ASender: TObject; const AEventName: string);
    procedure InspectorEditorClass(ASender: TObject; AItem: TSCInspectorItem; var AClass: TSCInspectorEditorClass);
    { the palette: a class picked, the next click on the form places it (Delphi) }
    procedure PalettePick(ASender: TObject; AClass: TClass);
    procedure PaletteMenu(ASender: TObject; AX, AY: Integer);
    { a component dragged from the palette onto the form in front: placed where it was let go (in the control
      there that takes others, else the form) }
    procedure PaletteDrop(ASender: TObject; AClass: TClass; const AScreenPoint: TPoint);
    procedure BuildPaletteMenu(APopup: TSCPopupMenu);
    { Component > Create Component Template (Delphi's): the design's selection, as form text, kept under a name
      in TemplatesFolder and shown on the palette's Templates page; False when nothing is selected }
    function CreateComponentTemplate(ADesign: TDesign; const AName: string): Boolean;
    { a template placed on the design (as a paste); False when there is no such template or no design }
    function PlaceComponentTemplate(ADesign: TDesign; const AName: string): Boolean;
    procedure PaletteTemplate(ASender: TObject; const AName: string);
    { the templates in TemplatesFolder onto the palette }
    procedure LoadComponentTemplates;
    { View > AI Assistant: the claude CLI in the terminal, the IDE its MCP server (lumi mcp --pid) }
    procedure StartAssistant;
    { Component > Install Packages (Delphi's): a package loaded - its units' initialization registers their
      components, its Register procedures run - and the palette made again; '' or the error }
    function InstallDesignPackage(const AFileName: string): string;
    { a package taken out again: its components off the palette, the package unloaded; False while an open
      form uses one of them (Delphi refuses then too) }
    function UninstallDesignPackage(const AFileName: string): Boolean;
    { Component > Install Packages (Delphi's): the packages with their check boxes, Add..., Remove, Show in Folder }
    procedure InstallPackagesDialog;
    { the list as the dialog leaves it: the checked loaded, the others unloaded and remembered as off; the failures' text }
    function ApplyPackageList(const AFiles: TArray<string>; const AEnabled: TArray<Boolean>): string;
    { the installed packages into the options (kept for the next start) }
    procedure SaveInstalledPackages;
    { Project > Add to Repository (Delphi's Object Repository): a form's unit and .form file copied to
      RepositoryFolder\<title>; False when there is no such unit }
    function AddToRepository(const AFormFile, ATitle: string): Boolean;
    { the repository's items (their titles) }
    function RepositoryItems: TArray<string>;
    { Tools > Repository (Delphi's): the IDE's own repository items (not the template libraries'), renamed or deleted
      when the dialog is closed with OK }
    procedure RepositoryDialog;
    { the items' changes: AOld[i] renamed AItems[i]; an empty name deletes it }
    procedure ApplyRepositoryChanges(const AOld, AItems: TArray<string>);
    { the folder of a repository item: the user's repository first, then the template libraries in order }
    function RepositoryItemFolder(const ATitle: string): string;
    { the template libraries' list (template-libraries.txt beside the recent files, a folder a line) }
    procedure LoadTemplateLibraries;
    procedure SaveTemplateLibraries;
    procedure TemplateLibrariesDialog;
    procedure LoadNewMenuItems;
    procedure SaveNewMenuItems;
    procedure CustomizeNewMenu;
    { View > New Edit Window: the file's buffer shared (TSCSharedEditorGroup, owned by the editor - the window
      too, so both go with the file's tab); scrolling, caret and selection the window's own }
    function NewEditWindow(AEditor: TSCCodeEditor): TEditWindow;
    { a repository item copied into the project under a free name (its unit, class and form renamed), added
      to the program and opened in the designer; nil when there is no such item or no project }
    function UseRepositoryItem(const ATitle: string): TDesign;
    { Delphi's Configure Palette: every component with a box, the unchecked ones off the palette; AShow False
      (a test) returns the dialog without showing it }
    function ConfigurePalette(AShow: Boolean = True): Vcl.Forms.TForm;
    procedure KeepPaletteUsage;
    { the main window's place into the options, and back at the start (on a monitor that is there) }
    function WindowPlaceText: string;
    procedure RestoreWindowPlace(const APlace: string);
    { the error list's title with its counts (errors, warnings) when there are any }
    function ErrorsTitle: string;
    procedure ToggleHiddenTool(const AId: string);
    { Delphi's Surround: the selected lines (the caret's) inside begin/end, try/finally, try/except, if, for or
      while ('begin', 'finally', 'except', 'if', 'for', 'while'), the caret where the code goes; one undo step }
    function SurroundWith(AEditor: TSCCodeEditor; const AKind: string): Boolean;
    { the caret's line once more below it }
    function DuplicateLine(AEditor: TSCCodeEditor): Boolean;
    procedure CustomizeToolBar;
    procedure ToolBarContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure RefreshToDo;
    procedure RefreshClassExplorer;
    procedure RefreshFileExplorer;
    function ToolsFile: string;
    procedure LoadExternalTools;
    procedure SaveExternalTools;
    { $EDNAME the active file, $PATH its folder, $PROJECT the project's, $LINE / $COL the caret's }
    function ExpandToolMacros(const AText: string): string;
    procedure RunExternalTool(AIndex: Integer);
    procedure ConfigureToolsDialog;
    function ReadResources(const AFolder: string): TArray<TProjectResource>;
    procedure WriteResources(const AFolder: string; const AResources: TArray<TProjectResource>);
    { a file as a resource: its name from the file's (upper case, letters and digits), its type from the extension }
    function ResourceFor(const AFolder, AFileName: string): TProjectResource;
    procedure ResourcesDialog;
    procedure RefreshMetrics;
    { the program under lumidbg profile (its arguments after it): the routines it spent its time in, at its end }
    procedure ProfileProgram(const AProgram: string; const AArguments: TArray<string>);
    { the profile events gathered: the tree, the routines by samples, each one's hottest lines under it }
    procedure ShowProfile;
    { Run > Run with Profiler: the project built with debug information, then profiled with its parameters }
    procedure ProfileRun;
    procedure ExportMetrics;
    procedure RefreshDependencies;
    procedure FileTreeDblClick(ANode: TTreeNode);
    procedure FileFilterChange(Sender: TObject);
    { the file explorer's commands on its selected node: a file or folder made in it, renamed (a unit through Rename
      Unit), moved to the Recycle Bin; Explorer and a command prompt there; Find in Files in it; the active file }
    function FileNodePath(ANode: TTreeNode): string;
    procedure FilesNew(AFolder: Boolean);
    procedure FilesRename;
    procedure FilesDelete;
    { the active file's node selected (AQuiet: as it is, without clearing the filter or showing the panel - Follow the
      Editor) }
    procedure FilesLocate(AQuiet: Boolean = False);
    procedure FilesPin(const AFolder: string);
    procedure FilesUnpin(const AFolder: string);
    { the file explorer read again with its opened folders and selection as they were }
    procedure RefreshFileExplorerKeeping;
    { from the status timer: the watch on the project folder, a change - the file explorer again }
    procedure WatchProjectFiles;
    { a dock panel shown wherever it is (closed or hidden: back), and in front }
    procedure ShowDockPanel(const AId: string);
    { the kind of a name in this editor's unit and the units it knows: 't', 'r', 'f' or #0 }
    function NameKind(AEditor: TSCCodeEditor; const AName: string): Char;
    { a parameter or local of the routine around this line (0-based) }
    function IsLocalName(AEditor: TSCCodeEditor; ALine: Integer; const AName: string): Boolean;
    procedure EditorTokenColor(const ASender: TObject; const AText: string; const ALine: Integer; const AChar: Integer;
      var AForegroundColor: System.UITypes.TColor; var ABackgroundColor: System.UITypes.TColor; var AStyles: TFontStyles;
      var AUnderline: TTextEditorUnderline; var AUnderlineColor: System.UITypes.TColor);
    procedure ClassTreeDblClick(ANode: TTreeNode);
    { the project's sources: (file, text), an open one's text as typed }
    function ProjectSources: TArray<TSourceText>;
    { the routines that call AName (the last part of a qualified one), and theirs, three deep: the hierarchy tree }
    { the routines that call AName and those that call them, or (ACallees) the ones it calls and they call }
    procedure ShowCallHierarchy(const AName: string; ACallees: Boolean = False);
    { AName's ancestors down to it, then the types derived from it (the project's classes and interfaces) }
    procedure ShowTypeHierarchy(const AName: string);
    procedure ToDoDblClick(ASender: TObject; AIndex: Integer);
    { the form class's fields follow the form (Delphi adds one per component it places), the
      components' units in uses }
    procedure SyncFormFields(ADesign: TDesign);
  public
    { the design the palette adds to and the structure shows: the last one used }
    LastDesign: TDesign;
    { the designer menu shown last: freed when the next one is made (it was made at every right click and only
      went with the IDE) }
    DesignPopup: TSCPopupMenu;
    { where it was asked for (screen pixels): a test checks the designer's point against the press }
    DesignPopupAt: TPoint;
    { the editor menu shown last (freed with the next) }
    EditorPopup: TSCPopupMenu;
    { the tab menu's Pages >, filled as it opens }
    TabPagesItem: TSCMenuItem;
    { View > Minimap / Word Wrap: every editor's }
    EditorsMinimap, EditorsWordWrap: Boolean;
    { View > Code Lens: the reference counts over the routines }
    EditorsCodeLens: Boolean;
    { View > Parameter Name Hints: a call's parameter names at its line's end }
    EditorsParameterNames: Boolean;
    { View > Sticky Scroll: the headers of the scopes the top line is in, kept over the editor }
    EditorsStickyScroll: Boolean;
    { the project group (Delphi's .groupproj): a .lumigroup file listing project folders (relative to it); '' none }
    GroupFile: string;
    { Delphi's Project Dependencies: project TAB a project it needs, built before it (the group file's) }
    GroupDependencies: TArray<string>;
    GroupProjects: TArray<string>;
    { where the component templates are kept (one <name>.form each): the IDE's settings folder }
    TemplatesFolder: string;
    { the design packages installed now }
    InstalledPackages: TArray<TInstalledPackage>;
    { the object repository's folder (an item: a folder with a unit and its .form): the IDE's settings folder }
    RepositoryFolder: string;
    { Project > Default Options: a lumi.json there, a new project's settings (all but its main file) }
    DefaultProjectFolder: string;
    { Autorecover: recover.json there (the unsaved edits: file, text); gone when the IDE closes normally }
    AutoRecoverFolder: string;
    NextRecoverSave: UInt64;
    { Tools > Template Libraries: more folders of repository items (a team's shared folder), after the user's own }
    TemplateLibraries: TArray<string>;
    { File > New > Customize: the repository items the File > New menu offers (commands file.new.item.1 .. 20);
      new-menu.txt beside the recent files }
    NewMenuItems: TArray<string>;
    { the panels' own menu items, by panel id }
    PanelMenuIds: TArray<string>;
    PanelMenuBuilds: TArray<TPanelMenuBuild>;
    { the panel menu shown last (freed with the next) and the panel it was for: tests read them }
    PanelPopup: TSCPopupMenu;
    PanelPopupFor: string;
    { the component classes a form file can use (UI.FormFile's registry) }
    procedure FillPalette;
    { the palette: Enter or a double click adds the class to the form (Delphi) }
    procedure PalettePlace(ASender: TObject; AClass: TClass);
    { the design's components, nested as their parents }
    procedure RefreshStructure;
    procedure StructureSelected(Sender: TObject);
  public
    { the structure shows code (the active unit's uses, types, routines) or a design }
    StructureIsCode: Boolean;
    StructureSignature: string;
    { the code structure's nodes by the line each starts on (a method's body: its node under the class), for the
      structure view following the caret (Delphi's); the caret line it followed last }
    StructureMarkLines: TArray<Integer>;
    StructureMarkNodes: TArray<TTreeNode>;
    StructureFollowed: Integer;
    { the active editor's unit: what Delphi's structure view shows for code }
    procedure RefreshCodeStructure;
    procedure MarkStructure(ALine: Integer; ANode: TTreeNode);
    { Delphi's fold commands: 'current' (the innermost block the caret is in), 'uncurrent', 'methods' (the
      routines' bodies), 'types' (their declarations), 'regions' ($REGION) }
    procedure FoldCommand(const AWhat: string);
    { the selected lines (none: the caret's and the next) joined into one, or sorted (a selection only) - one undo }
    procedure LinesCommand(const AWhat: string);
    procedure FollowCaretInStructure;
    { a code node: its line in the editor }
    procedure GoToStructureNode(ANode: TTreeNode);
    procedure SaveAll;
    { Options > Formatter > Format on save: a Pascal file formatted before it is written }
    procedure FormatOnSave(AEditor: TSCCodeEditor; const AFileName: string);
    { what the IDE does for a menu command (nil: not yet) }
    function ActionFor(const AId: string): TCommandAction;
    { the lines a change makes: the ones it takes away (-) and puts (+), with their line numbers (a refactoring's
      preview) }
    function ChangedLines(const ABefore, AAfter: string): TArray<string>;
    { Delphi's refactoring preview: the changed lines shown, OK keeps the change, Cancel takes it back }
    function ConfirmRefactoring(AEditor: TSCCodeEditor; const ABefore: string): Boolean;
    procedure ShowTerminal;
    procedure Build;
    procedure OpenFolder(const AFolder: string);
    function OpenFile(const AFileName: string): TSCCodeEditor;
    function ActiveEditor: TSCCodeEditor;
    procedure SaveActive;
    { lumi build, or lumi check (Syntax Check: compiled, not linked) }
    procedure BuildProject(const ACommand: string = 'build');
    { a project is open: the folder has lumi.json or a program (.dpr) }
    function HasProject: Boolean;
    { what shows around the editor: no Code/Design line on the Welcome Page, no bottom dock without a
      project (Delphi) }
    procedure UpdateChrome;
    { a bottom panel brought forward - the dock shown first if it was hidden }
    procedure ShowBottomPanel(const AId: string);
    { lumi's JSON report: the result, the diagnostics into the error list }
    procedure ApplyBuildReport(const AReport: string);
    procedure GoToDiagnostic(AIndex: Integer);
    procedure Log(const AText: string);
    { the screen text in the current language (and again on each change) }
    procedure ApplyLanguage;
    procedure SetLanguage(const ACode: string);
    { the design windows go first: they call back into the shell }
    destructor Destroy; override;
  end;

const
  FormatSample = 'procedure TShape.Draw(ACanvas:TCanvas;AColor :TColor);' + #10 + 'var' + #10 + #9 + 'I:Integer;' + #10 + 'BEGIN' + #10 +
    'for I:=0 to Count-1 do' + #10 + 'begin' + #10 + 'ACanvas.Pen.Color:=AColor;' + #10 + 'Paint(ACanvas,I,True);' + #10 +
    'end;' + #10#10#10 + 'if Visible then Exit;' + #10 + 'End;';

{ used by lumiStudio.dpr's start and self-check too }
function EditDistance(const A, B: string): Integer;
function ExpandedRange(const AText: string; AStart, AStop: Integer; out ANewStart, ANewStop: Integer): Boolean;
procedure RemoveTree(const AFolder: string);
function SimilarNames(const AText, AName: string): TArray<string>;
function WithoutOverrides(const AText, AName: string): string;
function LinesToStyle(const ALines: string): string;
function NameMatchScore(const APattern, AName: string): Integer;
function StyleSheetClasses(const ACss: string): TArray<string>;
function StyleToLines(const AStyle: string): string;
function VisualizedStrings(const AMembersJson: string): TArray<string>;
function VisualizedValue(const AType, AValue: string): string;
function EventParamText(AInstance: TObject; const AEventName: string): string;
function PackageSourceFile(const AModule, AFile: string): string;
function ParameterHintOf(const ALine: string; ARoutines: TStrings): string;
function ParameterNamesOf(const ADetail: string): TArray<string>;
function PickUpdateAsset(ARelease: TJsonObject; out AName, AUrl: string): Boolean;
function WatchLineName(const ALine: string): string;
function WatchLineValue(const ALine: string): string;
function WithoutEmptyHandlers(const AText, AFormClass: string; const AHandlers: TArray<string>;
  out ARemoved: TArray<string>): string;
function EncodingName(AEncoding: TEncoding): string;
function HighlighterFor(const AFileName: string): string;
procedure InsertText(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition; const AText: string);
function LanguageTabsOf(const AList, ALanguage: string; out AWidth: Integer; out AUseTabs: Boolean): Boolean;
function LineEndingName(ABreak: TTextEditorLineBreak): string;
function LineEndingOf(AEditor: TSCCodeEditor; out AMixed, AAny: Boolean): TTextEditorLineBreak;
function PixelsAsBitmap(AWidth, AHeight: Integer; const APixels: TArray<Cardinal>): TMemoryStream;
procedure ReplaceEditorText(AEditor: TSCCodeEditor; const AText: string);
function SameCode(const A, B: string): Boolean;
function SourceLanguageOf(const AFileName: string): Integer;
function SplitArguments(const AText: string): TArray<string>;
function VersionNewer(const ATag, ACurrent: string): Boolean;
procedure SplashStep(ASplash: TIdeSplash; const AText: string);
function FindDockSplitter(AParent: UI.Controls.TControl): TDockSplitter;
{ AText in AList, case ignored }
function IsListed(const AText: string; const AList: TArray<string>): Boolean;
procedure DelphiOverOptions(const ASettings: TDelphiSettings; const AParts: TArray<Boolean>; var AOptions: TIdeOptions);
function ExceptionStops(const AOptions: TIdeOptions; const AClass: string): Boolean;

implementation

type
  TSplitterAccess = class(TDockSplitter);

function TIdeShell.NewPanel(const AId: string; AContent: TControl; AHost: TDockHost): TDockPanel;
begin
  Result := TDockPanel.Create(Self);
  Result.PanelId := AId;
  Panels := Panels + [Result];
  Result.Content := AContent;
  Result.OnCaptionMenu := PanelCaptionMenu;
  Result.OnContextPopup := PanelContextPopup;
  AHost.Docking.RegisterPanel(Result);
end;

procedure TIdeShell.TabBeforeClose(ASender: TObject; AIndex: Integer; var AAllow: Boolean);
begin
  { CloseActive closes the tab itself (and comes back here): only the first call acts }
  if ClosingTab then
    Exit;
  AAllow := False;
  ClosingTab := True;
  try
    Tabs.ActivePage := Tabs.Pages[AIndex];
    CloseActive;
  finally
    ClosingTab := False;
  end;
end;

procedure TIdeShell.FillInstances;
begin
  FillingInstances := True;
  try
    Instances.Items.Clear;
    InstanceNames := nil;
    var Design := ActiveDesign;
    if Design = nil then
      Exit;
    { the form first, then its components in their order: "Name: Class" }
    Instances.Items.Add(Design.Surface.Name + ': ' + Design.Designed.FormClassName);
    InstanceNames := InstanceNames + [Design.Surface.Name];
    for var Index := 0 to Design.Surface.ComponentCount - 1 do
    begin
      var Component := Design.Surface.Components[Index];
      if Component.Name = '' then
        Continue;
      Instances.Items.Add(Component.Name + ': ' + Component.ClassName);
      InstanceNames := InstanceNames + [Component.Name];
    end;
    var Selected := Design.Designer.Selected;
    for var Index := 0 to High(InstanceNames) do
      if Assigned(Selected) and SameText(InstanceNames[Index], Selected.Name) then
        Instances.ItemIndex := Index;
  finally
    FillingInstances := False;
  end;
end;

procedure TIdeShell.InstancesChange(Sender: TObject);
begin
  if FillingInstances then
    Exit;
  var Design := ActiveDesign;
  var Index := Instances.ItemIndex;
  if (Design = nil) or (Index < 0) or (Index > High(InstanceNames)) then
    Exit;
  var Component := if Index = 0 then TComponent(Design.Surface) else Design.Surface.FindComponent(InstanceNames[Index]);
  if Component is UI.Controls.TControl then
    Design.Designer.Select(UI.Controls.TControl(Component));
end;

procedure TIdeShell.EditorAreaResized(Sender: TObject);
begin
  PlaceDesigns;
end;

procedure TIdeShell.ViewTabChange(Sender: TObject; ANewIndex: Integer; var AAllow: Boolean);
begin
  if SyncingViewTabs then
    Exit;
  case ANewIndex of
    { Code, Design: the unit and its form (F12) }
    0: if Assigned(ActiveDesign) or FormTextShowing then ToggleFormUnit;
    1:
      if (ActiveDesign = nil) and not FormTextShowing then
      begin
        AAllow := Assigned(DesignOnPage(Tabs.ActivePage)) or
          (Assigned(Tabs.ActivePage) and FileExists(ChangeFileExt(Tabs.ActivePage.Hint, '.form')));
        if AAllow then
          ToggleFormUnit;
      end;
  end;
end;

procedure TIdeShell.Build;
begin
  SetBounds(40, 40, 1100, 700);
  KeyPreview := True;
  OnKeyDown := ShellKeyDown;
  OnShortCut := ShellShortCut;

  BuildTitleBar;
  Menu := TMenuBar.Create(Self);
  Menu.Parent := Self;
  Menu.Align := alTop;

  Tools := TToolBar.Create(Self);
  Tools.OnContextPopup := ToolBarContextPopup;
  Tools.Parent := Self;
  Tools.Align := alTop;
  Tools.Top := Menu.Top + Menu.Height;
  { every menu command into the command registry (the IDE's open API) }
  RegisterIdeCommands(ActionFor, procedure(const ATitle: string) begin Log(SRes(@SLogNotYet, [ATitle])); end, Self);
  RegisterApiCommands;

  StatusBar := TStatusBar.Create(Self);
  StatusBar.Parent := Self;
  StatusBar.Align := alBottom;
  var MessagePanel := StatusBar.Panels.Add('message');
  MessagePanel.Kind := spkMessage;
  MessagePanel.AutoWidth := True;
  var GitBranchPanel := StatusBar.Panels.Add('git');
  GitBranchPanel.MinWidth := 120;
  StatusBar.OnContextPopup := StatusContextPopup;
  Outlines := TOutlineCache.Create;
  InsightTimer := UI.Timers.TTimer.Create(Self);
  InsightTimer.Interval := 1500;
  InsightTimer.Enabled := False;
  InsightTimer.OnTimer := InsightTick;
  StatusTimer := UI.Timers.TTimer.Create(Self);
  StatusTimer.Interval := 200;
  StatusTimer.OnTimer := UpdateStatus;

  LeftDock := TDockHost.Create(Self);
  LeftDock.Name := 'LeftDock';
  LeftDock.Parent := Self;
  LeftDock.DockEdge := deLeft;
  LeftDock.Align := alLeft;
  LeftDock.Width := 260;
  RightDock := TDockHost.Create(Self);
  RightDock.Name := 'RightDock';
  RightDock.Parent := Self;
  RightDock.DockEdge := deRight;
  RightDock.Align := alRight;
  RightDock.Width := 240;
  EditorArea := TSCPanel.Create(Self);
  EditorArea.Parent := Self;
  EditorArea.Align := alClient;
  BottomDock := TDockHost.Create(Self);
  BottomDock.Name := 'BottomDock';
  BottomDock.Parent := EditorArea;
  BottomDock.DockEdge := deBottom;
  BottomDock.Align := alBottom;
  BottomDock.Height := 160;
  { the editor window's own line, over the messages }
  EditorBar := TSCPanel.Create(Self);
  EditorBar.Parent := EditorArea;
  EditorBar.Align := alBottom;
  EditorBar.Height := 24;
  EditorBar.Top := BottomDock.Top - 1;
  ViewTabs := TTabSet.Create(Self);
  ViewTabs.Parent := EditorBar;
  { Code / Design at the right edge, the editor's state filling the rest (its line runs the bar's width) }
  ViewTabs.Align := alRight;
  ViewTabs.Width := 120;
  EditorStatus := TStatusBar.Create(Self);
  EditorStatus.Parent := EditorBar;
  EditorStatus.Align := alClient;
  EditorStatus.SizeGrip := False;
  EditorStatus.OnContextPopup := StatusContextPopup;
  var PositionPanel := EditorStatus.Panels.Add('position');
  PositionPanel.MinWidth := 90;
  var InsertPanel := EditorStatus.Panels.Add('insert');
  InsertPanel.MinWidth := 70;
  var ModifiedPanel := EditorStatus.Panels.Add('modified');
  ModifiedPanel.MinWidth := 70;
  var ErrorsPanel := EditorStatus.Panels.Add('errors');
  ErrorsPanel.MinWidth := 70;
  var EncodingPanel := EditorStatus.Panels.Add('encoding');
  EncodingPanel.MinWidth := 80;
  var LineEndingPanel := EditorStatus.Panels.Add('lineEnding');
  LineEndingPanel.MinWidth := 70;
  var ZoomPanel := EditorStatus.Panels.Add('zoom');
  ZoomPanel.MinWidth := 50;
  ViewTabs.Position := tbpBottom;
  ViewTabs.Items.Add(SRes(@SViewCode));
  ViewTabs.Items.Add(SRes(@SViewDesign));
  ViewTabs.TabIndex := 0;
  ViewTabs.OnChange := ViewTabChange;

  Tree := TTreeView.Create(Self);
  Tree.OnNodeDblClick := TreeNodeDblClick;
  Tabs := TPageControl.Create(Self);
  Tabs.Parent := EditorArea;
  Tabs.Align := alClient;
  Tabs.OnResize := EditorAreaResized;
  { Delphi's file tabs: a close button on the one in front or under the mouse, the list of them, a mark
    on a modified one }
  Tabs.TabCloseStyle := tcsActiveOrHover;
  Tabs.ShowTabListButton := True;
  Tabs.OnBeforeTabClose := TabBeforeClose;
  Tabs.OnTabChange := EditorTabChanged;
  { the tab menu (d7studio's TabPopup): its own close items, then Pages > - the open files, the shown one checked }
  Tabs.TabMenu.AddSeparator;
  TabPagesItem := Tabs.TabMenu.AddSubmenu(SRes(@SMenuPages));
  Tabs.TabMenu.OnPopup := TabMenuPopup;
  InspectorHost := TSCPanel.Create(Self);
  Instances := TComboBox.Create(Self);
  Instances.Parent := InspectorHost;
  Instances.Align := alTop;
  Instances.OnChange := InstancesChange;
  { the property categories Delphi's inspector has (its View > and arranged by category), the rest Miscellaneous }
  for var Entry in ['Action=OnClick,OnDblClick,Action,ModalResult,Default,Cancel',
    'Layout=Left,Top,Width,Height,Align,Anchors,Constraints,AutoSize,Margins,Padding,AlignWithMargins,ClientSize,ClientWidth,ClientHeight,Bounds,OnResize',
    'Visual=Visible,Caption,Color,Font,Cursor,BorderStyle,FormStyle,Style,StyleClass,Picture,Checked,Text,WindowState,Position',
    'Input=Enabled,TabStop,TabOrder,ReadOnly,OnKeyDown,OnKeyUp,OnKeyPress,OnMouseDown,OnMouseUp,OnMouseMove,OnMouseEnter,OnMouseLeave,OnMouseWheel,OnEnter,OnExit,OnChange,OnContextPopup',
    'Help and Hints=Hint,ShowHint,HelpContext,HelpKeyword',
    'Linkage=PopupMenu,DataSource,Images,ContextMenu'] do
  begin
    var Category := Copy(Entry, 1, Pos('=', Entry) - 1);
    for var PropertyName in Copy(Entry, Pos('=', Entry) + 1, MaxInt).Split([',']) do
      SCRegisterPropertyCategory(Category, PropertyName);
  end;
  SCSetDefaultPropertyCategory('Miscellaneous');
  Inspector := TSCObjectInspector.Create(Self);
  Inspector.Parent := InspectorHost;
  Inspector.Align := alClient;
  Inspector.ShowPages := True;
  { Delphi 13's property search }
  Inspector.ShowSearch := True;
  Output := TMemo.Create(Self);
  Output.ReadOnly := True;
  Errors := TListBox.Create(Self);
  Errors.OnDblClickItem := ErrorDblClick;
  Terminal := TSCTerminal.Create(Self);
  Terminal.ShellPath := GetEnvironmentVariable('ComSpec');

  NewPanel('project', Tree, RightDock);
  NewPanel('inspector', InspectorHost, LeftDock);
  NewPanel('output', Output, BottomDock);
  NewPanel('errors', Errors, BottomDock);
  NewPanel('terminal', Terminal, BottomDock);
  SearchResults := TListBox.Create(Self);
  SearchResults.OnDblClickItem := SearchResultDblClick;
  NewPanel('search', SearchResults, BottomDock);
  Bookmarks := TListBox.Create(Self);
  Bookmarks.OnDblClickItem := BookmarkDblClick;
  NewPanel('bookmarks', Bookmarks, BottomDock);
  CallStack := TListBox.Create(Self);
  CallStack.OnDblClickItem := CallStackDblClick;
  CallStack.OnSelect := CallStackSelect;
  NewPanel('callstack', CallStack, BottomDock);
  LocalVariables := TTreeView.Create(Self);
  LocalVariables.OnNodeExpand := DebugNodeExpand;
  NewPanel('locals', LocalVariables, BottomDock);
  WatchPanel := TSCPanel.Create(Self);
  WatchTabs := TTabSet.Create(WatchPanel);
  WatchTabs.Parent := WatchPanel;
  WatchTabs.Align := alBottom;
  WatchTabs.Height := 24;
  WatchTabs.Position := tbpBottom;
  WatchTabs.Items.Add(SRes(@SWatchGroupDefault));
  WatchTabs.TabIndex := 0;
  WatchTabs.OnChange := WatchTabChange;
  Watches := TTreeView.Create(WatchPanel);
  Watches.Parent := WatchPanel;
  Watches.Align := alClient;
  Watches.OnNodeExpand := DebugNodeExpand;
  Watches.OnNodeDblClick := WatchNodeDblClick;
  NewPanel('watches', WatchPanel, BottomDock);
  WatchGroups := TStringList.Create;
  WatchExpressions := TStringList.Create;
  BreakpointConditions := TStringList.Create;
  BreakpointExtras := TStringList.Create;
  ModuleBreakpoints := TStringList.Create;
  DisabledWatches := TStringList.Create;
  ThreadNames := TStringList.Create;
  DisabledWatches.CaseSensitive := True;
  ModuleBreakpoints.CaseSensitive := False;
  DisabledBreakpoints := TStringList.Create;
  BreakpointList := TListBox.Create(Self);
  BreakpointList.OnDblClickItem := BreakpointDblClick;
  { a box per breakpoint: on or off (Delphi's breakpoint list) }
  BreakpointList.ShowCheckBoxes := True;
  BreakpointList.OnCheckClick := BreakpointCheckClick;
  NewPanel('breakpoints', BreakpointList, BottomDock);
  GitPanel := TSCPanel.Create(Self);
  var GitBar := TSCPanel.Create(GitPanel);
  GitBar.Parent := GitPanel;
  GitBar.Align := alTop;
  GitBar.Height := 32;
  var CommitButton := TSCButton.Create(GitBar);
  CommitButton.Parent := GitBar;
  CommitButton.Caption := SRes(@SGitCommit);
  CommitButton.SetBounds(4, 3, 96, 26);
  CommitButton.OnClick := GitCommitClick;
  var RefreshButton := TSCButton.Create(GitBar);
  RefreshButton.Parent := GitBar;
  RefreshButton.Caption := SRes(@SGitRefresh);
  RefreshButton.SetBounds(104, 3, 96, 26);
  RefreshButton.OnClick := GitRefreshClick;
  GitList := TListBox.Create(GitPanel);
  GitList.Parent := GitPanel;
  GitList.Align := alClient;
  GitList.ShowCheckBoxes := True;
  GitList.OnDblClickItem := GitListDblClick;
  NewPanel('changes', GitPanel, BottomDock);
  GitHistoryList := TListBox.Create(Self);
  GitHistoryList.OnDblClickItem := GitHistoryDblClick;
  NewPanel('gitHistory', GitHistoryList, BottomDock);
  SetPanelMenu('gitHistory', procedure(APopup: TSCPopupMenu)
    begin
      var At := GitHistoryList.SelectedIndex;
      APopup.AddItem(SRes(@SGitShowCommit), procedure(ASender: TObject) begin GitShowCommit(GitHistoryList.SelectedIndex); end).Enabled :=
        At >= 0;
      APopup.AddItem(SRes(@SGitCopyHash), procedure(ASender: TObject)
        begin
          if (GitHistoryList.SelectedIndex >= 0) and (GitHistoryList.SelectedIndex <= High(GitHistoryHashes)) then
            UI.Clipboard.Clipboard.AsText := GitHistoryHashes[GitHistoryList.SelectedIndex];
        end).Enabled := At >= 0;
      APopup.AddSeparator;
      var ForFile := APopup.AddItem(SRes(@SGitFileHistory), procedure(ASender: TObject)
        begin
          if Tabs.ActivePage <> nil then
            RefreshGitHistory(Tabs.ActivePage.Hint);
        end);
      ForFile.RadioItem := True;
      ForFile.Checked := GitHistoryFile <> '';
      ForFile.Enabled := Tabs.ActivePage <> nil;
      var ForAll := APopup.AddItem(SRes(@SGitAllHistory), procedure(ASender: TObject) begin RefreshGitHistory; end);
      ForAll.RadioItem := True;
      ForAll.Checked := GitHistoryFile = '';
    end);
  var PendingPanel := TSCPanel.Create(Self);
  var PendingBar := TSCPanel.Create(PendingPanel);
  PendingBar.Parent := PendingPanel;
  PendingBar.Align := alTop;
  PendingBar.Height := 32;
  var ApplyButton := TSCButton.Create(PendingBar);
  ApplyButton.Parent := PendingBar;
  ApplyButton.Caption := SRes(@SRefactorApply);
  ApplyButton.SetBounds(4, 3, 96, 26);
  ApplyButton.OnClick := PendingApplyClick;
  PendingTree := TTreeView.Create(PendingPanel);
  PendingTree.Parent := PendingPanel;
  PendingTree.Align := alClient;
  PendingTree.ShowCheckBoxes := True;
  PendingTree.OnNodeDblClick := PendingNodeDblClick;
  NewPanel('refactorings', PendingPanel, BottomDock);
  SetPanelMenu('refactorings', procedure(APopup: TSCPopupMenu)
    begin
      APopup.AddItem(SRes(@SRefactorApply), procedure(ASender: TObject) begin ApplyPendingEdits; end).Enabled :=
        Length(PendingEdits) > 0;
      APopup.AddItem(SRes(@SRefactorDiscard), procedure(ASender: TObject) begin DiscardPendingEdits; end).Enabled :=
        Length(PendingEdits) > 0;
    end);
  HelpHost := TSCPanel.Create(Self);
  NewPanel('help', HelpHost, BottomDock);
  DiagramPanel := TSCPanel.Create(Self);
  var DiagramBar := TSCPanel.Create(DiagramPanel);
  DiagramBar.Parent := DiagramPanel;
  DiagramBar.Align := alTop;
  DiagramBar.Height := 32;
  var ClassesButton := TSCButton.Create(DiagramBar);
  ClassesButton.Parent := DiagramBar;
  ClassesButton.Caption := SRes(@SDiagramClasses);
  ClassesButton.SetBounds(4, 3, 96, 26);
  ClassesButton.OnClick := procedure(ASender: TObject) begin DiagramUnits := False; RefreshModelView; end;
  var UnitsButton := TSCButton.Create(DiagramBar);
  UnitsButton.Parent := DiagramBar;
  UnitsButton.Caption := SRes(@SDiagramUnits);
  UnitsButton.SetBounds(104, 3, 96, 26);
  UnitsButton.OnClick := procedure(ASender: TObject) begin DiagramUnits := True; RefreshModelView; end;
  DiagramImage := TSCImage.Create(DiagramPanel);
  DiagramImage.Parent := DiagramPanel;
  DiagramImage.Align := alClient;
  NewPanel('modelView', DiagramPanel, BottomDock);
  DataPanel := TSCPanel.Create(Self);
  DataRows := TMemo.Create(DataPanel);
  DataRows.Parent := DataPanel;
  DataRows.Align := alBottom;
  DataRows.Height := 220;
  DataRows.ReadOnly := True;
  DataTree := TTreeView.Create(DataPanel);
  DataTree.Parent := DataPanel;
  DataTree.Align := alClient;
  DataTree.OnNodeDblClick := procedure(ANode: TTreeNode) begin if Assigned(ANode) then ShowDataRows(ANode.Hint); end;
  NewPanel('dataExplorer', DataPanel, RightDock);
  TestTree := TTreeView.Create(Self);
  TestTree.OnNodeDblClick := OpenTest;
  NewPanel('tests', TestTree, RightDock);
  TestResults := TStringList.Create;
  CoverageLines := TStringList.Create;
  CoverageLines.Sorted := True;
  { Test Explorer: Run All, Run Failed, Run Selected, Refresh }
  SetPanelMenu('tests', procedure(APopup: TSCPopupMenu)
    begin
      APopup.AddItem(SRes(@STestsRunAll), procedure(ASender: TObject) begin RunTests(''); end);
      APopup.AddItem(SRes(@STestsRunFailed), procedure(ASender: TObject)
        begin
          if FailedTestNames <> '' then
            RunTests(FailedTestNames);
        end).Enabled := FailedTestNames <> '';
      APopup.AddItem(SRes(@STestsRunSelected), procedure(ASender: TObject)
        begin
          if SelectedTestNames <> '' then
            RunTests(SelectedTestNames);
        end).Enabled := SelectedTestNames <> '';
      APopup.AddItem(SRes(@STestsDebugSelected), procedure(ASender: TObject)
        begin
          if SelectedTestNames <> '' then
            DebugTest(SelectedTestNames);
        end).Enabled := (SelectedTestNames <> '') and not DebugRunning;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@STestsCoverage), procedure(ASender: TObject) begin RunTestsCovered; end);
      APopup.AddItem(SRes(@STestsCoverageClear), procedure(ASender: TObject)
        begin
          CoverageLines.Clear;
          for var Index := 0 to Tabs.PageCount - 1 do
            Tabs.Pages[Index].Invalidate;
        end).Enabled := CoverageLines.Count > 0;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@STestsRefresh), procedure(ASender: TObject) begin RefreshTests; end);
    end);
  ToDoList := TListBox.Create(Self);
  ToDoList.OnDblClickItem := ToDoDblClick;
  NewPanel('todo', ToDoList, BottomDock);
  EventLog := TListBox.Create(Self);
  NewPanel('events', EventLog, BottomDock);
  ThreadList := TListBox.Create(Self);
  ThreadList.OnSelect := ThreadSelect;
  NewPanel('threads', ThreadList, BottomDock);
  ModuleList := TListBox.Create(Self);
  NewPanel('modules', ModuleList, BottomDock);
  LeakTree := TTreeView.Create(Self);
  LeakTree.OnNodeDblClick := LeakNodeDblClick;
  NewPanel('leaks', LeakTree, BottomDock);
  MessageInfoTree := TTreeView.Create(Self);
  NewPanel('messageInfo', MessageInfoTree, BottomDock);
  CpuList := TListBox.Create(Self);
  CpuList.Font.Name := 'Consolas';
  NewPanel('cpu', CpuList, BottomDock);
  DebugValues := TStringList.Create;
  DebugBreakpoints := TStringList.Create;
  DebugBreakpoints.CaseSensitive := False;
  DebugEvents := TThreadList.Create;
  DebugTimer := UI.Timers.TTimer.Create(Self);
  DebugTimer.Interval := 50;
  DebugTimer.OnTimer := DebugTick;
  DebugTimer.Enabled := True;
  Structure := TTreeView.Create(Self);
  Palette := TIdeToolPalette.Create(Self);
  NewPanel('structure', Structure, LeftDock);
  ClassTree := TTreeView.Create(Self);
  ClassTree.OnNodeDblClick := ClassTreeDblClick;
  NewPanel('classes', ClassTree, LeftDock);
  HierarchyTree := TTreeView.Create(Self);
  HierarchyTree.OnNodeDblClick := ClassTreeDblClick;
  NewPanel('hierarchy', HierarchyTree, BottomDock);
  { the call hierarchy's two ways: callers, callees }
  SetPanelMenu('hierarchy', procedure(APopup: TSCPopupMenu)
    begin
      if HierarchyRoutine = '' then
        Exit;
      var Callers := APopup.AddItem(SRes(@SHierarchyCallers), procedure(ASender: TObject) begin ShowCallHierarchy(HierarchyRoutine); end);
      Callers.RadioItem := True;
      Callers.Checked := not HierarchyCallees;
      var Callees := APopup.AddItem(SRes(@SHierarchyCallees),
        procedure(ASender: TObject) begin ShowCallHierarchy(HierarchyRoutine, True); end);
      Callees.RadioItem := True;
      Callees.Checked := HierarchyCallees;
    end);
  Positioner := TFormPositioner.Create(Self);
  Positioner.OnChanged := procedure(ASender: TObject)
    begin
      if Assigned(ActiveDesign) then
      begin
        ActiveDesign.Designer.Modified;
        Inspector.UpdateProperties;
      end;
    end;
  NewPanel('positioner', Positioner, RightDock);
  var FilesPanel := TSCPanel.Create(Self);
  FileFilter := TSCEdit.Create(FilesPanel);
  FileFilter.Parent := FilesPanel;
  FileFilter.Align := alTop;
  FileFilter.OnChange := FileFilterChange;
  FileTree := TTreeView.Create(FilesPanel);
  FileTree.Parent := FilesPanel;
  FileTree.Align := alClient;
  FileTree.OnNodeDblClick := FileTreeDblClick;
  NewPanel('files', FilesPanel, RightDock);
  MetricsTree := TTreeView.Create(Self);
  MetricsTree.OnNodeDblClick := ClassTreeDblClick;
  NewPanel('metrics', MetricsTree, BottomDock);
  ProfileTree := TTreeView.Create(Self);
  ProfileTree.OnNodeDblClick := ClassTreeDblClick;
  ProfileEvents := TStringList.Create;
  NewPanel('profiler', ProfileTree, BottomDock);
  SetPanelMenu('metrics', procedure(APopup: TSCPopupMenu)
    begin
      var Outside := APopup.AddItem(SRes(@SMetricsOutsideOnly), procedure(ASender: TObject)
        begin
          MetricsOutsideOnly := not MetricsOutsideOnly;
          RefreshMetrics;
        end);
      Outside.Checked := MetricsOutsideOnly;
      APopup.AddItem(SRes(@SMetricsExport), procedure(ASender: TObject) begin ExportMetrics; end).Enabled :=
        Length(MetricsRows) > 1;
    end);
  DependencyTree := TTreeView.Create(Self);
  DependencyTree.OnNodeDblClick := FileTreeDblClick;
  NewPanel('dependencies', DependencyTree, RightDock);
  NewPanel('palette', Palette, RightDock);
  Palette.OnPlace := PalettePlace;
  Palette.OnPick := PalettePick;
  Palette.OnMenu := PaletteMenu;
  Palette.OnDrop := PaletteDrop;
  Palette.OnTemplate := PaletteTemplate;
  SetListPanelMenus;
  SetPanelMenu('palette', procedure(APopup: TSCPopupMenu)
    begin
      BuildPaletteMenu(APopup);
    end);
  Inspector.OnEventDblClick := InspectorEventDblClick;
  Inspector.OnGetEditorClass := InspectorEditorClass;
  Structure.OnSelectionChange := StructureSelected;
  FillPalette;
  TemplatesFolder := ExtractFilePath(RecentFile) + 'templates';
  RepositoryFolder := ExtractFilePath(RecentFile) + 'repository';
  DefaultProjectFolder := ExtractFilePath(RecentFile) + 'defaultproject';
  AutoRecoverFolder := ExtractFilePath(RecentFile) + 'autorecover';
  { a test run starts without the user's templates (as without their options) }
  if not UI.Forms.Application.Unattended then
  begin
    LoadComponentTemplates;
    LoadTemplateLibraries;
    LoadNewMenuItems;
  end;

  { Delphi's layout: left the structure over the object inspector, the editors
    in the middle, right the projects over the tool palette, the messages below }
  LeftDock.Docking.AddFirstPanel('inspector');
  LeftDock.Docking.DockPanel('inspector', daTop, 'structure');
  LeftDock.Docking.DockPanel('structure', daCenter, 'classes');
  LeftDock.Docking.Layout.FindLeafOf('structure').Size := TDockSize.Pixel(200);
  RightDock.Docking.AddFirstPanel('project');
  RightDock.Docking.DockPanel('project', daBottom, 'palette');
  { the file explorer: a tab beside the project manager (Delphi keeps such views together) }
  RightDock.Docking.DockPanel('project', daCenter, 'files');
  RightDock.Docking.DockPanel('project', daCenter, 'dependencies');
  RightDock.Docking.DockPanel('project', daCenter, 'dataExplorer');
  RightDock.Docking.DockPanel('project', daCenter, 'tests');
  RightDock.Docking.DockPanel('palette', daCenter, 'positioner');
  { the palette stays in front (the positioner is a tab behind it) }
  RightDock.Docking.ShowPanel('palette');
  RightDock.Docking.Layout.FindLeafOf('palette').Size := TDockSize.Pixel(300);
  BottomDock.Docking.AddFirstPanel('output');
  BottomDock.Docking.DockPanel('output', daCenter, 'errors');
  BottomDock.Docking.DockPanel('output', daCenter, 'terminal');
  BottomDock.Docking.DockPanel('output', daCenter, 'search');
  BottomDock.Docking.DockPanel('output', daCenter, 'refactorings');
  BottomDock.Docking.DockPanel('output', daCenter, 'bookmarks');
  BottomDock.Docking.DockPanel('output', daCenter, 'callstack');
  BottomDock.Docking.DockPanel('output', daCenter, 'locals');
  BottomDock.Docking.DockPanel('output', daCenter, 'watches');
  BottomDock.Docking.DockPanel('output', daCenter, 'breakpoints');
  BottomDock.Docking.DockPanel('output', daCenter, 'changes');
  BottomDock.Docking.DockPanel('output', daCenter, 'gitHistory');
  BottomDock.Docking.DockPanel('output', daCenter, 'todo');
  BottomDock.Docking.DockPanel('output', daCenter, 'events');
  BottomDock.Docking.DockPanel('output', daCenter, 'threads');
  BottomDock.Docking.DockPanel('output', daCenter, 'modules');
  BottomDock.Docking.DockPanel('output', daCenter, 'leaks');
  BottomDock.Docking.DockPanel('output', daCenter, 'metrics');
  BottomDock.Docking.DockPanel('output', daCenter, 'profiler');
  BottomDock.Docking.DockPanel('output', daCenter, 'hierarchy');
  BottomDock.Docking.DockPanel('output', daCenter, 'cpu');
  BottomDock.Docking.DockPanel('output', daCenter, 'help');
  BottomDock.Docking.DockPanel('output', daCenter, 'modelView');
  LeftDock.Docking.Relayout;
  RightDock.Docking.Relayout;
  BottomDock.Docking.Relayout;
  ApplyTabLook(Self);
  ApplyLanguage;
  RegisterLanguageObserver(ApplyLanguage);
  { files dragged in from Explorer (WM_DROPFILES): onto the project manager added to the project, elsewhere opened }
  Win32.UI.Shell.DragAcceptFiles(Handle, True);
  UI.Forms.Application.OnMessage := ApplicationMessage;
end;

function TIdeShell.DiagnosticsDoc: TJsonArray;
begin
  Result := TJsonArray.Create;
  for var Diagnostic in FDiagnostics do
    Result.Add(JsonObjectOf(['file', Diagnostic.FileName, 'line', Diagnostic.Line, 'column', Diagnostic.Column,
      'severity', Diagnostic.Severity, 'message', Diagnostic.Message]));
end;

{ a menu item's click that hands AValue to AAction: made in a call of its own, so items made in a loop each keep
  their own value (a closure in the loop body would share the loop's variable - every item the last one) }
function ClickWith(const AValue: string; const AAction: TProc<string>): TMenuClickEvent;
begin
  Result := procedure(ASender: TObject) begin AAction(AValue); end;
end;

function ClickWithObject(AValue: TObject; const AAction: TProc<TObject>): TMenuClickEvent;
begin
  Result := procedure(ASender: TObject) begin AAction(AValue); end;
end;

function MenuClickOf(const AId: string): TMenuClickEvent;
begin
  Result := procedure(ASender: TObject) begin ExecuteCommand(AId); end;
end;

procedure TIdeShell.AddPluginMenuItems;
const
  MenuIds: array[0..10] of string = ('file', 'edit', 'search', 'view', 'refactor', 'project', 'run', 'component',
    'tools', 'window', 'help');
begin
  for var Index := 0 to IdePluginMenuItems.Count - 1 do
  begin
    var Command := FindCommand(IdePluginMenuItems.ValueFromIndex[Index]);
    if Command = nil then
      Continue;
    for var MenuIndex := 0 to High(MenuIds) do
      if SameText(MenuIds[MenuIndex], IdePluginMenuItems.Names[Index]) and (MenuIndex < Menu.Items.Count) then
        Menu.Items[MenuIndex].AddItem(Command.TitleText, MenuClickOf(Command.Id), Command.Shortcut);
  end;
end;

procedure TIdeShell.LoadPlugins;
begin
  IdeAddMessage := procedure(const AText: string) begin Log(AText); end;
  IdeLanguage := function: string begin Result := CurrentLangCode; end;
  IdeAddMenuItem := procedure(const AMenuId, ACommandId: string) begin BuildMenu; end;
  var Folder := ExtractFilePath(ParamStr(0)) + 'plugins';
  if not DirectoryExists(Folder) then
    Exit;
  for var Plugin in TDirectory.GetFiles(Folder, '*.dll') do
    try
      LoadIdePlugin(Plugin);
    except
      on E: Exception do
        Log(E.Message);
    end;
end;

type
  TToolButtonHolder = class(TComponent)
  public
    Action: TProc;
    procedure Click(Sender: TObject);
  end;
  TToolListHolder = class(TComponent)
  public
    List: TListBox;
    Show: TProc<Integer>;
    procedure Changed(Sender: TObject; AIndex: Integer);
  end;

procedure TToolButtonHolder.Click(Sender: TObject);
begin
  Action();
end;

procedure TToolListHolder.Changed(Sender: TObject; AIndex: Integer);
begin
  Show(AIndex);
end;

function ExternalToolTitle(AShell: TIdeShell; AIndex: Integer): TCommandText;
begin
  Result := function: string
    begin
      Result := if AIndex <= High(AShell.ExternalTools) then AShell.ExternalTools[AIndex].Title else '';
    end;
end;

function ExternalToolRun(AShell: TIdeShell; AIndex: Integer): TCommandHandler;
begin
  Result := procedure(ACall: TCommandCall) begin AShell.RunExternalTool(AIndex); end;
end;

function DesktopItemTitle(AShell: TIdeShell; AIndex: Integer): TCommandText;
begin
  Result := function: string
    begin
      var Names := AShell.SavedDesktops;
      Result := if AIndex <= High(Names) then Names[AIndex] else '';
    end;
end;

function DesktopItemRun(AShell: TIdeShell; AIndex: Integer): TCommandHandler;
begin
  Result := procedure(ACall: TCommandCall)
    begin
      var Names := AShell.SavedDesktops;
      if AIndex <= High(Names) then
        AShell.LoadDesktop(Names[AIndex]);
    end;
end;

function NewMenuItemTitle(AShell: TIdeShell; AIndex: Integer): TCommandText;
begin
  Result := function: string
    begin
      Result := if AIndex <= High(AShell.NewMenuItems) then AShell.NewMenuItems[AIndex] else '';
    end;
end;

function NewMenuItemRun(AShell: TIdeShell; AIndex: Integer): TCommandHandler;
begin
  Result := procedure(ACall: TCommandCall)
    begin
      if AIndex <= High(AShell.NewMenuItems) then
        AShell.UseRepositoryItem(AShell.NewMenuItems[AIndex]);
    end;
end;

function ToolButtonHandler(const AAction: TProc): TNotifyEvent;
begin
  var Holder := TToolButtonHolder.Create(Application);
  Holder.Action := AAction;
  Result := Holder.Click;
end;

function ToolListChangeHandler(AList: TListBox; const AShow: TProc<Integer>): TListBoxItemEvent;
begin
  var Holder := TToolListHolder.Create(AList);
  Holder.List := AList;
  Holder.Show := AShow;
  Result := Holder.Changed;
end;

{ a file's encoding as editors name it (below) }

procedure TIdeShell.RegisterBookmarkCommands(ANumber: Integer);
begin
  var Number := ANumber;
  RegisterCommand('editor.bookmark.toggle.' + IntToStr(Number),
    function: string begin Result := Format(SRes(@SMenuBookmarkN), [Number]); end,
    procedure(ACall: TCommandCall)
    begin
      if Assigned(ActiveEditor) then
      begin
        ActiveEditor.ToggleBookmarkSlot(Number);
        RefreshBookmarks;
      end;
    end, 'editor', '', '', '', Self);
  RegisterCommand('editor.bookmark.goto.' + IntToStr(Number),
    function: string begin Result := Format(SRes(@SMenuBookmarkN), [Number]); end,
    procedure(ACall: TCommandCall)
    begin
      if Assigned(ActiveEditor) then
        ActiveEditor.GoToBookmarkSlot(Number);
    end, 'editor', '', '', '', Self);
end;

{ the line ending most of the editor's lines have; AMixed: not all the same, AAny: a line ends at all }
function LineEndingOf(AEditor: TSCCodeEditor; out AMixed, AAny: Boolean): TTextEditorLineBreak;
begin
  var CRLFs := 0;
  var LFs := 0;
  var CRs := 0;
  for var Index := 0 to AEditor.Lines.Count - 1 do
  begin
    var Flags := AEditor.Lines.Flags[Index];
    if (sfLineBreakCR in Flags) and (sfLineBreakLF in Flags) then
      Inc(CRLFs)
    else if sfLineBreakLF in Flags then
      Inc(LFs)
    else if sfLineBreakCR in Flags then
      Inc(CRs);
  end;
  AAny := CRLFs + LFs + CRs > 0;
  AMixed := Ord(CRLFs > 0) + Ord(LFs > 0) + Ord(CRs > 0) > 1;
  Result := if not AAny then AEditor.Lines.LineBreak else if (LFs > CRLFs) and (LFs >= CRs) then lbLF
    else if (CRs > CRLFs) and (CRs > LFs) then lbCR else lbCRLF;
end;

function LineEndingName(ABreak: TTextEditorLineBreak): string;
begin
  Result := case ABreak of lbLF: 'LF'; lbCR: 'CR'; else 'CRLF';
end;

{ every line of the editor ending in ABreak, the new ones too }
procedure SetLineEnding(AEditor: TSCCodeEditor; ABreak: TTextEditorLineBreak);
begin
  AEditor.Lines.SetLineBreakFlags(ABreak);
  AEditor.Lines.LineBreak := ABreak;
end;

procedure TIdeShell.WriteSourceFile(const AFileName, AText: string);
begin
  TFile.WriteAllText(AFileName, if Options.NewLineEnding = 'lf' then AText.Replace(#13#10, #10) else AText, TEncoding.UTF8);
end;

procedure TIdeShell.RegisterLineEndingCommand(AIndex: Integer);
begin
  var Which: TTextEditorLineBreak := if AIndex = 1 then lbLF else lbCRLF;
  RegisterCommand('editor.lineEnding.' + LowerCase(LineEndingName(Which)),
    function: string
    begin
      var Mixed, Any: Boolean;
      var Current := if Assigned(ActiveEditor) then LineEndingOf(ActiveEditor, Mixed, Any) else lbCR;
      Result := (if Assigned(ActiveEditor) and not Mixed and (Current = Which) then #$2713 + ' ' else '') + LineEndingName(Which);
    end,
    procedure(ACall: TCommandCall)
    begin
      if ActiveEditor = nil then
        Exit;
      SetLineEnding(ActiveEditor, Which);
      ActiveEditor.Modified := True;
      UpdateStatus(nil);
    end, 'editor', '', '', '', Self);
end;

procedure TIdeShell.RegisterEncodingCommand(AIndex: Integer);
begin
  var Which := AIndex;
  var Key: string := case Which of 0: 'utf8'; 1: 'utf8bom'; 2: 'utf16le'; 3: 'utf16be'; else 'ansi';
  var Shown: string := case Which of 0: 'UTF-8'; 1: 'UTF-8 BOM'; 2: 'UTF-16 LE'; 3: 'UTF-16 BE'; else 'ANSI';
  RegisterCommand('editor.encoding.' + Key,
    function: string
    begin
      var Wanted := Shown;
      var Current := if Assigned(ActiveEditor) then EncodingName(ActiveEditor.Lines.Encoding) else '';
      Result := (if (Current = Wanted) or ((Which = 4) and Current.StartsWith('ANSI')) then #$2713 + ' ' else '') + Wanted;
    end,
    procedure(ACall: TCommandCall)
    begin
      if ActiveEditor = nil then
        Exit;
      ActiveEditor.Lines.Encoding := EncodingOfIndex(Which);
      ActiveEditor.Modified := True;
      UpdateStatus(nil);
    end, 'editor', '', '', '', Self);
  RegisterCommand('editor.reopen.' + Key, function: string begin Result := Shown; end,
    procedure(ACall: TCommandCall)
    begin
      if Assigned(ActiveEditor) and Assigned(Tabs.ActivePage) then
        ReopenWithEncoding(ActiveEditor, Tabs.ActivePage.Hint, Which);
    end, 'editor', '', '', '', Self);
end;

function TIdeShell.EncodingOfIndex(AIndex: Integer): TEncoding;
begin
  Result := case AIndex of
    0: TEncoding.GetEncoding(65001);
    1: TEncoding.UTF8;
    2: TEncoding.Unicode;
    3: TEncoding.BigEndianUnicode;
    { Windows' ANSI code page (TEncoding.ANSI is the RTL's own default: UTF-8) }
    else TEncoding.GetEncoding(Winapi.Windows.GetACP);
end;

function TIdeShell.ReopenWithEncoding(AEditor: TSCCodeEditor; const AFileName: string; AIndex: Integer): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not FileExists(AFileName) then
    Exit;
  if AEditor.Modified then
  begin
    Log(Format(SRes(@SReopenModified), [ExtractFileName(AFileName)]));
    Exit;
  end;
  var Encoding := EncodingOfIndex(AIndex);
  AEditor.LoadFromFile(AFileName, Encoding);
  AEditor.Lines.Encoding := Encoding;
  AEditor.Modified := False;
  UpdateStatus(nil);
  Result := True;
end;

{ the window in front: the IDE's ('main'), else the control whose window it is (an SC control's message or popup
  window: its class), else '' - another program's }
function ForegroundOwner: string;
begin
  var Front := GetForegroundWindow;
  if Front = UI.Forms.Application.MainForm.Handle then
    Exit('main');
  var Process: DWORD := 0;
  GetWindowThreadProcessId(Front, @Process);
  if Process <> GetCurrentProcessId then
    Exit('');
  var Name: array[0..63] of WideChar;
  GetClassNameW(Front, @Name[0], Length(Name));
  Result := string(PWideChar(@Name[0]));
  if Result = 'SC.ControlMessageWindow' then
  begin
    var Owner := TObject(GetWindowLongPtrW(Front, GWLP_USERDATA));
    if Owner is UI.Controls.TControl then
      Result := Result + ' of ' + Owner.ClassName + ' ' + UI.Controls.TControl(Owner).Name;
  end;
end;

procedure RegisterIdeMcpTools; forward;

procedure TIdeShell.RegisterApiCommands;
begin
  RegisterCommand('ide.state', function: string begin Result := 'IDE state'; end,
    procedure(ACall: TCommandCall)
    begin
      var Files := TJsonArray.Create;
      for var Index := 0 to Tabs.PageCount - 1 do
        Files.Add(Tabs.Pages[Index].Hint);
      for var Open in Designs do
        Files.Add(Open.FileName);
      var Active := if Assigned(Tabs.ActivePage) then Tabs.ActivePage.Hint else '';
      { the control with the keyboard focus (its class and name): where typing goes }
      var Focused := UI.Controls.TWinControl(Self).FocusedControl;
      ACall.ResultDoc := JsonObjectOf(['folder', FFolder, 'files', Files, 'active', Active, 'language', CurrentLangCode,
        'lastBuildOk', LastBuildOk, 'focused', if Assigned(Focused) then string(Focused.ClassName) + ' ' + Focused.Name
        else '', 'focusedText', if Focused is SCEdit.TCustomEdit then SCEdit.TCustomEdit(Focused).Text else '',
        'foreground', ForegroundOwner]);
    end, 'ide', '', '', '', Self);
  RegisterCommand('ide.openFolder', function: string begin Result := 'Open folder'; end,
    procedure(ACall: TCommandCall) begin OpenFolder(ACall.ArgText('path')); end, 'ide', '', '',
    '{"type":"object","properties":{"path":{"type":"string"}},"required":["path"]}', Self);
  RegisterCommand('ide.openFile', function: string begin Result := 'Open file'; end,
    procedure(ACall: TCommandCall)
    begin
      var Path := ACall.ArgText('path');
      if not FileExists(Path) then
        raise Exception.CreateFmt('no file %s', [Path]);
      OpenFile(Path);
    end, 'ide', '', '', '{"type":"object","properties":{"path":{"type":"string"}},"required":["path"]}', Self);
  RegisterCommand('editor.text', function: string begin Result := 'Editor text'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := ActiveEditor;
      if ACall.HasArg('path') then
        Editor := OpenFile(ACall.ArgText('path'));
      if Editor = nil then
        raise Exception.Create('no editor open');
      ACall.ResultDoc := JsonObjectOf(['path', Tabs.ActivePage.Hint, 'text', Editor.Text, 'modified', Editor.Modified,
        'line', Editor.TextPosition.Line + 1, 'column', Editor.TextPosition.Char]);
    end, 'editor', '', '', '{"type":"object","properties":{"path":{"type":"string"}}}', Self);
  RegisterCommand('editor.setText', function: string begin Result := 'Set editor text'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := ActiveEditor;
      if ACall.HasArg('path') then
        Editor := OpenFile(ACall.ArgText('path'));
      if Editor = nil then
        raise Exception.Create('no editor open');
      Editor.Text := ACall.ArgText('text');
      { as typing: not saved (Autorecover keeps it), Error Insight checks it after the pause }
      Editor.Modified := True;
      EditorChanged(Editor);
    end, 'editor', '', '', '{"type":"object","properties":{"path":{"type":"string"},"text":{"type":"string"}},"required":["text"]}', Self);
  { the debugger through the open API (as F5 / F9 do it) }
  RegisterCommand('debug.toggleBreakpoint', function: string begin Result := 'Toggle a breakpoint'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := OpenFile(ACall.ArgText('path', ''));
      if Editor = nil then
        raise Exception.Create('no such file');
      Editor.TextPosition := GetPosition(1, ACall.ArgInt('line', 1) - 1);
      ToggleBreakpoint;
      var Condition := ACall.ArgText('condition', '');
      if Condition <> '' then
      begin
        var Key := LowerCase(Tabs.ActivePage.Hint) + '|' + IntToStr(ACall.ArgInt('line', 1));
        if DebugBreakpoints.IndexOf(Key) >= 0 then
        begin
          BreakpointConditions.Values[Key] := Condition;
          DebugSend(BreakpointCommand(Key));
          RefreshBreakpointList;
        end;
      end;
    end, 'debug', '', '', '{"type":"object","properties":{"path":{"type":"string"},"line":{"type":"integer"},"condition":{"type":"string"}},"required":["path","line"]}', Self);
  { Tools > Options at a page (0 Form Designer .. 9 Object Inspector, the tree's order) }
  RegisterCommand('project.optionsPage', function: string begin Result := SRes(@SCmdProjectOptions); end,
    procedure(ACall: TCommandCall)
    begin
      if FFolder <> '' then
        ProjectOptionsDialogFor(FFolder, SRes(@SProjectOptionsFor, [ExtractFileName(ExcludeTrailingPathDelimiter(FFolder))]),
          ACall.ArgInt('page', 0));
    end, 'project', '', '', '{"type":"object","properties":{"page":{"type":"integer"}},"required":["page"]}', Self);
  RegisterCommand('ide.optionsPage', function: string begin Result := SRes(@SCmdToolsOptions); end,
    procedure(ACall: TCommandCall) begin OptionsDialog(ACall.ArgInt('page', 0)); end, 'ide', '', '',
    '{"type":"object","properties":{"page":{"type":"integer"}},"required":["page"]}', Self);
  { a stopped program's string list in the TStrings visualizer (the locals' and watches' menu item) }
  RegisterCommand('debug.visualize', function: string begin Result := SRes(@SStringsVisualizer); end,
    procedure(ACall: TCommandCall)
    begin
      var Strings: TArray<string>;
      if not DebugStrings(ACall.ArgText('expression'), Strings) then
        raise Exception.Create('not a string list, or no program stopped');
      ShowStringsVisualizer(ACall.ArgText('expression'));
    end, 'debug', '', '', '{"type":"object","properties":{"expression":{"type":"string"}},"required":["expression"]}', Self);
  { one registration per slot (a closure in the loop would share one variable: every command the last slot) }
  for var Slot := 0 to 9 do
    RegisterBookmarkCommands(Slot);
  RegisterCommand('editor.addToDo', function: string begin Result := SRes(@SMenuAddToDo); end,
    procedure(ACall: TCommandCall)
    begin
      var Text := ACall.ArgText('text', '');
      if (Text = '') and not SCInputQuery(PlainCaption(SRes(@SMenuAddToDo)), SRes(@SPromptToDo), Text) then
        Exit;
      AddToDo(Text);
    end, 'editor', '', '', '{"type":"object","properties":{"text":{"type":"string"}}}', Self);
  RegisterCommand('git.blameLine', function: string begin Result := SRes(@SGitBlame); end,
    procedure(ACall: TCommandCall)
    begin
      if (ActiveEditor = nil) or (Tabs.ActivePage = nil) then
        Exit;
      var Said := GitBlameLine(Tabs.ActivePage.Hint, ActiveEditor.TextPosition.Line + 1);
      ACall.Result := Said;
      if Said <> '' then
        Log(Said);
    end, 'git', '', '', '', Self);
  { the file's encoding (the editor writes it so when saved): UTF-8, UTF-8 with BOM, UTF-16 LE/BE, ANSI }
  for var EncodingIndex := 0 to 4 do
    RegisterEncodingCommand(EncodingIndex);
  for var LineEndingIndex := 0 to 1 do
    RegisterLineEndingCommand(LineEndingIndex);
  RegisterCommand('editor.foldAll', function: string begin Result := SRes(@SMenuFoldAll); end,
    procedure(ACall: TCommandCall)
    begin
      if Assigned(ActiveEditor) then
        ActiveEditor.FoldAll;
    end, 'editor', '', '', '', Self);
  RegisterCommand('editor.foldCurrent', function: string begin Result := SRes(@SMenuFoldCurrent); end,
    procedure(ACall: TCommandCall) begin FoldCommand('current'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.unfoldCurrent', function: string begin Result := SRes(@SMenuUnfoldCurrent); end,
    procedure(ACall: TCommandCall) begin FoldCommand('uncurrent'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.foldMethods', function: string begin Result := SRes(@SMenuFoldMethods); end,
    procedure(ACall: TCommandCall) begin FoldCommand('methods'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.foldTypes', function: string begin Result := SRes(@SMenuFoldTypes); end,
    procedure(ACall: TCommandCall) begin FoldCommand('types'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.foldRegions', function: string begin Result := SRes(@SMenuFoldRegions); end,
    procedure(ACall: TCommandCall) begin FoldCommand('regions'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.toggleFold', function: string begin Result := SRes(@SMenuToggleFold); end,
    procedure(ACall: TCommandCall) begin FoldCommand('toggle'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.foldUnit', function: string begin Result := SRes(@SMenuFoldUnit); end,
    procedure(ACall: TCommandCall) begin FoldCommand('unit'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.foldNested', function: string begin Result := SRes(@SMenuFoldNested); end,
    procedure(ACall: TCommandCall) begin FoldCommand('nested'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.openFileAtCursor', function: string begin Result := SRes(@SOpenFileAtCursor); end,
    procedure(ACall: TCommandCall) begin ACall.Result := OpenFileAtCursor; end, 'editor', 'Ctrl+Enter', '', '', Self);
  RegisterCommand('run.testAtCursor', function: string begin Result := SRes(@SRunTestAtCursor); end,
    procedure(ACall: TCommandCall)
    begin
      var Test := TestAtCaret(ActiveEditor);
      ACall.Result := Test;
      if Test <> '' then
      begin
        ShowDockPanel('tests');
        RunTests(Test);
      end;
    end, 'run', '', '', '', Self);
  RegisterCommand('run.debugTestAtCursor', function: string begin Result := SRes(@SDebugTestAtCursor); end,
    procedure(ACall: TCommandCall)
    begin
      var Test := TestAtCaret(ActiveEditor);
      ACall.Result := Test;
      if Test <> '' then
        DebugTest(Test);
    end, 'run', '', '', '', Self);
  RegisterCommand('editor.toggleCase', function: string begin Result := SRes(@SToggleCase); end,
    procedure(ACall: TCommandCall) begin ToggleCaseCommand; end, 'editor', '', '', '', Self);
  RegisterCommand('file.new.testProject', function: string begin Result := SRes(@SNewTestProject); end,
    procedure(ACall: TCommandCall)
    begin
      if FFolder = '' then
        Exit;
      var Folder := NewTestProjectIn(ExtractFileDir(FFolder), FFolder);
      AddProjectToGroup(Folder);
      OpenFile(TPath.Combine(Folder, ExtractFileName(Folder) + '.dpr'));
    end, 'file', '', '', '', Self);
  RegisterCommand('file.new.testCase', function: string begin Result := SRes(@SNewTestCase); end,
    procedure(ACall: TCommandCall)
    begin
      if (ActiveEditor = nil) or (Tabs.ActivePage = nil) or (FFolder = '') then
        Exit;
      var UnitFile := Tabs.ActivePage.Hint;
      var Folder := TestProjectFolder;
      if Folder = '' then
      begin
        Folder := NewTestProjectIn(ExtractFileDir(FFolder), FFolder);
        AddProjectToGroup(Folder);
      end;
      var Made := NewTestCase(UnitFile, Folder);
      if Made <> '' then
        OpenFile(Made);
    end, 'file', '', '', '', Self);
  RegisterCommand('editor.joinLines', function: string begin Result := SRes(@SEditJoinLines); end,
    procedure(ACall: TCommandCall) begin LinesCommand('join'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.sortLines', function: string begin Result := SRes(@SEditSortLines); end,
    procedure(ACall: TCommandCall) begin LinesCommand('sort'); end, 'editor', '', '', '', Self);
  RegisterCommand('editor.unfoldAll', function: string begin Result := SRes(@SMenuUnfoldAll); end,
    procedure(ACall: TCommandCall)
    begin
      if Assigned(ActiveEditor) then
        ActiveEditor.UnfoldAll;
    end, 'editor', '', '', '', Self);
  RegisterCommand('debug.evaluate', function: string begin Result := 'Evaluate an expression in the paused program'; end,
    procedure(ACall: TCommandCall)
    begin
      ACall.ResultDoc := JsonObjectOf(['value', DebugEvaluate(ACall.ArgText('expr', ''))]);
    end, 'debug', '', '', '{"type":"object","properties":{"expr":{"type":"string"}},"required":["expr"]}', Self);
  RegisterCommand('ide.desktop', function: string begin Result := 'The docks'' layout (SC layout JSON), or set it'; end,
    procedure(ACall: TCommandCall)
    begin
      if ACall.ArgText('layout', '') <> '' then
        ApplyDesktop(ACall.ArgText('layout', ''));
      ACall.Result := DesktopText;
    end, 'ide', '', '', '{"type":"object","properties":{"layout":{"type":"string"}}}', Self);
  { the editing aids without a menu of their own: in IDE Insight (Ctrl+.) by name }
  { the configured external tools: one command each (IDE Insight and the Tools menu run them) }
  for var Number := 1 to 20 do
    RegisterCommand('tools.external.' + IntToStr(Number), ExternalToolTitle(Self, Number - 1), ExternalToolRun(Self, Number - 1),
      'tools', '', '', '', Self);
  { the saved desktops in View > Desktops }
  for var Number := 1 to 20 do
    RegisterCommand('view.desktops.item.' + IntToStr(Number), DesktopItemTitle(Self, Number - 1), DesktopItemRun(Self, Number - 1),
      'view', '', '', '', Self);
  { the repository items put into File > New (Customize) }
  for var Number := 1 to 20 do
    RegisterCommand('file.new.item.' + IntToStr(Number), NewMenuItemTitle(Self, Number - 1), NewMenuItemRun(Self, Number - 1),
      'file', '', '', '', Self);
  RegisterCommand('edit.quickFix', function: string begin Result := SRes(@SQuickFix); end,
    procedure(ACall: TCommandCall) begin QuickFixCommand; end, 'edit', 'Alt+Enter', '', '', Self);
  RegisterCommand('edit.macro.record', function: string begin Result := SRes(@SMacroRecord); end,
    procedure(ACall: TCommandCall)
    begin
      { the editor's own recorder (TSCCodeEditor: Shift+Ctrl+R / Shift+Ctrl+P there too) }
      if Assigned(ActiveEditor) then
        ActiveEditor.MacroRecordToggle;
    end, 'edit', '', '', '', Self);
  RegisterCommand('edit.macro.play', function: string begin Result := SRes(@SMacroPlay); end,
    procedure(ACall: TCommandCall)
    begin
      if Assigned(ActiveEditor) and not ActiveEditor.MacroIsEmpty then
        ActiveEditor.MacroPlay;
    end, 'edit', '', '', '', Self);
  { Expand Selection, Shrink Selection (d7studio's keys) }
  RegisterCommand('edit.expandSelection', function: string begin Result := SRes(@SExpandSelection); end,
    procedure(ACall: TCommandCall) begin ExpandSelection(ActiveEditor); end, 'edit', 'Shift+Alt+=', '', '', Self);
  RegisterCommand('edit.shrinkSelection', function: string begin Result := SRes(@SShrinkSelection); end,
    procedure(ACall: TCommandCall) begin ShrinkSelection(ActiveEditor); end, 'edit', 'Shift+Alt+-', '', '', Self);
  { several carets (Edit > Selection): the next place of the selected text, all of them, a caret above or below }
  RegisterCommand('edit.selectNextOccurrence', function: string begin Result := SRes(@SSelectNextOccurrence); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveEditor) then ActiveEditor.SelectNextOccurrence; end, 'edit',
    'Shift+Alt+.', '', '', Self);
  RegisterCommand('edit.selectAllOccurrences', function: string begin Result := SRes(@SSelectAllOccurrences); end,
    procedure(ACall: TCommandCall)
    begin
      if Assigned(ActiveEditor) then
      begin
        { from no selection: the word first, then all its places }
        if not ActiveEditor.SelectionAvailable and (ActiveEditor.MultiCaretCount = 0) then
          ActiveEditor.SelectNextOccurrence;
        ActiveEditor.SelectNextOccurrence(True);
      end;
    end, 'edit', 'Shift+Alt+;', '', '', Self);
  RegisterCommand('edit.addCaretAbove', function: string begin Result := SRes(@SAddCaretAbove); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveEditor) then ActiveEditor.AddCaretVertically(False); end, 'edit',
    'Ctrl+Alt+Up', '', '', Self);
  RegisterCommand('edit.addCaretBelow', function: string begin Result := SRes(@SAddCaretBelow); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveEditor) then ActiveEditor.AddCaretVertically(True); end, 'edit',
    'Ctrl+Alt+Down', '', '', Self);
  RegisterCommand('edit.duplicateLine', function: string begin Result := SRes(@SDuplicateLine); end,
    procedure(ACall: TCommandCall) begin DuplicateLine(ActiveEditor); end, 'edit', 'Shift+Alt+D', '', '', Self);
  RegisterCommand('edit.surround.begin', function: string begin Result := SRes(@SSurroundWith) + ' begin..end'; end,
    procedure(ACall: TCommandCall) begin SurroundWith(ActiveEditor, 'begin'); end, 'edit', '', '', '', Self);
  RegisterCommand('edit.surround.tryFinally', function: string begin Result := SRes(@SSurroundWith) + ' try..finally'; end,
    procedure(ACall: TCommandCall) begin SurroundWith(ActiveEditor, 'finally'); end, 'edit', '', '', '', Self);
  RegisterCommand('edit.surround.tryExcept', function: string begin Result := SRes(@SSurroundWith) + ' try..except'; end,
    procedure(ACall: TCommandCall) begin SurroundWith(ActiveEditor, 'except'); end, 'edit', '', '', '', Self);
  RegisterCommand('edit.surround.if', function: string begin Result := SRes(@SSurroundWith) + ' if..then'; end,
    procedure(ACall: TCommandCall) begin SurroundWith(ActiveEditor, 'if'); end, 'edit', '', '', '', Self);
  RegisterCommand('edit.surround.for', function: string begin Result := SRes(@SSurroundWith) + ' for'; end,
    procedure(ACall: TCommandCall) begin SurroundWith(ActiveEditor, 'for'); end, 'edit', '', '', '', Self);
  RegisterCommand('edit.surround.while', function: string begin Result := SRes(@SSurroundWith) + ' while'; end,
    procedure(ACall: TCommandCall) begin SurroundWith(ActiveEditor, 'while'); end, 'edit', '', '', '', Self);
  RegisterCommand('git.status', function: string begin Result := 'The project''s git branch and changed files'; end,
    procedure(ACall: TCommandCall)
    begin
      GitRefresh;
      var Files := TJsonArray.Create;
      for var Index := 0 to High(GitPaths) do
        Files.Add(JsonObjectOf(['path', GitPaths[Index], 'code', GitCodes[Index]]));
      ACall.ResultDoc := JsonObjectOf(['branch', GitBranch, 'root', GitRoot, 'files', Files]);
    end, 'git', '', '', '', Self);
  RegisterCommand('git.commit', function: string begin Result := 'Commit the checked changed files'; end,
    procedure(ACall: TCommandCall)
    begin
      GitRefresh;
      if not GitCommit(ACall.ArgText('message', '')) then
        raise Exception.Create('nothing committed');
    end, 'git', '', '', '{"type":"object","properties":{"message":{"type":"string"}},"required":["message"]}', Self);
  RegisterCommand('debug.setValue', function: string begin Result := 'Change a variable in the paused program'; end,
    procedure(ACall: TCommandCall)
    begin
      ACall.ResultDoc := JsonObjectOf(['value', DebugAssign(ACall.ArgText('expr', ''), ACall.ArgText('value', ''))]);
    end, 'debug', '', '', '{"type":"object","properties":{"expr":{"type":"string"},"value":{"type":"string"}},"required":["expr","value"]}', Self);
  RegisterCommand('debug.addWatch', function: string begin Result := 'Add a watch'; end,
    procedure(ACall: TCommandCall)
    begin
      AddWatch(ACall.ArgText('expr', ''));
    end, 'debug', '', '', '{"type":"object","properties":{"expr":{"type":"string"}},"required":["expr"]}', Self);
  RegisterCommand('debug.state', function: string begin Result := 'Debugger state'; end,
    procedure(ACall: TCommandCall)
    begin
      var Points := TJsonArray.Create;
      for var Key in DebugBreakpoints do
        Points.Add(Key);
      var LocalLines := TJsonArray.Create;
      for var Index := 0 to LocalVariables.RootNodes.Count - 1 do
        LocalLines.Add(LocalVariables.RootNodes[Index].Text);
      var WatchLines := TJsonArray.Create;
      for var Index := 0 to Watches.RootNodes.Count - 1 do
        WatchLines.Add(Watches.RootNodes[Index].Text);
      ACall.ResultDoc := JsonObjectOf(['running', DebugRunning, 'paused', DebugPaused, 'file', ExecutionFile, 'line', ExecutionLine,
        'breakpoints', Points, 'locals', LocalLines, 'watches', WatchLines]);
    end, 'debug', '', '', '', Self);
  RegisterCommand('ide.build', function: string begin Result := 'Build and report'; end,
    procedure(ACall: TCommandCall)
    begin
      SaveAll;
      BuildProject;
      ACall.ResultDoc := JsonObjectOf(['ok', LastBuildOk, 'diagnostics', DiagnosticsDoc]);
    end, 'project', '', '', '', Self);
  { the design in front (or the last one): its components, the selection, adding, a property, its text }
  RegisterCommand('designer.state', function: string begin Result := 'Designer state'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := if Assigned(ActiveDesign) then ActiveDesign else LastDesign;
      if Design = nil then
        raise Exception.Create('no form is open in the designer');
      var Components := TJsonArray.Create;
      for var Index := 0 to Design.Surface.ComponentCount - 1 do
      begin
        var Component := Design.Surface.Components[Index];
        Components.Add(JsonObjectOf(['name', Component.Name, 'class', string(Component.ClassName),
          'inherited', Design.Designer.IsInherited(Component)]));
      end;
      ACall.ResultDoc := JsonObjectOf(['file', Design.FileName, 'class', Design.Designed.FormClassName, 'caption', Design.Surface.Caption,
        'width', Design.Surface.Width, 'height', Design.Surface.Height, 'components', Components,
        'selected', if Assigned(Design.Designer.Selected) then Design.Designer.ComponentOf(Design.Designer.Selected).Name else '',
        'modified', Design.Modified]);
    end, 'designer', '', '', '', Self);
  { a property row's value cell on the screen (pixels), scrolled into view: where a test clicks and types }
  { a project tree row's place on the screen (real input: the click on it), by its text }
  RegisterCommand('project.nodeRect', function: string begin Result := 'Project tree row'; end,
    procedure(ACall: TCommandCall)
    begin
      var Access := TTreeAccess(Tree);
      var Wanted := ACall.ArgText('name');
      var Nodes := Access.GetDisplayNodes;
      for var Index := 0 to Nodes.Count - 1 do
        if SameText(Nodes[Index].Text, Wanted) then
        begin
          var Row := Access.NodeRowRect(Index);
          var Scale := UI.Controls.TControl(Tree).WindowControl.Scale;
          var TopLeft := UI.Controls.TControl(Tree).PixelsToScreen(Point(Round(Row.Left * Scale), Round(Row.Top * Scale)));
          ACall.ResultDoc := JsonObjectOf(['x', TopLeft.X, 'y', TopLeft.Y, 'width', Round(Row.Width * Scale),
            'height', Round(Row.Height * Scale), 'selected', Tree.SelectedNode = Nodes[Index]]);
          Exit;
        end;
      raise Exception.CreateFmt('no row %s in the project tree', [Wanted]);
    end, 'view', '', '', '{"type":"object","properties":{"name":{"type":"string"}},"required":["name"]}', Self);
  RegisterCommand('inspector.valueRect', function: string begin Result := 'Inspector value cell'; end,
    procedure(ACall: TCommandCall)
    begin
      var Access := TInspectorAccess(Inspector);
      var Wanted := ACall.ArgText('name');
      for var Index := 0 to Access.VisibleItems.Count - 1 do
        if SameText(Access.VisibleItems[Index].Caption, Wanted) then
        begin
          Access.EnsureVisible(Index);
          var Cell := Access.ValueRect(Index);
          var Scale := UI.Controls.TControl(Inspector).WindowControl.Scale;
          var TopLeft := UI.Controls.TControl(Inspector).PixelsToScreen(Point(Round(Cell.Left * Scale),
            Round(Cell.Top * Scale)));
          ACall.ResultDoc := JsonObjectOf(['x', TopLeft.X, 'y', TopLeft.Y, 'width', Round(Cell.Width * Scale),
            'height', Round(Cell.Height * Scale)]);
          Exit;
        end;
      raise Exception.CreateFmt('no property %s in the inspector', [Wanted]);
    end, 'designer', '', '', '{"type":"object","properties":{"name":{"type":"string"}},"required":["name"]}', Self);
  RegisterCommand('designer.select', function: string begin Result := 'Select a component'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := if Assigned(ActiveDesign) then ActiveDesign else LastDesign;
      if Design = nil then
        raise Exception.Create('no form is open in the designer');
      var Component := Design.Surface.FindComponent(ACall.ArgText('name'));
      if not (Component is UI.Controls.TControl) then
        raise Exception.CreateFmt('no control %s', [ACall.ArgText('name')]);
      Design.Designer.Select(UI.Controls.TControl(Component));
    end, 'designer', '', '', '{"type":"object","properties":{"name":{"type":"string"}},"required":["name"]}', Self);
  RegisterCommand('designer.add', function: string begin Result := 'Add a component'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := if Assigned(ActiveDesign) then ActiveDesign else LastDesign;
      if Design = nil then
        raise Exception.Create('no form is open in the designer');
      var ComponentClass := GetClass(ACall.ArgText('class'));
      if not Assigned(ComponentClass) or not ComponentClass.InheritsFrom(TComponent) then
        raise Exception.CreateFmt('no component class %s', [ACall.ArgText('class')]);
      if ComponentClass.InheritsFrom(UI.Controls.TControl) then
        ACall.Result := Design.Designer.AddControl(UI.Controls.TControlClass(ComponentClass), nil, ACall.ArgInt('x', 16),
          ACall.ArgInt('y', 16)).Name
      else
        { a non-visual one: its tile there }
        ACall.Result := Design.Designer.AddComponent(TComponentClass(ComponentClass), ACall.ArgInt('x', 16), ACall.ArgInt('y', 16)).Name;
    end, 'designer', '', '', '{"type":"object","properties":{"class":{"type":"string"},"x":{"type":"integer"},"y":{"type":"integer"}},"required":["class"]}', Self);
  RegisterCommand('designer.setProperty', function: string begin Result := 'Set a property'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := if Assigned(ActiveDesign) then ActiveDesign else LastDesign;
      if Design = nil then
        raise Exception.Create('no form is open in the designer');
      var Target: TComponent := Design.Surface;
      if ACall.ArgText('component') <> '' then
        Target := Design.Surface.FindComponent(ACall.ArgText('component'));
      if Target = nil then
        raise Exception.CreateFmt('no component %s', [ACall.ArgText('component')]);
      { text in, the property's own type out (TypInfo: numbers, enumerations, sets, text) }
      SetPropValue(Target, ACall.ArgText('property'), ACall.ArgText('value'));
      Design.Designer.Modified;
    end, 'designer', '', '', '{"type":"object","properties":{"component":{"type":"string"},"property":{"type":"string"},"value":{"type":"string"}},"required":["property","value"]}', Self);
  RegisterCommand('designer.formText', function: string begin Result := 'Form file text'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := if Assigned(ActiveDesign) then ActiveDesign else LastDesign;
      if Design = nil then
        raise Exception.Create('no form is open in the designer');
      ACall.Result := Design.Designer.Save;
    end, 'designer', '', '', '', Self);
  RegisterCommand('window.nextTab', function: string begin Result := 'Next Tab'; end,
    procedure(ACall: TCommandCall) begin Tabs.SelectNextPage(True); end, 'window', 'Ctrl+Tab', '', '', Self);
  RegisterCommand('window.previousTab', function: string begin Result := 'Previous Tab'; end,
    procedure(ACall: TCommandCall) begin Tabs.SelectNextPage(False); end, 'window', 'Shift+Ctrl+Tab', '', '', Self);
  RegisterCommand('welcome.customize', function: string begin Result := 'Customize Welcome Page'; end,
    procedure(ACall: TCommandCall) begin CustomizeWelcome; end, 'view', '', '', '', Self);
  RegisterCommand('welcome.reload', function: string begin Result := 'Reload Welcome Page'; end,
    procedure(ACall: TCommandCall) begin FillWelcome; end, 'view', '', '', '', Self);
  RegisterCommand('designer.revertToInherited', function: string begin Result := SRes(@SRevertToInherited); end,
    procedure(ACall: TCommandCall) begin RevertToInherited; end, 'designer', '', '', '', Self);
  RegisterCommand('designer.hideNonVisual', function: string begin Result := SRes(@SHideNonVisual); end,
    procedure(ACall: TCommandCall)
    begin
      Options.ShowNonVisual := not Options.ShowNonVisual;
      SaveOptions;
      ApplyOptions;
    end, 'designer', '', '', '', Self);
  RegisterCommand('designer.viewAsText', function: string begin Result := SRes(@SViewAsText); end,
    procedure(ACall: TCommandCall) begin ToggleFormText; end, 'designer', 'Alt+F12', '', '', Self);
  { Delphi's Align tool bar: the selection's edges, centers, spacing, centered in the form }
  RegisterCommand('designer.align.lefts', function: string begin Result := SRes(@SAlignBarLefts); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daLefts); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.centers', function: string begin Result := SRes(@SAlignBarCenters); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daCenters); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.centerAcross', function: string begin Result := SRes(@SAlignBarCenterAcross); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daCenterInWindowAcross); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.spaceAcross', function: string begin Result := SRes(@SAlignBarSpaceAcross); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daSpaceAcross); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.rights', function: string begin Result := SRes(@SAlignBarRights); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daRights); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.tops', function: string begin Result := SRes(@SAlignBarTops); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daTops); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.middles', function: string begin Result := SRes(@SAlignBarMiddles); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daMiddles); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.centerDown', function: string begin Result := SRes(@SAlignBarCenterDown); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daCenterInWindowDown); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.spaceDown', function: string begin Result := SRes(@SAlignBarSpaceDown); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daSpaceDown); end,
    'designer', '', '', '', Self);
  RegisterCommand('designer.align.bottoms', function: string begin Result := SRes(@SAlignBarBottoms); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelection(daBottoms); end,
    'designer', '', '', '', Self);
  RegisterCommand('editor.parameterHint', function: string begin Result := SRes(@SParameterHint); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveEditor) then ShowParameterHint(ActiveEditor); end, 'editor',
    'Shift+Ctrl+Space', '', '', Self);
  RegisterCommand('editor.toggleDeclaration', function: string begin Result := SRes(@SToggleDeclaration); end,
    procedure(ACall: TCommandCall) begin ToggleDeclarationCommand; end, 'editor', 'Shift+Ctrl+Up', '', '', Self);
  RegisterCommand('editor.toggleDeclarationDown', function: string begin Result := SRes(@SToggleDeclaration); end,
    procedure(ACall: TCommandCall) begin ToggleDeclarationCommand; end, 'editor', 'Shift+Ctrl+Down', '', '', Self);
  RegisterCommand('editor.completeClass', function: string begin Result := SRes(@SCompleteClass); end,
    procedure(ACall: TCommandCall) begin if Assigned(ActiveEditor) then CompleteClass(ActiveEditor); end, 'editor', 'Shift+Ctrl+C', '', '', Self);
  RegisterCommand('editor.findSymbol', function: string begin Result := PlainCaption(SRes(@SCmdSearchFindSymbol)); end,
    procedure(ACall: TCommandCall) begin FindSymbolCommand; end, 'editor', 'Ctrl+T', '', '', Self);
  RegisterCommand('editor.back', function: string begin Result := SRes(@SNavigateBack); end,
    procedure(ACall: TCommandCall) begin NavigateHistory(-1); end, 'editor', 'Alt+Left', '', '', Self);
  RegisterCommand('editor.forward', function: string begin Result := SRes(@SNavigateForward); end,
    procedure(ACall: TCommandCall) begin NavigateHistory(1); end, 'editor', 'Alt+Right', '', '', Self);
  RegisterCommand('editor.findDeclaration', function: string begin Result := SRes(@SFindDeclaration); end,
    procedure(ACall: TCommandCall) begin GoToDeclaration; end, 'editor', 'Alt+Up', '', '', Self);
  RegisterCommand('editor.peekDefinition', function: string begin Result := SRes(@SPeekDefinition); end,
    procedure(ACall: TCommandCall) begin PeekDefinition; end, 'editor', 'Alt+F12', '', '', Self);
  RegisterCommand('editor.codeTemplate', function: string begin Result := SRes(@SCodeTemplates); end,
    procedure(ACall: TCommandCall) begin CodeTemplateCommand; end, 'editor', 'Ctrl+J', '', '', Self);
  RegisterCommand('ide.insight', function: string begin Result := SRes(@SInsightTitle); end,
    procedure(ACall: TCommandCall) begin ShowInsight; end, 'ide', 'Ctrl+.', '', '', Self);
  RegisterCommand('messages.list', function: string begin Result := 'Messages'; end,
    procedure(ACall: TCommandCall) begin ACall.ResultDoc := DiagnosticsDoc; end, 'view', '', '', '', Self);
  { MCP: the ones an agent uses most as tools of their own }
  RegisterIdeMcpTools;
end;
procedure TIdeShell.ApplyTabLook(AParent: TWinControl);
begin
  for var Index := 0 to AParent.ControlCount - 1 do
  begin
    var Child := AParent.Controls[Index];
    if Child is TPageControl then
    begin
      var Pages := TPageControl(Child);
      if Pages.TabStyle <> tsFlat then
        Pages.TabStyle := tsFlat;
      if Pages.TabBarHeight <> 24 then
        Pages.TabBarHeight := 24;
    end;
    if Child is TWinControl then
      ApplyTabLook(TWinControl(Child));
  end;
end;

{ a file's encoding as editors name it: UTF-8 (with BOM when it writes one), UTF-16 LE/BE, ANSI }
function EncodingName(AEncoding: TEncoding): string;
begin
  if AEncoding = nil then
    Exit('');
  var Preamble := Length(AEncoding.GetPreamble);
  if AEncoding.CodePage = 65001 then
    Result := if Preamble > 0 then 'UTF-8 BOM' else 'UTF-8'
  else if AEncoding.CodePage = 1200 then
    Result := 'UTF-16 LE'
  else if AEncoding.CodePage = 1201 then
    Result := 'UTF-16 BE'
  else
    Result := 'ANSI ' + IntToStr(AEncoding.CodePage);
end;

procedure TIdeShell.UpdateStatus(Sender: TObject);
begin
  WatchProgram;
  { Autorecover: the unsaved edits kept every few minutes (not in a test run: the user's folder) }
  if Options.AutoRecover and not UI.Forms.Application.Unattended then
  begin
    if NextRecoverSave = 0 then
      NextRecoverSave := GetTickCount64 + UInt64(Max(1, Options.AutoRecoverMinutes)) * 60000
    else if GetTickCount64 >= NextRecoverSave then
    begin
      NextRecoverSave := 0;
      SaveRecovery;
    end;
  end;
  { the dock makes tab groups as panels move: they get the IDE's look too }
  ApplyTabLook(Self);
  HighlightFocusedPanel;
  WatchProjectFiles;
  { Follow the Editor: another tab in front - its file selected in the file explorer }
  if Options.FilesFollow and (Tabs.ActivePage <> FollowedPage) then
  begin
    FollowedPage := Tabs.ActivePage;
    FilesLocate(True);
  end;
  PlaceDesigns;
  { a unit in front: its structure (read again when it changed) }
  if (ActiveDesign = nil) and Assigned(ActiveEditor) then
  begin
    RefreshCodeStructure;
    FollowCaretInStructure;
  end;
  var Editor := ActiveEditor;
  if Assigned(Editor) and Assigned(NavBarOf(Editor)) then
    UpdateNavBar(NavBarOf(Editor));
  if Assigned(Editor) then
  begin
    EditorStatus.Panels[0].Text := Format('%d: %d', [Editor.TextPosition.Line + 1, Editor.TextPosition.Char]);
    EditorStatus.Panels[1].Text := if Editor.OvertypeMode = omOverwrite then SRes(@SStatusOverwrite) else SRes(@SStatusInsert);
    EditorStatus.Panels[2].Text := if Editor.Modified then SRes(@SStatusModified) else '';
    EditorStatus.Panels[3].Text := if InsightErrors > 0 then Format(SRes(@SStatusErrors), [InsightErrors]) else '';
    EditorStatus.Panels[4].Text := EncodingName(Editor.Lines.Encoding);
    var Mixed, Any: Boolean;
    var Ending := LineEndingOf(Editor, Mixed, Any);
    EditorStatus.Panels[5].Text := if Mixed then LineEndingName(Ending) + '*' else LineEndingName(Ending);
    EditorStatus.Panels[6].Text := IntToStr(Editor.ZoomPercentage) + '%';
  end
  else
  begin
    EditorStatus.Panels[0].Text := '';
    EditorStatus.Panels[1].Text := '';
    EditorStatus.Panels[2].Text := if Assigned(ActiveDesign) and ActiveDesign.Modified then SRes(@SStatusModified) else '';
    EditorStatus.Panels[5].Text := '';
  end;
  { each tab's modified mark: its unit or its form }
  for var Index := 0 to Tabs.PageCount - 1 do
  begin
    var Page := Tabs.Pages[Index];
    var Dirty := (Page.ControlCount > 0) and (Page.Controls[0] is TSCCodeEditor) and TSCCodeEditor(Page.Controls[0]).Modified;
    var OnPage := DesignOnPage(Page);
    if Assigned(OnPage) and OnPage.Modified then
      Dirty := True;
    if Page.Modified <> Dirty then
      Page.Modified := Dirty;
  end;
  { Code or Design, as the tab in front }
  var ViewIndex := if Assigned(ActiveDesign) or FormTextShowing then 1 else 0;
  if ViewTabs.TabIndex <> ViewIndex then
  begin
    SyncingViewTabs := True;
    try
      ViewTabs.TabIndex := ViewIndex;
    finally
      SyncingViewTabs := False;
    end;
  end;
end;

procedure TIdeShell.ApplyLanguage;
begin
  Caption := SRes(@SShellCaption);
  UpdateTitleBar;
  if Assigned(WelcomeTab) then
  begin
    WelcomeTab.Caption := SRes(@SWelcomeTab);
    FillWelcome;
  end;
  for var Panel in Panels do
    if Panel.PanelId = 'project' then Panel.Title := SRes(@SPanelProject)
    else if Panel.PanelId = 'inspector' then Panel.Title := SRes(@SPanelInspector)
    else if Panel.PanelId = 'output' then Panel.Title := SRes(@SPanelOutput)
    else if Panel.PanelId = 'errors' then Panel.Title := ErrorsTitle
    else if Panel.PanelId = 'search' then Panel.Title := SRes(@SPanelSearchResults)
    else if Panel.PanelId = 'refactorings' then Panel.Title := SRes(@SRefactorings)
    else if Panel.PanelId = 'bookmarks' then Panel.Title := PlainCaption(SRes(@SCmdViewBookmarks))
    else if Panel.PanelId = 'callstack' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugCallStack))
    else if Panel.PanelId = 'locals' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugLocalVariables))
    else if Panel.PanelId = 'watches' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugWatches))
    else if Panel.PanelId = 'breakpoints' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugBreakpoints))
    else if Panel.PanelId = 'changes' then Panel.Title := SRes(@SGitChanges)
    else if Panel.PanelId = 'gitHistory' then Panel.Title := PlainCaption(SRes(@SCmdViewGitHistory))
    else if Panel.PanelId = 'help' then Panel.Title := PlainCaption(SRes(@SCmdHelpContents))
    else if Panel.PanelId = 'modelView' then Panel.Title := PlainCaption(SRes(@SCmdViewModelView))
    else if Panel.PanelId = 'dataExplorer' then Panel.Title := PlainCaption(SRes(@SCmdViewDataExplorer))
    else if Panel.PanelId = 'tests' then Panel.Title := PlainCaption(SRes(@SCmdViewTestExplorer))
    else if Panel.PanelId = 'todo' then Panel.Title := PlainCaption(SRes(@SCmdViewToDoList))
    else if Panel.PanelId = 'events' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugEventLog))
    else if Panel.PanelId = 'threads' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugThreads))
    else if Panel.PanelId = 'modules' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugModules))
    else if Panel.PanelId = 'leaks' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugMemoryLeaks))
    else if Panel.PanelId = 'messageInfo' then Panel.Title := PlainCaption(SRes(@SCmdViewMessageInfo))
    else if Panel.PanelId = 'cpu' then Panel.Title := PlainCaption(SRes(@SCmdViewDebugCpu))
    else if Panel.PanelId = 'classes' then Panel.Title := PlainCaption(SRes(@SCmdViewClassExplorer))
    else if Panel.PanelId = 'positioner' then Panel.Title := SRes(@SPanelPositioner)
    else if Panel.PanelId = 'hierarchy' then Panel.Title := PlainCaption(SRes(@SCmdSearchCallHierarchy)).Replace('(&H)', '')
    else if Panel.PanelId = 'files' then Panel.Title := PlainCaption(SRes(@SCmdViewFileExplorer))
    else if Panel.PanelId = 'metrics' then Panel.Title := PlainCaption(SRes(@SCmdViewCodeMetrics))
    else if Panel.PanelId = 'profiler' then Panel.Title := SRes(@SPanelProfiler)
    else if Panel.PanelId = 'dependencies' then Panel.Title := PlainCaption(SRes(@SCmdViewUnitDependencies))
    else if Panel.PanelId = 'terminal' then Panel.Title := SRes(@SPanelTerminal)
    else if Panel.PanelId = 'structure' then Panel.Title := SRes(@SPanelStructure)
    else if Panel.PanelId = 'palette' then Panel.Title := SRes(@SPanelPalette);
  BuildMenu;
  BuildToolBar;
end;

{ Delphi 13's main menu (IdeMenus), in the current language, the language
  items checked; built again on a language change }
procedure TIdeShell.BuildMenu;
begin
  BuildIdeMenu(Menu);
  { File > Reopen: the recent projects, made as the menu opens }
  if Assigned(ReopenMenuItem) then
    ReopenMenuItem.OnPopup := ReopenMenuPopup;
  if Assigned(FavoriteMenuItem) then
    FavoriteMenuItem.OnPopup := FavoriteMenuPopup;
  if Assigned(WindowMenuItem) then
    WindowMenuItem.OnPopup := WindowMenuPopup;
  AddPluginMenuItems;
  { the configured tools at the Tools menu's end (Delphi's), commands tools.external.1 .. 20 }
  if (Length(ExternalTools) > 0) and (Menu.Items.Count > 8) then
  begin
    Menu.Items[8].AddSeparator;
    for var Index := 0 to Min(High(ExternalTools), 19) do
      Menu.Items[8].AddItem(ExternalTools[Index].Title, MenuClickOf('tools.external.' + IntToStr(Index + 1)), '');
  end;
  { the saved desktops at the Desktops menu's top (Delphi's: chosen there) }
  var Desktops := SavedDesktops;
  if Length(Desktops) > 0 then
    for var Index := 0 to Menu.Items.Count - 1 do
      for var ItemIndex := 0 to Menu.Items[Index].Items.Count - 1 do
      begin
        var Item := Menu.Items[Index].Items[ItemIndex];
        if PlainCaption(Item.Caption) = PlainCaption(SRes(@SCmdViewDesktops)) then
        begin
          Item.AddSeparator;
          for var Number := 0 to Min(High(Desktops), 19) do
            Item.AddItem(Desktops[Number], MenuClickOf('view.desktops.item.' + IntToStr(Number + 1)), '');
        end;
      end;
  { the repository items chosen in File > New > Customize, at the New menu's end (Delphi's) }
  if (Length(NewMenuItems) > 0) and (Menu.Items.Count > 0) then
    for var ItemIndex := 0 to Menu.Items[0].Items.Count - 1 do
    begin
      var Item := Menu.Items[0].Items[ItemIndex];
      if PlainCaption(Item.Caption) = PlainCaption(SRes(@SCmdFileNew)) then
      begin
        Item.AddSeparator;
        for var Index := 0 to Min(High(NewMenuItems), 19) do
          Item.AddItem(NewMenuItems[Index], MenuClickOf('file.new.item.' + IntToStr(Index + 1)), '');
        Break;
      end;
    end;
  for var Index := 0 to Menu.Items.Count - 1 do
    for var ItemIndex := 0 to Menu.Items[Index].Items.Count - 1 do
    begin
      var Item := Menu.Items[Index].Items[ItemIndex];
      if (Item.Items.Count = 2) and (PlainCaption(Item.Caption) = PlainCaption(SRes(@SCmdToolsLanguage))) then
      begin
        Item.Items[0].Checked := CurrentLangCode = 'ko';
        Item.Items[1].Checked := CurrentLangCode = 'en';
      end;
    end;
  UpdateConfigurationMenu;
end;

procedure TIdeShell.BuildToolBar;
begin
  BuildIdeToolBar(Tools, Options.HiddenTools);
end;

{ an id in or out of the hidden list, the bar built again, the choice kept }
procedure TIdeShell.ToggleHiddenTool(const AId: string);
begin
  var Items := TStringList.Create;
  try
    Items.CommaText := Options.HiddenTools;
    var At := Items.IndexOf(AId);
    if At >= 0 then
      Items.Delete(At)
    else
      Items.Add(AId);
    Options.HiddenTools := Items.CommaText;
  finally
    Items.Free;
  end;
  SaveOptions;
  BuildToolBar;
end;

{ Delphi's Customize: every button with a check box (checked: shown) }
procedure TIdeShell.CustomizeToolBar;
begin
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdViewToolbarsCustomize)), 360, 460);
  try
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 12, 336, 380);
    List.ShowCheckBoxes := True;
    var Hidden := ',' + LowerCase(Options.HiddenTools) + ',';
    { the buttons (not the groups' separators), in the list's order }
    var Listed: TArray<Integer> := nil;
    for var Index := 0 to High(ToolEntries) do
      if ToolEntries[Index].Id <> '-' then
        Listed := Listed + [Index];
    for var Index in Listed do
    begin
      var Tool := ToolEntries[Index];
      var Command := FindCommand(Tool.Id);
      var Title := if Assigned(Command) then Command.TitleText else Tool.Id;
      List.Items.Add(Title).Checked := Pos(',' + LowerCase(Tool.Id) + ',', Hidden) = 0;
    end;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    { the whole bars stay as they were; the buttons as checked }
    var Items := TStringList.Create;
    try
      Items.CommaText := Options.HiddenTools;
      for var Index := Items.Count - 1 downto 0 do
        if not Items[Index].StartsWith('bar:') then
          Items.Delete(Index);
      for var Index := 0 to High(Listed) do
        if (Index < List.Items.Count) and not List.Items[Index].Checked then
          Items.Add(ToolEntries[Listed[Index]].Id);
      Options.HiddenTools := Items.CommaText;
    finally
      Items.Free;
    end;
    SaveOptions;
    BuildToolBar;
  finally
    Dialog.Free;
  end;
end;

type
  { the tool bar's menu: a bar shown or hidden, or Customize }
  TToolBarMenuHolder = class(TComponent)
  public
    Shell: TIdeShell;
    Id: string;
    procedure Click(Sender: TObject);
  end;

procedure TToolBarMenuHolder.Click(Sender: TObject);
begin
  ExecuteCommand(Id);
end;

procedure TIdeShell.ToolBarContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  Handled := True;
  var Popup := TSCPopupMenu.Create(Self);
  var Hidden := ',' + LowerCase(Options.HiddenTools) + ',';
  for var Bar in ['standard', 'view', 'debug', 'desktop'] do
  begin
    var Id := 'view.toolbars.' + Bar;
    var Command := FindCommand(Id);
    var Holder := TToolBarMenuHolder.Create(Popup);
    Holder.Shell := Self;
    Holder.Id := Id;
    Popup.AddItem((if Pos(',bar:' + Bar + ',', Hidden) = 0 then #$2713 + ' ' else '    ') +
      (if Assigned(Command) then Command.TitleText else Bar), Holder.Click);
  end;
  Popup.AddSeparator;
  var Holder := TToolBarMenuHolder.Create(Popup);
  Holder.Shell := Self;
  Holder.Id := 'view.toolbars.customize';
  var Customize := FindCommand(Holder.Id);
  Popup.AddItem('    ' + (if Assigned(Customize) then Customize.TitleText else Holder.Id), Holder.Click);
  var At := Tools.ClientToScreen(MousePos);
  Popup.Popup(At.X, At.Y);
end;

{ a release tag ("v0.2.0") newer than ACurrent ("0.1.0"): its numbers compared in turn }
{ the release's file to install: a setup .exe, else another .exe, else a .zip (its name and its download address); none: '' }
function PickUpdateAsset(ARelease: TJsonObject; out AName, AUrl: string): Boolean;
begin
  AName := '';
  AUrl := '';
  Result := False;
  if (ARelease = nil) or not ARelease.Contains('assets') then
    Exit;
  var Assets := ARelease.A['assets'];
  var Best := 0;
  for var Index := 0 to Assets.Count - 1 do
  begin
    var Asset := Assets.O[Index];
    var Name := LowerCase(Asset.S['name']);
    var Rank := if Name.EndsWith('.exe') and Name.Contains('setup') then 3 else if Name.EndsWith('.exe') then 2
      else if Name.EndsWith('.zip') then 1 else 0;
    if Rank > Best then
    begin
      Best := Rank;
      AName := Asset.S['name'];
      AUrl := Asset.S['browser_download_url'];
    end;
  end;
  Result := (Best > 0) and (AUrl <> '');
end;

function VersionNewer(const ATag, ACurrent: string): Boolean;
begin
  Result := False;
  var Theirs := ATag.TrimLeft(['v', 'V']).Split(['.', '-']);
  var Ours := ACurrent.TrimLeft(['v', 'V']).Split(['.', '-']);
  for var Index := 0 to 2 do
  begin
    var Their := if Index <= High(Theirs) then StrToIntDef(Theirs[Index], 0) else 0;
    var Our := if Index <= High(Ours) then StrToIntDef(Ours[Index], 0) else 0;
    if Their <> Our then
      Exit(Their > Our);
  end;
end;

{ the editor's whole text replaced as one undo step (below) }

function TIdeShell.ActionFor(const AId: string): TCommandAction;
begin
  Result := nil;
  if AId = 'file.open' then Result := procedure begin ChooseFile; end
  else if AId = 'file.openProject' then Result := procedure begin ChooseFolder; end
  else if AId = 'file.save' then Result := procedure begin SaveActive; end
  else if AId = 'file.saveAll' then Result := procedure begin SaveAll; end
  else if AId = 'file.exit' then Result := procedure begin Close; end
  else if AId = 'project.information' then Result := procedure begin ProjectInformationDialog; end
  else if AId = 'project.syntaxCheck' then Result := procedure begin SaveAll; BuildProject('check'); end
  else if (AId = 'project.compile') or (AId = 'project.build') then
    Result := procedure begin BuildWithDependencies; end
  else if AId = 'project.dependencies' then Result := procedure begin ProjectDependenciesDialog; end
  { every project of the group in turn (no group: the one), stopping at the first that fails; the active one again }
  else if (AId = 'project.compileAll') or (AId = 'project.buildAll') then
    Result := procedure
      begin
        SaveAll;
        var Active := FFolder;
        var Projects := if Length(GroupProjects) > 0 then BuildOrder(GroupProjects) else [FFolder];
        for var Project in Projects do
        begin
          FFolder := Project;
          BuildProject;
          if not LastBuildOk then
            Break;
        end;
        FFolder := Active;
      end
  { Delphi's Find References (Shift+Ctrl+Enter): the name at the caret as a whole word in the project's sources and
    forms, into Search Results; Find Local References: the same in the file in front }
  else if (AId = 'search.findReferences') or (AId = 'search.findLocalReferences') then
    Result := procedure
      begin
        var Editor := ActiveEditor;
        if (Editor = nil) or (Tabs.ActivePage = nil) then
          Exit;
        var Name := Editor.WordAtTextPosition(Editor.TextPosition);
        if not IsValidIdent(Name) then
          Exit;
        if AId = 'search.findLocalReferences' then
          FindInFiles('\b' + Name + '\b', ExtractFileName(Tabs.ActivePage.Hint), ExtractFilePath(Tabs.ActivePage.Hint),
            False, True)
        else if FFolder <> '' then
          FindInFiles('\b' + Name + '\b', '*.pas;*.dpr;*.inc;*.form', FFolder, False, True);
      end
  { the project's program file (lumi.json's main) }
  { Delphi's New Items (File > New > Other): the kinds of new item the IDE makes, to pick from }
  { Print: the text in front through Windows' own (Notepad prints a text file to the default printer: /p) }
  else if AId = 'view.debug.cpu' then
    Result := procedure
      begin
        ShowBottomPanel('cpu');
        if DebugPaused then
          DebugSend('{"cmd":"cpu"}');
      end
  else if AId = 'file.print' then
    Result := procedure
      begin
        var Editor := ActiveEditor;
        if (Editor = nil) or (Tabs.ActivePage = nil) then
          Exit;
        var PrintFile := TPath.Combine(TPath.GetTempPath, ExtractFileName(Tabs.ActivePage.Hint) + '.txt');
        TFile.WriteAllText(PrintFile, Editor.Text, TEncoding.UTF8);
        var Printing := TProcess.Create(nil);
        try
          Printing.Executable := 'notepad.exe';
          Printing.Parameters.Add('/p');
          Printing.Parameters.Add(PrintFile);
          Printing.Options := [];
          Printing.Execute;
        finally
          Printing.Free;
        end;
      end
  else if AId = 'file.new.other' then
    Result := procedure
      begin
        var Ids := NewItemIds;
        var Titles: TArray<string> := nil;
        for var Id in Ids do
          Titles := Titles + [PlainCaption(FindCommand(Id).TitleText)];
        { the object repository's items after the IDE's own }
        var Items := RepositoryItems;
        Titles := Titles + Items;
        var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdFileNewOther)), Titles);
        if (Chosen >= 0) and (Chosen <= High(Ids)) then
          ExecuteCommand(Ids[Chosen])
        else if (Chosen > High(Ids)) and (Chosen - Length(Ids) <= High(Items)) then
          UseRepositoryItem(Items[Chosen - Length(Ids)]);
      end
  { the project group (Delphi's .groupproj) }
  else if AId = 'project.group.add' then
    Result := procedure
      begin
        var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FolderDialog.Options := FolderDialog.Options + [fdoPickFolders];
          if FolderDialog.Execute(Handle) then
            AddProjectToGroup(FolderDialog.FileName);
        finally
          FolderDialog.Free;
        end;
      end
  else if AId = 'project.group.open' then
    Result := procedure
      begin
        var FileDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FileDialog.Filter := 'Project group (*.lumigroup)|*.lumigroup';
          if FileDialog.Execute(Handle) then
            OpenGroup(FileDialog.FileName);
        finally
          FileDialog.Free;
        end;
      end
  else if AId = 'project.group.activate' then
    Result := procedure
      begin
        if SelectedProjectFolder <> '' then
          OpenFolder(SelectedProjectFolder);
      end
  { the user's decision (2026-12-02): Remove from Project is the group's - the selected project out of it }
  else if AId = 'project.remove' then
    Result := procedure
      begin
        var Folder := SelectedProjectFolder;
        if (Folder = '') and (GroupFile <> '') then
          Folder := FFolder;
        if Folder <> '' then
          RemoveProjectFromGroup(Folder);
      end
  else if AId = 'project.add' then
    Result := procedure
      begin
        var FileDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FileDialog.Options := FileDialog.Options + [fdoAllowMultiSelect];
          if FileDialog.Execute(Handle) then
          begin
            var Chosen: TArray<string> := nil;
            for var Index := 0 to FileDialog.Files.Count - 1 do
              Chosen := Chosen + [FileDialog.Files[Index]];
            if Chosen = nil then
              Chosen := [FileDialog.FileName];
            AddFilesToProject(Chosen);
          end;
        finally
          FileDialog.Free;
        end;
      end
  else if AId = 'run.parameters' then
    Result := procedure
      begin
        var Text := RunParameters;
        if SCInputQuery(PlainCaption(SRes(@SCmdRunParameters)), SRes(@SPromptRunParameters), Text) then
          SetRunParameters(Text);
      end
  else if AId = 'project.viewSource' then
    Result := procedure
      begin
        var Main := ProjectMainFile;
        if FileExists(Main) then
          OpenFile(Main);
      end
  { Delphi's Find Class (Ctrl+Alt+A): the project's types to pick from, then to the declaration }
  else if AId = 'search.findClass' then
    Result := procedure
      begin
        var Names: TArray<string> := nil;
        var Places: TArray<TCodePlace> := nil;
        for var Source in ProjectSources do
          for var TypeNode in Outlines.Outline(Source.FileName, Source.Text).Types do
            if TypeNode.Kind in [okClass, okRecord, okInterface] then
            begin
              var Place: TCodePlace;
              Place.FileName := Source.FileName;
              Place.Line := TypeNode.Line;
              Place.Column := TypeNode.Column;
              Names := Names + [TypeNode.Name + '  - ' + ExtractFileName(Source.FileName)];
              Places := Places + [Place];
            end;
        var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdSearchFindClass)), Names);
        if (Chosen >= 0) and (Chosen <= High(Places)) then
          GoToPlace(Places[Chosen]);
      end
  { Delphi's Use Unit (Alt+F11): a project unit to pick, into the unit in front's uses }
  else if AId = 'file.useUnit' then
    Result := procedure
      begin
        var Editor := ActiveEditor;
        if (Editor = nil) or (Tabs.ActivePage = nil) then
          Exit;
        var Units: TArray<string> := nil;
        for var UnitFile in ProjectUnits do
          if not SameText(UnitFile, Tabs.ActivePage.Hint) then
            Units := Units + [ChangeFileExt(ExtractFileName(UnitFile), '')];
        var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdFileUseUnit)), Units);
        if (Chosen >= 0) and (Chosen <= High(Units)) then
          AddUsesUnit(Editor, Units[Chosen]);
      end
  { the next editor tab (Delphi's Next Window), and the list of them (Window List, Alt+0) }
  else if AId = 'window.next' then
    Result := procedure
      begin
        if Tabs.PageCount < 2 then
          Exit;
        var Current := 0;
        for var Index := 0 to Tabs.PageCount - 1 do
          if Tabs.Pages[Index] = Tabs.ActivePage then
            Current := Index;
        Tabs.ActivePage := Tabs.Pages[(Current + 1) mod Tabs.PageCount];
      end
  else if AId = 'window.list' then
    Result := procedure
      begin
        var Captions: TArray<string> := nil;
        for var Index := 0 to Tabs.PageCount - 1 do
          Captions := Captions + [Tabs.Pages[Index].Caption];
        var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdWindowList)), Captions);
        if (Chosen >= 0) and (Chosen < Tabs.PageCount) then
          Tabs.ActivePage := Tabs.Pages[Chosen];
      end
  { About: the program, its file and when it was built (no version scheme yet) }
  { Check for Updates: the latest GitHub release's tag against IdeVersion (the user asks: the one time it goes out) }
  else if AId = 'help.checkUpdates' then
    Result := procedure
      begin
        try
          var Response := TSCHttpClient.New.Get(IdeReleasesUrl);
          if not Response.IsSuccess then
          begin
            UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateFailed), ['HTTP ' + IntToStr(Response.StatusCode)]));
            Exit;
          end;
          var Release := ParseJsonObject(Response.Body);
          if Release = nil then
          begin
            UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateFailed), ['JSON']));
            Exit;
          end;
          try
            var Tag := Release.S['tag_name'];
            var AssetName, AssetUrl: string;
            if VersionNewer(Tag, IdeVersion) and PickUpdateAsset(Release, AssetName, AssetUrl) then
            begin
              { asked first: then into %TEMP%\lumi-update; an installer runs (asked again, the IDE closes), a zip's folder opens }
              if UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateDownload), [Tag, IdeVersion, AssetName]), mkConfirmation,
                [mbnYes, mbnNo]) <> IDYES then
                Exit;
              var Folder := TPath.Combine(TPath.GetTempPath, 'lumi-update');
              ForceDirectories(Folder);
              var Target := TPath.Combine(Folder, ExtractFileName(AssetName));
              var Stream := TFileStream.Create(Target, fmCreate);
              var Status := 0;
              try
                Status := TSCHttpClient.New.GetTo(AssetUrl, Stream);
              finally
                Stream.Free;
              end;
              if (Status < 200) or (Status >= 300) then
              begin
                SysUtils.DeleteFile(Target);
                UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateFailed), ['HTTP ' + IntToStr(Status)]));
                Exit;
              end;
              if LowerCase(ExtractFileExt(Target)) = '.exe' then
              begin
                if UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateRunInstaller), [AssetName]), mkConfirmation, [mbnYes, mbnNo]) = IDYES then
                begin
                  ShellExecuteW(0, 'open', PWideChar(UnicodeString(Target)), nil, nil, SW_SHOWNORMAL);
                  Close;
                end;
              end
              else
              begin
                UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateDownloaded), [AssetName]));
                ShellExecuteW(0, 'open', 'explorer.exe', PWideChar(UnicodeString('/select,"' + Target + '"')), nil, SW_SHOWNORMAL);
              end;
            end
            else if VersionNewer(Tag, IdeVersion) then
              UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateAvailable), [Tag, IdeVersion]) + sLineBreak + Release.S['html_url'])
            else
              UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateLatest), [IdeVersion]));
          finally
            Release.Free;
          end;
        except
          on E: Exception do
            UI.Dialogs.ShowMessageBox(Format(SRes(@SUpdateFailed), [E.Message]));
        end;
      end
  else if AId = 'search.findError' then
    Result := procedure
    begin
      var Address := '';
      if SCInputQuery(PlainCaption(SRes(@SCmdSearchFindError)), SRes(@SPromptErrorAddress), Address) and (Trim(Address) <> '') and
        not FindErrorAt(Address) then
        Log(Format(SRes(@SFindErrorNotFound), [Trim(Address)]));
    end
  else if AId = 'help.bugReport' then
    Result := procedure begin CreateBugReport; end
  else if AId = 'help.about' then
    Result := procedure begin AboutDialog; end
  else if AId = 'run.run' then
    { Delphi's F9: under the debugger (paused: on) }
    Result := procedure begin DebugRun; end
  else if AId = 'run.withoutDebugging' then
    Result := procedure begin SaveAll; BuildProject; if LastBuildOk then RunProgram; end
  else if AId = 'run.stepOver' then Result := procedure begin DebugStep(False); end
  else if AId = 'run.traceInto' then Result := procedure begin DebugStep(True); end
  else if AId = 'run.addBreakpoint.module' then
    Result := procedure
    begin
      { Delphi's module load breakpoint: the program stops when that module is loaded }
      var Module := '';
      if SCInputQuery(PlainCaption(SRes(@SCmdRunAddBreakpointModule)), SRes(@SPromptModuleName), Module) and (Trim(Module) <> '') then
        SetModuleBreakpoint(Module, True);
    end
  else if AId = 'run.addBreakpoint.data' then
    Result := procedure
    begin
      { Delphi's data breakpoint: a variable's writes stop the program (paused: its address is known) }
      var Expression := ExpressionAtCaret;
      if DebugPaused and SCInputQuery(PlainCaption(SRes(@SCmdRunAddBreakpointData)), SRes(@SPromptExpression), Expression) and
        (Trim(Expression) <> '') then
        DebugWatch(Trim(Expression));
    end
  else if AId = 'run.pause' then Result := procedure begin if DebugRunning and not DebugPaused then DebugSend('{"cmd":"pause"}'); end
  else if AId = 'run.toggleBreakpoint' then Result := procedure begin ToggleBreakpoint; end
  else if AId = 'help.contents' then Result := procedure begin ShowHelp; end
  { File > New > Package: beside the open project, in its group (Delphi adds it to the project group) }
  else if AId = 'file.new.package' then
    Result := procedure
      begin
        var Parent := '';
        if FFolder <> '' then
          Parent := ExtractFileDir(FFolder)
        else
        begin
          var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
          try
            FolderDialog.Options := [fdoPickFolders];
            if FolderDialog.Execute(Handle) then
              Parent := FolderDialog.FileName;
          finally
            FolderDialog.Free;
          end;
        end;
        if Parent = '' then
          Exit;
        var Folder := NewPackageIn(Parent);
        if FFolder = '' then
          OpenFolder(Folder)
        else
          AddProjectToGroup(Folder);
        OpenFile(TPath.Combine(Folder, ExtractFileName(Folder) + '.dpk'));
      end
  else if AId = 'component.new' then
    Result := procedure
      begin
        if FFolder = '' then
          Exit;
        var Classes_ := Palette.AllClasses;
        var Names: TArray<string> := nil;
        for var Each in Classes_ do
          Names := Names + [Each.ClassName + '  (' + Each.UnitName + ')'];
        var Chosen := ChooseFrom(SRes(@SPromptAncestor), Names);
        if (Chosen < 0) or (Chosen > High(Classes_)) then
          Exit;
        var ClassName_ := 'TMy' + Copy(Classes_[Chosen].ClassName, 2, MaxInt);
        var Page := 'Samples';
        if not SCInputQuery(PlainCaption(SRes(@SCmdComponentNew)), SRes(@SPromptClassName), ClassName_) or not IsValidIdent(ClassName_) then
          Exit;
        if not SCInputQuery(PlainCaption(SRes(@SCmdComponentNew)), SRes(@SPromptPalettePage), Page) or (Trim(Page) = '') then
          Exit;
        var UnitFile := NewComponentUnit(Classes_[Chosen], ClassName_, Trim(Page), FFolder);
        if ActivePackageFile <> '' then
          AddUnitToPackage(ActivePackageFile, UnitFile);
        FillProjectTree;
        OpenFile(UnitFile);
      end
  { Component > Install Component: a unit into a package - the active one, else one of the group's }
  else if AId = 'component.install' then
    Result := procedure
      begin
        var Package := ActivePackageFile;
        if Package = '' then
        begin
          var Packages: TArray<string> := nil;
          for var Project in GroupProjects do
            for var Found in TDirectory.GetFiles(Project, '*.dpk') do
              Packages := Packages + [Found];
          if Packages = nil then
            Exit;
          var Chosen := if Length(Packages) = 1 then 0 else ChooseFrom(PlainCaption(SRes(@SCmdComponentInstall)), Packages);
          if (Chosen < 0) or (Chosen > High(Packages)) then
            Exit;
          Package := Packages[Chosen];
        end;
        var FileDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FileDialog.Filter := 'Pascal (*.pas)|*.pas';
          if FileDialog.Execute(Handle) and AddUnitToPackage(Package, FileDialog.FileName) then
          begin
            FillProjectTree;
            OpenFile(Package);
          end;
        finally
          FileDialog.Free;
        end;
      end
  { Delphi's Getting Started is its welcome page's }
  else if AId = 'help.gettingStarted' then Result := procedure begin ShowWelcome; end
  else if AId = 'help.whatsNew' then
    Result := procedure begin Winapi.ShellAPI.ShellExecuteW(0, 'open', PWideChar(UnicodeString(IdeReleaseNotesUrl)), nil, nil, SW_SHOWNORMAL); end
  { Shift+F7: into the call, to the next line that has source (the debugger stops only on those) }
  else if AId = 'run.traceToNextLine' then Result := procedure begin DebugStep(True); end
  else if AId = 'file.saveProjectAs' then
    Result := procedure
      begin
        var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FolderDialog.Options := [fdoPickFolders];
          if FolderDialog.Execute(Handle) then
          begin
            var Failure := SaveProjectAs(FolderDialog.FileName);
            if Failure <> '' then
              UI.Dialogs.ShowMessageBox(Failure, mkError);
          end;
        finally
          FolderDialog.Free;
        end;
      end
  { Project > Deployment: built, then what it needs copied into a folder chosen (Delphi's Deployment Manager
    deploys the same: the program, its run-time packages, its files) }
  else if AId = 'project.deployment' then
    Result := procedure
      begin
        SaveAll;
        BuildProject;
        if not LastBuildOk or (LastOutput = '') then
          Exit;
        var Needed := DeploymentFiles(LastOutput);
        var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        var Target := '';
        try
          FolderDialog.Options := [fdoPickFolders];
          if FolderDialog.Execute(Handle) then
            Target := IncludeTrailingPathDelimiter(FolderDialog.FileName);
        finally
          FolderDialog.Free;
        end;
        if Target = '' then
          Exit;
        var OwnFolder := ExtractFilePath(ExpandFileName(LastOutput));
        for var FileName in Needed do
        begin
          { the program's folder keeps its layout; the IDE's modules go beside the program }
          var Relative := if SameText(Copy(FileName, 1, Length(OwnFolder)), OwnFolder) then Copy(FileName, Length(OwnFolder) + 1, MaxInt)
            else ExtractFileName(FileName);
          ForceDirectories(ExtractFilePath(Target + Relative));
          TFile.Copy(FileName, Target + Relative, True);
          Log(Target + Relative);
        end;
      end
  else if AId = 'project.languages.add' then
    Result := procedure
      begin
        var Code := '';
        if SCInputQuery(PlainCaption(SRes(@SCmdProjectLanguagesAdd)), SRes(@SPromptLanguageCode), Code) and AddProjectLanguage(Code) then
          OpenFile(ProjectLanguageFile(Trim(Code)));
      end
  else if AId = 'project.languages.remove' then
    Result := procedure
      begin
        var Codes := ProjectLanguageCodes;
        var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdProjectLanguagesRemove)), Codes);
        if (Chosen >= 0) and (Chosen <= High(Codes)) and
          (MessageBoxW(Handle, PWideChar(UnicodeString(PlainCaption(SRes(@SCmdProjectLanguagesRemove)) + ' ' + Codes[Chosen])),
            PWideChar(UnicodeString(SRes(@SShellCaption))), MB_YESNO or MB_ICONQUESTION) = IDYES) then
          RemoveProjectLanguage(Codes[Chosen]);
      end
  else if AId = 'project.languages.update' then Result := procedure begin UpdateProjectLanguages; end
  else if AId = 'view.newEditWindow' then
    Result := procedure
      begin
        var Window := NewEditWindow(ActiveEditor);
        if Assigned(Window) then
          Window.Show;
      end
  else if AId = 'file.new.customize' then Result := procedure begin CustomizeNewMenu; end
  else if AId = 'tools.templateLibraries' then Result := procedure begin TemplateLibrariesDialog; end
  else if AId = 'tools.repository' then Result := procedure begin RepositoryDialog; end
  else if AId = 'view.dataExplorer' then Result := procedure begin RefreshDataExplorer; ShowDockPanel('dataExplorer'); end
  else if AId = 'view.testExplorer' then Result := procedure begin ShowDockPanel('tests'); if Length(TestsFound) = 0 then RefreshTests; end
  else if AId = 'run.profile' then Result := procedure begin ProfileRun; end
  else if AId = 'run.runTests' then Result := procedure begin ShowDockPanel('tests'); RunTests(''); end
  else if AId = 'run.debugTests' then Result := procedure begin ShowDockPanel('tests'); DebugTest(''); end
  else if AId = 'view.modelView' then Result := procedure begin ShowBottomPanel('modelView'); RefreshModelView; end
  else if AId = 'file.openFromVersionControl' then
    Result := procedure
      begin
        var Url := '';
        if not SCInputQuery(PlainCaption(SRes(@SCmdFileOpenFromVersionControl)), SRes(@SPromptCloneUrl), Url) or (Trim(Url) = '') then
          Exit;
        var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        var Parent := '';
        try
          FolderDialog.Options := [fdoPickFolders];
          if FolderDialog.Execute(Handle) then
            Parent := FolderDialog.FileName;
        finally
          FolderDialog.Free;
        end;
        if Parent = '' then
          Exit;
        Url := Trim(Url);
        Log(SRes(@SCloning, [Url]));
        { the clone on a worker thread (a large one takes a while); the folder opened when it is there }
        var Shell := Self;
        TThread.CreateAnonymousThread(procedure
          begin
            var Folder := '';
            var Failure := Shell.CloneRepository(Url, Parent, Folder);
            UI.Forms.Queue(procedure
              begin
                if Failure <> '' then
                begin
                  Shell.Log(Failure);
                  UI.Dialogs.ShowMessageBox(Failure, mkError);
                end
                else
                  Shell.OpenFolder(Folder);
              end);
          end).Start;
      end
  else if AId = 'run.attach' then Result := procedure begin DebugAttach; end
  else if AId = 'run.detach' then Result := procedure begin if DebugRunning then DebugSend('{"cmd":"detach"}'); end
  else if AId = 'run.reset' then Result := procedure begin if DebugRunning then DebugStop else ResetProgram; end
  { Edit: the active editor (Delete on a design deletes its selection) }
  else if AId = 'edit.alignToGrid' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.AlignSelectionToGrid; end
  else if AId = 'edit.bringToFront' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.BringSelectionToFront; end
  else if AId = 'edit.sendToBack' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.SendSelectionToBack; end
  else if AId = 'edit.align' then Result := procedure begin AlignDialog; end
  else if AId = 'edit.size' then Result := procedure begin SizeDialog; end
  else if AId = 'edit.scale' then Result := procedure begin ScaleDialog; end
  else if AId = 'edit.tabOrder' then Result := procedure begin TabOrderDialog; end
  else if AId = 'edit.creationOrder' then Result := procedure begin CreationOrderDialog; end
  else if AId = 'refactor.extractMethod' then Result := procedure begin ExtractMethodCommand; end
  else if AId = 'refactor.extractResourceString' then Result := procedure begin ExtractResourceStringCommand; end
  else if AId = 'refactor.extractConstant' then Result := procedure begin ExtractConstantCommand; end
  else if AId = 'refactor.encapsulateField' then Result := procedure begin EncapsulateField(ActiveEditor); end
  else if AId = 'refactor.convertToFormat' then Result := procedure begin ConvertToFormat(ActiveEditor); end
  else if AId = 'refactor.constParameters' then Result := procedure begin ConstParameters(ActiveEditor); end
  else if AId = 'refactor.cleanUses' then Result := procedure begin CleanUsesCommand; end
  else if AId = 'refactor.completeCase' then Result := procedure begin CompleteCase(ActiveEditor); end
  else if AId = 'refactor.removeWith' then Result := procedure begin RemoveWith(ActiveEditor); end
  { Sync Edit: the editor's own (the same names in the selection edited together); the menu turns it on and off }
  else if AId = 'refactor.syncEdit' then
    Result := procedure
      begin
        if Assigned(ActiveEditor) then
          ActiveEditor.SyncEdit.Visible := not ActiveEditor.SyncEdit.Visible;
      end
  else if AId = 'refactor.renameUnit' then
    Result := procedure
      begin
        if (Tabs.ActivePage = nil) or not SameText(ExtractFileExt(Tabs.ActivePage.Hint), '.pas') then
          Exit;
        var UnitFile := Tabs.ActivePage.Hint;
        var NewName := ChangeFileExt(ExtractFileName(UnitFile), '');
        if SCInputQuery(PlainCaption(SRes(@SCmdRefactorRenameUnit)), SRes(@SPromptUnitName), NewName) then
          RenameUnit(UnitFile, Trim(NewName));
      end
  else if AId = 'refactor.introduceVariable' then
    Result := procedure
    begin
      var Name := 'Value';
      if Assigned(ActiveEditor) and ActiveEditor.SelectionAvailable and
        SCInputQuery(PlainCaption(SRes(@SCmdRefactorIntroduceVariable)), SRes(@SPromptVariableName), Name) then
        IntroduceVariable(ActiveEditor, Trim(Name));
    end
  else if AId = 'refactor.inlineVariable' then Result := procedure begin InlineVariable(ActiveEditor); end
  else if AId = 'refactor.extractInterface' then
    Result := procedure
    begin
      var Name := 'IExtracted';
      if Assigned(ActiveEditor) and SCInputQuery(PlainCaption(SRes(@SCmdRefactorExtractInterface)), SRes(@SPromptInterfaceName), Name) then
        ExtractInterface(ActiveEditor, Trim(Name));
    end
  else if AId = 'refactor.changeParams' then Result := procedure begin ChangeParamsCommand; end
  else if AId = 'refactor.move' then Result := procedure begin MoveRoutineCommand; end
  else if (AId = 'search.callHierarchy') or (AId = 'search.typeHierarchy') then
    Result := procedure
      begin
        var Editor := ActiveEditor;
        if Editor = nil then
          Exit;
        var Name := Editor.WordAtTextPosition(Editor.TextPosition);
        if AId = 'search.callHierarchy' then
          ShowCallHierarchy(Name)
        else
          ShowTypeHierarchy(Name);
        ShowBottomPanel('hierarchy');
      end
  else if AId = 'view.classExplorer' then
    Result := procedure
    begin
      RefreshClassExplorer;
      if Assigned(HostOfPanel('classes')) then
        HostOfPanel('classes').Docking.ShowPanel('classes');
    end
  else if AId = 'view.toolbars.standard' then Result := procedure begin ToggleHiddenTool('bar:standard'); end
  else if AId = 'view.toolbars.view' then Result := procedure begin ToggleHiddenTool('bar:view'); end
  else if AId = 'view.toolbars.debug' then Result := procedure begin ToggleHiddenTool('bar:debug'); end
  { Delphi's Desktop bar: the layouts (default, debug) and saving one }
  else if AId = 'view.toolbars.desktop' then Result := procedure begin ToggleHiddenTool('bar:desktop'); end
  else if AId = 'view.toolbars.customize' then Result := procedure begin CustomizeToolBar; end
  else if AId = 'view.projects' then Result := procedure begin ShowDockPanel('project'); end
  else if AId = 'view.zenMode' then Result := procedure begin ToggleZen; end
  else if AId = 'view.fileExplorer' then Result := procedure begin RefreshFileExplorer; ShowDockPanel('files'); end
  else if AId = 'view.codeMetrics' then Result := procedure begin RefreshMetrics; ShowBottomPanel('metrics'); end
  else if AId = 'view.unitDependencies' then Result := procedure begin RefreshDependencies; ShowDockPanel('dependencies'); end
  else if AId = 'view.objectInspector' then Result := procedure begin ShowDockPanel('inspector'); end
  else if AId = 'view.structure' then Result := procedure begin ShowDockPanel('structure'); end
  else if AId = 'view.toolPalette' then Result := procedure begin ShowDockPanel('palette'); end
  else if AId = 'view.debug.eventLog' then Result := procedure begin ShowBottomPanel('events'); end
  else if AId = 'view.debug.threads' then Result := procedure begin ShowBottomPanel('threads'); end
  else if AId = 'view.debug.modules' then Result := procedure begin ShowBottomPanel('modules'); end
  else if AId = 'view.debug.memoryLeaks' then Result := procedure begin ShowBottomPanel('leaks'); end
  else if AId = 'view.gitHistory' then Result := procedure begin RefreshGitHistory; ShowBottomPanel('gitHistory'); end
  else if AId = 'view.toDoList' then Result := procedure begin RefreshToDo; ShowBottomPanel('todo'); end
  else if AId = 'view.desktops.default' then Result := procedure begin ApplyDesktop(DefaultDesktop); end
  else if AId = 'view.desktops.debug' then
    Result := procedure
    begin
      { the debug desktop (Set Debug Desktop's, else the one named Debug), else the debugger's panels shown }
      if not LoadDesktop(if Options.DebugDesktop <> '' then Options.DebugDesktop else 'Debug') then
      begin
        ShowBottomPanel('watches');
        ShowBottomPanel('locals');
        ShowBottomPanel('callstack');
      end;
    end
  else if AId = 'view.desktops.save' then
    Result := procedure
    begin
      var Name := 'Debug';
      if SCInputQuery(PlainCaption(SRes(@SCmdViewDesktopsSave)), SRes(@SPromptDesktopName), Name) then
      begin
        SaveDesktop(Name);
        BuildMenu;
      end;
    end
  else if AId = 'view.desktops.delete' then Result := procedure begin DeleteDesktopsDialog; end
  else if AId = 'refactor.extractSuperclass' then
    Result := procedure
    begin
      var Name := 'TBase';
      if Assigned(ActiveEditor) and SCInputQuery(PlainCaption(SRes(@SCmdRefactorExtractSuperclass)), SRes(@SPromptClassName), Name) then
        ExtractSuperclass(ActiveEditor, Trim(Name));
    end
  else if AId = 'refactor.pullMembersUp' then Result := procedure begin MoveMember(ActiveEditor, True); end
  else if AId = 'refactor.pushMembersDown' then Result := procedure begin MoveMember(ActiveEditor, False); end
  else if AId = 'refactor.introduceField' then
    Result := procedure
    begin
      var Name := 'FValue';
      if Assigned(ActiveEditor) and ActiveEditor.SelectionAvailable and
        SCInputQuery(PlainCaption(SRes(@SCmdRefactorIntroduceField)), SRes(@SPromptVariableName), Name) then
        IntroduceField(ActiveEditor, Trim(Name));
    end
  else if AId = 'refactor.safeDelete' then Result := procedure begin SafeDelete(ActiveEditor); end
  else if AId = 'edit.flipChildren.all' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.FlipChildren(True); end
  else if AId = 'edit.flipChildren.selected' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.FlipChildren(False); end
  else if AId = 'edit.lockControls' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.Locked := not ActiveDesign.Designer.Locked; end
  { the Edit menu works on what is in front: the design, else the code }
  else if AId = 'edit.undo' then Result := procedure begin if Assigned(ActiveDesign) then UndoDesign(ActiveDesign) else if Assigned(ActiveEditor) then ActiveEditor.DoUndo; end
  else if AId = 'edit.redo' then Result := procedure begin if Assigned(ActiveDesign) then RedoDesign(ActiveDesign) else if Assigned(ActiveEditor) then ActiveEditor.DoRedo; end
  else if AId = 'edit.cut' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.CutSelection else if Assigned(ActiveEditor) then ActiveEditor.CutToClipboard; end
  else if AId = 'edit.copy' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.CopySelection else if Assigned(ActiveEditor) then ActiveEditor.CopyToClipboard; end
  else if AId = 'edit.paste' then Result := procedure begin if Assigned(ActiveDesign) then ActiveDesign.Designer.PasteSelection else if Assigned(ActiveEditor) then ActiveEditor.PasteFromClipboard; end
  else if AId = 'edit.selectAll' then Result := procedure begin if Assigned(ActiveDesign) then SelectAllInDesign(ActiveDesign) else if Assigned(ActiveEditor) then ActiveEditor.SelectAll; end
  else if AId = 'edit.delete' then
    Result := procedure
      begin
        if Assigned(ActiveDesign) then ActiveDesign.Designer.DeleteSelected
        else if Assigned(ActiveEditor) then ActiveEditor.DeleteSelection;
      end
  { Search: the editor's find window }
  else if AId = 'search.find' then Result := procedure begin if Assigned(ActiveEditor) then ActiveEditor.ExecuteFind(fdFind); end
  else if AId = 'search.replace' then Result := procedure begin if Assigned(ActiveEditor) then ActiveEditor.ExecuteFind(fdReplace); end
  else if AId = 'refactor.declareVariable' then Result := procedure begin DeclareCommand(False); end
  else if AId = 'refactor.declareField' then Result := procedure begin DeclareCommand(True); end
  else if (AId = 'search.findSymbol') or (AId = 'search.browseSymbol') then Result := procedure begin FindSymbolCommand; end
  else if AId = 'refactor.rename' then Result := procedure begin RenameCommand; end
  else if AId = 'refactor.findUnit' then Result := procedure begin FindUnitCommand; end
  else if AId = 'search.findOriginalSymbol' then Result := procedure begin GoToDeclaration; end
  else if AId = 'search.incremental' then Result := procedure begin if Assigned(ActiveEditor) then ActiveEditor.ExecuteFind(fdFind); end
  else if AId = 'search.findInFiles' then Result := procedure begin FindInFilesDialog; end
  else if AId = 'search.again' then Result := procedure begin if Assigned(ActiveEditor) then ActiveEditor.ExecuteFind(fdFindNext); end
  else if AId = 'search.goToLine' then Result := procedure begin GoToLineAsked; end
  else if AId = 'file.close' then Result := procedure begin CloseActive; end
  else if AId = 'view.welcomePage' then Result := procedure begin ShowWelcome; end
  else if AId = 'view.units' then Result := procedure begin ViewUnits; end
  else if AId = 'view.forms' then Result := procedure begin ViewForms; end
  else if AId = 'file.closeAll' then Result := procedure begin CloseAll; end
  else if AId = 'file.saveAs' then Result := procedure begin SaveActiveAs; end
  else if AId = 'file.new.unit' then Result := procedure begin NewUnit; end
  else if AId = 'file.new.form' then Result := procedure begin NewForm; end
  else if (AId = 'file.new.vclApp') or (AId = 'project.addNewProject') then Result := procedure begin NewVclApplication; end
  else if AId = 'file.new.consoleApp' then Result := procedure begin NewConsoleApplication; end
  else if AId = 'project.clean' then Result := procedure begin CleanProject(False); end
  else if AId = 'project.clearUnitCache' then Result := procedure begin CleanProject(True); end
  else if AId = 'search.goToDefinition' then Result := procedure begin GoToDeclaration; end
  else if AId = 'search.goToImplementation' then Result := procedure begin GoToImplementation; end
  else if AId = 'view.desktops.startup' then Result := procedure begin StartupDesktopDialog; end
  else if AId = 'view.desktops.setDebug' then Result := procedure begin DebugDesktopDialog; end
  else if AId = 'view.componentList' then
    { Delphi 7's Component List (d7studio's): the palette's components by name, the chosen one put on the form }
    Result := procedure
      begin
        var Classes_: TArray<TClass> := nil;
        var Names := TStringList.Create;
        try
          Names.Sorted := True;
          for var PaletteClass in Palette.AllClasses do
            if not Palette.IsHidden(PaletteClass) then
              Names.AddObject(PaletteClass.ClassName, TObject(PaletteClass));
          var Shown: TArray<string> := nil;
          for var Index := 0 to Names.Count - 1 do
          begin
            Shown := Shown + [Names[Index]];
            Classes_ := Classes_ + [TClass(Names.Objects[Index])];
          end;
          var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdViewComponentList)), Shown);
          if (Chosen >= 0) and (Chosen <= High(Classes_)) then
            PalettePlace(Palette, Classes_[Chosen]);
        finally
          Names.Free;
        end;
      end
  else if AId = 'file.openFavorite.properties' then Result := procedure begin FavoritesDialog; end
  else if AId = 'file.new.frame' then Result := procedure begin NewFrame; end
  else if AId = 'file.new.dataModule' then Result := procedure begin NewDataModule; end
  else if AId = 'project.addToRepository' then
    Result := procedure
      begin
        { the shown form, else the unit of the shown tab when it has one }
        var FormFile := if Assigned(ActiveDesign) then ActiveDesign.FileName else
          if Assigned(Tabs.ActivePage) and (Tabs.ActivePage.Hint <> '') then ChangeFileExt(Tabs.ActivePage.Hint, '.form') else '';
        if not FileExists(FormFile) then
          Exit;
        var Title := ChangeFileExt(ExtractFileName(FormFile), '');
        if SCInputQuery(PlainCaption(SRes(@SCmdProjectAddToRepository)), SRes(@SPromptRepositoryTitle), Title) then
          AddToRepository(FormFile, Title);
      end
  else if AId = 'view.assistant' then Result := procedure begin StartAssistant; end
  { Delphi's Install Packages: the list, each one on or off, Add, Remove (the package manager too) }
  else if (AId = 'component.installPackages') or (AId = 'tools.packageManager') then
    Result := procedure begin InstallPackagesDialog; end
  else if AId = 'component.createTemplate' then
    Result := procedure
      begin
        if (ActiveDesign = nil) or (ActiveDesign.Designer.Selected = nil) then
          Exit;
        var TemplateName := ActiveDesign.Designer.Selected.ClassName + 'Template';
        if SCInputQuery(PlainCaption(SRes(@SCmdComponentCreateTemplate)), SRes(@SPromptTemplateName), TemplateName) then
          CreateComponentTemplate(ActiveDesign, TemplateName);
      end
  else if AId = 'view.debug.callStack' then Result := procedure begin ShowBottomPanel('callstack'); end
  else if AId = 'view.debug.localVariables' then Result := procedure begin ShowBottomPanel('locals'); end
  else if AId = 'view.debug.watches' then Result := procedure begin ShowBottomPanel('watches'); end
  else if AId = 'view.debug.breakpoints' then Result := procedure begin ShowBottomPanel('breakpoints'); end
  else if AId = 'run.toCursor' then Result := procedure begin RunToCursor; end
  else if AId = 'run.untilReturn' then
    Result := procedure
    begin
      if DebugRunning and DebugPaused then
      begin
        DebugPaused := False;
        ExecutionFile := '';
        DebugSend('{"cmd":"out"}');
      end;
    end
  else if AId = 'run.showExecutionPoint' then
    Result := procedure
    begin
      if DebugPaused and FileExists(ExecutionFile) then
      begin
        var Place: TCodePlace;
        Place.FileName := ExecutionFile;
        Place.Line := ExecutionLine;
        Place.Column := 1;
        GoToPlace(Place);
      end;
    end
  else if AId = 'run.addWatch' then
    Result := procedure
    begin
      var Expression := ExpressionAtCaret;
      if SCInputQuery(PlainCaption(SRes(@SCmdRunAddWatch)), SRes(@SPromptExpression), Expression) then
        AddWatch(Expression);
    end
  else if AId = 'run.evaluate' then
    Result := procedure
    begin
      { Delphi's Evaluate: the answer in the messages }
      var Expression := ExpressionAtCaret;
      if SCInputQuery(PlainCaption(SRes(@SCmdRunEvaluate)), SRes(@SPromptExpression), Expression) and DebugPaused then
      begin
        var Assignment := Pos(':=', Expression);
        if Assignment > 0 then
          Log(Trim(Copy(Expression, 1, Assignment - 1)) + ' = ' + DebugAssign(Copy(Expression, 1, Assignment - 1),
            Copy(Expression, Assignment + 2, MaxInt)))
        else
          Log(Expression + ' = ' + DebugEvaluate(Expression));
      end;
    end
  else if AId = 'view.bookmarks' then Result := procedure begin ShowBookmarks; end
  else if AId = 'view.findResults' then Result := procedure begin ShowBottomPanel('search'); end
  else if AId = 'view.messageInfo' then
    Result := procedure begin RefreshMessageInfo; ShowBottomPanel('messageInfo'); end
  else if AId = 'view.messages' then
    { Delphi's Messages: the build's messages when there are some, else the output }
    Result := procedure begin if Length(FDiagnostics) > 0 then ShowBottomPanel('errors') else ShowBottomPanel('output'); end
  else if AId = 'view.terminal' then Result := procedure begin ShowTerminal; end
  else if AId = 'view.zoomIn' then Result := procedure begin ZoomActive(1); end
  else if AId = 'view.zoomOut' then Result := procedure begin ZoomActive(-1); end
  else if AId = 'view.zoomReset' then Result := procedure begin ZoomActive(0); end
  else if AId = 'view.zoomFit' then Result := procedure begin ZoomActive(2); end
  { Delphi's Format Source (Ctrl+D): the Pascal file in front, white space only (Insight.Format), one undo step }
  else if AId = 'tools.importDelphiSettings' then Result := procedure begin ImportDelphiSettings; end
  else if AId = 'project.formatSources' then
    Result := procedure begin if FFolder <> '' then FormatSources(FFolder, True); end
  else if AId = 'edit.formatSource' then
    Result := procedure
      begin
        var Editor := ActiveEditor;
        if (Editor = nil) or (Tabs.ActivePage = nil) or not ',.pas,.dpr,.dpk,.inc,.lpr,.pp,'.Contains(
          ',' + LowerCase(ExtractFileExt(Tabs.ActivePage.Hint)) + ',') then
          Exit;
        var Formatted: string;
        if not FormatPascalChecked(Editor.Text, FormatOptionsFor(Tabs.ActivePage.Hint), Formatted) then
        begin
          Log(SRes(@SFormatUnsafe, [ExtractFileName(Tabs.ActivePage.Hint)]));
          Exit;
        end;
        if Formatted.Replace(#13#10, #10).TrimRight = Editor.Text.Replace(#13#10, #10).TrimRight then
          Exit;
        var Caret := Editor.TextPosition;
        ReplaceEditorText(Editor, Formatted.TrimRight([#13, #10]));
        Editor.TextPosition := Caret;
      end
  { the editors' minimap and word wrap: on or off for every open editor and the ones opened after }
  else if AId = 'view.minimap' then
    Result := procedure
      begin
        EditorsMinimap := not EditorsMinimap;
        ApplyEditorView;
      end
  else if AId = 'view.stickyScroll' then
    Result := procedure
      begin
        EditorsStickyScroll := not EditorsStickyScroll;
        ApplyEditorView;
      end
  else if AId = 'view.parameterNames' then
    Result := procedure
      begin
        EditorsParameterNames := not EditorsParameterNames;
        ApplyEditorView;
      end
  else if AId = 'view.codeLens' then
    Result := procedure
      begin
        EditorsCodeLens := not EditorsCodeLens;
        ApplyEditorView;
      end
  else if AId = 'view.wordWrap' then
    Result := procedure
      begin
        EditorsWordWrap := not EditorsWordWrap;
        ApplyEditorView;
      end
  else if AId = 'view.toggleFormUnit' then Result := procedure begin ToggleFormUnit; end
  else if AId = 'project.options' then Result := procedure begin ProjectOptionsDialog; end
  else if AId = 'project.defaultOptions' then Result := procedure begin DefaultProjectOptionsDialog; end
  else if (AId = 'project.configuration.debug') or (AId = 'project.configuration.release') then
    Result := procedure
      begin
        if FFolder <> '' then
          SetActiveConfiguration(FFolder, if AId = 'project.configuration.debug' then 'Debug' else 'Release');
      end
  else if AId = 'tools.options' then Result := procedure begin OptionsDialog; end
  else if AId = 'tools.editorOptions' then Result := procedure begin OptionsDialog(2); end
  else if AId = 'tools.formatterOptions' then Result := procedure begin OptionsDialog(4); end
  else if AId = 'tools.debuggerOptions' then Result := procedure begin OptionsDialog(5); end
  else if AId = 'tools.configureTools' then Result := procedure begin ConfigureToolsDialog; end
  else if AId = 'project.resources' then Result := procedure begin ResourcesDialog; end
  else if AId = 'tools.language.korean' then Result := procedure begin SetLanguage('ko'); end
  else if (AId = 'tools.keymap.default') or (AId = 'tools.keymap.visualStudio') then
    Result := procedure
      begin
        var Wanted := if AId = 'tools.keymap.visualStudio' then 'visualStudio' else '';
        ApplyKeymap(Wanted);
        Options.Keymap := Wanted;
        SaveOptions;
      end
  else if AId = 'tools.language.english' then Result := procedure begin SetLanguage('en'); end;
  { a refactoring that changes the editor's text: its preview first (not rename - it has its own -, nor the ones
    that touch files or only switch a mode) }
  if Assigned(Result) and AId.StartsWith('refactor.') and not ((AId = 'refactor.rename') or (AId = 'refactor.renameUnit') or
    (AId = 'refactor.syncEdit') or (AId = 'refactor.move')) then
  begin
    var Inner := Result;
    Result := procedure
      begin
        var Editor := ActiveEditor;
        var Before := if Assigned(Editor) then Editor.Text else '';
        Inner();
        if Assigned(Editor) and (Editor = ActiveEditor) and (Editor.Text <> Before) then
          ConfirmRefactoring(Editor, Before);
      end;
  end;
end;

function TIdeShell.ChangedLines(const ABefore, AAfter: string): TArray<string>;
begin
  Result := nil;
  var Old := ABefore.Replace(#13#10, #10).Split([#10]);
  var New := AAfter.Replace(#13#10, #10).Split([#10]);
  var Head := 0;
  while (Head < Length(Old)) and (Head < Length(New)) and (Old[Head] = New[Head]) do
    Inc(Head);
  var OldTail := High(Old);
  var NewTail := High(New);
  while (OldTail >= Head) and (NewTail >= Head) and (Old[OldTail] = New[NewTail]) do
  begin
    Dec(OldTail);
    Dec(NewTail);
  end;
  for var Index := Head to OldTail do
    Result := Result + [Format('%5d - %s', [Index + 1, Old[Index]])];
  for var Index := Head to NewTail do
    Result := Result + [Format('%5d + %s', [Index + 1, New[Index]])];
end;

function TIdeShell.ConfirmRefactoring(AEditor: TSCCodeEditor; const ABefore: string): Boolean;
begin
  Result := True;
  { unattended (a test, a script through the open API): no dialog }
  if Assigned(UI.Forms.Application) and UI.Forms.Application.Unattended then
    Exit;
  var Dialog := ModalDialog(SRes(@SRefactorPreview), 640, 400);
  try
    var Changes := TListBox.Create(Dialog);
    Changes.Parent := Dialog;
    Changes.Align := alClient;
    Changes.Font.Name := 'Consolas';
    for var Line in ChangedLines(ABefore, AEditor.Text) do
      Changes.Items.Add(Line);
    DialogButtons(Dialog);
    Result := Dialog.ShowModal = mrOk;
  finally
    Dialog.Free;
  end;
  if not Result then
    ReplaceEditorText(AEditor, ABefore);
end;

procedure TIdeShell.ApplicationMessage(var Msg: Win32.UI.WindowsAndMessaging.MSG; var Handled: Boolean);
begin
  if (Msg.message <> WM_DROPFILES) or (Msg.hwnd <> Handle) then
    Exit;
  Handled := True;
  var Drop := Win32.UI.Shell.HDROP(Msg.wParam);
  var Files: TArray<string> := nil;
  var Count := Win32.UI.Shell.DragQueryFileW(Drop, $FFFFFFFF, nil, 0);
  for var Index := 0 to Integer(Count) - 1 do
  begin
    var Buffer: array[0..MAX_PATH] of WideChar;
    if Win32.UI.Shell.DragQueryFileW(Drop, Index, @Buffer[0], MAX_PATH) > 0 then
      Files := Files + [string(PWideChar(@Buffer[0]))];
  end;
  var At: TPoint;
  Win32.UI.Shell.DragQueryPoint(Drop, At);
  Win32.UI.Shell.DragFinish(Drop);
  Winapi.Windows.ClientToScreen(Handle, At);
  DropFiles(Files, At);
end;

procedure TIdeShell.DropFiles(const AFiles: TArray<string>; const AScreenPoint: TPoint);
begin
  var OnTree := Tree.ScreenToPixels(AScreenPoint);
  var TreeScale := UI.Controls.TControl(Tree).WindowControl.Scale;
  if (FFolder <> '') and (OnTree.X >= 0) and (OnTree.Y >= 0) and (OnTree.X < Round(Tree.Width * TreeScale)) and
    (OnTree.Y < Round(Tree.Height * TreeScale)) and Tree.Visible then
    AddFilesToProject(AFiles)
  else
    for var FileName in AFiles do
      if FileExists(FileName) then
        OpenFile(FileName);
end;

function TIdeShell.ReopenMenuItem: TSCMenuItem;
begin
  Result := nil;
  if (Menu = nil) or (Menu.Items.Count = 0) then
    Exit;
  var FileMenu := Menu.Items[0];
  for var Index := 0 to FileMenu.Items.Count - 1 do
    if PlainCaption(FileMenu.Items[Index].Caption) = PlainCaption(SRes(@SCmdFileReopen)) then
      Exit(FileMenu.Items[Index]);
end;

function TIdeShell.FavoriteMenuItem: TSCMenuItem;
begin
  Result := nil;
  if (Menu = nil) or (Menu.Items.Count = 0) then
    Exit;
  var FileMenu := Menu.Items[0];
  for var Index := 0 to FileMenu.Items.Count - 1 do
    if PlainCaption(FileMenu.Items[Index].Caption) = PlainCaption(SRes(@SCmdFileOpenFavorite)) then
      Exit(FileMenu.Items[Index]);
end;

procedure TIdeShell.FavoriteMenuPopup(Sender: TObject);
begin
  var Item := FavoriteMenuItem;
  if Item = nil then
    Exit;
  Item.Items.Clear;
  for var Folder in Options.FavoriteProjects.Split(['|'], TStringSplitOptions.ExcludeEmpty) do
    Item.AddItem(Folder, ClickWith(Folder, procedure(AFolder: string)
      begin
        if DirectoryExists(AFolder) then
          OpenFolder(AFolder);
      end));
  if Item.Items.Count > 0 then
    Item.AddSeparator;
  Item.AddItem(SRes(@SCmdFileOpenFavoriteProperties), MenuClickOf('file.openFavorite.properties'));
end;

procedure TIdeShell.FavoritesDialog;
begin
  { the favorites and the open project, checked: a favorite }
  var Folders := Options.FavoriteProjects.Split(['|'], TStringSplitOptions.ExcludeEmpty);
  var Favorites := Length(Folders);
  var OpenListed := False;
  for var Folder in Folders do
    OpenListed := OpenListed or SameText(Folder, FFolder);
  if (FFolder <> '') and not OpenListed then
    Folders := Folders + [FFolder];
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdFileOpenFavorite)), 480, 340);
  try
    var Boxes := TListBox.Create(Dialog);
    Boxes.Parent := Dialog;
    Boxes.Align := alClient;
    Boxes.ShowCheckBoxes := True;
    for var Index := 0 to High(Folders) do
    begin
      Boxes.Items.Add(Folders[Index]);
      Boxes.Items[Index].Checked := Index < Favorites;
    end;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    var Kept: TArray<string> := nil;
    for var Index := 0 to High(Folders) do
      if Boxes.Items[Index].Checked then
        Kept := Kept + [Folders[Index]];
    Options.FavoriteProjects := string.Join('|', Kept);
    SaveOptions;
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.WindowMenuItem: TSCMenuItem;
begin
  Result := nil;
  for var Index := 0 to Menu.Items.Count - 1 do
    if PlainCaption(Menu.Items[Index].Caption) = PlainCaption(SRes(@SCmdWindow)) then
      Exit(Menu.Items[Index]);
end;

function TIdeShell.WindowOwnItems: Integer;
begin
  { the main menu's entries under Window (IdeMenus), their separators too }
  Result := 0;
  var Inside := False;
  for var Entry in MenuEntries do
    if Entry.Level = 0 then
      Inside := Entry.Id = 'window'
    else if Inside and (Entry.Level = 1) then
      Inc(Result);
end;

procedure TIdeShell.WindowMenuPopup(Sender: TObject);
begin
  var Item := WindowMenuItem;
  if Item = nil then
    Exit;
  { the menu's own commands stay (New Edit Window, Next Window, Window List); the tabs after them are made again }
  var Own := WindowOwnItems;
  while Item.Items.Count > Own do
    Item.Items.Delete(Item.Items.Count - 1);
  if Tabs.PageCount = 0 then
    Exit;
  Item.AddSeparator;
  for var PageIndex := 0 to Tabs.PageCount - 1 do
  begin
    var Page := Tabs.Pages[PageIndex];
    var Title := StringReplace(Page.Caption, '&', '&&', [rfReplaceAll]);
    if PageIndex < 9 then
      Title := '&' + IntToStr(PageIndex + 1) + ' ' + Title;
    var Chosen := Item.AddItem(Title, ClickWithObject(Page, procedure(AChosen: TObject)
      begin
        Tabs.ActivePage := TPageTabSheet(AChosen);
      end));
    Chosen.RadioItem := True;
    Chosen.Checked := Page = Tabs.ActivePage;
  end;
end;

procedure TIdeShell.ReopenMenuPopup(Sender: TObject);
begin
  var Item := ReopenMenuItem;
  if Item = nil then
    Exit;
  Item.Items.Clear;
  var Recent := RecentProjects;
  if Length(Recent) = 0 then
  begin
    Item.AddItem(SRes(@SCmdFileReopenEmpty), nil).Enabled := False;
    Exit;
  end;
  for var Folder in Recent do
    Item.AddItem(Folder, ClickWith(Folder, procedure(AFolder: string)
      begin
        if DirectoryExists(AFolder) then
          OpenFolder(AFolder);
      end));
end;

function TIdeShell.AddFilesToProject(const AFiles: TArray<string>): Integer;
begin
  Result := 0;
  if FFolder = '' then
    Exit;
  for var Source in AFiles do
  begin
    var Target := TPath.Combine(FFolder, ExtractFileName(Source));
    if not FileExists(Source) or SameText(ExpandFileName(Source), ExpandFileName(Target)) or FileExists(Target) then
      Continue;
    TFile.Copy(Source, Target);
    { a unit's form comes with it }
    var SourceForm := ChangeFileExt(Source, '.form');
    if SameText(ExtractFileExt(Source), '.pas') and FileExists(SourceForm) and
      not FileExists(ChangeFileExt(Target, '.form')) then
      TFile.Copy(SourceForm, ChangeFileExt(Target, '.form'));
    Inc(Result);
  end;
  if Result > 0 then
    OpenFolder(FFolder);
end;

procedure TIdeShell.ChooseFile;
begin
  var FileDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
  try
    FileDialog.InitialDir := FFolder;
    if FileDialog.Execute(Handle) then
      OpenFile(FileDialog.FileName);
  finally
    FileDialog.Free;
  end;
end;

{ Delphi's settings over the options (the parts asked for, what Delphi had set) }
procedure DelphiOverOptions(const ASettings: TDelphiSettings; const AParts: TArray<Boolean>; var AOptions: TIdeOptions);
begin
  if AParts[0] then
  begin
    if ASettings.EditorFont <> '' then
      AOptions.EditorFont := ASettings.EditorFont;
    if ASettings.EditorFontSize > 0 then
      AOptions.EditorFontSize := ASettings.EditorFontSize;
    if ASettings.TabWidth > 0 then
      AOptions.TabWidth := ASettings.TabWidth;
  end;
  if AParts[1] then
  begin
    if ASettings.GridSize > 0 then
      AOptions.GridSize := ASettings.GridSize;
    if ASettings.ShowGrid <> '' then
      AOptions.ShowGrid := ASettings.ShowGrid = 'True';
    if ASettings.Guidelines <> '' then
      AOptions.SnapLines := ASettings.Guidelines = 'True';
    if ASettings.ShowNonVisual <> '' then
      AOptions.ShowNonVisual := ASettings.ShowNonVisual = 'True';
  end;
  if AParts[2] then
  begin
    if ASettings.Theme <> '' then
      AOptions.Theme := ASettings.Theme;
    if ASettings.UIFont <> '' then
      AOptions.UIFont := ASettings.UIFont;
    if ASettings.UIFontSize > 0 then
      AOptions.UIFontSize := ASettings.UIFontSize;
  end;
end;

procedure TIdeShell.ApplyDelphiSettings(const ASettings: TDelphiSettings; const AParts: TArray<Boolean>);
begin
  DelphiOverOptions(ASettings, AParts, Options);
  { the Tools menu: Delphi's items not there yet (by title) }
  if AParts[3] then
  begin
    for var Tool in ASettings.Tools do
    begin
      var Known := False;
      for var Have in ExternalTools do
        Known := Known or SameText(Have.Title, Tool.Title);
      if not Known then
      begin
        var Added := Default(TExternalTool);
        Added.Title := Tool.Title;
        Added.Program_ := Tool.Path;
        Added.Parameters := Tool.Params;
        ExternalTools := ExternalTools + [Added];
      end;
    end;
    SaveExternalTools;
  end;
  { the recent projects: their folders (the latest first stays first) }
  if AParts[4] then
    for var Index := High(ASettings.Projects) downto 0 do
      if DirectoryExists(ExtractFilePath(ASettings.Projects[Index])) then
        AddRecent(ExcludeTrailingPathDelimiter(ExtractFilePath(ASettings.Projects[Index])));
  SaveOptions;
  ApplyOptions;
  if Options.Theme <> (if SCTheme.IsDarkTheme then 'dark' else 'light') then
    ApplyColorScheme;
  Log(SRes(@SImportDelphiDone, [ASettings.Version]));
end;

procedure TIdeShell.ImportDelphiSettings;
begin
  var Source := TRegistryValues.Create;
  var Settings: TDelphiSettings;
  try
    Settings := ReadDelphiSettings(Source);
  finally
    Source.Free;
  end;
  if Settings.Version = '' then
  begin
    Log(SRes(@SImportDelphiNone));
    Exit;
  end;
  var YesNo := function(const AFlag: string): string
    begin
      Result := if AFlag = 'True' then SRes(@SImportDelphiOn) else if AFlag = 'False' then SRes(@SImportDelphiOff) else '-';
    end;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdToolsImportDelphiSettings)), 560, 300);
  try
    var Heading := TSCLabel.Create(Dialog);
    Heading.Parent := Dialog;
    Heading.Caption := SRes(@SImportDelphiFrom, [Settings.Version]);
    Heading.SetBounds(16, 12, 520, 20);
    var Texts := [SRes(@SImportDelphiEditor, [Settings.EditorFont, Settings.EditorFontSize, Settings.TabWidth]),
      SRes(@SImportDelphiDesigner, [Settings.GridSize, YesNo(Settings.ShowGrid), YesNo(Settings.Guidelines),
        YesNo(Settings.ShowNonVisual)]),
      { the theme as the Options page names it }
      SRes(@SImportDelphiTheme, [if Settings.Theme = 'dark' then 'Dark' else if Settings.Theme = 'light' then 'Light' else '-',
        Settings.UIFont, Settings.UIFontSize]),
      SRes(@SImportDelphiTools, [Length(Settings.Tools)]),
      SRes(@SImportDelphiProjects, [Length(Settings.Projects)])];
    var Boxes: TArray<TSCCheckBox> := nil;
    for var Index := 0 to High(Texts) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Dialog;
      Box.Caption := Texts[Index];
      Box.SetBounds(16, 44 + Index * 30, 520, 24);
      { what Delphi has: checked; an empty list: not }
      Box.Checked := not (((Index = 3) and (Settings.Tools = nil)) or ((Index = 4) and (Settings.Projects = nil)));
      Boxes := Boxes + [Box];
    end;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    var Parts: TArray<Boolean> := nil;
    for var Box in Boxes do
      Parts := Parts + [Box.Checked];
    ApplyDelphiSettings(Settings, Parts);
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.FormatOptionsFor(const AFileName: string): TFormatOptions;
begin
  Result := Options.FormatOptions;
  { a project's own: .formatter.json in the file's folder or one above it, up to the project's }
  var Folder := ExtractFilePath(ExpandFileName(AFileName));
  { inside the project: up to its folder; else the file's folder only }
  var Project := if FFolder <> '' then IncludeTrailingPathDelimiter(ExpandFileName(FFolder)) else '';
  var Top := if (Project <> '') and SameText(Copy(Folder, 1, Length(Project)), Project) then Project else Folder;
  while (Folder <> '') and SameText(Copy(Folder, 1, Length(Top)), Top) do
  begin
    var Settings := Folder + '.formatter.json';
    if FileExists(Settings) then
    begin
      FormatOptionsFromJson(TFile.ReadAllText(Settings, TEncoding.UTF8), Result);
      Exit;
    end;
    var Parent := ExtractFilePath(ExcludeTrailingPathDelimiter(Folder));
    if SameText(Parent, Folder) then
      Break;
    Folder := Parent;
  end;
end;

function TIdeShell.FormatSources(const AFolder: string; AAsk: Boolean): TArray<Integer>;
begin
  Result := [0, 0, 0];
  var Sources := SearchFiles('*.pas;*.dpr;*.dpk;*.inc', AFolder);
  if Sources = nil then
    Exit;
  if AAsk and (UI.Dialogs.ShowMessageBox(SRes(@SFormatProjectConfirm, [Length(Sources)]), mkConfirmation,
    [mbnYes, mbnNo]) <> IDYES) then
    Exit;
  for var FileName in Sources do
  begin
    var Editor := EditorForFile(FileName);
    var Before := if Assigned(Editor) then Editor.Text else UnitText(FileName);
    var Formatted: string;
    if not FormatPascalChecked(Before, FormatOptionsFor(FileName), Formatted) then
    begin
      Inc(Result[2]);
      Log(SRes(@SFormatUnsafe, [ExtractFileName(FileName)]));
      Continue;
    end;
    if Formatted.Replace(#13#10, #10).TrimRight = Before.Replace(#13#10, #10).TrimRight then
    begin
      Inc(Result[1]);
      Continue;
    end;
    Inc(Result[0]);
    if Assigned(Editor) then
      { open: in the editor (undone there, saved with it) }
      ReplaceEditorText(Editor, Formatted.TrimRight([#13, #10]))
    else
    begin
      { on disk: its byte order mark kept }
      var HadMark := False;
      var Head := TFile.ReadAllBytes(FileName);
      HadMark := (Length(Head) >= 3) and (Head[0] = $EF) and (Head[1] = $BB) and (Head[2] = $BF);
      if HadMark then
        TFile.WriteAllText(FileName, Formatted, TEncoding.UTF8)
      else
        TFile.WriteAllText(FileName, Formatted, TUTF8Encoding.Create(False));
    end;
  end;
  Log(SRes(@SFormatProjectDone, [Result[0], Result[1], Result[2]]));
end;

procedure TIdeShell.FormatOnSave(AEditor: TSCCodeEditor; const AFileName: string);
begin
  if not Options.FormatOnSave or not ',.pas,.dpr,.dpk,.inc,.lpr,.pp,'.Contains(',' + LowerCase(ExtractFileExt(AFileName)) + ',') then
    Exit;
  var Formatted: string;
  if not FormatPascalChecked(AEditor.Text, FormatOptionsFor(AFileName), Formatted) then
  begin
    Log(SRes(@SFormatUnsafe, [ExtractFileName(AFileName)]));
    Exit;
  end;
  if Formatted.Replace(#13#10, #10).TrimRight = AEditor.Text.Replace(#13#10, #10).TrimRight then
    Exit;
  var Caret := AEditor.TextPosition;
  ReplaceEditorText(AEditor, Formatted.TrimRight([#13, #10]));
  AEditor.TextPosition := Caret;
end;

procedure TIdeShell.SaveAll;
begin
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
    begin
      RemoveEmptyHandlers(TSCCodeEditor(Tabs.Pages[Index].Controls[0]), Tabs.Pages[Index].Hint);
      FormatOnSave(TSCCodeEditor(Tabs.Pages[Index].Controls[0]), Tabs.Pages[Index].Hint);
      TSCCodeEditor(Tabs.Pages[Index].Controls[0]).SaveToFile(Tabs.Pages[Index].Hint);
      Log(SRes(@SLogSave, [ExtractFileName(Tabs.Pages[Index].Hint)]));
    end;
  for var Open in Designs do
    if Open.Modified then
      SaveDesign(Open);
  GitRefresh;
end;

// a comment that starts with TODO or DONE (a line comment, a brace or a (* *) one): its text, '' none
function ToDoText(const ALine: string): string;
begin
  Result := '';
  for var Opener in ['//', '{', '(*'] do
  begin
    var At := Pos(Opener, ALine);
    if At = 0 then
      Continue;
    var Rest := TrimLeft(Copy(ALine, At + Length(Opener), MaxInt));
    if Rest.StartsWith('TODO', True) or Rest.StartsWith('DONE', True) then
    begin
      Result := Rest.TrimRight;
      if Result.EndsWith('*)') then
        Result := Copy(Result, 1, Length(Result) - 2).TrimRight
      else if Result.EndsWith('}') then
        Result := Copy(Result, 1, Length(Result) - 1).TrimRight;
      Exit;
    end;
  end;
end;

procedure TIdeShell.RefreshToDo;
begin
  ToDoPlaces := nil;
  ToDoList.Items.BeginUpdate;
  try
    ToDoList.Items.Clear;
    if FFolder = '' then
      Exit;
    for var FileName in SearchFiles('*.pas;*.dpr', FFolder) do
    begin
      var Lines := UnitText(FileName).Replace(#13#10, #10).Split([#10]);
      for var Index := 0 to High(Lines) do
      begin
        var Text := ToDoText(Lines[Index]);
        if Text = '' then
          Continue;
        var Place: TCodePlace;
        Place.FileName := FileName;
        Place.Line := Index + 1;
        Place.Column := 1;
        ToDoPlaces := ToDoPlaces + [Place];
        ToDoList.Items.Add(Format('%s   %s(%d)', [Text, ExtractFileName(FileName), Index + 1]));
      end;
    end;
  finally
    ToDoList.Items.EndUpdate;
  end;
end;

function TIdeShell.NameKind(AEditor: TSCCodeEditor; const AName: string): Char;
begin
  Result := #0;
  if AEditor = nil then
    Exit;
  { made again for another editor, or after a change (EditorChanged lets it go) }
  if (NameKindsEditor <> AEditor) or (NameKinds = nil) then
  begin
    if NameKinds = nil then
    begin
      NameKinds := TStringList.Create;
      NameKinds.Sorted := True;
      NameKinds.Duplicates := dupIgnore;
    end;
    NameKinds.Clear;
    for var Outline in KnownOutlines(AEditor) do
    begin
      for var TypeNode in Outline.Types do
      begin
        NameKinds.Add(UpperCase(TypeNode.Name) + '=t');
        for var Index := 0 to TypeNode.Count - 1 do
        begin
          var Member := TypeNode[Index];
          if Member.Kind = okMethod then
            NameKinds.Add(UpperCase(Member.Name) + '=r')
          else if Member.Kind in [okField, okProperty] then
            NameKinds.Add(UpperCase(Member.Name) + '=f');
        end;
      end;
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Node := Outline.Root[Index];
        if Node.Kind = okRoutine then
          NameKinds.Add(UpperCase(Copy(Node.Name, LastDelimiter('.', Node.Name) + 1, MaxInt)) + '=r');
      end;
    end;
    { the routines' own names: the parameters (in the heading's brackets), the var part, the inline vars }
    for var Names in LocalNames do
      Names.Free;
    LocalNames := nil;
    LocalStarts := nil;
    LocalStops := nil;
    var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
    var Own := ParseOutline(string.Join(#10, Lines));
    try
      for var Index := 0 to Own.Root.Count - 1 do
      begin
        var Body := Own.Root[Index];
        if (Body.Kind <> okRoutine) or (Body.EndLine <= Body.Line) then
          Continue;
        var Text := '';
        for var LineIndex := Body.Line - 1 to Min(Body.EndLine - 1, High(Lines)) do
          Text := Text + Lines[LineIndex] + #10;
        var Names := TStringList.Create;
        Names.Sorted := True;
        Names.Duplicates := dupIgnore;
        var Tokens := Tokenize(Text);
        var Depth := 0;
        var InHeading := True;
        var InVar := False;
        for var At := 0 to High(Tokens) do
        begin
          var Token := Tokens[At];
          if InHeading and (Token.Text = '(') then
            Inc(Depth)
          else if InHeading and (Token.Text = ')') then
            Dec(Depth)
          else if InHeading and (Depth = 0) and (Token.Text = ';') then
            InHeading := False
          else if InHeading and (Depth = 1) and (Token.Kind = tkIdentifier) and (At + 1 <= High(Tokens)) and
            ((Tokens[At + 1].Text = ':') or (Tokens[At + 1].Text = ',')) and not Token.IsWord('const') and not Token.IsWord('var') and
            not Token.IsWord('out') then
            Names.Add(UpperCase(Token.Text))
          else if not InHeading and Token.IsWord('var') then
          begin
            InVar := True;
            { an inline var: its one name }
            if (At + 1 <= High(Tokens)) and (Tokens[At + 1].Kind = tkIdentifier) and (At + 2 <= High(Tokens)) and
              ((Tokens[At + 2].Text = ':') or (Tokens[At + 2].Text = ':=')) then
              Names.Add(UpperCase(Tokens[At + 1].Text));
          end
          else if InVar and (Token.IsWord('begin') or Token.IsWord('const') or Token.IsWord('type') or Token.IsWord('procedure') or
            Token.IsWord('function')) then
            InVar := False
          else if InVar and (Token.Kind = tkIdentifier) and (At + 1 <= High(Tokens)) and
            ((Tokens[At + 1].Text = ':') or (Tokens[At + 1].Text = ',')) then
            Names.Add(UpperCase(Token.Text));
        end;
        LocalStarts := LocalStarts + [Body.Line];
        LocalStops := LocalStops + [Body.EndLine];
        LocalNames := LocalNames + [Names];
      end;
    finally
      Own.Free;
    end;
    NameKindsEditor := AEditor;
  end;
  var At := NameKinds.IndexOfName(UpperCase(AName));
  if At >= 0 then
    Result := NameKinds.ValueFromIndex[At][1];
end;

function TIdeShell.IsLocalName(AEditor: TSCCodeEditor; ALine: Integer; const AName: string): Boolean;
begin
  Result := False;
  NameKind(AEditor, AName);
  { the innermost routine around the line }
  var Best := -1;
  for var Index := 0 to High(LocalStarts) do
    if (LocalStarts[Index] <= ALine + 1) and (LocalStops[Index] >= ALine + 1) and
      ((Best < 0) or (LocalStops[Index] - LocalStarts[Index] < LocalStops[Best] - LocalStarts[Best])) then
      Best := Index;
  Result := (Best >= 0) and (LocalNames[Best].IndexOf(UpperCase(AName)) >= 0);
end;

procedure TIdeShell.EditorTokenColor(const ASender: TObject; const AText: string; const ALine: Integer; const AChar: Integer;
  var AForegroundColor: System.UITypes.TColor; var ABackgroundColor: System.UITypes.TColor; var AStyles: TFontStyles;
  var AUnderline: TTextEditorUnderline; var AUnderlineColor: System.UITypes.TColor);
begin
  { names only (a word of letters, digits and _), by what they are: types teal, routines brown, fields blue }
  if (AText = '') or not CharInSet(AText[1], ['A'..'Z', 'a'..'z', '_']) or not (ASender is TSCCodeEditor) then
    Exit;
  for var Ch in AText do
    if not CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Exit;
  { a routine's own parameter or local: purple (over a field of the same name) }
  if IsLocalName(TSCCodeEditor(ASender), ALine, AText) then
  begin
    AForegroundColor := System.UITypes.TColor($8C3C6E);
    Exit;
  end;
  case NameKind(TSCCodeEditor(ASender), AText) of
    't': AForegroundColor := System.UITypes.TColor($807F00);
    'r': AForegroundColor := System.UITypes.TColor($265E79);
    'f': AForegroundColor := System.UITypes.TColor($801000);
  end;
end;

procedure TIdeShell.ShowDockPanel(const AId: string);
begin
  var Host := HostOfPanel(AId);
  if Assigned(Host) then
  begin
    Host.Docking.SetCollapsed(AId, False);
    Host.Docking.ShowPanel(AId);
  end;
end;

{ a routine's decisions + 1 (McCabe): if, case's branches are not counted apart, while, for, repeat, and, or,
  except's on, the ? of an if expression is an if }
function RoutineComplexity(const AText: string): Integer;
begin
  Result := 1;
  for var Token in Tokenize(AText) do
    if Token.IsWord('if') or Token.IsWord('case') or Token.IsWord('while') or Token.IsWord('for') or Token.IsWord('repeat') or
      Token.IsWord('and') or Token.IsWord('or') or Token.IsWord('on') then
      Inc(Result);
end;

{ Project > Metrics, as RAD Studio's QA Metrics: a unit (its lines, routines, complexity, average maintainability), its
  classes (methods, weighted methods - WMC -, the most complex) and their routines (Insight.Metrics' values), the
  routines without a class under the unit; the worst first. A double click opens the code. }
procedure TIdeShell.ProfileProgram(const AProgram: string; const AArguments: TArray<string>);
begin
  if DebugRunning then
    Exit;
  ProfileEvents.Clear;
  ProfiledProgram := AProgram;
  ProfileTree.RootNodes.Clear;
  ProfileTree.Invalidate;
  ShowBottomPanel('profiler');
  StartDebugger(['profile', AProgram] + AArguments, AProgram);
end;

procedure TIdeShell.ShowProfile;
begin
  { a file as the debug information names it: beside the program, else in the project by its name }
  var Located := function(const AName: string): string
    begin
      Result := '';
      if AName = '' then
        Exit;
      Result := ExpandFileName(ExtractFilePath(ProfiledProgram) + AName);
      if not FileExists(Result) and (FFolder <> '') and FileExists(TPath.Combine(FFolder, ExtractFileName(AName))) then
        Result := TPath.Combine(FFolder, ExtractFileName(AName));
    end;
  var Total := 0;
  for var Line in ProfileEvents do
  begin
    var Event := ParseJsonObject(Line);
    if Event = nil then
      Continue;
    try
      if Event.S['kind'] = 'total' then
        Total := Event.I['samples'];
    finally
      Event.Free;
    end;
  end;
  ProfileTree.RootNodes.BeginUpdate;
  try
    ProfileTree.RootNodes.Clear;
    if Total = 0 then
      Exit;
    { the routines, the most first (as sent) }
    for var Line in ProfileEvents do
    begin
      var Event := ParseJsonObject(Line);
      if Event = nil then
        Continue;
      try
        if Event.S['kind'] = 'routine' then
        begin
          var Node := TTreeNode(ProfileTree.RootNodes.Add);
          Node.Text := Format(SRes(@SProfileRoutine), [Event.S['name'], Event.I['samples'] * 100.0 / Total, Event.I['samples']]);
          Node.Hint := Located(Event.S['file']);
          Node.Tag := Event.I['line'];
          if Node.Hint <> '' then
            Node.SubText := ExtractFileName(Node.Hint) + '(' + IntToStr(Node.Tag) + ')';
        end;
      finally
        Event.Free;
      end;
    end;
    { each line under the routine it is in: the same file, the nearest start above it }
    for var Line in ProfileEvents do
    begin
      var Event := ParseJsonObject(Line);
      if Event = nil then
        Continue;
      try
        if Event.S['kind'] = 'line' then
        begin
          var FileName := Located(Event.S['file']);
          var Owner: TTreeNode := nil;
          for var Index := 0 to ProfileTree.RootNodes.Count - 1 do
          begin
            var Candidate := ProfileTree.RootNodes[Index];
            if SameText(Candidate.Hint, FileName) and (Candidate.Tag <= Event.I['line']) and
              ((Owner = nil) or (Candidate.Tag > Owner.Tag)) then
              Owner := Candidate;
          end;
          if Owner = nil then
            Continue;
          var Child := Owner.AddChild(ExtractFileName(FileName) + '(' + IntToStr(Event.I['line']) + ') — ' +
            FormatFloat('0.0', Event.I['samples'] * 100.0 / Total) + '%');
          Child.Hint := FileName;
          Child.Tag := Event.I['line'];
          if FileExists(FileName) then
          begin
            var Source := TFile.ReadAllLines(FileName);
            if (Child.Tag >= 1) and (Child.Tag <= Length(Source)) then
              Child.SubText := Trim(Source[Child.Tag - 1]);
          end;
        end;
      finally
        Event.Free;
      end;
    end;
    if ProfileTree.RootNodes.Count > 0 then
      ProfileTree.RootNodes[0].Expanded := True;
  finally
    ProfileTree.RootNodes.EndUpdate;
  end;
  ProfileTree.BuildFlatList;
  ProfileTree.Invalidate;
end;

procedure TIdeShell.RefreshMetrics;
type
  TMeasured = record
    Name, ClassName: string;
    Line: Integer;
    Values: TRoutineMetrics;
  end;
begin
  var Limits := TMetricLimits.Default;
  var Invariant := TFormatSettings.Invariant;
  MetricsRows := ['unit,class,routine,line,lines,code lines,comment lines,parameters,complexity,nesting,' +
    'halstead length,halstead vocabulary,halstead volume,halstead difficulty,halstead effort,maintainability'];
  MetricsTree.RootNodes.BeginUpdate;
  var ClassBases := TStringList.Create;
  var UnitUses := TStringList.Create;
  try
    MetricsTree.RootNodes.Clear;
    if FFolder = '' then
      Exit;
    { the project's classes and their first base (lower case), its units' used units (',a,b,') }
    var AllFiles := SearchFiles('*.pas;*.dpr', FFolder);
    for var FileName in AllFiles do
    begin
      var Outline := Outlines.Outline(FileName, UnitText(FileName));
      for var TypeNode in Outline.Types do
        if TypeNode.Kind = okClass then
        begin
          var Detail := TypeNode.Detail;
          var Base := 'tobject';
          if (Pos('(', Detail) > 0) and (Pos(')', Detail) > Pos('(', Detail)) then
            Base := LowerCase(Trim(Copy(Detail, Pos('(', Detail) + 1, Pos(')', Detail) - Pos('(', Detail) - 1).Split([','])[0]));
          ClassBases.Values[LowerCase(TypeNode.Name)] := Base;
        end;
      var Used := ',';
      for var UsedUnit in Outline.UsedUnits do
        Used := Used + LowerCase(UsedUnit) + ',';
      UnitUses.Values[LowerCase(ChangeFileExt(ExtractFileName(FileName), ''))] := Used;
    end;
    for var FileName in AllFiles do
    begin
      var Lines := UnitText(FileName).Replace(#13#10, #10).Split([#10]);
      var Outline := Outlines.Outline(FileName, string.Join(#10, Lines));
      var Measured: TArray<TMeasured> := nil;
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Body := Outline.Root[Index];
        if (Body.Kind <> okRoutine) or (Body.EndLine <= Body.Line) then
          Continue;
        var Text := '';
        for var LineIndex := Body.Line - 1 to Min(Body.EndLine - 1, High(Lines)) do
          Text := Text + Lines[LineIndex] + #10;
        var Item: TMeasured;
        Item.Name := Body.Name;
        Item.ClassName := if Body.Name.Contains('.') then Copy(Body.Name, 1, Body.Name.LastIndexOf('.')) else '';
        Item.Line := Body.Line;
        Item.Values := MeasureRoutine(Text);
        Measured := Measured + [Item];
      end;
      if Measured = nil then
        Continue;
      { the most complex first }
      for var Outer := 1 to High(Measured) do
        for var Inner := Outer downto 1 do
        begin
          if Measured[Inner].Values.Complexity <= Measured[Inner - 1].Values.Complexity then
            Break;
          var Swap := Measured[Inner];
          Measured[Inner] := Measured[Inner - 1];
          Measured[Inner - 1] := Swap;
        end;
      var UnitName := ChangeFileExt(ExtractFileName(FileName), '');
      var TotalComplexity := 0;
      var TotalMaintainability := 0;
      var Shown := 0;
      for var Item in Measured do
      begin
        Inc(TotalComplexity, Item.Values.Complexity);
        Inc(TotalMaintainability, Item.Values.Maintainability);
        MetricsRows := MetricsRows + [Format('%s,%s,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%s,%s,%s,%d', [UnitName, Item.ClassName,
          Item.Name, Item.Line, Item.Values.Lines, Item.Values.CodeLines, Item.Values.CommentLines, Item.Values.Parameters,
          Item.Values.Complexity, Item.Values.Nesting, Item.Values.Length, Item.Values.Vocabulary,
          FormatFloat('0.0', Item.Values.Volume, Invariant), FormatFloat('0.0', Item.Values.Difficulty, Invariant),
          FormatFloat('0', Item.Values.Effort, Invariant), Item.Values.Maintainability])];
        if not MetricsOutsideOnly or OutsideLimits(Item.Values, Limits) then
          Inc(Shown);
      end;
      if Shown = 0 then
        Continue;
      var UnitNode := TTreeNode(MetricsTree.RootNodes.Add);
      { coupling: the units it uses, the project's units that use it }
      var OwnName := LowerCase(UnitName);
      var UsesCount := Length(UnitUses.Values[OwnName].Split([','], TStringSplitOptions.ExcludeEmpty));
      var UsedBy := 0;
      for var Index := 0 to UnitUses.Count - 1 do
        if (UnitUses.Names[Index] <> OwnName) and UnitUses.ValueFromIndex[Index].Contains(',' + OwnName + ',') then
          Inc(UsedBy);
      UnitNode.Text := Format(SRes(@SMetricsUnit), [ExtractFileName(FileName), Length(Lines), Length(Measured), TotalComplexity,
        TotalMaintainability div Length(Measured), UsesCount, UsedBy]);
      UnitNode.Hint := FileName;
      UnitNode.Tag := 1;
      { the classes in the order their most complex method comes }
      var ClassNodes := TStringList.Create;
      try
        for var Item in Measured do
        begin
          if MetricsOutsideOnly and not OutsideLimits(Item.Values, Limits) then
            Continue;
          var Parent := UnitNode;
          if Item.ClassName <> '' then
          begin
            var Known := ClassNodes.IndexOf(LowerCase(Item.ClassName));
            if Known >= 0 then
              Parent := TTreeNode(ClassNodes.Objects[Known])
            else
            begin
              var Methods := 0;
              var Weighted := 0;
              var Highest := 0;
              for var Other in Measured do
                if SameText(Other.ClassName, Item.ClassName) then
                begin
                  Inc(Methods);
                  Inc(Weighted, Other.Values.Complexity);
                  Highest := Max(Highest, Other.Values.Complexity);
                end;
              { inheritance: the steps to a base outside the project (it counts one: TObject's place), the project's classes
                whose first base it is }
              var Depth := 0;
              var Current := LowerCase(Item.ClassName);
              while (ClassBases.IndexOfName(Current) >= 0) and (Depth < 32) do
              begin
                Inc(Depth);
                Current := ClassBases.Values[Current];
              end;
              if Current <> 'tobject' then
                Inc(Depth);
              var Children := 0;
              for var Index := 0 to ClassBases.Count - 1 do
                if ClassBases.ValueFromIndex[Index] = LowerCase(Item.ClassName) then
                  Inc(Children);
              Parent := UnitNode.AddChild(Format(SRes(@SMetricsClass), [Item.ClassName, Methods, Weighted, Highest, Depth,
                Children]));
              Parent.Hint := FileName;
              Parent.Tag := Item.Line;
              ClassNodes.AddObject(LowerCase(Item.ClassName), Parent);
            end;
          end;
          var Shown_ := Item.Name.Substring(if Item.ClassName <> '' then Item.ClassName.Length + 1 else 0);
          var Node := Parent.AddChild(Format(SRes(@SMetricsRoutine), [Shown_, Item.Values.Complexity, Item.Values.Nesting,
            Item.Values.Lines, Item.Values.CodeLines, Item.Values.CommentLines, Item.Values.Parameters,
            Round(Item.Values.Volume), Item.Values.Difficulty, Item.Values.Maintainability]));
          Node.Hint := FileName;
          Node.Tag := Item.Line;
          { past a limit: bold, its class and unit too }
          if OutsideLimits(Item.Values, Limits) then
          begin
            Node.Bold := True;
            Parent.Bold := True;
            UnitNode.Bold := True;
          end;
        end;
      finally
        ClassNodes.Free;
      end;
    end;
  finally
    ClassBases.Free;
    UnitUses.Free;
    MetricsTree.RootNodes.EndUpdate;
  end;
end;

procedure TIdeShell.ExportMetrics;
begin
  if Length(MetricsRows) <= 1 then
    Exit;
  var SaveDialog := UI.Dialogs.TFileSaveDialog.Create(nil);
  try
    SaveDialog.DefaultExt := 'csv';
    SaveDialog.Filter := 'CSV (*.csv)|*.csv';
    if not SaveDialog.Execute(Handle) then
      Exit;
    TFile.WriteAllText(SaveDialog.FileName, string.Join(sLineBreak, MetricsRows) + sLineBreak, TEncoding.UTF8);
  finally
    SaveDialog.Free;
  end;
end;

procedure TIdeShell.RefreshDependencies;
begin
  DependencyTree.RootNodes.Clear;
  if FFolder = '' then
    Exit;
  { the project's units and what each uses of them }
  var Units := TStringList.Create;
  var Uses_ := TStringList.Create;
  try
    Units.CaseSensitive := False;
    var Files := SearchFiles('*.pas;*.dpr', FFolder);
    for var FileName in Files do
      Units.Add(ChangeFileExt(ExtractFileName(FileName), ''));
    for var FileName in Files do
    begin
      var Outline := Outlines.Outline(FileName, UnitText(FileName));
      var Own := '';
      for var Used in Outline.UsedUnits do
        if Units.IndexOf(Used) >= 0 then
          Own := Own + ',' + LowerCase(Used);
      Uses_.Values[LowerCase(ChangeFileExt(ExtractFileName(FileName), ''))] := Own + ',';
    end;
    for var FileName in Files do
    begin
      var Name := ChangeFileExt(ExtractFileName(FileName), '');
      var Node := TTreeNode(DependencyTree.RootNodes.Add);
      Node.Text := Name;
      Node.Hint := FileName;
      for var Used in Uses_.Values[LowerCase(Name)].Split([','], TStringSplitOptions.ExcludeEmpty) do
      begin
        { a cycle: the used one uses this one back }
        var Back := Pos(',' + LowerCase(Name) + ',', Uses_.Values[Used]) > 0;
        var Child := Node.AddChild(Units[Units.IndexOf(Used)] + (if Back then '   ' + #$2194 else ''));
        for var Other in Files do
          if SameText(ChangeFileExt(ExtractFileName(Other), ''), Used) then
            Child.Hint := Other;
      end;
    end;
  finally
    Uses_.Free;
    Units.Free;
  end;
end;

function TIdeShell.ToolsFile: string;
begin
  Result := ExtractFilePath(RecentFile) + 'tools.json';
end;

procedure TIdeShell.LoadExternalTools;
begin
  ExternalTools := nil;
  if UI.Forms.Application.Unattended or not FileExists(ToolsFile) then
    Exit;
  var Root := TJsonObject.Parse(TFile.ReadAllText(ToolsFile, TEncoding.UTF8)) as TJsonObject;
  try
    var List := Root.A['tools'];
    for var Index := 0 to List.Count - 1 do
    begin
      var Tool: TExternalTool;
      Tool.Title := List.O[Index].S['title'];
      Tool.Program_ := List.O[Index].S['program'];
      Tool.Parameters := List.O[Index].S['parameters'];
      if (Tool.Title <> '') and (Tool.Program_ <> '') then
        ExternalTools := ExternalTools + [Tool];
    end;
  finally
    Root.Free;
  end;
end;

procedure TIdeShell.SaveExternalTools;
begin
  if UI.Forms.Application.Unattended then
    Exit;
  var List := TJsonArray.Create;
  for var Tool in ExternalTools do
    List.Add(JsonObjectOf(['title', Tool.Title, 'program', Tool.Program_, 'parameters', Tool.Parameters]));
  var Root := JsonObjectOf(['tools', List]);
  try
    ForceDirectories(ExtractFilePath(ToolsFile));
    TFile.WriteAllText(ToolsFile, Root.ToJSON, TEncoding.UTF8);
  finally
    Root.Free;
  end;
end;

function TIdeShell.ExpandToolMacros(const AText: string): string;
begin
  var FileName := if Assigned(Tabs.ActivePage) then Tabs.ActivePage.Hint else '';
  var Line := 0;
  var Column := 0;
  if Assigned(ActiveEditor) then
  begin
    Line := ActiveEditor.TextPosition.Line + 1;
    Column := ActiveEditor.TextPosition.Char;
  end;
  Result := AText.Replace('$EDNAME', FileName, [rfReplaceAll, rfIgnoreCase])
    .Replace('$PATH', ExtractFilePath(FileName), [rfReplaceAll, rfIgnoreCase])
    .Replace('$PROJECT', FFolder, [rfReplaceAll, rfIgnoreCase])
    .Replace('$LINE', IntToStr(Line), [rfReplaceAll, rfIgnoreCase])
    .Replace('$COL', IntToStr(Column), [rfReplaceAll, rfIgnoreCase]);
end;

procedure TIdeShell.RunExternalTool(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(ExternalTools)) then
    Exit;
  SaveAll;
  var Tool := ExternalTools[AIndex];
  var Parameters := ExpandToolMacros(Tool.Parameters);
  var Folder := if FFolder <> '' then FFolder else ExtractFilePath(Tool.Program_);
  ShellExecuteW(0, 'open', PWideChar(UnicodeString(Tool.Program_)), PWideChar(UnicodeString(Parameters)),
    PWideChar(UnicodeString(Folder)), SW_SHOWNORMAL);
  Log(Tool.Title + ': ' + Tool.Program_ + ' ' + Parameters);
end;

procedure TIdeShell.ConfigureToolsDialog;
begin
  var Tools_ := Copy(ExternalTools);
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdToolsConfigureTools)), 560, 400);
  try
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 12, 200, 300);
    var Labels := [SRes(@SToolTitle), SRes(@SToolProgram), SRes(@SToolParameters)];
    var Edits: TArray<TSCEdit> := nil;
    for var Index := 0 to 2 do
    begin
      var Caption := TSCLabel.Create(Dialog);
      Caption.Parent := Dialog;
      Caption.Caption := Labels[Index];
      Caption.SetBounds(224, 12 + Index * 60, 320, 20);
      var Edit := TSCEdit.Create(Dialog);
      Edit.Parent := Dialog;
      Edit.SetBounds(224, 34 + Index * 60, 320, 28);
      Edits := Edits + [Edit];
    end;
    var Hint := TSCLabel.Create(Dialog);
    Hint.Parent := Dialog;
    Hint.Caption := '$EDNAME  $PATH  $PROJECT  $LINE  $COL';
    Hint.SetBounds(224, 196, 320, 20);
    var Shown := -1;
    { the edits keep what is typed in the tool shown }
    var Keep := procedure
      begin
        if (Shown >= 0) and (Shown <= High(Tools_)) then
        begin
          Tools_[Shown].Title := Edits[0].Text;
          Tools_[Shown].Program_ := Edits[1].Text;
          Tools_[Shown].Parameters := Edits[2].Text;
          if Shown < List.Items.Count then
            List.Items[Shown].Caption := Tools_[Shown].Title;
        end;
      end;
    var Show := procedure(AIndex: Integer)
      begin
        Keep();
        Shown := AIndex;
        var Tool := if (AIndex >= 0) and (AIndex <= High(Tools_)) then Tools_[AIndex] else Default(TExternalTool);
        Edits[0].Text := Tool.Title;
        Edits[1].Text := Tool.Program_;
        Edits[2].Text := Tool.Parameters;
      end;
    for var Tool in Tools_ do
      List.Items.Add(Tool.Title);
    List.OnSelect := ToolListChangeHandler(List, Show);
    var Add := TSCButton.Create(Dialog);
    Add.Parent := Dialog;
    Add.Caption := SRes(@SToolAdd);
    Add.SetBounds(12, 320, 96, 28);
    Add.OnClick := ToolButtonHandler(procedure
      begin
        Keep();
        var Tool := Default(TExternalTool);
        Tool.Title := 'Tool' + IntToStr(Length(Tools_) + 1);
        Tools_ := Tools_ + [Tool];
        List.Items.Add(Tool.Title);
        List.SelectedIndex := High(Tools_);
        Show(High(Tools_));
      end);
    var Remove := TSCButton.Create(Dialog);
    Remove.Parent := Dialog;
    Remove.Caption := SRes(@SToolRemove);
    Remove.SetBounds(116, 320, 96, 28);
    Remove.OnClick := ToolButtonHandler(procedure
      begin
        if (Shown < 0) or (Shown > High(Tools_)) then
          Exit;
        Delete(Tools_, Shown, 1);
        List.Items.Delete(Shown);
        Shown := -1;
        Show(-1);
      end);
    if Length(Tools_) > 0 then
    begin
      List.SelectedIndex := 0;
      Show(0);
    end;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    Keep();
    ExternalTools := nil;
    for var Tool in Tools_ do
      if (Trim(Tool.Title) <> '') and (Trim(Tool.Program_) <> '') then
        ExternalTools := ExternalTools + [Tool];
    SaveExternalTools;
    BuildMenu;
  finally
    Dialog.Free;
  end;
end;

{ Delphi's files and ours: what Source Files Only keeps }
function IsSourceFile(const AFileName: string): Boolean;
begin
  var Ext := LowerCase(ExtractFileExt(AFileName));
  Result := (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dpk') or (Ext = '.inc') or (Ext = '.form') or (Ext = '.dfm') or
    (Ext = '.rc') or (Ext = '.res') or (Ext = '.groupproj') or SameText(ExtractFileName(AFileName), 'lumi.json');
end;

function IsHiddenPath(const APath: string): Boolean;
begin
  var Attributes := GetFileAttributes(PChar(APath));
  Result := (Attributes <> INVALID_FILE_ATTRIBUTES) and (Attributes and FILE_ATTRIBUTE_HIDDEN <> 0);
end;

procedure TIdeShell.RefreshFileExplorer;

var
  Filter: string;

  { a folder's node with what passes the filter in it (a folder whose name passes: all of it); False: none passed }
  function AddFolder(AParent: TTreeNode; const AFolder: string; ADepth: Integer; var ACount: Integer; AAll: Boolean): Boolean;
  begin
    Result := False;
    if (ADepth > 8) or (ACount > 3000) then
      Exit;
    for var Folder in TDirectory.GetDirectories(AFolder) do
    begin
      var Name := ExtractFileName(Folder);
      if SameText(Name, '.git') then
        Continue;
      { the build output (out, dcu, __history) and hidden folders only when shown }
      if not Options.FilesBuildOutput and (SameText(Name, 'out') or SameText(Name, 'dcu') or SameText(Name, '__history')) then
        Continue;
      if not Options.FilesHidden and (Name.StartsWith('.') or IsHiddenPath(Folder)) then
        Continue;
      var Node := AParent.AddChild(Name);
      { a folder's own path in the tag-less hint's place: its children tell it apart from a file by DirectoryExists }
      Node.Hint := Folder;
      var Whole := AAll or (Filter = '') or Name.ToLower.Contains(Filter);
      if AddFolder(Node, Folder, ADepth + 1, ACount, Whole) or Whole then
      begin
        Result := True;
        if Filter <> '' then
          Node.Expanded := True;
      end
      else
        AParent.Children.Delete(AParent.Children.Count - 1);
    end;
    for var FileName in TDirectory.GetFiles(AFolder) do
    begin
      if not AAll and (Filter <> '') and not ExtractFileName(FileName).ToLower.Contains(Filter) then
        Continue;
      if not Options.FilesHidden and (ExtractFileName(FileName).StartsWith('.') or IsHiddenPath(FileName)) then
        Continue;
      if Options.FilesSourceOnly and not IsSourceFile(FileName) then
        Continue;
      if not Options.FilesBuildOutput and (SameText(ExtractFileExt(FileName), '.o') or SameText(ExtractFileExt(FileName), '.ppu')
        or SameText(ExtractFileExt(FileName), '.dcu')) then
        Continue;
      Inc(ACount);
      var Node := AParent.AddChild(ExtractFileName(FileName));
      Node.Hint := FileName;
      Result := True;
    end;
  end;

begin
  FileTree.RootNodes.Clear;
  if (FFolder = '') or not DirectoryExists(FFolder) then
    Exit;
  Filter := Trim(FileFilter.Text).ToLower;
  var Roots: TArray<string> := [FFolder];
  for var Pinned in Options.FilesPinned.Split([';']) do
    if (Pinned <> '') and DirectoryExists(Pinned) and not SameText(ExcludeTrailingPathDelimiter(Pinned), ExcludeTrailingPathDelimiter(FFolder)) then
      Roots := Roots + [Pinned];
  for var Index := 0 to High(Roots) do
  begin
    var Root := TTreeNode(FileTree.RootNodes.Add);
    Root.Text := ExtractFileName(ExcludeTrailingPathDelimiter(Roots[Index]));
    Root.Hint := Roots[Index];
    var Count := 0;
    AddFolder(Root, Roots[Index], 0, Count, False);
    Root.Expanded := Index = 0;
  end;
  FileTree.Invalidate;
end;

procedure TIdeShell.FileFilterChange(Sender: TObject);
begin
  RefreshFileExplorer;
end;

function TIdeShell.FileNodePath(ANode: TTreeNode): string;
begin
  Result := if Assigned(ANode) then ANode.Hint else '';
end;

procedure TIdeShell.FilesNew(AFolder: Boolean);
begin
  var Selected := FileNodePath(FileTree.SelectedNode);
  var Folder := if DirectoryExists(Selected) then Selected else if Selected <> '' then ExtractFileDir(Selected) else FFolder;
  if Folder = '' then
    Exit;
  var Name := '';
  if not SCInputQuery(PlainCaption(SRes(if AFolder then @SFilesNewFolder else @SFilesNewFile)), SRes(@SPromptFileName), Name) or
    (Trim(Name) = '') then
    Exit;
  var Target := TPath.Combine(Folder, Trim(Name));
  if FileExists(Target) or DirectoryExists(Target) then
    Exit;
  if AFolder then
    ForceDirectories(Target)
  else
  begin
    TFile.WriteAllText(Target, '');
    OpenFile(Target);
  end;
  RefreshFileExplorer;
end;

procedure TIdeShell.FilesRename;
begin
  var Path := FileNodePath(FileTree.SelectedNode);
  if (Path = '') or SameText(ExcludeTrailingPathDelimiter(Path), ExcludeTrailingPathDelimiter(FFolder)) then
    Exit;
  { a unit: Rename Unit (its uses clauses with it) }
  if SameText(ExtractFileExt(Path), '.pas') then
  begin
    var NewUnit := ChangeFileExt(ExtractFileName(Path), '');
    if SCInputQuery(PlainCaption(SRes(@SCmdRefactorRenameUnit)), SRes(@SPromptUnitName), NewUnit) and (Trim(NewUnit) <> '') then
      RenameUnit(Path, Trim(NewUnit));
    RefreshFileExplorer;
    Exit;
  end;
  var NewName := ExtractFileName(ExcludeTrailingPathDelimiter(Path));
  if not SCInputQuery(PlainCaption(SRes(@SFilesRename)), SRes(@SPromptFileName), NewName) or (Trim(NewName) = '') then
    Exit;
  var Target := TPath.Combine(ExtractFileDir(ExcludeTrailingPathDelimiter(Path)), Trim(NewName));
  if FileExists(Target) or DirectoryExists(Target) then
    Exit;
  { an open file: its tab follows }
  var Editor := EditorForFile(Path);
  if RenameFile(Path, Target) and Assigned(Editor) then
    for var Index := 0 to Tabs.PageCount - 1 do
      if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] = Editor) then
      begin
        Tabs.Pages[Index].Hint := Target;
        Tabs.Pages[Index].Caption := ExtractFileName(Target);
      end;
  RefreshFileExplorer;
end;

procedure TIdeShell.FilesDelete;
begin
  var Path := ExcludeTrailingPathDelimiter(FileNodePath(FileTree.SelectedNode));
  if (Path = '') or SameText(Path, ExcludeTrailingPathDelimiter(FFolder)) or not (FileExists(Path) or DirectoryExists(Path)) then
    Exit;
  if UI.Dialogs.ShowMessageBox(Format(SRes(@SFilesDeleteAsk), [ExtractFileName(Path)]), mkConfirmation, [mbnYes, mbnNo]) <> IDYES then
    Exit;
  { to the Recycle Bin (the name twice zero-ended) }
  var From := Path + #0#0;
  var Operation := Default(SHFILEOPSTRUCTW);
  Operation.hwnd := Handle;
  Operation.wFunc := FO_DELETE;
  Operation.pFrom := PWideChar(From);
  Operation.fFlags := FOF_ALLOWUNDO or FOF_NOCONFIRMATION;
  SHFileOperationW(Operation);
  RefreshFileExplorer;
end;

procedure TIdeShell.RefreshFileExplorerKeeping;
begin
  var Opened := TStringList.Create;
  try
    KeepOpened(FileTree.RootNodes, Opened);
    var Selected := FileNodePath(FileTree.SelectedNode);
    RefreshFileExplorer;
    var Reopen: TProc<TTreeNodes> := nil;
    var Found: TTreeNode := nil;
    Reopen := procedure(ANodes: TTreeNodes)
      begin
        for var Index := 0 to ANodes.Count - 1 do
        begin
          var Node := ANodes[Index];
          if (Selected <> '') and SameText(Node.Hint, Selected) then
            Found := Node;
          if Opened.IndexOf(Node.Hint) >= 0 then
          begin
            Node.Expanded := True;
            Reopen(Node.Children);
          end;
        end;
      end;
    Reopen(FileTree.RootNodes);
    Reopen := nil;
    if Assigned(Found) then
      FileTree.SelectNode(Found);
    FileTree.Invalidate;
  finally
    Opened.Free;
  end;
end;

procedure TIdeShell.WatchProjectFiles;
begin
  if not SameText(FilesWatchFolder, FFolder) then
  begin
    if (FilesWatch <> 0) and (FilesWatch <> INVALID_HANDLE_VALUE) then
      Win32.Storage.FileSystem.FindCloseChangeNotification(FilesWatch);
    FilesWatch := 0;
    FilesWatchFolder := FFolder;
    if (FFolder <> '') and DirectoryExists(FFolder) then
      FilesWatch := Win32.Storage.FileSystem.FindFirstChangeNotificationW(PChar(FFolder), True,
        Win32.Storage.FileSystem.FILE_NOTIFY_CHANGE_FILE_NAME or Win32.Storage.FileSystem.FILE_NOTIFY_CHANGE_DIR_NAME);
  end;
  if (FilesWatch = 0) or (FilesWatch = INVALID_HANDLE_VALUE) then
    Exit;
  { signalled: again, and the explorer a moment later (a build or a save makes several changes) }
  if Cardinal(Win32.System.Threading.WaitForSingleObject(FilesWatch, 0)) = 0 then
  begin
    Win32.Storage.FileSystem.FindNextChangeNotification(FilesWatch);
    FilesWatchDue := GetTickCount64 + 400;
  end;
  if (FilesWatchDue <> 0) and (GetTickCount64 >= FilesWatchDue) then
  begin
    FilesWatchDue := 0;
    RefreshFileExplorerKeeping;
  end;
end;

procedure TIdeShell.FilesPin(const AFolder: string);
begin
  if (AFolder = '') or not DirectoryExists(AFolder) then
    Exit;
  for var Pinned in Options.FilesPinned.Split([';']) do
    if SameText(Pinned, AFolder) then
      Exit;
  Options.FilesPinned := if Options.FilesPinned = '' then AFolder else Options.FilesPinned + ';' + AFolder;
  SaveOptions;
  RefreshFileExplorer;
end;

procedure TIdeShell.FilesUnpin(const AFolder: string);
begin
  var Kept: TArray<string> := nil;
  for var Pinned in Options.FilesPinned.Split([';']) do
    if (Pinned <> '') and not SameText(Pinned, AFolder) then
      Kept := Kept + [Pinned];
  Options.FilesPinned := string.Join(';', Kept);
  SaveOptions;
  RefreshFileExplorer;
end;

procedure TIdeShell.FilesLocate(AQuiet: Boolean);
begin
  if Tabs.ActivePage = nil then
    Exit;
  var Wanted := Tabs.ActivePage.Hint;
  if not AQuiet then
  begin
    if FileFilter.Text <> '' then
      FileFilter.Text := '';
    RefreshFileExplorer;
    ShowDockPanel('files');
  end;
  var Search: TFunc<TTreeNode, TTreeNode> := nil;
  Search := function(ANode: TTreeNode): TTreeNode
    begin
      Result := nil;
      if SameText(ANode.Hint, Wanted) then
        Exit(ANode);
      for var Index := 0 to ANode.Children.Count - 1 do
      begin
        Result := Search(ANode.Children[Index]);
        if Assigned(Result) then
        begin
          ANode.Expanded := True;
          Exit;
        end;
      end;
    end;
  for var Index := 0 to FileTree.RootNodes.Count - 1 do
  begin
    var Found := Search(TTreeNode(FileTree.RootNodes[Index]));
    if Assigned(Found) then
    begin
      FileTree.SelectNode(Found);
      FileTree.Invalidate;
      Exit;
    end;
  end;
end;

procedure TIdeShell.FileTreeDblClick(ANode: TTreeNode);
begin
  if (ANode = nil) or (ANode.Hint = '') or not FileExists(ANode.Hint) then
    Exit;
  { the IDE's own kinds in the IDE; anything else in its own program }
  var Extension := LowerCase(ExtractFileExt(ANode.Hint));
  if (Extension = '.pas') or (Extension = '.dpr') or (Extension = '.dpk') or (Extension = '.inc') or (Extension = '.form') or
    (Extension = '.json') or (Extension = '.css') or (Extension = '.md') or (Extension = '.txt') or (Extension = '.diff') then
    OpenFile(ANode.Hint)
  else
    ShellExecuteW(0, 'open', PWideChar(UnicodeString(ANode.Hint)), nil, nil, SW_SHOWNORMAL);
end;

procedure TIdeShell.RefreshClassExplorer;
begin
  ClassTree.RootNodes.Clear;
  if FFolder = '' then
    Exit;
  for var FileName in SearchFiles('*.pas;*.dpr', FFolder) do
  begin
    var Outline := Outlines.Outline(FileName, UnitText(FileName));
    var UnitNode: TTreeNode := nil;
    for var TypeNode in Outline.Types do
    begin
      if not (TypeNode.Kind in [okClass, okInterface, okRecord]) then
        Continue;
      if UnitNode = nil then
      begin
        UnitNode := TTreeNode(ClassTree.RootNodes.Add);
        UnitNode.Text := ExtractFileName(FileName);
        UnitNode.Hint := FileName;
      end;
      var ClassNode := UnitNode.AddChild(TypeNode.Name + TypeNode.Detail.Replace(' ', ''));
      ClassNode.Hint := FileName;
      ClassNode.Tag := TypeNode.Line;
      for var Index := 0 to TypeNode.Count - 1 do
      begin
        var Member := TypeNode[Index];
        if not (Member.Kind in [okField, okMethod, okProperty]) then
          Continue;
        var MemberNode := ClassNode.AddChild(Member.Name + (if Member.Detail <> '' then
          (if Member.Kind = okMethod then Member.Detail else ': ' + Member.Detail) else ''));
        MemberNode.Hint := FileName;
        MemberNode.Tag := Member.Line;
      end;
    end;
  end;
end;

{ a lens's click: the caret on the routine's name, then Find References (made in a call of its own: one closure
  per lens) }
function CodeLensClick(AShell: TIdeShell; AEditor: TSCCodeEditor; ALine, AColumn: Integer): TProc;
begin
  Result := procedure
    begin
      AEditor.TextPosition := GetPosition(AColumn, ALine);
      ExecuteCommand('search.findReferences');
    end;
end;

function TIdeShell.ProjectSources: TArray<TSourceText>;
begin
  Result := nil;
  if FFolder = '' then
    Exit;
  for var FileName in SearchFiles('*.pas;*.dpr', FFolder) do
  begin
    var Source: TSourceText;
    Source.FileName := FileName;
    Source.Text := UnitText(FileName);
    Result := Result + [Source];
  end;
end;

{ the word of a qualified name after its last dot }
function LastNamePart(const AName: string): string;
begin
  Result := Copy(AName, AName.LastIndexOf('.') + 2, MaxInt);
end;

{ does a body line (from ALine to AEndLine, 1-based, header excluded) of ALines call ACallee: a whole word, not on a
  routine header }
function BodyCalls(const ALines: TArray<string>; ALine, AEndLine: Integer; const ACallee: string): Boolean;
begin
  Result := False;
  for var LineIndex := ALine to Min(AEndLine - 1, High(ALines)) do
  begin
    var Code := ALines[LineIndex];
    if Code.Contains('procedure ') or Code.Contains('function ') then
      Continue;
    var At := Pos(LowerCase(ACallee), LowerCase(Code));
    while At > 0 do
    begin
      var Before := if At > 1 then Code[At - 1] else ' ';
      var After := if At + Length(ACallee) <= Length(Code) then Code[At + Length(ACallee)] else ' ';
      if not CharInSet(Before, ['A'..'Z', 'a'..'z', '0'..'9', '_']) and
        not CharInSet(After, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
        Exit(True);
      At := Pos(LowerCase(ACallee), LowerCase(Code), At + 1);
    end;
  end;
end;

procedure TIdeShell.ShowCallHierarchy(const AName: string; ACallees: Boolean);
var
  Sources: TArray<TSourceText>;
  Visited: TStringList;

  procedure AddCallers(AParent: TTreeNode; const ACallee: string; ADepth: Integer);
  begin
    if ADepth > 3 then
      Exit;
    var Callee := LastNamePart(ACallee);
    for var Source in Sources do
    begin
      var Lines := Source.Text.Replace(#13#10, #10).Split([#10]);
      var Outline := Outlines.Outline(Source.FileName, Source.Text);
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Routine := Outline.Root[Index];
        if (Routine.Kind <> okRoutine) or (Routine.EndLine <= Routine.Line) or
          SameText(LastNamePart(Routine.Name), Callee) or not BodyCalls(Lines, Routine.Line, Routine.EndLine, Callee) then
          Continue;
        var Node := AParent.AddChild(Routine.Name + '   ' + ExtractFileName(Source.FileName) + '(' +
          IntToStr(Routine.Line) + ')');
        Node.Hint := Source.FileName;
        Node.Tag := Routine.Line;
        Node.Expanded := True;
        if Visited.IndexOf(Routine.Name) < 0 then
        begin
          Visited.Add(Routine.Name);
          AddCallers(Node, Routine.Name, ADepth + 1);
        end;
      end;
    end;
  end;

  { the routines AName's body calls: of the project's routines, each named in it }
  procedure AddCallees(AParent: TTreeNode; const ACaller: string; ADepth: Integer);
  begin
    if ADepth > 3 then
      Exit;
    var Caller := LastNamePart(ACaller);
    for var Source in Sources do
    begin
      var Lines := Source.Text.Replace(#13#10, #10).Split([#10]);
      var Outline := Outlines.Outline(Source.FileName, Source.Text);
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Routine := Outline.Root[Index];
        if (Routine.Kind <> okRoutine) or (Routine.EndLine <= Routine.Line) or not SameText(LastNamePart(Routine.Name), Caller) then
          Continue;
        for var Other in Sources do
        begin
          var OtherOutline := Outlines.Outline(Other.FileName, Other.Text);
          for var OtherIndex := 0 to OtherOutline.Root.Count - 1 do
          begin
            var Called := OtherOutline.Root[OtherIndex];
            { each routine once (an implementation, not a unit's interface heading) }
            if (Called.Kind <> okRoutine) or (Called.EndLine <= Called.Line) or SameText(LastNamePart(Called.Name), Caller) or
              not BodyCalls(Lines, Routine.Line, Routine.EndLine, LastNamePart(Called.Name)) then
              Continue;
            var Node := AParent.AddChild(Called.Name + '   ' + ExtractFileName(Other.FileName) + '(' + IntToStr(Called.Line) + ')');
            Node.Hint := Other.FileName;
            Node.Tag := Called.Line;
            Node.Expanded := True;
            if Visited.IndexOf(Called.Name) < 0 then
            begin
              Visited.Add(Called.Name);
              AddCallees(Node, Called.Name, ADepth + 1);
            end;
          end;
        end;
      end;
    end;
  end;

begin
  HierarchyTree.RootNodes.Clear;
  HierarchyRoutine := AName;
  HierarchyCallees := ACallees;
  if AName = '' then
    Exit;
  Sources := ProjectSources;
  Visited := TStringList.Create;
  try
    Visited.CaseSensitive := False;
    var Root := TTreeNode(HierarchyTree.RootNodes.Add);
    Root.Text := AName;
    Visited.Add(AName);
    if ACallees then
      AddCallees(Root, AName, 1)
    else
      AddCallers(Root, AName, 1);
    Root.Expanded := True;
  finally
    Visited.Free;
  end;
end;

procedure TIdeShell.ShowTypeHierarchy(const AName: string);
var
  Names, Files: TArray<string>;
  TypeLines: TArray<Integer>;
  Bases: TArray<TArray<string>>;

  function IndexOfType(const AType: string): Integer;
  begin
    for var Index := 0 to High(Names) do
      if SameText(Names[Index], AType) then
        Exit(Index);
    Result := -1;
  end;

  function NodeFor(AParent: TTreeNode; const AType: string): TTreeNode;
  begin
    if AParent = nil then
    begin
      Result := TTreeNode(HierarchyTree.RootNodes.Add);
      Result.Text := AType;
    end
    else
      Result := AParent.AddChild(AType);
    var At := IndexOfType(AType);
    if At >= 0 then
    begin
      Result.Text := AType + '   ' + ExtractFileName(Files[At]) + '(' + IntToStr(TypeLines[At]) + ')';
      Result.Hint := Files[At];
      Result.Tag := TypeLines[At];
    end;
    Result.Expanded := True;
  end;

  procedure AddDerived(AParent: TTreeNode; const AType: string; ADepth: Integer);
  begin
    if ADepth > 12 then
      Exit;
    for var Index := 0 to High(Names) do
      for var Base in Bases[Index] do
        if SameText(Base, AType) then
          AddDerived(NodeFor(AParent, Names[Index]), Names[Index], ADepth + 1);
  end;

begin
  HierarchyTree.RootNodes.Clear;
  if AName = '' then
    Exit;
  { every project type: its file, line, its bases (class(TBase, IX)) }
  for var Source in ProjectSources do
    for var TypeNode in Outlines.Outline(Source.FileName, Source.Text).Types do
      if TypeNode.Kind in [okClass, okInterface] then
      begin
        var Detail := TypeNode.Detail;
        var Inside: TArray<string> := nil;
        if (Pos('(', Detail) > 0) and (Pos(')', Detail) > Pos('(', Detail)) then
          for var Base in Copy(Detail, Pos('(', Detail) + 1, Pos(')', Detail) - Pos('(', Detail) - 1).Split([',']) do
            Inside := Inside + [Trim(Base)];
        Names := Names + [TypeNode.Name];
        Files := Files + [Source.FileName];
        TypeLines := TypeLines + [TypeNode.Line];
        Bases := Bases + [Inside];
      end;
  { the ancestors, the farthest first (the first base of each) }
  var Chain: TArray<string> := [AName];
  var Current := AName;
  for var Depth := 1 to 12 do
  begin
    var At := IndexOfType(Current);
    if (At < 0) or (Length(Bases[At]) = 0) then
      Break;
    Current := Bases[At][0];
    Chain := [Current] + Chain;
  end;
  var Parent: TTreeNode := nil;
  for var TypeName in Chain do
    Parent := NodeFor(Parent, TypeName);
  AddDerived(Parent, AName, 1);
end;

procedure TIdeShell.ClassTreeDblClick(ANode: TTreeNode);
begin
  if (ANode = nil) or (ANode.Hint = '') or not FileExists(ANode.Hint) then
    Exit;
  var Place: TCodePlace;
  Place.FileName := ANode.Hint;
  Place.Line := Max(1, ANode.Tag);
  Place.Column := 1;
  GoToPlace(Place);
end;

procedure TIdeShell.AddToDo(const AText: string);
begin
  var Editor := ActiveEditor;
  if (Editor = nil) or (Trim(AText) = '') then
    Exit;
  var Lines := Editor.Text.Replace(#13#10, #10).Split([#10]);
  var Line := Editor.TextPosition.Line;
  if Line > Length(Lines) then
    Line := Length(Lines);
  var Indent := '';
  if Line < Length(Lines) then
    Indent := Copy(Lines[Line], 1, Length(Lines[Line]) - Length(TrimLeft(Lines[Line])));
  Insert(Indent + '{ TODO : ' + Trim(AText) + ' }', Lines, Line);
  ReplaceEditorText(Editor, string.Join(sLineBreak, Lines));
  Editor.TextPosition := GetPosition(Length(Indent), Line);
  RefreshToDo;
end;

procedure TIdeShell.ChangeToDo(AIndex: Integer; const AText: string);
begin
  if (AIndex < 0) or (AIndex > High(ToDoPlaces)) then
    Exit;
  var Place := ToDoPlaces[AIndex];
  var Editor := OpenFile(Place.FileName);
  if Editor = nil then
    Exit;
  var Lines := Editor.Text.Replace(#13#10, #10).Split([#10]);
  var Line := Place.Line - 1;
  if (Line < 0) or (Line > High(Lines)) then
    Exit;
  { where the comment starts: the opener ToDoText found }
  var At := 0;
  for var Opener in ['//', '{', '(*'] do
  begin
    var Found := Pos(Opener, Lines[Line]);
    if (Found > 0) and (ToDoText(Copy(Lines[Line], Found, MaxInt)) <> '') then
    begin
      At := Found;
      Break;
    end;
  end;
  if At = 0 then
    Exit;
  var Before := Copy(Lines[Line], 1, At - 1);
  if Trim(AText) <> '' then
    Lines[Line] := Before + '{ TODO : ' + Trim(AText) + ' }'
  else if Trim(Before) = '' then
    Delete(Lines, Line, 1)
  else
    Lines[Line] := Before.TrimRight;
  ReplaceEditorText(Editor, string.Join(sLineBreak, Lines));
  RefreshToDo;
end;

procedure TIdeShell.ToDoDblClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(ToDoPlaces)) then
    GoToPlace(ToDoPlaces[AIndex]);
end;

function TIdeShell.ErrorsTitle: string;
begin
  Result := SRes(@SPanelErrors);
  var ErrorCount := 0;
  var WarningCount := 0;
  for var Diagnostic in FDiagnostics do
    if SameText(Diagnostic.Severity, 'error') then
      Inc(ErrorCount)
    else
      Inc(WarningCount);
  if ErrorCount + WarningCount > 0 then
    Result := Result + Format(SRes(@SPanelErrorCounts), [ErrorCount, WarningCount]);
end;

{ what the palette learned (its counts, the recent ones), for the next start }
function TIdeShell.WindowPlaceText: string;
begin
  Result := '';
  if not HandleAllocated then
    Exit;
  var Placement: Win32.UI.WindowsAndMessaging.WINDOWPLACEMENT;
  Placement.length := SizeOf(Placement);
  if not Win32.UI.WindowsAndMessaging.GetWindowPlacement(Handle, Placement) then
    Exit;
  with Placement.rcNormalPosition do
    Result := Format('%d,%d,%d,%d,%d', [Left, Top, Right, Bottom, Ord(Placement.showCmd = SW_SHOWMAXIMIZED)]);
end;

procedure TIdeShell.RestoreWindowPlace(const APlace: string);
begin
  var Parts := APlace.Split([',']);
  if Length(Parts) <> 5 then
    Exit;
  var Place := Rect(StrToIntDef(Parts[0], 0), StrToIntDef(Parts[1], 0), StrToIntDef(Parts[2], 0), StrToIntDef(Parts[3], 0));
  { not off every monitor (one unplugged since), and not too small to see }
  if (Place.Width < 200) or (Place.Height < 150) or (Win32.Graphics.Gdi.MonitorFromRect(Place, Win32.Graphics.Gdi.MONITOR_DEFAULTTONULL) = 0) then
    Exit;
  var Placement: Win32.UI.WindowsAndMessaging.WINDOWPLACEMENT;
  Placement.length := SizeOf(Placement);
  Win32.UI.WindowsAndMessaging.GetWindowPlacement(Handle, Placement);
  Placement.rcNormalPosition := Place;
  Placement.showCmd := if Parts[4] = '1' then SW_SHOWMAXIMIZED else SW_SHOWNORMAL;
  Win32.UI.WindowsAndMessaging.SetWindowPlacement(Handle, Placement);
end;

procedure TIdeShell.KeepPaletteUsage;
begin
  { the window's place too: its last state for the next start }
  var Place := WindowPlaceText;
  if Place <> '' then
    Options.WindowPlace := Place;
  Options.PaletteUsage := Palette.UsageText;
  Options.PaletteRecent := Palette.RecentText;
  Options.PaletteFavorites := Palette.FavoritesText;
  Options.PaletteHidden := Palette.HiddenText;
  SaveOptions;
end;
procedure TIdeShell.ChooseFolder;
begin
  var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
  try
    FolderDialog.Options := [fdoPickFolders];
    FolderDialog.InitialDir := FFolder;
    if FolderDialog.Execute(Handle) then
      OpenFolder(FolderDialog.FileName);
  finally
    FolderDialog.Free;
  end;
end;

{ the terminal panel brought forward; its shell started in the project folder once }
procedure TIdeShell.ShowTerminal;
begin
  ShowBottomPanel('terminal');
  if Terminal.IsAlive then
    Exit;
  try
    Terminal.WorkingDir := FFolder;
    Terminal.Start;
  except
    on E: Exception do
      Log(SRes(@SLogTerminalMissing));
  end;
end;

procedure TIdeShell.SetLanguage(const ACode: string);
begin
  ChangeLanguage(ACode);
  { kept for the next start }
  Options.Language := ACode;
  SaveOptions;
  Log(SRes(@SLogLanguage, [ACode]));
end;

procedure TIdeShell.Log(const AText: string);
begin
  if Assigned(StatusBar) then
    StatusBar.Panels[0].Text := AText;
  Output.Text := Output.Text + AText + sLineBreak;
end;

function TIdeShell.RecentFile: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'Lumi\lumiStudio\recent.txt';
end;

function TIdeShell.RecentProjects: TArray<string>;
begin
  Result := nil;
  if FileExists(RecentFile) then
    for var Line in TFile.ReadAllLines(RecentFile, TEncoding.UTF8) do
      if (Trim(Line) <> '') and DirectoryExists(Trim(Line)) and (Length(Result) < Max(1, Options.RecentCount)) then
        Result := Result + [Trim(Line)];
end;

procedure TIdeShell.SaveSession;
begin
  if UI.Forms.Application.Unattended or (FFolder = '') then
    Exit;
  var Lines: TArray<string> := [FFolder];
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].Hint <> '') and FileExists(Tabs.Pages[Index].Hint) then
      Lines := Lines + [(if Tabs.Pages[Index] = Tabs.ActivePage then '>' else '') + Tabs.Pages[Index].Hint];
  ForceDirectories(ExtractFilePath(RecentFile));
  TFile.WriteAllLines(ExtractFilePath(RecentFile) + 'session.txt', Lines, TEncoding.UTF8);
end;

function TIdeShell.RestoreSession: Boolean;
begin
  Result := False;
  var SessionFile := ExtractFilePath(RecentFile) + 'session.txt';
  if UI.Forms.Application.Unattended or not FileExists(SessionFile) then
    Exit;
  var Lines := TFile.ReadAllLines(SessionFile, TEncoding.UTF8);
  if (Length(Lines) = 0) or not DirectoryExists(Lines[0]) then
    Exit;
  OpenFolder(Lines[0]);
  var Front := '';
  for var Index := 1 to High(Lines) do
  begin
    var FileName := Lines[Index];
    if FileName.StartsWith('>') then
    begin
      FileName := Copy(FileName, 2, MaxInt);
      Front := FileName;
    end;
    if FileExists(FileName) then
      OpenFile(FileName);
  end;
  if Front <> '' then
    OpenFile(Front);
  Result := True;
end;

procedure TIdeShell.AddRecent(const AFolder: string);
begin
  { a test run leaves the user's list alone }
  if UI.Forms.Application.Unattended then
    Exit;
  var List: TArray<string> := [AFolder];
  for var Folder in RecentProjects do
    if not SameText(Folder, AFolder) and (Length(List) < Max(1, Options.RecentCount)) then
      List := List + [Folder];
  ForceDirectories(ExtractFilePath(RecentFile));
  TFile.WriteAllLines(RecentFile, List, TEncoding.UTF8);
end;

{ the welcome page's file: the user's (%LOCALAPPDATA%\Lumi\lumiStudio\welcome.json) when there is one,
  else the one beside the IDE (data\welcome.json) }
function TIdeShell.WelcomeUserFile: string;
begin
  Result := ExtractFilePath(RecentFile) + 'welcome.json';
end;

function TIdeShell.WelcomeSpecFile: string;
begin
  Result := WelcomeUserFile;
  if not FileExists(Result) then
    Result := ExtractFilePath(ParamStr(0)) + 'data\welcome.json';
end;

procedure TIdeShell.FillWelcome;

  { "@SName": the IDE's screen text of that name, in its language; anything else: as written }
  function Text(const AValue: string): string;
  begin
    Result := AValue;
    if AValue.StartsWith('@') and (IdeText(Copy(AValue, 2, MaxInt)) <> '') then
      Result := IdeText(Copy(AValue, 2, MaxInt));
  end;

  function Heading(const ACaption: string): TIdeWelcomeItem;
  begin
    Result := Default(TIdeWelcomeItem);
    Result.IsHeading := True;
    Result.Caption := Text(ACaption);
  end;

begin
  if Welcome = nil then
    Exit;
  Welcome.Title := ProductName;
  var Items: TArray<TIdeWelcomeItem> := nil;
  var SpecText := '';
  if FileExists(WelcomeSpecFile) then
    SpecText := TFile.ReadAllText(WelcomeSpecFile, TEncoding.UTF8);
  var Root := ParseJsonObject(SpecText);
  if Root = nil then
    Root := TJsonObject.Create;
  try
  if Root.Contains('title') then
    Welcome.Title := Text(Root.S['title']);
  if Root.Contains('sections') and (Root.Types['sections'] = jdtArray) then
    for var SectionIndex := 0 to Root.A['sections'].Count - 1 do
    begin
      if Root.A['sections'].Types[SectionIndex] <> jdtObject then
        Continue;
      var Section := Root.A['sections'].O[SectionIndex];
      var Caption := Section.S['heading'];
      { the recent projects, as many as asked for (a heading only when there are some) }
      if Section.Contains('recent') then
      begin
        var Recent := RecentProjects;
        var Limit := Section.I['recent'];
        if Length(Recent) = 0 then
          Continue;
        if Caption <> '' then
          Items := Items + [Heading(Caption)];
        for var Index := 0 to Min(High(Recent), Limit - 1) do
        begin
          var Item := Default(TIdeWelcomeItem);
          Item.Caption := ExtractFileName(ExcludeTrailingPathDelimiter(Recent[Index]));
          Item.Path := Recent[Index];
          Items := Items + [Item];
        end;
        Continue;
      end;
      if Caption <> '' then
        Items := Items + [Heading(Caption)];
      if Section.Contains('items') and (Section.Types['items'] = jdtArray) then
        for var LinkIndex := 0 to Section.A['items'].Count - 1 do
        begin
          if Section.A['items'].Types[LinkIndex] <> jdtObject then
            Continue;
          var Link := Section.A['items'].O[LinkIndex];
          var Item := Default(TIdeWelcomeItem);
          Item.CommandId := Link.S['command'];
          Item.Path := Link.S['folder'];
          Item.FileName := Link.S['file'];
          Item.Url := Link.S['url'];
          Item.Caption := Text(Link.S['caption']);
          { a command's own title when none is given }
          if (Item.Caption = '') and (Item.CommandId <> '') then
          begin
            var Command := FindCommand(Item.CommandId);
            Item.Caption := if Assigned(Command) then PlainCaption(Command.TitleText) else Item.CommandId;
          end;
          if Item.Caption = '' then
            Item.Caption := ExtractFileName(ExcludeTrailingPathDelimiter(Item.Path + Item.FileName + Item.Url));
          Items := Items + [Item];
        end;
    end;
  finally
    Root.Free;
  end;
  Welcome.SetItems(Items);
end;

{ the welcome page's file in the editor: the user's copy (made from the IDE's on first use); saved,
  the page shows it }
procedure TIdeShell.CustomizeWelcome;
begin
  if not FileExists(WelcomeUserFile) then
  begin
    ForceDirectories(ExtractFilePath(WelcomeUserFile));
    var Default := ExtractFilePath(ParamStr(0)) + 'data\welcome.json';
    if FileExists(Default) then
      TFile.Copy(Default, WelcomeUserFile)
    else
      TFile.WriteAllText(WelcomeUserFile, '{ "sections": [] }', TEncoding.UTF8);
  end;
  OpenFile(WelcomeUserFile);
end;

function TIdeShell.HasProject: Boolean;
begin
  Result := (FFolder <> '') and DirectoryExists(FFolder) and (FileExists(IncludeTrailingPathDelimiter(FFolder) + 'lumi.json') or
    (Length(TDirectory.GetFiles(FFolder, '*.dpr')) > 0));
end;

procedure TIdeShell.UpdateChrome;
begin
  if Assigned(EditorBar) then
    EditorBar.Visible := Assigned(Tabs.ActivePage) and (Tabs.ActivePage <> WelcomeTab);
  if Assigned(BottomDock) and not ZenOn and (BottomDock.Visible <> HasProject) then
  begin
    BottomDock.Visible := HasProject;
    { back under the editor's line }
    if BottomDock.Visible then
      BottomDock.Top := EditorArea.ClientHeight;
  end;
end;

procedure TIdeShell.ShowBottomPanel(const AId: string);
begin
  if not BottomDock.Visible then
  begin
    BottomDock.Visible := True;
    BottomDock.Top := EditorArea.ClientHeight;
  end;
  BottomDock.Docking.ShowPanel(AId);
end;

{ the splash says the next step and is painted before the step runs }
procedure SplashStep(ASplash: TIdeSplash; const AText: string);
begin
  if ASplash = nil then
    Exit;
  ASplash.Status := AText;
  UI.Forms.Application.ProcessMessages;
end;

procedure TIdeShell.ShowWelcome;
begin
  if Assigned(WelcomeTab) then
  begin
    Tabs.ActivePage := WelcomeTab;
    FillWelcome;
    PlaceDesigns;
    UpdateChrome;
    Exit;
  end;
  WelcomeTab := Tabs.AddTab(SRes(@SWelcomeTab));
  { the workspace's first tab, kept there (pinned: no other tab goes before it, no close button) }
  Tabs.PinTab(Tabs.IndexOfTab(WelcomeTab), True);
  Welcome := TIdeWelcomePage.Create(Self);
  Welcome.Parent := WelcomeTab;
  Welcome.Align := alClient;
  Welcome.OnItem := WelcomeItem;
  FillWelcome;
  Tabs.ActivePage := WelcomeTab;
  PlaceDesigns;
  UpdateChrome;
end;

procedure TIdeShell.WelcomeItem(ASender: TObject; const AItem: TIdeWelcomeItem);
begin
  if AItem.CommandId <> '' then
    ExecuteCommand(AItem.CommandId)
  else if AItem.Path <> '' then
    OpenFolder(AItem.Path)
  else if AItem.FileName <> '' then
    OpenFile(AItem.FileName)
  else if AItem.Url <> '' then
    ShellExecuteW(Handle, 'open', PWideChar(UnicodeString(AItem.Url)), nil, nil, SW_SHOWNORMAL);
end;

procedure TIdeShell.OpenFolder(const AFolder: string);
begin
  FFolder := ExcludeTrailingPathDelimiter(AFolder);
  AddRecent(FFolder);
  LoadProjectDesktop;
  FillProjectTree;
  GitRefresh;
  Log(SRes(@SLogFolder, [FFolder]));
  UpdateChrome;
end;


procedure TIdeShell.FillProjectTree;

  { a project folder's sources under ANode (the project manager's: no compiler output), as Delphi's: the program
    first, then the units with each one's form under it, the forms without a unit, the other files }
  procedure AddSources(ANode: TTreeNode; const AFolder: string);
  begin
    if not DirectoryExists(AFolder) then
      Exit;
    var Programs, Units, Forms, Others: TArray<string>;
    { the program (lumi.json "main", a .dpr or a .pas) is the project itself: Project > View Source }
    var MainName := ReadProjectSetting(AFolder, 'main');
    for var FileName in TDirectory.GetFiles(AFolder) do
    begin
      if (MainName <> '') and SameText(ExtractFileName(FileName), ExtractFileName(MainName)) then
        Continue;
      var Extension := LowerCase(ExtractFileExt(FileName));
      if (Extension = '.dpr') or (Extension = '.dpk') then
        Programs := Programs + [FileName]
      else if Extension = '.pas' then
        Units := Units + [FileName]
      else if Extension = '.form' then
        Forms := Forms + [FileName]
      { lumi.json is the project itself (Delphi's .dproj is not listed either) }
      else if (Extension = '.inc') or (Extension = '.css') then
        Others := Others + [FileName];
    end;
    var Add := function(AParent: TTreeNode; const AFileName: string): TTreeNode
      begin
        Result := AParent.AddChild(ExtractFileName(AFileName));
        Result.Hint := AFileName;
      end;
    { the program is the project itself: Project > View Source (Delphi's) }
    var Paired: TArray<string> := nil;
    for var FileName in Units do
    begin
      var UnitNode := Add(ANode, FileName);
      var FormFile := ChangeFileExt(FileName, '.form');
      if FileExists(FormFile) then
      begin
        Add(UnitNode, FormFile);
        Paired := Paired + [FormFile];
        UnitNode.Expanded := False;
      end;
    end;
    for var FileName in Forms do
      if not IsListed(FileName, Paired) then
        Add(ANode, FileName);
    for var FileName in Others do
      Add(ANode, FileName);
  end;

begin
  Tree.RootNodes.Clear;
  if GroupFile = '' then
  begin
    if FFolder = '' then
      Exit;
    var Root := TTreeNode(Tree.RootNodes.Add);
    Root.Text := ExtractFileName(FFolder);
    AddSources(Root, FFolder);
    Root.Expanded := True;
    Exit;
  end;
  { Delphi's: the group, then each project (the active one bold, its files open) }
  var GroupNode := TTreeNode(Tree.RootNodes.Add);
  GroupNode.Text := ChangeFileExt(ExtractFileName(GroupFile), '');
  GroupNode.Hint := GroupFile;
  for var Project in GroupProjects do
  begin
    var ProjectNode := GroupNode.AddChild(ExtractFileName(Project));
    ProjectNode.Hint := Project;
    var Active := SameText(ExcludeTrailingPathDelimiter(Project), FFolder);
    ProjectNode.Bold := Active;
    AddSources(ProjectNode, Project);
    ProjectNode.Expanded := Active;
  end;
  GroupNode.Expanded := True;
end;

procedure TIdeShell.SaveGroup;
begin
  if GroupFile = '' then
    Exit;
  var Doc := TJsonObject.Create;
  try
    var List := Doc.A['projects'];
    for var Project in GroupProjects do
      List.Add(ExtractRelativePath(ExtractFilePath(GroupFile), IncludeTrailingPathDelimiter(Project)).TrimRight(['\']));
    if Length(GroupDependencies) > 0 then
    begin
      var Needs := Doc.O['dependencies'];
      for var Pair in GroupDependencies do
        Needs.A[ExtractRelativePath(ExtractFilePath(GroupFile), IncludeTrailingPathDelimiter(Copy(Pair, 1,
          Pos(#9, Pair) - 1))).TrimRight(['\'])].Add(ExtractRelativePath(ExtractFilePath(GroupFile),
          IncludeTrailingPathDelimiter(Copy(Pair, Pos(#9, Pair) + 1, MaxInt))).TrimRight(['\']));
    end;
    TFile.WriteAllText(GroupFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
end;

procedure TIdeShell.OpenGroup(const AGroupFile: string);
begin
  var Doc := ParseJsonObject(TFile.ReadAllText(AGroupFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    GroupFile := AGroupFile;
    GroupProjects := nil;
    var List := Doc.A['projects'];
    for var Index := 0 to List.Count - 1 do
      GroupProjects := GroupProjects + [ExcludeTrailingPathDelimiter(ExpandFileName(TPath.Combine(ExtractFilePath(AGroupFile),
        List.S[Index])))];
    GroupDependencies := nil;
    if Doc.Contains('dependencies') then
    begin
      var Needs := Doc.O['dependencies'];
      for var NameIndex := 0 to Needs.Count - 1 do
      begin
        var Project := ExcludeTrailingPathDelimiter(ExpandFileName(TPath.Combine(ExtractFilePath(AGroupFile),
          Needs.Names[NameIndex])));
        var Items := Needs.A[Needs.Names[NameIndex]];
        for var ItemIndex := 0 to Items.Count - 1 do
          GroupDependencies := GroupDependencies + [Project + #9 + ExcludeTrailingPathDelimiter(ExpandFileName(
            TPath.Combine(ExtractFilePath(AGroupFile), Items.S[ItemIndex])))];
      end;
    end;
  finally
    Doc.Free;
  end;
  { the first project active }
  if Length(GroupProjects) > 0 then
    OpenFolder(GroupProjects[0])
  else
    FillProjectTree;
end;

function TIdeShell.DependenciesOf(const AProject: string): TArray<string>;
begin
  Result := nil;
  for var Pair in GroupDependencies do
    if SameText(Copy(Pair, 1, Pos(#9, Pair) - 1), AProject) then
      Result := Result + [Copy(Pair, Pos(#9, Pair) + 1, MaxInt)];
end;

function TIdeShell.BuildOrder(const AProjects: TArray<string>): TArray<string>;
begin
  var Order: TArray<string> := nil;
  var Visiting: TArray<string> := nil;
  var Listed := function(const AList: TArray<string>; const AProject: string): Boolean
    begin
      Result := False;
      for var Item in AList do
        if SameText(Item, AProject) then
          Exit(True);
    end;
  var Visit: TProc<string>;
  Visit := procedure(AProject: string)
    begin
      if Listed(Order, AProject) or Listed(Visiting, AProject) then
        Exit;
      Visiting := Visiting + [AProject];
      for var Needed in DependenciesOf(AProject) do
        Visit(Needed);
      Order := Order + [AProject];
    end;
  for var Project in AProjects do
    Visit(Project);
  Result := Order;
end;

procedure TIdeShell.BuildWithDependencies;
begin
  SaveAll;
  var Active := FFolder;
  try
    for var Project in BuildOrder([FFolder]) do
    begin
      FFolder := Project;
      BuildProject;
      if not LastBuildOk then
        Break;
    end;
  finally
    FFolder := Active;
  end;
end;

procedure TIdeShell.ProjectDependenciesDialog;
begin
  { the group's other projects, checked: the active one needs it }
  if (GroupFile = '') or (FFolder = '') then
    Exit;
  var Others: TArray<string> := nil;
  for var Project in GroupProjects do
    if not SameText(Project, FFolder) then
      Others := Others + [Project];
  var Needed := DependenciesOf(FFolder);
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdProjectDependencies)) + ' - ' + ExtractFileName(FFolder), 480, 340);
  try
    var Boxes := TListBox.Create(Dialog);
    Boxes.Parent := Dialog;
    Boxes.Align := alClient;
    Boxes.ShowCheckBoxes := True;
    for var Index := 0 to High(Others) do
    begin
      Boxes.Items.Add(ExtractFileName(Others[Index]));
      for var Item in Needed do
        if SameText(Item, Others[Index]) then
          Boxes.Items[Index].Checked := True;
    end;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    var Kept: TArray<string> := nil;
    for var Pair in GroupDependencies do
      if not SameText(Copy(Pair, 1, Pos(#9, Pair) - 1), FFolder) then
        Kept := Kept + [Pair];
    for var Index := 0 to High(Others) do
      if Boxes.Items[Index].Checked then
        Kept := Kept + [FFolder + #9 + Others[Index]];
    GroupDependencies := Kept;
    SaveGroup;
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.AddProjectToGroup(const AFolder: string): Boolean;
begin
  Result := False;
  var Folder := ExcludeTrailingPathDelimiter(AFolder);
  if not FileExists(TPath.Combine(Folder, 'lumi.json')) then
    Exit;
  { no group yet: one beside the open project (its parent folder, named after it) holding the open project first }
  if GroupFile = '' then
  begin
    if FFolder = '' then
      Exit;
    var Parent := ExtractFileDir(FFolder);
    GroupFile := TPath.Combine(Parent, ExtractFileName(Parent) + '.lumigroup');
    GroupProjects := [FFolder];
  end;
  for var Project in GroupProjects do
    if SameText(Project, Folder) then
      Exit;
  GroupProjects := GroupProjects + [Folder];
  SaveGroup;
  FillProjectTree;
  Result := True;
end;

function TIdeShell.RemoveProjectFromGroup(const AFolder: string): Boolean;
begin
  Result := False;
  var Kept: TArray<string> := nil;
  for var Project in GroupProjects do
    if SameText(Project, ExcludeTrailingPathDelimiter(AFolder)) then
      Result := True
    else
      Kept := Kept + [Project];
  if not Result then
    Exit;
  GroupProjects := Kept;
  SaveGroup;
  { the active one gone: the first left becomes it }
  if SameText(ExcludeTrailingPathDelimiter(AFolder), FFolder) and (Length(GroupProjects) > 0) then
    OpenFolder(GroupProjects[0])
  else
    FillProjectTree;
end;

function TIdeShell.SelectedProjectFolder: string;
begin
  Result := '';
  var Node := Tree.SelectedNode;
  if Assigned(Node) and DirectoryExists(Node.Hint) then
    Result := Node.Hint;
end;

{ the first visible split inside a dock that moves up and down (between two stacked panels) }
function FindDockSplitter(AParent: UI.Controls.TControl): TDockSplitter;
begin
  Result := nil;
  for var Index := 0 to AParent.ChildCount - 1 do
  begin
    var Child := AParent.Children[Index];
    if (Child is TDockSplitter) and Child.Visible and (TDockSplitter(Child).Orientation = doVertical) then
      Exit(TDockSplitter(Child));
    Result := FindDockSplitter(Child);
    if Assigned(Result) then
      Exit;
  end;
end;

function TIdeOptions.FormatOptions: TFormatOptions;
begin
  Result := TFormatOptions.Default;
  Result.IndentSize := FormatIndent;
  Result.MaxBlankLines := FormatBlankLines;
  Result.SpaceAfterComma := FormatCommaSpace;
  Result.SpaceAroundAssign := FormatAssignSpace;
  Result.KeywordCase := if FormatKeywords = 'lower' then kcLower else if FormatKeywords = 'upper' then kcUpper else kcAsIs;
end;

class function TIdeOptions.Defaults: TIdeOptions;
begin
  { every field from nothing: a record result may hold what the caller's variable held }
  Result := Default(TIdeOptions);
  Result.GridSize := 4;
  Result.ShowGrid := True;
  Result.SnapLines := True;
  Result.ShowNonVisual := True;
  Result.CloseOnSuccess := True;
  Result.EditorFont := 'Courier New';
  Result.EditorFontSize := 9;
  Result.UIFont := '';
  Result.UIFontSize := 0;
  Result.BottomFullWidth := False;
  Result.LeftTabs := '';
  Result.RightTabs := '';
  Result.BottomTabs := '';
  Result.FilesPinned := '';
  Result.DisabledPackages := '';
  Result.FilesSourceOnly := False;
  Result.FilesBuildOutput := False;
  Result.FilesHidden := False;
  Result.FilesFollow := False;
  Result.TabWidth := 2;
  Result.AutoCompletion := True;
  Result.ShowBuildProgress := True;
  Result.CompletionDelay := 300;
  Result.AutoParameterHints := True;
  Result.InspectorInstances := True;
  Result.AutoRecover := True;
  Result.EditorTabsToSpaces := True;
  Result.EditorRightMargin := True;
  Result.EditorRightMarginColumn := 80;
  Result.EditorActiveLine := True;
  Result.WelcomeAtStart := True;
  Result.RecentCount := 10;
  Result.NewLineEnding := 'crlf';
  Result.SearchWrap := True;
  Result.ZenHideTools := True;
  Result.ZenHideStatus := True;
  Result.InsightRecentFirst := True;
  Result.EventClearOnRun := True;
  Result.StringsVisualizer := True;
  Result.LoadAllSymbols := True;
  Result.SearchHighlight := True;
  Result.AutoRecoverMinutes := 5;
  Result.InspectorGridLines := True;
  Result.InspectorGutter := True;
  Result.FadeUnused := True;
  Result.Inspections := True;
  Result.DisabledInspections := '';
  Result.FormatIndent := 2;
  Result.FormatBlankLines := 1;
  Result.FormatCommaSpace := True;
  Result.FormatAssignSpace := True;
  Result.FormatKeywords := '';
  Result.FormatOnSave := False;
  Result.NotifyExceptions := True;
  Result.IgnoredExceptions := 'EAbort';
  Result.Theme := 'light';
end;

function TIdeOptions.ToJson: string;
begin
  var Doc := JsonObjectOf(['gridSize', GridSize, 'showGrid', ShowGrid, 'snapLines', SnapLines, 'closeOnSuccess', CloseOnSuccess,
    'showNonVisual', ShowNonVisual, 'paletteSort', PaletteSort, 'paletteUsage', PaletteUsage, 'paletteRecent', PaletteRecent, 'paletteFavorites', PaletteFavorites, 'paletteHidden', PaletteHidden, 'keymap', Keymap, 'packages', Packages,
    'hiddenTools', HiddenTools, 'editorFont', EditorFont, 'editorFontSize', EditorFontSize, 'uiFont', UIFont, 'uiFontSize', UIFontSize, 'bottomFullWidth', BottomFullWidth, 'leftTabs', LeftTabs, 'rightTabs', RightTabs, 'bottomTabs', BottomTabs, 'filesPinned', FilesPinned, 'disabledPackages', DisabledPackages, 'filesSourceOnly', FilesSourceOnly, 'filesBuildOutput', FilesBuildOutput, 'filesHidden', FilesHidden, 'filesFollow', FilesFollow, 'tabWidth', TabWidth,
    'autoCompletion', AutoCompletion, 'fadeUnused', FadeUnused, 'inspections', Inspections, 'disabledInspections', DisabledInspections, 'formatIndent', FormatIndent, 'formatBlankLines', FormatBlankLines, 'formatCommaSpace', FormatCommaSpace, 'formatAssignSpace', FormatAssignSpace, 'formatKeywords', FormatKeywords, 'formatOnSave', FormatOnSave, 'notifyExceptions', NotifyExceptions, 'debugChildren', DebugChildren, 'ignoredExceptions', IgnoredExceptions, 'theme', Theme, 'language', Language, 'windowPlace', WindowPlace, 'startupDesktop', StartupDesktop, 'debugDesktop', DebugDesktop,
    'favoriteProjects', FavoriteProjects, 'showBuildProgress', ShowBuildProgress, 'environmentOverrides',
    EnvironmentOverrides, 'completionDelay', CompletionDelay, 'autoParameterHints', AutoParameterHints,
    'inspectorInstances', InspectorInstances, 'inspectorStatusBar', InspectorStatusBar, 'inspectorGridLines',
    InspectorGridLines, 'inspectorGutter', InspectorGutter, 'inspectorHints', InspectorHints, 'autoRecover', AutoRecover,
    'autoRecoverMinutes', AutoRecoverMinutes, 'editorTabsToSpaces', EditorTabsToSpaces, 'editorSmartTabs', EditorSmartTabs,
    'editorPastEndOfLine', EditorPastEndOfLine, 'editorRightMargin', EditorRightMargin, 'editorRightMarginColumn',
    EditorRightMarginColumn, 'editorActiveLine', EditorActiveLine, 'welcomeAtStart', WelcomeAtStart, 'recentCount',
    RecentCount, 'newLineEnding', NewLineEnding, 'unifyLineEndings', UnifyLineEndings, 'languageTabs', LanguageTabs,
    'searchCase', SearchCase, 'searchWholeWords', SearchWholeWords, 'searchWrap', SearchWrap, 'searchHighlight',
    SearchHighlight, 'hiddenStatusParts', HiddenStatusParts, 'zenHideMenu', ZenHideMenu, 'zenHideTools', ZenHideTools,
    'zenHideStatus', ZenHideStatus, 'zenMaximize', ZenMaximize, 'hiddenInsight', HiddenInsight, 'insightRecentFirst',
    InsightRecentFirst, 'insightRecent', InsightRecent, 'eventClearOnRun', EventClearOnRun, 'eventLength', EventLength,
    'hiddenEvents', HiddenEvents, 'stringsVisualizer', StringsVisualizer, 'loadAllSymbols', LoadAllSymbols, 'symbolPath',
    SymbolPath]);
  try
    Result := Doc.ToJSON(False);
  finally
    Doc.Free;
  end;
end;

class function TIdeOptions.FromJson(const AJson: string): TIdeOptions;
begin
  Result := TIdeOptions.Defaults;
  var Doc := ParseJsonObject(AJson);
  if Doc = nil then
    Exit;
  try
    if Doc.Contains('gridSize') then
      Result.GridSize := EnsureRange(Doc.I['gridSize'], 2, 32);
    if Doc.Contains('showGrid') then
      Result.ShowGrid := Doc.B['showGrid'];
    if Doc.Contains('snapLines') then
      Result.SnapLines := Doc.B['snapLines'];
    if Doc.Contains('closeOnSuccess') then
      Result.CloseOnSuccess := Doc.B['closeOnSuccess'];
    if Doc.Contains('showNonVisual') then
      Result.ShowNonVisual := Doc.B['showNonVisual'];
    if Doc.Contains('paletteSort') then
      Result.PaletteSort := EnsureRange(Doc.I['paletteSort'], 0, Ord(High(TIdePaletteSort)));
    if Doc.Contains('paletteUsage') then
      Result.PaletteUsage := Doc.S['paletteUsage'];
    if Doc.Contains('paletteRecent') then
      Result.PaletteRecent := Doc.S['paletteRecent'];
    if Doc.Contains('startupDesktop') then
      Result.StartupDesktop := Doc.S['startupDesktop'];
    if Doc.Contains('debugDesktop') then
      Result.DebugDesktop := Doc.S['debugDesktop'];
    if Doc.Contains('favoriteProjects') then
      Result.FavoriteProjects := Doc.S['favoriteProjects'];
      Result.PaletteFavorites := Doc.S['paletteFavorites'];
      Result.PaletteHidden := Doc.S['paletteHidden'];
      Result.Keymap := Doc.S['keymap'];
      Result.Packages := Doc.S['packages'];
    if Doc.Contains('hiddenTools') then
      Result.HiddenTools := Doc.S['hiddenTools'];
    if Doc.Contains('editorFont') and (Doc.S['editorFont'] <> '') then
      Result.EditorFont := Doc.S['editorFont'];
    if Doc.Contains('editorFontSize') then
      Result.EditorFontSize := EnsureRange(Doc.I['editorFontSize'], 6, 48);
    if Doc.Contains('uiFont') then
      Result.UIFont := Doc.S['uiFont'];
    if Doc.Contains('uiFontSize') then
      Result.UIFontSize := EnsureRange(Doc.I['uiFontSize'], 0, 24);
    if Doc.Contains('bottomFullWidth') then
      Result.BottomFullWidth := Doc.B['bottomFullWidth'];
    if Doc.Contains('leftTabs') then
      Result.LeftTabs := Doc.S['leftTabs'];
    if Doc.Contains('rightTabs') then
      Result.RightTabs := Doc.S['rightTabs'];
    if Doc.Contains('bottomTabs') then
      Result.BottomTabs := Doc.S['bottomTabs'];
    if Doc.Contains('filesPinned') then
      Result.FilesPinned := Doc.S['filesPinned'];
    if Doc.Contains('disabledPackages') then
      Result.DisabledPackages := Doc.S['disabledPackages'];
    if Doc.Contains('filesSourceOnly') then
      Result.FilesSourceOnly := Doc.B['filesSourceOnly'];
    if Doc.Contains('filesBuildOutput') then
      Result.FilesBuildOutput := Doc.B['filesBuildOutput'];
    if Doc.Contains('filesHidden') then
      Result.FilesHidden := Doc.B['filesHidden'];
    if Doc.Contains('filesFollow') then
      Result.FilesFollow := Doc.B['filesFollow'];
    if Doc.Contains('tabWidth') then
      Result.TabWidth := EnsureRange(Doc.I['tabWidth'], 1, 16);
    if Doc.Contains('autoCompletion') then
      Result.AutoCompletion := Doc.B['autoCompletion'];
    if Doc.Contains('showBuildProgress') then
      Result.ShowBuildProgress := Doc.B['showBuildProgress'];
    if Doc.Contains('environmentOverrides') then
      Result.EnvironmentOverrides := Doc.S['environmentOverrides'];
    if Doc.Contains('completionDelay') then
      Result.CompletionDelay := EnsureRange(Doc.I['completionDelay'], 0, 5000);
    if Doc.Contains('autoParameterHints') then
      Result.AutoParameterHints := Doc.B['autoParameterHints'];
    if Doc.Contains('inspectorInstances') then
      Result.InspectorInstances := Doc.B['inspectorInstances'];
    if Doc.Contains('autoRecover') then
      Result.AutoRecover := Doc.B['autoRecover'];
    if Doc.Contains('editorTabsToSpaces') then
      Result.EditorTabsToSpaces := Doc.B['editorTabsToSpaces'];
    if Doc.Contains('editorSmartTabs') then
      Result.EditorSmartTabs := Doc.B['editorSmartTabs'];
    if Doc.Contains('editorPastEndOfLine') then
      Result.EditorPastEndOfLine := Doc.B['editorPastEndOfLine'];
    if Doc.Contains('editorRightMargin') then
      Result.EditorRightMargin := Doc.B['editorRightMargin'];
    if Doc.Contains('editorRightMarginColumn') then
      Result.EditorRightMarginColumn := EnsureRange(Doc.I['editorRightMarginColumn'], 20, 400);
    if Doc.Contains('editorActiveLine') then
      Result.EditorActiveLine := Doc.B['editorActiveLine'];
    if Doc.Contains('welcomeAtStart') then
      Result.WelcomeAtStart := Doc.B['welcomeAtStart'];
    if Doc.Contains('recentCount') then
      Result.RecentCount := EnsureRange(Doc.I['recentCount'], 1, 30);
    if Doc.Contains('newLineEnding') then
      Result.NewLineEnding := if SameText(Doc.S['newLineEnding'], 'lf') then 'lf' else 'crlf';
    if Doc.Contains('unifyLineEndings') then
      Result.UnifyLineEndings := Doc.B['unifyLineEndings'];
    if Doc.Contains('languageTabs') then
      Result.LanguageTabs := Doc.S['languageTabs'];
    if Doc.Contains('searchCase') then
      Result.SearchCase := Doc.B['searchCase'];
    if Doc.Contains('searchWholeWords') then
      Result.SearchWholeWords := Doc.B['searchWholeWords'];
    if Doc.Contains('searchWrap') then
      Result.SearchWrap := Doc.B['searchWrap'];
    if Doc.Contains('searchHighlight') then
      Result.SearchHighlight := Doc.B['searchHighlight'];
    if Doc.Contains('hiddenStatusParts') then
      Result.HiddenStatusParts := Doc.S['hiddenStatusParts'];
    if Doc.Contains('zenHideMenu') then
      Result.ZenHideMenu := Doc.B['zenHideMenu'];
    if Doc.Contains('zenHideTools') then
      Result.ZenHideTools := Doc.B['zenHideTools'];
    if Doc.Contains('zenHideStatus') then
      Result.ZenHideStatus := Doc.B['zenHideStatus'];
    if Doc.Contains('zenMaximize') then
      Result.ZenMaximize := Doc.B['zenMaximize'];
    if Doc.Contains('hiddenInsight') then
      Result.HiddenInsight := Doc.S['hiddenInsight'];
    if Doc.Contains('insightRecentFirst') then
      Result.InsightRecentFirst := Doc.B['insightRecentFirst'];
    if Doc.Contains('insightRecent') then
      Result.InsightRecent := Doc.S['insightRecent'];
    if Doc.Contains('eventClearOnRun') then
      Result.EventClearOnRun := Doc.B['eventClearOnRun'];
    if Doc.Contains('eventLength') then
      Result.EventLength := EnsureRange(Doc.I['eventLength'], 0, 100000);
    if Doc.Contains('hiddenEvents') then
      Result.HiddenEvents := Doc.S['hiddenEvents'];
    if Doc.Contains('stringsVisualizer') then
      Result.StringsVisualizer := Doc.B['stringsVisualizer'];
    if Doc.Contains('loadAllSymbols') then
      Result.LoadAllSymbols := Doc.B['loadAllSymbols'];
    if Doc.Contains('symbolPath') then
      Result.SymbolPath := Doc.S['symbolPath'];
    if Doc.Contains('autoRecoverMinutes') then
      Result.AutoRecoverMinutes := EnsureRange(Doc.I['autoRecoverMinutes'], 1, 120);
    if Doc.Contains('inspectorStatusBar') then
      Result.InspectorStatusBar := Doc.B['inspectorStatusBar'];
    if Doc.Contains('inspectorGridLines') then
      Result.InspectorGridLines := Doc.B['inspectorGridLines'];
    if Doc.Contains('inspectorGutter') then
      Result.InspectorGutter := Doc.B['inspectorGutter'];
    if Doc.Contains('inspectorHints') then
      Result.InspectorHints := Doc.B['inspectorHints'];
    if Doc.Contains('fadeUnused') then
      Result.FadeUnused := Doc.B['fadeUnused'];
    if Doc.Contains('inspections') then
      Result.Inspections := Doc.B['inspections'];
    if Doc.Contains('disabledInspections') then
      Result.DisabledInspections := Doc.S['disabledInspections'];
    if Doc.Contains('formatIndent') then
      Result.FormatIndent := EnsureRange(Doc.I['formatIndent'], 1, 8);
    if Doc.Contains('formatBlankLines') then
      Result.FormatBlankLines := EnsureRange(Doc.I['formatBlankLines'], 0, 9);
    if Doc.Contains('formatCommaSpace') then
      Result.FormatCommaSpace := Doc.B['formatCommaSpace'];
    if Doc.Contains('formatAssignSpace') then
      Result.FormatAssignSpace := Doc.B['formatAssignSpace'];
    if Doc.Contains('formatKeywords') then
      Result.FormatKeywords := Doc.S['formatKeywords'];
    if Doc.Contains('formatOnSave') then
      Result.FormatOnSave := Doc.B['formatOnSave'];
    if Doc.Contains('notifyExceptions') then
      Result.NotifyExceptions := Doc.B['notifyExceptions'];
    if Doc.Contains('debugChildren') then
      Result.DebugChildren := Doc.B['debugChildren'];
    if Doc.Contains('ignoredExceptions') then
      Result.IgnoredExceptions := Doc.S['ignoredExceptions'];
    if Doc.Contains('windowPlace') then
      Result.WindowPlace := Doc.S['windowPlace'];
    if Doc.Contains('theme') then
      Result.Theme := if SameText(Doc.S['theme'], 'dark') then 'dark' else 'light';
    if Doc.Contains('language') then
      Result.Language := LowerCase(Trim(Doc.S['language']));
  finally
    Doc.Free;
  end;
end;

destructor TDesign.Destroy;
begin
  Designer.OnSelect := nil;
  Designer.OnChange := nil;
  Surface.Designer := nil;
  Designer.Free;
  Designed.Free;
  Surface.Free;
  Backdrop.Free;
  TextEditor.Free;
  UndoTexts.Free;
  RedoTexts.Free;
  inherited Destroy;
end;

{ the form file in AFolder whose header names AClass (form X: AClass ...) }
function FormFileOfClass(const AFolder, AClass: string): string;
begin
  Result := '';
  for var Candidate in TDirectory.GetFiles(AFolder, '*.form') do
  begin
    var Text := TFile.ReadAllText(Candidate, TEncoding.UTF8);
    var Header := Copy(Text, Pos('form ', Text), 200);
    Header := Copy(Header, 1, Pos('{', Header));
    var Colon := Pos(':', Header);
    if (Colon > 0) and SameText(Trim(Copy(Header, Colon + 1, MaxInt)).Split([' ', '{'])[0], AClass) then
      Exit(Candidate);
  end;
end;

destructor TIdeShell.Destroy;
begin
  StatusTimer.Enabled := False;
  ResetProgram;
  FreeAndNil(Running);
  Inspector.Component := nil;
  LastDesign := nil;
  for var Open in Designs do
    Open.Free;
  Designs := nil;
  inherited Destroy;
end;

function TIdeShell.OpenDesign(const AFileName: string): TDesign;
begin
  for var Open in Designs do
    if SameText(Open.FileName, AFileName) then
    begin
      Open.Showing := True;
      Tabs.ActivePage := Open.Page;
      Open.Surface.Visible := True;
      LastDesign := Open;
      PlaceDesigns;
      RefreshStructure;
      Exit(Open);
    end;
  Result := OpenDesignText(AFileName, TFile.ReadAllText(AFileName, TEncoding.UTF8));
end;

{ the editor's language for a file (its highlighter, by the extension) - defined further down }

procedure TIdeShell.ToggleFormText;
begin
  var Design := DesignOnPage(Tabs.ActivePage);
  if Design = nil then
    Exit;
  if Design.TextEditor = nil then
  begin
    { the form as text: an editor over the tab, the design hidden }
    if not Design.Showing then
      Exit;
    Design.TextEditor := TSCCodeEditor.Create(Self);
    Design.TextEditor.Parent := Design.Page;
    Design.TextEditor.Align := alClient;
    { coloured as a .form file opened as text is (Highlighters\Lumi Form.json) }
    var FormLanguage := HighlighterFor(Design.FileName);
    if FormLanguage <> '' then
      Design.TextEditor.SetLanguage(FormLanguage);
    Design.TextEditor.Text := Design.Designer.Save;
    Design.TextEditor.BringToFront;
    Design.Showing := False;
    PlaceDesigns;
    Design.TextEditor.SetFocus;
    Exit;
  end;
  { back to the form: made again from the text (it is not saved - the design is modified); the step can
    be undone }
  var Text := Design.TextEditor.Text;
  FreeAndNil(Design.TextEditor);
  Design.UndoTexts.Add(Design.SavedText);
  Design.RedoTexts.Clear;
  RemakeDesign(Design, Text);
end;

function TIdeShell.RemakeDesign(ADesign: TDesign; const AText: string): TDesign;
begin
  var FileName := ADesign.FileName;
  var Page := ADesign.Page;
  var Undo := ADesign.UndoTexts;
  var Redo := ADesign.RedoTexts;
  ADesign.UndoTexts := nil;
  ADesign.RedoTexts := nil;
  var Kept: TArray<TDesign> := nil;
  for var Open in Designs do
    if Open <> ADesign then
      Kept := Kept + [Open];
  Designs := Kept;
  if LastDesign = ADesign then
    LastDesign := nil;
  Inspector.Component := nil;
  ADesign.Free;
  Tabs.ActivePage := Page;
  RemakingDesign := True;
  try
    Result := OpenDesignText(FileName, AText);
  finally
    RemakingDesign := False;
  end;
  Result.UndoTexts.Free;
  Result.RedoTexts.Free;
  Result.UndoTexts := Undo;
  Result.RedoTexts := Redo;
  Result.Modified := True;
end;

{ the same code but for line ends and the trailing blank lines (an editor's text against a file's) }
function SameCode(const A, B: string): Boolean;
begin
  Result := A.Replace(#13#10, #10).TrimRight = B.Replace(#13#10, #10).TrimRight;
end;

procedure TIdeShell.UndoDesign(ADesign: TDesign);
begin
  if (ADesign = nil) or (ADesign.UndoTexts.Count = 0) then
    Exit;
  var Parts := ADesign.UndoTexts[ADesign.UndoTexts.Count - 1].Split([#0]);
  ADesign.UndoTexts.Delete(ADesign.UndoTexts.Count - 1);
  var Unit_ := ChangeFileExt(ADesign.FileName, '.pas');
  if Length(Parts) = 3 then
  begin
    ADesign.RedoTexts.Add(ADesign.SavedText + #0 + Parts[1] + #0 + Parts[2]);
    { the unit back too - unless it was changed since (then the code stays, the form goes back) }
    if SameCode(UnitText(Unit_), Parts[2]) then
      SetUnitText(Unit_, Parts[1], False);
  end
  else
    ADesign.RedoTexts.Add(ADesign.SavedText);
  RemakeDesign(ADesign, Parts[0]);
end;

procedure TIdeShell.RedoDesign(ADesign: TDesign);
begin
  if (ADesign = nil) or (ADesign.RedoTexts.Count = 0) then
    Exit;
  var Parts := ADesign.RedoTexts[ADesign.RedoTexts.Count - 1].Split([#0]);
  ADesign.RedoTexts.Delete(ADesign.RedoTexts.Count - 1);
  var Unit_ := ChangeFileExt(ADesign.FileName, '.pas');
  if Length(Parts) = 3 then
  begin
    ADesign.UndoTexts.Add(ADesign.SavedText + #0 + Parts[1] + #0 + Parts[2]);
    if SameCode(UnitText(Unit_), Parts[1]) then
      SetUnitText(Unit_, Parts[2], False);
  end
  else
    ADesign.UndoTexts.Add(ADesign.SavedText);
  RemakeDesign(ADesign, Parts[0]);
end;

procedure TIdeShell.ApplyAlign(AAcross, ADown: Integer);
begin
  var Design := ActiveDesign;
  if Design = nil then
    Exit;
  case AAcross of
    1: Design.Designer.AlignSelection(daLefts);
    2: Design.Designer.AlignSelection(daCenters);
    3: Design.Designer.AlignSelection(daRights);
    4: Design.Designer.AlignSelection(daSpaceAcross);
    5: Design.Designer.AlignSelection(daCenterInWindowAcross);
  end;
  case ADown of
    1: Design.Designer.AlignSelection(daTops);
    2: Design.Designer.AlignSelection(daMiddles);
    3: Design.Designer.AlignSelection(daBottoms);
    4: Design.Designer.AlignSelection(daSpaceDown);
    5: Design.Designer.AlignSelection(daCenterInWindowDown);
  end;
end;

procedure TIdeShell.ApplySize(AWidthHow: Integer; AWidth: Single; AHeightHow: Integer; AHeight: Single);
begin
  var Design := ActiveDesign;
  if Design = nil then
    Exit;
  case AWidthHow of
    1: Design.Designer.SizeSelection(dsWidthSmallest);
    2: Design.Designer.SizeSelection(dsWidthLargest);
    3: Design.Designer.SizeSelectionTo(AWidth, 0);
  end;
  case AHeightHow of
    1: Design.Designer.SizeSelection(dsHeightSmallest);
    2: Design.Designer.SizeSelection(dsHeightLargest);
    3: Design.Designer.SizeSelectionTo(0, AHeight);
  end;
end;

function TIdeShell.TabStops(AParent: UI.Controls.TControl): TArray<UI.Controls.TControl>;
begin
  Result := nil;
  for var Index := 0 to AParent.ChildCount - 1 do
    if AParent.Children[Index].TabStop then
      Result := Result + [AParent.Children[Index]];
  for var Outer := 1 to High(Result) do
    for var Inner := Outer downto 1 do
    begin
      if Result[Inner - 1].TabOrder <= Result[Inner].TabOrder then
        Break;
      var Swap := Result[Inner - 1];
      Result[Inner - 1] := Result[Inner];
      Result[Inner] := Swap;
    end;
end;

procedure TIdeShell.ApplyTabOrder(const AOrder: TArray<UI.Controls.TControl>);
begin
  for var Index := 0 to High(AOrder) do
    AOrder[Index].TabOrder := Index;
  if Assigned(ActiveDesign) then
    ActiveDesign.Designer.Modified;
end;

function TIdeShell.AboutText: string;
begin
  var Built := FormatDateTime('yyyy-mm-dd hh:nn', TFile.GetLastWriteTime(ParamStr(0)));
  var Lines: TArray<string> := [ProductName + ' ' + IdeVersion + ' (' + ProductCodename + ')', Format(SRes(@SSplashBuild), [Built]),
    ParamStr(0), '', SRes(@SAboutLoadedPackages)];
  { the packages beside the IDE that it has loaded (the rtl, ui and the design packages), then the installed ones }
  var Loaded := TStringList.Create;
  try
    Loaded.Sorted := True;
    { the packages are beside the IDE or on the PATH (a test run's IDE uses bin's): each name loaded, once }
    Loaded.Duplicates := dupIgnore;
    var Folders: TArray<string> := [ExtractFilePath(ParamStr(0))];
    for var Folder in GetEnvironmentVariable('PATH').Split([';']) do
      if (Trim(Folder) <> '') and DirectoryExists(Trim(Folder)) then
        Folders := Folders + [Trim(Folder)];
    for var Folder in Folders do
      for var FileName in TDirectory.GetFiles(Folder, '*.fpl') do
        if GetModuleHandle(PChar(ExtractFileName(FileName))) <> 0 then
          Loaded.Add('  ' + ExtractFileName(FileName));
    for var Name in Loaded do
      Lines := Lines + [Name];
  finally
    Loaded.Free;
  end;
  for var Installed in InstalledPackages do
    if Installed.Handle <> 0 then
      Lines := Lines + ['  ' + Installed.FileName];
  Result := string.Join(sLineBreak, Lines);
end;

function TIdeShell.FindErrorAt(const AAddress: string): Boolean;
begin
  Result := False;
  var Address := Trim(AAddress).Replace('$', '').Replace('0x', '');
  if (Address = '') or (LastOutput = '') or not FileExists(LastOutput) then
    Exit;
  var Answer := '';
  RunCommand(ExtractFilePath(ParamStr(0)) + 'lumidbg.exe', ['where', LastOutput, '=' + Address], Answer, [poNoConsole]);
  for var Line in Answer.Split([#10]) do
  begin
    var Event := ParseJsonObject(Trim(Line));
    if Event = nil then
      Continue;
    try
      if Event.Contains('file') then
      begin
        var FileName := ExpandFileName(ExtractFilePath(LastOutput) + Event.S['file']);
        if not FileExists(FileName) and (FFolder <> '') then
          FileName := TPath.Combine(FFolder, ExtractFileName(Event.S['file']));
        var Place := Default(TCodePlace);
        Place.FileName := FileName;
        Place.Line := Event.I['line'];
        Place.Column := 1;
        Result := FileExists(FileName);
        if Result then
          GoToPlace(Place);
      end;
    finally
      Event.Free;
    end;
  end;
end;

function TIdeShell.BugReportText: string;
type
  TVersionInfo = record
    Size, Major, Minor, Build, Platform_: Cardinal;
    ServicePack: array[0..127] of WideChar;
    Rest: array[0..7] of Byte;
  end;
  TRtlGetVersion = function(var AInfo: TVersionInfo): Integer; stdcall;
begin
  { Windows' own version (RtlGetVersion: GetVersionEx answers what the manifest claims) }
  var Windows_ := '';
  var GetVersion := TRtlGetVersion(GetProcAddress(GetModuleHandle('ntdll.dll'), 'RtlGetVersion'));
  if Assigned(GetVersion) then
  begin
    var Info := Default(TVersionInfo);
    Info.Size := SizeOf(Info);
    if GetVersion(Info) = 0 then
      Windows_ := Format('Windows %d.%d.%d', [Info.Major, Info.Minor, Info.Build]);
  end;
  Result := AboutText + sLineBreak + sLineBreak + Windows_ + sLineBreak;
  { the error log's newest part: it keeps the last 200 KB, a report the last 20 }
  var ErrorLog := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'Lumi\lumiStudio\errors.log';
  if FileExists(ErrorLog) then
  begin
    var Logged := TFile.ReadAllText(ErrorLog, TEncoding.UTF8);
    if Length(Logged) > 20000 then
    begin
      Logged := Copy(Logged, Length(Logged) - 20000 + 1, MaxInt);
      var Entry := Pos('---- ', Logged);
      if Entry > 0 then
        Logged := Copy(Logged, Entry, MaxInt);
    end;
    Result := Result + sLineBreak + '---- errors.log' + sLineBreak + Logged;
  end;
end;

function TIdeShell.CreateBugReport: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'Lumi\lumiStudio\bugreport.txt';
  ForceDirectories(ExtractFilePath(Result));
  TFile.WriteAllText(Result, BugReportText, TEncoding.UTF8);
  { a tab that shows it already: read again }
  var Editor := OpenFile(Result);
  if Assigned(Editor) then
    Editor.LoadFromFile(Result);
end;

procedure TIdeShell.ClearAllMessages;
begin
  Errors.Items.Clear;
  SearchResults.Items.Clear;
  Output.Clear;
  if Assigned(MessageInfoTree) then
  begin
    MessageInfoTree.RootNodes.Clear;
    MessageInfoTree.Invalidate;
  end;
end;

procedure TIdeShell.AddEventComment(const AText: string);
begin
  if Trim(AText) = '' then
    Exit;
  EventLog.Items.Add(FormatDateTime('hh:nn:ss.zzz', Now) + '  // ' + Trim(AText));
  EventLog.SelectedIndex := EventLog.Items.Count - 1;
end;

function TIdeShell.MessageInfoText(AOnlySelected: Boolean): string;
begin
  var Lines: TArray<string> := nil;
  if Assigned(MessageInfoTree) then
    for var Index := 0 to MessageInfoTree.RootNodes.Count - 1 do
    begin
      var Node := TTreeNode(MessageInfoTree.RootNodes[Index]);
      if AOnlySelected and (MessageInfoTree.SelectedNode <> Node) and
        ((MessageInfoTree.SelectedNode = nil) or (MessageInfoTree.SelectedNode.Parent <> Node)) then
        Continue;
      Lines := Lines + [Node.Text];
      for var Child := 0 to Node.Children.Count - 1 do
        Lines := Lines + ['    ' + TTreeNode(Node.Children[Child]).Text];
    end;
  Result := string.Join(sLineBreak, Lines);
end;

function TIdeShell.MarkdownLinkFile(const AHref, AKind, AFromFile: string): string;
begin
  Result := '';
  var Target := AHref;
  if Pos('#', Target) > 0 then
    Target := Copy(Target, 1, Pos('#', Target) - 1);
  if (AKind = 'external') or (Target = '') or (Pos('://', Target) > 0) then
    Exit;
  Target := Target.Replace('/', PathDelim);
  if (AKind = 'wiki') and (ExtractFileExt(Target) = '') then
    Target := Target + '.md';
  Result := ExpandFileName(TPath.Combine(ExtractFilePath(AFromFile), Target));
end;

procedure TIdeShell.MarkdownLinkClick(ASender: TObject; const AHref, AKind: string; ACtrl: Boolean);
begin
  { the document: the preview's page's file }
  var FromFile := '';
  if (ASender is UI.Controls.TControl) and Assigned(UI.Controls.TControl(ASender).Parent) then
    FromFile := UI.Controls.TControl(ASender).Parent.Hint;
  var Target := MarkdownLinkFile(AHref, AKind, FromFile);
  if Target = '' then
  begin
    if Pos('://', AHref) > 0 then
      Winapi.ShellAPI.ShellExecuteW(0, 'open', PWideChar(UnicodeString(AHref)), nil, nil, SW_SHOWNORMAL);
  end
  else if FileExists(Target) then
    OpenFile(Target)
  else
    Log(Format(SRes(@SFileAtCursorNotFound), [Target]));
end;

procedure TIdeShell.AboutDialog;
begin
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdHelpAbout)), 576, 600);
  try
    { the client: the splash's 560 x 320 picture over the information }
    Dialog.ClientWidth := 560;
    var Picture := TIdeSplash.Create(Dialog);
    Picture.Parent := Dialog;
    Picture.Align := alTop;
    Picture.Height := 320;
    Picture.Title := ProductName;
    Picture.Codename := ProductCodename;
    Picture.Detail := IdeVersion + '  ' + Format(SRes(@SSplashBuild),
      [FormatDateTime('yyyy-mm-dd', FileDateToDateTime(FileAge(ParamStr(0))))]);
    var Info := TMemo.Create(Dialog);
    Info.Parent := Dialog;
    Info.Align := alClient;
    Info.ReadOnly := True;
    Info.Text := AboutText;
    { Copy at the left (the information as text, for a report), OK at the right }
    var Bar := TSCPanel.Create(Dialog);
    Bar.Parent := Dialog;
    Bar.Align := alBottom;
    Bar.Height := 44;
    var CopyButton := TSCButton.Create(Dialog);
    CopyButton.Parent := Bar;
    CopyButton.Caption := SRes(@SAboutCopy);
    CopyButton.SetBounds(12, 8, 96, 28);
    CopyButton.OnClick := ToolButtonHandler(procedure
      begin
        UI.Clipboard.Clipboard.AsText := AboutText;
      end);
    var Ok := TSCButton.Create(Dialog);
    Ok.Parent := Bar;
    Ok.Caption := SRes(@SDialogOk);
    Ok.ModalResult := mrOk;
    Ok.Default := True;
    Ok.Cancel := True;
    Ok.SetBounds(Dialog.ClientWidth - 96, 8, 84, 28);
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.ModalDialog(const ACaption: string; AWidth, AHeight: Integer): Vcl.Forms.TForm;
begin
  Result := Vcl.Forms.TForm.CreateNew(Self);
  { a menu item's '...' is not the dialog's title }
  Result.Caption := ACaption.TrimRight(['.']).Trim;
  Result.BorderStyle := bsDialog;
  Result.Position := poOwnerFormCenter;
  Result.SetBounds(0, 0, AWidth, AHeight);
end;

{ OK and Cancel at the bottom right (Delphi's dialogs) }
procedure TIdeShell.DialogButtons(ADialog: Vcl.Forms.TForm);
begin
  var Bar := TSCPanel.Create(ADialog);
  Bar.Parent := ADialog;
  Bar.Align := alBottom;
  Bar.Height := 44;
  var Cancel := TSCButton.Create(ADialog);
  Cancel.Parent := Bar;
  Cancel.Caption := SRes(@SDialogCancel);
  Cancel.ModalResult := mrCancel;
  Cancel.Cancel := True;
  Cancel.SetBounds(ADialog.ClientWidth - 96, 8, 84, 28);
  var Ok := TSCButton.Create(ADialog);
  Ok.Parent := Bar;
  Ok.Caption := SRes(@SDialogOk);
  Ok.ModalResult := mrOk;
  Ok.Default := True;
  Ok.SetBounds(ADialog.ClientWidth - 188, 8, 84, 28);
end;

type
  TClickHolder = class(TComponent)
  public
    Action: TProc;
    procedure Click(Sender: TObject);
  end;

procedure TClickHolder.Click(Sender: TObject);
begin
  Action();
end;

function TabOrderMoveHandler(const AMove: TProc<Integer>; ADelta: Integer): TNotifyEvent;
begin
  var Holder := TClickHolder.Create(Application);
  Holder.Action := procedure begin AMove(ADelta); end;
  Result := Holder.Click;
end;

function RadioGroupOf(ADialog: Vcl.Forms.TForm; const ACaption: string; const AItems: array of string;
  ALeft, AWidth: Integer): TRadioGroup;
begin
  Result := TRadioGroup.Create(ADialog);
  Result.Parent := ADialog;
  Result.Caption := ACaption;
  for var Item in AItems do
    Result.Items.Add(Item);
  Result.ItemIndex := 0;
  Result.SetBounds(ALeft, 12, AWidth, 190);
end;

procedure TIdeShell.AlignDialog;
begin
  if (ActiveDesign = nil) or (ActiveDesign.Designer.SelectionCount = 0) then
    Exit;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdEditAlign)), 460, 290);
  try
    var Across := RadioGroupOf(Dialog, SRes(@SAlignAcross), [SRes(@SNoChange), SRes(@SAlignLefts), SRes(@SAlignCenters),
      SRes(@SAlignRights), SRes(@SSpaceEqually), SRes(@SCenterInWindow)], 12, 210);
    var Down := RadioGroupOf(Dialog, SRes(@SAlignDown), [SRes(@SNoChange), SRes(@SAlignTops), SRes(@SAlignCenters),
      SRes(@SAlignBottoms), SRes(@SSpaceEqually), SRes(@SCenterInWindow)], 232, 210);
    DialogButtons(Dialog);
    if Dialog.ShowModal = mrOk then
      ApplyAlign(Across.ItemIndex, Down.ItemIndex);
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.SizeDialog;
begin
  if (ActiveDesign = nil) or (ActiveDesign.Designer.SelectionCount = 0) then
    Exit;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdEditSize)), 460, 290);
  try
    var Width := RadioGroupOf(Dialog, SRes(@SSizeWidth), [SRes(@SNoChange), SRes(@SShrinkToSmallest),
      SRes(@SGrowToLargest), SRes(@SSizeValue)], 12, 210);
    var Height := RadioGroupOf(Dialog, SRes(@SSizeHeight), [SRes(@SNoChange), SRes(@SShrinkToSmallest),
      SRes(@SGrowToLargest), SRes(@SSizeValue)], 232, 210);
    var WidthValue := TSpinEdit.Create(Dialog);
    WidthValue.Parent := Dialog;
    WidthValue.Min := 1;
    WidthValue.Max := 10000;
    WidthValue.Value := ActiveDesign.Designer.Selected.Width;
    WidthValue.SetBounds(12, 206, 210, 28);
    var HeightValue := TSpinEdit.Create(Dialog);
    HeightValue.Parent := Dialog;
    HeightValue.Min := 1;
    HeightValue.Max := 10000;
    HeightValue.Value := ActiveDesign.Designer.Selected.Height;
    HeightValue.SetBounds(232, 206, 210, 28);
    DialogButtons(Dialog);
    if Dialog.ShowModal = mrOk then
      ApplySize(Width.ItemIndex, WidthValue.Value, Height.ItemIndex, HeightValue.Value);
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.ScaleDialog;
begin
  if ActiveDesign = nil then
    Exit;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdEditScale)), 260, 150);
  try
    var Percent := TSpinEdit.Create(Dialog);
    Percent.Parent := Dialog;
    Percent.Min := 10;
    Percent.Max := 1000;
    Percent.Value := 100;
    Percent.SetBounds(12, 16, 120, 28);
    DialogButtons(Dialog);
    if Dialog.ShowModal = mrOk then
      ActiveDesign.Designer.ScaleSelection(Round(Percent.Value));
  finally
    Dialog.Free;
  end;
end;

{ Delphi's Creation Order: the non-visual components, moved up and down }
procedure TIdeShell.CreationOrderDialog;
begin
  var Design := ActiveDesign;
  if Design = nil then
    Exit;
  var Order := Design.Designer.NonVisualComponents;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdEditCreationOrder)), 340, 380);
  try
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 12, 230, 300);
    for var Component in Order do
      List.Items.Add(Component.Name + ': ' + Component.ClassName);
    var Move := procedure(ADelta: Integer)
      begin
        var At := List.SelectedIndex;
        if (At < 0) or (At + ADelta < 0) or (At + ADelta > High(Order)) then
          Exit;
        var Swap := Order[At];
        Order[At] := Order[At + ADelta];
        Order[At + ADelta] := Swap;
        List.Items.Clear;
        for var Component in Order do
          List.Items.Add(Component.Name + ': ' + Component.ClassName);
        List.SelectedIndex := At + ADelta;
      end;
    var Up := TSCButton.Create(Dialog);
    Up.Parent := Dialog;
    Up.Caption := #$2191;
    Up.SetBounds(252, 12, 72, 28);
    Up.OnClick := TabOrderMoveHandler(Move, -1);
    var Down := TSCButton.Create(Dialog);
    Down.Parent := Dialog;
    Down.Caption := #$2193;
    Down.SetBounds(252, 46, 72, 28);
    Down.OnClick := TabOrderMoveHandler(Move, 1);
    if List.Items.Count > 0 then
      List.SelectedIndex := 0;
    DialogButtons(Dialog);
    if Dialog.ShowModal = mrOk then
      Design.Designer.SetCreationOrder(Order);
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.TabOrderDialog;
begin
  var Design := ActiveDesign;
  if Design = nil then
    Exit;
  { the tab stops of the selected container, else of the form }
  var Container: UI.Controls.TControl := Design.Surface;
  if Assigned(Design.Designer.Selected) and Design.Designer.Selected.AcceptsControls then
    Container := Design.Designer.Selected;
  var Order := TabStops(Container);
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdEditTabOrder)), 340, 380);
  try
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 12, 230, 300);
    for var Control in Order do
      List.Items.Add(Control.Name + ': ' + Control.ClassName);
    var Move := procedure(ADelta: Integer)
      begin
        var At := List.SelectedIndex;
        if (At < 0) or (At + ADelta < 0) or (At + ADelta > High(Order)) then
          Exit;
        var Swap := Order[At];
        Order[At] := Order[At + ADelta];
        Order[At + ADelta] := Swap;
        List.Items.Clear;
        for var Control in Order do
          List.Items.Add(Control.Name + ': ' + Control.ClassName);
        List.SelectedIndex := At + ADelta;
      end;
    var Up := TSCButton.Create(Dialog);
    Up.Parent := Dialog;
    Up.Caption := #$2191;
    Up.SetBounds(252, 12, 72, 28);
    Up.OnClick := TabOrderMoveHandler(Move, -1);
    var Down := TSCButton.Create(Dialog);
    Down.Parent := Dialog;
    Down.Caption := #$2193;
    Down.SetBounds(252, 46, 72, 28);
    Down.OnClick := TabOrderMoveHandler(Move, 1);
    if List.Items.Count > 0 then
      List.SelectedIndex := 0;
    DialogButtons(Dialog);
    if Dialog.ShowModal = mrOk then
      ApplyTabOrder(Order);
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.AddCommandItems(APopup: TSCPopupMenu; const ALayout: TArray<string>);
begin
  var Parent: TSCMenuItem := nil;
  for var Entry in ALayout do
    if Entry = '-' then
    begin
      if Assigned(Parent) then Parent.AddSeparator else APopup.AddSeparator;
    end
    else if Entry.StartsWith('>') then
      Parent := APopup.AddSubmenu(Copy(Entry, 2, MaxInt))
    else if Entry = '<' then
      Parent := nil
    else
    begin
      var Command := FindCommand(Entry);
      if Command = nil then
        Continue;
      var Item := if Assigned(Parent) then Parent.AddItem(Command.TitleText, MenuClickOf(Command.Id), Command.Shortcut,
        IconOfCommand(Command.Id))
        else APopup.AddItem(Command.TitleText, MenuClickOf(Command.Id), Command.Shortcut, IconOfCommand(Command.Id));
      Item.Enabled := Command.IsEnabled;
    end;
end;

function TIdeShell.EditorMenuLayout: TArray<string>;
begin
  Result := nil;
  if DebugRunning then
    Result := ['run.toggleBreakpoint', 'run.toCursor', 'run.inspect', 'run.evaluate', 'run.addWatch', '-'];
  { in a test's method: run or debug it }
  if TestAtCaret(ActiveEditor) <> '' then
    Result := Result + ['run.testAtCursor', 'run.debugTestAtCursor', '-'];
  Result := Result + ['edit.quickFix', '-',
    '>' + SRes(@SMenuGoTo), 'editor.findDeclaration', 'editor.peekDefinition', '-', 'search.findReferences',
      'search.findLocalReferences', '-', 'search.callHierarchy', 'search.typeHierarchy', '-', 'editor.back', 'editor.forward', '<',
    'editor.openFileAtCursor', 'search.browseSymbol', '-',
    '>' + SRes(@SCmdRefactor), 'refactor.rename', 'refactor.renameUnit', 'refactor.move', '-',
      'refactor.declareVariable', 'refactor.declareField', 'refactor.introduceVariable', 'refactor.introduceField',
      'refactor.inlineVariable', '-',
      'refactor.extractMethod', 'refactor.extractConstant', 'refactor.extractResourceString', '-',
      'refactor.encapsulateField', 'refactor.changeParams', 'refactor.constParameters', 'refactor.safeDelete', '-',
      'refactor.convertToFormat', 'refactor.completeCase', 'refactor.removeWith', 'refactor.syncEdit', '-',
      'refactor.pullMembersUp', 'refactor.pushMembersDown', '-', 'refactor.cleanUses', 'refactor.findUnit', '<',
    '>' + SRes(@SMenuSurround), 'edit.surround.begin', '-', 'edit.surround.tryFinally', 'edit.surround.tryExcept', '-',
      'edit.surround.if', 'edit.surround.for', 'edit.surround.while', '<',
    'editor.completeClass', 'edit.formatSource', '-',
    'edit.cut', 'edit.copy', 'edit.paste', '-',
    'editor.toggleCase', '>' + SRes(@SMenuSelection), 'edit.expandSelection', 'edit.shrinkSelection', '-', 'edit.selectNextOccurrence', 'edit.selectAllOccurrences', '-', 'edit.addCaretAbove',
      'edit.addCaretBelow', '<',
    'edit.duplicateLine', '-',
    '>' + SRes(@SMenuFolding), 'editor.toggleFold', 'editor.foldCurrent', 'editor.unfoldCurrent', '-', 'editor.foldUnit',
    'editor.foldMethods', 'editor.foldNested', 'editor.foldTypes', 'editor.foldRegions', '-', 'editor.foldAll', 'editor.unfoldAll', '<', '-',
    'editor.addToDo', 'git.blameLine', '-',
    '>' + SRes(@SMenuEncoding), 'editor.encoding.utf8', 'editor.encoding.utf8bom', '-', 'editor.encoding.utf16le',
      'editor.encoding.utf16be', '-', 'editor.encoding.ansi', '<',
    '>' + SRes(@SMenuReopenEncoding), 'editor.reopen.utf8', 'editor.reopen.utf8bom', '-', 'editor.reopen.utf16le',
      'editor.reopen.utf16be', '-', 'editor.reopen.ansi', '<',
    '>' + SRes(@SMenuLineEnding), 'editor.lineEnding.crlf', 'editor.lineEnding.lf', '<', '-'];
  { Toggle Bookmarks > and Goto Bookmarks >: 0 to 9 (Ctrl+Shift+digit, Ctrl+digit in the editor) }
  for var Kind in ['toggle', 'goto'] do
  begin
    Result := Result + ['>' + SRes(if Kind = 'toggle' then @SMenuToggleBookmarks else @SMenuGotoBookmarks)];
    for var Slot := 0 to 9 do
      Result := Result + ['editor.bookmark.' + Kind + '.' + IntToStr(Slot)];
    Result := Result + ['<'];
  end;
  Result := Result + ['-'];
  if not DebugRunning then
    Result := Result + ['>' + SRes(@SCmdRun), 'run.toggleBreakpoint', 'run.toCursor', 'run.inspect',
      'run.evaluate', 'run.addWatch', '<', '-'];
  Result := Result + ['view.toggleFormUnit', 'file.close', '-', 'tools.options'];
end;

procedure TIdeShell.ZoomActive(AStep: Integer);
begin
  var Design := if Assigned(Tabs.ActivePage) then DesignOnPage(Tabs.ActivePage) else nil;
  if Assigned(Design) and Design.Showing then
  begin
    { 2: Zoom to Fit (d7studio's) - the whole form in the area, its frame and margins too }
    if AStep = 2 then
    begin
      if (Design.Surface.Width > 0) and (Design.Surface.Height > 0) then
        Design.Surface.Zoom := Min((Design.Backdrop.Width - 2 * DesignMargin - 4) / Design.Surface.Width,
          (Design.Backdrop.Height - 2 * DesignMargin - DesignCaption - 4) / Design.Surface.Height);
    end
    else
      Design.Surface.Zoom := if AStep = 0 then 1 else if AStep > 0 then Design.Surface.Zoom * 1.1
        else Design.Surface.Zoom / 1.1;
    PlaceDesigns;
  end
  else if Assigned(ActiveEditor) and (AStep <> 2) then
    if AStep = 0 then ActiveEditor.ZoomReset
    else if AStep > 0 then ActiveEditor.ZoomIn
    else ActiveEditor.ZoomOut;
end;

function TIdeShell.ReferenceCount(const ASources: TArray<TSourceText>; const AName: string): Integer;
begin
  Result := 0;
  if AName = '' then
    Exit;
  var Lower := LowerCase(AName);
  for var Source in ASources do
    for var Line in Source.Text.Replace(#13, '').Split([#10]) do
    begin
      var Code := LowerCase(Line);
      var Head := TrimLeft(Code);
      if Head.StartsWith('procedure ') or Head.StartsWith('function ') or Head.StartsWith('constructor ') or
        Head.StartsWith('destructor ') or Head.StartsWith('class procedure ') or Head.StartsWith('class function ') then
        Continue;
      { not in a // comment or a string (enough for a count) }
      if Pos('//', Code) > 0 then
        Code := Copy(Code, 1, Pos('//', Code) - 1);
      var At := Pos(Lower, Code);
      while At > 0 do
      begin
        var Before := if At > 1 then Code[At - 1] else ' ';
        var After := if At + Length(Lower) <= Length(Code) then Code[At + Length(Lower)] else ' ';
        if not CharInSet(Before, ['a'..'z', '0'..'9', '_']) and not CharInSet(After, ['a'..'z', '0'..'9', '_']) and
          (Copy(Code, 1, At).CountChar('''') mod 2 = 0) then
          Inc(Result);
        At := Pos(Lower, Code, At + 1);
      end;
    end;
end;

{ a routine's parameter names from its outline detail: "(const A, B: string; var C: Integer): Boolean" -> A, B, C }
function ParameterNamesOf(const ADetail: string): TArray<string>;
begin
  Result := nil;
  var Open := Pos('(', ADetail);
  var Close := Pos(')', ADetail);
  if (Open = 0) or (Close <= Open) then
    Exit;
  for var Group in Copy(ADetail, Open + 1, Close - Open - 1).Split([';']) do
  begin
    var Names := Group;
    if Pos(':', Names) > 0 then
      Names := Copy(Names, 1, Pos(':', Names) - 1);
    for var Name in Names.Split([',']) do
    begin
      var Bare := Trim(Name);
      for var Modifier in ['const ', 'var ', 'out ', 'constref '] do
        if LowerCase(Bare).StartsWith(Modifier) then
          Bare := Trim(Copy(Bare, Length(Modifier) + 1, MaxInt));
      if Bare <> '' then
        Result := Result + [Bare];
    end;
  end;
end;

{ ALine's hint: the first call "Name(" of a routine in ARoutines (name=parameters), outside strings and // comments;
  '' when it calls none }
function ParameterHintOf(const ALine: string; ARoutines: TStrings): string;
begin
  Result := '';
  var Code := ALine;
  if Pos('//', Code) > 0 then
    Code := Copy(Code, 1, Pos('//', Code) - 1);
  var Head := LowerCase(TrimLeft(Code));
  if Head.StartsWith('procedure ') or Head.StartsWith('function ') then
    Exit;
  var At := 1;
  while At <= Length(Code) do
  begin
    if Code[At] = '''' then
    begin
      var Close := Pos('''', Code, At + 1);
      At := if Close = 0 then Length(Code) + 1 else Close + 1;
      Continue;
    end;
    if CharInSet(Code[At], ['A'..'Z', 'a'..'z', '_']) and ((At = 1) or not CharInSet(Code[At - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.'])) then
    begin
      var Start := At;
      while (At <= Length(Code)) and CharInSet(Code[At], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
        Inc(At);
      var Name := Copy(Code, Start, At - Start);
      var Rest := TrimLeft(Copy(Code, At, MaxInt));
      var Index := ARoutines.IndexOfName(Name);
      if Rest.StartsWith('(') and (Index >= 0) and (ARoutines.ValueFromIndex[Index] <> '') then
        Exit(Name + '(' + ARoutines.ValueFromIndex[Index] + ')');
      Continue;
    end;
    Inc(At);
  end;
end;

procedure TIdeShell.RefreshParameterHints(AEditor: TSCCodeEditor; const AFileName: string);
begin
  if AEditor = nil then
    Exit;
  AEditor.ClearD2DInlineHints;
  if not EditorsParameterNames or not ',.pas,.dpr,'.Contains(',' + LowerCase(ExtractFileExt(AFileName)) + ',') then
    Exit;
  { the project's routines with parameters: name=A, B, C }
  var Routines := TStringList.Create;
  try
    Routines.CaseSensitive := False;
    for var Source in ProjectSources do
    begin
      var Outline := Outlines.Outline(Source.FileName, Source.Text);
      for var Index := 0 to Outline.Root.Count - 1 do
        if (Outline.Root[Index].Kind = okRoutine) and (Pos('(', Outline.Root[Index].Detail) > 0) then
          Routines.Values[LastNamePart(Outline.Root[Index].Name)] :=
            string.Join(', ', ParameterNamesOf(Outline.Root[Index].Detail));
    end;
    for var LineIndex := 0 to AEditor.Lines.Count - 1 do
    begin
      var Hint := ParameterHintOf(AEditor.Lines[LineIndex], Routines);
      if Hint <> '' then
        AEditor.AddD2DInlineHint(LineIndex, Hint);
    end;
  finally
    Routines.Free;
  end;
end;

procedure TIdeShell.ApplyStickyScroll(AEditor: TSCCodeEditor);
begin
  if AEditor = nil then
    Exit;
  var Sticky := AEditor.FindComponent('StickyScroll') as TSCStickyScroll;
  if EditorsStickyScroll and (Sticky = nil) then
  begin
    Sticky := TSCStickyScroll.Create(AEditor);
    Sticky.Name := 'StickyScroll';
    Sticky.Editor := AEditor;
  end
  else if not EditorsStickyScroll and Assigned(Sticky) then
    Sticky.Free;
end;

function TIdeShell.OverrideMarks(AEditor: TSCCodeEditor; const AFileName: string): TArray<TOverrideMark>;
type
  TMethodAt = record
    TypeName, Name: string;
    IsOverride: Boolean;
    Place: TCodePlace;
  end;
begin
  Result := nil;
  if not ',.pas,.dpr,'.Contains(',' + LowerCase(ExtractFileExt(AFileName)) + ',') then
    Exit;
  { the classes of the project (this file as it is in its editor): each one's first base, its methods }
  var TypeNames, TypeBases: TArray<string>;
  var Methods: TArray<TMethodAt> := nil;
  var Sources := ProjectSources;
  var Seen := False;
  for var Index := 0 to High(Sources) do
    if SameText(Sources[Index].FileName, AFileName) then
    begin
      Sources[Index].Text := AEditor.Text;
      Seen := True;
    end;
  if not Seen then
  begin
    var Own: TSourceText;
    Own.FileName := AFileName;
    Own.Text := AEditor.Text;
    Sources := Sources + [Own];
  end;
  for var Source in Sources do
  begin
    var Lines := Source.Text.Replace(#13#10, #10).Split([#10]);
    var Outline := Outlines.Outline(Source.FileName, Source.Text);
    for var TypeNode in Outline.Types do
    begin
      var Detail := TypeNode.Detail;
      var Base := '';
      if (Pos('(', Detail) > 0) and (Pos(')', Detail) > Pos('(', Detail)) then
        Base := Trim(Copy(Detail, Pos('(', Detail) + 1, Pos(')', Detail) - Pos('(', Detail) - 1).Split([','])[0]);
      TypeNames := TypeNames + [TypeNode.Name];
      TypeBases := TypeBases + [Base];
      for var Member := 0 to TypeNode.Count - 1 do
        if TypeNode[Member].Kind = okMethod then
        begin
          var Method: TMethodAt;
          Method.TypeName := TypeNode.Name;
          Method.Name := TypeNode[Member].Name;
          var Heading := if (TypeNode[Member].Line >= 1) and (TypeNode[Member].Line <= Length(Lines)) then
            LowerCase(Lines[TypeNode[Member].Line - 1]) else '';
          Method.IsOverride := Heading.Contains('override;') or Heading.Contains('override ');
          Method.Place.FileName := Source.FileName;
          Method.Place.Line := TypeNode[Member].Line;
          Method.Place.Column := TypeNode[Member].Column;
          Methods := Methods + [Method];
        end;
    end;
  end;
  var BaseOf := function(const AType: string): string
    begin
      Result := '';
      for var Index := 0 to High(TypeNames) do
        if SameText(TypeNames[Index], AType) then
          Exit(TypeBases[Index]);
    end;
  var MethodOf := function(const AType, AName: string): Integer
    begin
      Result := -1;
      for var Index := 0 to High(Methods) do
        if SameText(Methods[Index].TypeName, AType) and SameText(Methods[Index].Name, AName) then
          Exit(Index);
    end;
  { does AType descend from AAncestor (through the first bases) }
  var Descends := function(const AType, AAncestor: string): Boolean
    begin
      Result := False;
      var Current := BaseOf(AType);
      for var Depth := 1 to 16 do
      begin
        if Current = '' then
          Exit;
        if SameText(Current, AAncestor) then
          Exit(True);
        Current := BaseOf(Current);
      end;
    end;
  var Outline := Outlines.Outline(AFileName, AEditor.Text);
  for var Method in Methods do
  begin
    if not SameText(Method.Place.FileName, AFileName) then
      Continue;
    var Mark := Default(TOverrideMark);
    Mark.TypeName := Method.TypeName;
    { the ancestor's that it overrides: the nearest one that declares it }
    if Method.IsOverride then
    begin
      var Current := BaseOf(Method.TypeName);
      for var Depth := 1 to 16 do
      begin
        if Current = '' then
          Break;
        var At := MethodOf(Current, Method.Name);
        if At >= 0 then
        begin
          Mark.Overrides := [Methods[At].TypeName + '.' + Methods[At].Name];
          Mark.OverridePlaces := [Methods[At].Place];
          Break;
        end;
        Current := BaseOf(Current);
      end;
    end;
    { the descendants' that override it }
    for var Other in Methods do
      if Other.IsOverride and SameText(Other.Name, Method.Name) and Descends(Other.TypeName, Method.TypeName) then
      begin
        Mark.Overridden := Mark.Overridden + [Other.TypeName + '.' + Other.Name];
        Mark.OverriddenPlaces := Mark.OverriddenPlaces + [Other.Place];
      end;
    if (Length(Mark.Overrides) = 0) and (Length(Mark.Overridden) = 0) then
      Continue;
    { at the declaration and at the implementation }
    Mark.Line0 := Method.Place.Line - 1;
    Result := Result + [Mark];
    for var Index := 0 to Outline.Root.Count - 1 do
      if (Outline.Root[Index].Kind = okRoutine) and SameText(Outline.Root[Index].Name, Method.TypeName + '.' + Method.Name) then
      begin
        Mark.Line0 := Outline.Root[Index].Line - 1;
        Result := Result + [Mark];
      end;
  end;
end;

procedure TIdeShell.RefreshOverrideMarks(AEditor: TSCCodeEditor; const AFileName: string);
begin
  if AEditor = nil then
    Exit;
  var Glyphs: TArray<TEditorLineGlyph> := nil;
  for var Mark in OverrideMarks(AEditor, AFileName) do
  begin
    var Glyph: TEditorLineGlyph;
    Glyph.Line := Mark.Line0;
    Glyph.Overrides := Length(Mark.Overrides) > 0;
    Glyph.Overridden := Length(Mark.Overridden) > 0;
    var Hints: TArray<string> := nil;
    if Glyph.Overrides then
      Hints := Hints + [Format(SRes(@SOverridesMethod), [string.Join(', ', Mark.Overrides)])];
    if Glyph.Overridden then
      Hints := Hints + [Format(SRes(@SOverriddenIn), [string.Join(', ', Mark.Overridden)])];
    Glyph.Hint := string.Join(sLineBreak, Hints);
    Glyphs := Glyphs + [Glyph];
  end;
  AEditor.LineGlyphs := Glyphs;
  AEditor.OnLineGlyphClick := OverrideMarkClick;
end;

{ a menu item's going to APlace (made from an argument: a closure in a loop would share the loop's variable) }
function GoToPlaceHandler(AShell: TIdeShell; const APlace: TCodePlace): TMenuClickEvent;
begin
  Result := procedure(AItem: TObject)
    begin
      AShell.RecordPlace;
      AShell.GoToPlace(APlace);
    end;
end;

procedure TIdeShell.OverrideMarkClick(ASender: TObject; ALine: Integer; const AScreenPoint: TPoint);
begin
  if not (ASender is TSCCodeEditor) or (Tabs.ActivePage = nil) then
    Exit;
  var Editor := TSCCodeEditor(ASender);
  var FileName := Tabs.ActivePage.Hint;
  for var Mark in OverrideMarks(Editor, FileName) do
  begin
    if Mark.Line0 <> ALine then
      Continue;
    var Popup := TSCPopupMenu.Create(Self);
    var Titles := Mark.Overrides + Mark.Overridden;
    var Places := Mark.OverridePlaces + Mark.OverriddenPlaces;
    for var Index := 0 to High(Titles) do
      Popup.AddItem(Titles[Index], GoToPlaceHandler(Self, Places[Index]));
    Popup.AddSeparator;
    var TypeName := Mark.TypeName;
    Popup.AddItem(SRes(@SCmdSearchTypeHierarchy), procedure(AItem: TObject)
      begin
        ShowTypeHierarchy(TypeName);
        ShowBottomPanel('hierarchy');
      end);
    Popup.Popup(AScreenPoint.X, AScreenPoint.Y);
    Exit;
  end;
end;

procedure TIdeShell.EditorCaretChanged(const ASender: TObject; const X, Y: Integer; const AOffset: Integer);
begin
  if ASender is TSCCodeEditor then
    RefreshNameSpots(TSCCodeEditor(ASender));
end;

procedure TIdeShell.RefreshNameSpots(AEditor: TSCCodeEditor; AForce: Boolean);
begin
  if AEditor = nil then
    Exit;
  var Word := AEditor.WordAtTextPosition(AEditor.TextPosition);
  if not IsValidIdent(Word) or IsReservedWord(Word) then
    Word := '';
  var Text := AEditor.Text;
  if not AForce and (AEditor = NameSpotsEditor) and SameText(Word, NameSpotsWord) and (Length(Text) = NameSpotsLength) then
    Exit;
  NameSpotsEditor := AEditor;
  NameSpotsWord := Word;
  NameSpotsLength := Length(Text);
  var Spots: TArray<TRect> := nil;
  var FileName := '';
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] = AEditor) then
      FileName := Tabs.Pages[Index].Hint;
  var IsPascal := ',.pas,.dpr,.dpk,.inc,.lpr,.pp,'.Contains(',' + LowerCase(ExtractFileExt(FileName)) + ',');
  { a name twice at least; Pascal's names (the case does not count), not its reserved words' }
  if IsPascal and (Word <> '') and (Length(Text) < 2000000) then
  begin
    var Lower := LowerCase(Word);
    for var Token in Tokenize(Text) do
    begin
      if Token.Kind = tkEnd then
        Break;
      if (Token.Kind = tkIdentifier) and (Token.Lower = Lower) then
        Spots := Spots + [Rect(Token.Column, Token.Line - 1, Token.Column + Length(Token.Text), Token.Line - 1)];
    end;
    if Length(Spots) < 2 then
      Spots := nil;
  end;
  AEditor.SetNameSpots(Spots);
  RefreshOverviewMarks(AEditor, FileName);
end;

procedure TIdeShell.RefreshOverviewMarks(AEditor: TSCCodeEditor; const AFileName: string);
begin
  if AEditor = nil then
    Exit;
  var Marks: TArray<TEditorOverviewMark> := nil;
  var Mark: TEditorOverviewMark;
  if AEditor = NameSpotsEditor then
    for var Spot in AEditor.NameSpots do
    begin
      Mark.Line := Spot.Top;
      Mark.Color := System.UITypes.TColor($C09060);
      Marks := Marks + [Mark];
    end;
  { the changed lines (the margin's marks): a run once, at its first line }
  for var Line := 0 to AEditor.Lines.Count - 1 do
    if (AEditor.Lines.LineState[Line] <> lsNone) and ((Line = 0) or (AEditor.Lines.LineState[Line - 1] = lsNone)) then
    begin
      Mark.Line := Line;
      Mark.Color := if AEditor.Lines.LineState[Line] = lsModified then System.UITypes.TColor($30B0E0)
        else System.UITypes.TColor($40A040);
      Marks := Marks + [Mark];
    end;
  var Prefix := LowerCase(AFileName) + '|';
  for var Key in DebugBreakpoints do
    if Key.StartsWith(Prefix) then
    begin
      Mark.Line := StrToIntDef(Copy(Key, Length(Prefix) + 1, MaxInt), 1) - 1;
      Mark.Color := System.UITypes.TColor($3030C8);
      Marks := Marks + [Mark];
    end;
  if DebugPaused and SameText(AFileName, ExecutionFile) and (ExecutionLine > 0) then
  begin
    Mark.Line := ExecutionLine - 1;
    Mark.Color := System.UITypes.TColor($B0582A);
    Marks := Marks + [Mark];
  end;
  AEditor.OverviewMarks := Marks;
end;

procedure TIdeShell.PeekDefinition;
begin
  var Editor := ActiveEditor;
  if (Editor = nil) or (Tabs.ActivePage = nil) then
    Exit;
  { again on its line: closed }
  if (PeekHost = Editor) and (PeekLine0 = Editor.TextPosition.Line + 1) then
  begin
    ClosePeek;
    Exit;
  end;
  var Target: string;
  var Line, Column: Integer;
  var Node: TOutlineNode;
  if not DeclarationAt(Editor, Editor.TextPosition, Target, Line, Column, Node) then
    Exit;
  var Lines := UnitText(Target).Replace(#13#10, #10).Split([#10]);
  { a routine or a type to its end; a declaration without a body to the next blank line or a lesser indentation; 15
    lines at most }
  var LastLine := Line;
  if Assigned(Node) and (Node.EndLine > Line) then
    LastLine := Node.EndLine
  else if Line <= Length(Lines) then
  begin
    var Indent := Length(Lines[Line - 1]) - Length(TrimLeft(Lines[Line - 1]));
    while (LastLine < Length(Lines)) and (LastLine < Line + 7) and (Trim(Lines[LastLine]) <> '') and
      (Length(Lines[LastLine]) - Length(TrimLeft(Lines[LastLine])) >= Indent) do
      Inc(LastLine);
  end;
  LastLine := Min(Min(LastLine, Line + 14), Length(Lines));
  var Shown: TArray<string> := nil;
  for var Index := Line - 1 to LastLine - 1 do
    Shown := Shown + [Lines[Index].Replace(#9, '  ')];
  if Length(Shown) = 0 then
    Exit;
  ClosePeek;
  PeekHost := Editor;
  PeekLine0 := Editor.TextPosition.Line + 1;
  PeekFile := Target;
  PeekTargetLine := Line;
  PeekLines := Shown;
  RefreshCodeLens(Editor, Tabs.ActivePage.Hint);
end;

procedure TIdeShell.ClosePeek;
begin
  var Host := PeekHost;
  PeekHost := nil;
  PeekLines := nil;
  if Host = nil then
    Exit;
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] = Host) then
      RefreshCodeLens(Host, Tabs.Pages[Index].Hint);
end;

procedure TIdeShell.AddPeekZone(AEditor: TSCCodeEditor);
begin
  var Header := ExtractFileName(PeekFile) + ' (' + IntToStr(PeekTargetLine) + ')';
  var Shown := PeekLines;
  var Background := AEditor.Colors.LeftMarginBackground;
  var Foreground := AEditor.Colors.EditorForeground;
  { the code in the editor's font }
  var CodeFont := AEditor.Fonts.Text.Name;
  var CodeSize := AEditor.Fonts.Text.Size;
  AEditor.AddD2DViewZonePainter(PeekLine0, Length(Shown) + 1, 8, procedure(ACanvas: TD2DCanvas; const ARect: TRect)
    begin
      var Row := (ARect.Height - 8) div (Length(Shown) + 1);
      ACanvas.FillRect(ARect, Background);
      ACanvas.FillRect(Rect(ARect.Left, ARect.Top + 1, ARect.Right, ARect.Top + 3), System.UITypes.TColor($C07830));
      ACanvas.FillRect(Rect(ARect.Left, ARect.Bottom - 3, ARect.Right, ARect.Bottom - 1), System.UITypes.TColor($C07830));
      ACanvas.DrawTextRect(Rect(ARect.Left, ARect.Top + 4, ARect.Right, ARect.Top + 4 + Row), Header, taLeftJustify,
        System.UITypes.TColor($A05000));
      var FontBefore := ACanvas.Font.Name;
      var SizeBefore := ACanvas.Font.Size;
      ACanvas.SetFont(CodeFont, CodeSize);
      for var Index := 0 to High(Shown) do
        ACanvas.DrawTextRect(Rect(ARect.Left, ARect.Top + 4 + Row * (Index + 1), ARect.Right, ARect.Top + 4 + Row * (Index + 2)),
          Shown[Index], taLeftJustify, Foreground);
      ACanvas.SetFont(FontBefore, SizeBefore);
    end);
end;

procedure TIdeShell.RefreshCodeLens(AEditor: TSCCodeEditor; const AFileName: string);
begin
  RefreshOverrideMarks(AEditor, AFileName);
  if AEditor = nil then
    Exit;
  AEditor.ClearD2DViewZones;
  if (AEditor = PeekHost) and (Length(PeekLines) > 0) then
    AddPeekZone(AEditor);
  if not EditorsCodeLens or not ',.pas,.dpr,'.Contains(',' + LowerCase(ExtractFileExt(AFileName)) + ',') then
    Exit;
  var Sources := ProjectSources;
  var Outline := Outlines.Outline(AFileName, AEditor.Text);
  for var Index := 0 to Outline.Root.Count - 1 do
  begin
    var Routine := Outline.Root[Index];
    if Routine.Kind <> okRoutine then
      Continue;
    var Name := LastNamePart(Routine.Name);
    var Line := Routine.Line - 1;
    var Column := Routine.Column;
    AEditor.AddD2DCodeLensAction(Line, Format(SRes(@SCodeLensReferences), [ReferenceCount(Sources, Name)]),
      CodeLensClick(Self, AEditor, Line, Column));
  end;
end;

procedure TIdeShell.FillCpu(AEvent: TJsonObject);
begin
  CpuList.Items.BeginUpdate;
  try
    CpuList.Items.Clear;
    var Registers := AEvent.O['registers'];
    var Names: TArray<string> := ['rax', 'rbx', 'rcx', 'rdx', 'rsi', 'rdi', 'rbp', 'rsp', 'r8', 'r9', 'r10', 'r11', 'r12',
      'r13', 'r14', 'r15', 'rip', 'eflags'];
    var Index := 0;
    while Index <= High(Names) do
    begin
      var Line := Format('%-6s %s', [UpperCase(Names[Index]), Registers.S[Names[Index]]]);
      if Index + 1 <= High(Names) then
        Line := Line + Format('    %-6s %s', [UpperCase(Names[Index + 1]), Registers.S[Names[Index + 1]]]);
      CpuList.Items.Add(Line);
      Inc(Index, 2);
    end;
    CpuList.Items.Add('');
    CpuList.Items.Add(Registers.S['rip'] + ': ' + AEvent.S['code']);
    CpuList.Items.Add('');
    var Stack := AEvent.A['stack'];
    for var Slot := 0 to Stack.Count - 1 do
      CpuList.Items.Add(Stack.S[Slot]);
  finally
    CpuList.Items.EndUpdate;
  end;
end;

procedure TIdeShell.ApplyEditorView;
begin
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
    begin
      var Editor := TSCCodeEditor(Tabs.Pages[Index].Controls[0]);
      Editor.MinimapVisible := EditorsMinimap;
      Editor.WordWrapActive := EditorsWordWrap;
      RefreshCodeLens(Editor, Tabs.Pages[Index].Hint);
      RefreshParameterHints(Editor, Tabs.Pages[Index].Hint);
      ApplyStickyScroll(Editor);
    end;
end;

procedure TIdeShell.TabMenuPopup(Sender: TObject);
begin
  TabPagesItem.Items.Clear;
  for var PageIndex := 0 to Tabs.PageCount - 1 do
  begin
    var Page := Tabs.Pages[PageIndex];
    TabPagesItem.AddItem((if Page = Tabs.ActivePage then #$2713 + ' ' else '    ') + Page.Caption,
      ClickWithObject(Page, procedure(AChosen: TObject) begin Tabs.ActivePage := TPageTabSheet(AChosen); end));
  end;
end;

procedure TIdeShell.AddBranchMenu(APopup: TSCPopupMenu);
begin
  { Branches >: the local ones (the current checked), New Branch; then Pull, Push }
  var Branching := APopup.AddSubmenu(SRes(@SGitBranches));
  var Current := Trim(GitBranch.Split([' ', '['])[0]);
  for var BranchName in GitBranches do
  begin
    Branching.AddItem((if SameText(BranchName, Current) then #$2713 + ' ' else '    ') + BranchName,
      ClickWith(BranchName, procedure(AName: string) begin GitSwitch(AName); end));
  end;
  Branching.AddSeparator;
  Branching.AddItem(SRes(@SGitNewBranch), procedure(ASender: TObject)
    begin
      var Name := '';
      if SCInputQuery(PlainCaption(SRes(@SGitNewBranch)), SRes(@SGitBranchName), Name) then
        GitSwitch(Name, True);
    end);
  APopup.AddItem(SRes(@SGitPull), procedure(ASender: TObject) begin GitPullPush(False); end);
  APopup.AddItem(SRes(@SGitPush), procedure(ASender: TObject) begin GitPullPush(True); end);
end;

function TIdeShell.EditorStatusMenu: TSCPopupMenu;
begin
  Result := TSCPopupMenu.Create(Self);
  var Editor := ActiveEditor;
  AddCommandItems(Result, ['search.goToLine']);
  Result.AddSeparator;
  { Insert / Overwrite: the one in use checked }
  var Inserting := Result.AddItem(SRes(@SStatusInsert), procedure(ASender: TObject)
    begin
      if Assigned(ActiveEditor) then
        ActiveEditor.OvertypeMode := omInsert;
    end);
  Inserting.RadioItem := True;
  Inserting.Checked := Assigned(Editor) and (Editor.OvertypeMode <> omOverwrite);
  Inserting.Enabled := Assigned(Editor);
  var Overwriting := Result.AddItem(SRes(@SStatusOverwrite), procedure(ASender: TObject)
    begin
      if Assigned(ActiveEditor) then
        ActiveEditor.OvertypeMode := omOverwrite;
    end);
  Overwriting.RadioItem := True;
  Overwriting.Checked := Assigned(Editor) and (Editor.OvertypeMode = omOverwrite);
  Overwriting.Enabled := Assigned(Editor);
  Result.AddSeparator;
  AddCommandItems(Result, ['>' + SRes(@SMenuEncoding), 'editor.encoding.utf8', 'editor.encoding.utf8bom', '-',
    'editor.encoding.utf16le', 'editor.encoding.utf16be', '-', 'editor.encoding.ansi', '<',
    '>' + SRes(@SMenuLineEnding), 'editor.lineEnding.crlf', 'editor.lineEnding.lf', '<', '-',
    'view.zoomIn', 'view.zoomOut', 'view.zoomReset', '-', 'view.wordWrap', 'view.minimap']);
end;

procedure TIdeTitleBar.LayoutChildren;
begin
  inherited LayoutChildren;
  { the window buttons placed (not yet while the bar is made): the tools end a gap before them }
  if Button(cbMinimize) = nil then
    Exit;
  var X := Button(cbMinimize).Left - 8;
  for var Index := High(Tools) downto 0 do
  begin
    var Tool := Tools[Index];
    X := X - Tool.Width;
    Tool.SetBounds(X, Round((Height - Tool.Height) / 2), Tool.Width, Tool.Height);
    X := X - 2;
  end;
end;

procedure TIdeTitleBar.Paint(ACanvas: UI.Graphics.TCanvas);
begin
  var BarStyle := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, BarStyle);
  var Form := UI.Forms.GetParentForm(Self);
  if Form = nil then
    Exit;
  { the caption up to the tools }
  var CaptionStyle := ComputedStyle('caption');
  var Right := if Length(Tools) > 0 then Tools[0].Left else Button(cbMinimize).Left;
  var TextWidth := Right - 2 * CaptionStyle.Padding;
  if TextWidth > 0 then
    ACanvas.DrawText(Form.Caption, CaptionStyle.Padding, 0, TextWidth, Height, CaptionStyle);
end;

procedure TIdeTitleTool.Paint(ACanvas: UI.Graphics.TCanvas);
const
  GlyphWidth = 16;
begin
  var TextStyle := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, TextStyle);
  var GlyphStyle := TextStyle;
  GlyphStyle.FontFamily := 'Segoe Fluent Icons, Segoe MDL2 Assets';
  GlyphStyle.TextAlign := txCenter;
  if Glyph = '' then
  begin
    TextStyle.TextAlign := txCenter;
    ACanvas.DrawText(Caption, 0, 0, Width, Height, TextStyle);
  end
  else if Caption = '' then
    ACanvas.DrawText(Glyph, 0, 0, Width, Height, GlyphStyle)
  else
  begin
    { the text, the icon at the right end }
    TextStyle.TextAlign := txStart;
    var Pad := TextStyle.Padding;
    ACanvas.DrawText(Caption, Pad, 0, Width - 2 * Pad - GlyphWidth, Height, TextStyle);
    ACanvas.DrawText(Glyph, Width - Pad - GlyphWidth, 0, GlyphWidth, Height, GlyphStyle);
  end;
end;

procedure TIdeShell.BuildTitleBar;

  function ToolButton(AWidth: Integer; const AGlyph: string; AClick: TNotifyEvent): TIdeTitleTool;
  begin
    Result := TIdeTitleTool.Create(Self);
    Result.Parent := TitleBar;
    Result.StyleClass := 'title-tool';
    Result.Glyph := AGlyph;
    Result.TabStop := True;
    Result.SetBounds(0, 0, AWidth, 26);
    Result.OnClick := AClick;
    TitleBar.Tools := TitleBar.Tools + [Result];
  end;

begin
  TitleBar := TIdeTitleBar.Create(Self);
  TitleBar.Name := 'TitleBar';
  TitleBar.Parent := Self;
  { IDE Insight (Ctrl+.) as a search box }
  { Segoe Fluent Icons: Search, Ringer, (the theme's in UpdateTitleBar) }
  TitleSearch := ToolButton(200, #$E721, TitleSearchClick);
  TitleSearch.Name := 'TitleSearch';
  TitleSearch.StyleClass := 'title-tool title-search';
  TitleNotices := ToolButton(32, #$EA8F, NoticesClick);
  TitleNotices.Name := 'TitleNotices';
  TitleLanguage := ToolButton(32, '', LanguageToggleClick);
  TitleLanguage.Name := 'TitleLanguage';
  TitleLanguage.Caption := '가A';
  TitleTheme := ToolButton(32, '', ThemeToggleClick);
  TitleTheme.Name := 'TitleTheme';
  { the window's frame again: the top is the bar's now }
  if HandleAllocated then
    SetWindowPos(Handle, 0, 0, 0, 0, 0, SWP_FRAMECHANGED or SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
  UpdateTitleBar;
end;

procedure TIdeShell.ApplyColorScheme;
begin
  var Scheme := if Options.Theme = 'dark' then csDark else csLight;
  if UI.Forms.Application.ColorScheme <> Scheme then
    UI.Forms.Application.ColorScheme := Scheme;
  if (Options.Theme = 'dark') <> SCTheme.IsDarkTheme then
    SCTheme.SetTheme(if Options.Theme = 'dark' then ttDark else ttLight);
end;

procedure TIdeShell.UpdateTitleBar;

  function Css(AColor: TColor): string;
  begin
    var Rgb := Cardinal(AColor);
    Result := Format('#%.2x%.2x%.2x', [Rgb and $FF, (Rgb shr 8) and $FF, (Rgb shr 16) and $FF]);
  end;

begin
  if TitleBar = nil then
    Exit;
  { the menu bar's colours: the bar and the menu one band }
  var Back := Css(SCTheme.Theme('caption.bg'));
  var Fore := Css(SCTheme.Theme('text'));
  { its buttons' colours too (the variables they use) }
  TitleBar.Style := 'background-color: ' + Back + '; color: ' + Fore + '; --face: ' + Back + '; --text: ' + Fore +
    '; --border: ' + Css(SCTheme.Theme('border'));
  TitleSearch.Caption := SRes(@STitleSearch) + '   Ctrl+.';
  TitleSearch.Hint := PlainCaption(SRes(@SInsightTitle)) + ' (Ctrl+.)';
  TitleNotices.Hint := SRes(@SNotices);
  TitleNotices.Caption := if UnreadNotices > 0 then IntToStr(UnreadNotices) else '';
  TitleNotices.Width := if UnreadNotices > 0 then 48 else 32;
  TitleLanguage.Hint := PlainCaption(SRes(@SCmdToolsLanguage)) + ': ' + (if CurrentLangCode = 'en' then 'English' else '한국어');
  { the theme it changes to }
  { Brightness, QuietHours }
  TitleTheme.Glyph := if Options.Theme = 'dark' then #$E706 else #$E708;
  TitleTheme.Hint := PlainCaption(SRes(@SOptionsTheme)) + ': ' + (if Options.Theme = 'dark' then 'Light' else 'Dark');
  TitleBar.LayoutChildren;
  TitleBar.Invalidate;
end;

procedure TIdeShell.Notify(const AText: string);
begin
  Notices := Notices + [FormatDateTime('hh:nn', Now) + '  ' + AText];
  { the newest 50 }
  if Length(Notices) > 50 then
    Delete(Notices, 0, Length(Notices) - 50);
  Inc(UnreadNotices);
  UpdateTitleBar;
end;

function TIdeShell.NoticeMenu: TSCPopupMenu;
begin
  Result := TSCPopupMenu.Create(Self);
  if Notices = nil then
  begin
    Result.AddItem(SRes(@SNoticesNone)).Enabled := False;
    Exit;
  end;
  for var Index := High(Notices) downto 0 do
    Result.AddItem(Notices[Index], procedure(ASender: TObject) begin ExecuteCommand('view.messages'); end);
  Result.AddSeparator;
  Result.AddItem(SRes(@SNoticesClear), procedure(ASender: TObject)
    begin
      Notices := nil;
      UpdateTitleBar;
    end);
end;

procedure TIdeShell.NoticesClick(Sender: TObject);
begin
  FreeAndNil(NoticePopup);
  NoticePopup := NoticeMenu;
  UnreadNotices := 0;
  UpdateTitleBar;
  var At := TitleNotices.ClientToScreen(Point(0, Round(TitleNotices.Height)));
  NoticePopup.Popup(At.X, At.Y);
end;

procedure TIdeShell.TitleSearchClick(Sender: TObject);
begin
  ShowInsight;
end;

procedure TIdeShell.LanguageToggleClick(Sender: TObject);
begin
  SetLanguage(if CurrentLangCode = 'en' then 'ko' else 'en');
end;

procedure TIdeShell.ThemeToggleClick(Sender: TObject);
begin
  Options.Theme := if Options.Theme = 'dark' then 'light' else 'dark';
  SaveOptions;
  ApplyOptions;
end;

function TIdeShell.MainStatusMenu: TSCPopupMenu;
begin
  Result := TSCPopupMenu.Create(Self);
  Result.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject)
    begin
      UI.Clipboard.Clipboard.AsText := StatusBar.Panels[0].Text;
    end).Enabled := StatusBar.Panels[0].Text <> '';
  if GitRoot = '' then
    Exit;
  Result.AddSeparator;
  AddBranchMenu(Result);
  Result.AddSeparator;
  AddCommandItems(Result, ['view.gitHistory']);
  Result.AddItem(SRes(@SGitRefresh), GitRefreshClick);
end;

procedure TIdeShell.StatusContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  Handled := True;
  var At := Mouse.CursorPos;
  if (MousePos.X = -1) and (MousePos.Y = -1) and (Sender is TControl) then
    At := TControl(Sender).ClientToScreen(Point(8, 8));
  FreeAndNil(StatusPopup);
  StatusPopup := if Sender = EditorStatus then EditorStatusMenu else MainStatusMenu;
  StatusPopup.Popup(At.X, At.Y);
end;

procedure TIdeShell.EditorContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  Handled := True;
  var At := Mouse.CursorPos;
  if (MousePos.X = -1) and (MousePos.Y = -1) and (Sender is TControl) then
    At := TControl(Sender).ClientToScreen(Point(8, 8));
  FreeAndNil(EditorPopup);
  EditorPopup := TSCPopupMenu.Create(Self);
  AddCommandItems(EditorPopup, EditorMenuLayout);
  EditorPopup.Popup(At.X, At.Y);
end;

function TIdeShell.DesignMenuLayout: TArray<string>;
begin
  Result := ['>' + SRes(@SCmdEdit), 'edit.undo', 'edit.redo', '-', 'edit.cut', 'edit.copy', 'edit.paste', 'edit.delete',
    'edit.selectAll', '<'];
  { Control > only with a control selected (the form itself is not one), as d7studio's }
  var Design := ActiveDesign;
  if Assigned(Design) and Assigned(Design.Designer.Selected) and (Design.Designer.Selected <> Design.Surface) then
    Result := Result + ['>' + SRes(@SMenuControl), 'edit.bringToFront', 'edit.sendToBack', '<'];
  Result := Result + ['-',
    '>' + SRes(@SMenuPosition), 'edit.alignToGrid', '-', 'edit.align', 'edit.size', 'edit.scale', '<',
    '>' + SRes(@SCmdEditFlipChildren), 'edit.flipChildren.all', 'edit.flipChildren.selected', '<', '-',
    'edit.tabOrder', 'edit.creationOrder', '-', 'edit.lockControls', 'designer.hideNonVisual', '-',
    'designer.revertToInherited', '-', 'designer.viewAsText'];
end;

function TIdeShell.DesignVerbs(ADesign: TDesign): TArray<string>;
begin
  Result := nil;
  var Editor := GetComponentEditor(ADesign.Designer.ComponentOf(ADesign.Designer.Selected), ADesign.Designer);
  if Editor = nil then
    Exit;
  try
    for var Index := 0 to Editor.GetVerbCount - 1 do
      Result := Result + [Editor.GetVerb(Index)];
  finally
    Editor.Free;
  end;
end;

type
  { a verb's menu item: runs the selected component's verb (an editor made for the click) }
  TVerbHolder = class(TComponent)
  public
    Design: TFormDesigner;
    Index: Integer;
    procedure Click(Sender: TObject);
  end;

procedure TVerbHolder.Click(Sender: TObject);
begin
  var Editor := GetComponentEditor(Design.Selected, Design);
  if Assigned(Editor) then
    try
      Editor.ExecuteVerb(Index);
    finally
      Editor.Free;
    end;
end;

{ a form text without AName's own values: in "inherited AName {", the property lines at its first level go
  (a value spanning lines with it), the components in it stay; an emptied block goes too }
function WithoutOverrides(const AText, AName: string): string;
begin
  var Lines := AText.Replace(#13#10, #10).Split([#10]);
  var Kept: TArray<string> := nil;
  var Index := 0;
  while Index <= High(Lines) do
  begin
    var Line := Lines[Index];
    if not SameText(Trim(Line), 'inherited ' + AName + ' {') then
    begin
      Kept := Kept + [Line];
      Inc(Index);
      Continue;
    end;
    var Indent := Length(Line) - Length(TrimLeft(Line));
    var Inner := Indent + 2;
    var Block: TArray<string> := [Line];
    Inc(Index);
    var Skipping := False;
    while Index <= High(Lines) do
    begin
      var Current := Lines[Index];
      var CurrentIndent := Length(Current) - Length(TrimLeft(Current));
      if (Trim(Current) = '}') and (CurrentIndent = Indent) then
        Break;
      if CurrentIndent = Inner then
      begin
        { a component block keeps itself and what is in it; a property line goes }
        Skipping := not Trim(Current).EndsWith('{');
        if not Skipping then
          Block := Block + [Current];
      end
      else if not Skipping then
        Block := Block + [Current];
      Inc(Index);
    end;
    { the closing brace }
    if Length(Block) > 1 then
      Kept := Kept + Block + [Lines[Index]];
    Inc(Index);
  end;
  Result := string.Join(sLineBreak, Kept);
end;

procedure TIdeShell.RevertToInherited;
begin
  var Design := ActiveDesign;
  if (Design = nil) or (Design.Designer.Selected = nil) or not Design.Designer.IsInherited(Design.Designer.Selected) then
    Exit;
  var Before := Design.Designer.Save;
  var After := WithoutOverrides(Before, Design.Designer.Selected.Name);
  if After = Before then
    Exit;
  Design.UndoTexts.Add(Design.SavedText);
  Design.RedoTexts.Clear;
  RemakeDesign(Design, After);
end;

procedure TIdeShell.DesignContextMenu(AScreenX, AScreenY: Integer);
begin
  FreeAndNil(DesignPopup);
  DesignPopupAt := Point(AScreenX, AScreenY);
  var Popup := TSCPopupMenu.Create(Self);
  DesignPopup := Popup;
  { the selected component's verbs first, as Delphi's }
  if Assigned(ActiveDesign) then
  begin
    var Verbs := DesignVerbs(ActiveDesign);
    for var Index := 0 to High(Verbs) do
    begin
      var Holder := TVerbHolder.Create(Popup);
      Holder.Design := ActiveDesign.Designer;
      Holder.Index := Index;
      Popup.AddItem(Verbs[Index], Holder.Click);
    end;
    if Length(Verbs) > 0 then
      Popup.AddSeparator;
  end;
  AddCommandItems(Popup, DesignMenuLayout);
  Popup.Popup(AScreenX, AScreenY);
end;

function TIdeShell.SearchFiles(const AMasks, AFolder: string): TArray<string>;
begin
  Result := nil;
  if not DirectoryExists(AFolder) then
    Exit;
  for var Mask in AMasks.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    for var FileName in TDirectory.GetFiles(AFolder, Trim(Mask), TSearchOption.soAllDirectories) do
    begin
      { compiler output is not searched: an out or lib folder below AFolder (the path above it does not
        count - a project may itself sit in some out folder) }
      var Below := '\' + ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), FileName);
      if (Pos('\out\', Below) = 0) and (Pos('\lib\', Below) = 0) then
        Result := Result + [FileName];
    end;
end;

{ the editor's syntax highlighter for a file (a name in Highlighters, without .json), '' for plain text }
function HighlighterFor(const AFileName: string): string;
const
  Kinds: array[0..24] of array[0..1] of string = (
    ('.pas', 'Object Pascal'), ('.dpr', 'Object Pascal'), ('.dpk', 'Object Pascal'), ('.inc', 'Object Pascal'),
    ('.lpr', 'Object Pascal'), ('.pp', 'Object Pascal'), ('.dfm', 'Delphi Form Module'), ('.css', 'CSS'),
    ('.json', 'JSON'), ('.md', 'Markdown'), ('.diff', 'Diff'), ('.patch', 'Diff'), ('.xml', 'XML'),
    ('.dproj', 'XML'), ('.html', 'HTML with Scripts'), ('.htm', 'HTML with Scripts'), ('.ini', 'INI'),
    ('.bat', 'Batch'), ('.cmd', 'Batch'), ('.ps1', 'PowerShell'), ('.py', 'Python'), ('.js', 'JavaScript'),
    ('.sql', 'SQL - Standard'), ('.yaml', 'YAML'),
    ('.form', 'Lumi Form'));
begin
  Result := '';
  var Extension := LowerCase(ExtractFileExt(AFileName));
  for var Kind in Kinds do
    if Kind[0] = Extension then
      Exit(Kind[1]);
end;

{ where AText (a pattern when ARegex) is in ALine: 1-based, 0 when it is not }
function FoundIn(const ALine, AText: string; ACaseSensitive, ARegex: Boolean): Integer;
begin
  if ARegex then
  begin
    var Expression := TRegExpr.Create(AText);
    try
      Expression.ModifierI := not ACaseSensitive;
      Result := if Expression.Exec(ALine) then Expression.MatchPos[0] else 0;
    finally
      Expression.Free;
    end;
  end
  else if ACaseSensitive then
    Result := Pos(AText, ALine)
  else
    Result := Pos(LowerCase(AText), LowerCase(ALine));
end;

function ReplacedIn(const ALine, AText, AReplacement: string; ACaseSensitive, ARegex: Boolean): string;
begin
  if ARegex then
  begin
    var Expression := TRegExpr.Create(AText);
    try
      Expression.ModifierI := not ACaseSensitive;
      Result := Expression.Replace(ALine, AReplacement, True);
    finally
      Expression.Free;
    end;
  end
  else if ACaseSensitive then
    Result := StringReplace(ALine, AText, AReplacement, [rfReplaceAll])
  else
    Result := StringReplace(ALine, AText, AReplacement, [rfReplaceAll, rfIgnoreCase]);
end;

{ an editor's whole text replaced as one undoable step (not Text :=, which clears the undo history and
  scrolls to the top); the caret back where it was }
procedure ReplaceEditorText(AEditor: TSCCodeEditor; const AText: string);
begin
  var Caret := AEditor.TextPosition;
  if AEditor.Lines.Count = 0 then
  begin
    AEditor.Text := AText;
    Exit;
  end;
  var Last := AEditor.Lines.Count - 1;
  AEditor.TextPosition := GetPosition(1, 0);
  AEditor.TextBetween[GetPosition(1, 0), GetPosition(Length(AEditor.Lines[Last]) + 1, Last)] := AText;
  if Caret.Line < AEditor.Lines.Count then
    AEditor.TextPosition := Caret;
end;

function TIdeShell.ReplaceInFiles(const AText, AReplacement, AMasks, AFolder: string; ACaseSensitive, ARegex: Boolean): Integer;
begin
  Result := 0;
  if AText = '' then
    Exit;
  { the changes wait in Refactorings (d7studio's): a box each, Apply makes the checked ones }
  var Edits: TArray<TPendingEdit> := nil;
  for var FileName in SearchFiles(AMasks, AFolder) do
  begin
    var Lines := TStringList.Create;
    try
      Lines.Text := UnitText(FileName);
      for var LineIndex := 0 to Lines.Count - 1 do
      begin
        if FoundIn(Lines[LineIndex], AText, ACaseSensitive, ARegex) = 0 then
          Continue;
        var NewLine := ReplacedIn(Lines[LineIndex], AText, AReplacement, ACaseSensitive, ARegex);
        if NewLine = Lines[LineIndex] then
          Continue;
        var Edit: TPendingEdit;
        Edit.FileName := FileName;
        Edit.Line0 := LineIndex;
        Edit.OldText := Lines[LineIndex];
        Edit.NewText := NewLine;
        Edits := Edits + [Edit];
      end;
    finally
      Lines.Free;
    end;
  end;
  Result := Length(Edits);
  ShowPendingEdits(Edits, AFolder);
end;

procedure TIdeShell.ShowPendingEdits(const AEdits: TArray<TPendingEdit>; const AFolder: string);
begin
  PendingEdits := AEdits;
  PendingTree.RootNodes.Clear;
  var FileNode: TTreeNode := nil;
  for var Index := 0 to High(AEdits) do
  begin
    var Edit := AEdits[Index];
    if (FileNode = nil) or not SameText(FileNode.Hint, Edit.FileName) then
    begin
      FileNode := TTreeNode(PendingTree.RootNodes.Add);
      FileNode.Text := if AFolder <> '' then ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), Edit.FileName)
        else ExtractFileName(Edit.FileName);
      FileNode.Hint := Edit.FileName;
      FileNode.Checked := True;
      FileNode.Expanded := True;
    end;
    var EditNode := FileNode.AddChild(Format('(%d) %s', [Edit.Line0 + 1, Trim(Edit.NewText)]));
    EditNode.SubText := Trim(Edit.OldText);
    EditNode.Tag := Index;
    EditNode.Checked := True;
  end;
  PendingTree.Invalidate;
  if Length(AEdits) > 0 then
    ShowBottomPanel('refactorings');
end;

function TIdeShell.ApplyPendingEdits: Integer;
begin
  Result := 0;
  { the checked lines, a file at a time (a file's box sets its lines' boxes) }
  var Wanted: TArray<Boolean> := nil;
  SetLength(Wanted, Length(PendingEdits));
  for var FileIndex := 0 to PendingTree.RootNodes.Count - 1 do
  begin
    var FileNode := TTreeNode(PendingTree.RootNodes[FileIndex]);
    for var Child := 0 to FileNode.Children.Count - 1 do
    begin
      var EditNode := FileNode.Children[Child];
      if (EditNode.Tag >= 0) and (EditNode.Tag < Length(Wanted)) then
        Wanted[EditNode.Tag] := EditNode.Checked;
    end;
  end;
  var Done: TArray<string> := nil;
  for var Index := 0 to High(PendingEdits) do
  begin
    var FileName := PendingEdits[Index].FileName;
    var Seen := False;
    for var Have in Done do
      Seen := Seen or SameText(Have, FileName);
    if Seen then
      Continue;
    Done := Done + [FileName];
    var Lines := TStringList.Create;
    try
      Lines.Text := UnitText(FileName);
      var Changed := False;
      for var Other := Index to High(PendingEdits) do
        if Wanted[Other] and SameText(PendingEdits[Other].FileName, FileName) and (PendingEdits[Other].Line0 < Lines.Count) and
          (Lines[PendingEdits[Other].Line0] = PendingEdits[Other].OldText) then
        begin
          Lines[PendingEdits[Other].Line0] := PendingEdits[Other].NewText;
          Changed := True;
          Inc(Result);
        end;
      if not Changed then
        Continue;
      var Editor := EditorForFile(FileName);
      if Assigned(Editor) then
        ReplaceEditorText(Editor, Lines.Text)
      else
      begin
        Lines.WriteBOM := False;
        Lines.SaveToFile(FileName, TEncoding.UTF8);
      end;
    finally
      Lines.Free;
    end;
  end;
  Log(SRes(@SRefactorApplied, [Result]));
  DiscardPendingEdits;
end;

procedure TIdeShell.DiscardPendingEdits;
begin
  PendingEdits := nil;
  PendingTree.RootNodes.Clear;
  PendingTree.Invalidate;
end;

procedure TIdeShell.PendingApplyClick(ASender: TObject);
begin
  ApplyPendingEdits;
end;

procedure TIdeShell.PendingNodeDblClick(ANode: TTreeNode);
begin
  if (ANode = nil) or (ANode.Parent = nil) or (ANode.Tag < 0) or (ANode.Tag > High(PendingEdits)) then
    Exit;
  var Edit := PendingEdits[ANode.Tag];
  RecordPlace;
  var Editor := OpenFile(Edit.FileName);
  if Editor = nil then
    Exit;
  Editor.TextPosition := GetPosition(1, Edit.Line0);
  Editor.SetFocus;
end;

function TIdeShell.FindInFiles(const AText, AMasks, AFolder: string; ACaseSensitive: Boolean; ARegex: Boolean): Integer;
begin
  FoundAt := nil;
  SearchResults.Items.Clear;
  if (AText = '') or not DirectoryExists(AFolder) then
    Exit(0);
  for var FileName in SearchFiles(AMasks, AFolder) do
    begin
      var Lines := UnitText(FileName).Split([#10]);
      for var LineIndex := 0 to High(Lines) do
      begin
        var Line := Lines[LineIndex].TrimRight([#13]);
        var At := FoundIn(Line, AText, ACaseSensitive, ARegex);
        if At = 0 then
          Continue;
        var Found := Default(TDiagnostic);
        Found.FileName := FileName;
        Found.Line := LineIndex + 1;
        Found.Column := At;
        Found.Message := Trim(Line);
        FoundAt := FoundAt + [Found];
        SearchResults.Items.Add(Format('%s(%d): %s', [ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), FileName),
          LineIndex + 1, Trim(Line)]));
      end;
    end;
  Result := Length(FoundAt);
  ShowBottomPanel('search');
end;

procedure TIdeShell.SearchResultDblClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FoundAt)) then
    Exit;
  RecordPlace;
  var Editor := OpenFile(FoundAt[AIndex].FileName);
  if Editor = nil then
    Exit;
  { the editor's columns count from 1, as Pos and the compiler's do }
  Editor.TextPosition := GetPosition(FoundAt[AIndex].Column, FoundAt[AIndex].Line - 1);
  Editor.SetFocus;
end;

procedure TIdeShell.FindInFilesDialog;
begin
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdSearchFindInFiles)), 440, 300);
  try
    var TextLabel := TSCLabel.Create(Dialog);
    TextLabel.Parent := Dialog;
    TextLabel.Caption := SRes(@SFindText);
    TextLabel.SetBounds(12, 12, 400, 20);
    var Text := TSCEdit.Create(Dialog);
    Text.Parent := Dialog;
    Text.SetBounds(12, 34, 400, 28);
    { the word at the caret to start with, as Delphi }
    if Assigned(ActiveEditor) then
      Text.Text := ActiveEditor.WordAtCursor;
    var MaskLabel := TSCLabel.Create(Dialog);
    MaskLabel.Parent := Dialog;
    MaskLabel.Caption := SRes(@SFindMask);
    MaskLabel.SetBounds(12, 70, 400, 20);
    var Masks := TSCEdit.Create(Dialog);
    Masks.Parent := Dialog;
    Masks.Text := '*.pas;*.dpr;*.form';
    Masks.SetBounds(12, 92, 400, 28);
    var CaseSensitive := TSCCheckBox.Create(Dialog);
    CaseSensitive.Parent := Dialog;
    CaseSensitive.Caption := SRes(@SFindCase);
    CaseSensitive.SetBounds(12, 128, 200, 24);
    var Regex := TSCCheckBox.Create(Dialog);
    Regex.Parent := Dialog;
    Regex.Caption := SRes(@SFindRegex);
    Regex.SetBounds(220, 128, 200, 24);
    var Replacing := TSCCheckBox.Create(Dialog);
    Replacing.Parent := Dialog;
    Replacing.Caption := SRes(@SFindReplaceWith);
    Replacing.SetBounds(12, 160, 400, 24);
    var Replacement := TSCEdit.Create(Dialog);
    Replacement.Parent := Dialog;
    Replacement.SetBounds(12, 188, 400, 28);
    Dialog.ActiveControl := Text;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    if Replacing.Checked then
      ReplaceInFiles(Text.Text, Replacement.Text, Masks.Text, if FindInFilesFolder <> '' then FindInFilesFolder else FFolder,
        CaseSensitive.Checked, Regex.Checked)
    else
      FindInFiles(Text.Text, Masks.Text, if FindInFilesFolder <> '' then FindInFilesFolder else FFolder, CaseSensitive.Checked,
        Regex.Checked);
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.OptionsFile: string;
begin
  Result := ExtractFilePath(RecentFile) + 'options.json';
end;

procedure TIdeShell.LoadOptions;
begin
  Options := TIdeOptions.Defaults;
  if not UI.Forms.Application.Unattended and FileExists(OptionsFile) then
    Options := TIdeOptions.FromJson(TFile.ReadAllText(OptionsFile, TEncoding.UTF8));
  { the language chosen last time (PILOT_LANG, a test's, first) }
  if (Options.Language <> '') and (GetEnvironmentVariable('PILOT_LANG') = '') and (Options.Language <> CurrentLangCode) then
    ChangeLanguage(Options.Language);
  { what the palette learned before }
  Palette.UsageText := Options.PaletteUsage;
  Palette.RecentText := Options.PaletteRecent;
  Palette.FavoritesText := Options.PaletteFavorites;
  Palette.HiddenText := Options.PaletteHidden;
  if Options.Keymap <> '' then
    ApplyKeymap(Options.Keymap);
  { the packages installed before (a test run has no options: none) }
  for var PackageFile in Options.Packages.Split([';']) do
    if (PackageFile <> '') and FileExists(PackageFile) then
      InstallDesignPackage(PackageFile);
  Palette.Sort := TIdePaletteSort(Options.PaletteSort);
  { the theme chosen before }
  ApplyColorScheme;
  { where the window was }
  if Options.WindowPlace <> '' then
    RestoreWindowPlace(Options.WindowPlace);
end;

procedure TIdeShell.SaveOptions;
begin
  if UI.Forms.Application.Unattended then
    Exit;
  ForceDirectories(ExtractFilePath(OptionsFile));
  TFile.WriteAllText(OptionsFile, Options.ToJson, TEncoding.UTF8);
end;

const
  { Source Options' languages (Delphi's Editor > Language) and their files }
  SourceLanguages: array[0..5] of string = ('Pascal', 'Form', 'CSS', 'JSON', 'Markdown', 'SQL');
  SourceLanguageFiles: array[0..5] of string = ('.pas.dpr.dpk.inc.lpr.pp.', '.form.', '.css.', '.json.', '.md.', '.sql.');

{ the language of a file (its extension), -1 none of them }
function SourceLanguageOf(const AFileName: string): Integer;
begin
  Result := -1;
  var Extension := LowerCase(ExtractFileExt(AFileName));
  if Extension = '' then
    Exit;
  for var Index := 0 to High(SourceLanguageFiles) do
    if Pos(Extension + '.', SourceLanguageFiles[Index]) > 0 then
      Exit(Index);
end;

{ a language's tab width and tab character in Options.LanguageTabs; False when it has none of its own }
function LanguageTabsOf(const AList, ALanguage: string; out AWidth: Integer; out AUseTabs: Boolean): Boolean;
begin
  Result := False;
  AWidth := 0;
  AUseTabs := False;
  for var Item in AList.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Parts := Item.Split(['=', ',']);
    if (Length(Parts) >= 3) and SameText(Trim(Parts[0]), ALanguage) then
    begin
      AWidth := EnsureRange(StrToIntDef(Trim(Parts[1]), 0), 1, 16);
      AUseTabs := SameText(Trim(Parts[2]), 'tabs');
      Exit(True);
    end;
  end;
end;

procedure TIdeShell.ApplySearchOptions(AEditor: TSCCodeEditor);
begin
  AEditor.FindController.CaseSensitive := Options.SearchCase;
  AEditor.FindController.WholeWords := Options.SearchWholeWords;
  AEditor.FindController.WrapAround := Options.SearchWrap;
  AEditor.FindController.HighlightResults := Options.SearchHighlight;
end;

const
  { the editor's status bar parts Options > Status Bar can leave out (the panels' names) }
  StatusPartNames: array[0..6] of string = ('position', 'insert', 'modified', 'errors', 'encoding', 'lineEnding', 'zoom');

procedure TIdeShell.ApplyStatusParts;
begin
  for var Name in StatusPartNames do
  begin
    var Panel := EditorStatus.Panels.Find(Name);
    if Assigned(Panel) then
      Panel.Visible := Pos(',' + Name + ',', ',' + Options.HiddenStatusParts + ',') = 0;
  end;
end;

procedure TIdeShell.ApplyEditorOptions(AEditor: TSCCodeEditor; const AFileName: string);
begin
  AEditor.Fonts.Text.Name := Options.EditorFont;
  AEditor.Fonts.Text.Size := Options.EditorFontSize;
  AEditor.Tabs.Width := Options.TabWidth;
  { the language's own (Source Options) over the editor's }
  var UseTabs := False;
  var LanguageWidth := 0;
  var Language := SourceLanguageOf(AFileName);
  var OwnTabs := (Language >= 0) and LanguageTabsOf(Options.LanguageTabs, SourceLanguages[Language], LanguageWidth, UseTabs);
  if OwnTabs then
    AEditor.Tabs.Width := LanguageWidth;
  AEditor.CompletionProposal.Trigger.Active := Options.AutoCompletion;
  AEditor.CompletionProposal.Trigger.Interval := Options.CompletionDelay;
  var TabOptions := AEditor.Tabs.Options - [toTabsToSpaces, toPreviousLineIndent];
  if (if OwnTabs then not UseTabs else Options.EditorTabsToSpaces) then
    Include(TabOptions, toTabsToSpaces);
  if Options.EditorSmartTabs then
    Include(TabOptions, toPreviousLineIndent);
  AEditor.Tabs.Options := TabOptions;
  var ScrollOptions := AEditor.Scroll.Options - [soPastEndOfLine];
  if Options.EditorPastEndOfLine then
    Include(ScrollOptions, soPastEndOfLine);
  AEditor.Scroll.Options := ScrollOptions;
  AEditor.RightMargin.Position := Options.EditorRightMarginColumn;
  AEditor.RightMargin.Visible := Options.EditorRightMargin;
  AEditor.ActiveLine.Visible := Options.EditorActiveLine;
end;

function TabSideOf(const AName: string): TTabPosition;
begin
  Result := if AName = 'bottom' then tpBottom else if AName = 'left' then tpLeft else if AName = 'right' then tpRight else tpTop;
end;

procedure TIdeShell.ApplyDockOptions;
begin
  { full width: in the window, under the side groups, over the status bar - the children align in their order, so it
    goes before the side groups, right after the status bar }
  var WantedParent: TWinControl := if Options.BottomFullWidth then TWinControl(Self) else TWinControl(EditorArea);
  if BottomDock.Parent <> WantedParent then
  begin
    BottomDock.Parent := WantedParent;
    if Options.BottomFullWidth then
    begin
      BottomDock.SendToBack;
      StatusBar.SendToBack;
    end
    else
    begin
      { the editor area's first and lowest: at its bottom, the editor bar over it }
      BottomDock.SendToBack;
      BottomDock.Top := EditorArea.ClientHeight;
      EditorBar.Top := BottomDock.Top - 1;
    end;
    { at once (the next paint would too, later) }
    Realign;
    EditorArea.Realign;
  end;
  if LeftDock.Docking.TabPosition <> TabSideOf(Options.LeftTabs) then
    LeftDock.Docking.TabPosition := TabSideOf(Options.LeftTabs);
  if RightDock.Docking.TabPosition <> TabSideOf(Options.RightTabs) then
    RightDock.Docking.TabPosition := TabSideOf(Options.RightTabs);
  if BottomDock.Docking.TabPosition <> TabSideOf(Options.BottomTabs) then
    BottomDock.Docking.TabPosition := TabSideOf(Options.BottomTabs);
end;

function TIdeShell.TabSideHandler(AHost: TDockHost; const ASide: string): TMenuClickEvent;
begin
  Result := procedure(ASender: TObject)
    begin
      var Side := if ASide = 'top' then '' else ASide;
      if AHost = LeftDock then
        Options.LeftTabs := Side
      else if AHost = RightDock then
        Options.RightTabs := Side
      else
        Options.BottomTabs := Side;
      ApplyDockOptions;
      SaveOptions;
    end;
end;

procedure TIdeShell.ApplyOptions;
begin
  ApplyDockOptions;
  ApplyStatusParts;
  { the Object Inspector's look (Tools > Options > Object Inspector) }
  Instances.Visible := Options.InspectorInstances;
  Inspector.ShowStatusBar := Options.InspectorStatusBar;
  Inspector.ShowGridLines := Options.InspectorGridLines;
  Inspector.ShowGutter := Options.InspectorGutter;
  Inspector.ShowItemHint := Options.InspectorHints;
  { the IDE's font: the panels' (the file tree's as it started) }
  if DefaultUIFont = '' then
  begin
    DefaultUIFont := FileTree.Font.Name;
    DefaultUIFontSize := FileTree.Font.Size;
    AppliedUIFont := DefaultUIFont;
    AppliedUIFontSize := DefaultUIFontSize;
  end;
  var WantedFont := if Options.UIFont <> '' then Options.UIFont else DefaultUIFont;
  var WantedSize := if Options.UIFontSize > 0 then Options.UIFontSize else DefaultUIFontSize;
  if not SameText(AppliedUIFont, WantedFont) or (AppliedUIFontSize <> WantedSize) then
  begin
    { the controls with the window's font follow it (the SC ones do not take their parent's); a font of their own stays -
      the code editors', the bold headers' }
    var OldName := AppliedUIFont;
    var OldSize := AppliedUIFontSize;
    var Follow: TProc<TWinControl>;
    Follow := procedure(AParent: TWinControl)
      begin
        for var Index := 0 to AParent.ControlCount - 1 do
        begin
          var Child := AParent.Controls[Index];
          { a form being designed: the user's, as it is }
          var Designed := False;
          for var Open in Designs do
            Designed := Designed or (TObject(Child) = TObject(Open.Surface));
          if Designed then
            Continue;
          if not (Child is TSCCodeEditor) and SameText(Child.Font.Name, OldName) and (Child.Font.Size = OldSize) then
          begin
            Child.Font.Name := WantedFont;
            Child.Font.Size := WantedSize;
          end;
          if Child is TWinControl then
            Follow(TWinControl(Child));
        end;
      end;
    Follow(Self);
    Follow := nil;
    AppliedUIFont := WantedFont;
    AppliedUIFontSize := WantedSize;
  end;
  ApplyColorScheme;
  UpdateTitleBar;
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      ApplyEditorOptions(TSCCodeEditor(Tabs.Pages[Index].Controls[0]), Tabs.Pages[Index].Hint);
  for var Open in Designs do
  begin
    Open.Designer.Grid := Options.GridSize;
    Open.Designer.GridVisible := Options.ShowGrid;
    Open.Designer.SnapLines := Options.SnapLines;
    Open.Designer.ShowNonVisual := Options.ShowNonVisual;
    Open.Surface.Invalidate;
  end;
  Palette.Sort := TIdePaletteSort(Options.PaletteSort);
end;

type
  { the options dialog: a page per tree node }
  TOptionsPages = class(TComponent)
  public
    Tree: TTreeView;
    Pages: TArray<TSCPanel>;
    procedure TreeSelected(Sender: TObject);
  end;

procedure TOptionsPages.TreeSelected(Sender: TObject);
begin
  var Node := Tree.SelectedNode;
  for var Index := 0 to High(Pages) do
    Pages[Index].Visible := Assigned(Node) and (Node.Hint = IntToStr(Index));
end;

const
  KeywordCaseNames: array[TKeywordCase] of string = ('', 'lower', 'upper');

{ the formatter's options as a file's text (a profile, a project's .formatter.json) }
function FormatOptionsToJson(const AOptions: TFormatOptions): string;
begin
  var Doc := JsonObjectOf(['indentSize', AOptions.IndentSize, 'maxBlankLines', AOptions.MaxBlankLines,
    'spaceAfterComma', AOptions.SpaceAfterComma, 'spaceAroundAssign', AOptions.SpaceAroundAssign,
    'keywordCase', KeywordCaseNames[AOptions.KeywordCase]]);
  try
    Result := Doc.ToJSON(False);
  finally
    Doc.Free;
  end;
end;

{ AJson's options over AOptions (the ones it has); False: not a JSON object }
function FormatOptionsFromJson(const AJson: string; var AOptions: TFormatOptions): Boolean;
begin
  var Doc := ParseJsonObject(AJson);
  Result := Doc <> nil;
  if not Result then
    Exit;
  try
    if Doc.Contains('indentSize') then
      AOptions.IndentSize := EnsureRange(Doc.I['indentSize'], 1, 8);
    if Doc.Contains('maxBlankLines') then
      AOptions.MaxBlankLines := EnsureRange(Doc.I['maxBlankLines'], 0, 9);
    if Doc.Contains('spaceAfterComma') then
      AOptions.SpaceAfterComma := Doc.B['spaceAfterComma'];
    if Doc.Contains('spaceAroundAssign') then
      AOptions.SpaceAroundAssign := Doc.B['spaceAroundAssign'];
    if Doc.Contains('keywordCase') then
      AOptions.KeywordCase := if SameText(Doc.S['keywordCase'], 'lower') then kcLower
        else if SameText(Doc.S['keywordCase'], 'upper') then kcUpper else kcAsIs;
  finally
    Doc.Free;
  end;
end;

{ the folder of the formatter's profiles (one .json each, its name the profile's) }
function FormatProfilesFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'Lumi\lumiStudio\formatter\';
end;

type
  { Options > Formatter: its controls, the preview formatted again as they change; the profiles (Default, the
    saved ones), import and export }
  TFormatPage = class(TComponent)
  public
    Indent, BlankLines: TSpinEdit;
    CommaSpace, AssignSpace: TSCCheckBox;
    Keywords: TRadioGroup;
    Preview: TMemo;
    Profile: TComboBox;
    Window: HWND;
    function Chosen: TFormatOptions;
    procedure Show(const AOptions: TFormatOptions);
    procedure Changed(Sender: TObject);
    procedure FillProfiles(const ASelect: string);
    procedure ProfileChange(Sender: TObject);
    procedure ImportClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
  end;


function TFormatPage.Chosen: TFormatOptions;
begin
  Result := TFormatOptions.Default;
  Result.IndentSize := Round(Indent.Value);
  Result.MaxBlankLines := Round(BlankLines.Value);
  Result.SpaceAfterComma := CommaSpace.Checked;
  Result.SpaceAroundAssign := AssignSpace.Checked;
  Result.KeywordCase := TKeywordCase(Max(0, Keywords.ItemIndex));
end;

procedure TFormatPage.Changed(Sender: TObject);
begin
  Preview.Text := FormatPascal(FormatSample, Chosen).TrimRight([#13, #10]);
end;

procedure TFormatPage.Show(const AOptions: TFormatOptions);
begin
  Indent.Value := AOptions.IndentSize;
  BlankLines.Value := AOptions.MaxBlankLines;
  CommaSpace.Checked := AOptions.SpaceAfterComma;
  AssignSpace.Checked := AOptions.SpaceAroundAssign;
  Keywords.ItemIndex := Ord(AOptions.KeywordCase);
  Changed(nil);
end;

procedure TFormatPage.FillProfiles(const ASelect: string);
begin
  Profile.Items.Clear;
  Profile.Items.Add(SRes(@SFormatProfileDefault));
  if DirectoryExists(FormatProfilesFolder) then
    for var FileName in TDirectory.GetFiles(FormatProfilesFolder, '*.json') do
      Profile.Items.Add(ChangeFileExt(ExtractFileName(FileName), ''));
  Profile.ItemIndex := Max(0, Profile.Items.IndexOf(ASelect));
end;

procedure TFormatPage.ProfileChange(Sender: TObject);
begin
  var Options := TFormatOptions.Default;
  if Profile.ItemIndex > 0 then
  begin
    var FileName := FormatProfilesFolder + Profile.Items[Profile.ItemIndex] + '.json';
    if FileExists(FileName) then
      FormatOptionsFromJson(TFile.ReadAllText(FileName, TEncoding.UTF8), Options);
  end;
  Show(Options);
end;

procedure TFormatPage.ImportClick(Sender: TObject);
begin
  var FileDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
  try
    FileDialog.Filter := 'Formatter (*.json)|*.json';
    if not FileDialog.Execute(Window) then
      Exit;
    var Options := TFormatOptions.Default;
    if not FormatOptionsFromJson(TFile.ReadAllText(FileDialog.FileName, TEncoding.UTF8), Options) then
      Exit;
    { kept as a profile of its own name (a project's .formatter.json: the folder's) }
    var Name := ChangeFileExt(ExtractFileName(FileDialog.FileName), '');
    if (Name = '') or (Name = '.formatter') then
      Name := ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(FileDialog.FileName)));
    ForceDirectories(FormatProfilesFolder);
    TFile.WriteAllText(FormatProfilesFolder + Name + '.json', FormatOptionsToJson(Options), TEncoding.UTF8);
    FillProfiles(Name);
    Show(Options);
  finally
    FileDialog.Free;
  end;
end;

procedure TFormatPage.ExportClick(Sender: TObject);
begin
  var SaveDialog := UI.Dialogs.TFileSaveDialog.Create(nil);
  try
    SaveDialog.DefaultExt := 'json';
    SaveDialog.Filter := 'Formatter (*.json)|*.json';
    ForceDirectories(FormatProfilesFolder);
    SaveDialog.InitialDir := FormatProfilesFolder;
    if not SaveDialog.Execute(Window) then
      Exit;
    TFile.WriteAllText(SaveDialog.FileName, FormatOptionsToJson(Chosen), TEncoding.UTF8);
    { saved among the profiles: one of them now }
    if SameText(ExtractFilePath(ExpandFileName(SaveDialog.FileName)), FormatProfilesFolder) then
      FillProfiles(ChangeFileExt(ExtractFileName(SaveDialog.FileName), ''));
  finally
    SaveDialog.Free;
  end;
end;

procedure TIdeShell.OptionsDialog(APage: Integer);
begin
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdToolsOptions)), 760, 440);
  try
    var Holder := TOptionsPages.Create(Dialog);
    DialogButtons(Dialog);
    Holder.Tree := TTreeView.Create(Dialog);
    Holder.Tree.Parent := Dialog;
    Holder.Tree.Align := alLeft;
    Holder.Tree.Width := 180;
    var Titles := OptionsPageTitles;
    for var Index := 0 to High(Titles) do
    begin
      var Node := TTreeNode(Holder.Tree.RootNodes.Add);
      Node.Text := Titles[Index];
      Node.Hint := IntToStr(Index);
      var Page := TSCPanel.Create(Dialog);
      Page.Parent := Dialog;
      Page.Align := alClient;
      Page.Visible := Index = 0;
      Holder.Pages := Holder.Pages + [Page];
    end;
    { Form Designer: the grid and the snap lines }
    var GridLabel := TSCLabel.Create(Dialog);
    GridLabel.Parent := Holder.Pages[0];
    GridLabel.Caption := SRes(@SOptionsGridSize);
    GridLabel.SetBounds(16, 16, 200, 20);
    var Grid := TSpinEdit.Create(Dialog);
    Grid.Parent := Holder.Pages[0];
    Grid.Min := 2;
    Grid.Max := 32;
    Grid.Value := Options.GridSize;
    Grid.SetBounds(16, 38, 120, 28);
    var ShowGrid := TSCCheckBox.Create(Dialog);
    ShowGrid.Parent := Holder.Pages[0];
    ShowGrid.Caption := SRes(@SOptionsShowGrid);
    ShowGrid.Checked := Options.ShowGrid;
    ShowGrid.SetBounds(16, 78, 300, 24);
    var Snap := TSCCheckBox.Create(Dialog);
    Snap.Parent := Holder.Pages[0];
    Snap.Caption := SRes(@SOptionsSnapLines);
    Snap.Checked := Options.SnapLines;
    Snap.SetBounds(16, 106, 300, 24);
    var NonVisualBox := TSCCheckBox.Create(Dialog);
    NonVisualBox.Parent := Holder.Pages[0];
    NonVisualBox.Caption := SRes(@SOptionsShowNonVisual);
    NonVisualBox.Checked := Options.ShowNonVisual;
    NonVisualBox.SetBounds(16, 134, 300, 24);
    { Language }
    var Language := RadioGroupOf(Dialog, SRes(@SOptionsLanguage), ['한국어', 'English'], 16, 220);
    Language.Parent := Holder.Pages[1];
    Language.ItemIndex := if CurrentLangCode = 'en' then 1 else 0;
    { Editor: its font and size, the tab width, completion after a dot }
    var FontLabel := TSCLabel.Create(Dialog);
    FontLabel.Parent := Holder.Pages[2];
    FontLabel.Caption := SRes(@SOptionsEditorFont);
    FontLabel.SetBounds(16, 16, 200, 20);
    var FontBox := TSCEdit.Create(Dialog);
    FontBox.Parent := Holder.Pages[2];
    FontBox.Text := Options.EditorFont;
    FontBox.SetBounds(16, 38, 220, 28);
    var SizeLabel := TSCLabel.Create(Dialog);
    SizeLabel.Parent := Holder.Pages[2];
    SizeLabel.Caption := SRes(@SOptionsEditorFontSize);
    SizeLabel.SetBounds(250, 16, 100, 20);
    var SizeBox := TSpinEdit.Create(Dialog);
    SizeBox.Parent := Holder.Pages[2];
    SizeBox.Min := 6;
    SizeBox.Max := 48;
    SizeBox.Value := Options.EditorFontSize;
    SizeBox.SetBounds(250, 38, 100, 28);
    var TabLabel := TSCLabel.Create(Dialog);
    TabLabel.Parent := Holder.Pages[2];
    TabLabel.Caption := SRes(@SOptionsTabWidth);
    TabLabel.SetBounds(16, 78, 200, 20);
    var TabBox := TSpinEdit.Create(Dialog);
    TabBox.Parent := Holder.Pages[2];
    TabBox.Min := 1;
    TabBox.Max := 16;
    TabBox.Value := Options.TabWidth;
    TabBox.SetBounds(16, 100, 100, 28);
    var AutoBox := TSCCheckBox.Create(Dialog);
    AutoBox.Parent := Holder.Pages[8];
    AutoBox.Caption := SRes(@SOptionsAutoCompletion);
    AutoBox.Checked := Options.AutoCompletion;
    AutoBox.SetBounds(16, 12, 300, 24);
    var FadeBox := TSCCheckBox.Create(Dialog);
    FadeBox.Parent := Holder.Pages[2];
    FadeBox.Caption := SRes(@SOptionsFadeUnused);
    FadeBox.Checked := Options.FadeUnused;
    FadeBox.SetBounds(16, 172, 300, 24);
    var InspectBox := TSCCheckBox.Create(Dialog);
    InspectBox.Parent := Holder.Pages[2];
    InspectBox.Caption := SRes(@SOptionsInspections);
    InspectBox.Checked := Options.Inspections;
    InspectBox.SetBounds(16, 200, 300, 24);
    { the inspections each on or off }
    var InspectionKinds: TArray<string> := ['with', 'except', 'finallyExit', 'destroy', 'boolean', 'empty', 'raiseCast', 'self', 'format', 'result', 'inherited'];
    var InspectionTitles: TArray<string> := [SRes(@SInspectWith), SRes(@SInspectExcept), SRes(@SInspectFinallyExit), SRes(@SInspectDestroy), SRes(@SInspectBoolean), SRes(@SInspectEmpty), SRes(@SInspectRaiseCast), SRes(@SInspectSelf), SRes(@SInspectFormat), SRes(@SInspectResult), SRes(@SInspectInherited)];
    var KindList := TListBox.Create(Dialog);
    KindList.Parent := Holder.Pages[2];
    KindList.ShowCheckBoxes := True;
    KindList.SetBounds(36, 228, 300, 150);
    for var KindIndex := 0 to High(InspectionKinds) do
    begin
      KindList.Items.Add(InspectionTitles[KindIndex]);
      KindList.Items[KindIndex].Checked := not Options.DisabledInspections.Contains(',' + InspectionKinds[KindIndex] + ',');
    end;
    { Theme: SC's light and dark }
    var ThemeChoice := RadioGroupOf(Dialog, SRes(@SOptionsTheme), ['Light', 'Dark'], 16, 220);
    ThemeChoice.Parent := Holder.Pages[3];
    ThemeChoice.ItemIndex := if Options.Theme = 'dark' then 1 else 0;
    { the IDE's font (empty: the default) }
    var UIFontLabel := TSCLabel.Create(Dialog);
    UIFontLabel.Parent := Holder.Pages[3];
    UIFontLabel.Caption := SRes(@SOptionsUIFont);
    UIFontLabel.SetBounds(252, 16, 200, 20);
    var UIFontBox := TSCEdit.Create(Dialog);
    UIFontBox.Parent := Holder.Pages[3];
    UIFontBox.Text := Options.UIFont;
    UIFontBox.SetBounds(252, 38, 200, 28);
    var UISizeLabel := TSCLabel.Create(Dialog);
    UISizeLabel.Parent := Holder.Pages[3];
    UISizeLabel.Caption := SRes(@SOptionsUIFontSize);
    UISizeLabel.SetBounds(252, 74, 100, 20);
    var UISizeBox := TSpinEdit.Create(Dialog);
    UISizeBox.Parent := Holder.Pages[3];
    UISizeBox.Min := 0;
    UISizeBox.Max := 24;
    UISizeBox.Value := Options.UIFontSize;
    UISizeBox.SetBounds(252, 96, 100, 28);
    { Formatter: Insight.Format's options, the sample formatted with them as they change }
    var Formatter := TFormatPage.Create(Dialog);
    var FormatPage := Holder.Pages[4];
    var IndentLabel := TSCLabel.Create(Dialog);
    IndentLabel.Parent := FormatPage;
    IndentLabel.Caption := SRes(@SFormatIndent);
    IndentLabel.SetBounds(16, 12, 170, 20);
    Formatter.Indent := TSpinEdit.Create(Dialog);
    Formatter.Indent.Parent := FormatPage;
    Formatter.Indent.Min := 1;
    Formatter.Indent.Max := 8;
    Formatter.Indent.Value := Options.FormatIndent;
    Formatter.Indent.SetBounds(190, 8, 80, 28);
    var BlankLabel := TSCLabel.Create(Dialog);
    BlankLabel.Parent := FormatPage;
    BlankLabel.Caption := SRes(@SFormatBlankLines);
    BlankLabel.SetBounds(16, 46, 170, 20);
    Formatter.BlankLines := TSpinEdit.Create(Dialog);
    Formatter.BlankLines.Parent := FormatPage;
    Formatter.BlankLines.Min := 0;
    Formatter.BlankLines.Max := 9;
    Formatter.BlankLines.Value := Options.FormatBlankLines;
    Formatter.BlankLines.SetBounds(190, 42, 80, 28);
    Formatter.CommaSpace := TSCCheckBox.Create(Dialog);
    Formatter.CommaSpace.Parent := FormatPage;
    Formatter.CommaSpace.Caption := SRes(@SFormatCommaSpace);
    Formatter.CommaSpace.Checked := Options.FormatCommaSpace;
    Formatter.CommaSpace.SetBounds(16, 78, 250, 24);
    Formatter.AssignSpace := TSCCheckBox.Create(Dialog);
    Formatter.AssignSpace.Parent := FormatPage;
    Formatter.AssignSpace.Caption := SRes(@SFormatAssignSpace);
    Formatter.AssignSpace.Checked := Options.FormatAssignSpace;
    Formatter.AssignSpace.SetBounds(16, 104, 250, 24);
    Formatter.Keywords := RadioGroupOf(Dialog, SRes(@SFormatKeywords), [SRes(@SFormatKeywordsAsIs), SRes(@SFormatKeywordsLower),
      SRes(@SFormatKeywordsUpper)], 16, 250);
    Formatter.Keywords.Parent := FormatPage;
    Formatter.Keywords.SetBounds(16, 132, 250, 100);
    Formatter.Keywords.ItemIndex := if Options.FormatKeywords = 'lower' then 1 else if Options.FormatKeywords = 'upper' then 2 else 0;
    var SaveFormatBox := TSCCheckBox.Create(Dialog);
    SaveFormatBox.Parent := FormatPage;
    SaveFormatBox.Caption := SRes(@SFormatOnSave);
    SaveFormatBox.Checked := Options.FormatOnSave;
    SaveFormatBox.SetBounds(16, 240, 250, 24);
    var PreviewLabel := TSCLabel.Create(Dialog);
    PreviewLabel.Parent := FormatPage;
    PreviewLabel.Caption := SRes(@SFormatPreview);
    PreviewLabel.SetBounds(280, 12, 140, 20);
    Formatter.Preview := TMemo.Create(Dialog);
    Formatter.Preview.Parent := FormatPage;
    Formatter.Preview.ReadOnly := True;
    Formatter.Preview.Font.Name := 'Consolas';
    Formatter.Preview.SetBounds(280, 34, 280, 300);
    Formatter.Preview.Anchors := [akLeft, akTop, akRight, akBottom];
    Formatter.Indent.OnChange := Formatter.Changed;
    Formatter.BlankLines.OnChange := Formatter.Changed;
    Formatter.CommaSpace.OnClick := Formatter.Changed;
    Formatter.AssignSpace.OnClick := Formatter.Changed;
    Formatter.Keywords.OnClick := Formatter.Changed;
    { the profiles: Default and the saved ones; import, export (a profile, a project's .formatter.json) }
    Formatter.Window := Dialog.Handle;
    var ProfileLabel := TSCLabel.Create(Dialog);
    ProfileLabel.Parent := FormatPage;
    ProfileLabel.Caption := SRes(@SFormatProfile);
    ProfileLabel.SetBounds(16, 278, 60, 20);
    Formatter.Profile := TComboBox.Create(Dialog);
    Formatter.Profile.Parent := FormatPage;
    Formatter.Profile.SetBounds(80, 274, 186, 28);
    Formatter.FillProfiles('');
    Formatter.Profile.ItemIndex := -1;
    Formatter.Profile.OnChange := Formatter.ProfileChange;
    var ImportButton := TSCButton.Create(Dialog);
    ImportButton.Parent := FormatPage;
    ImportButton.Caption := SRes(@SFormatImport);
    ImportButton.SetBounds(16, 308, 122, 28);
    ImportButton.OnClick := Formatter.ImportClick;
    var ExportButton := TSCButton.Create(Dialog);
    ExportButton.Parent := FormatPage;
    ExportButton.Caption := SRes(@SFormatExport);
    ExportButton.SetBounds(144, 308, 122, 28);
    ExportButton.OnClick := Formatter.ExportClick;
    Formatter.Changed(nil);
    { Debugger: Delphi's Language Exceptions - notify on them, the types to ignore (one a line) }
    var DebuggerPage := Holder.Pages[5];
    var NotifyBox := TSCCheckBox.Create(Dialog);
    NotifyBox.Parent := DebuggerPage;
    NotifyBox.Caption := SRes(@SOptionsNotifyExceptions);
    NotifyBox.Checked := Options.NotifyExceptions;
    NotifyBox.SetBounds(16, 12, 400, 24);
    var IgnoredLabel := TSCLabel.Create(Dialog);
    IgnoredLabel.Parent := DebuggerPage;
    IgnoredLabel.Caption := SRes(@SOptionsIgnoredExceptions);
    IgnoredLabel.SetBounds(16, 48, 300, 20);
    var IgnoredBox := TMemo.Create(Dialog);
    IgnoredBox.Parent := DebuggerPage;
    IgnoredBox.SetBounds(16, 70, 300, 200);
    IgnoredBox.Text := string.Join(sLineBreak, Options.IgnoredExceptions.Split([';'], TStringSplitOptions.ExcludeEmpty));
    var ChildrenBox := TSCCheckBox.Create(Dialog);
    ChildrenBox.Parent := DebuggerPage;
    ChildrenBox.Caption := SRes(@SOptionsDebugChildren);
    ChildrenBox.Checked := Options.DebugChildren;
    ChildrenBox.SetBounds(16, 282, 400, 24);
    { Compiling and Running: the Compiling window, closed by itself after a success }
    var ProgressBox := TSCCheckBox.Create(Dialog);
    ProgressBox.Parent := Holder.Pages[6];
    ProgressBox.Caption := SRes(@SOptionsShowBuildProgress);
    ProgressBox.Checked := Options.ShowBuildProgress;
    ProgressBox.SetBounds(16, 12, 400, 24);
    var CloseBox := TSCCheckBox.Create(Dialog);
    CloseBox.Parent := Holder.Pages[6];
    CloseBox.Caption := SRes(@SBuildCloseOnSuccess);
    CloseBox.Checked := Options.CloseOnSuccess;
    CloseBox.SetBounds(36, 40, 400, 24);
    { Environment Variables: the user overrides, NAME=value a line }
    var OverridesLabel := TSCLabel.Create(Dialog);
    OverridesLabel.Parent := Holder.Pages[7];
    OverridesLabel.Caption := SRes(@SOptionsUserOverrides);
    OverridesLabel.SetBounds(16, 12, 300, 20);
    var OverridesBox := TMemo.Create(Dialog);
    OverridesBox.Parent := Holder.Pages[7];
    OverridesBox.SetBounds(16, 34, 520, 300);
    OverridesBox.Text := Options.EnvironmentOverrides.Replace(#10, sLineBreak);
    { Code Insight: completion (on, its delay), the parameter hint }
    var DelayLabel := TSCLabel.Create(Dialog);
    DelayLabel.Parent := Holder.Pages[8];
    DelayLabel.Caption := SRes(@SOptionsCompletionDelay);
    DelayLabel.SetBounds(36, 44, 200, 20);
    var DelayBox := TSpinEdit.Create(Dialog);
    DelayBox.Parent := Holder.Pages[8];
    DelayBox.Min := 0;
    DelayBox.Max := 5000;
    DelayBox.Value := Options.CompletionDelay;
    DelayBox.SetBounds(240, 40, 100, 28);
    var HintsBox := TSCCheckBox.Create(Dialog);
    HintsBox.Parent := Holder.Pages[8];
    HintsBox.Caption := SRes(@SOptionsAutoParameterHints);
    HintsBox.Checked := Options.AutoParameterHints;
    HintsBox.SetBounds(16, 80, 300, 24);
    { Object Inspector }
    var InspectorBoxes: TArray<TSCCheckBox> := nil;
    var InspectorTitles := [SRes(@SOptionsInspectorInstances), SRes(@SOptionsInspectorStatusBar),
      SRes(@SOptionsInspectorGridLines), SRes(@SOptionsInspectorGutter), SRes(@SOptionsInspectorHints)];
    var InspectorValues := [Options.InspectorInstances, Options.InspectorStatusBar, Options.InspectorGridLines,
      Options.InspectorGutter, Options.InspectorHints];
    for var BoxIndex := 0 to High(InspectorTitles) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Holder.Pages[9];
      Box.Caption := InspectorTitles[BoxIndex];
      Box.Checked := InspectorValues[BoxIndex];
      Box.SetBounds(16, 12 + BoxIndex * 28, 400, 24);
      InspectorBoxes := InspectorBoxes + [Box];
    end;
    { Autorecover }
    var RecoverBox := TSCCheckBox.Create(Dialog);
    RecoverBox.Parent := Holder.Pages[10];
    RecoverBox.Caption := SRes(@SOptionsAutoRecoverEnabled);
    RecoverBox.Checked := Options.AutoRecover;
    RecoverBox.SetBounds(16, 16, 400, 24);
    var MinutesLabel := TSCLabel.Create(Dialog);
    MinutesLabel.Parent := Holder.Pages[10];
    MinutesLabel.Caption := SRes(@SOptionsAutoRecoverMinutes);
    MinutesLabel.SetBounds(16, 52, 200, 20);
    var MinutesBox := TSpinEdit.Create(Dialog);
    MinutesBox.Parent := Holder.Pages[10];
    MinutesBox.Min := 1;
    MinutesBox.Max := 120;
    MinutesBox.Value := Options.AutoRecoverMinutes;
    MinutesBox.SetBounds(16, 74, 120, 28);
    { Editor Display }
    var DisplayBoxes: TArray<TSCCheckBox> := nil;
    var DisplayTitles := [SRes(@SOptionsTabsToSpaces), SRes(@SOptionsSmartTabs), SRes(@SOptionsPastEndOfLine),
      SRes(@SOptionsActiveLine), SRes(@SOptionsRightMargin)];
    var DisplayValues := [Options.EditorTabsToSpaces, Options.EditorSmartTabs, Options.EditorPastEndOfLine,
      Options.EditorActiveLine, Options.EditorRightMargin];
    for var BoxIndex := 0 to High(DisplayTitles) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Holder.Pages[11];
      Box.Caption := DisplayTitles[BoxIndex];
      Box.Checked := DisplayValues[BoxIndex];
      Box.SetBounds(16, 12 + BoxIndex * 28, 400, 24);
      DisplayBoxes := DisplayBoxes + [Box];
    end;
    var MarginLabel := TSCLabel.Create(Dialog);
    MarginLabel.Parent := Holder.Pages[11];
    MarginLabel.Caption := SRes(@SOptionsRightMarginColumn);
    MarginLabel.SetBounds(16, 160, 200, 20);
    var MarginBox := TSpinEdit.Create(Dialog);
    MarginBox.Parent := Holder.Pages[11];
    MarginBox.Min := 20;
    MarginBox.Max := 400;
    MarginBox.Value := Options.EditorRightMarginColumn;
    MarginBox.SetBounds(16, 182, 120, 28);
    { Key Mappings (Delphi's: one keymap chosen; the menu's Tools > Keymap the same) }
    var KeymapChoice := RadioGroupOf(Dialog, SRes(@SOptionsKeyMappings),
      [PlainCaption(FindCommand('tools.keymap.default').TitleText), PlainCaption(FindCommand('tools.keymap.visualStudio').TitleText)],
      16, 220);
    KeymapChoice.Parent := Holder.Pages[12];
    KeymapChoice.ItemIndex := if Options.Keymap = 'visualStudio' then 1 else 0;
    { IDE Environment }
    var WelcomeBox := TSCCheckBox.Create(Dialog);
    WelcomeBox.Parent := Holder.Pages[13];
    WelcomeBox.Caption := SRes(@SOptionsWelcomeAtStart);
    WelcomeBox.Checked := Options.WelcomeAtStart;
    WelcomeBox.SetBounds(16, 16, 400, 24);
    var RecentLabel := TSCLabel.Create(Dialog);
    RecentLabel.Parent := Holder.Pages[13];
    RecentLabel.Caption := SRes(@SOptionsRecentCount);
    RecentLabel.SetBounds(16, 52, 300, 20);
    var RecentBox := TSpinEdit.Create(Dialog);
    RecentBox.Parent := Holder.Pages[13];
    RecentBox.Min := 1;
    RecentBox.Max := 30;
    RecentBox.Value := Options.RecentCount;
    RecentBox.SetBounds(16, 74, 120, 28);
    { Line Endings }
    var EndingLabel := TSCLabel.Create(Dialog);
    EndingLabel.Parent := Holder.Pages[14];
    EndingLabel.Caption := SRes(@SOptionsNewFileLineEnding);
    EndingLabel.SetBounds(16, 16, 300, 20);
    var EndingBox := TComboBox.Create(Dialog);
    EndingBox.Parent := Holder.Pages[14];
    EndingBox.Items.Add('CRLF');
    EndingBox.Items.Add('LF');
    EndingBox.ItemIndex := if Options.NewLineEnding = 'lf' then 1 else 0;
    EndingBox.SetBounds(16, 38, 160, 28);
    var UnifyBox := TSCCheckBox.Create(Dialog);
    UnifyBox.Parent := Holder.Pages[14];
    UnifyBox.Caption := SRes(@SOptionsUnifyLineEndings);
    UnifyBox.Checked := Options.UnifyLineEndings;
    UnifyBox.SetBounds(16, 80, 420, 24);
    { Source Options: a language chosen, its tab width and tab character (each one's kept while another is shown) }
    var LanguageWidths: TArray<Integer> := nil;
    var LanguageTabChars: TArray<Boolean> := nil;
    for var SourceLanguage in SourceLanguages do
    begin
      var Width: Integer;
      var UseTabs: Boolean;
      if not LanguageTabsOf(Options.LanguageTabs, SourceLanguage, Width, UseTabs) then
      begin
        Width := Options.TabWidth;
        UseTabs := not Options.EditorTabsToSpaces;
      end;
      LanguageWidths := LanguageWidths + [Width];
      LanguageTabChars := LanguageTabChars + [UseTabs];
    end;
    var InitialWidths := Copy(LanguageWidths);
    var InitialTabChars := Copy(LanguageTabChars);
    var LanguageLabel := TSCLabel.Create(Dialog);
    LanguageLabel.Parent := Holder.Pages[15];
    LanguageLabel.Caption := SRes(@SOptionsLanguage);
    LanguageLabel.SetBounds(16, 16, 200, 20);
    var LanguageBox := TComboBox.Create(Dialog);
    LanguageBox.Parent := Holder.Pages[15];
    for var SourceLanguage in SourceLanguages do
      LanguageBox.Items.Add(SourceLanguage);
    LanguageBox.SetBounds(16, 38, 200, 28);
    var LanguageTabLabel := TSCLabel.Create(Dialog);
    LanguageTabLabel.Parent := Holder.Pages[15];
    LanguageTabLabel.Caption := SRes(@SOptionsTabWidth);
    LanguageTabLabel.SetBounds(16, 80, 200, 20);
    var LanguageTabBox := TSpinEdit.Create(Dialog);
    LanguageTabBox.Parent := Holder.Pages[15];
    LanguageTabBox.Min := 1;
    LanguageTabBox.Max := 16;
    LanguageTabBox.SetBounds(16, 102, 120, 28);
    var TabCharBox := TSCCheckBox.Create(Dialog);
    TabCharBox.Parent := Holder.Pages[15];
    TabCharBox.Caption := SRes(@SOptionsUseTabCharacter);
    TabCharBox.SetBounds(16, 144, 300, 24);
    var LanguageShown := 0;
    LanguageBox.ItemIndex := 0;
    LanguageTabBox.Value := LanguageWidths[0];
    TabCharBox.Checked := LanguageTabChars[0];
    { Search: the find dialog's own words }
    var SearchBoxes: TArray<TSCCheckBox> := nil;
    var SearchCaptions := [SRes(@STextEditorFindDialogChkCaseCaption), SRes(@STextEditorFindDialogChkWholeWordsCaption),
      SRes(@STextEditorFindDialogChkWrapCaption), SRes(@SOptionsHighlightMatches)];
    var SearchValues := [Options.SearchCase, Options.SearchWholeWords, Options.SearchWrap, Options.SearchHighlight];
    for var Index := 0 to High(SearchCaptions) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Holder.Pages[16];
      Box.Caption := SearchCaptions[Index];
      Box.Checked := SearchValues[Index];
      Box.SetBounds(16, 16 + Index * 32, 400, 24);
      SearchBoxes := SearchBoxes + [Box];
    end;
    { Status Bar: the editor's parts (the menus' and the status bar's own words) }
    var PartBoxes: TArray<TSCCheckBox> := nil;
    var PartCaptions := [SRes(@SStatusPartPosition), SRes(@SStatusInsert) + ' / ' + SRes(@SStatusOverwrite),
      SRes(@SStatusModified), SRes(@SStatusPartErrors), PlainCaption(SRes(@SMenuEncoding)),
      PlainCaption(SRes(@SMenuLineEnding)), SRes(@SStatusPartZoom)];
    for var Index := 0 to High(StatusPartNames) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Holder.Pages[17];
      Box.Caption := PartCaptions[Index];
      Box.Checked := Pos(',' + StatusPartNames[Index] + ',', ',' + Options.HiddenStatusParts + ',') = 0;
      Box.SetBounds(16, 16 + Index * 32, 400, 24);
      PartBoxes := PartBoxes + [Box];
    end;
    { Zen Mode }
    var ZenBoxes: TArray<TSCCheckBox> := nil;
    var ZenCaptions := [SRes(@SOptionsZenHideMenu), SRes(@SOptionsZenHideTools), SRes(@SOptionsZenHideStatus),
      SRes(@SOptionsZenMaximize)];
    var ZenValues := [Options.ZenHideMenu, Options.ZenHideTools, Options.ZenHideStatus, Options.ZenMaximize];
    for var Index := 0 to High(ZenCaptions) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Holder.Pages[18];
      Box.Caption := ZenCaptions[Index];
      Box.Checked := ZenValues[Index];
      Box.SetBounds(16, 16 + Index * 32, 400, 24);
      ZenBoxes := ZenBoxes + [Box];
    end;
    { IDE Insight: the kinds listed (their own words in the list), the ones chosen last first }
    var InsightKinds: TArray<string> := ['commands', 'files', 'settings', 'components', 'recent'];
    var InsightCaptions := [SRes(@SInsightCommand), SRes(@SInsightFile), SRes(@SInsightSetting), SRes(@SInsightComponent),
      SRes(@SWelcomeRecent)];
    var InsightBoxes: TArray<TSCCheckBox> := nil;
    for var Index := 0 to High(InsightKinds) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Holder.Pages[19];
      Box.Caption := InsightCaptions[Index];
      Box.Checked := Pos(',' + InsightKinds[Index] + ',', ',' + Options.HiddenInsight + ',') = 0;
      Box.SetBounds(16, 16 + Index * 32, 400, 24);
      InsightBoxes := InsightBoxes + [Box];
    end;
    var RecentFirstBox := TSCCheckBox.Create(Dialog);
    RecentFirstBox.Parent := Holder.Pages[19];
    RecentFirstBox.Caption := SRes(@SOptionsInsightRecentFirst);
    RecentFirstBox.Checked := Options.InsightRecentFirst;
    RecentFirstBox.SetBounds(16, 16 + Length(InsightKinds) * 32 + 12, 400, 24);
    { Event Log }
    var ClearOnRunBox := TSCCheckBox.Create(Dialog);
    ClearOnRunBox.Parent := Holder.Pages[20];
    ClearOnRunBox.Caption := SRes(@SOptionsEventClearOnRun);
    ClearOnRunBox.Checked := Options.EventClearOnRun;
    ClearOnRunBox.SetBounds(16, 16, 400, 24);
    var UnlimitedBox := TSCCheckBox.Create(Dialog);
    UnlimitedBox.Parent := Holder.Pages[20];
    UnlimitedBox.Caption := SRes(@SOptionsEventUnlimited);
    UnlimitedBox.Checked := Options.EventLength = 0;
    UnlimitedBox.SetBounds(16, 48, 400, 24);
    var EventLengthLabel := TSCLabel.Create(Dialog);
    EventLengthLabel.Parent := Holder.Pages[20];
    EventLengthLabel.Caption := SRes(@SOptionsEventLength);
    EventLengthLabel.SetBounds(16, 82, 200, 20);
    var EventLengthBox := TSpinEdit.Create(Dialog);
    EventLengthBox.Parent := Holder.Pages[20];
    EventLengthBox.Min := 10;
    EventLengthBox.Max := 100000;
    EventLengthBox.Value := if Options.EventLength > 0 then Options.EventLength else 1000;
    EventLengthBox.SetBounds(16, 104, 120, 28);
    var EventKinds: TArray<string> := ['breakpoints', 'process', 'thread', 'module', 'output'];
    var EventCaptions := [SRes(@SOptionsEventBreakpoints), SRes(@SOptionsEventProcess), SRes(@SOptionsEventThread),
      SRes(@SOptionsEventModule), SRes(@SOptionsEventOutput)];
    var EventBoxes: TArray<TSCCheckBox> := nil;
    for var Index := 0 to High(EventKinds) do
    begin
      var Box := TSCCheckBox.Create(Dialog);
      Box.Parent := Holder.Pages[20];
      Box.Caption := EventCaptions[Index];
      Box.Checked := Pos(',' + EventKinds[Index] + ',', ',' + Options.HiddenEvents + ',') = 0;
      Box.SetBounds(16, 148 + Index * 30, 400, 24);
      EventBoxes := EventBoxes + [Box];
    end;
    { Visualizers }
    var VisualizerBox := TSCCheckBox.Create(Dialog);
    VisualizerBox.Parent := Holder.Pages[21];
    VisualizerBox.Caption := PlainCaption(SRes(@SStringsVisualizer)).Replace('...', '');
    VisualizerBox.Checked := Options.StringsVisualizer;
    VisualizerBox.SetBounds(16, 16, 400, 24);
    { Symbol Tables }
    var AllSymbolsBox := TSCCheckBox.Create(Dialog);
    AllSymbolsBox.Parent := Holder.Pages[22];
    AllSymbolsBox.Caption := SRes(@SOptionsLoadAllSymbols);
    AllSymbolsBox.Checked := Options.LoadAllSymbols;
    AllSymbolsBox.SetBounds(16, 16, 400, 24);
    var SymbolPathLabel := TSCLabel.Create(Dialog);
    SymbolPathLabel.Parent := Holder.Pages[22];
    SymbolPathLabel.Caption := SRes(@SOptionsSymbolPath);
    SymbolPathLabel.SetBounds(16, 52, 300, 20);
    var SymbolPathBox := TSCEdit.Create(Dialog);
    SymbolPathBox.Parent := Holder.Pages[22];
    SymbolPathBox.Text := Options.SymbolPath;
    SymbolPathBox.SetBounds(16, 74, 460, 28);
    LanguageBox.OnChange := ToolButtonHandler(procedure
      begin
        if (LanguageBox.ItemIndex < 0) or (LanguageBox.ItemIndex = LanguageShown) then
          Exit;
        LanguageWidths[LanguageShown] := Round(LanguageTabBox.Value);
        LanguageTabChars[LanguageShown] := TabCharBox.Checked;
        LanguageShown := LanguageBox.ItemIndex;
        LanguageTabBox.Value := LanguageWidths[LanguageShown];
        TabCharBox.Checked := LanguageTabChars[LanguageShown];
      end);
    Holder.Tree.OnSelectionChange := Holder.TreeSelected;
    if (APage > 0) and (APage < Holder.Tree.RootNodes.Count) then
    begin
      Holder.Tree.SelectNode(TTreeNode(Holder.Tree.RootNodes[APage]));
      Holder.TreeSelected(nil);
    end;
    if Dialog.ShowModal <> mrOk then
      Exit;
    Options.NotifyExceptions := NotifyBox.Checked;
    Options.DebugChildren := ChildrenBox.Checked;
    Options.ShowBuildProgress := ProgressBox.Checked;
    Options.InspectorInstances := InspectorBoxes[0].Checked;
    Options.InspectorStatusBar := InspectorBoxes[1].Checked;
    Options.InspectorGridLines := InspectorBoxes[2].Checked;
    Options.InspectorGutter := InspectorBoxes[3].Checked;
    Options.InspectorHints := InspectorBoxes[4].Checked;
    Options.AutoRecover := RecoverBox.Checked;
    Options.AutoRecoverMinutes := Round(MinutesBox.Value);
    Options.EditorTabsToSpaces := DisplayBoxes[0].Checked;
    Options.EditorSmartTabs := DisplayBoxes[1].Checked;
    Options.EditorPastEndOfLine := DisplayBoxes[2].Checked;
    Options.EditorActiveLine := DisplayBoxes[3].Checked;
    Options.EditorRightMargin := DisplayBoxes[4].Checked;
    Options.EditorRightMarginColumn := Round(MarginBox.Value);
    Options.WelcomeAtStart := WelcomeBox.Checked;
    Options.RecentCount := Round(RecentBox.Value);
    Options.NewLineEnding := if EndingBox.ItemIndex = 1 then 'lf' else 'crlf';
    Options.UnifyLineEndings := UnifyBox.Checked;
    { a language its own when it was set before or was changed now }
    LanguageWidths[LanguageShown] := Round(LanguageTabBox.Value);
    LanguageTabChars[LanguageShown] := TabCharBox.Checked;
    var LanguageList := '';
    for var Index := 0 to High(SourceLanguages) do
    begin
      var Width: Integer;
      var UseTabs: Boolean;
      if LanguageTabsOf(Options.LanguageTabs, SourceLanguages[Index], Width, UseTabs) or
        (LanguageWidths[Index] <> InitialWidths[Index]) or (LanguageTabChars[Index] <> InitialTabChars[Index]) then
        LanguageList := LanguageList + (if LanguageList <> '' then ';' else '') + SourceLanguages[Index] + '=' +
          IntToStr(LanguageWidths[Index]) + ',' + (if LanguageTabChars[Index] then 'tabs' else 'spaces');
    end;
    Options.LanguageTabs := LanguageList;
    var SearchChanged := (Options.SearchCase <> SearchBoxes[0].Checked) or (Options.SearchWholeWords <> SearchBoxes[1].Checked) or
      (Options.SearchWrap <> SearchBoxes[2].Checked) or (Options.SearchHighlight <> SearchBoxes[3].Checked);
    Options.SearchCase := SearchBoxes[0].Checked;
    Options.SearchWholeWords := SearchBoxes[1].Checked;
    Options.SearchWrap := SearchBoxes[2].Checked;
    Options.SearchHighlight := SearchBoxes[3].Checked;
    { the open editors' Find: only when the defaults changed (else what their dialogs chose stays) }
    if SearchChanged then
      for var Index := 0 to Tabs.PageCount - 1 do
        if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
          ApplySearchOptions(TSCCodeEditor(Tabs.Pages[Index].Controls[0]));
    var HiddenParts := '';
    for var Index := 0 to High(StatusPartNames) do
      if not PartBoxes[Index].Checked then
        HiddenParts := HiddenParts + (if HiddenParts <> '' then ',' else '') + StatusPartNames[Index];
    Options.HiddenStatusParts := HiddenParts;
    ApplyStatusParts;
    Options.ZenHideMenu := ZenBoxes[0].Checked;
    Options.ZenHideTools := ZenBoxes[1].Checked;
    Options.ZenHideStatus := ZenBoxes[2].Checked;
    Options.ZenMaximize := ZenBoxes[3].Checked;
    var HiddenKinds := '';
    for var Index := 0 to High(InsightKinds) do
      if not InsightBoxes[Index].Checked then
        HiddenKinds := HiddenKinds + (if HiddenKinds <> '' then ',' else '') + InsightKinds[Index];
    Options.HiddenInsight := HiddenKinds;
    Options.InsightRecentFirst := RecentFirstBox.Checked;
    Options.EventClearOnRun := ClearOnRunBox.Checked;
    Options.EventLength := if UnlimitedBox.Checked then 0 else Round(EventLengthBox.Value);
    var HiddenEventKinds := '';
    for var Index := 0 to High(EventKinds) do
      if not EventBoxes[Index].Checked then
        HiddenEventKinds := HiddenEventKinds + (if HiddenEventKinds <> '' then ',' else '') + EventKinds[Index];
    Options.HiddenEvents := HiddenEventKinds;
    Options.StringsVisualizer := VisualizerBox.Checked;
    Options.LoadAllSymbols := AllSymbolsBox.Checked;
    Options.SymbolPath := Trim(SymbolPathBox.Text);
    var WantedKeymap := if KeymapChoice.ItemIndex = 1 then 'visualStudio' else '';
    if WantedKeymap <> Options.Keymap then
    begin
      Options.Keymap := WantedKeymap;
      ApplyKeymap(WantedKeymap);
    end;
    Options.CloseOnSuccess := CloseBox.Checked;
    Options.EnvironmentOverrides := string.Join(#10, OverridesBox.Text.Split([#13, #10], TStringSplitOptions.ExcludeEmpty));
    Options.CompletionDelay := Round(DelayBox.Value);
    Options.AutoParameterHints := HintsBox.Checked;
    Options.IgnoredExceptions := string.Join(';', IgnoredBox.Text.Split([';', ',', ' ', #13, #10],
      TStringSplitOptions.ExcludeEmpty));
    Options.FormatIndent := Round(Formatter.Indent.Value);
    Options.FormatBlankLines := Round(Formatter.BlankLines.Value);
    Options.FormatCommaSpace := Formatter.CommaSpace.Checked;
    Options.FormatAssignSpace := Formatter.AssignSpace.Checked;
    Options.FormatKeywords := case Formatter.Keywords.ItemIndex of 1: 'lower'; 2: 'upper'; else '';
    Options.FormatOnSave := SaveFormatBox.Checked;
    Options.Theme := if ThemeChoice.ItemIndex = 1 then 'dark' else 'light';
    Options.UIFont := Trim(UIFontBox.Text);
    Options.UIFontSize := Round(UISizeBox.Value);
    if Trim(FontBox.Text) <> '' then
      Options.EditorFont := Trim(FontBox.Text);
    Options.EditorFontSize := Round(SizeBox.Value);
    Options.TabWidth := Round(TabBox.Value);
    Options.AutoCompletion := AutoBox.Checked;
    Options.FadeUnused := FadeBox.Checked;
    Options.Inspections := InspectBox.Checked;
    var Disabled := '';
    for var KindIndex := 0 to High(InspectionKinds) do
      if not KindList.Items[KindIndex].Checked then
        Disabled := Disabled + ',' + InspectionKinds[KindIndex];
    Options.DisabledInspections := if Disabled <> '' then Disabled + ',' else '';
    Options.GridSize := Round(Grid.Value);
    Options.ShowGrid := ShowGrid.Checked;
    Options.SnapLines := Snap.Checked;
    Options.ShowNonVisual := NonVisualBox.Checked;
    SaveOptions;
    ApplyOptions;
    if (Language.ItemIndex = 1) <> (CurrentLangCode = 'en') then
      SetLanguage(if Language.ItemIndex = 1 then 'en' else 'ko');
  finally
    Dialog.Free;
  end;
end;

{ a string value as it is, an array as its items joined with ';' }
function TIdeShell.ReadProjectSetting(const AFolder, AName: string): string;
begin
  Result := '';
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    if not Doc.Contains(AName) then
      Exit;
    if Doc.Types[AName] = jdtArray then
    begin
      var Items := Doc.A[AName];
      for var Index := 0 to Items.Count - 1 do
        Result := Result + (if Index > 0 then ';' else '') + Items.S[Index];
    end
    else
      Result := Doc.S[AName];
  finally
    Doc.Free;
  end;
end;

procedure TIdeShell.WriteProjectSettings(const AFolder, AMain, APaths, AScopes: string);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  var Doc: TJsonObject := nil;
  if FileExists(ProjectFile) then
    Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Doc := TJsonObject.Create;
  try
    Doc.S['main'] := Trim(AMain);
    var Names: TArray<string> := ['paths', 'unitScopes'];
    var Texts: TArray<string> := [APaths, AScopes];
    for var Index := 0 to High(Names) do
    begin
      var Items := Texts[Index].Split([';'], TStringSplitOptions.ExcludeEmpty);
      if Length(Items) = 0 then
      begin
        if Doc.Contains(Names[Index]) then
          Doc.Remove(Names[Index]);
        Continue;
      end;
      var List := Doc.A[Names[Index]];
      List.Clear;
      for var Item in Items do
        List.Add(Trim(Item));
    end;
    TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
end;

function TIdeShell.ReadProjectFlag(const AFolder, AName: string): Boolean;
begin
  Result := False;
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    Result := Doc.Contains(AName) and Doc.B[AName];
  finally
    Doc.Free;
  end;
end;

function TIdeShell.LeakReportWanted(const AFolder: string): Boolean;
begin
  Result := True;
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    Result := not Doc.Contains('leakReport') or Doc.B['leakReport'];
  finally
    Doc.Free;
  end;
end;

procedure TIdeShell.WriteLeakReportWanted(const AFolder: string; AWanted: Boolean);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  var Doc: TJsonObject := nil;
  if FileExists(ProjectFile) then
    Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Doc := TJsonObject.Create;
  try
    { on is the default: left out }
    if AWanted then
    begin
      if not Doc.Contains('leakReport') then
        Exit;
      Doc.Remove('leakReport');
    end
    else
      Doc.B['leakReport'] := False;
    TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
end;

procedure TIdeShell.WriteCompilerOptions(const AFolder, ADefines: string; AOptimize, ADebugInfo: Boolean);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  var Doc: TJsonObject := nil;
  if FileExists(ProjectFile) then
    Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Doc := TJsonObject.Create;
  try
    var Items := ADefines.Split([';'], TStringSplitOptions.ExcludeEmpty);
    if Length(Items) = 0 then
    begin
      if Doc.Contains('defines') then
        Doc.Remove('defines');
    end
    else
    begin
      var List := Doc.A['defines'];
      List.Clear;
      for var Item in Items do
        List.Add(Trim(Item));
    end;
    { false is the default: left out }
    if AOptimize then Doc.B['optimize'] := True else if Doc.Contains('optimize') then Doc.Remove('optimize');
    if ADebugInfo then Doc.B['debugInfo'] := True else if Doc.Contains('debugInfo') then Doc.Remove('debugInfo');
    TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
end;

function TIdeShell.ReadResources(const AFolder: string): TArray<TProjectResource>;
begin
  Result := nil;
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    if not Doc.Contains('resources') then
      Exit;
    var List := Doc.A['resources'];
    for var Index := 0 to List.Count - 1 do
    begin
      var Item: TProjectResource;
      Item.FileName := List.O[Index].S['file'];
      Item.Name := List.O[Index].S['name'];
      Item.Kind := List.O[Index].S['type'];
      Result := Result + [Item];
    end;
  finally
    Doc.Free;
  end;
end;

procedure TIdeShell.WriteResources(const AFolder: string; const AResources: TArray<TProjectResource>);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  var Doc: TJsonObject := nil;
  if FileExists(ProjectFile) then
    Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Doc := TJsonObject.Create;
  try
    if Length(AResources) = 0 then
    begin
      if Doc.Contains('resources') then
        Doc.Remove('resources');
    end
    else
    begin
      var List := Doc.A['resources'];
      List.Clear;
      for var Item in AResources do
        List.Add(JsonObjectOf(['file', Item.FileName, 'name', Item.Name, 'type', Item.Kind]));
    end;
    TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
end;

function TIdeShell.ResourceFor(const AFolder, AFileName: string): TProjectResource;
begin
  Result.FileName := ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), AFileName).Replace('\', '/');
  var Name := '';
  for var Ch in UpperCase(ChangeFileExt(ExtractFileName(AFileName), '')) do
    if CharInSet(Ch, ['A'..'Z', '0'..'9', '_']) then
      Name := Name + Ch;
  Result.Name := if Name = '' then 'RESOURCE' else Name;
  var Extension := LowerCase(ExtractFileExt(AFileName));
  Result.Kind := if Extension = '.ico' then 'ICON' else if Extension = '.cur' then 'CURSOR' else if Extension = '.bmp' then 'BITMAP'
    else 'RCDATA';
end;

{ Delphi's Project > Resources and Images: the project's resources, added from files, taken out }
procedure TIdeShell.ResourcesDialog;
begin
  if FFolder = '' then
    Exit;
  var Items := ReadResources(FFolder);
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdProjectResources)), 560, 380);
  try
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 12, 536, 270);
    var Fill := procedure
      begin
        List.Items.Clear;
        for var Item in Items do
          List.Items.Add(Format('%s   %s   %s', [Item.Name, Item.Kind, Item.FileName]));
      end;
    Fill();
    var Add := TSCButton.Create(Dialog);
    Add.Parent := Dialog;
    Add.Caption := SRes(@SToolAdd);
    Add.SetBounds(12, 292, 96, 28);
    Add.OnClick := ToolButtonHandler(procedure
      begin
        var FileDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FileDialog.InitialDir := FFolder;
          if FileDialog.Execute(Dialog.Handle) then
          begin
            Items := Items + [ResourceFor(FFolder, FileDialog.FileName)];
            Fill();
          end;
        finally
          FileDialog.Free;
        end;
      end);
    var Remove := TSCButton.Create(Dialog);
    Remove.Parent := Dialog;
    Remove.Caption := SRes(@SToolRemove);
    Remove.SetBounds(116, 292, 96, 28);
    Remove.OnClick := ToolButtonHandler(procedure
      begin
        var At := List.SelectedIndex;
        if (At >= 0) and (At <= High(Items)) then
        begin
          Delete(Items, At, 1);
          Fill();
        end;
      end);
    DialogButtons(Dialog);
    if Dialog.ShowModal = mrOk then
      WriteResources(FFolder, Items);
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.ProjectOptionsDialog;
begin
  if FFolder = '' then
    Exit;
  ProjectOptionsDialogFor(FFolder, SRes(@SProjectOptionsFor, [ExtractFileName(ExcludeTrailingPathDelimiter(FFolder))]));
end;

procedure TIdeShell.DefaultProjectOptionsDialog;
begin
  ForceDirectories(DefaultProjectFolder);
  ProjectOptionsDialogFor(DefaultProjectFolder, PlainCaption(SRes(@SCmdProjectDefaultOptions)));
end;

function TIdeShell.RecoveryText: string;
begin
  var List := TJsonArray.Create;
  var Root := JsonObjectOf(['files', List]);
  try
    for var Index := 0 to Tabs.PageCount - 1 do
    begin
      var Page := Tabs.Pages[Index];
      if (Page.Hint = '') or (Page.ControlCount = 0) or not (Page.Controls[0] is TSCCodeEditor) then
        Continue;
      var Editor := TSCCodeEditor(Page.Controls[0]);
      if Editor.Modified then
        List.Add(JsonObjectOf(['file', Page.Hint, 'text', Editor.Text]));
    end;
    for var Open in Designs do
      if Open.Modified then
        List.Add(JsonObjectOf(['file', Open.FileName, 'text', Open.Designer.Save]));
    Result := if List.Count = 0 then '' else Root.ToJSON(False);
  finally
    Root.Free;
  end;
end;

procedure TIdeShell.SaveRecovery;
begin
  var Text := RecoveryText;
  var RecoverFile := TPath.Combine(AutoRecoverFolder, 'recover.json');
  if Text = '' then
  begin
    RemoveRecovery;
    Exit;
  end;
  try
    ForceDirectories(AutoRecoverFolder);
    TFile.WriteAllText(RecoverFile, Text, TEncoding.UTF8);
  except
    on E: Exception do
      Log(E.Message);
  end;
end;

procedure TIdeShell.RemoveRecovery;
begin
  var RecoverFile := TPath.Combine(AutoRecoverFolder, 'recover.json');
  if FileExists(RecoverFile) then
    System.SysUtils.DeleteFile(RecoverFile);
end;

function TIdeShell.RestoreRecovery(const AText: string): Integer;
begin
  Result := 0;
  var Root := ParseJsonObject(AText);
  if Root = nil then
    Exit;
  try
    var List := Root.A['files'];
    for var Index := 0 to List.Count - 1 do
    begin
      var FileName := List.O[Index].S['file'];
      var Text := List.O[Index].S['text'];
      if FileName = '' then
        Continue;
      if SameText(ExtractFileExt(FileName), '.form') then
      begin
        if not FileExists(FileName) then
          Continue;
        var Design := OpenDesign(FileName);
        if Design = nil then
          Continue;
        RemakeDesign(Design, Text);
      end
      else
      begin
        var Editor := if FileExists(FileName) then OpenFile(FileName) else nil;
        if Editor = nil then
          Continue;
        ReplaceEditorText(Editor, Text);
        Editor.Modified := True;
      end;
      Log(SRes(@SLogRecovered, [FileName]));
      Inc(Result);
    end;
  finally
    Root.Free;
  end;
end;

procedure TIdeShell.OfferRecovery;
begin
  { no one to ask (an unattended run): the kept edits stay for the next start }
  if UI.Forms.Application.Unattended then
    Exit;
  var RecoverFile := TPath.Combine(AutoRecoverFolder, 'recover.json');
  if not FileExists(RecoverFile) then
    Exit;
  var Text := TFile.ReadAllText(RecoverFile, TEncoding.UTF8);
  var Root := ParseJsonObject(Text);
  var Count := if Assigned(Root) then Root.A['files'].Count else 0;
  Root.Free;
  if (Count > 0) and (MessageBoxW(Handle, PWideChar(UnicodeString(SRes(@SAskRecover, [Count]))),
    PWideChar(UnicodeString(SRes(@SShellCaption))), MB_YESNO or MB_ICONQUESTION) = IDYES) then
    RestoreRecovery(Text);
  RemoveRecovery;
end;

function TIdeShell.NewProjectSettings(const AMain: string): string;
begin
  var Defaults := TPath.Combine(DefaultProjectFolder, 'lumi.json');
  var Doc: TJsonObject := nil;
  if FileExists(Defaults) then
    Doc := ParseJsonObject(TFile.ReadAllText(Defaults, TEncoding.UTF8));
  if Doc = nil then
    Doc := TJsonObject.Create;
  try
    Doc.S['main'] := AMain;
    if not Doc.Contains('paths') then
      Doc.A['paths'].Add('.');
    { Delphi's new project: Debug and Release, Debug active }
    if not Doc.Contains('configurations') then
    begin
      var Debug := Doc.O['configurations'].O['Debug'];
      Debug.A['defines'].Add('DEBUG');
      Debug.I['optimization'] := 0;
      Debug.B['optimize'] := False;
      Debug.B['debugInfo'] := True;
      Debug.B['assertions'] := True;
      var Release := Doc.O['configurations'].O['Release'];
      Release.A['defines'].Add('RELEASE');
      Release.I['optimization'] := 2;
      Release.B['optimize'] := True;
      Release.B['debugInfo'] := False;
      Release.B['assertions'] := False;
      Doc.S['configuration'] := 'Debug';
    end;
    Result := Doc.ToJSON(False);
  finally
    Doc.Free;
  end;
end;

type
  { Project > Options' compiler, hints and linker controls, and the values of each build configuration (0 the
    project's own): the configuration chosen above the pages shows its values, the one left keeps what was typed }
  TProjectOptionsState = class(TComponent)
  public
    Configs: TComboBox;
    Names: TArray<string>;
    Values, Initial: TArray<TProjectDetails>;
    Shown: Integer;
    Defines, Messages: TSCEdit;
    Level: TComboBox;
    DebugInfo, Assertions, RangeBox, OverflowBox, IOBox, StackBox, HintsBox, WarningsBox, MapBox, StripBox: TSCCheckBox;
    StackSize: TSpinEdit;
    procedure Fill(const ADetails: TProjectDetails);
    function Harvest: TProjectDetails;
    procedure ConfigChange(Sender: TObject);
  end;

procedure TProjectOptionsState.Fill(const ADetails: TProjectDetails);
begin
  Defines.Text := ADetails.Defines;
  Level.ItemIndex := ADetails.Optimization;
  DebugInfo.Checked := ADetails.DebugInfo;
  Assertions.Checked := ADetails.Assertions;
  RangeBox.Checked := ADetails.RangeChecks;
  OverflowBox.Checked := ADetails.OverflowChecks;
  IOBox.Checked := ADetails.IOChecks;
  StackBox.Checked := ADetails.StackChecks;
  HintsBox.Checked := not ADetails.HideHints;
  WarningsBox.Checked := not ADetails.HideWarnings;
  Messages.Text := ADetails.DisabledMessages;
  MapBox.Checked := ADetails.MapFile;
  StripBox.Checked := ADetails.StripSymbols;
  StackSize.Value := ADetails.StackSize div 1024;
end;

function TProjectOptionsState.Harvest: TProjectDetails;
begin
  Result.Defines := Trim(Defines.Text);
  Result.Optimization := Max(0, Level.ItemIndex);
  Result.DebugInfo := DebugInfo.Checked;
  Result.Assertions := Assertions.Checked;
  Result.RangeChecks := RangeBox.Checked;
  Result.OverflowChecks := OverflowBox.Checked;
  Result.IOChecks := IOBox.Checked;
  Result.StackChecks := StackBox.Checked;
  Result.HideHints := not HintsBox.Checked;
  Result.HideWarnings := not WarningsBox.Checked;
  Result.DisabledMessages := Trim(Messages.Text);
  Result.MapFile := MapBox.Checked;
  Result.StripSymbols := StripBox.Checked;
  Result.StackSize := Round(StackSize.Value) * 1024;
end;

procedure TProjectOptionsState.ConfigChange(Sender: TObject);
begin
  if (Configs.ItemIndex < 0) or (Configs.ItemIndex = Shown) then
    Exit;
  Values[Shown] := Harvest;
  Shown := Configs.ItemIndex;
  Fill(Values[Shown]);
end;

{ the same values (a configuration written only when it is there already or was changed) }
function SameDetails(const A, B: TProjectDetails): Boolean;
begin
  Result := (A.Defines = B.Defines) and (A.DebugInfo = B.DebugInfo) and (A.Optimization = B.Optimization) and
    (A.RangeChecks = B.RangeChecks) and (A.OverflowChecks = B.OverflowChecks) and (A.IOChecks = B.IOChecks) and
    (A.StackChecks = B.StackChecks) and (A.Assertions = B.Assertions) and (A.HideHints = B.HideHints) and
    (A.HideWarnings = B.HideWarnings) and (A.DisabledMessages = B.DisabledMessages) and (A.MapFile = B.MapFile) and
    (A.StripSymbols = B.StripSymbols) and (A.StackSize = B.StackSize);
end;

function TIdeShell.ReadProjectDetails(const AFolder: string; const AConfig: string): TProjectDetails;
begin
  Result := Default(TProjectDetails);
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  var Root := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Root = nil then
    Exit;
  try
    { a configuration's keys over the project's: the lookups go to it first }
    var Config: TJsonObject := nil;
    if (AConfig <> '') and Root.Contains('configurations') and Root.O['configurations'].Contains(AConfig) then
      Config := Root.O['configurations'].O[AConfig];
    var Has := function(const AName: string): Boolean
      begin
        Result := (Assigned(Config) and Config.Contains(AName)) or Root.Contains(AName);
      end;
    var Doc := function(const AName: string): TJsonObject
      begin
        Result := if Assigned(Config) and Config.Contains(AName) then Config else Root;
      end;
    var Flag := function(const AName: string): Boolean
      begin
        Result := Has(AName) and Doc(AName).B[AName];
      end;
    { the defines: the project's, or only the configuration's own (they are added to the project's) }
    var DefinesFrom: TJsonObject := if AConfig = '' then Root else Config;
    if Assigned(DefinesFrom) and DefinesFrom.Contains('defines') then
    begin
      var Items := DefinesFrom.A['defines'];
      for var Index := 0 to Items.Count - 1 do
        Result.Defines := Result.Defines + (if Index > 0 then ';' else '') + Items.S[Index];
    end;
    Result.DebugInfo := Flag('debugInfo');
    Result.Optimization := if Has('optimization') then EnsureRange(Doc('optimization').I['optimization'], 0, 4)
      else if Flag('optimize') then 2 else 0;
    Result.RangeChecks := Flag('rangeChecks');
    Result.OverflowChecks := Flag('overflowChecks');
    Result.IOChecks := Flag('ioChecks');
    Result.StackChecks := Flag('stackChecks');
    Result.Assertions := Flag('assertions');
    Result.HideHints := Flag('hideHints');
    Result.HideWarnings := Flag('hideWarnings');
    if Has('disabledMessages') then
    begin
      var Items := Doc('disabledMessages').A['disabledMessages'];
      for var Index := 0 to Items.Count - 1 do
        Result.DisabledMessages := Result.DisabledMessages + (if Index > 0 then ';' else '') + Items.S[Index];
    end;
    Result.MapFile := Flag('mapFile');
    Result.StripSymbols := Flag('stripSymbols');
    Result.StackSize := if Has('stackSize') then Max(0, Doc('stackSize').I['stackSize']) else 0;
  finally
    Root.Free;
  end;
end;

function TIdeShell.ProjectConfigurations(const AFolder: string): TArray<string>;
begin
  Result := nil;
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  var Root := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Root = nil then
    Exit;
  try
    if Root.Contains('configurations') then
      for var Index := 0 to Root.O['configurations'].Count - 1 do
        Result := Result + [Root.O['configurations'].Names[Index]];
  finally
    Root.Free;
  end;
end;

function TIdeShell.ActiveConfiguration(const AFolder: string): string;
begin
  Result := ReadProjectSetting(AFolder, 'configuration');
end;

procedure TIdeShell.SetActiveConfiguration(const AFolder, AName: string);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  { Delphi's two, made from the project's own: Debug (no optimization, debug information, assertions, DEBUG) and
    Release (optimized, RELEASE) }
  if Length(ProjectConfigurations(AFolder)) = 0 then
  begin
    var Base := ReadProjectDetails(AFolder);
    var Debug := Base;
    Debug.Defines := 'DEBUG';
    Debug.Optimization := 0;
    Debug.DebugInfo := True;
    Debug.Assertions := True;
    WriteProjectDetails(AFolder, Debug, 'Debug');
    var Release := Base;
    Release.Defines := 'RELEASE';
    Release.Optimization := 2;
    Release.DebugInfo := False;
    Release.Assertions := False;
    WriteProjectDetails(AFolder, Release, 'Release');
  end;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    Doc.S['configuration'] := AName;
    TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
  Log(SRes(@SLogConfiguration, [AName]));
  UpdateConfigurationMenu;
end;

procedure TIdeShell.UpdateConfigurationMenu;
begin
  var Active := if FFolder <> '' then ActiveConfiguration(FFolder) else '';
  for var Index := 0 to Menu.Items.Count - 1 do
    for var ItemIndex := 0 to Menu.Items[Index].Items.Count - 1 do
    begin
      var Item := Menu.Items[Index].Items[ItemIndex];
      if PlainCaption(Item.Caption) = PlainCaption(SRes(@SCmdProjectConfiguration)) then
        for var SubIndex := 0 to Item.Items.Count - 1 do
          Item.Items[SubIndex].Checked := SameText(PlainCaption(Item.Items[SubIndex].Caption), Active);
    end;
end;

procedure TIdeShell.WriteProjectDetails(const AFolder: string; const ADetails: TProjectDetails; const AConfig: string);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(AFolder) + 'lumi.json';
  var Root: TJsonObject := nil;
  if FileExists(ProjectFile) then
    Root := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Root = nil then
    Root := TJsonObject.Create;
  try
    var Doc := if AConfig = '' then Root else Root.O['configurations'].O[AConfig];
    var Explicit := AConfig <> '';
    { the project's: false and 0 are the defaults, left out; a configuration's: every key (its false is meant) }
    var SetFlag := procedure(const AName: string; AValue: Boolean)
      begin
        if AValue or Explicit then
          Doc.B[AName] := AValue
        else if Doc.Contains(AName) then
          Doc.Remove(AName);
      end;
    var SetNumber := procedure(const AName: string; AValue: Integer)
      begin
        if (AValue > 0) or Explicit then
          Doc.I[AName] := AValue
        else if Doc.Contains(AName) then
          Doc.Remove(AName);
      end;
    var SetList := procedure(const AName, AText: string)
      begin
        var Items := AText.Split([';', ',', ' '], TStringSplitOptions.ExcludeEmpty);
        if (Length(Items) = 0) and not Explicit then
        begin
          if Doc.Contains(AName) then
            Doc.Remove(AName);
          Exit;
        end;
        var List := Doc.A[AName];
        List.Clear;
        for var Item in Items do
          List.Add(Trim(Item));
      end;
    SetList('defines', ADetails.Defines);
    SetFlag('debugInfo', ADetails.DebugInfo);
    SetNumber('optimization', ADetails.Optimization);
    { the old switch (-O2) follows: lumi build reads "optimization" first }
    SetFlag('optimize', ADetails.Optimization > 0);
    SetFlag('rangeChecks', ADetails.RangeChecks);
    SetFlag('overflowChecks', ADetails.OverflowChecks);
    SetFlag('ioChecks', ADetails.IOChecks);
    SetFlag('stackChecks', ADetails.StackChecks);
    SetFlag('assertions', ADetails.Assertions);
    SetFlag('hideHints', ADetails.HideHints);
    SetFlag('hideWarnings', ADetails.HideWarnings);
    SetList('disabledMessages', ADetails.DisabledMessages);
    SetFlag('mapFile', ADetails.MapFile);
    SetFlag('stripSymbols', ADetails.StripSymbols);
    SetNumber('stackSize', ADetails.StackSize);
    TFile.WriteAllText(ProjectFile, Root.ToJSON(False), TEncoding.UTF8);
  finally
    Root.Free;
  end;
end;

procedure TIdeShell.ProjectOptionsDialogFor(const AFolder, ACaption: string; APage: Integer);
begin
  { the defaults have no main file: a new project's is its own }
  var Defaults := SameText(ExcludeTrailingPathDelimiter(AFolder), ExcludeTrailingPathDelimiter(DefaultProjectFolder));
  var Dialog := ModalDialog(ACaption, 700, 460);
  try
    { Delphi's Project Options: the pages in a tree on the left }
    var Holder := TOptionsPages.Create(Dialog);
    DialogButtons(Dialog);
    Holder.Tree := TTreeView.Create(Dialog);
    Holder.Tree.Parent := Dialog;
    Holder.Tree.Align := alLeft;
    Holder.Tree.Width := 170;
    var Titles := [SRes(@SProjectPageGeneral), SRes(@SProjectPageCompiler), SRes(@SProjectPageHints),
      SRes(@SProjectPageLinker), SRes(@SProjectPageRun)];
    for var Index := 0 to High(Titles) do
    begin
      var Node := TTreeNode(Holder.Tree.RootNodes.Add);
      Node.Text := Titles[Index];
      Node.Hint := IntToStr(Index);
      var Page := TSCPanel.Create(Dialog);
      Page.Parent := Dialog;
      Page.Align := alClient;
      Page.Visible := Index = 0;
      Holder.Pages := Holder.Pages + [Page];
    end;
    { the build configuration whose values the compiler, hints and linker pages show (Delphi's Target) }
    var State := TProjectOptionsState.Create(Dialog);
    var ConfigBar := TSCPanel.Create(Dialog);
    ConfigBar.Parent := Dialog;
    ConfigBar.Align := alTop;
    ConfigBar.Height := 44;
    var ConfigLabel := TSCLabel.Create(Dialog);
    ConfigLabel.Parent := ConfigBar;
    ConfigLabel.Caption := SRes(@SProjectConfiguration);
    ConfigLabel.SetBounds(16, 14, 100, 20);
    State.Configs := TComboBox.Create(Dialog);
    State.Configs.Parent := ConfigBar;
    State.Configs.SetBounds(120, 9, 240, 28);
    State.Names := [''] + ProjectConfigurations(AFolder);
    if Length(State.Names) = 1 then
      State.Names := State.Names + ['Debug', 'Release'];
    for var Name in State.Names do
    begin
      State.Configs.Items.Add(if Name = '' then SRes(@SProjectConfigurationBase) else Name);
      State.Values := State.Values + [ReadProjectDetails(AFolder, Name)];
    end;
    State.Initial := Copy(State.Values);
    var Details := State.Values[0];
    var LabelOn := procedure(APage: TSCPanel; const ACaption: string; ATop: Integer)
      begin
        var Caption := TSCLabel.Create(Dialog);
        Caption.Parent := APage;
        Caption.Caption := ACaption;
        Caption.SetBounds(16, ATop, 460, 20);
      end;
    var BoxOn := function(APage: TSCPanel; const ACaption: string; AChecked: Boolean; ALeft, ATop: Integer): TSCCheckBox
      begin
        Result := TSCCheckBox.Create(Dialog);
        Result.Parent := APage;
        Result.Caption := ACaption;
        Result.Checked := AChecked;
        Result.SetBounds(ALeft, ATop, 440, 24);
      end;
    { General: the main file, the unit folders, the unit scopes }
    var Captions := [SRes(@SProjectMain), SRes(@SProjectPaths), SRes(@SProjectScopes)];
    var Values := [ReadProjectSetting(AFolder, 'main'), ReadProjectSetting(AFolder, 'paths'),
      ReadProjectSetting(AFolder, 'unitScopes')];
    var Edits: TArray<TSCEdit> := nil;
    for var Index := 0 to High(Captions) do
    begin
      LabelOn(Holder.Pages[0], Captions[Index], 12 + Index * 58);
      var Edit := TSCEdit.Create(Dialog);
      Edit.Parent := Holder.Pages[0];
      Edit.Text := Values[Index];
      Edit.SetBounds(16, 34 + Index * 58, 460, 28);
      Edits := Edits + [Edit];
    end;
    Edits[0].Enabled := not Defaults;
    { Compiler: the defines, the optimization level, debug information, the run-time checks, assertions }
    LabelOn(Holder.Pages[1], SRes(@SProjectDefines), 12);
    var Defines := TSCEdit.Create(Dialog);
    Defines.Parent := Holder.Pages[1];
    Defines.Text := Details.Defines;
    Defines.SetBounds(16, 34, 460, 28);
    LabelOn(Holder.Pages[1], SRes(@SProjectOptimizationLevel), 74);
    var Level := TComboBox.Create(Dialog);
    Level.Parent := Holder.Pages[1];
    Level.SetBounds(16, 96, 160, 28);
    Level.Items.Add(SRes(@SProjectOptimizationOff));
    for var Number := 1 to 4 do
      Level.Items.Add(IntToStr(Number));
    Level.ItemIndex := Details.Optimization;
    var DebugInfo := BoxOn(Holder.Pages[1], SRes(@SProjectDebugInfo), Details.DebugInfo, 16, 136);
    var Assertions := BoxOn(Holder.Pages[1], SRes(@SProjectAssertions), Details.Assertions, 16, 164);
    LabelOn(Holder.Pages[1], SRes(@SProjectRuntimeChecks), 200);
    var RangeBox := BoxOn(Holder.Pages[1], SRes(@SProjectRangeChecks), Details.RangeChecks, 28, 224);
    var OverflowBox := BoxOn(Holder.Pages[1], SRes(@SProjectOverflowChecks), Details.OverflowChecks, 28, 252);
    var IOBox := BoxOn(Holder.Pages[1], SRes(@SProjectIOChecks), Details.IOChecks, 28, 280);
    var StackBox := BoxOn(Holder.Pages[1], SRes(@SProjectStackChecks), Details.StackChecks, 28, 308);
    { Hints and Warnings }
    var HintsBox := BoxOn(Holder.Pages[2], SRes(@SProjectShowHints), not Details.HideHints, 16, 12);
    var WarningsBox := BoxOn(Holder.Pages[2], SRes(@SProjectShowWarnings), not Details.HideWarnings, 16, 40);
    LabelOn(Holder.Pages[2], SRes(@SProjectDisabledMessages), 80);
    var MessagesBox := TSCEdit.Create(Dialog);
    MessagesBox.Parent := Holder.Pages[2];
    MessagesBox.Text := Details.DisabledMessages;
    MessagesBox.SetBounds(16, 102, 460, 28);
    { Linking }
    var MapBox := BoxOn(Holder.Pages[3], SRes(@SProjectMapFile), Details.MapFile, 16, 12);
    var StripBox := BoxOn(Holder.Pages[3], SRes(@SProjectStripSymbols), Details.StripSymbols, 16, 40);
    LabelOn(Holder.Pages[3], SRes(@SProjectStackSize), 80);
    var StackSizeBox := TSpinEdit.Create(Dialog);
    StackSizeBox.Parent := Holder.Pages[3];
    StackSizeBox.Min := 0;
    StackSizeBox.Max := 1048576;
    StackSizeBox.Value := Details.StackSize div 1024;
    StackSizeBox.SetBounds(16, 102, 160, 28);
    { Run }
    var LeakBox := BoxOn(Holder.Pages[4], SRes(@SProjectLeakReport), LeakReportWanted(AFolder), 16, 12);
    State.Defines := Defines;
    State.Messages := MessagesBox;
    State.Level := Level;
    State.DebugInfo := DebugInfo;
    State.Assertions := Assertions;
    State.RangeBox := RangeBox;
    State.OverflowBox := OverflowBox;
    State.IOBox := IOBox;
    State.StackBox := StackBox;
    State.HintsBox := HintsBox;
    State.WarningsBox := WarningsBox;
    State.MapBox := MapBox;
    State.StripBox := StripBox;
    State.StackSize := StackSizeBox;
    { the active configuration's values first (Delphi's) }
    var ActiveName := ActiveConfiguration(AFolder);
    State.Shown := 0;
    for var Index := 1 to High(State.Names) do
      if SameText(State.Names[Index], ActiveName) then
        State.Shown := Index;
    State.Configs.ItemIndex := State.Shown;
    State.Fill(State.Values[State.Shown]);
    State.Configs.OnChange := State.ConfigChange;
    Holder.Tree.OnSelectionChange := Holder.TreeSelected;
    if (APage > 0) and (APage < Holder.Tree.RootNodes.Count) then
    begin
      Holder.Tree.SelectNode(TTreeNode(Holder.Tree.RootNodes[APage]));
      Holder.TreeSelected(nil);
    end;
    Dialog.ActiveControl := if Defaults then Edits[1] else Edits[0];
    if Dialog.ShowModal = mrOk then
    begin
      WriteProjectSettings(AFolder, Edits[0].Text, Edits[1].Text, Edits[2].Text);
      WriteLeakReportWanted(AFolder, LeakBox.Checked);
      State.Values[State.Shown] := State.Harvest;
      WriteProjectDetails(AFolder, State.Values[0]);
      { a configuration: written when the project has it or its values were changed }
      var Existing := ProjectConfigurations(AFolder);
      for var Index := 1 to High(State.Names) do
      begin
        var Listed := False;
        for var Name in Existing do
          if SameText(Name, State.Names[Index]) then
            Listed := True;
        if Listed or not SameDetails(State.Values[Index], State.Initial[Index]) then
          WriteProjectDetails(AFolder, State.Values[Index], State.Names[Index]);
      end;
    end;
  finally
    Dialog.Free;
  end;
end;

{ AText without the methods of AFormClass named in AHandlers whose body has nothing between begin and
  end; ARemoved the ones taken out }
function WithoutEmptyHandlers(const AText, AFormClass: string; const AHandlers: TArray<string>;
  out ARemoved: TArray<string>): string;
begin
  ARemoved := nil;
  var Lines := TStringList.Create;
  try
    Lines.Text := AText;
    for var Handler in AHandlers do
    begin
      var Head := LowerCase('procedure ' + AFormClass + '.' + Handler + '(');
      var BodyAt := -1;
      for var Index := 0 to Lines.Count - 1 do
        if LowerCase(Trim(Lines[Index])).StartsWith(Head) then
          BodyAt := Index;
      { procedure ...; begin; (blank lines); end; }
      if (BodyAt < 0) or (BodyAt + 2 >= Lines.Count) or not SameText(Trim(Lines[BodyAt + 1]), 'begin') then
        Continue;
      var EndAt := BodyAt + 2;
      while (EndAt < Lines.Count) and (Trim(Lines[EndAt]) = '') do
        Inc(EndAt);
      if (EndAt >= Lines.Count) or not SameText(Trim(Lines[EndAt]), 'end;') then
        Continue;
      { the blank line after it goes too }
      if (EndAt + 1 < Lines.Count) and (Trim(Lines[EndAt + 1]) = '') then
        Inc(EndAt);
      for var Index := EndAt downto BodyAt do
        Lines.Delete(Index);
      { the declaration in the class }
      var Declaration := LowerCase('procedure ' + Handler + '(');
      for var Index := 0 to Lines.Count - 1 do
        if LowerCase(Trim(Lines[Index])).StartsWith(Declaration) then
        begin
          Lines.Delete(Index);
          Break;
        end;
      ARemoved := ARemoved + [Handler];
    end;
    Result := if Length(ARemoved) = 0 then AText else Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TIdeShell.RemoveEmptyHandlers(AEditor: TSCCodeEditor; const AUnitFile: string);
begin
  for var Open in Designs do
  begin
    if not SameText(ChangeFileExt(Open.FileName, '.pas'), AUnitFile) then
      Continue;
    var Events := Open.Designed.Events;
    var Handlers: TArray<string> := nil;
    for var Index := 0 to Events.Count - 1 do
      Handlers := Handlers + [Events.ValueFromIndex[Index]];
    var Removed: TArray<string>;
    var Text := WithoutEmptyHandlers(AEditor.Text, Open.Designed.FormClassName, Handlers, Removed);
    if Length(Removed) = 0 then
      Exit;
    ReplaceEditorText(AEditor, Text);
    for var Handler in Removed do
      for var Index := Events.Count - 1 downto 0 do
        if SameText(Events.ValueFromIndex[Index], Handler) then
          Events.Delete(Index);
    Open.Modified := True;
    SaveDesign(Open);
    Exit;
  end;
end;

function TIdeShell.EditorForFile(const AFileName: string): TSCCodeEditor;
begin
  Result := nil;
  for var Index := 0 to Tabs.PageCount - 1 do
    if SameText(Tabs.Pages[Index].Hint, AFileName) and (Tabs.Pages[Index].ControlCount > 0) and
      (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      Exit(TSCCodeEditor(Tabs.Pages[Index].Controls[0]));
end;

procedure TIdeShell.SetUnitText(const AUnitFile, AText: string; AToDisk: Boolean);
begin
  var Editor := EditorForFile(AUnitFile);
  if Assigned(Editor) then
  begin
    ReplaceEditorText(Editor, AText);
  end;
  if AToDisk or (Editor = nil) then
    TFile.WriteAllText(AUnitFile, AText, TEncoding.UTF8);
end;

{ an undo step: the form text, then (when the unit changed too) #0 unit before #0 unit after }
procedure TIdeShell.AddUnitUndoStep(ADesign: TDesign; const AFormBefore, AUnitBefore, AUnitAfter: string);
begin
  if (ADesign = nil) or (ADesign.UndoTexts = nil) then
    Exit;
  ADesign.UndoTexts.Add(AFormBefore + #0 + AUnitBefore + #0 + AUnitAfter);
  if ADesign.UndoTexts.Count > 100 then
    ADesign.UndoTexts.Delete(0);
  ADesign.RedoTexts.Clear;
  ADesign.SavedText := ADesign.Designer.Save;
end;

function TIdeShell.UnitText(const AUnitFile: string): string;
begin
  var Editor := EditorForFile(AUnitFile);
  if Assigned(Editor) then
    Result := Editor.Text
  else if FileExists(AUnitFile) then
    Result := TFile.ReadAllText(AUnitFile, TEncoding.UTF8)
  else
    Result := '';
end;

function TIdeShell.HandlerMethods(ADesign: TDesign; const AParams: string): TArray<string>;
begin
  Result := nil;
  { the parameters compared without spaces or case: '(Sender:TObject)' }
  var Wanted := LowerCase(AParams.Replace(' ', '') + ';');
  var Head := LowerCase('procedure ' + ADesign.Designed.FormClassName + '.');
  for var Line in UnitText(ChangeFileExt(ADesign.FileName, '.pas')).Split([#10]) do
  begin
    var Trimmed := Trim(Line);
    if not LowerCase(Trimmed).StartsWith(Head) then
      Continue;
    var Rest := Copy(Trimmed, Length(Head) + 1, MaxInt);
    var Open := Pos('(', Rest);
    if (Open > 1) and ((AParams = '') or (LowerCase(Copy(Rest, Open, MaxInt).Replace(' ', '')) = Wanted)) then
      Result := Result + [Copy(Rest, 1, Open - 1)];
  end;
end;

function TIdeShell.RenameEventHandler(ADesign: TDesign; const AKey, ANewName: string): Boolean;
begin
  Result := False;
  var Events := ADesign.Designed.Events;
  var OldName := Events.Values[AKey];
  if (OldName = '') or SameText(OldName, ANewName) then
    Exit;
  { another event uses it too, or the new name is taken: no rename }
  for var Index := 0 to Events.Count - 1 do
    if (Events.Names[Index] <> AKey) and SameText(Events.ValueFromIndex[Index], OldName) then
      Exit;
  var Methods := HandlerMethods(ADesign);
  var HasOld := False;
  for var Name in Methods do
  begin
    if SameText(Name, ANewName) then
      Exit;
    HasOld := HasOld or SameText(Name, OldName);
  end;
  if not HasOld then
    Exit;
  { one undo step with the form (as making a handler): the form and the unit before }
  var FormBefore := ADesign.Designer.Save;
  var UnitBefore := UnitText(ChangeFileExt(ADesign.FileName, '.pas'));
  var UnitFile := ChangeFileExt(ADesign.FileName, '.pas');
  var FormClass := ADesign.Designed.FormClassName;
  var Lines := TStringList.Create;
  try
    Lines.Text := UnitText(UnitFile);
    for var Index := 0 to Lines.Count - 1 do
    begin
      var Trimmed := LowerCase(Trim(Lines[Index]));
      var Indent := Copy(Lines[Index], 1, Length(Lines[Index]) - Length(TrimLeft(Lines[Index])));
      if Trimmed.StartsWith(LowerCase('procedure ' + OldName + '(')) then
        Lines[Index] := Indent + 'procedure ' + ANewName + Copy(TrimLeft(Lines[Index]), Length('procedure ' + OldName) + 1, MaxInt)
      else if Trimmed.StartsWith(LowerCase('procedure ' + FormClass + '.' + OldName + '(')) then
        Lines[Index] := Indent + 'procedure ' + FormClass + '.' + ANewName +
          Copy(TrimLeft(Lines[Index]), Length('procedure ' + FormClass + '.' + OldName) + 1, MaxInt);
    end;
    var Editor := EditorForFile(UnitFile);
    if Assigned(Editor) then
    begin
      ReplaceEditorText(Editor, Lines.Text);
    end
    else
    begin
      Lines.WriteBOM := False;
      Lines.SaveToFile(UnitFile, TEncoding.UTF8);
    end;
  finally
    Lines.Free;
  end;
  Events.Values[AKey] := ANewName;
  ADesign.Modified := True;
  AddUnitUndoStep(ADesign, FormBefore, UnitBefore, UnitText(ChangeFileExt(ADesign.FileName, '.pas')));
  Result := True;
end;

function TIdeShell.ShowBookmarks: Integer;
begin
  Result := RefreshBookmarks;
  ShowBottomPanel('bookmarks');
end;

function TIdeShell.RefreshBookmarks: Integer;
begin
  BookmarkAt := nil;
  BookmarkNumbers := nil;
  Bookmarks.Items.Clear;
  for var PageIndex := 0 to Tabs.PageCount - 1 do
  begin
    var Page := Tabs.Pages[PageIndex];
    if (Page.ControlCount = 0) or not (Page.Controls[0] is TSCCodeEditor) then
      Continue;
    var Editor := TSCCodeEditor(Page.Controls[0]);
    for var Number := 0 to 9 do
    begin
      var Position: TTextEditorTextPosition;
      if not Editor.GetBookmark(Number, Position) then
        Continue;
      var Mark := Default(TDiagnostic);
      Mark.FileName := Page.Hint;
      Mark.Line := Position.Line + 1;
      Mark.Column := Position.Char + 1;
      BookmarkAt := BookmarkAt + [Mark];
      BookmarkNumbers := BookmarkNumbers + [Number];
      var LineText := if Position.Line < Editor.Lines.Count then Trim(Editor.Lines[Position.Line]) else '';
      Bookmarks.Items.Add(Format('%d  %s(%d): %s', [Number, ExtractFileName(Page.Hint), Position.Line + 1, LineText]));
    end;
  end;
  Result := Length(BookmarkAt);
end;

procedure TIdeShell.BookmarkDblClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(BookmarkAt)) then
    Exit;
  var Editor := OpenFile(BookmarkAt[AIndex].FileName);
  if Editor = nil then
    Exit;
  Editor.TextPosition := GetPosition(BookmarkAt[AIndex].Column - 1, BookmarkAt[AIndex].Line - 1);
  Editor.SetFocus;
end;

function TIdeShell.ProjectInformation: TArray<string>;
begin
  var Units := SearchFiles('*.pas;*.dpr', FFolder);
  var LineCount := 0;
  for var FileName in Units do
    Inc(LineCount, Length(UnitText(FileName).Split([#10])));
  var State := if LastOutput = '' then '-' else if LastBuildOk then SRes(@SInfoSucceeded) else SRes(@SInfoFailed);
  var Size := '-';
  if (LastOutput <> '') and FileExists(LastOutput) then
    Size := FormatFloat('#,##0', TFile.GetSize(LastOutput)) + ' bytes';
  Result := [SRes(@SInfoUnits) + '=' + IntToStr(Length(Units)), SRes(@SInfoLines) + '=' + FormatFloat('#,##0', LineCount),
    SRes(@SInfoState) + '=' + State, SRes(@SInfoFileSize) + '=' + Size,
    SRes(@SInfoOutput) + '=' + (if LastOutput = '' then '-' else LastOutput)];
end;

procedure TIdeShell.ProjectInformationDialog;
begin
  if FFolder = '' then
    Exit;
  var Lines := ProjectInformation;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdProjectInformation)) + ' - ' +
    ExtractFileName(ExcludeTrailingPathDelimiter(FFolder)), 520, 80 + Length(Lines) * 26);
  try
    for var Index := 0 to High(Lines) do
    begin
      var At := Pos('=', Lines[Index]);
      var Name := TSCLabel.Create(Dialog);
      Name.Parent := Dialog;
      Name.Caption := Copy(Lines[Index], 1, At - 1);
      Name.SetBounds(16, 16 + Index * 26, 140, 20);
      var Value := TSCLabel.Create(Dialog);
      Value.Parent := Dialog;
      Value.Caption := Copy(Lines[Index], At + 1, MaxInt);
      Value.SetBounds(160, 16 + Index * 26, 340, 20);
    end;
    DialogButtons(Dialog);
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.HighlightFocusedPanel;
begin
  { the panel holding the focused control (the IDE's own focus: its controls have no windows - Win32's focus is
    the IDE's window) }
  var Focused := UI.Controls.TWinControl(Self).FocusedControl;
  for var Host in [LeftDock, RightDock, BottomDock] do
    for var Index := 0 to Host.Docking.PanelCount - 1 do
    begin
      var Panel := Host.Docking.Panels[Index];
      var Has := False;
      if Panel.Visible then
      begin
        var Inside := Focused;
        while Assigned(Inside) and not Has do
        begin
          Has := Inside = UI.Controls.TControl(Panel);
          Inside := Inside.Parent;
        end;
      end;
      Panel.ActiveCaption := Has;
    end;
end;

function TIdeShell.HostOfPanel(const AId: string): TDockHost;
begin
  for var Host in [LeftDock, RightDock, BottomDock] do
    for var Index := 0 to Host.Docking.PanelCount - 1 do
      if Host.Docking.Panels[Index].PanelId = AId then
        Exit(Host);
  Result := nil;
end;

procedure TIdeShell.MoveDockPanel(const AId: string; ATarget: TDockHost);
begin
  var Source := HostOfPanel(AId);
  if (Source = nil) or (Source = ATarget) then
    Exit;
  { a shown panel there to sit beside }
  var Beside := '';
  for var Index := 0 to ATarget.Docking.PanelCount - 1 do
  begin
    var Other := ATarget.Docking.Panels[Index].PanelId;
    if not ATarget.Docking.IsHidden(Other) and not ATarget.Docking.IsFloating(Other) then
    begin
      Beside := Other;
      Break;
    end;
  end;
  Source.Docking.MovePanelTo(AId, ATarget.Docking);
  if Beside <> '' then
    ATarget.Docking.DockPanel(Beside, daCenter, AId)
  else
    ATarget.Docking.AddFirstPanel(AId);
  ATarget.Docking.ShowPanel(AId);
end;

type
  { a caption menu item: what it does to its panel }
  TCaptionMenuHolder = class(TComponent)
  public
    Shell: TIdeShell;
    PanelId: string;
    Target: TDockHost;
    Kind: Integer;   { 0 dock to Target, 1 float, 2 auto hide, 3 close }
    At: TPoint;
    procedure Click(Sender: TObject);
  end;

procedure TCaptionMenuHolder.Click(Sender: TObject);
begin
  var Host := Shell.HostOfPanel(PanelId);
  if Host = nil then
    Exit;
  case Kind of
    0: Shell.MoveDockPanel(PanelId, Target);
    1: Host.Docking.FloatPanel(PanelId, Rect(At.X, At.Y, At.X + 320, At.Y + 420));
    2: Host.Docking.AutoHide(PanelId);
    3: Host.Docking.UndockPanel(PanelId);
  end;
end;

procedure TIdeShell.PanelCaptionMenu(ASender: TDockPanel; const AScreenPos: TPoint);
begin
  ShowPanelMenu(ASender, AScreenPos);
end;

procedure TIdeShell.PanelContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  if not (Sender is TDockPanel) then
    Exit;
  var At := Mouse.CursorPos;
  { from the keyboard (menu key, Shift+F10): at the panel's corner }
  if (MousePos.X = -1) and (MousePos.Y = -1) then
    At := TDockPanel(Sender).ClientToScreen(Point(8, 8));
  ShowPanelMenu(TDockPanel(Sender), At);
  Handled := True;
end;

procedure TIdeShell.SetPanelMenu(const AId: string; const ABuild: TPanelMenuBuild);
begin
  for var Index := 0 to High(PanelMenuIds) do
    if PanelMenuIds[Index] = AId then
    begin
      PanelMenuBuilds[Index] := ABuild;
      Exit;
    end;
  PanelMenuIds := PanelMenuIds + [AId];
  PanelMenuBuilds := PanelMenuBuilds + [ABuild];
end;

{ a watch's or local's line, 'name = value': its name, its value }
function WatchLineName(const ALine: string): string;
begin
  var At := Pos(' = ', ALine);
  Result := if At > 0 then Copy(ALine, 1, At - 1) else ALine;
end;

function WatchLineValue(const ALine: string): string;
begin
  var At := Pos(' = ', ALine);
  Result := if At > 0 then Copy(ALine, At + 3, MaxInt) else '';
end;

procedure TIdeShell.SetListPanelMenu(const AId: string; AList: TListBox; AOpen: TListBoxItemEvent; AClear: Boolean;
  const ACommands: TArray<string>);
begin
  var List := AList;
  var Open := AOpen;
  var CanClear := AClear;
  var Commands := ACommands;
  SetPanelMenu(AId, procedure(APopup: TSCPopupMenu)
    begin
      if Length(Commands) > 0 then
      begin
        AddCommandItems(APopup, Commands);
        APopup.AddSeparator;
      end;
      if Assigned(Open) then
      begin
        APopup.AddItem(SRes(@SMenuViewSource), procedure(ASender: TObject)
          begin
            if List.SelectedIndex >= 0 then
              Open(List, List.SelectedIndex);
          end).Enabled := List.SelectedIndex >= 0;
        APopup.AddSeparator;
      end;
      APopup.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject)
        begin
          if List.SelectedIndex >= 0 then
            UI.Clipboard.Clipboard.AsText := List.Items[List.SelectedIndex].Caption;
        end).Enabled := List.SelectedIndex >= 0;
      APopup.AddItem(SRes(@SMenuCopyAll), procedure(ASender: TObject)
        begin
          var Lines: TArray<string> := nil;
          for var Index := 0 to List.Items.Count - 1 do
            Lines := Lines + [List.Items[Index].Caption];
          UI.Clipboard.Clipboard.AsText := string.Join(sLineBreak, Lines);
        end).Enabled := List.Items.Count > 0;
      if CanClear then
      begin
        { Save Messages (d7studio's): the lines into a text file }
        APopup.AddItem(SRes(@SMenuSaveList), procedure(ASender: TObject)
          begin
            var SaveDialog := UI.Dialogs.TFileSaveDialog.Create(nil);
            try
              SaveDialog.DefaultExt := 'txt';
              SaveDialog.Filter := 'Text (*.txt)|*.txt';
              if not SaveDialog.Execute(Handle) then
                Exit;
              var Lines: TArray<string> := nil;
              for var Index := 0 to List.Items.Count - 1 do
                Lines := Lines + [List.Items[Index].Caption];
              TFile.WriteAllText(SaveDialog.FileName, string.Join(sLineBreak, Lines) + sLineBreak, TEncoding.UTF8);
            finally
              SaveDialog.Free;
            end;
          end).Enabled := List.Items.Count > 0;
        APopup.AddSeparator;
        APopup.AddItem(SRes(@SMenuClearList), procedure(ASender: TObject)
          begin
            List.Items.Clear;
          end).Enabled := List.Items.Count > 0;
      end;
    end);
end;

procedure TIdeShell.SetTreePanelMenu(const AId: string; ATree: TTreeView; AOpen: TTreeNodeEvent;
  const ACommands: TArray<string>);
begin
  var Tree := ATree;
  var Open := AOpen;
  var Commands := ACommands;
  SetPanelMenu(AId, procedure(APopup: TSCPopupMenu)
    begin
      var Node := Tree.SelectedNode;
      if Assigned(Open) then
        APopup.AddItem(SRes(@SMenuOpenItem), procedure(ASender: TObject)
          begin
            if Assigned(Tree.SelectedNode) then
              Open(Tree.SelectedNode);
          end).Enabled := Assigned(Node);
      APopup.AddItem(SRes(@SMenuCopyPath), procedure(ASender: TObject)
        begin
          if Assigned(Tree.SelectedNode) then
            UI.Clipboard.Clipboard.AsText := Tree.SelectedNode.Hint;
        end).Enabled := Assigned(Node) and (Node.Hint <> '');
      if Length(Commands) > 0 then
      begin
        APopup.AddSeparator;
        AddCommandItems(APopup, Commands);
      end;
    end);
end;

procedure TIdeShell.SetListPanelMenus;
begin
  SetTreePanelMenu('project', Tree, TreeNodeDblClick, ['project.group.add', 'project.group.activate', '-',
    'project.add', 'project.remove', '-', 'project.compileAll', 'project.buildAll', '-', 'project.compile',
    'project.build', 'project.syntaxCheck', '-', 'project.viewSource', 'project.options', '-', 'file.saveAll']);
  SetTreePanelMenu('files', FileTree, FileTreeDblClick, ['project.add']);
  { the file explorer's own items, then the tree's (open, copy path, add to the project) }
  var FilesMenu := PanelMenuBuilds[High(PanelMenuBuilds)];
  SetPanelMenu('files', procedure(APopup: TSCPopupMenu)
    begin
      var Path := FileNodePath(FileTree.SelectedNode);
      var Folder := if DirectoryExists(Path) then Path else if Path <> '' then ExtractFileDir(Path) else FFolder;
      FilesMenu(APopup);
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SFilesNewFile), procedure(ASender: TObject) begin FilesNew(False); end).Enabled := FFolder <> '';
      APopup.AddItem(SRes(@SFilesNewFolder), procedure(ASender: TObject) begin FilesNew(True); end).Enabled := FFolder <> '';
      APopup.AddItem(SRes(@SFilesRename), procedure(ASender: TObject) begin FilesRename; end).Enabled := Path <> '';
      APopup.AddItem(SRes(@SFilesDelete), procedure(ASender: TObject) begin FilesDelete; end).Enabled := Path <> '';
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SFilesExplorer), procedure(ASender: TObject)
        begin
          if FileExists(Path) then
            ShellExecuteW(0, 'open', 'explorer.exe', PWideChar(UnicodeString('/select,"' + Path + '"')), nil, SW_SHOWNORMAL)
          else if Folder <> '' then
            ShellExecuteW(0, 'open', PWideChar(UnicodeString(Folder)), nil, nil, SW_SHOWNORMAL);
        end).Enabled := Folder <> '';
      APopup.AddItem(SRes(@SFilesCommandPrompt), procedure(ASender: TObject)
        begin
          ShellExecuteW(0, 'open', 'cmd.exe', nil, PWideChar(UnicodeString(Folder)), SW_SHOWNORMAL);
        end).Enabled := Folder <> '';
      APopup.AddItem(SRes(@SFilesFindInFolder), procedure(ASender: TObject)
        begin
          FindInFilesFolder := Folder;
          FindInFilesDialog;
          FindInFilesFolder := '';
        end).Enabled := Folder <> '';
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SFilesLocate), procedure(ASender: TObject) begin FilesLocate; end).Enabled := Tabs.ActivePage <> nil;
      var Follow := APopup.AddItem(SRes(@SFilesFollow), procedure(ASender: TObject)
        begin
          Options.FilesFollow := not Options.FilesFollow;
          SaveOptions;
          if Options.FilesFollow then
            FilesLocate(True);
        end);
      Follow.Checked := Options.FilesFollow;
      APopup.AddSeparator;
      { a pinned folder's root: Unpin; otherwise Pin Folder... }
      var Selected := FileTree.SelectedNode;
      var PinnedRoot := Assigned(Selected) and (Selected.Parent = nil) and (FileTree.RootNodes.Count > 1) and
        (Selected <> FileTree.RootNodes[0]);
      if PinnedRoot then
      begin
        var Unpinned := Selected.Hint;
        APopup.AddItem(SRes(@SFilesUnpin), procedure(ASender: TObject) begin FilesUnpin(Unpinned); end);
      end
      else
        APopup.AddItem(SRes(@SFilesPin), procedure(ASender: TObject)
          begin
            var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
            try
              FolderDialog.Options := [fdoPickFolders];
              if FolderDialog.Execute(Handle) then
                FilesPin(FolderDialog.FileName);
            finally
              FolderDialog.Free;
            end;
          end);
      var ShowMenu := APopup.AddSubmenu(SRes(@SFilesShow));
      ShowMenu.AddItem(SRes(@SFilesSourceOnly), procedure(ASender: TObject)
        begin
          Options.FilesSourceOnly := not Options.FilesSourceOnly;
          SaveOptions;
          RefreshFileExplorer;
        end).Checked := Options.FilesSourceOnly;
      ShowMenu.AddItem(SRes(@SFilesBuildOutput), procedure(ASender: TObject)
        begin
          Options.FilesBuildOutput := not Options.FilesBuildOutput;
          SaveOptions;
          RefreshFileExplorer;
        end).Checked := Options.FilesBuildOutput;
      ShowMenu.AddItem(SRes(@SFilesHidden), procedure(ASender: TObject)
        begin
          Options.FilesHidden := not Options.FilesHidden;
          SaveOptions;
          RefreshFileExplorer;
        end).Checked := Options.FilesHidden;
    end);
  SetTreePanelMenu('dependencies', DependencyTree, FileTreeDblClick);
  SetTreePanelMenu('classes', ClassTree, ClassTreeDblClick);
  { the structure view (Delphi's Object TreeView on a form: the selection is the designer's) - its edit commands too }
  SetTreePanelMenu('structure', Structure, GoToStructureNode, ['refactor.rename', 'editor.findDeclaration',
    'editor.completeClass', '-', 'edit.cut', 'edit.copy', 'edit.paste', 'edit.delete', '-', 'edit.bringToFront',
    'edit.sendToBack']);
  { the Object Inspector (d7studio's InspPopup): Arrange > by Category / by Name, Revert to Inherited, Expand,
    Collapse (the selected row), Options }
  SetPanelMenu('inspector', procedure(APopup: TSCPopupMenu)
    begin
      { View > (d7studio's): a check per category (the inspector arranged by category has them), All, None }
      var Viewing := APopup.AddSubmenu(SRes(@SMenuViewCategories));
      var Categories := Inspector.CategoryNames;
      for var CategoryName in Categories do
      begin
        Viewing.AddItem((if Inspector.CategoryVisible(CategoryName) then #$2713 + ' ' else '    ') + CategoryName,
          ClickWith(CategoryName, procedure(AName: string)
            begin
              Inspector.SetCategoryVisible(AName, not Inspector.CategoryVisible(AName));
            end));
      end;
      if Length(Categories) > 0 then
        Viewing.AddSeparator;
      Viewing.AddItem(SRes(@SMenuShowAll), procedure(ASender: TObject)
        begin
          for var Each in Inspector.CategoryNames do
            Inspector.SetCategoryVisible(Each, True);
        end).Enabled := Length(Categories) > 0;
      Viewing.AddItem(SRes(@SMenuShowNone), procedure(ASender: TObject)
        begin
          for var Each in Inspector.CategoryNames do
            Inspector.SetCategoryVisible(Each, False);
        end).Enabled := Length(Categories) > 0;
      var Arrange := APopup.AddSubmenu(SRes(@SMenuArrange));
      Arrange.AddItem((if Inspector.SortByCategory then #$2713 + ' ' else '    ') + SRes(@SMenuByCategory),
        procedure(ASender: TObject) begin Inspector.SortByCategory := True; end);
      Arrange.AddItem((if Inspector.SortByCategory then '    ' else #$2713 + ' ') + SRes(@SMenuByName),
        procedure(ASender: TObject) begin Inspector.SortByCategory := False; end);
      APopup.AddSeparator;
      AddCommandItems(APopup, ['designer.revertToInherited']);
      var Row := Inspector.SelectedItem;
      APopup.AddItem(SRes(@SMenuExpand), procedure(ASender: TObject)
        begin
          if Assigned(Inspector.SelectedItem) then
            Inspector.ExpandItem(Inspector.SelectedItem);
        end).Enabled := Assigned(Row);
      APopup.AddItem(SRes(@SMenuCollapse), procedure(ASender: TObject)
        begin
          if Assigned(Inspector.SelectedItem) then
            Inspector.CollapseItem(Inspector.SelectedItem);
        end).Enabled := Assigned(Row);
      APopup.AddSeparator;
      AddCommandItems(APopup, ['tools.options']);
    end);
  SetListPanelMenu('errors', Errors, ErrorDblClick, True);
  { the error list's Quick Fix (d7studio's): to the error, then the fixes the caret has there }
  var ErrorsMenu := PanelMenuBuilds[High(PanelMenuBuilds)];
  SetPanelMenu('errors', procedure(APopup: TSCPopupMenu)
    begin
      APopup.AddItem(SRes(@SQuickFix), procedure(ASender: TObject)
        begin
          if Errors.SelectedIndex < 0 then
            Exit;
          GoToDiagnostic(Errors.SelectedIndex);
          ExecuteCommand('edit.quickFix');
        end).Enabled := Errors.SelectedIndex >= 0;
      ErrorsMenu(APopup);
      APopup.AddItem(SRes(@SClearAllMessages), procedure(ASender: TObject) begin ClearAllMessages; end);
    end);
  { Additional Message Info: copy the message, copy them all, clear }
  SetPanelMenu('messageInfo', procedure(APopup: TSCPopupMenu)
    begin
      APopup.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject)
        begin
          UI.Clipboard.Clipboard.AsText := MessageInfoText(True);
        end).Enabled := Assigned(MessageInfoTree) and Assigned(MessageInfoTree.SelectedNode);
      APopup.AddItem(SRes(@SMenuCopyAll), procedure(ASender: TObject)
        begin
          UI.Clipboard.Clipboard.AsText := MessageInfoText(False);
        end);
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuClearList), procedure(ASender: TObject)
        begin
          MessageInfoTree.RootNodes.Clear;
          MessageInfoTree.Invalidate;
        end);
    end);
  SetListPanelMenu('search', SearchResults, SearchResultDblClick, True);
  { Bookmarks (d7studio's BookmarkPopup): Go To, Delete, Delete All, Copy }
  SetPanelMenu('bookmarks', procedure(APopup: TSCPopupMenu)
    begin
      var At := Bookmarks.SelectedIndex;
      APopup.AddItem(SRes(@SMenuViewSource), procedure(ASender: TObject)
        begin
          BookmarkDblClick(Bookmarks, Bookmarks.SelectedIndex);
        end).Enabled := At >= 0;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuDeleteItem), procedure(ASender: TObject)
        begin
          var Index := Bookmarks.SelectedIndex;
          if (Index >= 0) and (Index <= High(BookmarkAt)) then
          begin
            var Editor := EditorForFile(BookmarkAt[Index].FileName);
            if Assigned(Editor) then
              Editor.DeleteBookmark(BookmarkAt[Index].Line - 1, BookmarkNumbers[Index]);
            RefreshBookmarks;
          end;
        end).Enabled := At >= 0;
      APopup.AddItem(SRes(@SMenuDeleteAll), procedure(ASender: TObject)
        begin
          for var Index := 0 to High(BookmarkAt) do
          begin
            var Editor := EditorForFile(BookmarkAt[Index].FileName);
            if Assigned(Editor) then
              Editor.DeleteBookmark(BookmarkAt[Index].Line - 1, BookmarkNumbers[Index]);
          end;
          RefreshBookmarks;
        end).Enabled := Length(BookmarkAt) > 0;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject)
        begin
          if Bookmarks.SelectedIndex >= 0 then
            UI.Clipboard.Clipboard.AsText := Bookmarks.Items[Bookmarks.SelectedIndex].Caption;
        end).Enabled := At >= 0;
    end);
  { Git changes (d7studio's GitChanges): Show Differences, Open, Copy Path, Commit, Refresh }
  SetPanelMenu('changes', procedure(APopup: TSCPopupMenu)
    begin
      var At := GitList.SelectedIndex;
      var Known := (At >= 0) and (At <= High(GitPaths));
      APopup.AddItem(SRes(@SMenuShowDiff), procedure(ASender: TObject)
        begin
          GitShowDiff(GitList.SelectedIndex);
        end).Enabled := Known;
      APopup.AddItem(SRes(@SMenuOpenItem), procedure(ASender: TObject)
        begin
          if (GitList.SelectedIndex >= 0) and (GitList.SelectedIndex <= High(GitPaths)) and
            FileExists(GitPaths[GitList.SelectedIndex]) then
            OpenFile(GitPaths[GitList.SelectedIndex]);
        end).Enabled := Known and FileExists(GitPaths[At]);
      APopup.AddItem(SRes(@SMenuCopyPath), procedure(ASender: TObject)
        begin
          if (GitList.SelectedIndex >= 0) and (GitList.SelectedIndex <= High(GitPaths)) then
            UI.Clipboard.Clipboard.AsText := GitPaths[GitList.SelectedIndex];
        end).Enabled := Known;
      APopup.AddSeparator;
      { the boxes: what the commit takes (Git's stage) }
      APopup.AddItem(SRes(@SGitCheckAll), procedure(ASender: TObject)
        begin
          for var Index := 0 to GitList.Items.Count - 1 do
            GitList.Items[Index].Checked := True;
        end).Enabled := GitList.Items.Count > 0;
      APopup.AddItem(SRes(@SGitUncheckAll), procedure(ASender: TObject)
        begin
          for var Index := 0 to GitList.Items.Count - 1 do
            GitList.Items[Index].Checked := False;
        end).Enabled := GitList.Items.Count > 0;
      APopup.AddItem(SRes(@SGitCommit), GitCommitClick).Enabled := Length(GitPaths) > 0;
      APopup.AddSeparator;
      AddBranchMenu(APopup);
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SGitRefresh), GitRefreshClick);
    end);
  { the terminal: Copy (the selection), Paste, Clear }
  SetPanelMenu('terminal', procedure(APopup: TSCPopupMenu)
    begin
      APopup.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject) begin Terminal.EditCopy; end);
      APopup.AddItem(SRes(@SMenuPaste), procedure(ASender: TObject) begin Terminal.EditPaste; end);
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuClearList), procedure(ASender: TObject) begin Terminal.ClearHistory; end);
    end);
  { To-Do List (d7studio's TodoPopup): Open, Add, Edit, Delete, Copy }
  SetPanelMenu('todo', procedure(APopup: TSCPopupMenu)
    begin
      var At := ToDoList.SelectedIndex;
      APopup.AddItem(SRes(@SMenuOpenItem), procedure(ASender: TObject)
        begin
          ToDoDblClick(ToDoList, ToDoList.SelectedIndex);
        end).Enabled := At >= 0;
      AddCommandItems(APopup, ['editor.addToDo']);
      APopup.AddItem(SRes(@SMenuEditItem), procedure(ASender: TObject)
        begin
          var Index := ToDoList.SelectedIndex;
          if (Index < 0) or (Index > High(ToDoPlaces)) then
            Exit;
          var Text := ToDoList.Items[Index].Caption;
          { the text after TODO (and its colon), without the place at the end }
          Text := Copy(Text, 1, Text.LastIndexOf('   '));
          if Text.StartsWith('TODO', True) then
            Text := Trim(Copy(Text, 5, MaxInt));
          if Text.StartsWith(':') then
            Text := Trim(Copy(Text, 2, MaxInt));
          if SCInputQuery(PlainCaption(SRes(@SMenuEditItem)), SRes(@SPromptToDo), Text) and (Trim(Text) <> '') then
            ChangeToDo(Index, Text);
        end).Enabled := At >= 0;
      APopup.AddItem(SRes(@SMenuDeleteItem), procedure(ASender: TObject)
        begin
          ChangeToDo(ToDoList.SelectedIndex, '');
        end).Enabled := At >= 0;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject)
        begin
          if ToDoList.SelectedIndex >= 0 then
            UI.Clipboard.Clipboard.AsText := ToDoList.Items[ToDoList.SelectedIndex].Caption;
        end).Enabled := At >= 0;
    end);
  SetListPanelMenu('events', EventLog, nil, True);
  var EventsMenu := PanelMenuBuilds[High(PanelMenuBuilds)];
  SetPanelMenu('events', procedure(APopup: TSCPopupMenu)
    begin
      APopup.AddItem(SRes(@SEventAddComment), procedure(ASender: TObject)
        begin
          var Comment := '';
          if SCInputQuery(PlainCaption(SRes(@SEventAddComment)), SRes(@SPromptEventComment), Comment) then
            AddEventComment(Comment);
        end);
      APopup.AddSeparator;
      EventsMenu(APopup);
    end);
  SetListPanelMenu('modules', ModuleList, nil, False);
  var ModulesMenu := PanelMenuBuilds[High(PanelMenuBuilds)];
  SetPanelMenu('modules', procedure(APopup: TSCPopupMenu)
    begin
      { the line: its base, then its path }
      var Chosen := ModuleList.SelectedIndex;
      var Module := if Chosen >= 0 then ExtractFileName(Trim(Copy(ModuleList.Items[Chosen].Caption,
        Pos(' ', ModuleList.Items[Chosen].Caption), MaxInt))) else '';
      var IsOn := (Module <> '') and (ModuleBreakpoints.IndexOf(Module) >= 0);
      APopup.AddItem((if IsOn then #$2713 + ' ' else '    ') + SRes(@SModuleBreakOnLoad), procedure(ASender: TObject)
        begin
          SetModuleBreakpoint(Module, not IsOn);
        end).Enabled := Module <> '';
      AddCommandItems(APopup, ['run.addBreakpoint.module']);
      APopup.AddSeparator;
      ModulesMenu(APopup);
    end);
  SetListPanelMenu('callstack', CallStack, CallStackDblClick, False, ['run.inspect']);
  { Delphi's: View Locals (the frame's, in Local Variables), Toggle Breakpoint (on the frame's line) }
  var StackMenu: TPanelMenuBuild := nil;
  for var MenuIndex := 0 to High(PanelMenuIds) do
    if PanelMenuIds[MenuIndex] = 'callstack' then
      StackMenu := PanelMenuBuilds[MenuIndex];
  SetPanelMenu('callstack', procedure(APopup: TSCPopupMenu)
    begin
      var Chosen := CallStack.SelectedIndex;
      var HasLine := (Chosen >= 0) and (Chosen <= High(CallStackPlaces)) and FileExists(CallStackPlaces[Chosen].FileName);
      APopup.AddItem(SRes(@SCallStackViewLocals), procedure(ASender: TObject)
        begin
          CallStackSelect(CallStack, CallStack.SelectedIndex);
          ShowBottomPanel('locals');
        end).Enabled := DebugPaused and (Chosen >= 0);
      APopup.AddItem(SRes(@SCmdRunToggleBreakpoint), procedure(ASender: TObject)
        begin
          var Place := CallStackPlaces[CallStack.SelectedIndex];
          ExecuteCommand('debug.toggleBreakpoint', Format('{"path":%s,"line":%d}', [JsonValueText(Place.FileName), Place.Line]));
        end).Enabled := HasLine;
      APopup.AddSeparator;
      if Assigned(StackMenu) then
        StackMenu(APopup);
    end);
  { Local Variables: Inspect, Evaluate, the selected one as a watch, Copy }
  SetPanelMenu('locals', procedure(APopup: TSCPopupMenu)
    begin
      AddCommandItems(APopup, ['run.inspect', 'run.evaluate']);
      APopup.AddSeparator;
      var Node := LocalVariables.SelectedNode;
      APopup.AddItem(PlainCaption(SRes(@SCmdRunAddWatch)), procedure(ASender: TObject)
        begin
          if Assigned(LocalVariables.SelectedNode) then
            AddWatch(LocalVariables.SelectedNode.Hint);
        end).Enabled := Assigned(Node) and (Node.Hint <> '');
      APopup.AddItem(SRes(@SStringsVisualizer), procedure(ASender: TObject)
        begin
          if Assigned(LocalVariables.SelectedNode) then
            ShowStringsVisualizer(LocalVariables.SelectedNode.Hint);
        end).Enabled := Options.StringsVisualizer and Assigned(Node) and (Node.Hint <> '') and IsStringListValue(Node.Text);
      APopup.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject)
        begin
          if Assigned(LocalVariables.SelectedNode) then
            UI.Clipboard.Clipboard.AsText := LocalVariables.SelectedNode.Text;
        end).Enabled := Assigned(Node);
    end);
  { Watches (d7studio's WatchPopup): Edit Watch, Add Watch, Delete, Delete All, Copy }
  SetPanelMenu('watches', procedure(APopup: TSCPopupMenu)
    begin
      var At := WatchIndexOf(Watches.SelectedNode);
      APopup.AddItem(SRes(@SMenuEditWatch), procedure(ASender: TObject)
        begin
          WatchDblClick(Watches, WatchIndexOf(Watches.SelectedNode));
        end).Enabled := At >= 0;
      AddCommandItems(APopup, ['run.addWatch']);
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuDeleteItem), procedure(ASender: TObject)
        begin
          var Index := WatchIndexOf(Watches.SelectedNode);
          if (Index >= 0) and (Index < WatchExpressions.Count) then
          begin
            WatchExpressions.Delete(Index);
            RefreshWatches;
          end;
        end).Enabled := At >= 0;
      APopup.AddItem(SRes(@SMenuDeleteAll), procedure(ASender: TObject)
        begin
          WatchExpressions.Clear;
          RefreshWatches;
        end).Enabled := WatchExpressions.Count > 0;
      APopup.AddSeparator;
      { on or off: this one, all of them }
      var Chosen := if (At >= 0) and (At < WatchExpressions.Count) then WatchExpressions[At] else '';
      var ChosenOn := (Chosen <> '') and (DisabledWatches.IndexOf(Chosen) < 0);
      APopup.AddItem((if ChosenOn then #$2713 + ' ' else '    ') + SRes(@SMenuBreakEnabled), procedure(ASender: TObject)
        begin
          SetWatchEnabled(Chosen, not ChosenOn);
        end).Enabled := Chosen <> '';
      APopup.AddItem(SRes(@SMenuEnableAll), procedure(ASender: TObject)
        begin
          DisabledWatches.Clear;
          RefreshWatches;
        end).Enabled := DisabledWatches.Count > 0;
      APopup.AddItem(SRes(@SMenuDisableAll), procedure(ASender: TObject)
        begin
          DisabledWatches.Assign(WatchExpressions);
          RefreshWatches;
        end).Enabled := DisabledWatches.Count < WatchExpressions.Count;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SWatchMoveToGroup), procedure(ASender: TObject)
        begin
          var Group := WatchGroups.Values[Chosen];
          if SCInputQuery(PlainCaption(SRes(@SWatchMoveToGroup)), SRes(@SPromptWatchGroup), Group) then
            MoveWatchToGroup(Chosen, if SameText(Trim(Group), SRes(@SWatchGroupDefault)) then '' else Group);
        end).Enabled := Chosen <> '';
      { Break When Changed: a data breakpoint on it (the program paused: its address known) }
      APopup.AddItem(SRes(@SWatchBreakWhenChanged), procedure(ASender: TObject)
        begin
          DebugWatch(Chosen);
        end).Enabled := (Chosen <> '') and DebugPaused;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SStringsVisualizer), procedure(ASender: TObject)
        begin
          if Assigned(Watches.SelectedNode) then
            ShowStringsVisualizer(Watches.SelectedNode.Hint);
        end).Enabled := Options.StringsVisualizer and Assigned(Watches.SelectedNode) and (Watches.SelectedNode.Hint <> '') and
          IsStringListValue(Watches.SelectedNode.Text);
      APopup.AddItem(SRes(@SMenuCopyItem), procedure(ASender: TObject)
        begin
          if Assigned(Watches.SelectedNode) then
            UI.Clipboard.Clipboard.AsText := Watches.SelectedNode.Text;
        end).Enabled := Assigned(Watches.SelectedNode);
      { the line is 'name = value': its two halves }
      APopup.AddItem(SRes(@SWatchCopyName), procedure(ASender: TObject)
        begin
          if Assigned(Watches.SelectedNode) then
            UI.Clipboard.Clipboard.AsText := WatchLineName(Watches.SelectedNode.Text);
        end).Enabled := Assigned(Watches.SelectedNode);
      APopup.AddItem(SRes(@SWatchCopyValue), procedure(ASender: TObject)
        begin
          if Assigned(Watches.SelectedNode) then
            UI.Clipboard.Clipboard.AsText := WatchLineValue(Watches.SelectedNode.Text);
        end).Enabled := Assigned(Watches.SelectedNode) and Watches.SelectedNode.Text.Contains(' = ');
    end);
  { Breakpoints (d7studio's BreakItemPopup and BreakPopup): View Source, Delete, Properties (the condition), Add >,
    Delete All }
  SetPanelMenu('breakpoints', procedure(APopup: TSCPopupMenu)
    begin
      var At := BreakpointList.SelectedIndex;
      APopup.AddItem(SRes(@SMenuViewSource), procedure(ASender: TObject)
        begin
          var Index := BreakpointList.SelectedIndex;
          if (Index < 0) or (Index >= DebugBreakpoints.Count) then
            Exit;
          var Key := DebugBreakpoints[Index];
          var Place := Default(TCodePlace);
          Place.FileName := Copy(Key, 1, Pos('|', Key) - 1);
          Place.Line := StrToIntDef(Copy(Key, Pos('|', Key) + 1, MaxInt), 1);
          Place.Column := 1;
          GoToPlace(Place);
        end).Enabled := At >= 0;
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuDeleteItem), procedure(ASender: TObject)
        begin
          var Index := BreakpointList.SelectedIndex;
          if (Index >= 0) and (Index < DebugBreakpoints.Count) then
            DeleteBreakpoints([DebugBreakpoints[Index]]);
        end).Enabled := At >= 0;
      APopup.AddItem(SRes(@SMenuItemProperties), procedure(ASender: TObject)
        begin
          BreakpointDblClick(BreakpointList, BreakpointList.SelectedIndex);
        end).Enabled := At >= 0;
      var IsOn := (At >= 0) and (At < DebugBreakpoints.Count) and BreakpointEnabled(DebugBreakpoints[At]);
      APopup.AddItem((if IsOn then #$2713 + ' ' else '    ') + SRes(@SMenuBreakEnabled), procedure(ASender: TObject)
        begin
          var Index := BreakpointList.SelectedIndex;
          if (Index >= 0) and (Index < DebugBreakpoints.Count) then
            SetBreakpointEnabled(DebugBreakpoints[Index], not BreakpointEnabled(DebugBreakpoints[Index]));
        end).Enabled := At >= 0;
      APopup.AddSeparator;
      AddCommandItems(APopup, ['>' + PlainCaption(SRes(@SCmdRunAddBreakpoint)), 'run.addBreakpoint.source',
        'run.addBreakpoint.address', 'run.addBreakpoint.data', 'run.addBreakpoint.module', '<']);
      { the chosen one's group, all its breakpoints on or off }
      var Group := '';
      if (At >= 0) and (At < DebugBreakpoints.Count) then
      begin
        var Extra := BreakpointExtra(DebugBreakpoints[At]);
        Group := Extra.S['group'];
        Extra.Free;
      end;
      APopup.AddItem(SRes(@SMenuEnableGroup), procedure(ASender: TObject)
        begin
          SetBreakpointGroupEnabled(Group, True);
        end).Enabled := Group <> '';
      APopup.AddItem(SRes(@SMenuDisableGroup), procedure(ASender: TObject)
        begin
          SetBreakpointGroupEnabled(Group, False);
        end).Enabled := Group <> '';
      APopup.AddSeparator;
      APopup.AddItem(SRes(@SMenuEnableAll), procedure(ASender: TObject)
        begin
          for var Index := 0 to DebugBreakpoints.Count - 1 do
            SetBreakpointEnabled(DebugBreakpoints[Index], True);
        end).Enabled := DisabledBreakpoints.Count > 0;
      APopup.AddItem(SRes(@SMenuDisableAll), procedure(ASender: TObject)
        begin
          for var Index := 0 to DebugBreakpoints.Count - 1 do
            SetBreakpointEnabled(DebugBreakpoints[Index], False);
        end).Enabled := DisabledBreakpoints.Count < DebugBreakpoints.Count;
      APopup.AddItem(SRes(@SMenuDeleteAll), procedure(ASender: TObject)
        begin
          var All: TArray<string> := nil;
          for var Key in DebugBreakpoints do
            All := All + [Key];
          DeleteBreakpoints(All);
        end).Enabled := DebugBreakpoints.Count > 0;
    end);
end;

function TIdeShell.PanelById(const AId: string): TDockPanel;
begin
  for var Panel in Panels do
    if Panel.PanelId = AId then
      Exit(Panel);
  Result := nil;
end;

procedure TIdeShell.ShowPanelMenu(APanel: TDockPanel; const AScreenPos: TPoint);
begin
  var Host := HostOfPanel(APanel.PanelId);
  if Host = nil then
    Exit;
  FreeAndNil(PanelPopup);
  var Popup := TSCPopupMenu.Create(Self);
  PanelPopup := Popup;
  PanelPopupFor := APanel.PanelId;
  { the panel's own items first }
  for var Index := 0 to High(PanelMenuIds) do
    if PanelMenuIds[Index] = APanel.PanelId then
      PanelMenuBuilds[Index](Popup);
  if Popup.Items.Count > 0 then
    Popup.AddSeparator;
  { then the docking items, the same on every panel: Docking > (the other sides, Float), Auto Hide, Close }
  var Docking := Popup.AddSubmenu(SRes(@SDocking));
  var Targets: TArray<TDockHost> := [LeftDock, RightDock, BottomDock];
  var Titles := [SRes(@SDockLeft), SRes(@SDockRight), SRes(@SDockBottom), SRes(@SDockFloat), SRes(@SDockAutoHide),
    SRes(@SDockClose)];
  for var Index := 0 to 5 do
  begin
    if (Index < 3) and (Targets[Index] = Host) then
      Continue;
    var Holder := TCaptionMenuHolder.Create(Popup);
    Holder.Shell := Self;
    Holder.PanelId := APanel.PanelId;
    Holder.Kind := if Index < 3 then 0 else Index - 2;
    if Index < 3 then
      Holder.Target := Targets[Index];
    Holder.At := AScreenPos;
    if Index <= 3 then
    begin
      if Index = 3 then
        Docking.AddSeparator;
      Docking.AddItem(Titles[Index], Holder.Click);
    end
    else if Index = 4 then
    begin
      { Delphi's Dock Bottom (Full Width), and the tabs' side, before Auto Hide }
      var FullWidth := Docking.AddItem(SRes(@SDockBottomFullWidth), procedure(ASender: TObject)
        begin
          Options.BottomFullWidth := not Options.BottomFullWidth;
          if Options.BottomFullWidth and (HostOfPanel(PanelPopupFor) <> BottomDock) then
            MoveDockPanel(PanelPopupFor, BottomDock);
          ApplyDockOptions;
          SaveOptions;
        end);
      FullWidth.Checked := Options.BottomFullWidth and (Host = BottomDock);
      var TabsMenu := Popup.AddSubmenu(SRes(@SDockTabs));
      var Current := if Host = LeftDock then Options.LeftTabs else if Host = RightDock then Options.RightTabs else Options.BottomTabs;
      for var Side in ['top', 'bottom', 'left', 'right'] do
      begin
        var Item := TabsMenu.AddItem(SRes(if Side = 'top' then @SDockTabsTop else if Side = 'bottom' then @SDockTabsBottom
          else if Side = 'left' then @SDockTabsLeft else @SDockTabsRight), TabSideHandler(Host, Side));
        Item.RadioItem := True;
        Item.Checked := (Current = Side) or ((Current = '') and (Side = 'top'));
      end;
      Popup.AddItem(Titles[Index], Holder.Click);
    end
    else
    begin
      Popup.AddSeparator;
      Popup.AddItem(Titles[Index], Holder.Click);
    end;
  end;
  Popup.Popup(AScreenPos.X, AScreenPos.Y);
end;

procedure TIdeShell.SelectAllInDesign(ADesign: TDesign);
begin
  if ADesign = nil then
    Exit;
  var First := True;
  for var Index := 0 to ADesign.Surface.ChildCount - 1 do
    if ADesign.Surface.Children[Index].Owner = ADesign.Surface then
      if First then
      begin
        ADesign.Designer.Select(ADesign.Surface.Children[Index]);
        First := False;
      end
      else
        ADesign.Designer.ToggleSelection(ADesign.Surface.Children[Index]);
end;

function TIdeShell.OpenDesignText(const AFileName, AText: string): TDesign;
begin
  var Text := AText;
  { the base forms, the farthest first: each one's extends, in the same folder }
  var BaseTexts: TArray<string> := nil;
  var Current := Text;
  for var Depth := 1 to 8 do
  begin
    var At := Pos(' extends ', Copy(Current, 1, Pos('{', Current)));
    if At = 0 then
      Break;
    var BaseClass := Trim(Copy(Current, At + 9, Pos('{', Current) - At - 9));
    var BaseFile := FormFileOfClass(ExtractFilePath(AFileName), BaseClass);
    if BaseFile = '' then
      Break;
    Current := TFile.ReadAllText(BaseFile, TEncoding.UTF8);
    BaseTexts := [Current] + BaseTexts;
  end;
  Result := TDesign.Create;
  Result.FileName := AFileName;
  { owned by the shell: it goes with it (after the shell's destructor lets go of it) }
  Result.Surface := UI.Forms.TForm.Create(Self);
  { Delphi's embedded designer: the form in its editor tab - a window over the
    tab's area (it clips the form) holds the form as a child window }
  { the unit's tab (opened when it is not); a form without a unit gets a tab of its own }
  var Page: TPageTabSheet;
  var UnitFile := ChangeFileExt(AFileName, '.pas');
  if FileExists(UnitFile) then
  begin
    OpenFile(UnitFile);
    Page := Tabs.ActivePage;
  end
  else
  begin
    Page := Tabs.AddTab(ExtractFileName(AFileName));
    Page.Hint := AFileName;
  end;
  Result.Page := Page;
  Result.Showing := True;
  { the design area on the tab (placed over its whole area by PlaceDesigns), the form inside it: no windows }
  var Backdrop := TDesignBackdrop.Create(nil);
  Backdrop.Surface := Result.Surface;
  Result.Backdrop := Backdrop;
  Backdrop.Visible := False;
  Backdrop.Parent := Page;
  Result.Surface.Parent := Backdrop;
  Result.Designed := TDesignedForm.Create(Result.Surface, Text, ExtractFileName(AFileName), BaseTexts);
  Result.IsDataModule := FileExists(UnitFile) and
    LowerCase(TFile.ReadAllText(UnitFile, TEncoding.UTF8)).Replace(' ', '').Contains('=class(tdatamodule)');
  { in from the tab's corner, under the title bar the backdrop draws (pixels of the host window) }
  Result.Backdrop.PlaceSurface;
  for var Diag in Result.Designed.Diagnostics do
    Log(Diag.ToText);
  Result.Designer := TFormDesigner.CreateDesigned(Result.Designed);
  Result.Designer.OnSelect := DesignSelected;
  Result.Designer.OnChange := DesignChanged;
  Result.Designer.OnDefaultAction := DesignDefaultAction;
  Result.Backdrop.Designer := Result.Designer;
  Result.UndoTexts := TStringList.Create;
  Result.RedoTexts := TStringList.Create;
  Result.SavedText := Result.Designer.Save;
  Result.Designer.OnWheel := Result.Backdrop.DesignerWheel;
  Result.Designer.OnContextMenu := DesignContextMenu;
  Result.Designer.Grid := Options.GridSize;
  Result.Designer.GridVisible := Options.ShowGrid;
  Result.Designer.SnapLines := Options.SnapLines;
  Result.Designer.ShowNonVisual := Options.ShowNonVisual;
  Result.Surface.Designer := Result.Designer;
  Result.Surface.Visible := True;
  Tabs.ActivePage := Page;
  Designs := Designs + [Result];
  LastDesign := Result;
  RefreshStructure;
  PlaceDesigns;
  { Delphi's: the form opened is in the inspector at once (its selection - the form itself when none) }
  var Inspected := Result.Designer.ComponentOf(Result.Designer.Selected);
  Inspector.Component := if Assigned(Inspected) then Inspected else Result.Surface;
  FillInstances;
  Log(SRes(@SLogOpen, [ExtractFileName(AFileName)]));
end;

function TIdeShell.DesignOnPage(APage: TPageTabSheet): TDesign;
begin
  Result := nil;
  if APage = nil then
    Exit;
  for var Open in Designs do
    if Open.Page = APage then
      Exit(Open);
end;

function TIdeShell.ActiveDesign: TDesign;
begin
  Result := DesignOnPage(Tabs.ActivePage);
  if Assigned(Result) and not Result.Showing then
    Result := nil;
end;

{ each design's window over its tab's area when that tab shows, hidden otherwise }
procedure TIdeShell.PlaceDesigns;
begin
  { the positioner shows the form in front }
  if Assigned(Positioner) then
    Positioner.Form := if Assigned(ActiveDesign) then ActiveDesign.Surface else nil;
  for var Open in Designs do
  begin
    if (Open.Page <> Tabs.ActivePage) or not Open.Page.Visible or not Open.Showing then
    begin
      Open.Backdrop.Visible := False;
      Continue;
    end;
    { over the whole tab, in front of its code }
    Open.Backdrop.SetBounds(0, 0, Open.Page.Width, Open.Page.Height);
    Open.Backdrop.BringToFront;
    Open.Backdrop.Visible := True;
    Open.Backdrop.PlaceSurface;
  end;
end;

procedure TIdeShell.EditorTabChanged(ASender: TObject; ATabIndex: Integer);
begin
  UpdateChrome;
  PlaceDesigns;
  FillInstances;
  var Design := ActiveDesign;
  if Assigned(Design) then
  begin
    LastDesign := Design;
    RefreshStructure;
  end
  else
    RefreshCodeStructure;
end;

{ F12: from a unit to its form file (X.pas -> X.form) and back }
function TIdeShell.FormTextShowing: Boolean;
begin
  var Design := DesignOnPage(Tabs.ActivePage);
  Result := Assigned(Design) and Assigned(Design.TextEditor) and Design.TextEditor.Visible;
end;

procedure TIdeShell.ToggleFormUnit;
begin
  { the tab's design: in front or behind its code, on the same tab }
  var Design := DesignOnPage(Tabs.ActivePage);
  { the form as text: it and the code in turn (Delphi's F12), the design made again only by Alt+F12 }
  if Assigned(Design) and Assigned(Design.TextEditor) then
  begin
    if Design.TextEditor.Visible then
    begin
      Design.TextEditor.Visible := False;
      StructureSignature := '';
      RefreshCodeStructure;
      if Assigned(ActiveEditor) and ActiveEditor.CanFocus then
        ActiveEditor.SetFocus;
    end
    else
    begin
      Design.TextEditor.Visible := True;
      Design.TextEditor.BringToFront;
      if Design.TextEditor.CanFocus then
        Design.TextEditor.SetFocus;
    end;
    UpdateChrome;
    { the Code / Design tabs below as the side in front }
    UpdateStatus(nil);
    Exit;
  end;
  if Assigned(Design) then
  begin
    if Design.Showing and (ActiveEditor = nil) then
      Exit;
    Design.Showing := not Design.Showing;
    PlaceDesigns;
    if Design.Showing then
    begin
      LastDesign := Design;
      Inspector.Component := Design.Designer.ComponentOf(Design.Designer.Selected);
      RefreshStructure;
    end
    else
    begin
      { Delphi's: the code of a form - the inspector keeps the form's selection }
      Inspector.Component := Design.Designer.ComponentOf(Design.Designer.Selected);
      StructureSignature := '';
      RefreshCodeStructure;
      if Assigned(ActiveEditor) and ActiveEditor.CanFocus then
        ActiveEditor.SetFocus;
    end;
    Exit;
  end;
  if Assigned(Tabs.ActivePage) then
  begin
    var FormFile := ChangeFileExt(Tabs.ActivePage.Hint, '.form');
    if FileExists(FormFile) then
      OpenDesign(FormFile);
  end;
end;

procedure TIdeShell.SaveDesign(ADesign: TDesign);
begin
  SyncFormFields(ADesign);
  TFile.WriteAllText(ADesign.FileName, ADesign.Designer.Save, TEncoding.UTF8);
  ADesign.Modified := False;
  Log(SRes(@SLogSave, [ExtractFileName(ADesign.FileName)]));
end;

procedure TIdeShell.FillPalette;
begin
  var Classes: TArray<TClass>;
  for var ComponentClass in RegisteredFormClasses do
    { controls and the non-visual components (TTimer: a tile on the form), not forms }
    if ComponentClass.InheritsFrom(TComponent) and not ComponentClass.InheritsFrom(UI.Forms.TForm) and
      { a bare frame is an empty panel: a frame is placed by its own class }
      (ComponentClass <> UI.ExtCtrls.TFrame) and not ComponentClass.InheritsFrom(UI.ExtCtrls.TDataModule) then
      Classes := Classes + [TClass(ComponentClass)];
  Palette.SetClasses(Classes, function(AClass: TClass): string begin Result := FormClassCategory(AClass); end,
    function(AClass: TClass): string begin Result := FormClassIcon(AClass); end);
end;

procedure TIdeShell.PalettePlace(ASender: TObject; AClass: TClass);
begin
  if (LastDesign = nil) or not Assigned(AClass) or not AClass.InheritsFrom(TComponent) then
    Exit;
  { a data module holds non-visual components only (Delphi's) }
  if LastDesign.IsDataModule and AClass.InheritsFrom(UI.Controls.TControl) then
    Exit;
  LastDesign.Designer.PlaceClass := nil;
  if AClass.InheritsFrom(UI.Controls.TControl) then
    LastDesign.Designer.AddControl(UI.Controls.TControlClass(AClass), nil, 16, 16)
  else
    LastDesign.Designer.AddComponent(TComponentClass(AClass), 16, 16);
end;

procedure TIdeShell.RefreshStructure;

  procedure AddChildren(ANode: TTreeNode; AParent: UI.Controls.TControl);
  begin
    for var Index := 0 to AParent.ChildCount - 1 do
    begin
      var Child := AParent.Children[Index];
      if Child.Owner <> LastDesign.Surface then
        Continue;
      var Node := ANode.AddChild(Child.Name, Child.ClassName);
      Node.Hint := Child.Name;
      AddChildren(Node, Child);
    end;
  end;

begin
  StructureIsCode := False;
  StructureSignature := '';
  StructureMarkLines := nil;
  StructureMarkNodes := nil;
  Structure.RootNodes.Clear;
  if LastDesign = nil then
    Exit;
  var Root := TTreeNode(Structure.RootNodes.Add);
  Root.Text := LastDesign.Surface.Name;
  Root.Hint := '';
  AddChildren(Root, LastDesign.Surface);
  Root.Expanded := True;
end;

{ a light read of a unit: enough for the structure view, not a parser }
procedure TIdeShell.RefreshCodeStructure;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Signature := Tabs.ActivePage.Hint + '|' + IntToStr(Editor.Lines.Count) + '|' + IntToStr(Length(Editor.Text));
  if StructureIsCode and (Signature = StructureSignature) then
    Exit;
  StructureSignature := Signature;
  StructureIsCode := True;
  StructureMarkLines := nil;
  StructureMarkNodes := nil;
  StructureFollowed := -1;
  Structure.RootNodes.Clear;
  { the code insight's outline of the editor's text (the cache parses it only when it changed) }
  var Outline := Outlines.Outline(Tabs.ActivePage.Hint, Editor.Text);
  var Root := TTreeNode(Structure.RootNodes.Add);
  Root.Text := ExtractFileName(Tabs.ActivePage.Hint);
  var UsesNode := Root.AddChild(SRes(@SStructureUses));
  var TypesNode := Root.AddChild(SRes(@SStructureTypes));
  var RoutinesNode := Root.AddChild(SRes(@SStructureRoutines));
  for var UnitName in Outline.UsedUnits do
    UsesNode.AddChild(UnitName);
  { the used units' lines }
  var UsedIndex := 0;
  for var Index := 0 to Outline.Root.Count - 1 do
    if Outline.Root[Index].Kind = okUses then
      for var Used := 0 to Outline.Root[Index].Count - 1 do
      begin
        if UsedIndex < UsesNode.Children.Count then
          UsesNode.Children[UsedIndex].Tag := Outline.Root[Index][Used].Line;
        Inc(UsedIndex);
      end;
  { types with their members; a class's methods' bodies under it too }
  var ClassNodes := TStringList.Create;
  try
    ClassNodes.CaseSensitive := False;
    for var TypeNode in Outline.Types do
    begin
      var Node := TypesNode.AddChild(TypeNode.Name, TypeNode.Detail);
      Node.Tag := TypeNode.Line;
      MarkStructure(TypeNode.Line, Node);
      ClassNodes.AddObject(TypeNode.Name, Node);
      for var Index := 0 to TypeNode.Count - 1 do
      begin
        var Member := TypeNode[Index];
        if Member.Kind in [okField, okMethod, okProperty, okEnumValue, okConst] then
        begin
          var MemberNode := Node.AddChild(Member.Name, Member.Detail);
          MemberNode.Tag := Member.Line;
          MarkStructure(Member.Line, MemberNode);
        end;
      end;
    end;
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Routine := Outline.Root[Index];
      if Routine.Kind <> okRoutine then
        Continue;
      { a unit's routines are their bodies (the interface only declares them) }
      if (Outline.UnitKind = 'unit') and not Routine.InImplementation then
        Continue;
      var Dot := Pos('.', Routine.Name);
      if Dot > 0 then
      begin
        { a method of a class declared here is already under the class (its members, as Delphi lists them);
          one of a class declared elsewhere: under the class's name in the routines }
        var Owner := Copy(Routine.Name, 1, Dot - 1);
        if ClassNodes.IndexOf(Owner) >= 0 then
        begin
          { its body: the method's node under the class }
          var ClassNode := TTreeNode(ClassNodes.Objects[ClassNodes.IndexOf(Owner)]);
          var MethodName := Copy(Routine.Name, Dot + 1, MaxInt);
          for var Child := 0 to ClassNode.Children.Count - 1 do
            if SameText(ClassNode.Children[Child].Text, MethodName) then
            begin
              MarkStructure(Routine.Line, ClassNode.Children[Child]);
              Break;
            end;
          Continue;
        end;
        var OwnerKey := 'body:' + Owner;
        var OwnerIndex := ClassNodes.IndexOf(OwnerKey);
        var OwnerNode: TTreeNode;
        if OwnerIndex >= 0 then
          OwnerNode := TTreeNode(ClassNodes.Objects[OwnerIndex])
        else
        begin
          OwnerNode := RoutinesNode.AddChild(Owner);
          ClassNodes.AddObject(OwnerKey, OwnerNode);
        end;
        var MethodNode := OwnerNode.AddChild(Copy(Routine.Name, Dot + 1, MaxInt), Routine.Detail);
        MethodNode.Tag := Routine.Line;
        MarkStructure(Routine.Line, MethodNode);
        OwnerNode.Expanded := True;
      end
      else
      begin
        var RoutineNode := RoutinesNode.AddChild(Routine.Name, Routine.Detail);
        RoutineNode.Tag := Routine.Line;
        MarkStructure(Routine.Line, RoutineNode);
      end;
    end;
  finally
    ClassNodes.Free;
  end;
  Root.Expanded := True;
  UsesNode.Expanded := False;
  TypesNode.Expanded := True;
  RoutinesNode.Expanded := True;
end;

procedure TIdeShell.LinesCommand(const AWhat: string);
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var First, Last: Integer;
  if Editor.SelectionAvailable then
  begin
    First := Min(Editor.SelectionStartPosition.Line, Editor.SelectionEndPosition.Line);
    Last := Max(Editor.SelectionStartPosition.Line, Editor.SelectionEndPosition.Line);
    { a selection ending at a line's start does not take that line }
    var Ending := if Editor.SelectionEndPosition.Line >= Editor.SelectionStartPosition.Line then Editor.SelectionEndPosition
      else Editor.SelectionStartPosition;
    if (Last > First) and (Ending.Char <= 1) then
      Dec(Last);
  end
  else
  begin
    if AWhat = 'sort' then
      Exit;
    First := Editor.TextPosition.Line;
    Last := First + 1;
  end;
  Last := Min(Last, Editor.Lines.Count - 1);
  if Last <= First then
    Exit;
  var Lines := TStringList.Create;
  try
    for var Index := First to Last do
      Lines.Add(Editor.Lines[Index]);
    var Text := '';
    if AWhat = 'join' then
    begin
      Text := TrimRight(Lines[0]);
      for var Index := 1 to Lines.Count - 1 do
        if Trim(Lines[Index]) <> '' then
          Text := Text + (if Text = '' then '' else ' ') + Trim(Lines[Index]);
    end
    else
    begin
      Lines.Sort;
      Text := string.Join(sLineBreak, Lines.ToStringArray);
    end;
    Editor.SelectionStartPosition := GetPosition(1, First);
    Editor.SelectionEndPosition := GetPosition(Length(Editor.Lines[Last]) + 1, Last);
    Editor.SelectedText := Text;
  finally
    Lines.Free;
  end;
end;

procedure TIdeShell.FoldCommand(const AWhat: string);
var
  Editor: TSCCodeEditor;

  { the fold range that starts on a declaration's line, else the first one after it that starts on a "begin"
    (a routine's body, after its local declarations) - its first line, 0 when there is none }
  function RangeLineOf(ALine: Integer): Integer;
  begin
    Result := 0;
    var Ranges := Editor.AllCodeFoldingRanges;
    var After := 0;
    for var Index := 0 to Ranges.AllCount - 1 do
    begin
      var Range := Ranges[Index];
      if (Range = nil) or not Range.Collapsable then
        Continue;
      if Range.FromLine = ALine then
        Exit(ALine);
      if (Range.FromLine > ALine) and ((After = 0) or (Range.FromLine < After)) and (Range.FromLine <= Editor.Lines.Count) and
        Trim(Editor.Lines[Range.FromLine - 1]).ToLower.StartsWith('begin') then
        After := Range.FromLine;
    end;
    Result := After;
  end;

  procedure Fold(ALine: Integer);
  begin
    if ALine > 0 then
      Editor.CollapseAll(ALine, ALine);
  end;

begin
  Editor := ActiveEditor;
  if (Editor = nil) or not Editor.FoldingExists then
    Exit;
  var Ranges := Editor.AllCodeFoldingRanges;
  var CaretLine := Editor.TextPosition.Line + 1;
  if AWhat = 'toggle' then
  begin
    { the innermost block around the caret: folded - open, else fold }
    var Best: TTextEditorCodeFoldingRange := nil;
    for var Index := 0 to Ranges.AllCount - 1 do
    begin
      var Range := Ranges[Index];
      if (Range = nil) or not Range.Collapsable or (Range.FromLine > CaretLine) or (Range.ToLine < CaretLine) then
        Continue;
      if (Best = nil) or (Range.FromLine > Best.FromLine) then
        Best := Range;
    end;
    if Best = nil then
      Exit;
    if Best.Collapsed then
      Editor.ExpandAll(Best.FromLine, Best.FromLine)
    else
    begin
      Editor.CollapseAll(Best.FromLine, Best.FromLine);
      Editor.TextPosition := GetPosition(1, Best.FromLine - 1);
    end;
  end
  else if AWhat = 'unit' then
  begin
    { the folds no other fold holds }
    for var Index := 0 to Ranges.AllCount - 1 do
    begin
      var Range := Ranges[Index];
      if (Range = nil) or not Range.Collapsable then
        Continue;
      var Held := False;
      for var Other := 0 to Ranges.AllCount - 1 do
        if (Other <> Index) and Assigned(Ranges[Other]) and Ranges[Other].Collapsable and
          (Ranges[Other].FromLine <= Range.FromLine) and (Ranges[Other].ToLine >= Range.ToLine) and
          ((Ranges[Other].FromLine < Range.FromLine) or (Ranges[Other].ToLine > Range.ToLine)) then
        begin
          Held := True;
          Break;
        end;
      if not Held then
        Fold(Range.FromLine);
    end;
  end
  else if (AWhat = 'current') or (AWhat = 'uncurrent') then
  begin
    { the innermost: the latest start among the blocks around the caret (an unfold: a folded one) }
    var Best: TTextEditorCodeFoldingRange := nil;
    for var Index := 0 to Ranges.AllCount - 1 do
    begin
      var Range := Ranges[Index];
      if (Range = nil) or not Range.Collapsable or (Range.FromLine > CaretLine) or (Range.ToLine < CaretLine) then
        Continue;
      if (AWhat = 'uncurrent') and not Range.Collapsed then
        Continue;
      if (Best = nil) or (Range.FromLine > Best.FromLine) then
        Best := Range;
    end;
    if Best = nil then
      Exit;
    if AWhat = 'current' then
    begin
      Editor.CollapseAll(Best.FromLine, Best.FromLine);
      { the caret on the folded line (Delphi's), not pushed past the hidden ones }
      Editor.TextPosition := GetPosition(1, Best.FromLine - 1);
    end
    else
      Editor.ExpandAll(Best.FromLine, Best.FromLine);
  end
  else if AWhat = 'regions' then
  begin
    for var Index := 0 to Ranges.AllCount - 1 do
      if Assigned(Ranges[Index]) and (Ranges[Index].FromLine <= Editor.Lines.Count) and
        Trim(Editor.Lines[Ranges[Index].FromLine - 1]).ToUpper.StartsWith('{$REGION') then
        Fold(Ranges[Index].FromLine);
  end
  else
  begin
    var Outline := Outlines.Outline(Tabs.ActivePage.Hint, Editor.Text);
    if AWhat = 'types' then
    begin
      for var TypeNode in Outline.Types do
        Fold(RangeLineOf(TypeNode.Line));
    end
    else if AWhat = 'nested' then
    begin
      { the routines declared in a routine (its children) }
      for var Index := 0 to Outline.Root.Count - 1 do
        if Outline.Root[Index].Kind in [okRoutine, okMethod] then
          for var Child := 0 to Outline.Root[Index].Count - 1 do
            if Outline.Root[Index][Child].Kind = okRoutine then
              Fold(RangeLineOf(Outline.Root[Index][Child].Line));
    end
    else
      for var Index := 0 to Outline.Root.Count - 1 do
        if (Outline.Root[Index].Kind = okRoutine) and ((Outline.UnitKind <> 'unit') or Outline.Root[Index].InImplementation) then
          Fold(RangeLineOf(Outline.Root[Index].Line));
  end;
  Editor.Invalidate;
end;

procedure TIdeShell.MarkStructure(ALine: Integer; ANode: TTreeNode);
begin
  if ALine <= 0 then
    Exit;
  StructureMarkLines := StructureMarkLines + [ALine];
  StructureMarkNodes := StructureMarkNodes + [ANode];
end;

{ the node the caret is in (the last one starting on or before its line) selected, its parents opened; not while
  the structure view has the focus (it is being used) }
procedure TIdeShell.FollowCaretInStructure;
begin
  var Editor := ActiveEditor;
  if not StructureIsCode or (Editor = nil) or Structure.Focused then
    Exit;
  var CaretLine := Editor.TextPosition.Line + 1;
  if CaretLine = StructureFollowed then
    Exit;
  StructureFollowed := CaretLine;
  var Best := -1;
  for var Index := 0 to High(StructureMarkLines) do
    if (StructureMarkLines[Index] <= CaretLine) and ((Best < 0) or (StructureMarkLines[Index] >= StructureMarkLines[Best])) then
      Best := Index;
  if Best < 0 then
    Exit;
  var Node := StructureMarkNodes[Best];
  if Structure.SelectedNode = Node then
    Exit;
  var Opened := False;
  var Parent := Node.Parent;
  while Assigned(Parent) do
  begin
    if not Parent.Expanded then
    begin
      Parent.Expanded := True;
      Opened := True;
    end;
    Parent := Parent.Parent;
  end;
  if Opened then
    Structure.BuildFlatList;
  Structure.SelectNode(Node);
end;

procedure TIdeShell.GoToStructureNode(ANode: TTreeNode);
begin
  var Editor := ActiveEditor;
  if Assigned(ANode) and (ANode.Tag > 0) and Assigned(Editor) then
  begin
    RecordPlace;
    { the line's start (the editor's columns count from 1) }
    Editor.TextPosition := GetPosition(1, ANode.Tag - 1);
    Editor.SetFocus;
  end;
end;

procedure TIdeShell.StructureSelected(Sender: TObject);
begin
  var Node := Structure.SelectedNode;
  { code: to the line }
  if StructureIsCode then
  begin
    GoToStructureNode(Node);
    Exit;
  end;
  if (LastDesign = nil) or (Node = nil) or (Node.Hint = '') then
    Exit;
  var Component := LastDesign.Surface.FindComponent(Node.Hint);
  if Component is UI.Controls.TControl then
    LastDesign.Designer.Select(UI.Controls.TControl(Component));
end;

procedure TIdeShell.DesignSelected(Sender: TObject);
begin
  for var Open in Designs do
    if (Open.Designer = Sender) and (Open <> LastDesign) then
    begin
      LastDesign := Open;
      RefreshStructure;
    end;
  { several selected: the inspector shows (and sets) what they have in common, as Delphi's }
  var Designer := TFormDesigner(Sender);
  if Designer.SelectionCount > 1 then
  begin
    var Objects: TArray<TObject> := nil;
    for var Index := 0 to Designer.SelectionCount - 1 do
      Objects := Objects + [TObject(Designer.ComponentOf(Designer.Selection[Index]))];
    Inspector.SetObjects(Objects);
    InspectedCount := Length(Objects);
  end
  else
  begin
    Inspector.Component := Designer.ComponentOf(Designer.Selected);
    InspectedCount := 1;
  end;
  FillInstances;
  { the form's size handles show while the form itself is selected }
  for var Open in Designs do
    if (Open.Designer = Sender) and Assigned(Open.Backdrop) then
      Open.Backdrop.Redraw;
end;

{ where a form class's published section takes a field (before its first method) and a method
  (at its end); False: no such class }
function FormClassSlots(ALines: TStrings; const AFormClass: string; out AFieldAt, AMethodAt: Integer): Boolean;
begin
  AFieldAt := -1;
  AMethodAt := -1;
  var ClassLine := -1;
  for var Index := 0 to ALines.Count - 1 do
    if LowerCase(StringReplace(Trim(ALines[Index]), ' ', '', [rfReplaceAll])).StartsWith(LowerCase(AFormClass) + '=class(') then
    begin
      ClassLine := Index;
      Break;
    end;
  if ClassLine < 0 then
    Exit(False);
  { the section: after "published" (or the class line) to the next visibility word or the end }
  var SectionStart := ClassLine + 1;
  for var Index := ClassLine + 1 to ALines.Count - 1 do
  begin
    var Word := LowerCase(Trim(ALines[Index]));
    if Word = 'published' then
    begin
      SectionStart := Index + 1;
      Break;
    end;
    if (Word = 'end;') or (Word = 'end') then
      Break;
  end;
  AMethodAt := ALines.Count;
  for var Index := SectionStart to ALines.Count - 1 do
  begin
    var Word := LowerCase(Trim(ALines[Index]));
    if (Word = 'end;') or (Word = 'end') or (Word = 'private') or (Word = 'protected') or (Word = 'public') or
      (Word = 'published') or Word.StartsWith('strict ') then
    begin
      AMethodAt := Index;
      Break;
    end;
    if (AFieldAt < 0) and (Word.StartsWith('procedure ') or Word.StartsWith('function ') or
      Word.StartsWith('property ') or Word.StartsWith('constructor ') or Word.StartsWith('destructor ')) then
      AFieldAt := Index;
  end;
  if AFieldAt < 0 then
    AFieldAt := AMethodAt;
  Result := True;
end;

procedure TIdeShell.SyncFormFields(ADesign: TDesign);
begin
  var UnitFile := ChangeFileExt(ADesign.FileName, '.pas');
  if not FileExists(UnitFile) then
    Exit;
  var Lines := TStringList.Create;
  try
    { the editor's text when the unit is open: what the user typed is kept }
    Lines.Text := UnitText(UnitFile);
    var Changed := False;
    var InsertAt, MethodAt: Integer;
    if not FormClassSlots(Lines, ADesign.Designed.FormClassName, InsertAt, MethodAt) then
      Exit;
    var ClassLine := 0;
    for var Index := InsertAt - 1 downto 0 do
      if Pos('=class(', LowerCase(StringReplace(Lines[Index], ' ', '', [rfReplaceAll]))) > 0 then
      begin
        ClassLine := Index;
        Break;
      end;
    var ClassEnd := if MethodAt < Lines.Count then MethodAt else Lines.Count - 1;
    { the fields the class declares - every name of a list too (A, B, C: TButton; one written by hand: it was
      not seen, and the same fields were added again) }
    var DeclaredFields := TStringList.Create;
    DeclaredFields.CaseSensitive := False;
    for var Index := ClassLine to ClassEnd do
    begin
      var Declaration := LowerCase(StringReplace(Lines[Index], ' ', '', [rfReplaceAll]));
      if Pos('//', Declaration) > 0 then
        Declaration := Copy(Declaration, 1, Pos('//', Declaration) - 1);
      var Colon := Pos(':', Declaration);
      if (Colon = 0) or Declaration.StartsWith('procedure') or Declaration.StartsWith('function') or
        Declaration.StartsWith('property') or Declaration.StartsWith('constructor') or Declaration.StartsWith('destructor') then
        Continue;
      for var FieldName in Copy(Declaration, 1, Colon - 1).Split([',']) do
        if FieldName <> '' then
          DeclaredFields.Add(FieldName);
    end;
    var UsesNeeded := TStringList.Create;
    try
      for var Index := 0 to ADesign.Surface.ComponentCount - 1 do
      begin
        var Component := ADesign.Surface.Components[Index];
        if (Component.Name = '') or ADesign.Designer.IsInherited(Component) then
          Continue;
        if DeclaredFields.IndexOf(Component.Name) < 0 then
        begin
          { one field a line (the designer's way) }
          Lines.Insert(InsertAt, '    ' + Component.Name + ': ' + Component.ClassName + ';');
          Inc(InsertAt);
          Changed := True;
        end;
        if (UsesNeeded.IndexOf(Component.UnitName) < 0) and not LowerCase(Lines.Text).Contains(LowerCase(Component.UnitName)) then
          UsesNeeded.Add(Component.UnitName);
      end;
      { the units of those classes: into the first uses clause }
      if UsesNeeded.Count > 0 then
        for var Index := 0 to Lines.Count - 1 do
          if LowerCase(Trim(Lines[Index])).StartsWith('uses') then
          begin
            for var Inner := Index to Lines.Count - 1 do
              if Pos(';', Lines[Inner]) > 0 then
              begin
                var At := Pos(';', Lines[Inner]);
                Lines[Inner] := Copy(Lines[Inner], 1, At - 1) + ', ' + string.Join(', ', UsesNeeded.ToStringArray) +
                  Copy(Lines[Inner], At, MaxInt);
                Changed := True;
                Break;
              end;
            Break;
          end;
    finally
      UsesNeeded.Free;
      DeclaredFields.Free;
    end;
    if Changed then
      SetUnitText(UnitFile, Lines.Text, True);
  finally
    Lines.Free;
  end;
end;
procedure TIdeShell.DesignDefaultAction(Sender: TObject);
begin
  var Design: TDesign := nil;
  for var Open in Designs do
    if Open.Designer = Sender then
      Design := Open;
  if (Design = nil) or (Design.Designer.Selected = nil) then
    Exit;
  var Component: TComponent := Design.Designer.ComponentOf(Design.Designer.Selected);
  { a component editor with verbs: its Edit (Delphi) }
  var Editor := GetComponentEditor(Component, Design.Designer);
  if Assigned(Editor) then
    try
      if Editor.GetVerbCount > 0 then
      begin
        Editor.Edit;
        Exit;
      end;
    finally
      Editor.Free;
    end;
  { the default event: the first of these the component has, a TNotifyEvent }
  var EventName := '';
  for var Candidate in ['OnClick', 'OnChange', 'OnCreate', 'OnShow'] do
  begin
    var Info := GetPropInfo(Component, Candidate);
    if Assigned(Info) and (Info^.PropType^.Kind = tkMethod) and SameText(string(Info^.PropType^.Name), 'TNotifyEvent') then
    begin
      EventName := Candidate;
      Break;
    end;
  end;
  if EventName <> '' then
    CreateEventHandler(Design, Component, EventName);
end;

function TIdeShell.DesignOf(AComponent: TComponent): TDesign;
begin
  Result := nil;
  for var Open in Designs do
    if Assigned(AComponent) and ((AComponent = Open.Surface) or (AComponent.Owner = Open.Surface)) then
      Exit(Open);
end;

procedure TIdeShell.InspectorEventDblClick(ASender: TObject; const AEventName: string);
begin
  if not (Inspector.Component is TComponent) then
    Exit;
  var Component := TComponent(Inspector.Component);
  var Design := DesignOf(Component);
  if Assigned(Design) then
    CreateEventHandler(Design, Component, AEventName);
end;

procedure TIdeShell.InspectorEditorClass(ASender: TObject; AItem: TSCInspectorItem; var AClass: TSCInspectorEditorClass);
begin
  if not (AItem.Instance is TComponent) or (DesignOf(TComponent(AItem.Instance)) = nil) then
    Exit;
  if AItem.Kind = iikEvent then
    AClass := TDesignEventEditor
  { the platform's CSS: a class from the project's sheet, the control's own declarations }
  else if (AItem.Instance is UI.Controls.TControl) and SameText(AItem.Name, 'StyleClass') then
    AClass := TStyleClassEditor
  else if (AItem.Instance is UI.Controls.TControl) and SameText(AItem.Name, 'Style') then
    AClass := TStyleTextEditor;
end;

type
  { the palette's menu: a sort }
  TPaletteSortHolder = class(TComponent)
  public
    Shell: TIdeShell;
    Sort: TIdePaletteSort;
    procedure Click(Sender: TObject);
  end;

procedure TPaletteSortHolder.Click(Sender: TObject);
begin
  Shell.Palette.Sort := Sort;
  Shell.Options.PaletteSort := Ord(Sort);
  Shell.SaveOptions;
end;

function TIdeShell.ConfigurePalette(AShow: Boolean): Vcl.Forms.TForm;
begin
  var Dialog := ModalDialog(PlainCaption(SRes(@SMenuConfigurePalette)), 320, 440);
  var Classes := Palette.AllClasses;
  var Boxes := TListBox.Create(Dialog);
  Boxes.Parent := Dialog;
  Boxes.Align := alClient;
  Boxes.ShowCheckBoxes := True;
  for var ItemClass in Classes do
    Boxes.Items.Add(ItemClass.ClassName).Checked := not Palette.IsHidden(ItemClass);
  DialogButtons(Dialog);
  Result := Dialog;
  if not AShow then
    Exit;
  try
    if Dialog.ShowModal = mrOk then
      for var Index := 0 to High(Classes) do
        Palette.SetHidden(Classes[Index], not Boxes.Items[Index].Checked);
  finally
    Dialog.Free;
  end;
  Result := nil;
end;

procedure TIdeShell.BuildPaletteMenu(APopup: TSCPopupMenu);
begin
  { d7studio's CompPopup: Add to Form (the chosen component, as a double click), Sort > }
  APopup.AddItem(SRes(@SMenuAddToForm), procedure(ASender: TObject)
    begin
      PalettePlace(Palette, Palette.SelectedClass);
    end).Enabled := Assigned(Palette.SelectedClass) and Assigned(LastDesign);
  { Jump to Category >: the pages }
  var Jump := APopup.AddSubmenu(SRes(@SMenuJumpToCategory));
  for var PageName in Palette.PageNames do
  begin
    Jump.AddItem(PageName, ClickWith(PageName, procedure(AName: string) begin Palette.JumpToPage(AName); end));
  end;
  { Add to Favorites (or Remove, on one that is) }
  var Chosen := Palette.SelectedClass;
  APopup.AddItem(SRes(if Palette.IsFavorite(Chosen) then @SMenuRemoveFavorite else @SMenuAddFavorite),
    procedure(ASender: TObject)
    begin
      Palette.SetFavorite(Chosen, not Palette.IsFavorite(Chosen));
    end).Enabled := Assigned(Chosen);
  APopup.AddSeparator;
  var Sorting := APopup.AddSubmenu(SRes(@SPaletteSort));
  var Titles := [SRes(@SPaletteSortPalette), SRes(@SPaletteSortName), SRes(@SPaletteSortRecent),
    SRes(@SPaletteSortMostUsed)];
  for var Index := 0 to High(Titles) do
  begin
    var Holder := TPaletteSortHolder.Create(APopup);
    Holder.Shell := Self;
    Holder.Sort := TIdePaletteSort(Index);
    Sorting.AddItem((if Ord(Palette.Sort) = Index then #$2713 + ' ' else '    ') + Titles[Index], Holder.Click);
  end;
  { a component template: placed, or deleted (its file) }
  var Template := Palette.SelectedTemplate;
  if Template <> '' then
  begin
    APopup.AddItem(SRes(@SMenuAddToForm), procedure(ASender: TObject)
      begin
        PlaceComponentTemplate(LastDesign, Template);
      end).Enabled := Assigned(LastDesign);
    APopup.AddItem(SRes(@SMenuDeleteItem), procedure(ASender: TObject)
      begin
        System.SysUtils.DeleteFile(TPath.Combine(TemplatesFolder, Template + '.form'));
        LoadComponentTemplates;
      end);
  end;
  APopup.AddSeparator;
  APopup.AddItem(SRes(@SMenuConfigurePalette), procedure(ASender: TObject) begin ConfigurePalette; end);
end;

function TIdeShell.AddToRepository(const AFormFile, ATitle: string): Boolean;
begin
  Result := False;
  var UnitFile := ChangeFileExt(AFormFile, '.pas');
  if (Trim(ATitle) = '') or not FileExists(AFormFile) or not FileExists(UnitFile) then
    Exit;
  var Target := TPath.Combine(RepositoryFolder, Trim(ATitle));
  ForceDirectories(Target);
  TFile.Copy(UnitFile, TPath.Combine(Target, ExtractFileName(UnitFile)), True);
  TFile.Copy(AFormFile, TPath.Combine(Target, ExtractFileName(AFormFile)), True);
  Result := True;
end;

{ AText in AList, case ignored }
function IsListed(const AText: string; const AList: TArray<string>): Boolean;
begin
  for var Item in AList do
    if SameText(Item, AText) then
      Exit(True);
  Result := False;
end;

function TIdeShell.RepositoryItems: TArray<string>;
begin
  Result := nil;
  for var Library_ in [RepositoryFolder] + TemplateLibraries do
    if DirectoryExists(Library_) then
      for var Folder in TDirectory.GetDirectories(Library_) do
        if (Length(TDirectory.GetFiles(Folder, '*.form')) > 0) and not IsListed(ExtractFileName(Folder), Result) then
          Result := Result + [ExtractFileName(Folder)];
end;

procedure TIdeShell.ApplyRepositoryChanges(const AOld, AItems: TArray<string>);
begin
  for var Index := 0 to Min(High(AOld), High(AItems)) do
  begin
    var Folder := TPath.Combine(RepositoryFolder, AOld[Index]);
    if not DirectoryExists(Folder) then
      Continue;
    if AItems[Index] = '' then
      TDirectory.Delete(Folder, True)
    else if not SameText(AItems[Index], AOld[Index]) then
      TDirectory.Move(Folder, TPath.Combine(RepositoryFolder, AItems[Index]));
  end;
end;

procedure TIdeShell.RepositoryDialog;
begin
  var Old: TArray<string> := nil;
  if DirectoryExists(RepositoryFolder) then
    for var Folder in TDirectory.GetDirectories(RepositoryFolder) do
      if Length(TDirectory.GetFiles(Folder, '*.form')) > 0 then
        Old := Old + [ExtractFileName(Folder)];
  var Items := Copy(Old);
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdToolsRepository)), 480, 400);
  try
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 12, 452, 300);
    for var Item in Items do
      List.Items.Add(Item);
    { the list's rows: the items not deleted, in order }
    var RowItem := function(ARow: Integer): Integer
      begin
        Result := -1;
        for var Index := 0 to High(Items) do
          if Items[Index] <> '' then
          begin
            if ARow = 0 then
              Exit(Index);
            Dec(ARow);
          end;
      end;
    var Rename := TSCButton.Create(Dialog);
    Rename.Parent := Dialog;
    Rename.Caption := SRes(@SFilesRename);
    Rename.SetBounds(12, 320, 140, 28);
    Rename.OnClick := ToolButtonHandler(procedure
      begin
        var Index := RowItem(List.SelectedIndex);
        if Index < 0 then
          Exit;
        var Name := Items[Index];
        if not SCInputQuery(PlainCaption(SRes(@SFilesRename)), SRes(@SRenameNewName), Name) then
          Exit;
        Name := Trim(Name);
        { a folder's name, not one the list has already }
        if (Name = '') or (Name.IndexOfAny(['\', '/', ':', '*', '?', '"', '<', '>', '|']) >= 0) or
          (not SameText(Name, Items[Index]) and IsListed(Name, Items)) then
          Exit;
        Items[Index] := Name;
        List.Items[List.SelectedIndex].Caption := Name;
      end);
    var Remove := TSCButton.Create(Dialog);
    Remove.Parent := Dialog;
    Remove.Caption := SRes(@SToolRemove);
    Remove.SetBounds(160, 320, 96, 28);
    Remove.OnClick := ToolButtonHandler(procedure
      begin
        var Row := List.SelectedIndex;
        var Index := RowItem(Row);
        if Index < 0 then
          Exit;
        if MessageBoxW(Dialog.Handle, PWideChar(UnicodeString(SRes(@SRepositoryAskDelete, [Items[Index]]))),
          PWideChar(UnicodeString(SRes(@SShellCaption))), MB_YESNO or MB_ICONQUESTION) <> IDYES then
          Exit;
        Items[Index] := '';
        List.Items.Delete(Row);
      end);
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    ApplyRepositoryChanges(Old, Items);
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.RepositoryItemFolder(const ATitle: string): string;
begin
  for var Library_ in [RepositoryFolder] + TemplateLibraries do
  begin
    Result := TPath.Combine(Library_, ATitle);
    if (Library_ <> '') and DirectoryExists(Result) then
      Exit;
  end;
  Result := '';
end;

procedure TIdeShell.LoadTemplateLibraries;
begin
  TemplateLibraries := nil;
  var ListFile := ExtractFilePath(RecentFile) + 'template-libraries.txt';
  if FileExists(ListFile) then
    for var Line in TFile.ReadAllLines(ListFile, TEncoding.UTF8) do
      if Trim(Line) <> '' then
        TemplateLibraries := TemplateLibraries + [Trim(Line)];
end;

procedure TIdeShell.SaveTemplateLibraries;
begin
  ForceDirectories(ExtractFilePath(RecentFile));
  TFile.WriteAllLines(ExtractFilePath(RecentFile) + 'template-libraries.txt', TemplateLibraries, TEncoding.UTF8);
end;

procedure TEditWindow.WindowClose(ASender: TObject; var AAction: TCloseAction);
begin
  AAction := caFree;
end;

function TIdeShell.NewEditWindow(AEditor: TSCCodeEditor): TEditWindow;
begin
  Result := nil;
  if AEditor = nil then
    Exit;
  var Group: TSCSharedEditorGroup := nil;
  for var Index := 0 to AEditor.ComponentCount - 1 do
    if AEditor.Components[Index] is TSCSharedEditorGroup then
      Group := TSCSharedEditorGroup(AEditor.Components[Index]);
  if Group = nil then
  begin
    Group := TSCSharedEditorGroup.Create(AEditor);
    Group.Primary := AEditor;
  end;
  Result := TEditWindow.CreateNew(AEditor);
  Result.Caption := ExtractFileName((AEditor.Parent as TPageTabSheet).Hint);
  Result.Position := poOwnerFormCenter;
  Result.SetBounds(0, 0, 900, 640);
  Result.OnClose := Result.WindowClose;
  Result.View := TSCCodeEditor.Create(Result);
  Result.View.Parent := Result;
  Result.View.Align := alClient;
  Result.View.AssignEditorSettings(AEditor);
  Group.AddView(Result.View);
  Result.View.TextPosition := AEditor.TextPosition;
end;

procedure TIdeShell.LoadNewMenuItems;
begin
  NewMenuItems := nil;
  var ListFile := ExtractFilePath(RecentFile) + 'new-menu.txt';
  if FileExists(ListFile) then
    for var Line in TFile.ReadAllLines(ListFile, TEncoding.UTF8) do
      if Trim(Line) <> '' then
        NewMenuItems := NewMenuItems + [Trim(Line)];
end;

procedure TIdeShell.SaveNewMenuItems;
begin
  if UI.Forms.Application.Unattended then
    Exit;
  ForceDirectories(ExtractFilePath(RecentFile));
  TFile.WriteAllLines(ExtractFilePath(RecentFile) + 'new-menu.txt', NewMenuItems, TEncoding.UTF8);
end;

procedure TIdeShell.CustomizeNewMenu;
begin
  var Items := RepositoryItems;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdFileNewCustomize)), 320, 360);
  try
    var Boxes := TListBox.Create(Dialog);
    Boxes.Parent := Dialog;
    Boxes.Align := alClient;
    Boxes.ShowCheckBoxes := True;
    for var Title in Items do
      Boxes.Items.Add(Title).Checked := IsListed(Title, NewMenuItems);
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    NewMenuItems := nil;
    for var Index := 0 to High(Items) do
      if Boxes.Items[Index].Checked then
        NewMenuItems := NewMenuItems + [Items[Index]];
    SaveNewMenuItems;
    BuildMenu;
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.TemplateLibrariesDialog;
begin
  var Folders := Copy(TemplateLibraries);
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdToolsTemplateLibraries)), 560, 400);
  try
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 12, 532, 300);
    for var Folder in Folders do
      List.Items.Add(Folder);
    var Add := TSCButton.Create(Dialog);
    Add.Parent := Dialog;
    Add.Caption := SRes(@SToolAdd);
    Add.SetBounds(12, 320, 96, 28);
    Add.OnClick := ToolButtonHandler(procedure
      begin
        var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FolderDialog.Options := [fdoPickFolders];
          if FolderDialog.Execute(Dialog.Handle) and not IsListed(FolderDialog.FileName, Folders) then
          begin
            Folders := Folders + [FolderDialog.FileName];
            List.Items.Add(FolderDialog.FileName);
          end;
        finally
          FolderDialog.Free;
        end;
      end);
    var Remove := TSCButton.Create(Dialog);
    Remove.Parent := Dialog;
    Remove.Caption := SRes(@SToolRemove);
    Remove.SetBounds(116, 320, 96, 28);
    Remove.OnClick := ToolButtonHandler(procedure
      begin
        var Index := List.SelectedIndex;
        if (Index < 0) or (Index > High(Folders)) then
          Exit;
        Delete(Folders, Index, 1);
        List.Items.Delete(Index);
      end);
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    TemplateLibraries := Folders;
    SaveTemplateLibraries;
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.UseRepositoryItem(const ATitle: string): TDesign;
begin
  Result := nil;
  var Source := RepositoryItemFolder(ATitle);
  if (FFolder = '') or (Source = '') then
    Exit;
  var Forms := TDirectory.GetFiles(Source, '*.form');
  if Length(Forms) = 0 then
    Exit;
  var OldName := ChangeFileExt(ExtractFileName(Forms[0]), '');
  var OldUnit := ChangeFileExt(Forms[0], '.pas');
  if not FileExists(OldUnit) then
    Exit;
  { its name without the number ("Form1" -> "Form"), the project's next free one }
  var Prefix := OldName;
  while (Prefix <> '') and CharInSet(Prefix[Length(Prefix)], ['0'..'9']) do
    Delete(Prefix, Length(Prefix), 1);
  if Prefix = '' then
    Prefix := 'Unit';
  var NewName := FreeName(Prefix, '.pas');
  { the unit, the class, the form and what is named after them (Form1Def, 'Form1.form'): renamed as a word
    and as the start of one }
  var Renamer := TRegExpr.Create('\b(T?)' + OldName + '([^0-9]|$)');
  try
    var UnitText := Renamer.Replace(TFile.ReadAllText(OldUnit, TEncoding.UTF8), '$1' + NewName + '$2', True);
    var FormText := Renamer.Replace(TFile.ReadAllText(Forms[0], TEncoding.UTF8), '$1' + NewName + '$2', True);
    var Folder := IncludeTrailingPathDelimiter(FFolder);
    TFile.WriteAllText(Folder + NewName + '.pas', UnitText, TEncoding.UTF8);
    TFile.WriteAllText(Folder + NewName + '.form', FormText, TEncoding.UTF8);
    AddToProgram(NewName);
    OpenFolder(FFolder);
    OpenFile(Folder + NewName + '.pas');
    Result := OpenDesign(Folder + NewName + '.form');
  finally
    Renamer.Free;
  end;
end;

{ a Register procedure's RegisterComponents: onto the palette's list, on that page }
procedure IdeRegisterComponents(const APage: string; AComponentClasses: array of TComponentClass);
begin
  for var ComponentClass in AComponentClasses do
    { the page's text may live in the package: copied }
    RegisterFormClasses([TPersistentClass(ComponentClass)], Copy(APage, 1, MaxInt));
end;

function TIdeShell.InstallDesignPackage(const AFileName: string): string;
begin
  Result := '';
  for var Installed in InstalledPackages do
    if SameText(Installed.FileName, AFileName) then
      Exit;
  var Package := Default(TInstalledPackage);
  Package.FileName := AFileName;
  try
    Package.Handle := LoadPackage(AFileName);
  except
    on E: Exception do
      Exit(E.Message);
  end;
  var Table := PRegProcs(GetProcAddress(Package.Handle, 'REGPROCS'));
  if Assigned(Table) then
  begin
    var Before := Classes.RegisterComponentsProc;
    Classes.RegisterComponentsProc := IdeRegisterComponents;
    try
      for var Index := 1 to Table^.Count do
        if Assigned(Table^.Procs[Index].Proc) then
          Table^.Procs[Index].Proc();
    finally
      Classes.RegisterComponentsProc := Before;
    end;
  end;
  InstalledPackages := InstalledPackages + [Package];
  FillPalette;
end;

{ the module a class's code is in }
function ModuleOfClass(AClass: TClass): HMODULE;
var
  Info: Win32.System.Memory.MEMORY_BASIC_INFORMATION;
begin
  Result := 0;
  if Win32.System.Memory.VirtualQuery(Pointer(AClass), @Info, SizeOf(Info)) = SizeOf(Info) then
    Result := HMODULE(Info.AllocationBase);
end;

function TIdeShell.UninstallDesignPackage(const AFileName: string): Boolean;
begin
  Result := False;
  var At := -1;
  for var Index := 0 to High(InstalledPackages) do
    if SameText(InstalledPackages[Index].FileName, AFileName) then
      At := Index;
  if At < 0 then
    Exit;
  var Handle := InstalledPackages[At].Handle;
  { not while a form being designed has one of its components }
  for var Open in Designs do
    for var Index := 0 to Open.Surface.ComponentCount - 1 do
      if ModuleOfClass(Open.Surface.Components[Index].ClassType) = Handle then
        Exit;
  Palette.SetClasses(nil, nil, nil);
  if Inspector.Component <> nil then
    Inspector.Component := nil;
  UnloadPackage(Handle);
  Delete(InstalledPackages, At, 1);
  FillPalette;
  Result := True;
end;

function TIdeShell.ApplyPackageList(const AFiles: TArray<string>; const AEnabled: TArray<Boolean>): string;
begin
  Result := '';
  { gone from the list or unchecked: unloaded }
  for var Installed in Copy(InstalledPackages) do
  begin
    var Wanted := False;
    for var Index := 0 to High(AFiles) do
      if SameText(AFiles[Index], Installed.FileName) and AEnabled[Index] then
        Wanted := True;
    if not Wanted and not UninstallDesignPackage(Installed.FileName) then
      Result := Result + Format(SRes(@SPackagesInUse), [ExtractFileName(Installed.FileName)]) + sLineBreak;
  end;
  { checked: loaded }
  var Disabled: TArray<string> := nil;
  for var Index := 0 to High(AFiles) do
    if AEnabled[Index] then
    begin
      var Failure := InstallDesignPackage(AFiles[Index]);
      if Failure <> '' then
        Result := Result + ExtractFileName(AFiles[Index]) + ': ' + Failure + sLineBreak;
    end
    else
      Disabled := Disabled + [AFiles[Index]];
  Options.DisabledPackages := string.Join(';', Disabled);
  SaveInstalledPackages;
end;

procedure TIdeShell.InstallPackagesDialog;
begin
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdComponentInstallPackages)), 560, 400);
  try
    var Paths: TArray<string> := nil;
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.ShowCheckBoxes := True;
    List.SetBounds(12, 12, 420, 300);
    var AddRow: TProc<string, Boolean> := procedure(AFile: string; AChecked: Boolean)
      begin
        Paths := Paths + [AFile];
        List.Items.Add(ExtractFileName(AFile) + '   ' + ExtractFileDir(AFile));
        List.Items[List.Items.Count - 1].Checked := AChecked;
      end;
    for var Installed in InstalledPackages do
      AddRow(Installed.FileName, True);
    for var Off in Options.DisabledPackages.Split([';']) do
      if Off <> '' then
        AddRow(Off, False);
    var Add := TSCButton.Create(Dialog);
    Add.Parent := Dialog;
    Add.Caption := SRes(@SToolAdd);
    Add.SetBounds(444, 12, 100, 28);
    Add.OnClick := ToolButtonHandler(procedure
      begin
        var FileDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
        try
          FileDialog.Filter := 'lumi packages (*.fpl)|*.fpl';
          if FileDialog.Execute(Handle) then
          begin
            for var Known in Paths do
              if SameText(Known, FileDialog.FileName) then
                Exit;
            AddRow(FileDialog.FileName, True);
          end;
        finally
          FileDialog.Free;
        end;
      end);
    var Remove := TSCButton.Create(Dialog);
    Remove.Parent := Dialog;
    Remove.Caption := SRes(@SToolRemove);
    Remove.SetBounds(444, 46, 100, 28);
    Remove.OnClick := ToolButtonHandler(procedure
      begin
        var At := List.SelectedIndex;
        if (At < 0) or (At > High(Paths)) then
          Exit;
        Delete(Paths, At, 1);
        List.Items.Delete(At);
      end);
    var ShowIt := TSCButton.Create(Dialog);
    ShowIt.Parent := Dialog;
    ShowIt.Caption := PlainCaption(SRes(@SPackagesShowInFolder));
    ShowIt.SetBounds(444, 80, 100, 28);
    ShowIt.OnClick := ToolButtonHandler(procedure
      begin
        var At := List.SelectedIndex;
        if (At >= 0) and (At <= High(Paths)) then
          ShellExecuteW(0, 'open', 'explorer.exe', PWideChar(UnicodeString('/select,"' + Paths[At] + '"')), nil, SW_SHOWNORMAL);
      end);
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    var Enabled: TArray<Boolean> := nil;
    for var Index := 0 to High(Paths) do
      Enabled := Enabled + [List.Items[Index].Checked];
    var Failures := ApplyPackageList(Paths, Enabled);
    if Failures <> '' then
      UI.Dialogs.ShowMessageBox(Failures.TrimRight);
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.SaveInstalledPackages;
begin
  var Files: TArray<string> := nil;
  for var Installed in InstalledPackages do
    Files := Files + [Installed.FileName];
  Options.Packages := string.Join(';', Files);
  SaveOptions;
end;

{ the commands that only read }
function ReadOnlyCommand(const AId: string): Boolean;
begin
  Result := (AId = 'ide.state') or (AId = 'editor.text') or (AId = 'designer.state') or (AId = 'designer.formText') or
    (AId = 'debug.state') or (AId = 'git.status') or (AId = 'messages.list') or (AId = 'ide.insight');
end;

{ MCP (an agent such as the claude CLI, through lumi mcp): the commands it uses most as tools of their own - the
  rest through the commands and call tools }
procedure RegisterIdeMcpTools;
begin
  SetMcpServerInfo('lumiStudio', '0.1.0');
  for var Id in ['ide.state', 'editor.text', 'designer.state', 'designer.formText', 'debug.state', 'git.status',
    'messages.list', 'ide.openFolder', 'ide.openFile', 'editor.setText', 'file.save', 'file.saveAll', 'ide.build',
    'project.compile', 'project.build', 'run.run', 'run.runTests', 'run.reset', 'run.pause', 'run.stepOver',
    'run.traceInto', 'debug.toggleBreakpoint', 'debug.evaluate', 'debug.addWatch', 'debug.setValue', 'designer.select',
    'designer.add', 'designer.setProperty', 'git.commit', 'edit.quickFix', 'editor.findDeclaration', 'editor.findSymbol',
    'ide.optionsPage', 'project.optionsPage'] do
    RegisterMcpTool(Id, ReadOnlyCommand(Id), (Id = 'editor.setText') or (Id = 'git.commit'));
end;

procedure TIdeShell.StartAssistant;
begin
  var Running := AssistantStarted and Terminal.IsAlive;
  ShowTerminal;
  if Running then
    Exit;
  { lumi mcp bound to this IDE (its pid): the claude CLI's MCP server, written where the IDE keeps its own files }
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := ExtractFilePath(ParamStr(0)) + 'lumi.exe';
  var Config := JsonObjectOf(['mcpServers', JsonObjectOf(['lumi', JsonObjectOf(['command', Lumi,
    'args', JsonArrayOf(['mcp', '--pid', IntToStr(GetCurrentProcessId)])])])]);
  var ConfigFile := ExtractFilePath(RecentFile) + 'mcp.json';
  try
    ForceDirectories(ExtractFilePath(ConfigFile));
    TFile.WriteAllText(ConfigFile, Config.ToJSON(False), TEncoding.UTF8);
  finally
    Config.Free;
  end;
  if not Terminal.IsAlive then
    Exit;
  Terminal.SendText('claude --mcp-config "' + ConfigFile + '"' + #13);
  AssistantStarted := True;
end;

procedure TIdeShell.LoadComponentTemplates;
begin
  var Names: TArray<string> := nil;
  if DirectoryExists(TemplatesFolder) then
    for var FileName in TDirectory.GetFiles(TemplatesFolder, '*.form') do
      Names := Names + [ChangeFileExt(ExtractFileName(FileName), '')];
  Palette.TemplateNames := Names;
end;

function TIdeShell.CreateComponentTemplate(ADesign: TDesign; const AName: string): Boolean;
begin
  Result := False;
  var Design := ADesign;
  if (Design = nil) or (Trim(AName) = '') then
    Exit;
  var Text := Design.Designer.SelectionText;
  if Text = '' then
    Exit;
  { the event links stay behind: their handlers are in this form's unit, not in the one it is placed on }
  var Kept: TArray<string> := nil;
  for var Line in Text.Replace(#13#10, #10).Split([#10]) do
  begin
    var Trimmed := Trim(Line);
    var At := Pos('=', Trimmed);
    var IsEvent := Trimmed.StartsWith('On') and (At > 0) and IsValidIdent(Trim(Copy(Trimmed, 1, At - 1))) and
      IsValidIdent(Trim(Copy(Trimmed, At + 1, MaxInt)));
    if not IsEvent then
      Kept := Kept + [Line];
  end;
  ForceDirectories(TemplatesFolder);
  TFile.WriteAllText(TPath.Combine(TemplatesFolder, Trim(AName) + '.form'), string.Join(#10, Kept), TEncoding.UTF8);
  LoadComponentTemplates;
  Result := True;
end;

function TIdeShell.PlaceComponentTemplate(ADesign: TDesign; const AName: string): Boolean;
begin
  Result := False;
  var FileName := TPath.Combine(TemplatesFolder, AName + '.form');
  if (ADesign = nil) or not FileExists(FileName) then
    Exit;
  Result := ADesign.Designer.PasteText(TFile.ReadAllText(FileName, TEncoding.UTF8));
end;

procedure TIdeShell.PaletteTemplate(ASender: TObject; const AName: string);
begin
  PlaceComponentTemplate(LastDesign, AName);
end;

procedure TIdeShell.PaletteDrop(ASender: TObject; AClass: TClass; const AScreenPoint: TPoint);
begin
  if not Assigned(AClass) or not AClass.InheritsFrom(TComponent) then
    Exit;
  { the shown design the point is on }
  var Design: TDesign := nil;
  var X, Y: Single;
  for var Open in Designs do
  begin
    { the design in front: its page the shown one, its form (not its code) showing }
    if not Open.Showing or (Open.Page <> Tabs.ActivePage) then
      Continue;
    var At := Open.Surface.ScreenToPixels(AScreenPoint);
    X := At.X / Open.Surface.Scale / Open.Surface.Zoom;
    Y := At.Y / Open.Surface.Scale / Open.Surface.Zoom;
    if (X >= 0) and (Y >= 0) and (X < Open.Surface.Width) and (Y < Open.Surface.Height) then
    begin
      Design := Open;
      Break;
    end;
  end;
  if (Design = nil) or (Design.IsDataModule and AClass.InheritsFrom(UI.Controls.TControl)) then
    Exit;
  Design.Designer.PlaceClass := nil;
  if AClass.InheritsFrom(UI.Controls.TControl) then
  begin
    { the innermost control there that takes children (a panel, a group box), else the form }
    var Into: UI.Controls.TControl := nil;
    var Under := Design.Surface.ControlAt(X, Y);
    while Assigned(Under) and (Under <> Design.Surface) do
    begin
      if Under.AcceptsControls then
      begin
        Into := Under;
        Break;
      end;
      Under := Under.Parent;
    end;
    var LeftAt := X;
    var TopAt := Y;
    var Walk := Into;
    while Assigned(Walk) and (Walk <> Design.Surface) do
    begin
      LeftAt := LeftAt - Walk.Left;
      TopAt := TopAt - Walk.Top;
      Walk := Walk.Parent;
    end;
    Design.Designer.AddControl(UI.Controls.TControlClass(AClass), Into, LeftAt, TopAt);
  end
  else
    Design.Designer.AddComponent(TComponentClass(AClass), X, Y);
end;

procedure TIdeShell.PaletteMenu(ASender: TObject; AX, AY: Integer);
begin
  var Panel := PanelById('palette');
  if Assigned(Panel) then
    ShowPanelMenu(Panel, Point(AX, AY));
end;

procedure TIdeShell.PalettePick(ASender: TObject; AClass: TClass);
begin
  if (LastDesign = nil) or not Assigned(AClass) or not AClass.InheritsFrom(TComponent) then
    Exit;
  if LastDesign.IsDataModule and AClass.InheritsFrom(UI.Controls.TControl) then
    Exit;
  { a control, or a non-visual component (a tile on the form) }
  LastDesign.Designer.PlaceClass := TComponentClass(AClass);
  Palette.Used(AClass);
end;

{ an event's parameters as its declaration has them - '(Sender: TObject; var Key: Word; Shift: TShiftState)' -
  read from the event property's RTTI ('' when AInstance has no such event); X, Y: Single as one group }
function EventParamText(AInstance: TObject; const AEventName: string): string;
begin
  Result := '';
  if AInstance = nil then
    Exit;
  var Info := GetPropInfo(AInstance, AEventName);
  if (Info = nil) or (Info^.PropType^.Kind <> tkMethod) then
    Exit;
  var Data := GetTypeData(Info^.PropType);
  var At := PByte(@Data^.ParamList[0]);
  var Groups: TArray<string> := nil;
  var GroupHead := '';
  var GroupNames := '';
  for var Index := 1 to Data^.ParamCount do
  begin
    var Flags := TParamFlags(Pointer(At)^);
    Inc(At, SizeOf(TParamFlags));
    var ParamName := string(PShortString(At)^);
    Inc(At, Length(PShortString(At)^) + 1);
    var TypeName := string(PShortString(At)^);
    Inc(At, Length(PShortString(At)^) + 1);
    if (Flags * [pfHidden, pfSelf, pfVmt, pfHigh, pfResult] <> []) or ParamName.StartsWith('$') then
      Continue;
    var Modifier := if pfVar in Flags then 'var ' else if pfOut in Flags then 'out ' else
      if (pfConst in Flags) or (pfConstRef in Flags) then 'const ' else '';
    if pfArray in Flags then
      TypeName := 'array of ' + TypeName;
    var Head := Modifier + '|' + TypeName;
    if (GroupNames <> '') and (Head = GroupHead) then
      GroupNames := GroupNames + ', ' + ParamName
    else
    begin
      if GroupNames <> '' then
        Groups := Groups + [Copy(GroupHead, 1, Pos('|', GroupHead) - 1) + GroupNames + ': ' +
          Copy(GroupHead, Pos('|', GroupHead) + 1, MaxInt)];
      GroupHead := Head;
      GroupNames := ParamName;
    end;
  end;
  if GroupNames <> '' then
    Groups := Groups + [Copy(GroupHead, 1, Pos('|', GroupHead) - 1) + GroupNames + ': ' +
      Copy(GroupHead, Pos('|', GroupHead) + 1, MaxInt)];
  Result := '(' + string.Join('; ', Groups) + ')';
end;

procedure TIdeShell.CreateEventHandler(ADesign: TDesign; AComponent: TComponent; const AEventName: string;
  const AMethodName: string);
begin
  var Design := ADesign;
  var Component := AComponent;
  var EventName := AEventName;
  var Key := (Component.Name + '.') + EventName;
  var MethodName := AMethodName;
  if MethodName = '' then
    MethodName := Design.Designed.Events.Values[Key];
  if MethodName = '' then
    MethodName := (if Component = Design.Surface then 'Form' else Component.Name) + Copy(EventName, 3, MaxInt);
  var FormClass := Design.Designed.FormClassName;
  var UnitFile := ChangeFileExt(Design.FileName, '.pas');
  if not FileExists(UnitFile) then
    Exit;
  { the event's own parameters (OnKeyDown: var Key: Word; Shift: TShiftState), as Delphi writes them }
  var Params := EventParamText(Component, EventName);
  if Params = '' then
    Params := '(Sender: TObject)';
  var Lines := TStringList.Create;
  var BodyLine := -1;
  var UnitBefore := UnitText(UnitFile);
  var FormBefore := Design.Designer.Save;
  try
    Lines.Text := UnitBefore;
    var Text := LowerCase(Lines.Text);
    { the declaration, under published in the form class }
    var FieldAt, MethodAt: Integer;
    if not Text.Contains(LowerCase('procedure ' + MethodName + '(')) and FormClassSlots(Lines, FormClass, FieldAt, MethodAt) then
      Lines.Insert(MethodAt, '    procedure ' + MethodName + Params + ';');
    { the body: there already, or new before initialization (or the unit's end) }
    for var Index := 0 to Lines.Count - 1 do
      if LowerCase(Trim(Lines[Index])).StartsWith(LowerCase('procedure ' + FormClass + '.' + MethodName + '(')) then
        BodyLine := Index;
    if BodyLine < 0 then
    begin
      var InsertAt := Lines.Count - 1;
      for var Index := Lines.Count - 1 downto 0 do
      begin
        var Trimmed := LowerCase(Trim(Lines[Index]));
        if (Trimmed = 'initialization') or (Trimmed = 'end.') then
          InsertAt := Index;
        if Trimmed = 'initialization' then
          Break;
      end;
      Lines.Insert(InsertAt, 'procedure ' + FormClass + '.' + MethodName + Params + ';');
      Lines.Insert(InsertAt + 1, 'begin');
      Lines.Insert(InsertAt + 2, '');
      Lines.Insert(InsertAt + 3, 'end;');
      Lines.Insert(InsertAt + 4, '');
      BodyLine := InsertAt;
    end;
    { the unit open first (it reads the file), then the new code into its text }
    OpenFile(UnitFile);
    SetUnitText(UnitFile, Lines.Text, False);
  finally
    Lines.Free;
  end;
  { the form file: the event's handler }
  Design.Designed.Events.Values[Key] := MethodName;
  Design.Modified := True;
  { one undo step: the form and the code written for it }
  AddUnitUndoStep(Design, FormBefore, UnitBefore, UnitText(UnitFile));
  { the caret in the body }
  var Editor := EditorForFile(UnitFile);
  if Assigned(Editor) then
  begin
    Editor.TextPosition := GetPosition(2, BodyLine + 2);
    Editor.SetFocus;
  end;
end;
procedure TIdeShell.DesignChanged(Sender: TObject);
begin
  for var Open in Designs do
    if Open.Designer = Sender then
    begin
      Open.Modified := True;
      LastDesign := Open;
      { the text before this change, to undo (a hundred steps) }
      if not RemakingDesign and Assigned(Open.UndoTexts) then
      begin
        var Now := Open.Designer.Save;
        if Now <> Open.SavedText then
        begin
          Open.UndoTexts.Add(Open.SavedText);
          if Open.UndoTexts.Count > 100 then
            Open.UndoTexts.Delete(0);
          Open.RedoTexts.Clear;
          Open.SavedText := Now;
        end;
      end;
      { the title bar shows the form's caption and size }
      if Assigned(Open.Backdrop) then
        Open.Backdrop.Redraw;
    end;
  RefreshStructure;
end;

function TIdeShell.OpenFile(const AFileName: string): TSCCodeEditor;
begin
  { a form file opens in the designer }
  if SameText(ExtractFileExt(AFileName), '.form') then
  begin
    OpenDesign(AFileName);
    Exit(nil);
  end;
  { the file's tab when it is open already }
  for var Index := 0 to Tabs.PageCount - 1 do
    if SameText(Tabs.Pages[Index].Hint, AFileName) then
    begin
      Tabs.ActivePage := Tabs.Pages[Index];
      var OnPage := DesignOnPage(Tabs.Pages[Index]);
      if Assigned(OnPage) then
        OnPage.Showing := False;
      PlaceDesigns;
      Exit(TSCCodeEditor(Tabs.Pages[Index].Controls[0]));
    end;
  var Page := Tabs.AddTab(ExtractFileName(AFileName));
  Page.Hint := AFileName;
  Result := TSCCodeEditor.Create(Self);
  Result.Parent := Page;
  Result.Align := alClient;
  var Language := HighlighterFor(AFileName);
  if Language <> '' then
    Result.SetLanguage(Language);
  Result.LoadFromFile(AFileName);
  { Line Endings: the new lines as most of the file's; mixed ones made the same when the option says so }
  var MixedEndings, AnyEnding: Boolean;
  var FileEnding := LineEndingOf(Result, MixedEndings, AnyEnding);
  if AnyEnding then
    Result.Lines.LineBreak := FileEnding;
  if MixedEndings and Options.UnifyLineEndings then
  begin
    SetLineEnding(Result, FileEnding);
    Result.Modified := True;
  end;
  GitMarkLines(Result, AFileName);
  Result.OnCompletionProposalExecute := CompletionExecute;
  { the editing aids Delphi has on: a ( [ ' closes itself, begin gets its end }
  Result.MatchingPairs.AutoComplete := True;
  Result.OnKeyUp := EditorKeyUp;
  Result.OnChange := EditorChanged;
  Result.OnHoverInfo := EditorHoverInfo;
  Result.OnLightBulbClick := EditorLightBulbClick;
  Result.OnCaretChanged := EditorCaretChanged;
  Result.QuickFixHint := PlainCaption(SRes(@SQuickFix)) + ': Alt+Enter';
  Result.OnCompletionProposalInserted := CompletionInserted;
  Result.OnCustomLineColors := EditorLineColors;
  Result.OnContextPopup := EditorContextPopup;
  Result.MinimapVisible := EditorsMinimap;
  Result.WordWrapActive := EditorsWordWrap;
  ApplyEditorOptions(Result, AFileName);
  ApplySearchOptions(Result);
  RefreshCodeLens(Result, AFileName);
  RefreshParameterHints(Result, AFileName);
  ApplyStickyScroll(Result);
  { a Markdown file: its preview beside it, following the text }
  if SameText(ExtractFileExt(AFileName), '.md') then
  begin
    var Preview := TMarkdownViewer.Create(Page);
    Preview.Parent := Page;
    Preview.Align := alRight;
    Preview.Width := 420;
    Preview.Markdown := Result.Text;
    Preview.Name := 'MarkdownPreview';
    Preview.OnLinkClick := MarkdownLinkClick;
  end;
  if SameText(ExtractFileExt(AFileName), '.pas') or SameText(ExtractFileExt(AFileName), '.dpr') then
    Result.OnCustomTokenAttribute := EditorTokenColor;
  if SameText(ExtractFileExt(AFileName), '.pas') or SameText(ExtractFileExt(AFileName), '.dpr') then
  begin
    var Bar := TNavBar.Create(Self);
    Bar.Shell := Self;
    Bar.Editor := Result;
    Bar.FileName := AFileName;
    Bar.Panel := TSCPanel.Create(Bar);
    Bar.Panel.Parent := Page;
    Bar.Panel.Align := alTop;
    Bar.Panel.Height := 28;
    Bar.Types := TComboBox.Create(Bar);
    Bar.Types.Parent := Bar.Panel;
    Bar.Types.Align := alLeft;
    Bar.Types.Width := 260;
    Bar.Types.OnChange := Bar.TypesChange;
    Bar.Members := TComboBox.Create(Bar);
    Bar.Members.Parent := Bar.Panel;
    Bar.Members.Align := alClient;
    Bar.Members.OnChange := Bar.MembersChange;
    NavBars := NavBars + [Bar];
    UpdateNavBar(Bar);
  end;
  Tabs.ActivePage := Page;
  PlaceDesigns;
  { Delphi's: a unit's code has nothing to inspect (the editor is the IDE's own control) }
  if DesignOnPage(Page) = nil then
    Inspector.Component := nil;
  Log(SRes(@SLogOpen, [ExtractFileName(AFileName)]));
end;

function TIdeShell.ActiveEditor: TSCCodeEditor;
begin
  var Page := Tabs.ActivePage;
  Result := if Assigned(Page) and (Page.ControlCount > 0) and (Page.Controls[0] is TSCCodeEditor) then
    TSCCodeEditor(Page.Controls[0]) else nil;
end;

procedure TIdeShell.SaveActive;
begin
  { the unit and its form together, as Delphi saves them }
  var Design := DesignOnPage(Tabs.ActivePage);
  var Editor := ActiveEditor;
  if Assigned(Editor) then
    RemoveEmptyHandlers(Editor, Tabs.ActivePage.Hint);
  if Assigned(Design) and Design.Modified then
    SaveDesign(Design);
  if not Assigned(Editor) then
    Exit;
  FormatOnSave(Editor, Tabs.ActivePage.Hint);
  Editor.SaveToFile(Tabs.ActivePage.Hint);
  { the counts again (the saved code is what they count) }
  RefreshCodeLens(Editor, Tabs.ActivePage.Hint);
  RefreshParameterHints(Editor, Tabs.ActivePage.Hint);
  Log(SRes(@SLogSave, [ExtractFileName(Tabs.ActivePage.Hint)]));
  GitRefresh;
  if SameText(Tabs.ActivePage.Hint, WelcomeUserFile) then
    FillWelcome;
end;

{ lumi build <folder> --json: the build's result and its diagnostics }
type
  { Delphi's Compiling window: what the compiler does, as lumi --progress tells it (lines handed over from
    the build's thread, read on a timer) }
  TBuildWatch = class(TComponent)
  public
    Shell: TIdeShell;
    Dialog: Vcl.Forms.TForm;
    StateLabel, UnitsLabel, LinesLabel, HintsLabel, WarningsLabel, ErrorsLabel, TimeLabel: TSCLabel;
    Button: TSCButton;
    { how far: the units compiled against the project's own (its .pas files and the program) }
    Progress: TProgressBar;
    ExpectedUnits: Integer;
    Timer: UI.Timers.TTimer;
    Incoming: TThreadList;
    ProcessId: Cardinal;
    Started: TDateTime;
    UnitCount, HintCount, WarningCount, ErrorCount: Integer;
    TotalLines: string;
    Finished, Cancelled, Closing: Boolean;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { a line from the build's thread }
    procedure Add(const ALine: string);
    procedure Take(const ALine: string);
    procedure Take2(const ALine: string);
    procedure Tick(Sender: TObject);
    procedure ButtonClick(Sender: TObject);
    procedure CloseOnSuccessClick(Sender: TObject);
    procedure ShowCounts;
  end;

constructor TBuildWatch.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Incoming := TThreadList.Create;
  Started := Now;
end;

destructor TBuildWatch.Destroy;
begin
  Incoming.Free;
  inherited Destroy;
end;

procedure TBuildWatch.Add(const ALine: string);
begin
  { a heap string of its own (NewStr gives nil for an empty line) }
  var Item: PString;
  New(Item);
  Item^ := ALine;
  var List := Incoming.LockList;
  try
    List.Add(Item);
  finally
    Incoming.UnlockList;
  end;
end;

{ "Compiling X", "N lines compiled, ...", "file(l,c) Error: ..." }
procedure TBuildWatch.Take(const ALine: string);
begin
  { -vq: a message number first, "(3104) Compiling X" }
  var Text := ALine;
  if Text.StartsWith('(') and (Pos(') ', Text) > 0) then
    Text := Copy(Text, Pos(') ', Text) + 2, MaxInt);
  Take2(Text);
end;

procedure TBuildWatch.Take2(const ALine: string);
begin
  if ALine.StartsWith('Compiling ') then
  begin
    Inc(UnitCount);
    StateLabel.Caption := Format(SRes(@SBuildCurrent), [ExtractFileName(Trim(Copy(ALine, 11, MaxInt)))]);
  end
  else if Pos(' lines compiled', ALine) > 0 then
    TotalLines := Trim(Copy(ALine, 1, Pos(' lines compiled', ALine) - 1))
  else if (Pos(' Error: ', ALine) > 0) or (Pos(' Fatal: ', ALine) > 0) then
    Inc(ErrorCount)
  else if Pos(' Warning: ', ALine) > 0 then
    Inc(WarningCount)
  else if (Pos(' Hint: ', ALine) > 0) or (Pos(' Note: ', ALine) > 0) then
    Inc(HintCount);
end;

procedure TBuildWatch.ShowCounts;
begin
  { the values only: their names stand beside them }
  UnitsLabel.Caption := IntToStr(UnitCount);
  LinesLabel.Caption := if TotalLines = '' then '-' else FormatFloat('#,##0', StrToIntDef(TotalLines, 0));
  TimeLabel.Caption := FormatFloat('0.0', (Now - Started) * SecsPerDay) + 's';
  HintsLabel.Caption := IntToStr(HintCount);
  WarningsLabel.Caption := IntToStr(WarningCount);
  ErrorsLabel.Caption := IntToStr(ErrorCount);
  { below the end until the build is over (linking, the forms' check follow the last unit) }
  if Assigned(Progress) and not Finished then
    Progress.Position := Min(95, (UnitCount * 100) div System.Math.Max(1, ExpectedUnits));
end;

procedure TBuildWatch.Tick(Sender: TObject);
begin
  var Lines: TArray<string> := nil;
  var List := Incoming.LockList;
  try
    for var Index := 0 to List.Count - 1 do
    begin
      Lines := Lines + [PString(List[Index])^];
      Dispose(PString(List[Index]));
    end;
    List.Clear;
  finally
    Incoming.UnlockList;
  end;
  for var Line in Lines do
    Take(Line);
  if not Closing then
    ShowCounts;
  if Finished and not Closing then
  begin
    Closing := True;
    Timer.Enabled := False;
    var Ok := Shell.LastBuildOk;
    { the final counts: the report's, as the error list shows them }
    if not Cancelled then
    begin
      HintCount := 0;
      WarningCount := 0;
      ErrorCount := 0;
      for var Diagnostic in Shell.FDiagnostics do
        { the compiler's closing "There were N errors" is not one more }
        if Diagnostic.Message.StartsWith('(10026)') then
          Continue
        else if SameText(Diagnostic.Severity, 'error') or SameText(Diagnostic.Severity, 'fatal') then Inc(ErrorCount)
        else if SameText(Diagnostic.Severity, 'warning') then Inc(WarningCount)
        else Inc(HintCount);
      ShowCounts;
    end;
    StateLabel.Caption := if Cancelled then SRes(@SBuildCancelled) else if Ok then SRes(@SBuildDone) else
      Format(SRes(@SBuildFailedCount), [ErrorCount]);
    Button.Caption := SRes(@SDialogOk);
    if Ok and not Cancelled then
      Progress.Position := 100;
    if Cancelled or (Ok and Shell.Options.CloseOnSuccess) then
      Dialog.ModalResult := mrOk;
  end;
end;

procedure TBuildWatch.ButtonClick(Sender: TObject);
begin
  if Finished then
  begin
    Dialog.ModalResult := mrOk;
    Exit;
  end;
  { cancel: lumi and the compiler under it }
  Cancelled := True;
  if ProcessId <> 0 then
  begin
    var Ignored := '';
    RunCommand('taskkill', ['/F', '/T', '/PID', IntToStr(ProcessId)], Ignored, [poNoConsole]);
  end;
end;

procedure TBuildWatch.CloseOnSuccessClick(Sender: TObject);
begin
  Shell.Options.CloseOnSuccess := TSCCheckBox(Sender).Checked;
  Shell.SaveOptions;
end;

procedure TIdeShell.BuildProject(const ACommand: string);
begin
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := 'E:\ide\platform\bin\lumi.exe';
  Log(SRes(@SLogBuild, [ExtractFileName(FFolder)]));
  var Report := '';
  var Folder := FFolder;
  if UI.Forms.Application.Unattended or not Options.ShowBuildProgress then
    RunCommand(Lumi, if BuildForDebugging then [ACommand, Folder, '--json', '--debug'] else [ACommand, Folder, '--json'], Report, [poNoConsole])
  else
  begin
    { Delphi's Compiling window: the build runs beside it, telling each unit (lumi --progress) }
    var Dialog := ModalDialog(SRes(@SBuildCompiling), 420, 270);
    var Watch := TBuildWatch.Create(Dialog);
    try
      Watch.Shell := Self;
      Watch.Dialog := Dialog;
      var NewLabel := function(ALeft, ATop, AWidth: Integer; ARight: Boolean): TSCLabel
        begin
          Result := TSCLabel.Create(Dialog);
          Result.Parent := Dialog;
          Result.AutoSize := False;
          if ARight then
            Result.Alignment := taRightJustify;
          Result.SetBounds(ALeft, ATop, AWidth, 20);
        end;
      { the project, then what the compiler is doing in larger type }
      NewLabel(20, 16, 380, False).Caption := SRes(@SBuildProject) + ': ' +
        ExtractFileName(ExcludeTrailingPathDelimiter(Folder));
      Watch.StateLabel := NewLabel(20, 42, 380, False);
      Watch.StateLabel.Height := 26;
      Watch.StateLabel.Font.Size := 12;
      Watch.StateLabel.Font.Style := [TFontStyle.fsBold];
      Watch.StateLabel.Caption := SRes(@SBuildCompiling) + '...';
      Watch.Progress := TProgressBar.Create(Dialog);
      Watch.Progress.Parent := Dialog;
      Watch.Progress.ShowText := True;
      Watch.Progress.SetBounds(20, 76, 380, 20);
      Watch.ExpectedUnits := Length(SearchFiles('*.pas;*.dpr', Folder)) + 1;
      { two columns of name and number: units, lines, time | hints, warnings, errors }
      var Names := [SRes(@SBuildUnits), SRes(@SBuildLines), SRes(@SBuildElapsed), SRes(@SBuildHints),
        SRes(@SBuildWarnings), SRes(@SBuildErrors)];
      var Values: TArray<TSCLabel> := nil;
      for var Index := 0 to 5 do
      begin
        var Column := Index div 3;
        var Top := 112 + (Index mod 3) * 24;
        NewLabel(20 + Column * 200, Top, 90, False).Caption := Names[Index];
        Values := Values + [NewLabel(110 + Column * 200, Top, 80, True)];
      end;
      Watch.UnitsLabel := Values[0];
      Watch.LinesLabel := Values[1];
      Watch.TimeLabel := Values[2];
      Watch.HintsLabel := Values[3];
      Watch.WarningsLabel := Values[4];
      Watch.ErrorsLabel := Values[5];
      Watch.ShowCounts;
      { the button row: the option at the left, the button at the right }
      var Bar := TSCPanel.Create(Dialog);
      Bar.Parent := Dialog;
      Bar.Align := alBottom;
      Bar.Height := 48;
      var CloseOnSuccess := TSCCheckBox.Create(Dialog);
      CloseOnSuccess.Parent := Bar;
      CloseOnSuccess.Caption := SRes(@SBuildCloseOnSuccess);
      CloseOnSuccess.Checked := Options.CloseOnSuccess;
      CloseOnSuccess.SetBounds(16, 12, 260, 24);
      CloseOnSuccess.OnClick := Watch.CloseOnSuccessClick;
      Watch.Button := TSCButton.Create(Dialog);
      Watch.Button.Parent := Bar;
      Watch.Button.Caption := SRes(@SDialogCancel);
      Watch.Button.SetBounds(Dialog.ClientWidth - 100, 10, 84, 28);
      Watch.Button.OnClick := Watch.ButtonClick;
      Dialog.ActiveControl := Watch.Button;
      Watch.Timer := UI.Timers.TTimer.Create(Dialog);
      Watch.Timer.Interval := 100;
      Watch.Timer.OnTimer := Watch.Tick;
      Watch.Timer.Enabled := True;
      var Worker := TThread.CreateAnonymousThread(
        procedure
        begin
          var Collected := TStringBuilder.Create;
          var Process := TProcess.Create(nil);
          try
            try
              Process.Executable := Lumi;
              Process.Parameters.Add(ACommand);
              Process.Parameters.Add(Folder);
              Process.Parameters.Add('--json');
              Process.Parameters.Add('--progress');
              if BuildForDebugging then
                Process.Parameters.Add('--debug');
              Process.Options := [poUsePipes, poStderrToOutPut, poNoConsole];
              Process.Execute;
              Watch.ProcessId := Process.ProcessID;
              var Pending: RawByteString := '';
              var Chunk: array[0..4095] of Byte;
              repeat
                var Count := Process.Output.Read(Chunk, SizeOf(Chunk));
                if Count > 0 then
                begin
                  var Part: RawByteString;
                  SetString(Part, PAnsiChar(@Chunk[0]), Count);
                  Pending := Pending + Part;
                  while Pos(#10, Pending) > 0 do
                  begin
                    var Line := UTF8Decode(TrimRight(Copy(Pending, 1, Pos(#10, Pending) - 1)));
                    Delete(Pending, 1, Pos(#10, Pending));
                    if Line.StartsWith('progress: ') then
                      Watch.Add(Copy(Line, 11, MaxInt))
                    else
                      Collected.Append(Line).Append(#10);
                  end;
                end
                else if not Process.Running then
                  Break;
              until False;
              Collected.Append(UTF8Decode(Pending));
              Process.WaitOnExit;
            except
            end;
          finally
            Process.Free;
            Report := Collected.ToString;
            Collected.Free;
          end;
          UI.Forms.Queue(
            procedure
            begin
              { the result first, then the window says it }
              ApplyBuildReport(Report);
              Watch.Finished := True;
            end);
        end);
      Worker.FreeOnTerminate := False;
      Worker.Start;
      Dialog.ShowModal;
      Worker.WaitFor;
      Worker.Free;
      { the queued result may not have run while the window closed: once more }
      if not Watch.Finished then
        ApplyBuildReport(Report);
      if Watch.Cancelled then
        Log(SRes(@SBuildCancelled));
    finally
      Dialog.Free;
    end;
    Exit;
  end;
  ApplyBuildReport(Report);
end;

procedure TIdeShell.ApplyBuildReport(const AReport: string);
begin
  var Report := AReport;
  FDiagnostics := [];
  Errors.Items.Clear;
  LastBuildOk := False;
  var Start := Pos('{', Report);
  if Start = 0 then
  begin
    Log(SRes(@SLogBuildUnreadable, [Trim(Report)]));
    Exit;
  end;
  var Root := TJsonObject.Parse(Copy(Report, Start, MaxInt)) as TJsonObject;
  try
    LastBuildOk := Root.B['ok'];
    LastOutput := Root.S['output'];
    var List := Root.A['diagnostics'];
    for var Index := 0 to List.Count - 1 do
    begin
      var Item := List.O[Index];
      var Diagnostic: TDiagnostic;
      Diagnostic.FileName := Item.S['file'];
      Diagnostic.Line := Item.I['line'];
      Diagnostic.Column := Item.I['column'];
      Diagnostic.Severity := Item.S['severity'];
      Diagnostic.Message := Item.S['message'];
      Diagnostic.Code := Item.S['code'];
      FDiagnostics := FDiagnostics + [Diagnostic];
    end;
  finally
    Root.Free;
  end;
  Log(if LastBuildOk then SRes(@SLogBuildOk) else SRes(@SLogBuildFailed, [Length(FDiagnostics)]));
  Notify(if LastBuildOk then SRes(@SLogBuildOk) else SRes(@SLogBuildFailed, [Length(FDiagnostics)]));
  MarkDiagnostics(FDiagnostics);
  RefillErrors;
  { the error list's tab: its counts }
  var ErrorsHost := HostOfPanel('errors');
  if Assigned(ErrorsHost) then
    for var Index := 0 to ErrorsHost.Docking.PanelCount - 1 do
      if ErrorsHost.Docking.Panels[Index].PanelId = 'errors' then
        ErrorsHost.Docking.Panels[Index].Title := ErrorsTitle;
  { a failed build brings the error list forward (Delphi's Messages slide out) }
  if not LastBuildOk then
    ShowBottomPanel('errors');
end;

{ the active tab closed - a changed file asked about first; False when cancelled }
function TIdeShell.CloseActive: Boolean;
begin
  Result := True;
  var Page := Tabs.ActivePage;
  if Page = nil then
    Exit;
  var Design := DesignOnPage(Page);
  var Editor := ActiveEditor;
  var Changed := (Assigned(Design) and Design.Modified) or (Assigned(Editor) and Editor.Modified);
  if Changed and not UI.Forms.Application.Unattended then
    case MessageBoxW(Handle, PWideChar(UnicodeString(SRes(@SAskSave, [ExtractFileName(Page.Hint)]))),
      PWideChar(UnicodeString(SRes(@SShellCaption))), MB_YESNOCANCEL or MB_ICONQUESTION) of
      IDYES: SaveActive;
      IDCANCEL: Exit(False);
    end;
  if Assigned(Design) then
  begin
    Inspector.Component := nil;
    var Kept: TArray<TDesign> := nil;
    for var Open in Designs do
      if Open <> Design then
        Kept := Kept + [Open];
    Designs := Kept;
    if LastDesign = Design then
      LastDesign := nil;
    Design.Free;
  end
  ;
  if Assigned(Editor) and (Inspector.Component = Editor) then
    Inspector.Component := nil;
  if Page = WelcomeTab then
  begin
    { File > Close: a pinned tab does not close }
    Tabs.PinTab(Tabs.TabIndex, False);
    WelcomeTab := nil;
    Welcome := nil;
  end;
  Tabs.CloseTab(Tabs.TabIndex);
  StructureSignature := '';
  PlaceDesigns;
  if Assigned(ActiveDesign) then
  begin
    LastDesign := ActiveDesign;
    RefreshStructure;
  end
  else if Assigned(ActiveEditor) then
    RefreshCodeStructure
  else
    Structure.RootNodes.Clear;
end;

procedure TIdeShell.CloseAll;
begin
  while Tabs.PageCount > 0 do
    if not CloseActive then
      Exit;
end;

procedure TIdeShell.SaveActiveAs;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var SaveDialog := UI.Dialogs.TFileSaveDialog.Create(nil);
  try
    SaveDialog.InitialDir := ExtractFilePath(Tabs.ActivePage.Hint);
    SaveDialog.FileName := ExtractFileName(Tabs.ActivePage.Hint);
    if not SaveDialog.Execute(Handle) then
      Exit;
    Editor.SaveToFile(SaveDialog.FileName);
    Tabs.ActivePage.Hint := SaveDialog.FileName;
    Tabs.ActivePage.Caption := ExtractFileName(SaveDialog.FileName);
    Log(SRes(@SLogSave, [ExtractFileName(SaveDialog.FileName)]));
    OpenFolder(FFolder);
  finally
    SaveDialog.Free;
  end;
end;

{ Unit1.pas, Unit2.pas, ...: the first name free in the project folder }
function TIdeShell.FreeName(const APrefix, AExtension: string): string;
begin
  var Number := 1;
  while FileExists(IncludeTrailingPathDelimiter(FFolder) + APrefix + IntToStr(Number) + AExtension) do
    Inc(Number);
  Result := APrefix + IntToStr(Number);
end;

procedure TIdeShell.NewUnit;
begin
  var Name := FreeName('Unit', '.pas');
  var Path := IncludeTrailingPathDelimiter(FFolder) + Name + '.pas';
  WriteSourceFile(Path, 'unit ' + Name + ';' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak + 'end.' + sLineBreak);
  OpenFolder(FFolder);
  OpenFile(Path);
end;

{ the project's program (lumi.json "main"): AUnitName in its uses, UI.FormFile too,
  and the form check at the start of its block (the build runs the program with
  --formcheck: it checks its forms and does nothing else) }
function TIdeShell.ProjectMainFile: string;
begin
  Result := '';
  var ProjectFile := IncludeTrailingPathDelimiter(FFolder) + 'lumi.json';
  if (FFolder = '') or not FileExists(ProjectFile) then
    Exit;
  var Project := TJsonObject.Parse(TFile.ReadAllText(ProjectFile, TEncoding.UTF8)) as TJsonObject;
  try
    Result := IncludeTrailingPathDelimiter(FFolder) + Project.S['main'];
  finally
    Project.Free;
  end;
end;

function TIdeShell.NewItemIds: TArray<string>;
begin
  Result := nil;
  for var Id in ['file.new.vclApp', 'file.new.consoleApp', 'file.new.form', 'file.new.unit', 'file.new.frame', 'file.new.dataModule', 'file.new.package', 'file.new.testProject',
    'file.new.testCase'] do
    if Assigned(FindCommand(Id)) and Assigned(ActionFor(Id)) then
      Result := Result + [Id];
end;

var
  { Delphi's shortcuts of the commands a keymap changes, kept the first time one does }
  GDelphiShortcuts: TStringList;

procedure TIdeShell.ApplyKeymap(const AKeymap: string);
const
  { Visual Studio's keys for the commands (id=shortcut; empty: no key - a Delphi key Visual Studio gives to another) }
  VisualStudio: array[0..17] of string = ('run.run=F5', 'run.withoutDebugging=Ctrl+F5', 'run.reset=Shift+F5',
    'run.stepOver=F10', 'run.traceInto=F11', 'run.untilReturn=Shift+F11', 'run.toggleBreakpoint=F9',
    'run.toCursor=Ctrl+F10', 'project.build=Shift+Ctrl+B', 'editor.findDeclaration=F12',
    'search.findReferences=Shift+F12', 'view.toggleFormUnit=Shift+F7', 'project.add=Shift+Alt+A', 'run.addWatch=',
    'view.objectInspector=F4', 'view.forms=', 'run.traceToNextLine=', 'run.addBreakpoint.source=');
begin
  if GDelphiShortcuts = nil then
  begin
    GDelphiShortcuts := TStringList.Create;
    for var Entry in VisualStudio do
    begin
      var Id := Copy(Entry, 1, Pos('=', Entry) - 1);
      var Command := FindCommand(Id);
      if Assigned(Command) then
        GDelphiShortcuts.Values[Id] := Command.Shortcut;
    end;
  end;
  { Delphi's first, then the keymap's over them }
  for var Index := 0 to GDelphiShortcuts.Count - 1 do
  begin
    var Command := FindCommand(GDelphiShortcuts.Names[Index]);
    if Assigned(Command) then
      Command.Shortcut := GDelphiShortcuts.ValueFromIndex[Index];
  end;
  if AKeymap = 'visualStudio' then
    for var Entry in VisualStudio do
    begin
      var Command := FindCommand(Copy(Entry, 1, Pos('=', Entry) - 1));
      if Assigned(Command) then
        Command.Shortcut := Copy(Entry, Pos('=', Entry) + 1, MaxInt);
    end;
  { the menus show the keys }
  BuildMenu;
end;

function TIdeShell.RunParameters: string;
begin
  Result := '';
  var ProjectFile := IncludeTrailingPathDelimiter(FFolder) + 'lumi.json';
  if (FFolder = '') or not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    if Doc.Contains('runParameters') then
      Result := Doc.S['runParameters'];
  finally
    Doc.Free;
  end;
end;

procedure TIdeShell.SetRunParameters(const AText: string);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(FFolder) + 'lumi.json';
  if (FFolder = '') or not FileExists(ProjectFile) then
    Exit;
  var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
  if Doc = nil then
    Exit;
  try
    if Trim(AText) = '' then
    begin
      if Doc.Contains('runParameters') then
        Doc.Remove('runParameters');
    end
    else
      Doc.S['runParameters'] := Trim(AText);
    TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
  finally
    Doc.Free;
  end;
end;

{ a command line's arguments: split at spaces, "a b" one argument }
function SplitArguments(const AText: string): TArray<string>;
begin
  Result := nil;
  var Current := '';
  var Quoted := False;
  var Started := False;
  for var Ch in AText do
    if Ch = '"' then
    begin
      Quoted := not Quoted;
      Started := True;
    end
    else if (Ch = ' ') and not Quoted then
    begin
      if Started then
        Result := Result + [Current];
      Current := '';
      Started := False;
    end
    else
    begin
      Current := Current + Ch;
      Started := True;
    end;
  if Started then
    Result := Result + [Current];
end;

{ a uses clause, a unit on each line (the IDE's own code) }
function UsesClause(const AUnits: array of string): string;
begin
  Result := 'uses';
  for var Index := 0 to High(AUnits) do
    Result := Result + sLineBreak + '  ' + AUnits[Index] + (if Index < High(AUnits) then ',' else ';');
end;

procedure TIdeShell.AddToProgram(const AUnitName: string);
begin
  var ProjectFile := IncludeTrailingPathDelimiter(FFolder) + 'lumi.json';
  if not FileExists(ProjectFile) then
    Exit;
  var Project := TJsonObject.Parse(TFile.ReadAllText(ProjectFile, TEncoding.UTF8)) as TJsonObject;
  var MainFile := '';
  try
    MainFile := IncludeTrailingPathDelimiter(FFolder) + Project.S['main'];
  finally
    Project.Free;
  end;
  if not FileExists(MainFile) then
    Exit;
  var Lines := TStringList.Create;
  try
    Lines.LoadFromFile(MainFile, TEncoding.UTF8);
    var Text := LowerCase(Lines.Text);
    var Needed: TArray<string> := [AUnitName];
    if not Text.Contains('ui.formfile') then
      Needed := ['UI.FormFile'] + Needed;
    { the uses clause after "program X;" - or a new one }
    var UsesLine := -1;
    var ProgramLine := -1;
    for var Index := 0 to Lines.Count - 1 do
    begin
      var Lower := LowerCase(Trim(Lines[Index]));
      if (ProgramLine < 0) and Lower.StartsWith('program ') then
        ProgramLine := Index;
      if (UsesLine < 0) and (Lower = 'uses') or Lower.StartsWith('uses ') then
      begin
        UsesLine := Index;
        Break;
      end;
    end;
    if UsesLine >= 0 then
    begin
      { the line that ends the clause: add before its ";" }
      for var Index := UsesLine to Lines.Count - 1 do
        if Pos(';', Lines[Index]) > 0 then
        begin
          { each one on a line of its own, indented as the last one }
          var At := Pos(';', Lines[Index]);
          var Indent := if Index > UsesLine then Copy(Lines[Index], 1, Length(Lines[Index]) - Length(TrimLeft(Lines[Index])))
            else '  ';
          var Tail := Copy(Lines[Index], At, MaxInt);
          Lines[Index] := Copy(Lines[Index], 1, At - 1) + ',';
          for var Added := 0 to High(Needed) do
            Lines.Insert(Index + 1 + Added, Indent + Needed[Added] + (if Added < High(Needed) then ',' else Tail));
          Break;
        end;
    end
    else if ProgramLine >= 0 then
    begin
      Lines.Insert(ProgramLine + 1, '');
      var Clause := UsesClause(Needed).Split([sLineBreak]);
      for var Added := 0 to High(Clause) do
        Lines.Insert(ProgramLine + 2 + Added, Clause[Added]);
    end;
    { the form check first thing in the program's block (its last "begin") }
    if not Text.Contains('handleformcheck') then
      for var Index := Lines.Count - 1 downto 0 do
        if LowerCase(Trim(Lines[Index])) = 'begin' then
        begin
          Lines.Insert(Index + 1, '  if HandleFormCheck then');
          Lines.Insert(Index + 2, '    Exit;');
          Break;
        end;
    Lines.WriteBOM := False;
    Lines.SaveToFile(MainFile, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
  { an open tab of the program shows the change }
  for var Index := 0 to Tabs.PageCount - 1 do
    if SameText(Tabs.Pages[Index].Hint, MainFile) and (Tabs.Pages[Index].ControlCount > 0) and
      (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      TSCCodeEditor(Tabs.Pages[Index].Controls[0]).LoadFromFile(MainFile);
end;
{ a platform form: its unit (the class, the form file embedded and registered) and its form file }
procedure TIdeShell.NewForm;
begin
  var Name := FreeName('Form', '.pas');
  var Folder := IncludeTrailingPathDelimiter(FFolder);
  WriteSourceFile(Folder + Name + '.pas',
    'unit ' + Name + ';' + sLineBreak + sLineBreak +
    'interface' + sLineBreak + sLineBreak +
    UsesClause(['Classes', 'UI.Forms', 'UI.StdCtrls', 'UI.FormFile']) + sLineBreak + sLineBreak +
    'type' + sLineBreak + '  T' + Name + ' = class(TForm)' + sLineBreak + '  published' + sLineBreak + '  end;' + sLineBreak + sLineBreak +
    'var' + sLineBreak + '  ' + Name + 'Instance: T' + Name + ';' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak +
    '{$embedstr ' + Name + 'Def ''' + Name + '.form''}' + sLineBreak + sLineBreak +
    'initialization' + sLineBreak + '  RegisterFormDef(T' + Name + ', ' + Name + 'Def, ''' + Name + '.form'');' + sLineBreak + sLineBreak +
    'end.' + sLineBreak);
  TFile.WriteAllText(Folder + Name + '.form',
    'format 1' + #10#10 + 'form ' + Name + ': T' + Name + ' {' + #10 + '  Caption = "' + Name + '"' + #10 +
    '  Width = 640' + #10 + '  Height = 480' + #10 + '}' + #10, TEncoding.UTF8);
  AddToProgram(Name);
  OpenFolder(FFolder);
  OpenFile(Folder + Name + '.pas');
  OpenDesign(Folder + Name + '.form');
end;

{ File > New > Console Application (Delphi's): a new project beside the open one - a console program that
  reports an exception it lets out }
function TIdeShell.NewConsoleApplication: string;
begin
  Result := '';
  var Parent := NewProjectParent;
  if Parent = '' then
    Exit;
  var Number := 1;
  while DirectoryExists(TPath.Combine(Parent, 'Project' + IntToStr(Number))) do
    Inc(Number);
  var Name := 'Project' + IntToStr(Number);
  var Folder := TPath.Combine(Parent, Name);
  ForceDirectories(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'lumi.json'), NewProjectSettings(Name + '.dpr') + sLineBreak, TEncoding.UTF8);
  Result := TPath.Combine(Folder, Name + '.dpr');
  WriteSourceFile(Result,
    'program ' + Name + ';' + sLineBreak + sLineBreak + '{$APPTYPE CONSOLE}' + sLineBreak + sLineBreak +
    'uses' + sLineBreak + '  SysUtils;' + sLineBreak + sLineBreak +
    'begin' + sLineBreak + '  try' + sLineBreak + sLineBreak + '  except' + sLineBreak + '    on E: Exception do' + sLineBreak +
    '      Writeln(E.ClassName, '': '', E.Message);' + sLineBreak + '  end;' + sLineBreak + 'end.' + sLineBreak);
  if FFolder <> '' then
    AddProjectToGroup(Folder);
  OpenFolder(Folder);
  OpenFile(Result);
end;

function TIdeShell.NewProjectParent: string;
begin
  Result := '';
  if FFolder <> '' then
    Exit(ExtractFileDir(ExcludeTrailingPathDelimiter(FFolder)));
  var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
  try
    FolderDialog.Options := [fdoPickFolders];
    if FolderDialog.Execute(Handle) then
      Result := FolderDialog.FileName;
  finally
    FolderDialog.Free;
  end;
end;

procedure TIdeShell.NewVclApplication;
begin
  var Parent := '';
  if FFolder <> '' then
    Parent := ExtractFileDir(ExcludeTrailingPathDelimiter(FFolder))
  else
  begin
    var FolderDialog := UI.Dialogs.TFileOpenDialog.Create(nil);
    try
      FolderDialog.Options := [fdoPickFolders];
      if FolderDialog.Execute(Handle) then
        Parent := FolderDialog.FileName;
    finally
      FolderDialog.Free;
    end;
  end;
  if Parent = '' then
    Exit;
  var Number := 1;
  while DirectoryExists(TPath.Combine(Parent, 'Project' + IntToStr(Number))) do
    Inc(Number);
  var Name := 'Project' + IntToStr(Number);
  var Folder := TPath.Combine(Parent, Name);
  ForceDirectories(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'lumi.json'), NewProjectSettings(Name + '.dpr') + sLineBreak, TEncoding.UTF8);
  WriteSourceFile(TPath.Combine(Folder, Name + '.dpr'),
    'program ' + Name + ';' + sLineBreak + sLineBreak + '{$APPTYPE GUI}' + sLineBreak + sLineBreak +
    'uses' + sLineBreak + '  UI.Forms;' + sLineBreak + sLineBreak +
    'begin' + sLineBreak + '  Application.Initialize;' + sLineBreak + '  Application.Run;' + sLineBreak + 'end.' + sLineBreak);
  if FFolder <> '' then
    AddProjectToGroup(Folder);
  OpenFolder(Folder);
  { its first form (in the program's uses), made the main one }
  NewForm;
  var Program_ := TPath.Combine(Folder, Name + '.dpr');
  var Text := TFile.ReadAllText(Program_, TEncoding.UTF8);
  Text := Text.Replace('  Application.Run;', '  Application.CreateForm(TForm1, Form1Instance);' + sLineBreak + '  Application.Run;');
  TFile.WriteAllText(Program_, Text, TEncoding.UTF8);
  for var Index := 0 to Tabs.PageCount - 1 do
    if SameText(Tabs.Pages[Index].Hint, Program_) and (Tabs.Pages[Index].ControlCount > 0) and
      (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      TSCCodeEditor(Tabs.Pages[Index].Controls[0]).LoadFromFile(Program_);
end;

procedure TIdeShell.CleanProject(AUnitsOnly: Boolean);
begin
  if FFolder = '' then
    Exit;
  { only the project's own build output (lumi build: out\, its units out\dcu\) }
  var Target := TPath.Combine(TPath.Combine(FFolder, 'out'), if AUnitsOnly then 'dcu' else '');
  Target := ExcludeTrailingPathDelimiter(Target);
  if not DirectoryExists(Target) then
  begin
    Log(SRes(@SProjectNothingToClean, [Target]));
    Exit;
  end;
  TDirectory.Delete(Target, True);
  Log(SRes(@SProjectCleaned, [Target]));
end;

procedure TIdeShell.GoToImplementation;
begin
  GoToDeclaration;
  { a routine's declaration whose body is further down: there }
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Line := OtherSideLine(Editor);
  if Line > Editor.TextPosition.Line + 1 then
    ToggleDeclarationCommand;
end;

procedure TIdeShell.DebugDesktopDialog;
begin
  var Names := SavedDesktops;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdViewDesktopsSetDebug)), 360, 160);
  try
    var Choice := TComboBox.Create(Dialog);
    Choice.Parent := Dialog;
    Choice.SetBounds(16, 20, 320, 28);
    for var Name in Names do
      Choice.Items.Add(Name);
    Choice.ItemIndex := Choice.Items.IndexOf(if Options.DebugDesktop <> '' then Options.DebugDesktop else 'Debug');
    DialogButtons(Dialog);
    if (Dialog.ShowModal <> mrOk) or (Choice.ItemIndex < 0) then
      Exit;
    Options.DebugDesktop := Choice.Items[Choice.ItemIndex];
    SaveOptions;
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.StartupDesktopDialog;
begin
  var Names := SavedDesktops;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdViewDesktopsStartup)), 360, 160);
  try
    var Choice := TComboBox.Create(Dialog);
    Choice.Parent := Dialog;
    Choice.SetBounds(16, 20, 320, 28);
    Choice.Items.Add(SRes(@SDesktopLastSession));
    for var Name in Names do
      Choice.Items.Add(Name);
    Choice.ItemIndex := Max(0, Choice.Items.IndexOf(Options.StartupDesktop));
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    Options.StartupDesktop := if Choice.ItemIndex > 0 then Choice.Items[Choice.ItemIndex] else '';
    SaveOptions;
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.NewDataModule;
begin
  var Name := FreeName('DataModule', '.pas');
  var Folder := IncludeTrailingPathDelimiter(FFolder);
  WriteSourceFile(Folder + Name + '.pas',
    'unit ' + Name + ';' + sLineBreak + sLineBreak +
    'interface' + sLineBreak + sLineBreak +
    UsesClause(['Classes', 'UI.ExtCtrls', 'UI.FormFile']) + sLineBreak + sLineBreak +
    'type' + sLineBreak + '  T' + Name + ' = class(TDataModule)' + sLineBreak + '  published' + sLineBreak + '  end;' + sLineBreak + sLineBreak +
    'var' + sLineBreak + '  ' + Name + 'Instance: T' + Name + ';' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak +
    '{$embedstr ' + Name + 'Def ''' + Name + '.form''}' + sLineBreak + sLineBreak +
    'initialization' + sLineBreak + '  RegisterFormDef(T' + Name + ', ' + Name + 'Def, ''' + Name + '.form'');' + sLineBreak + sLineBreak +
    'end.' + sLineBreak);
  TFile.WriteAllText(Folder + Name + '.form',
    'format 1' + #10#10 + 'form ' + Name + ': T' + Name + ' {' + #10 +
    '  Width = 320' + #10 + '  Height = 240' + #10 + '}' + #10, TEncoding.UTF8);
  AddToProgram(Name);
  OpenFolder(FFolder);
  OpenFile(Folder + Name + '.pas');
  OpenDesign(Folder + Name + '.form');
end;

procedure TIdeShell.NewFrame;
begin
  var Name := FreeName('Frame', '.pas');
  var Folder := IncludeTrailingPathDelimiter(FFolder);
  WriteSourceFile(Folder + Name + '.pas',
    'unit ' + Name + ';' + sLineBreak + sLineBreak +
    'interface' + sLineBreak + sLineBreak +
    UsesClause(['Classes', 'UI.ExtCtrls', 'UI.StdCtrls', 'UI.FormFile']) + sLineBreak + sLineBreak +
    'type' + sLineBreak + '  T' + Name + ' = class(TFrame)' + sLineBreak + '  published' + sLineBreak + '  end;' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak +
    '{$embedstr ' + Name + 'Def ''' + Name + '.form''}' + sLineBreak + sLineBreak +
    'initialization' + sLineBreak + '  RegisterFormDef(T' + Name + ', ' + Name + 'Def, ''' + Name + '.form'');' + sLineBreak + sLineBreak +
    'end.' + sLineBreak);
  TFile.WriteAllText(Folder + Name + '.form',
    'format 1' + #10#10 + 'form ' + Name + ': T' + Name + ' {' + #10 +
    '  Width = 320' + #10 + '  Height = 240' + #10 + '}' + #10, TEncoding.UTF8);
  AddToProgram(Name);
  OpenFolder(FFolder);
  OpenFile(Folder + Name + '.pas');
  OpenDesign(Folder + Name + '.form');
end;

function TIdeShell.KnownOutlines(AEditor: TSCCodeEditor): TArray<TOutline>;
begin
  Result := nil;
  var Seen := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    { the open texts first (what is typed, not what is saved) }
    for var Index := 0 to Tabs.PageCount - 1 do
    begin
      var Page := Tabs.Pages[Index];
      if (Page.ControlCount = 0) or not (Page.Controls[0] is TSCCodeEditor) or (Page.Hint = '') then
        Continue;
      if not (SameText(ExtractFileExt(Page.Hint), '.pas') or SameText(ExtractFileExt(Page.Hint), '.dpr')) then
        Continue;
      var Outline := Outlines.Outline(Page.Hint, TSCCodeEditor(Page.Controls[0]).Text);
      if Page.Controls[0] = AEditor then
        Result := [Outline] + Result
      else
        Result := Result + [Outline];
      Seen.Add(Page.Hint);
    end;
    { the project's other units, from disk }
    if FFolder <> '' then
      for var FileName in TDirectory.GetFiles(FFolder, '*.pas') do
        if Seen.IndexOf(FileName) < 0 then
          Result := Result + [Outlines.Outline(FileName, TFile.ReadAllText(FileName, TEncoding.UTF8))];
  finally
    Seen.Free;
  end;
end;

function TIdeShell.TypeNameIn(const AContext: TCodeContext; const AName: string; ALine: Integer): string;
begin
  Result := '';
  var Known := AContext.Known;
  if Length(Known) = 0 then
    Exit;
  { a type's own name (TShape.Create, a class's members) }
  for var Outline in Known do
    if Assigned(Outline.FindType(AName)) then
      Exit(AName);
  var Current := Known[0];
  { a parameter of the routine around the line, or an inline var before the line in it }
  var Around: TOutlineNode := nil;
  for var Index := 0 to Current.Root.Count - 1 do
  begin
    var Node := Current.Root[Index];
    if (Node.Kind = okRoutine) and (Node.Line <= ALine) and (Node.EndLine >= ALine) then
      Around := Node;
  end;
  if Assigned(Around) then
  begin
    { (const AName: T; B, C: U) }
    for var Part in Around.Detail.Replace('(', ';').Replace(')', ';').Split([';']) do
    begin
      var Colon := Pos(':', Part);
      if Colon = 0 then
        Continue;
      for var Name in Copy(Part, 1, Colon - 1).Split([',', ' ']) do
        if SameText(Trim(Name), AName) then
          Exit(Trim(Copy(Part, Colon + 1, MaxInt).Split(['='])[0]));
    end;
    { var AName: T / var AName := T.Create / var AName := T(...) in the lines of the routine before ALine }
    for var LineIndex := Around.Line to Min(ALine, Length(AContext.Lines)) - 1 do
    begin
      var Code := Trim(AContext.Lines[LineIndex]);
      if not SameText(Copy(Code, 1, 4), 'var ') then
        Continue;
      var Rest := Trim(Copy(Code, 5, MaxInt));
      if not SameText(Copy(Rest, 1, Length(AName)), AName) then
        Continue;
      Rest := Trim(Copy(Rest, Length(AName) + 1, MaxInt));
      if Rest.StartsWith(':=') then
      begin
        { := T.Create(...) / := T(...) }
        var Value := Trim(Copy(Rest, 3, MaxInt));
        var Stop := 1;
        while (Stop <= Length(Value)) and CharInSet(Value[Stop], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
          Inc(Stop);
        Exit(Copy(Value, 1, Stop - 1));
      end;
      if Rest.StartsWith(':') then
        Exit(Trim(Copy(Rest, 2, MaxInt).Split([';', '='])[0]));
    end;
  end;
  { a unit variable or constant, a field or property of a type of the unit (Self's members) }
  for var Outline in Known do
  begin
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Node := Outline.Root[Index];
      if (Node.Kind in [okVar, okConst]) and SameText(Node.Name, AName) and (Node.Detail <> '') then
        Exit(Node.Detail);
    end;
    if Outline <> Current then
      Continue;
    for var TypeNode in Outline.Types do
      for var Index := 0 to TypeNode.Count - 1 do
        if (TypeNode[Index].Kind in [okField, okProperty]) and SameText(TypeNode[Index].Name, AName) then
          Exit(TypeNode[Index].Detail);
  end;
end;

function TIdeShell.MemberOfIn(const AContext: TCodeContext; const ATypeName, AName: string): TOutlineNode;
begin
  Result := nil;
  var Known := AContext.Known;
  var TypeName := ATypeName;
  var Steps := 0;
  while (TypeName <> '') and (Steps < 20) do
  begin
    Inc(Steps);
    var Owner: TOutlineNode := nil;
    for var Outline in Known do
      if Owner = nil then
        Owner := Outline.FindType(TypeName);
    if Owner = nil then
      Exit;
    for var Index := 0 to Owner.Count - 1 do
      if (Owner[Index].Kind in [okField, okMethod, okProperty, okConst, okEnumValue]) and SameText(Owner[Index].Name, AName) then
        Exit(Owner[Index]);
    TypeName := '';
    var Open := Pos('(', Owner.Detail);
    if Open > 0 then
      TypeName := Trim(Copy(Owner.Detail, Open + 1, MaxInt).Split([',', ')'])[0]);
  end;
end;

{ a member's type: a field's or property's declared type, a function's result (after the parameters' ')') }
function MemberType(AMember: TOutlineNode): string;
begin
  Result := '';
  if AMember = nil then
    Exit;
  if AMember.Kind in [okField, okProperty, okConst] then
    Exit(Trim(AMember.Detail));
  if AMember.Kind = okMethod then
  begin
    var Detail := AMember.Detail;
    var Close := Detail.LastIndexOf(')');
    var Tail := if Close >= 0 then Copy(Detail, Close + 2, MaxInt) else Detail;
    var Colon := Pos(':', Tail);
    if Colon > 0 then
      Result := Trim(Copy(Tail, Colon + 1, MaxInt));
  end;
end;

function TIdeShell.ChainTypeIn(const AContext: TCodeContext; const AChain: string; ALine: Integer): string;
begin
  { the chain's names (what is in () and [] goes) }
  var Plain := '';
  var Depth := 0;
  for var Ch in AChain do
    if CharInSet(Ch, ['(', '[']) then
      Inc(Depth)
    else if CharInSet(Ch, [')', ']']) then
      Dec(Depth)
    else if Depth = 0 then
      Plain := Plain + Ch;
  var Names := Plain.Split(['.'], TStringSplitOptions.ExcludeEmpty);
  if Length(Names) = 0 then
    Exit('');
  Result := TypeNameIn(AContext, Trim(Names[0]), ALine);
  for var Index := 1 to High(Names) do
  begin
    if Result = '' then
      Exit;
    Result := MemberType(MemberOfIn(AContext, Result, Trim(Names[Index])));
  end;
end;

{ the chain that ends just before AStop (1-based, exclusive) in ALine: names, dots and the () [] after names }
function ChainBefore(const ALine: string; AStop: Integer): string;
begin
  var At := AStop - 1;
  while At > 0 do
  begin
    var Ch := ALine[At];
    if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) then
      Dec(At)
    else if CharInSet(Ch, [')', ']']) then
    begin
      { back over the balanced group }
      var Depth := 0;
      while At > 0 do
      begin
        if CharInSet(ALine[At], [')', ']']) then
          Inc(Depth)
        else if CharInSet(ALine[At], ['(', '[']) then
        begin
          Dec(Depth);
          if Depth = 0 then
            Break;
        end;
        Dec(At);
      end;
      Dec(At);
    end
    else
      Break;
  end;
  Result := Copy(ALine, At + 1, AStop - 1 - At);
end;

function TIdeShell.ContextOf(AEditor: TSCCodeEditor): TCodeContext;
begin
  Result.Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  Result.Known := KnownOutlines(AEditor);
end;

function TIdeShell.ContextOfFile(const AFileName: string): TCodeContext;
begin
  var Text := UnitText(AFileName);
  Result.Lines := Text.Replace(#13#10, #10).Split([#10]);
  var Own := Outlines.Outline(AFileName, Text);
  Result.Known := [Own];
  for var Outline in KnownOutlines(nil) do
    if Outline <> Own then
      Result.Known := Result.Known + [Outline];
end;

function TIdeShell.TypeNameOf(AEditor: TSCCodeEditor; const AName: string; ALine: Integer): string;
begin
  Result := TypeNameIn(ContextOf(AEditor), AName, ALine);
end;

function TIdeShell.MemberOf(AEditor: TSCCodeEditor; const ATypeName, AName: string): TOutlineNode;
begin
  Result := MemberOfIn(ContextOf(AEditor), ATypeName, AName);
end;

function TIdeShell.ChainTypeOf(AEditor: TSCCodeEditor; const AChain: string; ALine: Integer): string;
begin
  Result := ChainTypeIn(ContextOf(AEditor), AChain, ALine);
end;

function TIdeShell.MemberCompletions(AEditor: TSCCodeEditor; const AQualifier: string; ALine: Integer): TArray<string>;
begin
  Result := nil;
  var TypeName := ChainTypeOf(AEditor, AQualifier, ALine);
  if TypeName = '' then
    Exit;
  var Known := KnownOutlines(AEditor);
  var Seen := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    { the type, then its ancestors (class(TBase, IFoo): the first), while they are known }
    var Steps := 0;
    while (TypeName <> '') and (Steps < 20) do
    begin
      Inc(Steps);
      var Found: TOutlineNode := nil;
      for var Outline in Known do
        if Found = nil then
          Found := Outline.FindType(TypeName);
      if Found = nil then
        Break;
      for var Index := 0 to Found.Count - 1 do
      begin
        var Member := Found[Index];
        if not (Member.Kind in [okField, okMethod, okProperty, okEnumValue, okConst]) or (Seen.IndexOf(Member.Name) >= 0) then
          Continue;
        Seen.Add(Member.Name);
        var Kind := if Member.Kind = okField then 'var' else if Member.Kind = okMethod then 'method' else
          if Member.Kind = okProperty then 'property' else if Member.Kind = okEnumValue then 'value' else 'const';
        Result := Result + [Member.Name + '|' + Kind + ' ' + Member.Detail];
      end;
      { class(TBase, ...) }
      TypeName := '';
      var Open := Pos('(', Found.Detail);
      if Open > 0 then
        TypeName := Trim(Copy(Found.Detail, Open + 1, MaxInt).Split([',', ')'])[0]);
    end;
  finally
    Seen.Free;
  end;
end;

function TIdeShell.FindDeclaration(AEditor: TSCCodeEditor; const AFileName: string; out ATargetFile: string;
  out ALine, AColumn: Integer): Boolean;
begin
  var Node: TOutlineNode;
  Result := DeclarationAt(AEditor, AEditor.TextPosition, ATargetFile, ALine, AColumn, Node);
end;

function TIdeShell.DeclarationTip(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition): string;
begin
  Result := '';
  var Target: string;
  var Line, Column: Integer;
  var Node: TOutlineNode;
  if not DeclarationAt(AEditor, APosition, Target, Line, Column, Node) or (Node = nil) then
    Exit;
  var Detail := Node.Detail;
  var Head := '';
  case Node.Kind of
    okClass, okRecord, okInterface, okEnum, okTypeAlias, okRoutineType:
      Head := 'type ' + Node.Name + ' = ' + (if Node.Kind = okEnum then '(...)' else Detail);
    okMethod, okRoutine:
      Head := (if Detail.Contains('):') or Detail.StartsWith(':') then 'function ' else 'procedure ') + Node.Name + Detail;
    okProperty:
      Head := 'property ' + Node.Name + ': ' + Detail;
    okField, okVar:
      Head := 'var ' + Node.Name + ': ' + Detail;
    okConst:
      Head := 'const ' + Node.Name + (if Detail <> '' then ': ' + Detail else '');
    okResourceString:
      Head := 'resourcestring ' + Node.Name;
    okEnumValue:
      Head := Node.Name + ' (' + (if Assigned(Node.Parent) then Node.Parent.Name else '') + ')';
  else
    Head := Node.Name;
  end;
  { a member: its type's name in front }
  if (Node.Kind in [okMethod, okProperty, okField]) and Assigned(Node.Parent) and (Node.Parent.Kind in [okClass, okRecord, okInterface]) then
    Head := Head.Replace(' ' + Node.Name, ' ' + Node.Parent.Name + '.' + Node.Name);
  { its comment (Help Insight), a long one cut }
  var Comment := CommentAt(Target, Line);
  if Length(Comment) > 800 then
    Comment := Copy(Comment, 1, 800) + '...';
  Result := Head + sLineBreak + (if Comment <> '' then Comment + sLineBreak else '') + ExtractFileName(Target) + ' (' +
    IntToStr(Line) + ')';
end;

procedure TIdeShell.EditorHoverInfo(ASender: TObject; const APosition: TTextEditorTextPosition; AProbe: Boolean; var AInfo: string);
begin
  if not (ASender is TSCCodeEditor) then
    Exit;
  { paused: the value of the name (with its .fields) under the mouse }
  if DebugPaused and not AProbe then
  begin
    var Expression := TSCCodeEditor(ASender).WordAtTextPosition(APosition, False, ['.']);
    if Expression <> '' then
    begin
      var Value := DebugEvaluate(Expression);
      if (Value <> '') and not Value.StartsWith('unknown name') then
      begin
        AInfo := Expression + ' = ' + Value;
        Exit;
      end;
    end;
  end;
  AInfo := DeclarationTip(TSCCodeEditor(ASender), APosition);
end;

function TIdeShell.DeclarationAt(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition; out ATargetFile: string;
  out ALine, AColumn: Integer; out ANode: TOutlineNode): Boolean;

  function FileOf(AOutline: TOutline): string;
  begin
    Result := '';
    for var Index := 0 to Tabs.PageCount - 1 do
      if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) and
        (Outlines.Outline(Tabs.Pages[Index].Hint, TSCCodeEditor(Tabs.Pages[Index].Controls[0]).Text) = AOutline) then
        Exit(Tabs.Pages[Index].Hint);
    if FFolder <> '' then
      for var FileName in TDirectory.GetFiles(FFolder, '*.pas') do
        if Outlines.Contains(FileName) and (Outlines.Outline(FileName, TFile.ReadAllText(FileName, TEncoding.UTF8)) = AOutline) then
          Exit(FileName);
  end;

  function Found(AOutline: TOutline; AFound: TOutlineNode; out ATarget: string; out ALineOut, AColumnOut: Integer): Boolean;
  begin
    ATarget := FileOf(AOutline);
    ALineOut := AFound.Line;
    AColumnOut := AFound.Column;
    ANode := AFound;
    Result := ATarget <> '';
  end;

begin
  Result := False;
  ATargetFile := '';
  ALine := 0;
  AColumn := 0;
  ANode := nil;
  var Caret := APosition;
  if Caret.Line >= AEditor.Lines.Count then
    Exit;
  var LineText := AEditor.Lines[Caret.Line];
  { the name the caret is in (columns from 1), and a qualifier before a dot }
  var WordStart := Min(Caret.Char, Length(LineText) + 1);
  while (WordStart > 1) and CharInSet(LineText[WordStart - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Dec(WordStart);
  var WordStop := WordStart;
  while (WordStop <= Length(LineText)) and CharInSet(LineText[WordStop], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Inc(WordStop);
  var Name := Copy(LineText, WordStart, WordStop - WordStart);
  if Name = '' then
    Exit;
  var Qualifier := '';
  if (WordStart > 2) and (LineText[WordStart - 1] = '.') then
    Qualifier := ChainBefore(LineText, WordStart - 1);
  var Known := KnownOutlines(AEditor);
  { X.Member: in X's type, then its ancestors }
  if Qualifier <> '' then
  begin
    var TypeName := ChainTypeOf(AEditor, Qualifier, Caret.Line + 1);
    var Steps := 0;
    while (TypeName <> '') and (Steps < 20) do
    begin
      Inc(Steps);
      var Owner: TOutlineNode := nil;
      var OwnerOutline: TOutline := nil;
      for var Outline in Known do
        if Owner = nil then
        begin
          Owner := Outline.FindType(TypeName);
          OwnerOutline := Outline;
        end;
      if Owner = nil then
        Break;
      for var Index := 0 to Owner.Count - 1 do
        if SameText(Owner[Index].Name, Name) then
          Exit(Found(OwnerOutline, Owner[Index], ATargetFile, ALine, AColumn));
      TypeName := '';
      var Open := Pos('(', Owner.Detail);
      if Open > 0 then
        TypeName := Trim(Copy(Owner.Detail, Open + 1, MaxInt).Split([',', ')'])[0]);
    end;
  end;
  { unqualified: as scope finds it - the members of the type being declared (the caret in a class), of the
    method's class and its ancestors (the caret in TX.Method's body), then this unit's names, then the others' }
  if Length(Known) = 0 then
    Exit;
  var Own := Known[0];
  var CaretLine := Caret.Line + 1;
  var ScopeType := '';
  for var TypeNode in Own.Types do
    if (TypeNode.Kind in [okClass, okRecord, okInterface]) and (TypeNode.Line <= CaretLine) and (TypeNode.EndLine >= CaretLine) then
      ScopeType := TypeNode.Name;
  if ScopeType = '' then
    for var Index := 0 to Own.Root.Count - 1 do
    begin
      var Body := Own.Root[Index];
      if (Body.Kind = okRoutine) and (Body.Line <= CaretLine) and (Body.EndLine >= CaretLine) and (Pos('.', Body.Name) > 0) then
        ScopeType := Copy(Body.Name, 1, LastDelimiter('.', Body.Name) - 1);
    end;
  if ScopeType <> '' then
  begin
    var Context: TCodeContext;
    Context.Lines := nil;
    Context.Known := Known;
    var Member := MemberOfIn(Context, ScopeType, Name);
    if Assigned(Member) then
      for var Outline in Known do
        if Outline.FindType(Member.Parent.Name) = Member.Parent then
          Exit(Found(Outline, Member, ATargetFile, ALine, AColumn));
  end;
  { a type, a unit routine (its declaration: the interface's, else the body), a variable or constant, an enum
    value - this unit's first }
  for var Outline in Known do
  begin
    var TypeNode := Outline.FindType(Name);
    if Assigned(TypeNode) then
      Exit(Found(Outline, TypeNode, ATargetFile, ALine, AColumn));
  end;
  for var Outline in Known do
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Node := Outline.Root[Index];
      if (Node.Kind in [okRoutine, okVar, okConst, okResourceString]) and SameText(Node.Name, Name) then
        Exit(Found(Outline, Node, ATargetFile, ALine, AColumn));
    end;
  for var Outline in Known do
    for var TypeNode in Outline.Types do
      for var Index := 0 to TypeNode.Count - 1 do
        if (TypeNode[Index].Kind = okEnumValue) and SameText(TypeNode[Index].Name, Name) then
          Exit(Found(Outline, TypeNode[Index], ATargetFile, ALine, AColumn));
end;

procedure TIdeShell.GoToDeclaration;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Target: string;
  var Line, Column: Integer;
  if not FindDeclaration(Editor, Tabs.ActivePage.Hint, Target, Line, Column) then
  begin
    Log(SRes(@SDeclarationNotFound));
    Exit;
  end;
  RecordPlace;
  var TargetEditor := OpenFile(Target);
  if Assigned(TargetEditor) then
  begin
    TargetEditor.TextPosition := GetPosition(Column, Line - 1);
    TargetEditor.SetFocus;
  end;
end;

function TIdeShell.ParameterHint(AEditor: TSCCodeEditor; out ASignature, AMarked: string; out AArgument: Integer): Boolean;
begin
  Result := False;
  ASignature := '';
  AMarked := '';
  AArgument := 0;
  var Caret := AEditor.TextPosition;
  if Caret.Line >= AEditor.Lines.Count then
    Exit;
  { back from the caret over this line and up to 20 before: the ( no ) closes, the commas at its depth }
  var Depth := 0;
  var Commas := 0;
  var OpenLine := -1;
  var OpenAt := 0;
  for var LineIndex := Caret.Line downto Max(0, Caret.Line - 20) do
  begin
    var Text := AEditor.Lines[LineIndex];
    var Stop := if LineIndex = Caret.Line then Min(Caret.Char - 1, Length(Text)) else Length(Text);
    { the line's strings blanked: their parentheses and commas are not code }
    var Code := Text;
    var InString := False;
    for var Index := 1 to Length(Code) do
    begin
      if Code[Index] = '''' then
        InString := not InString
      else if InString then
        Code[Index] := ' ';
    end;
    var Comment := Pos('//', Code);
    if (Comment > 0) and (Comment <= Stop) then
      Stop := Comment - 1;
    for var Index := Stop downto 1 do
    begin
      case Code[Index] of
        ')', ']': Inc(Depth);
        '[': Dec(Depth);
        '(':
          if Depth = 0 then
          begin
            OpenLine := LineIndex;
            OpenAt := Index;
            Break;
          end
          else
            Dec(Depth);
        ',': if Depth = 0 then Inc(Commas);
        ';': if Depth = 0 then Exit;
      end;
    end;
    if OpenLine >= 0 then
      Break;
  end;
  if OpenLine < 0 then
    Exit;
  { the name before the (, and its qualifier: X.Name( / Name( }
  var Text := AEditor.Lines[OpenLine];
  var NameEnd := OpenAt - 1;
  while (NameEnd > 0) and (Text[NameEnd] = ' ') do
    Dec(NameEnd);
  var NameStart := NameEnd;
  while (NameStart > 0) and CharInSet(Text[NameStart], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Dec(NameStart);
  var Name := Copy(Text, NameStart + 1, NameEnd - NameStart);
  if Name = '' then
    Exit;
  var Qualifier := '';
  if (NameStart > 1) and (Text[NameStart] = '.') then
    Qualifier := ChainBefore(Text, NameStart);
  var Known := KnownOutlines(AEditor);
  var Detail := '';
  if Qualifier <> '' then
  begin
    var TypeName := ChainTypeOf(AEditor, Qualifier, Caret.Line + 1);
    var Steps := 0;
    while (Detail = '') and (TypeName <> '') and (Steps < 20) do
    begin
      Inc(Steps);
      var Owner: TOutlineNode := nil;
      for var Outline in Known do
        if Owner = nil then
          Owner := Outline.FindType(TypeName);
      if Owner = nil then
        Break;
      for var Index := 0 to Owner.Count - 1 do
        if (Owner[Index].Kind = okMethod) and SameText(Owner[Index].Name, Name) then
        begin
          Detail := Owner[Index].Detail;
          Break;
        end;
      TypeName := '';
      var Open := Pos('(', Owner.Detail);
      if Open > 0 then
        TypeName := Trim(Copy(Owner.Detail, Open + 1, MaxInt).Split([',', ')'])[0]);
    end;
  end
  else
  begin
    for var Outline in Known do
      for var Index := 0 to Outline.Root.Count - 1 do
        if (Detail = '') and (Outline.Root[Index].Kind = okRoutine) and SameText(Outline.Root[Index].Name, Name) then
          Detail := Outline.Root[Index].Detail;
    { a method of this unit's class, called from its own methods }
    if (Detail = '') and (Length(Known) > 0) then
      for var TypeNode in Known[0].Types do
        for var Index := 0 to TypeNode.Count - 1 do
          if (Detail = '') and (TypeNode[Index].Kind = okMethod) and SameText(TypeNode[Index].Name, Name) then
            Detail := TypeNode[Index].Detail;
  end;
  if (Detail = '') or not Detail.StartsWith('(') then
    Exit;
  { (A: T; const B, C: U): R - the parameters are the names; the caret's argument is the Commas-th of them }
  var Close := Detail.LastIndexOf(')');
  var Inside := Copy(Detail, 2, Close - 1);
  var Groups := Inside.Split([';']);
  var Marked := '';
  var Argument := 0;
  for var GroupIndex := 0 to High(Groups) do
  begin
    var Group := Trim(Groups[GroupIndex]);
    var Colon := Pos(':', Group);
    var Names := if Colon > 0 then Copy(Group, 1, Colon - 1) else Group;
    var NameCount := Length(Names.Split([','], TStringSplitOptions.ExcludeEmpty));
    var Part := Group;
    if (Commas >= Argument) and (Commas < Argument + Max(1, NameCount)) then
      Part := '**' + Group + '**';
    Inc(Argument, Max(1, NameCount));
    Marked := Marked + (if GroupIndex > 0 then '; ' else '') + Part;
  end;
  ASignature := Name + Detail;
  AMarked := Name + '(' + Marked + Copy(Detail, Close + 1, MaxInt);
  AArgument := Commas;
  Result := True;
end;

procedure TIdeShell.ShowParameterHint(AEditor: TSCCodeEditor);
begin
  var Signature, Marked: string;
  var Argument: Integer;
  if not ParameterHint(AEditor, Signature, Marked, Argument) then
  begin
    HideParameterHint;
    Exit;
  end;
  if ParameterHintWindow = nil then
    ParameterHintWindow := TSCHintWindow.Create(Self);
  { over the caret's line (the completion list opens under it) }
  var Html := '<html><code>' + Marked.Replace('<', '&lt;').Replace('>', '&gt;').Replace('**', #1) + '</code>';
  var Bold := True;
  while Pos(#1, Html) > 0 do
  begin
    var At := Pos(#1, Html);
    Html := Copy(Html, 1, At - 1) + (if Bold then '<b>' else '</b>') + Copy(Html, At + 1, MaxInt);
    Bold := not Bold;
  end;
  var Point := AEditor.ClientToScreen(AEditor.ViewPositionToPixels(AEditor.ViewPosition));
  var Rect := ParameterHintWindow.CalcHintRect(640, Html, nil);
  OffsetRect(Rect, Point.X, Point.Y - Rect.Height - 4);
  ParameterHintWindow.ActivateHint(Rect, Html);
end;

procedure TIdeShell.HideParameterHint;
begin
  if Assigned(ParameterHintWindow) and ParameterHintWindow.HandleAllocated then
    ParameterHintWindow.ReleaseHandle;
end;

{ text into the editor at APosition as one undoable step (the editor's own selection set for it - a selection
  left from before is not replaced) }
procedure InsertText(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition; const AText: string);
begin
  { the editor puts an empty range's text at the caret: the caret there first }
  AEditor.TextPosition := APosition;
  AEditor.TextBetween[APosition, APosition] := AText;
end;

{ whole lines in before line ALine (0-based; at the end when past it), undoable }
procedure InsertLines(AEditor: TSCCodeEditor; ALine: Integer; const ALines: array of string);
begin
  var Text := '';
  for var Line in ALines do
    Text := Text + Line + sLineBreak;
  if ALine < AEditor.Lines.Count then
    InsertText(AEditor, GetPosition(1, ALine), Text)
  else
  begin
    var Last := AEditor.Lines.Count - 1;
    InsertText(AEditor, GetPosition(Length(AEditor.Lines[Last]) + 1, Last), sLineBreak + Text.TrimRight([#13, #10]));
  end;
end;

function TIdeShell.UnitsDeclaring(AEditor: TSCCodeEditor; const AName: string): TArray<string>;

  procedure Add(const AUnit: string);
  begin
    for var Known in Result do
      if SameText(Known, AUnit) then
        Exit;
    Result := Result + [AUnit];
  end;

begin
  Result := nil;
  if AName = '' then
    Exit;
  { the project's units (not the editor's own) }
  var Known := KnownOutlines(AEditor);
  for var Index := 1 to High(Known) do
  begin
    var Outline := Known[Index];
    if (Outline.UnitKind <> 'unit') or (Outline.UnitName = '') then
      Continue;
    var Declares := Assigned(Outline.FindType(AName));
    for var Node := 0 to Outline.Root.Count - 1 do
      if not Declares and (Outline.Root[Node].Kind in [okRoutine, okVar, okConst, okResourceString]) and
        not Outline.Root[Node].InImplementation and SameText(Outline.Root[Node].Name, AName) then
        Declares := True;
    if Declares then
      Add(Outline.UnitName);
  end;
  { the platform library's }
  if LibrarySymbols = nil then
  begin
    LibrarySymbols := TStringList.Create;
    var Lumi := GetEnvironmentVariable('LUMI');
    if Lumi = '' then
      Lumi := 'E:\ide\platform\bin\lumi.exe';
    var SymbolsFile := ExpandFileName(ExtractFilePath(Lumi) + '..\lib\win64\symbols.txt');
    if FileExists(SymbolsFile) then
      LibrarySymbols.LoadFromFile(SymbolsFile, TEncoding.UTF8);
    LibrarySymbols.Sorted := True;
  end;
  var Key := UpperCase(AName) + #9;
  var At: Integer;
  LibrarySymbols.Find(Key, At);
  while (At < LibrarySymbols.Count) and LibrarySymbols[At].StartsWith(Key) do
  begin
    Add(Copy(LibrarySymbols[At], Length(Key) + 1, MaxInt));
    Inc(At);
  end;
end;

function TIdeShell.UnusedUnits(AEditor: TSCCodeEditor): TArray<string>;
begin
  Result := nil;
  if AEditor = nil then
    Exit;
  UnitsDeclaring(AEditor, 'Load');   { the library's symbols loaded }
  var Outline := ParseOutline(AEditor.Text);
  try
    var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
    { the uses clauses' lines: not part of what the text uses }
    var InClause: TArray<Boolean>;
    SetLength(InClause, Length(Lines));
    var Listed: TArray<string> := nil;
    for var Index := 0 to Outline.Root.Count - 1 do
      if Outline.Root[Index].Kind = okUses then
      begin
        var Clause := Outline.Root[Index];
        var Last := Clause.Line - 1;
        if Clause.Count > 0 then
          Last := Clause[Clause.Count - 1].Line - 1;
        while (Last < High(Lines)) and not Lines[Last].Contains(';') do
          Inc(Last);
        for var LineIndex := Clause.Line - 1 to Min(Last, High(Lines)) do
          InClause[LineIndex] := True;
        for var Child := 0 to Clause.Count - 1 do
          Listed := Listed + [Clause[Child].Name];
      end;
    { the words the rest has (outside strings and comments) }
    var Words := TStringList.Create;
    try
      Words.Sorted := True;
      Words.Duplicates := dupIgnore;
      Words.CaseSensitive := False;
      var InBrace := False;
      var InParen := False;
      for var LineIndex := 0 to High(Lines) do
      begin
        if InClause[LineIndex] then
          Continue;
        var Code := Lines[LineIndex];
        var At := 1;
        while At <= Length(Code) do
        begin
          if InBrace then
          begin
            if Code[At] = '}' then InBrace := False;
            Inc(At);
          end
          else if InParen then
          begin
            if Copy(Code, At, 2) = '*)' then begin InParen := False; Inc(At); end;
            Inc(At);
          end
          else if Code[At] = '{' then
          begin
            InBrace := True;
            Inc(At);
          end
          else if Copy(Code, At, 2) = '(*' then
          begin
            InParen := True;
            Inc(At, 2);
          end
          else if Copy(Code, At, 2) = '//' then
            Break
          else if Code[At] = '''' then
          begin
            var Close := Pos('''', Code, At + 1);
            At := if Close = 0 then Length(Code) + 1 else Close + 1;
          end
          else if CharInSet(Code[At], ['A'..'Z', 'a'..'z', '_']) then
          begin
            var Start := At;
            while (At <= Length(Code)) and CharInSet(Code[At], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
              Inc(At);
            Words.Add(Copy(Code, Start, At - Start));
          end
          else
            Inc(At);
        end;
      end;
      { what each known unit declares that the text has }
      var Known := KnownOutlines(AEditor);
      for var UnitName in Listed do
      begin
        var KnowsIt := False;
        var Used := Words.IndexOf(UnitName) >= 0;
        { a project unit }
        for var Index := 1 to High(Known) do
          if SameText(Known[Index].UnitName, UnitName) then
          begin
            KnowsIt := True;
            for var Node := 0 to Known[Index].Root.Count - 1 do
              if not Used and not Known[Index].Root[Node].InImplementation and
                (Known[Index].Root[Node].Kind in [okRoutine, okVar, okConst, okResourceString, okClass, okRecord, okInterface, okEnum, okTypeAlias, okRoutineType]) and
                (Words.IndexOf(Known[Index].Root[Node].Name) >= 0) then
                Used := True;
          end;
        { a library unit: NAME<tab>Unit lines }
        if not KnowsIt and Assigned(LibrarySymbols) then
          for var Line in LibrarySymbols do
            if Line.EndsWith(#9 + UnitName, True) then
            begin
              KnowsIt := True;
              if not Used and (Words.IndexOf(Copy(Line, 1, Pos(#9, Line) - 1)) >= 0) then
              begin
                Used := True;
                Break;
              end;
            end;
        if KnowsIt and not Used then
          Result := Result + [UnitName];
      end;
    finally
      Words.Free;
    end;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.RemoveUsesUnits(AEditor: TSCCodeEditor; const AUnits: TArray<string>): Boolean;
begin
  Result := False;
  if (AEditor = nil) or (Length(AUnits) = 0) then
    Exit;
  var Outline := ParseOutline(AEditor.Text);
  try
    var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
    { from the last clause up: the lines above stay where they are }
    for var Index := Outline.Root.Count - 1 downto 0 do
    begin
      if Outline.Root[Index].Kind <> okUses then
        Continue;
      var Clause := Outline.Root[Index];
      var First := Clause.Line - 1;
      var Last := First;
      if Clause.Count > 0 then
        Last := Clause[Clause.Count - 1].Line - 1;
      while (Last < High(Lines)) and not Lines[Last].Contains(';') do
        Inc(Last);
      var Kept: TArray<string> := nil;
      var Dropped := False;
      for var Child := 0 to Clause.Count - 1 do
      begin
        var Gone := False;
        for var Name in AUnits do
          Gone := Gone or SameText(Name, Clause[Child].Name);
        if Gone then
          Dropped := True
        else
          Kept := Kept + [Clause[Child].Name + (if Clause[Child].Detail <> '' then ' in ' + Clause[Child].Detail else '')];
      end;
      if not Dropped then
        Continue;
      Result := True;
      Delete(Lines, First, Last - First + 1);
      if Length(Kept) = 0 then
      begin
        { an empty line left above it goes too }
        if (First > 0) and (Trim(Lines[First - 1]) = '') then
          Delete(Lines, First - 1, 1);
        Continue;
      end;
      { the kept units, wrapped at about 100 columns }
      var Rewritten: TArray<string> := ['uses'];
      var Current := ' ';
      for var KeptIndex := 0 to High(Kept) do
      begin
        var Piece := ' ' + Kept[KeptIndex] + (if KeptIndex < High(Kept) then ',' else ';');
        if (Length(Current) + Length(Piece) > 100) and (Trim(Current) <> '') then
        begin
          Rewritten := Rewritten + [Current];
          Current := ' ';
        end;
        Current := Current + Piece;
      end;
      Rewritten := Rewritten + [Current];
      Insert(Rewritten, Lines, First);
    end;
    if Result then
      ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  finally
    Outline.Free;
  end;
end;

function TIdeShell.RemoveWith(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  { the with line (the caret's or the nearest above): with Subject do }
  var WithLine := -1;
  var Subject := '';
  for var Index := Min(AEditor.TextPosition.Line, High(Lines)) downto 0 do
  begin
    var Code := Trim(Lines[Index]);
    if LowerCase(Code).StartsWith('with ') and (Pos(' do', LowerCase(Code)) > 0) then
    begin
      WithLine := Index;
      Subject := Trim(Copy(Code, 6, Pos(' do', LowerCase(Code)) - 6));
      Break;
    end;
  end;
  if (WithLine < 0) or not IsValidIdent(Subject) then
    Exit;
  { its type, from its declaration above }
  var TypeName := '';
  for var Index := WithLine downto 0 do
  begin
    var Code := Lines[Index];
    var At := Pos(LowerCase(Subject) + ':', LowerCase(Code.Replace(' :', ':')));
    if At > 0 then
    begin
      var Rest := TrimLeft(Copy(Code.Replace(' :', ':'), At + Length(Subject) + 1, MaxInt));
      var Stop := 1;
      while (Stop <= Length(Rest)) and CharInSet(Rest[Stop], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
        Inc(Stop);
      TypeName := Copy(Rest, 1, Stop - 1);
      Break;
    end;
  end;
  if TypeName = '' then
    Exit;
  var Members := TStringList.Create;
  try
    Members.CaseSensitive := False;
    for var Known in KnownOutlines(AEditor) do
    begin
      var Found := Known.FindType(TypeName);
      if Assigned(Found) and (Found.Kind in [okClass, okRecord]) then
      begin
        for var Child := 0 to Found.Count - 1 do
          if Found[Child].Kind in [okField, okMethod, okProperty] then
            Members.Add(Found[Child].Name);
        Break;
      end;
    end;
    if Members.Count = 0 then
      Exit;
    { the statement it covers: the rest of its line, or a begin..end block that follows }
    var Indent := Copy(Lines[WithLine], 1, Length(Lines[WithLine]) - Length(TrimLeft(Lines[WithLine])));
    var Tail := Trim(Copy(Trim(Lines[WithLine]), Pos(' do', LowerCase(Trim(Lines[WithLine]))) + 3, MaxInt));
    var First := WithLine + 1;
    var Last := WithLine + 1;
    if Tail <> '' then
    begin
      Lines[WithLine] := Indent + Tail;
      First := WithLine;
      Last := WithLine;
    end
    else
    begin
      Delete(Lines, WithLine, 1);
      First := WithLine;
      Last := WithLine;
      if (Last <= High(Lines)) and SameText(Trim(Lines[Last]), 'begin') then
      begin
        var Depth := 0;
        for var Index := Last to High(Lines) do
        begin
          for var Word in LowerCase(Trim(Lines[Index])).Split([' ', ';', '(', ')']) do
            if (Word = 'begin') or (Word = 'case') or (Word = 'try') then
              Inc(Depth)
            else if Word = 'end' then
              Dec(Depth);
          if Depth = 0 then
          begin
            Last := Index;
            Break;
          end;
        end;
      end;
    end;
    { each member name (whole word, not after a dot, outside strings) gets the subject before it }
    for var Index := First to Min(Last, High(Lines)) do
    begin
      var Code := Lines[Index];
      var Rebuilt := '';
      var At := 1;
      while At <= Length(Code) do
      begin
        if Copy(Code, At, 2) = '//' then
        begin
          Rebuilt := Rebuilt + Copy(Code, At, MaxInt);
          Break;
        end
        else if Code[At] = '''' then
        begin
          var Close := Pos('''', Code, At + 1);
          if Close = 0 then Close := Length(Code);
          Rebuilt := Rebuilt + Copy(Code, At, Close - At + 1);
          At := Close + 1;
        end
        else if CharInSet(Code[At], ['A'..'Z', 'a'..'z', '_']) then
        begin
          var Start := At;
          while (At <= Length(Code)) and CharInSet(Code[At], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
            Inc(At);
          var Word := Copy(Code, Start, At - Start);
          var AfterDot := (Start > 1) and (Code[Start - 1] = '.');
          if not AfterDot and (Members.IndexOf(Word) >= 0) then
            Rebuilt := Rebuilt + Subject + '.' + Word
          else
            Rebuilt := Rebuilt + Word;
        end
        else
        begin
          Rebuilt := Rebuilt + Code[At];
          Inc(At);
        end;
      end;
      Lines[Index] := Rebuilt;
    end;
  finally
    Members.Free;
  end;
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  Result := True;
end;

function TIdeShell.CompleteCase(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  { the case line: the caret's, or the nearest above it }
  var CaseLine := -1;
  var Selector := '';
  for var Index := Min(AEditor.TextPosition.Line, High(Lines)) downto 0 do
  begin
    var Code := Trim(Lines[Index]);
    if LowerCase(Code).StartsWith('case ') and LowerCase(Code).EndsWith(' of') then
    begin
      CaseLine := Index;
      Selector := Trim(Copy(Code, 6, Length(Code) - 8));
      Break;
    end;
  end;
  if (CaseLine < 0) or not IsValidIdent(Selector) then
    Exit;
  { the selector's type: its declaration (Name: Type) in the text, the nearest above the case first }
  var TypeName := '';
  for var Index := CaseLine downto 0 do
  begin
    var Code := Lines[Index];
    var At := Pos(LowerCase(Selector), LowerCase(Code));
    while At > 0 do
    begin
      var Before := if At > 1 then Code[At - 1] else ' ';
      var Rest := TrimLeft(Copy(Code, At + Length(Selector), MaxInt));
      if not CharInSet(Before, ['A'..'Z', 'a'..'z', '0'..'9', '_']) and Rest.StartsWith(':') and not Rest.StartsWith(':=') then
      begin
        Rest := TrimLeft(Copy(Rest, 2, MaxInt));
        var Stop := 1;
        while (Stop <= Length(Rest)) and CharInSet(Rest[Stop], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do
          Inc(Stop);
        TypeName := Copy(Rest, 1, Stop - 1);
        Break;
      end;
      At := Pos(LowerCase(Selector), LowerCase(Code), At + 1);
    end;
    if TypeName <> '' then
      Break;
  end;
  if TypeName = '' then
    Exit;
  { the enumeration: this unit's or a project unit's }
  var Values: TArray<string> := nil;
  for var Known in KnownOutlines(AEditor) do
  begin
    var Found := Known.FindType(TypeName);
    if Assigned(Found) and (Found.Kind = okEnum) then
    begin
      for var Child := 0 to Found.Count - 1 do
        Values := Values + [Found[Child].Name];
      Break;
    end;
  end;
  if Length(Values) = 0 then
    Exit;
  { the case's own end (nested begin/case/try/record ends counted), its else, the values it has }
  var Depth := 0;
  var EndLine := -1;
  var ElseLine := -1;
  var Present := TStringList.Create;
  try
    Present.CaseSensitive := False;
    var BranchIndent := '';
    for var Index := CaseLine + 1 to High(Lines) do
    begin
      var Code := LowerCase(Trim(Lines[Index]));
      if (Depth = 0) and ((Code = 'end;') or (Code = 'end')) then
      begin
        EndLine := Index;
        Break;
      end;
      if (Depth = 0) and (Code = 'else') then
        ElseLine := Index;
      if (Depth = 0) and (ElseLine < 0) and (Pos(':', Code) > 0) and not Code.StartsWith('begin') then
      begin
        if BranchIndent = '' then
          BranchIndent := Copy(Lines[Index], 1, Length(Lines[Index]) - Length(TrimLeft(Lines[Index])));
        for var Label_ in Copy(Trim(Lines[Index]), 1, Pos(':', Trim(Lines[Index])) - 1).Split([',']) do
          Present.Add(Trim(Label_));
      end;
      for var Word in Code.Split([' ', ';', '(', ')']) do
        if (Word = 'begin') or (Word = 'case') or (Word = 'try') or (Word = 'record') then
          Inc(Depth)
        else if Word = 'end' then
          Dec(Depth);
    end;
    if EndLine < 0 then
      Exit;
    if BranchIndent = '' then
      BranchIndent := Copy(Lines[CaseLine], 1, Length(Lines[CaseLine]) - Length(TrimLeft(Lines[CaseLine]))) + '  ';
    var Missing: TArray<string> := nil;
    for var Value in Values do
      if Present.IndexOf(Value) < 0 then
        Missing := Missing + [BranchIndent + Value + ': ;'];
    if Length(Missing) = 0 then
      Exit;
    Insert(Missing, Lines, if ElseLine >= 0 then ElseLine else EndLine);
  finally
    Present.Free;
  end;
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  Result := True;
end;

procedure TIdeShell.CleanUsesCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Unused := UnusedUnits(Editor);
  if Length(Unused) = 0 then
  begin
    Log(PlainCaption(SRes(@SCmdRefactorCleanUses)).Replace('...', '') + ': 0');
    Exit;
  end;
  { Delphi's: the ones to take out, each with a box (all checked) }
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdRefactorCleanUses)), 320, 360);
  try
    var Boxes := TListBox.Create(Dialog);
    Boxes.Parent := Dialog;
    Boxes.Align := alClient;
    Boxes.ShowCheckBoxes := True;
    for var Name in Unused do
      Boxes.Items.Add(Name).Checked := True;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    var Chosen: TArray<string> := nil;
    for var Index := 0 to High(Unused) do
      if Boxes.Items[Index].Checked then
        Chosen := Chosen + [Unused[Index]];
    RemoveUsesUnits(Editor, Chosen);
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.AddUsesUnit(AEditor: TSCCodeEditor; const AUnit: string): Boolean;
begin
  Result := False;
  var Outline := ParseOutline(AEditor.Text);
  try
    for var Used in Outline.UsedUnits do
      if SameText(Used, AUnit) then
        Exit;
    { the clause to add to: the implementation's, else the first (the interface's, a program's) }
    var Clause: TOutlineNode := nil;
    for var Index := 0 to Outline.Root.Count - 1 do
      if Outline.Root[Index].Kind = okUses then
        if (Clause = nil) or Outline.Root[Index].InImplementation then
          Clause := Outline.Root[Index];
    var Caret := AEditor.TextPosition;
    if Assigned(Clause) and (Clause.Count > 0) then
    begin
      { after the clause's last unit (its name's end), before the ; }
      var Last := Clause[Clause.Count - 1];
      var LineText := AEditor.Lines[Last.Line - 1];
      var After := Last.Column + Length(Last.Name);
      if Last.Detail <> '' then
      begin
        { Name in 'File.pas': after the file }
        var InAt := Pos(Last.Detail, LineText);
        if InAt > 0 then
          After := InAt + Length(Last.Detail);
      end;
      { on a line of its own, indented as the last one }
      InsertText(AEditor, GetPosition(After, Last.Line - 1), ',' + sLineBreak + StringOfChar(' ', Max(Last.Column - 1, 2)) + AUnit);
      AEditor.TextPosition := Caret;
    end
    else
    begin
      { no clause: one after "implementation" (a unit) or after the program's first line }
      var InsertAfter := 0;
      for var Index := 0 to AEditor.Lines.Count - 1 do
        if SameText(Trim(AEditor.Lines[Index]), 'implementation') then
          InsertAfter := Index;
      if (InsertAfter = 0) and (Outline.UnitKind <> 'unit') then
        InsertAfter := Outline.Root.Line - 1;
      InsertLines(AEditor, InsertAfter + 1, ['', 'uses', '  ' + AUnit + ';']);
      AEditor.TextPosition := if Caret.Line > InsertAfter then GetPosition(Caret.Char, Caret.Line + 3) else Caret;
    end;
    Result := True;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.CompletionUsesUnit(AEditor: TSCCodeEditor; const AKeyword: string): string;
begin
  Result := '';
  { a member (X.Name) needs no unit }
  var Caret := AEditor.TextPosition;
  var LineText := if Caret.Line < AEditor.Lines.Count then AEditor.Lines[Caret.Line] else '';
  var Start := Min(Caret.Char, Length(LineText) + 1) - Length(AKeyword);
  if (Start > 1) and (LineText[Start - 1] = '.') then
    Exit;
  { this unit's own names }
  var Own := Outlines.Outline('', AEditor.Text);
  if Assigned(Own.FindType(AKeyword)) then
    Exit;
  for var Index := 0 to Own.Root.Count - 1 do
    if SameText(Own.Root[Index].Name, AKeyword) then
      Exit;
  var Units := UnitsDeclaring(AEditor, AKeyword);
  { one unit only, and not used already (a name in several is the user's choice: Find Unit) }
  if Length(Units) <> 1 then
    Exit;
  for var Used in Own.UsedUnits do
    if SameText(Used, Units[0]) then
      Exit;
  if AddUsesUnit(AEditor, Units[0]) then
    Result := Units[0];
end;

procedure TIdeShell.CompletionInserted(const ASender: TObject; const AKeyword: string);
begin
  if ASender is TSCCodeEditor then
  begin
    var Added := CompletionUsesUnit(TSCCodeEditor(ASender), AKeyword);
    if Added <> '' then
      Log(SRes(@SUnitAdded, [Added]));
  end;
end;

{ ATypeName is AOwner or descends from it (class(TBase) followed while known) }
function IsTypeOrDescendant(const AContext: TCodeContext; const ATypeName, AOwner: string): Boolean;
begin
  var TypeName := ATypeName;
  for var Step := 1 to 20 do
  begin
    if TypeName = '' then
      Exit(False);
    if SameText(TypeName, AOwner) then
      Exit(True);
    var Found: TOutlineNode := nil;
    for var Outline in AContext.Known do
      if Found = nil then
        Found := Outline.FindType(TypeName);
    if Found = nil then
      Exit(False);
    TypeName := '';
    var Open := Pos('(', Found.Detail);
    if Open > 0 then
      TypeName := Trim(Copy(Found.Detail, Open + 1, MaxInt).Split([',', ')'])[0]);
  end;
  Result := False;
end;

function TIdeShell.RenameSpots(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition; out AOldName: string;
  out AFormHandler: Boolean): TArray<TRenameSpot>;
begin
  Result := nil;
  AOldName := '';
  AFormHandler := False;
  var DeclFile: string;
  var DeclLine, DeclColumn: Integer;
  var Node: TOutlineNode;
  if not DeclarationAt(AEditor, APosition, DeclFile, DeclLine, DeclColumn, Node) or (Node = nil) then
    Exit;
  AOldName := Node.Name;
  if Pos('.', AOldName) > 0 then
    AOldName := Copy(AOldName, LastDelimiter('.', AOldName) + 1, MaxInt);
  { a member of a class (record, interface), or a global name }
  var Owner: TOutlineNode := nil;
  if (Node.Kind in [okField, okMethod, okProperty, okConst]) and Assigned(Node.Parent) and
    (Node.Parent.Kind in [okClass, okRecord, okInterface]) then
    Owner := Node.Parent;
  var DeclUnit := Outlines.Outline(DeclFile, UnitText(DeclFile)).UnitName;
  if Assigned(Owner) then
    for var Open in Designs do
      if SameText(Open.Designed.FormClassName, Owner.Name) then
        for var Index := 0 to Open.Designed.Events.Count - 1 do
          if SameText(Open.Designed.Events.ValueFromIndex[Index], AOldName) then
            AFormHandler := True;
  for var FileName in SearchFiles('*.pas;*.dpr', FFolder) do
  begin
    var Context := ContextOfFile(FileName);
    var Own := Context.Known[0];
    var Tokens := Tokenize(string.Join(#10, Context.Lines));
    for var Index := 0 to High(Tokens) do
    begin
      var Token := Tokens[Index];
      if (Token.Kind <> tkIdentifier) or not SameText(Token.Text, AOldName) then
        Continue;
      var AfterDot := (Index > 0) and Tokens[Index - 1].IsWord('.');
      var Before := if (Index > 1) and AfterDot then Tokens[Index - 2] else Default(TToken);
      var Take := False;
      if Owner = nil then
        { a global name: bare, or after its unit's name }
        Take := not AfterDot or ((Before.Kind = tkIdentifier) and SameText(Before.Text, DeclUnit))
      else if SameText(ExpandFileName(FileName), ExpandFileName(DeclFile)) and (Token.Line >= Owner.Line) and
        (Token.Line <= Owner.EndLine) then
        { in the class's declaration }
        Take := True
      else if AfterDot and (Before.Kind = tkIdentifier) and IsTypeOrDescendant(Context, Before.Text, Owner.Name) and
        (Index > 2) and not Tokens[Index - 3].IsWord('.') then
        { TClass.Name (a method's heading, a class member's use) }
        Take := True
      else if AfterDot then
      begin
        { X.Name: X's type is the class or a descendant }
        var LineText := Context.Lines[Token.Line - 1];
        var Chain := ChainBefore(LineText, Token.Column - 1);
        Take := IsTypeOrDescendant(Context, ChainTypeIn(Context, Chain, Token.Line), Owner.Name);
      end
      else
        { bare, inside a method of the class or a descendant }
        for var Routine := 0 to Own.Root.Count - 1 do
        begin
          var Body := Own.Root[Routine];
          if (Body.Kind = okRoutine) and (Body.Line <= Token.Line) and (Body.EndLine >= Token.Line) and (Pos('.', Body.Name) > 0) and
            IsTypeOrDescendant(Context, Copy(Body.Name, 1, LastDelimiter('.', Body.Name) - 1), Owner.Name) then
            Take := True;
        end;
      if not Take then
        Continue;
      var Spot: TRenameSpot;
      Spot.FileName := FileName;
      Spot.Line := Token.Line;
      Spot.Column := Token.Column;
      Spot.Text := Trim(Context.Lines[Token.Line - 1]);
      Result := Result + [Spot];
    end;
  end;
end;

function TIdeShell.ApplyRename(const ASpots: TArray<TRenameSpot>; const AOldName, ANewName: string; AFormHandler: Boolean): Integer;
begin
  Result := 0;
  var Files := TStringList.Create;
  try
    Files.Sorted := True;
    Files.Duplicates := dupIgnore;
    for var Spot in ASpots do
      Files.Add(Spot.FileName);
    for var FileName in Files do
    begin
      var Lines := UnitText(FileName).Replace(#13#10, #10).Split([#10]);
      { right to left, bottom to top: the columns before each change stay right }
      for var Index := High(ASpots) downto 0 do
      begin
        var Spot := ASpots[Index];
        if not SameText(Spot.FileName, FileName) or (Spot.Line > Length(Lines)) then
          Continue;
        var LineText := Lines[Spot.Line - 1];
        if SameText(Copy(LineText, Spot.Column, Length(AOldName)), AOldName) then
        begin
          Lines[Spot.Line - 1] := Copy(LineText, 1, Spot.Column - 1) + ANewName + Copy(LineText, Spot.Column + Length(AOldName), MaxInt);
          Inc(Result);
        end;
      end;
      SetUnitText(FileName, string.Join(sLineBreak, Lines), False);
    end;
  finally
    Files.Free;
  end;
  { the forms that name the method as a handler }
  if AFormHandler then
    for var Open in Designs do
      for var Index := 0 to Open.Designed.Events.Count - 1 do
        if SameText(Open.Designed.Events.ValueFromIndex[Index], AOldName) then
        begin
          Open.Designed.Events.ValueFromIndex[Index] := ANewName;
          Open.Modified := True;
        end;
end;

procedure TIdeShell.RenameCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var OldName: string;
  var FormHandler: Boolean;
  var Spots := RenameSpots(Editor, Editor.TextPosition, OldName, FormHandler);
  if Length(Spots) = 0 then
  begin
    Log(SRes(@SDeclarationNotFound));
    Exit;
  end;
  if UI.Forms.Application.Unattended then
    Exit;
  { the new name over the places it changes (Delphi's refactoring preview) }
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdRefactorRename)), 560, 420);
  try
    var NameLabel := TSCLabel.Create(Dialog);
    NameLabel.Parent := Dialog;
    NameLabel.Caption := SRes(@SRenameNewName);
    NameLabel.SetBounds(12, 12, 520, 20);
    var NewName := TSCEdit.Create(Dialog);
    NewName.Parent := Dialog;
    NewName.Text := OldName;
    NewName.SetBounds(12, 34, 520, 28);
    { a box per place: one left out keeps the old name }
    var List := TListBox.Create(Dialog);
    List.Parent := Dialog;
    List.SetBounds(12, 72, 520, 250);
    List.ShowCheckBoxes := True;
    for var Spot in Spots do
      List.Items.Add(Format('%s(%d): %s', [ExtractFileName(Spot.FileName), Spot.Line, Spot.Text]));
    for var SpotIndex := 0 to List.Items.Count - 1 do
      List.Items[SpotIndex].Checked := True;
    Dialog.ActiveControl := NewName;
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    var Wanted := Trim(NewName.Text);
    if not IsValidIdent(Wanted) or SameText(Wanted, OldName) and (Wanted = OldName) then
      Exit;
    var Chosen: TArray<TRenameSpot> := nil;
    for var SpotIndex := 0 to High(Spots) do
      if (SpotIndex >= List.Items.Count) or List.Items[SpotIndex].Checked then
        Chosen := Chosen + [Spots[SpotIndex]];
    var Changed := ApplyRename(Chosen, OldName, Wanted, FormHandler);
    Log(SRes(@SRenamed, [OldName, Wanted, Changed]));
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.GuessType(AEditor: TSCCodeEditor; const AName: string; ALine: Integer): string;
begin
  Result := '';
  { the first "Name :=" from the routine's start (or 200 lines up) to the caret's line and a little after }
  var First := Max(0, ALine - 200);
  for var LineIndex := First to Min(AEditor.Lines.Count - 1, ALine + 20) do
  begin
    var Code := Trim(AEditor.Lines[LineIndex]);
    if SameText(Copy(Code, 1, 4), 'var ') then
      Code := Trim(Copy(Code, 5, MaxInt));
    if not SameText(Copy(Code, 1, Length(AName)), AName) then
      Continue;
    var Rest := Trim(Copy(Code, Length(AName) + 1, MaxInt));
    if not Rest.StartsWith(':=') then
      Continue;
    var Value := Trim(Copy(Rest, 3, MaxInt)).TrimRight([';', ' ']);
    if Value = '' then
      Continue;
    if Value.StartsWith('''') or Value.StartsWith('$''') then
      Exit('string');
    if SameText(Value, 'True') or SameText(Value, 'False') then
      Exit('Boolean');
    var Number: Int64;
    if TryStrToInt64(Value, Number) then
      Exit('Integer');
    var Real: Double;
    if TryStrToFloat(Value, Real, TFormatSettings.Invariant) then
      Exit('Double');
    { T.Create(...) }
    var Dot := Pos('.', Value);
    if (Dot > 1) and SameText(Copy(Value, Dot + 1, 6), 'Create') then
      Exit(Copy(Value, 1, Dot - 1));
    { a name or a chain: its type }
    var Chain := Value;
    var Stop := 1;
    while (Stop <= Length(Chain)) and CharInSet(Chain[Stop], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '(', ')', '[', ']']) do
      Inc(Stop);
    Chain := Copy(Chain, 1, Stop - 1);
    if Chain <> '' then
      Exit(ChainTypeOf(AEditor, Chain, LineIndex + 1));
  end;
end;

function TIdeShell.DeclareVariable(AEditor: TSCCodeEditor; const AName, AType: string): Boolean;
begin
  Result := False;
  var Caret := AEditor.TextPosition;
  if (Caret.Line >= AEditor.Lines.Count) or not IsValidIdent(AName) then
    Exit;
  var LineText := AEditor.Lines[Caret.Line];
  var Code := TrimLeft(LineText);
  var Indent := Copy(LineText, 1, Length(LineText) - Length(Code));
  if SameText(Copy(Code, 1, Length(AName)), AName) and Trim(Copy(Code, Length(AName) + 1, MaxInt)).StartsWith(':=') then
  begin
    { an inline var where it is first set }
    InsertText(AEditor, GetPosition(Length(Indent) + 1, Caret.Line), 'var ');
    AEditor.TextPosition := GetPosition(Caret.Char + 4, Caret.Line);
    Exit(True);
  end;
  if AType = '' then
    Exit;
  InsertLines(AEditor, Caret.Line, [Indent + 'var ' + AName + ': ' + AType + ';']);
  AEditor.TextPosition := GetPosition(Caret.Char, Caret.Line + 1);
  Result := True;
end;

function TIdeShell.DeclareField(AEditor: TSCCodeEditor; const AName, AType: string): Boolean;
begin
  Result := False;
  if not IsValidIdent(AName) or (AType = '') then
    Exit;
  var Caret := AEditor.TextPosition;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var Outline := ParseOutline(string.Join(#10, Lines));
  try
    { the class of the method around the caret }
    var ClassName := '';
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Body := Outline.Root[Index];
      if (Body.Kind = okRoutine) and (Body.Line <= Caret.Line + 1) and (Body.EndLine >= Caret.Line + 1) and (Pos('.', Body.Name) > 0) then
        ClassName := Copy(Body.Name, 1, LastDelimiter('.', Body.Name) - 1);
    end;
    var ClassNode := if ClassName <> '' then Outline.FindType(ClassName) else nil;
    if (ClassNode = nil) or (ClassNode.Kind <> okClass) or Assigned(ClassNode.Find(AName, okField)) then
      Exit;
    var ClassLine := ClassNode.Line - 1;
    var ClassIndent := Copy(Lines[ClassLine], 1, Length(Lines[ClassLine]) - Length(TrimLeft(Lines[ClassLine])));
    var Field := ClassIndent + '  ' + AName + ': ' + AType + ';';
    { after the class's private line, else a private part right after the class's line }
    var PrivateLine := -1;
    for var LineIndex := ClassLine + 1 to Min(ClassNode.EndLine - 1, High(Lines)) do
      if SameText(Trim(Lines[LineIndex]), 'private') then
      begin
        PrivateLine := LineIndex;
        Break;
      end;
    var Inserted := 1;
    if PrivateLine >= 0 then
      InsertLines(AEditor, PrivateLine + 1, [Field])
    else
    begin
      InsertLines(AEditor, ClassLine + 1, [ClassIndent + 'private', Field]);
      Inserted := 2;
    end;
    AEditor.TextPosition := GetPosition(Caret.Char, Caret.Line + Inserted);
    Result := True;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.SurroundWith(AEditor: TSCCodeEditor; const AKind: string): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var First := AEditor.TextPosition.Line;
  var Last := First;
  if AEditor.SelectionAvailable then
  begin
    First := AEditor.SelectionStartPosition.Line;
    Last := AEditor.SelectionEndPosition.Line;
    if (Last > First) and (AEditor.SelectionEndPosition.Char <= 1) then
      Dec(Last);
  end;
  if (First < 0) or (Last > High(Lines)) then
    Exit;
  var Indent := Copy(Lines[First], 1, Length(Lines[First]) - Length(TrimLeft(Lines[First])));
  var Inner: TArray<string> := nil;
  for var Index := First to Last do
    Inner := Inner + [if Trim(Lines[Index]) = '' then '' else '  ' + Lines[Index]];
  var Head, Tail: TArray<string>;
  { where the caret goes: a line of the result (relative to First) and its column }
  var CaretLine, CaretChar: Integer;
  if AKind = 'begin' then
  begin
    Head := [Indent + 'begin'];
    Tail := [Indent + 'end;'];
    CaretLine := 1;
    CaretChar := Length(Indent) + 3;
  end
  else if AKind = 'finally' then
  begin
    Head := [Indent + 'try'];
    Tail := [Indent + 'finally', Indent + '  ', Indent + 'end;'];
    CaretLine := 1 + Length(Inner) + 1;
    CaretChar := Length(Indent) + 3;
  end
  else if AKind = 'except' then
  begin
    Head := [Indent + 'try'];
    Tail := [Indent + 'except', Indent + '  on E: Exception do', Indent + '    ', Indent + 'end;'];
    CaretLine := 1 + Length(Inner) + 2;
    CaretChar := Length(Indent) + 5;
  end
  else if (AKind = 'if') or (AKind = 'for') or (AKind = 'while') then
  begin
    var Opening := if AKind = 'if' then 'if  then' else if AKind = 'for' then 'for var I := 0 to  do' else 'while  do';
    Head := [Indent + Opening, Indent + 'begin'];
    Tail := [Indent + 'end;'];
    CaretLine := 0;
    CaretChar := Length(Indent) + (if AKind = 'if' then 4 else if AKind = 'for' then 19 else 7);
  end
  else
    Exit;
  var Output: TArray<string> := Copy(Lines, 0, First) + Head + Inner + Tail + Copy(Lines, Last + 1, MaxInt);
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Output));
  AEditor.TextPosition := GetPosition(CaretChar, First + CaretLine);
  Result := True;
end;

function TIdeShell.DuplicateLine(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if (AEditor = nil) or (AEditor.TextPosition.Line >= AEditor.Lines.Count) then
    Exit;
  var Line := AEditor.TextPosition.Line;
  InsertLines(AEditor, Line + 1, [AEditor.Lines[Line]]);
  AEditor.TextPosition := GetPosition(AEditor.TextPosition.Char, Line + 1);
  Result := True;
end;

function TIdeShell.ExtractMethod(AEditor: TSCCodeEditor; const AName: string): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not AEditor.SelectionAvailable or not IsValidIdent(AName) then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  { whole lines: from the selection's first to its last (one ending at a line's start leaves that line) }
  var First := AEditor.SelectionStartPosition.Line;
  var Last := AEditor.SelectionEndPosition.Line;
  if (Last > First) and (AEditor.SelectionEndPosition.Char <= 1) then
    Dec(Last);
  if (First < 0) or (Last >= Length(Lines)) then
    Exit;
  var Outline := ParseOutline(string.Join(#10, Lines));
  try
    { the routine the lines are in }
    var Routine: TOutlineNode := nil;
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Body := Outline.Root[Index];
      if (Body.Kind = okRoutine) and (Body.Line <= First + 1) and (Body.EndLine >= Last + 1) then
        Routine := Body;
    end;
    if Routine = nil then
      Exit;
    { its parameters, its var part and the inline vars before the lines: name -> type }
    var Known := TStringList.Create;
    try
      Known.CaseSensitive := False;
      var Head := '';
      for var LineIndex := Routine.Line - 1 to First - 1 do
        Head := Head + Lines[LineIndex] + #10;
      var Tokens := Tokenize(Head);
      var Position := 0;
      { the header's parameter list }
      while (Position < High(Tokens)) and not ((Tokens[Position].Kind = tkSymbol) and ((Tokens[Position].Text = '(') or (Tokens[Position].Text = ';'))) do
        Inc(Position);
      var Names: TArray<string> := nil;
      if (Position < High(Tokens)) and (Tokens[Position].Text = '(') then
      begin
        Inc(Position);
        while (Position < High(Tokens)) and (Tokens[Position].Text <> ')') do
        begin
          var Token := Tokens[Position];
          if Token.IsWord('const') or Token.IsWord('var') or Token.IsWord('out') or Token.IsWord('constref') then
          else if Token.Kind = tkIdentifier then
            Names := Names + [Token.Text]
          else if Token.Text = ':' then
          begin
            var TypeText := '';
            Inc(Position);
            while (Position < High(Tokens)) and (Tokens[Position].Text <> ';') and (Tokens[Position].Text <> ')') and (Tokens[Position].Text <> '=') do
            begin
              TypeText := TypeText + (if TypeText = '' then '' else ' ') + Tokens[Position].Text;
              Inc(Position);
            end;
            for var Name in Names do
              Known.Values[Name] := TypeText;
            Names := nil;
            Continue;
          end;
          Inc(Position);
        end;
      end;
      { the var part up to begin, then the inline vars }
      var InVar := False;
      var InBody := False;
      Names := nil;
      while Position < High(Tokens) do
      begin
        var Token := Tokens[Position];
        if Token.IsWord('begin') then
        begin
          InBody := True;
          InVar := False;
        end
        else if not InBody and Token.IsWord('var') then
          InVar := True
        else if not InBody and (Token.IsWord('const') or Token.IsWord('type') or Token.IsWord('procedure') or Token.IsWord('function')) then
          InVar := False
        else if InVar and (Token.Kind = tkIdentifier) then
          Names := Names + [Token.Text]
        else if InVar and (Token.Text = ':') then
        begin
          var TypeText := '';
          Inc(Position);
          while (Position < High(Tokens)) and (Tokens[Position].Text <> ';') and (Tokens[Position].Text <> '=') do
          begin
            TypeText := TypeText + (if TypeText = '' then '' else ' ') + Tokens[Position].Text;
            Inc(Position);
          end;
          for var Name in Names do
            Known.Values[Name] := TypeText;
          Names := nil;
          Continue;
        end
        else if InBody and Token.IsWord('var') and (Position + 1 < High(Tokens)) and (Tokens[Position + 1].Kind = tkIdentifier) then
        begin
          var Name := Tokens[Position + 1].Text;
          var TypeText := '';
          if (Position + 2 < High(Tokens)) and (Tokens[Position + 2].Text = ':') then
          begin
            var Stop := Position + 3;
            while (Stop < High(Tokens)) and (Tokens[Stop].Text <> ';') and (Tokens[Stop].Text <> ':=') do
            begin
              TypeText := TypeText + (if TypeText = '' then '' else ' ') + Tokens[Stop].Text;
              Inc(Stop);
            end;
          end
          else
            TypeText := GuessType(AEditor, Name, Routine.Line - 1 + Tokens[Position].Line - 1);
          if TypeText <> '' then
            Known.Values[Name] := TypeText;
        end;
        Inc(Position);
      end;
      { what the lines use of them, and what they assign; Exit and Result stay where they mean the routine }
      var Selected := '';
      for var LineIndex := First to Last do
        Selected := Selected + Lines[LineIndex] + #10;
      var Used := Tokenize(Selected);
      var Parameters := TStringList.Create;
      var Assigned_ := TStringList.Create;
      try
        Parameters.CaseSensitive := False;
        for var Index := 0 to High(Used) do
        begin
          var Token := Used[Index];
          if Token.IsWord('Exit') or Token.IsWord('Result') then
          begin
            Log(SRes(@SExtractMethodExit));
            Exit;
          end;
          if (Token.Kind <> tkIdentifier) or (Known.IndexOfName(Token.Text) < 0) then
            Continue;
          { a field or method of something (X.Name) is not the local }
          if (Index > 0) and (Used[Index - 1].Text = '.') then
            Continue;
          if Parameters.IndexOf(Known.Names[Known.IndexOfName(Token.Text)]) < 0 then
            Parameters.Add(Known.Names[Known.IndexOfName(Token.Text)]);
          if (Index < High(Used)) and (Used[Index + 1].Text = ':=') then
            Assigned_.Add(LowerCase(Token.Text));
        end;
        var Declared := '';
        var Arguments := '';
        for var Name in Parameters do
        begin
          var Mode := if Assigned_.IndexOf(LowerCase(Name)) >= 0 then 'var ' else '';
          Declared := Declared + (if Declared = '' then '' else '; ') + Mode + Name + ': ' + Known.Values[Name];
          Arguments := Arguments + (if Arguments = '' then '' else ', ') + Name;
        end;
        if Declared <> '' then
          Declared := '(' + Declared + ')';
        if Arguments <> '' then
          Arguments := '(' + Arguments + ')';
        { the lines in the new routine: indented two, as Delphi lays a routine out }
        var Indent := MaxInt;
        for var LineIndex := First to Last do
          if Trim(Lines[LineIndex]) <> '' then
            Indent := Min(Indent, Length(Lines[LineIndex]) - Length(TrimLeft(Lines[LineIndex])));
        if Indent = MaxInt then
          Indent := 0;
        var CallIndent := Copy(Lines[First], 1, Length(Lines[First]) - Length(TrimLeft(Lines[First])));
        var ClassName := if Pos('.', Routine.Name) > 0 then Copy(Routine.Name, 1, LastDelimiter('.', Routine.Name) - 1) else '';
        var NewRoutine: TArray<string> := ['procedure ' + (if ClassName <> '' then ClassName + '.' else '') + AName + Declared + ';', 'begin'];
        for var LineIndex := First to Last do
          NewRoutine := NewRoutine + [if Trim(Lines[LineIndex]) = '' then '' else '  ' + Copy(Lines[LineIndex], Indent + 1, MaxInt)];
        NewRoutine := NewRoutine + ['end;', ''];
        { the text: the call in place of the lines, the routine above the one they were in, the declaration }
        var Result_: TArray<string> := nil;
        var HeaderLine := Routine.Line - 1;
        { a comment right above the routine stays with it }
        while (HeaderLine > 0) and (Trim(Lines[HeaderLine - 1]).StartsWith('{') or Trim(Lines[HeaderLine - 1]).StartsWith('//')) do
          Dec(HeaderLine);
        for var LineIndex := 0 to High(Lines) do
        begin
          if LineIndex = HeaderLine then
            Result_ := Result_ + NewRoutine;
          if LineIndex = First then
            Result_ := Result_ + [CallIndent + AName + Arguments + ';']
          else if (LineIndex > First) and (LineIndex <= Last) then
            Continue
          else
            Result_ := Result_ + [Lines[LineIndex]];
        end;
        if ClassName <> '' then
        begin
          var ClassNode := Outline.FindType(ClassName);
          if (ClassNode = nil) or (ClassNode.Kind <> okClass) then
            Exit;
          var ClassLine := ClassNode.Line - 1;
          var ClassIndent := Copy(Lines[ClassLine], 1, Length(Lines[ClassLine]) - Length(TrimLeft(Lines[ClassLine])));
          var Declaration := ClassIndent + '  procedure ' + AName + Declared + ';';
          { after the class's private line (its fields first), else a private part right after the class's line }
          var InsertAt := -1;
          for var LineIndex := ClassLine + 1 to Min(ClassNode.EndLine - 1, High(Lines)) do
            if SameText(Trim(Lines[LineIndex]), 'private') then
            begin
              InsertAt := LineIndex + 1;
              { past the fields: a method comes after them }
              while (InsertAt < ClassNode.EndLine - 1) and (Pos(':', Lines[InsertAt]) > 0) and
                not Trim(Lines[InsertAt]).StartsWith('procedure') and not Trim(Lines[InsertAt]).StartsWith('function') and
                not SameText(Trim(Lines[InsertAt]), 'protected') and not SameText(Trim(Lines[InsertAt]), 'public') do
                Inc(InsertAt);
              Break;
            end;
          var Added: TArray<string> := [Declaration];
          if InsertAt < 0 then
          begin
            InsertAt := ClassLine + 1;
            Added := [ClassIndent + 'private', Declaration];
          end;
          { the declaration is above everything else that moved }
          Insert(Added, Result_, InsertAt);
        end;
        ReplaceEditorText(AEditor, string.Join(sLineBreak, Result_));
        { the caret on the call }
        var CallLine := 0;
        for var LineIndex := 0 to High(Result_) do
          if Result_[LineIndex] = CallIndent + AName + Arguments + ';' then
            CallLine := LineIndex;
        AEditor.TextPosition := GetPosition(Length(CallIndent) + 1, CallLine);
        Result := True;
      finally
        Assigned_.Free;
        Parameters.Free;
      end;
    finally
      Known.Free;
    end;
  finally
    Outline.Free;
  end;
end;

{ the quoted text around the caret: its 1-based columns (quotes included), '' none }
function TIdeShell.StringLiteralAt(AEditor: TSCCodeEditor; out AStart, AStop: Integer): string;
begin
  Result := '';
  AStart := 0;
  AStop := 0;
  var Caret := AEditor.TextPosition;
  if Caret.Line >= AEditor.Lines.Count then
    Exit;
  var Line := AEditor.Lines[Caret.Line];
  var Index := 1;
  while Index <= Length(Line) do
  begin
    if (Line[Index] = '/') and (Index < Length(Line)) and (Line[Index + 1] = '/') then
      Break;
    if Line[Index] = '''' then
    begin
      var Start := Index;
      Inc(Index);
      while Index <= Length(Line) do
      begin
        if Line[Index] = '''' then
        begin
          if (Index < Length(Line)) and (Line[Index + 1] = '''') then
            Inc(Index, 2)
          else
            Break;
        end
        else
          Inc(Index);
      end;
      if (Caret.Char >= Start) and (Caret.Char <= Index + 1) then
      begin
        AStart := Start;
        AStop := Index;
        Exit(Copy(Line, Start, Index - Start + 1));
      end;
    end;
    Inc(Index);
  end;
end;

function TIdeShell.ExtractResourceString(AEditor: TSCCodeEditor; const AName: string; const ASection: string): Boolean;
begin
  Result := False;
  var Start, Stop: Integer;
  var Literal := '';
  { a constant: the selection on one line first (a number, an expression) }
  if (ASection = 'const') and AEditor.SelectionAvailable and
    (AEditor.SelectionStartPosition.Line = AEditor.SelectionEndPosition.Line) then
  begin
    var Selected := AEditor.Text.Replace(#13#10, #10).Split([#10])[AEditor.SelectionStartPosition.Line];
    Start := AEditor.SelectionStartPosition.Char;
    Stop := AEditor.SelectionEndPosition.Char - 1;
    Literal := Trim(Copy(Selected, Start, Stop - Start + 1));
    AEditor.TextPosition := AEditor.SelectionStartPosition;
  end
  else
    Literal := StringLiteralAt(AEditor, Start, Stop);
  if (Literal = '') or not IsValidIdent(AName) then
    Exit;
  var CaretLine := AEditor.TextPosition.Line;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  { the implementation line, and a resourcestring section right after it }
  var Implementation_ := -1;
  for var Index := 0 to High(Lines) do
    if SameText(Trim(Lines[Index]), 'implementation') then
    begin
      Implementation_ := Index;
      Break;
    end;
  if (Implementation_ < 0) or (Implementation_ >= CaretLine) then
    Exit;
  var Line := Lines[CaretLine];
  Lines[CaretLine] := Copy(Line, 1, Start - 1) + AName + Copy(Line, Stop + 1, MaxInt);
  var Section := -1;
  for var Index := Implementation_ + 1 to CaretLine - 1 do
    if SameText(Trim(Lines[Index]), ASection) then
    begin
      Section := Index;
      Break;
    end
    else if (Trim(Lines[Index]) <> '') and not SameText(Trim(Lines[Index]), 'uses') and not Lines[Index].StartsWith('  ') then
      Break;
  var Declaration := '  ' + AName + ' = ' + Literal + ';';
  if Section >= 0 then
  begin
    { at the end of the section }
    var At := Section + 1;
    while (At < Length(Lines)) and Lines[At].StartsWith('  ') and (Trim(Lines[At]) <> '') do
      Inc(At);
    Insert([Declaration], Lines, At);
  end
  else
  begin
    { after the implementation's uses clause when it has one }
    var At := Implementation_ + 1;
    while (At < Length(Lines)) and (Trim(Lines[At]) = '') do
      Inc(At);
    if (At < Length(Lines)) and SameText(Trim(Lines[At]), 'uses') then
    begin
      while (At < Length(Lines)) and not Lines[At].TrimRight.EndsWith(';') do
        Inc(At);
      Inc(At);
    end
    else
      At := Implementation_ + 1;
    Insert(['', ASection, Declaration], Lines, At);
  end;
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  Result := True;
end;

{ AText with the unit name AOld written ANew: in the unit line, the uses clauses (to their ';') and as a
  qualifier (AOld.) - whole words, any case, outside strings and comments only as far as these simple rules go }
function RenameUnitInText(const AText, AOld, ANew: string): string;
begin
  var Lines := AText.Replace(#13#10, #10).Split([#10]);
  var InUses := False;
  for var Index := 0 to High(Lines) do
  begin
    var Code := Lines[Index];
    var Lower := LowerCase(Trim(Code));
    if Lower.StartsWith('uses') and ((Length(Lower) = 4) or not CharInSet(Lower[5], ['a'..'z', '0'..'9', '_'])) then
      InUses := True;
    var IsUnitLine := Lower.StartsWith('unit ') or Lower.StartsWith('program ') or Lower.StartsWith('library ');
    { each whole word AOld: in a uses clause or the unit line, or followed by a dot }
    var Rebuilt := '';
    var At := 1;
    while At <= Length(Code) do
    begin
      if (Code[At] = '''') then
      begin
        var Close := Pos('''', Code, At + 1);
        if Close = 0 then
          Close := Length(Code);
        Rebuilt := Rebuilt + Copy(Code, At, Close - At + 1);
        At := Close + 1;
        Continue;
      end;
      if Copy(Code, At, 2) = '//' then
      begin
        Rebuilt := Rebuilt + Copy(Code, At, MaxInt);
        Break;
      end;
      var Before := if At > 1 then Code[At - 1] else ' ';
      var After := if At + Length(AOld) <= Length(Code) then Code[At + Length(AOld)] else ' ';
      if SameText(Copy(Code, At, Length(AOld)), AOld) and not CharInSet(Before, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) and
        not CharInSet(After, ['A'..'Z', 'a'..'z', '0'..'9', '_']) and (InUses or IsUnitLine or (After = '.')) then
      begin
        Rebuilt := Rebuilt + ANew;
        Inc(At, Length(AOld));
        Continue;
      end;
      Rebuilt := Rebuilt + Code[At];
      Inc(At);
    end;
    Lines[Index] := Rebuilt;
    if InUses and Code.Contains(';') then
      InUses := False;
  end;
  Result := string.Join(sLineBreak, Lines);
end;

{ 'Hello ' + Name + '!' -> Format('Hello %s!', [Name]): the + at the top level (outside strings and brackets) split it,
  string literals are the text (a % doubled), the rest the arguments; '' when it is not a concatenation with both }
function FormatOfConcatenation(const AText: string): string;
begin
  Result := '';
  var Parts: TArray<string> := nil;
  var Depth := 0;
  var InString := False;
  var Start := 1;
  for var At := 1 to Length(AText) do
  begin
    var Ch := AText[At];
    if Ch = '''' then
      InString := not InString
    else if not InString then
      if CharInSet(Ch, ['(', '[']) then
        Inc(Depth)
      else if CharInSet(Ch, [')', ']']) then
        Dec(Depth)
      else if (Ch = '+') and (Depth = 0) then
      begin
        Parts := Parts + [Trim(Copy(AText, Start, At - Start))];
        Start := At + 1;
      end;
  end;
  Parts := Parts + [Trim(Copy(AText, Start, MaxInt))];
  if Length(Parts) < 2 then
    Exit;
  var Pattern := '';
  var Arguments: TArray<string> := nil;
  for var Part in Parts do
    if (Length(Part) >= 2) and Part.StartsWith('''') and Part.EndsWith('''') and
      not Copy(Part, 2, Length(Part) - 2).Replace('''''', '').Contains('''') then
      Pattern := Pattern + Copy(Part, 2, Length(Part) - 2).Replace('%', '%%')
    else if Part <> '' then
    begin
      Pattern := Pattern + '%s';
      Arguments := Arguments + [Part];
    end
    else
      Exit;
  if Length(Arguments) = 0 then
    Exit;
  Result := 'Format(''' + Pattern + ''', [' + string.Join(', ', Arguments) + '])';
end;

{ a routine header's parameter list with const before its managed value parameters ('' when none changed) }
function ConstParameterList(const AHeader: string): string;
begin
  Result := '';
  var Open := Pos('(', AHeader);
  var Close := AHeader.LastIndexOf(')') + 1;
  if (Open = 0) or (Close <= Open) then
    Exit;
  var Groups := Copy(AHeader, Open + 1, Close - Open - 1).Split([';']);
  var Changed := False;
  for var Index := 0 to High(Groups) do
  begin
    var Group := Trim(Groups[Index]);
    var Lower := LowerCase(Group);
    if Lower.StartsWith('var ') or Lower.StartsWith('const ') or Lower.StartsWith('out ') or (Pos(':', Group) = 0) then
      Continue;
    var TypeName := Trim(Copy(Group, Pos(':', Group) + 1, MaxInt));
    if Pos('=', TypeName) > 0 then
      TypeName := Trim(Copy(TypeName, 1, Pos('=', TypeName) - 1));
    var LowerType := LowerCase(TypeName);
    var Managed := (LowerType = 'string') or (LowerType = 'ansistring') or (LowerType = 'unicodestring') or
      (LowerType = 'widestring') or (LowerType = 'variant') or (LowerType = 'olevariant') or
      LowerType.StartsWith('tarray<') or LowerType.StartsWith('array of') or
      ((Length(TypeName) > 1) and (TypeName[1] = 'I') and CharInSet(TypeName[2], ['A'..'Z']));
    if not Managed then
      Continue;
    Groups[Index] := (if Index > 0 then ' ' else '') + 'const ' + Group;
    Changed := True;
  end;
  if not Changed then
    Exit;
  for var Index := 1 to High(Groups) do
    if not Groups[Index].StartsWith(' ') then
      Groups[Index] := ' ' + TrimLeft(Groups[Index]);
  Result := Copy(AHeader, 1, Open) + TrimLeft(string.Join(';', Groups)) + Copy(AHeader, Close, MaxInt);
end;

function TIdeShell.ConstParameters(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  { the routine's name: on the caret's line, or the nearest header above it }
  var Name := '';
  for var Index := AEditor.TextPosition.Line downto 0 do
  begin
    var Code := LowerCase(Trim(Lines[Index]));
    if Code.StartsWith('procedure ') or Code.StartsWith('function ') or Code.StartsWith('constructor ') or
      Code.StartsWith('class procedure ') or Code.StartsWith('class function ') then
    begin
      { the word before the parameter list: Name, or TClass.Name }
      var Head := Trim(Lines[Index]);
      if Pos('(', Head) > 0 then
        Head := Copy(Head, 1, Pos('(', Head) - 1);
      Head := Trim(Head.TrimRight([';', ':']));
      Name := Copy(Head, Head.LastIndexOfAny([' ', '.']) + 2, MaxInt);
      Break;
    end;
  end;
  if Name = '' then
    Exit;
  { every one-line header of that name: the declaration and the body }
  for var Index := 0 to High(Lines) do
  begin
    var Code := Trim(Lines[Index]);
    var Lower := LowerCase(Code);
    if not (Lower.StartsWith('procedure ') or Lower.StartsWith('function ') or Lower.StartsWith('constructor ') or
      Lower.StartsWith('class ')) then
      Continue;
    var Named := Lower.Contains(' ' + LowerCase(Name) + '(') or Lower.Contains('.' + LowerCase(Name) + '(');
    if not Named then
      Continue;
    var Changed := ConstParameterList(Lines[Index]);
    if Changed <> '' then
    begin
      Lines[Index] := Changed;
      Result := True;
    end;
  end;
  if Result then
    ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
end;

function TIdeShell.ConvertToFormat(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not AEditor.SelectionAvailable then
    Exit;
  var Start := AEditor.SelectionStartPosition;
  var Stop := AEditor.SelectionEndPosition;
  if Start.Line <> Stop.Line then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var Line := Lines[Start.Line];
  var Converted := FormatOfConcatenation(Copy(Line, Start.Char, Stop.Char - Start.Char));
  if Converted = '' then
    Exit;
  Lines[Start.Line] := Copy(Line, 1, Start.Char - 1) + Converted + Copy(Line, Stop.Char, MaxInt);
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  AEditor.TextPosition := GetPosition(Start.Char, Start.Line);
  Result := True;
end;

function TIdeShell.RenameUnit(const AUnitFile, ANewName: string): string;
begin
  Result := '';
  var OldName := ChangeFileExt(ExtractFileName(AUnitFile), '');
  var NewFile := ExtractFilePath(AUnitFile) + ANewName + ExtractFileExt(AUnitFile);
  if not IsValidIdent(ANewName, True) or SameText(OldName, ANewName) or FileExists(NewFile) or
    not FileExists(AUnitFile) then
    Exit;
  { every project source with the name (an open one through its editor) }
  var Sources := SearchFiles('*.pas;*.dpr;*.dpk', ExtractFilePath(AUnitFile));
  for var Source in Sources do
  begin
    var Before := UnitText(Source);
    var After := RenameUnitInText(Before, OldName, ANewName);
    if After <> Before then
      SetUnitText(Source, After, True);
  end;
  { the files themselves: the unit, its form }
  RenameFile(AUnitFile, NewFile);
  var OldForm := ChangeFileExt(AUnitFile, '.form');
  var NewForm := ChangeFileExt(NewFile, '.form');
  if FileExists(OldForm) then
    RenameFile(OldForm, NewForm);
  for var Open in Designs do
    if SameText(Open.FileName, OldForm) then
      Open.FileName := NewForm;
  { its page follows it }
  for var Index := 0 to Tabs.PageCount - 1 do
    if SameText(Tabs.Pages[Index].Hint, AUnitFile) then
    begin
      Tabs.Pages[Index].Hint := NewFile;
      Tabs.Pages[Index].Caption := ExtractFileName(NewFile);
      if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
        TSCCodeEditor(Tabs.Pages[Index].Controls[0]).Modified := False;
    end;
  if FFolder <> '' then
    OpenFolder(FFolder);
  Result := NewFile;
end;

function TIdeShell.EncapsulateField(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var FieldLine := AEditor.TextPosition.Line;
  if (FieldLine < 0) or (FieldLine > High(Lines)) then
    Exit;
  { the field: Name: Type; (one name) }
  var Code := Trim(Lines[FieldLine]);
  var Colon := Pos(':', Code);
  if (Colon < 2) or not Code.EndsWith(';') then
    Exit;
  var FieldName := Trim(Copy(Code, 1, Colon - 1));
  var FieldType := Trim(Copy(Code, Colon + 1, Length(Code) - Colon - 1));
  if not IsValidIdent(FieldName) or (FieldType = '') then
    Exit;
  var PropertyName := if (Length(FieldName) > 1) and CharInSet(FieldName[1], ['F', 'f']) then Copy(FieldName, 2, MaxInt)
    else FieldName + 'Value';
  { its class: the "= class" line above, the class's end below (the first "end;" at the class's indent) }
  var ClassLine := -1;
  for var Index := FieldLine downto 0 do
    if LowerCase(Lines[Index]).Contains('= class') then
    begin
      ClassLine := Index;
      Break;
    end;
  if ClassLine < 0 then
    Exit;
  var ClassIndent := Length(Lines[ClassLine]) - Length(TrimLeft(Lines[ClassLine]));
  var EndLine := -1;
  for var Index := FieldLine + 1 to High(Lines) do
    if (Trim(Lines[Index]) = 'end;') and (Length(Lines[Index]) - Length(TrimLeft(Lines[Index])) = ClassIndent) then
    begin
      EndLine := Index;
      Break;
    end;
  if EndLine < 0 then
    Exit;
  var Indent := StringOfChar(' ', ClassIndent + 2);
  var Declaration := Indent + 'property ' + PropertyName + ': ' + FieldType + ' read ' + FieldName + ' write ' +
    FieldName + ';';
  { the end of the public section, else a new one before the class's end }
  var PublicLine := -1;
  for var Index := ClassLine + 1 to EndLine - 1 do
    if SameText(Trim(Lines[Index]), 'public') then
      PublicLine := Index;
  if PublicLine >= 0 then
  begin
    var At := PublicLine + 1;
    while (At < EndLine) and not (',private,protected,public,published,strict private,strict protected,'.Contains(
      ',' + LowerCase(Trim(Lines[At])) + ',') and (Trim(Lines[At]) <> '')) do
      Inc(At);
    Insert([Declaration], Lines, At);
  end
  else
    Insert([StringOfChar(' ', ClassIndent) + 'public', Declaration], Lines, EndLine);
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  Result := True;
end;

procedure TIdeShell.ExtractConstantCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Start, Stop: Integer;
  var Text := if Editor.SelectionAvailable then Editor.SelectedText else StringLiteralAt(Editor, Start, Stop);
  { the text's words as the name (a number: Value) }
  var Name := '';
  for var Word in Text.Trim(['''']).Split([' ', '.', ',', ':', '!', '?', '-', '''']) do
    if (Word <> '') and CharInSet(Word[1], ['A'..'Z', 'a'..'z']) and (Length(Name) < 32) then
    begin
      var Clean := '';
      for var Ch in Word do
        if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
          Clean := Clean + Ch;
      if Clean <> '' then
        Name := Name + UpperCase(Clean[1]) + Copy(Clean, 2, MaxInt);
    end;
  if Name = '' then
    Name := 'Value';
  if SCInputQuery(PlainCaption(SRes(@SCmdRefactorExtractConstant)), SRes(@SPromptConstantName), Name) then
    ExtractResourceString(Editor, Trim(Name), 'const');
end;

procedure TIdeShell.ExtractResourceStringCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Start, Stop: Integer;
  var Literal := StringLiteralAt(Editor, Start, Stop);
  if Literal = '' then
    Exit;
  { Delphi's name: Str and the text's words }
  var Name := 'Str';
  for var Word in Copy(Literal, 2, Length(Literal) - 2).Split([' ', '.', ',', ':', '!', '?', '-', '''']) do
    if (Word <> '') and CharInSet(Word[1], ['A'..'Z', 'a'..'z']) and (Length(Name) < 32) then
    begin
      var Clean := '';
      for var Ch in Word do
        if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
          Clean := Clean + Ch;
      if Clean <> '' then
        Name := Name + UpperCase(Clean[1]) + Copy(Clean, 2, MaxInt);
    end;
  if Name = 'Str' then
    Name := 'StrText';
  if SCInputQuery(PlainCaption(SRes(@SCmdRefactorExtractResourceString)), SRes(@SPromptResourceName), Name) then
    ExtractResourceString(Editor, Trim(Name));
end;

function TIdeShell.IntroduceVariable(AEditor: TSCCodeEditor; const AName: string): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not AEditor.SelectionAvailable or not IsValidIdent(AName) then
    Exit;
  var Start := AEditor.SelectionStartPosition;
  var Stop := AEditor.SelectionEndPosition;
  if Start.Line <> Stop.Line then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var Line := Lines[Start.Line];
  var Expression := Trim(Copy(Line, Start.Char, Stop.Char - Start.Char));
  if Expression = '' then
    Exit;
  var Indent := Copy(Line, 1, Length(Line) - Length(TrimLeft(Line)));
  Lines[Start.Line] := Copy(Line, 1, Start.Char - 1) + AName + Copy(Line, Stop.Char, MaxInt);
  Insert([Indent + 'var ' + AName + ' := ' + Expression + ';'], Lines, Start.Line);
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  AEditor.TextPosition := GetPosition(Start.Char, Start.Line + 1);
  Result := True;
end;

function TIdeShell.InlineVariable(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var Caret := AEditor.TextPosition;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var Name := AEditor.WordAtTextPosition(Caret);
  if not IsValidIdent(Name) then
    Exit;
  var Outline := ParseOutline(string.Join(#10, Lines));
  try
    var Routine: TOutlineNode := nil;
    for var Index := 0 to Outline.Root.Count - 1 do
      if (Outline.Root[Index].Kind = okRoutine) and (Outline.Root[Index].Line <= Caret.Line + 1) and
        (Outline.Root[Index].EndLine >= Caret.Line + 1) then
        Routine := Outline.Root[Index];
    if Routine = nil then
      Exit;
    { its "var Name := expression;" line, and no other assignment }
    var Declaration := -1;
    var Expression := '';
    for var LineIndex := Routine.Line - 1 to Min(Routine.EndLine - 1, High(Lines)) do
    begin
      var Code := Trim(Lines[LineIndex]);
      if SameText(Copy(Code, 1, 4 + Length(Name)), 'var ' + Name) and Trim(Copy(Code, 5 + Length(Name), MaxInt)).StartsWith(':=') then
      begin
        Declaration := LineIndex;
        Expression := Trim(Copy(Code, Pos(':=', Code) + 2, MaxInt)).TrimRight([';', ' ']);
      end;
    end;
    if (Declaration < 0) or (Expression = '') then
      Exit;
    var Body := '';
    for var LineIndex := Declaration + 1 to Min(Routine.EndLine - 1, High(Lines)) do
      Body := Body + Lines[LineIndex] + #10;
    var Tokens := Tokenize(Body);
    var Complex := Length(Tokenize(Expression)) > 2;
    { replaced from the last use back, so the earlier columns hold }
    for var Index := High(Tokens) downto 0 do
    begin
      var Token := Tokens[Index];
      if (Token.Kind <> tkIdentifier) or not SameText(Token.Text, Name) or ((Index > 0) and (Tokens[Index - 1].Text = '.')) then
        Continue;
      if (Index < High(Tokens)) and (Tokens[Index + 1].Text = ':=') then
        { set again: not a constant expression }
        Exit;
      var Beside := False;
      for var Near in [Index - 1, Index + 1] do
        if (Near >= 0) and (Near <= High(Tokens)) then
        begin
          var Other := Tokens[Near];
          if ((Other.Kind = tkSymbol) and (Pos(Other.Text, '(),;[]:=') = 0)) or Other.IsWord('and') or Other.IsWord('or') or
            Other.IsWord('xor') or Other.IsWord('div') or Other.IsWord('mod') or Other.IsWord('shl') or Other.IsWord('shr') or
            Other.IsWord('in') or Other.IsWord('not') or Other.IsWord('is') or Other.IsWord('as') then
            Beside := True;
        end;
      var Text := if Complex and Beside then '(' + Expression + ')' else Expression;
      var LineIndex := Declaration + Token.Line;
      var LineText := Lines[LineIndex];
      Lines[LineIndex] := Copy(LineText, 1, Token.Column - 1) + Text + Copy(LineText, Token.Column + Length(Token.Text), MaxInt);
    end;
    Delete(Lines, Declaration, 1);
    ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
    AEditor.TextPosition := GetPosition(1, Declaration);
    Result := True;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.ClassAtCaret(AEditor: TSCCodeEditor; AOutline: TOutline): TOutlineNode;
begin
  Result := nil;
  var Line := AEditor.TextPosition.Line + 1;
  for var Node in AOutline.Types do
    if (Node.Kind = okClass) and (Node.Line <= Line) and (Node.EndLine >= Line) then
      Result := Node;
  if Assigned(Result) then
    Exit;
  for var Index := 0 to AOutline.Root.Count - 1 do
  begin
    var Body := AOutline.Root[Index];
    if (Body.Kind = okRoutine) and (Body.Line <= Line) and (Body.EndLine >= Line) and (Pos('.', Body.Name) > 0) then
      Result := AOutline.FindType(Copy(Body.Name, 1, LastDelimiter('.', Body.Name) - 1));
  end;
  if Assigned(Result) and (Result.Kind <> okClass) then
    Result := nil;
end;

{ a method's declaration as an interface takes it: no override, virtual, abstract, reintroduce, dynamic }
function InterfaceDeclaration(const ALine: string): string;
begin
  Result := Trim(ALine);
  for var Directive in ['override', 'virtual', 'abstract', 'reintroduce', 'dynamic', 'final'] do
  begin
    var Lower := LowerCase(Result);
    var At := Pos('; ' + Directive + ';', Lower);
    while At > 0 do
    begin
      System.Delete(Result, At, Length(Directive) + 2);
      Lower := LowerCase(Result);
      At := Pos('; ' + Directive + ';', Lower);
    end;
  end;
end;

function TIdeShell.ExtractInterface(AEditor: TSCCodeEditor; const AName: string): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not IsValidIdent(AName) then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var Outline := ParseOutline(string.Join(#10, Lines));
  try
    var ClassNode := ClassAtCaret(AEditor, Outline);
    if ClassNode = nil then
      Exit;
    var ClassLine := ClassNode.Line - 1;
    var Indent := Copy(Lines[ClassLine], 1, Length(Lines[ClassLine]) - Length(TrimLeft(Lines[ClassLine])));
    var Methods: TArray<string> := nil;
    for var Index := 0 to ClassNode.Count - 1 do
    begin
      var Member := ClassNode[Index];
      var Text := Trim(Lines[Member.Line - 1]);
      if (Member.Kind = okMethod) and (Member.Visibility in [vNone, vPublic, vPublished]) and not Member.IsClassMember and
        (Text.StartsWith('procedure') or Text.StartsWith('function')) then
        Methods := Methods + [Indent + '  ' + InterfaceDeclaration(Text)];
    end;
    if Methods = nil then
      Exit;
    var Guid: TGUID;
    CreateGUID(Guid);
    var Block: TArray<string> := [Indent + AName + ' = interface', Indent + '  [''' + GUIDToString(Guid) + ''']'];
    Block := Block + Methods + [Indent + 'end;', ''];
    { the class implements it: after its ancestor, else TInterfacedObject first }
    var Heading := Lines[ClassLine];
    var Close := Pos(')', Heading);
    if (Pos('(', Heading) > 0) and (Close > 0) then
      Lines[ClassLine] := Copy(Heading, 1, Close - 1) + ', ' + AName + Copy(Heading, Close, MaxInt)
    else
    begin
      var At := Pos('class', LowerCase(Heading));
      Lines[ClassLine] := Copy(Heading, 1, At + 4) + '(TInterfacedObject, ' + AName + ')' + Copy(Heading, At + 5, MaxInt);
    end;
    Insert(Block, Lines, ClassLine);
    ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
    Result := True;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.MoveMember(AEditor: TSCCodeEditor; AUp: Boolean): Boolean;
const
  VisibilityWords: array[TVisibility] of string = ('', 'private', 'strict private', 'protected', 'strict protected', 'public',
    'published');
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var Outline := ParseOutline(string.Join(#10, Lines));
  try
    var Source := ClassAtCaret(AEditor, Outline);
    if Source = nil then
      Exit;
    { the method whose declaration the caret is on }
    var Member: TOutlineNode := nil;
    for var Index := 0 to Source.Count - 1 do
      if (Source[Index].Kind = okMethod) and (Source[Index].Line = AEditor.TextPosition.Line + 1) then
        Member := Source[Index];
    if Member = nil then
      Exit;
    var Declaration := Lines[Member.Line - 1];
    if AUp and (Pos('override', LowerCase(Declaration)) > 0) then
    begin
      Log(SRes(@SMoveMemberOverride, [Member.Name]));
      Exit;
    end;
    { the target: the ancestor (class(TBase...)), or the one subclass in this unit }
    var Target: TOutlineNode := nil;
    if AUp then
    begin
      var Head := Source.Detail;
      var Open := Pos('(', Head);
      if Open > 0 then
      begin
        var Base := Copy(Head, Open + 1, MaxInt);
        var Stop := 1;
        while (Stop <= Length(Base)) and CharInSet(Base[Stop], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do
          Inc(Stop);
        Target := Outline.FindType(Copy(Base, 1, Stop - 1));
      end;
    end
    else
    begin
      var Count := 0;
      for var Node in Outline.Types do
        if (Node.Kind = okClass) and (Node <> Source) and LowerCase(Node.Detail).Replace(' ', '').StartsWith('class(' + LowerCase(Source.Name)) then
        begin
          Target := Node;
          Inc(Count);
        end;
      if Count <> 1 then
        Target := nil;
    end;
    if (Target = nil) or (Target.Kind <> okClass) then
    begin
      Log(SRes(@SMoveMemberNoTarget, [Member.Name]));
      Exit;
    end;
    var TargetLine := Target.Line - 1;
    var TargetIndent := Copy(Lines[TargetLine], 1, Length(Lines[TargetLine]) - Length(TrimLeft(Lines[TargetLine])));
    { where in the target: the end of its section of the same visibility, else a new section before its end }
    var Word := VisibilityWords[Member.Visibility];
    if Word = '' then
      Word := 'public';
    var SectionAt := -1;
    for var LineIndex := TargetLine + 1 to Target.EndLine - 2 do
      if SameText(Trim(Lines[LineIndex]), Word) then
        SectionAt := LineIndex;
    var Added: TArray<string>;
    var InsertAt: Integer;
    var Moved := TargetIndent + '  ' + TrimLeft(Declaration);
    if SectionAt >= 0 then
    begin
      InsertAt := SectionAt + 1;
      while (InsertAt < Target.EndLine - 1) and not SameText(Trim(Lines[InsertAt]), 'private') and
        not SameText(Trim(Lines[InsertAt]), 'protected') and not SameText(Trim(Lines[InsertAt]), 'public') and
        not SameText(Trim(Lines[InsertAt]), 'published') and not Trim(Lines[InsertAt]).StartsWith('strict') do
        Inc(InsertAt);
      Added := [Moved];
    end
    else
    begin
      InsertAt := Target.EndLine - 1;
      Added := [TargetIndent + Word, Moved];
    end;
    { the body's heading: TSource.Name -> TTarget.Name }
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Body := Outline.Root[Index];
      if (Body.Kind = okRoutine) and SameText(Body.Name, Source.Name + '.' + Member.Name) then
      begin
        var Heading := Lines[Body.Line - 1];
        var At := Pos(LowerCase(Source.Name + '.'), LowerCase(Heading));
        if At > 0 then
          Lines[Body.Line - 1] := Copy(Heading, 1, At - 1) + Target.Name + '.' + Copy(Heading, At + Length(Source.Name) + 1, MaxInt);
      end;
    end;
    { out of the source, into the target (the later line first, so the earlier index holds) }
    var From := Member.Line - 1;
    if InsertAt > From then
    begin
      Insert(Added, Lines, InsertAt);
      System.Delete(Lines, From, 1);
    end
    else
    begin
      System.Delete(Lines, From, 1);
      Insert(Added, Lines, InsertAt);
    end;
    ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
    Result := True;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.ExtractSuperclass(AEditor: TSCCodeEditor; const AName: string): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not IsValidIdent(AName) then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var ClassName := '';
  var Outline := ParseOutline(string.Join(#10, Lines));
  try
    var ClassNode := ClassAtCaret(AEditor, Outline);
    if (ClassNode = nil) or Assigned(Outline.FindType(AName)) then
      Exit;
    ClassName := ClassNode.Name;
    var ClassLine := ClassNode.Line - 1;
    var Indent := Copy(Lines[ClassLine], 1, Length(Lines[ClassLine]) - Length(TrimLeft(Lines[ClassLine])));
    { its ancestor goes to the new class; the class's own heading names the new one }
    var Heading := Lines[ClassLine];
    var Ancestor := '';
    var Open := Pos('(', Heading);
    var Close := Pos(')', Heading);
    if (Open > 0) and (Close > Open) then
    begin
      Ancestor := Copy(Heading, Open, Close - Open + 1);
      Lines[ClassLine] := Copy(Heading, 1, Open - 1) + '(' + AName + Copy(Heading, Close, MaxInt);
    end
    else
    begin
      var At := Pos('class', LowerCase(Heading));
      Lines[ClassLine] := Copy(Heading, 1, At + 4) + '(' + AName + ')' + Copy(Heading, At + 5, MaxInt);
    end;
    Insert([Indent + AName + ' = class' + Ancestor, Indent + 'public', Indent + 'end;', ''], Lines, ClassLine);
  finally
    Outline.Free;
  end;
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  { the public methods, one by one (the lines move each time) }
  var Moved := True;
  while Moved do
  begin
    Moved := False;
    var Text := AEditor.Text.Replace(#13#10, #10);
    var Again := ParseOutline(Text);
    try
      var Node := Again.FindType(ClassName);
      if Node = nil then
        Break;
      var Each := Text.Split([#10]);
      for var Index := 0 to Node.Count - 1 do
      begin
        var Member := Node[Index];
        if (Member.Kind = okMethod) and (Member.Visibility in [vNone, vPublic]) and not Member.IsClassMember and
          (Pos('override', LowerCase(Each[Member.Line - 1])) = 0) and not Trim(Each[Member.Line - 1]).StartsWith('constructor') and
          not Trim(Each[Member.Line - 1]).StartsWith('destructor') then
        begin
          AEditor.TextPosition := GetPosition(1, Member.Line - 1);
          Moved := MoveMember(AEditor, True);
          Break;
        end;
      end;
    finally
      Again.Free;
    end;
  end;
  Result := True;
end;

{ "(...)" from AStart (the "(") to its matching ")" in AText: the inside, the position after; '' none }
function BracketedFrom(const AText: string; AStart: Integer; out AAfter: Integer): string;
begin
  Result := '';
  AAfter := AStart;
  if (AStart > Length(AText)) or (AText[AStart] <> '(') then
    Exit;
  var Depth := 0;
  var Quoted := False;
  for var Index := AStart to Length(AText) do
  begin
    var Ch := AText[Index];
    if Ch = '''' then
      Quoted := not Quoted
    else if not Quoted and ((Ch = '(') or (Ch = '[')) then
      Inc(Depth)
    else if not Quoted and ((Ch = ')') or (Ch = ']')) then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        AAfter := Index + 1;
        Exit(Copy(AText, AStart + 1, Index - AStart - 1));
      end;
    end;
  end;
end;

{ text split at the commas (or semicolons) outside brackets and quotes }
function SplitTop(const AText: string; ASeparator: Char): TArray<string>;
begin
  Result := nil;
  var Depth := 0;
  var Quoted := False;
  var Part := '';
  for var Ch in AText do
  begin
    if Ch = '''' then
      Quoted := not Quoted
    else if not Quoted and ((Ch = '(') or (Ch = '[')) then
      Inc(Depth)
    else if not Quoted and ((Ch = ')') or (Ch = ']')) then
      Dec(Depth);
    if (Ch = ASeparator) and (Depth = 0) and not Quoted then
    begin
      Result := Result + [Trim(Part)];
      Part := '';
    end
    else
      Part := Part + Ch;
  end;
  if Trim(Part) <> '' then
    Result := Result + [Trim(Part)];
end;

{ parameters' names in order, and their defaults ('' none): "const A, B: Integer; C: string = 'x'" }
procedure ParamNames(const AParams: string; out ANames, ADefaults: TArray<string>);
begin
  ANames := nil;
  ADefaults := nil;
  for var Group in SplitTop(AParams, ';') do
  begin
    var Colon := Pos(':', Group);
    var Head := if Colon > 0 then Copy(Group, 1, Colon - 1) else Group;
    var Default := '';
    var Equals := Pos('=', Group);
    if Equals > 0 then
      Default := Trim(Copy(Group, Equals + 1, MaxInt));
    for var Word in ['const ', 'var ', 'out ', 'constref '] do
      if LowerCase(Head).StartsWith(Word) then
        Head := Copy(Head, Length(Word) + 1, MaxInt);
    for var Name in Head.Split([',']) do
      if Trim(Name) <> '' then
      begin
        ANames := ANames + [Trim(Name)];
        ADefaults := ADefaults + [Default];
      end;
  end;
end;

function TIdeShell.RoutineParamsAt(AEditor: TSCCodeEditor): string;
begin
  Result := '';
  var OldName: string;
  var FormHandler: Boolean;
  var Spots := RenameSpots(AEditor, AEditor.TextPosition, OldName, FormHandler);
  for var Spot in Spots do
  begin
    var Line := Spot.Text;
    if not (LowerCase(Line).StartsWith('procedure ') or LowerCase(Line).StartsWith('function ')) then
      Continue;
    var Open := Pos('(', Line);
    if Open = 0 then
      Exit('');
    var After: Integer;
    Exit(BracketedFrom(Line, Open, After));
  end;
end;

function TIdeShell.ChangeParams(AEditor: TSCCodeEditor; const ANewParams: string): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var OldName: string;
  var FormHandler: Boolean;
  var Spots := RenameSpots(AEditor, AEditor.TextPosition, OldName, FormHandler);
  if (OldName = '') or FormHandler or (Spots = nil) then
    Exit;
  var OldNames, OldDefaults, NewNames, NewDefaults: TArray<string>;
  ParamNames(RoutineParamsAt(AEditor), OldNames, OldDefaults);
  ParamNames(ANewParams, NewNames, NewDefaults);
  { a new parameter without a default: the calls could not be completed }
  for var Index := 0 to High(NewNames) do
  begin
    var Known := False;
    for var Old in OldNames do
      if SameText(Old, NewNames[Index]) then
        Known := True;
    if not Known and (NewDefaults[Index] = '') then
    begin
      Log(SRes(@SChangeParamsNoDefault, [NewNames[Index]]));
      Exit;
    end;
  end;
  { file by file, the spots from the last back (the earlier columns hold) }
  var Files := TStringList.Create;
  try
    Files.CaseSensitive := False;
    for var Spot in Spots do
      if Files.IndexOf(Spot.FileName) < 0 then
        Files.Add(Spot.FileName);
    for var FileName in Files do
    begin
      var Lines := UnitText(FileName).Replace(#13#10, #10).Split([#10]);
      for var Index := High(Spots) downto 0 do
      begin
        var Spot := Spots[Index];
        if not SameText(Spot.FileName, FileName) then
          Continue;
        var Line := Lines[Spot.Line - 1];
        var NameEnd := Spot.Column + Length(OldName);
        var Trimmed := LowerCase(TrimLeft(Line));
        var IsHeading := Trimmed.StartsWith('procedure ') or Trimmed.StartsWith('function ') or Trimmed.StartsWith('class procedure ') or
          Trimmed.StartsWith('class function ') or Trimmed.StartsWith('constructor ');
        var After: Integer;
        var Inside := BracketedFrom(Line, NameEnd, After);
        var HasBrackets := (NameEnd <= Length(Line)) and (Line[NameEnd] = '(');
        if not HasBrackets then
          After := NameEnd;
        var Replacement: string;
        if IsHeading then
          Replacement := if Trim(ANewParams) = '' then '' else '(' + Trim(ANewParams) + ')'
        else
        begin
          { a call: its arguments by the old names, then in the new order }
          var Arguments := SplitTop(Inside, ',');
          var NewArguments: TArray<string> := nil;
          for var NewIndex := 0 to High(NewNames) do
          begin
            var Value := NewDefaults[NewIndex];
            for var OldIndex := 0 to High(OldNames) do
              if SameText(OldNames[OldIndex], NewNames[NewIndex]) then
                Value := if OldIndex <= High(Arguments) then Arguments[OldIndex] else OldDefaults[OldIndex];
            NewArguments := NewArguments + [Value];
          end;
          { trailing defaults are left off }
          while (Length(NewArguments) > 0) and (NewDefaults[High(NewArguments)] <> '') and
            (NewArguments[High(NewArguments)] = NewDefaults[High(NewArguments)]) do
            SetLength(NewArguments, Length(NewArguments) - 1);
          Replacement := if NewArguments = nil then '' else '(' + string.Join(', ', NewArguments) + ')';
        end;
        Lines[Spot.Line - 1] := Copy(Line, 1, NameEnd - 1) + Replacement + Copy(Line, After, MaxInt);
      end;
      var NewText := string.Join(sLineBreak, Lines);
      var Open := EditorForFile(FileName);
      if Assigned(Open) then
        ReplaceEditorText(Open, NewText)
      else
        TFile.WriteAllText(FileName, NewText, TEncoding.UTF8);
    end;
  finally
    Files.Free;
  end;
  Result := True;
end;

function TIdeShell.MoveRoutine(AEditor: TSCCodeEditor; const ATargetFile: string): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not FileExists(ATargetFile) then
    Exit;
  var OldName: string;
  var FormHandler: Boolean;
  var Spots := RenameSpots(AEditor, AEditor.TextPosition, OldName, FormHandler);
  var DeclFile: string;
  var DeclLine, DeclColumn: Integer;
  var Node: TOutlineNode;
  if (OldName = '') or not DeclarationAt(AEditor, AEditor.TextPosition, DeclFile, DeclLine, DeclColumn, Node) or (Node = nil) or
    (Node.Kind <> okRoutine) or (Pos('.', Node.Name) > 0) then
    Exit;
  { the editor's own file (its tab) }
  var SourceFile := '';
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] = AEditor) then
      SourceFile := Tabs.Pages[Index].Hint;
  if not SameText(ExpandFileName(DeclFile), ExpandFileName(SourceFile)) or SameText(ExpandFileName(ATargetFile), ExpandFileName(SourceFile)) then
    Exit;
  var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
  var Outline := ParseOutline(string.Join(#10, Lines));
  var Body: TOutlineNode := nil;
  try
    for var Index := 0 to Outline.Root.Count - 1 do
      if (Outline.Root[Index].Kind = okRoutine) and SameText(Outline.Root[Index].Name, OldName) and
        (Outline.Root[Index].EndLine > Outline.Root[Index].Line) then
        Body := Outline.Root[Index];
    if Body = nil then
      Exit;
    { the body (a comment right above it too) and its heading, out of this unit }
    var From := Body.Line - 1;
    while (From > 0) and (Trim(Lines[From - 1]).StartsWith('{') or Trim(Lines[From - 1]).StartsWith('//')) do
      Dec(From);
    var Till := Min(Body.EndLine - 1, High(Lines));
    var BodyLines := Copy(Lines, From, Till - From + 1);
    var Heading := Trim(Lines[Body.Line - 1]);
    if (Till + 1 <= High(Lines)) and (Trim(Lines[Till + 1]) = '') then
      Inc(Till);
    { the uses left in this unit: spots here other than the declaration and the heading }
    var StillUsedHere := False;
    var Elsewhere: TArray<string> := nil;
    for var Spot in Spots do
      if SameText(ExpandFileName(Spot.FileName), ExpandFileName(SourceFile)) then
      begin
        if (Spot.Line <> Body.Line) and (Spot.Line <> DeclLine) then
          StillUsedHere := True;
      end
      else if not SameText(ExpandFileName(Spot.FileName), ExpandFileName(ATargetFile)) then
      begin
        var Listed := False;
        for var Name in Elsewhere do
          if SameText(Name, ExtractFileName(Spot.FileName)) then
            Listed := True;
        if not Listed then
          Elsewhere := Elsewhere + [ExtractFileName(Spot.FileName)];
      end;
    System.Delete(Lines, From, Till - From + 1);
    if DeclLine <> Body.Line then
    begin
      var At := DeclLine - 1;
      if At > From then
        Dec(At, Till - From + 1);
      if (At >= 0) and (At <= High(Lines)) then
        System.Delete(Lines, At, 1);
    end;
    ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
    { into the target: the declaration before its implementation, the body before its initialization or end }
    var TargetText := UnitText(ATargetFile).Replace(#13#10, #10).Split([#10]);
    var ImplementationAt := -1;
    var EndAt := -1;
    for var Index := 0 to High(TargetText) do
    begin
      var Code := LowerCase(Trim(TargetText[Index]));
      if (Code = 'implementation') and (ImplementationAt < 0) then
        ImplementationAt := Index
      else if ((Code = 'initialization') or (Code = 'finalization') or (Code = 'end.')) and (EndAt < 0) and (ImplementationAt >= 0) then
        EndAt := Index;
    end;
    if (ImplementationAt < 0) or (EndAt < 0) then
      Exit;
    Insert(BodyLines + [''], TargetText, EndAt);
    Insert([Heading, ''], TargetText, ImplementationAt);
    var TargetOutput := string.Join(sLineBreak, TargetText);
    var TargetEditor := EditorForFile(ATargetFile);
    if Assigned(TargetEditor) then
      ReplaceEditorText(TargetEditor, TargetOutput)
    else
      TFile.WriteAllText(ATargetFile, TargetOutput, TEncoding.UTF8);
    if StillUsedHere then
      AddUsesUnit(AEditor, ChangeFileExt(ExtractFileName(ATargetFile), ''));
    if Elsewhere <> nil then
      Log(SRes(@SMoveRoutineElsewhere, [OldName, string.Join(', ', Elsewhere), ChangeFileExt(ExtractFileName(ATargetFile), '')]));
    Result := True;
  finally
    Outline.Free;
  end;
end;

procedure TIdeShell.MoveRoutineCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Target := '';
  if SCInputQuery(PlainCaption(SRes(@SCmdRefactorMove)), SRes(@SPromptTargetUnit), Target) then
  begin
    var TargetFile := Trim(Target);
    if not TargetFile.EndsWith('.pas', True) then
      TargetFile := TargetFile + '.pas';
    if not FileExists(TargetFile) then
      TargetFile := IncludeTrailingPathDelimiter(FFolder) + ExtractFileName(TargetFile);
    MoveRoutine(Editor, TargetFile);
  end;
end;

function TIdeShell.DesktopText: string;
begin
  Result := SCDock.Manager.TDockManager.SaveLayouts([LeftDock.Docking, RightDock.Docking, BottomDock.Docking]);
end;

procedure TIdeShell.ApplyDesktop(const AText: string);
begin
  if AText = '' then
    Exit;
  try
    SCDock.Manager.TDockManager.LoadLayouts([LeftDock.Docking, RightDock.Docking, BottomDock.Docking], AText);
  except
    { a desktop from another version: the one there is stays }
  end;
end;

function TIdeShell.DesktopFolder: string;
begin
  Result := ExtractFilePath(RecentFile) + 'desktops\';
end;

procedure TIdeShell.SaveDesktop(const AName: string);
begin
  if UI.Forms.Application.Unattended or (Trim(AName) = '') then
    Exit;
  ForceDirectories(DesktopFolder);
  TFile.WriteAllText(DesktopFolder + Trim(AName) + '.json', DesktopText, TEncoding.UTF8);
end;

function TIdeShell.SavedDesktops: TArray<string>;
begin
  Result := nil;
  if not DirectoryExists(DesktopFolder) then
    Exit;
  var Names := TStringList.Create;
  try
    Names.Sorted := True;
    for var FileName in TDirectory.GetFiles(DesktopFolder, '*.json') do
    begin
      var Name := ChangeFileExt(ExtractFileName(FileName), '');
      if not SameText(Name, 'Last') then
        Names.Add(Name);
    end;
    Result := Names.ToStringArray;
  finally
    Names.Free;
  end;
end;

procedure TIdeShell.DeleteDesktop(const AName: string);
begin
  if (Trim(AName) <> '') and not SameText(Trim(AName), 'Last') then
    SysUtils.DeleteFile(DesktopFolder + Trim(AName) + '.json');
end;

procedure TIdeShell.DeleteDesktopsDialog;
begin
  var Names := SavedDesktops;
  var Dialog := ModalDialog(PlainCaption(SRes(@SCmdViewDesktopsDelete)), 320, 360);
  try
    var Boxes := TListBox.Create(Dialog);
    Boxes.Parent := Dialog;
    Boxes.Align := alClient;
    Boxes.ShowCheckBoxes := True;
    for var Name in Names do
      Boxes.Items.Add(Name);
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    for var Index := 0 to High(Names) do
      if Boxes.Items[Index].Checked then
        DeleteDesktop(Names[Index]);
    BuildMenu;
  finally
    Dialog.Free;
  end;
end;

function TIdeShell.LoadDesktop(const AName: string): Boolean;
begin
  var FileName := DesktopFolder + Trim(AName) + '.json';
  Result := FileExists(FileName);
  if Result then
    ApplyDesktop(TFile.ReadAllText(FileName, TEncoding.UTF8));
end;

procedure TIdeShell.ChangeParamsCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Params := RoutineParamsAt(Editor);
  if SCInputQuery(PlainCaption(SRes(@SCmdRefactorChangeParams)), SRes(@SPromptParameters), Params) then
    ChangeParams(Editor, Params);
end;

function TIdeShell.IntroduceField(AEditor: TSCCodeEditor; const AName: string): Boolean;
begin
  Result := False;
  if (AEditor = nil) or not AEditor.SelectionAvailable or not IsValidIdent(AName) then
    Exit;
  var Start := AEditor.SelectionStartPosition;
  var Stop := AEditor.SelectionEndPosition;
  if Start.Line <> Stop.Line then
    Exit;
  var Before := AEditor.Text;
  var Lines := Before.Replace(#13#10, #10).Split([#10]);
  var Line := Lines[Start.Line];
  var Expression := Trim(Copy(Line, Start.Char, Stop.Char - Start.Char));
  if Expression = '' then
    Exit;
  var Indent := Copy(Line, 1, Length(Line) - Length(TrimLeft(Line)));
  Lines[Start.Line] := Copy(Line, 1, Start.Char - 1) + AName + Copy(Line, Stop.Char, MaxInt);
  Insert([Indent + AName + ' := ' + Expression + ';'], Lines, Start.Line);
  ReplaceEditorText(AEditor, string.Join(sLineBreak, Lines));
  { its type from the assignment now there; the field in the class (the caret in the method) }
  var TypeName := GuessType(AEditor, AName, Start.Line);
  AEditor.TextPosition := GetPosition(Length(Indent) + 1, Start.Line);
  if (TypeName = '') or not DeclareField(AEditor, AName, TypeName) then
  begin
    ReplaceEditorText(AEditor, Before);
    Log(SRes(@SIntroduceFieldNoType, [Expression]));
    Exit;
  end;
  Result := True;
end;

function TIdeShell.SafeDelete(AEditor: TSCCodeEditor): Boolean;
begin
  Result := False;
  if AEditor = nil then
    Exit;
  var OldName: string;
  var FormHandler: Boolean;
  var Spots := RenameSpots(AEditor, AEditor.TextPosition, OldName, FormHandler);
  if (OldName = '') or FormHandler then
    Exit;
  var DeclFile, Unused: string;
  var DeclLine, DeclColumn: Integer;
  var Node: TOutlineNode;
  if not DeclarationAt(AEditor, AEditor.TextPosition, DeclFile, DeclLine, DeclColumn, Node) or (Node = nil) or
    not (Node.Kind in [okRoutine, okMethod]) then
    Exit;
  var Text := UnitText(DeclFile);
  var Lines := Text.Replace(#13#10, #10).Split([#10]);
  var Outline := ParseOutline(string.Join(#10, Lines));
  try
    { its body: the routine node of that name (Class.Name for a method) }
    var Qualified := if (Node.Kind = okMethod) and Assigned(Node.Parent) then Node.Parent.Name + '.' + OldName else OldName;
    var Body: TOutlineNode := nil;
    for var Index := 0 to Outline.Root.Count - 1 do
      if (Outline.Root[Index].Kind = okRoutine) and SameText(Outline.Root[Index].Name, Qualified) and
        (Outline.Root[Index].EndLine > Outline.Root[Index].Line) then
        Body := Outline.Root[Index];
    if Body = nil then
      Exit;
    { the uses: every spot but its declaration's line and its body's heading }
    var Uses_ := 0;
    var First := '';
    for var Spot in Spots do
      if not (SameText(ExpandFileName(Spot.FileName), ExpandFileName(DeclFile)) and ((Spot.Line = Body.Line) or (Spot.Line = DeclLine))) then
      begin
        Inc(Uses_);
        if First = '' then
          First := Format('%s(%d)', [ExtractFileName(Spot.FileName), Spot.Line]);
      end;
    if Uses_ > 0 then
    begin
      Log(SRes(@SSafeDeleteUsed, [OldName, Uses_, First]));
      Exit;
    end;
    { the body (a comment right above it and one blank line after it too), then the declaration's line }
    var From := Body.Line - 1;
    while (From > 0) and (Trim(Lines[From - 1]).StartsWith('{') or Trim(Lines[From - 1]).StartsWith('//')) do
      Dec(From);
    var Till := Min(Body.EndLine - 1, High(Lines));
    if (Till + 1 <= High(Lines)) and (Trim(Lines[Till + 1]) = '') then
      Inc(Till);
    Delete(Lines, From, Till - From + 1);
    if DeclLine <> Body.Line then
    begin
      var At := DeclLine - 1;
      if At > From then
        Dec(At, Till - From + 1);
      if (At >= 0) and (At <= High(Lines)) then
        Delete(Lines, At, 1);
    end;
    var NewText := string.Join(sLineBreak, Lines);
    var Open := EditorForFile(DeclFile);
    if Assigned(Open) then
      ReplaceEditorText(Open, NewText)
    else
      TFile.WriteAllText(DeclFile, NewText, TEncoding.UTF8);
    Log(SRes(@SSafeDeleted, [OldName]));
    Result := True;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.QuickFixes(AEditor: TSCCodeEditor): TArray<string>;
begin
  Result := nil;
  if AEditor = nil then
    Exit;
  var Name := AEditor.WordAtTextPosition(AEditor.TextPosition);
  if not IsValidIdent(Name) then
    Exit;
  { declared elsewhere: its unit into uses (not one this unit uses already) }
  var Own := ParseOutline(AEditor.Text);
  try
    for var UnitName in UnitsDeclaring(AEditor, Name) do
    begin
      var Used := SameText(UnitName, Own.UnitName);
      for var Already in Own.UsedUnits do
        if SameText(Already, UnitName) then
          Used := True;
      if not Used then
        Result := Result + ['uses:' + UnitName];
    end;
  finally
    Own.Free;
  end;
  Result := Result + ['var', 'field'];
end;

procedure TIdeShell.ApplyQuickFix(AEditor: TSCCodeEditor; const AFix: string);
begin
  if AEditor = nil then
    Exit;
  if AFix.StartsWith('uses:') then
    AddUsesUnit(AEditor, Copy(AFix, 6, MaxInt))
  else if AFix = 'var' then
    DeclareCommand(False)
  else if AFix = 'field' then
    DeclareCommand(True);
end;

type
  { a quick fix's menu item }
  TQuickFixHolder = class(TComponent)
  public
    Shell: TIdeShell;
    Fix: string;
    { a diagnostic's fix (Fix empty) }
    MarkerFix: TEditorMarkerFix;
    procedure Click(Sender: TObject);
  end;

procedure TQuickFixHolder.Click(Sender: TObject);
begin
  if Fix = '' then
    Shell.ApplyEditorFix(Shell.ActiveEditor, MarkerFix)
  else
    Shell.ApplyQuickFix(Shell.ActiveEditor, Fix);
end;

procedure TIdeShell.QuickFixCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  { the caret line's diagnostics' fixes (each title once), then the name's }
  var MarkerFixes: TArray<TEditorMarkerFix> := nil;
  for var Fix in Editor.LineMarkerFixes(Editor.TextPosition.Line) do
  begin
    var Seen := False;
    for var Have in MarkerFixes do
      Seen := Seen or (Have.Title = Fix.Title);
    if not Seen then
      MarkerFixes := MarkerFixes + [Fix];
  end;
  var Fixes := if MarkerFixes = nil then QuickFixes(Editor) else nil;
  { an unknown name (its fixes declare it): the units that declare it as well }
  var Unknown := False;
  for var Fix in MarkerFixes do
    Unknown := Unknown or Fix.NewText.StartsWith(#1'var:');
  if Unknown then
    for var Fix in QuickFixes(Editor) do
      if Fix.StartsWith('uses:') then
        Fixes := Fixes + [Fix];
  if (Fixes = nil) and (MarkerFixes = nil) then
    Exit;
  var Popup := TSCPopupMenu.Create(Self);
  for var MarkerFix in MarkerFixes do
  begin
    var Holder := TQuickFixHolder.Create(Popup);
    Holder.Shell := Self;
    Holder.MarkerFix := MarkerFix;
    Popup.AddItem(MarkerFix.Title, Holder.Click);
  end;
  for var Fix in Fixes do
  begin
    var Holder := TQuickFixHolder.Create(Popup);
    Holder.Shell := Self;
    Holder.Fix := Fix;
    var Title := if Fix.StartsWith('uses:') then Format(SRes(@SQuickFixUses), [Copy(Fix, 6, MaxInt)])
      else if Fix = 'var' then PlainCaption(SRes(@SCmdRefactorDeclareVariable)) else PlainCaption(SRes(@SCmdRefactorDeclareField));
    Popup.AddItem(Title, Holder.Click);
  end;
  { at the mouse (the caret's place on the screen is the editor's) }
  var At: TPoint;
  GetCursorPos(At);
  Popup.Popup(At.X, At.Y);
end;

procedure TIdeShell.ExtractMethodCommand;
begin
  var Editor := ActiveEditor;
  if (Editor = nil) or not Editor.SelectionAvailable then
    Exit;
  var Name := 'NewMethod';
  if SCInputQuery(PlainCaption(SRes(@SCmdRefactorExtractMethod)), SRes(@SPromptMethodName), Name) then
    ExtractMethod(Editor, Trim(Name));
end;

procedure TIdeShell.DeclareCommand(AField: Boolean);
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Caret := Editor.TextPosition;
  var LineText := if Caret.Line < Editor.Lines.Count then Editor.Lines[Caret.Line] else '';
  var WordStart := Min(Caret.Char, Length(LineText) + 1);
  while (WordStart > 1) and CharInSet(LineText[WordStart - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Dec(WordStart);
  var WordStop := WordStart;
  while (WordStop <= Length(LineText)) and CharInSet(LineText[WordStop], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Inc(WordStop);
  var Name := Copy(LineText, WordStart, WordStop - WordStart);
  if Name = '' then
    Exit;
  var TypeName := GuessType(Editor, Name, Caret.Line);
  { the type, guessed, to change (an inline var from "Name :=" asks nothing) }
  var IsAssignment := not AField and Trim(Copy(TrimLeft(LineText), Length(Name) + 1, MaxInt)).StartsWith(':=') and
    SameText(Copy(TrimLeft(LineText), 1, Length(Name)), Name);
  if not IsAssignment and not UI.Forms.Application.Unattended then
  begin
    var Dialog := ModalDialog(PlainCaption(SRes(if AField then @SCmdRefactorDeclareField else @SCmdRefactorDeclareVariable)), 420, 170);
    try
      var TypeLabel := TSCLabel.Create(Dialog);
      TypeLabel.Parent := Dialog;
      TypeLabel.Caption := Name + ': ';
      TypeLabel.SetBounds(12, 16, 390, 20);
      var TypeEdit := TSCEdit.Create(Dialog);
      TypeEdit.Parent := Dialog;
      TypeEdit.Text := TypeName;
      TypeEdit.SetBounds(12, 40, 390, 28);
      Dialog.ActiveControl := TypeEdit;
      DialogButtons(Dialog);
      if Dialog.ShowModal <> mrOk then
        Exit;
      TypeName := Trim(TypeEdit.Text);
    finally
      Dialog.Free;
    end;
  end;
  if AField then
    DeclareField(Editor, Name, TypeName)
  else
    DeclareVariable(Editor, Name, TypeName);
end;

function TIdeShell.NavBarOf(AEditor: TSCCodeEditor): TNavBar;
begin
  for var Bar in NavBars do
    if Bar.Editor = AEditor then
      Exit(Bar);
  Result := nil;
end;

procedure TIdeShell.FillNavMembers(ABar: TNavBar; ATypeIndex: Integer);
begin
  ABar.Members.Items.Clear;
  ABar.MemberLines := nil;
  var Outline := Outlines.Outline(ABar.FileName, ABar.Editor.Text);
  if (ATypeIndex >= 0) and (ATypeIndex <= High(ABar.TypeNames)) then
  begin
    var TypeName := ABar.TypeNames[ATypeIndex];
    var TypeNode := Outline.FindType(TypeName);
    { the methods' bodies (TX.Name) first, then the declared members without one }
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Body := Outline.Root[Index];
      if (Body.Kind = okRoutine) and SameText(Copy(Body.Name, 1, Length(TypeName) + 1), TypeName + '.') then
      begin
        ABar.Members.Items.Add(Copy(Body.Name, Length(TypeName) + 2, MaxInt) + Body.Detail);
        ABar.MemberLines := ABar.MemberLines + [Body.Line];
      end;
    end;
    if Assigned(TypeNode) then
      for var Index := 0 to TypeNode.Count - 1 do
      begin
        var Member := TypeNode[Index];
        if not (Member.Kind in [okField, okMethod, okProperty]) then
          Continue;
        var HasBody := False;
        for var Body := 0 to Outline.Root.Count - 1 do
          if SameText(Outline.Root[Body].Name, TypeName + '.' + Member.Name) then
            HasBody := True;
        if HasBody then
          Continue;
        ABar.Members.Items.Add(Member.Name + (if Member.Kind = okMethod then Member.Detail else ': ' + Member.Detail));
        ABar.MemberLines := ABar.MemberLines + [Member.Line];
      end;
  end
  else
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Routine := Outline.Root[Index];
      if (Routine.Kind = okRoutine) and (Pos('.', Routine.Name) = 0) and ((Outline.UnitKind <> 'unit') or Routine.InImplementation) then
      begin
        ABar.Members.Items.Add(Routine.Name + Routine.Detail);
        ABar.MemberLines := ABar.MemberLines + [Routine.Line];
      end;
    end;
end;

procedure TIdeShell.UpdateNavBar(ABar: TNavBar);
begin
  var Caret := ABar.Editor.TextPosition;
  var Signature := Format('%d|%d|%d', [ABar.Editor.Lines.Count, Length(ABar.Editor.Text), Caret.Line]);
  if Signature = ABar.Signature then
    Exit;
  ABar.Signature := Signature;
  var Outline := Outlines.Outline(ABar.FileName, ABar.Editor.Text);
  ABar.Filling := True;
  try
    { the types: the unit's classes, records, interfaces; first "(the unit)" for its routines }
    var Names: TArray<string> := nil;
    var Lines: TArray<Integer> := [Outline.Root.Line];
    for var TypeNode in Outline.Types do
      if TypeNode.Kind in [okClass, okRecord, okInterface] then
      begin
        Names := Names + [TypeNode.Name];
        Lines := Lines + [TypeNode.Line];
      end;
    if string.Join(',', Names) <> string.Join(',', ABar.TypeNames) then
    begin
      ABar.TypeNames := Names;
      ABar.Types.Items.Clear;
      ABar.Types.Items.Add(if Outline.UnitName <> '' then Outline.UnitName else ExtractFileName(ABar.FileName));
      for var Name in Names do
        ABar.Types.Items.Add(Name);
    end;
    ABar.TypeLines := Lines;
    { the caret's type: the one whose declaration or method body it is in }
    var CaretLine := Caret.Line + 1;
    var TypeIndex := -1;
    for var Index := 0 to High(Names) do
    begin
      var TypeNode := Outline.FindType(Names[Index]);
      if Assigned(TypeNode) and (TypeNode.Line <= CaretLine) and (TypeNode.EndLine >= CaretLine) then
        TypeIndex := Index;
    end;
    var BodyLine := 0;
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Body := Outline.Root[Index];
      if (Body.Kind = okRoutine) and (Body.Line <= CaretLine) and (Body.EndLine >= CaretLine) then
      begin
        BodyLine := Body.Line;
        if Pos('.', Body.Name) > 0 then
          for var Named := 0 to High(Names) do
            if SameText(Names[Named], Copy(Body.Name, 1, LastDelimiter('.', Body.Name) - 1)) then
              TypeIndex := Named;
      end;
    end;
    ABar.Types.ItemIndex := TypeIndex + 1;
    FillNavMembers(ABar, TypeIndex);
    ABar.Members.ItemIndex := -1;
    for var Index := 0 to High(ABar.MemberLines) do
      if (ABar.MemberLines[Index] = BodyLine) and (BodyLine > 0) then
        ABar.Members.ItemIndex := Index;
  finally
    ABar.Filling := False;
  end;
end;

procedure TNavBar.TypesChange(Sender: TObject);
begin
  if Filling then
    Exit;
  var Index := Types.ItemIndex;
  TIdeShell(Shell).FillNavMembers(Self, Index - 1);
  if (Index >= 0) and (Index <= High(TypeLines)) then
  begin
    Editor.TextPosition := GetPosition(1, TypeLines[Index] - 1);
    Editor.SetFocus;
  end;
end;

procedure TNavBar.MembersChange(Sender: TObject);
begin
  if Filling then
    Exit;
  var Index := Members.ItemIndex;
  if (Index >= 0) and (Index <= High(MemberLines)) then
  begin
    Editor.TextPosition := GetPosition(1, MemberLines[Index] - 1);
    Editor.SetFocus;
  end;
end;

function TIdeShell.OtherSideLine(AEditor: TSCCodeEditor): Integer;
begin
  Result := 0;
  var Outline := ParseOutline(AEditor.Text);
  try
    var CaretLine := AEditor.TextPosition.Line + 1;
    { in a body: its declaration (in its class, or the unit routine's in the interface) }
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Body := Outline.Root[Index];
      if (Body.Kind <> okRoutine) or not Body.InImplementation or (Body.Line > CaretLine) or (Body.EndLine < CaretLine) then
        Continue;
      var Dot := LastDelimiter('.', Body.Name);
      if Dot > 0 then
      begin
        var Owner := Outline.FindType(Copy(Body.Name, 1, Dot - 1));
        if Assigned(Owner) then
          for var Member := 0 to Owner.Count - 1 do
            if (Owner[Member].Kind = okMethod) and SameText(Owner[Member].Name, Copy(Body.Name, Dot + 1, MaxInt)) then
              Exit(Owner[Member].Line);
      end
      else
        for var Other := 0 to Outline.Root.Count - 1 do
          if (Outline.Root[Other].Kind = okRoutine) and not Outline.Root[Other].InImplementation and
            SameText(Outline.Root[Other].Name, Body.Name) then
            Exit(Outline.Root[Other].Line);
      Exit;
    end;
    { on a declaration: its body }
    for var TypeNode in Outline.Types do
      for var Member := 0 to TypeNode.Count - 1 do
        if (TypeNode[Member].Kind = okMethod) and (TypeNode[Member].Line = CaretLine) then
          for var Index := 0 to Outline.Root.Count - 1 do
            if (Outline.Root[Index].Kind = okRoutine) and SameText(Outline.Root[Index].Name, TypeNode.Name + '.' + TypeNode[Member].Name) then
              Exit(Outline.Root[Index].Line);
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Declared := Outline.Root[Index];
      if (Declared.Kind = okRoutine) and not Declared.InImplementation and (Declared.Line = CaretLine) then
        for var Other := 0 to Outline.Root.Count - 1 do
          if (Outline.Root[Other].Kind = okRoutine) and Outline.Root[Other].InImplementation and
            SameText(Outline.Root[Other].Name, Declared.Name) then
            Exit(Outline.Root[Other].Line);
    end;
  finally
    Outline.Free;
  end;
end;

procedure TIdeShell.ToggleDeclarationCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Line := OtherSideLine(Editor);
  if Line > 0 then
  begin
    RecordPlace;
    Editor.TextPosition := GetPosition(1, Line - 1);
    Editor.SetFocus;
  end;
end;

function TIdeShell.CompleteClass(AEditor: TSCCodeEditor): Integer;
begin
  Result := 0;
  var Outline := ParseOutline(AEditor.Text);
  try
    var CaretLine := AEditor.TextPosition.Line + 1;
    { the class: the one the caret is in, or whose method body it is in }
    var ClassNode: TOutlineNode := nil;
    for var TypeNode in Outline.Types do
      if (TypeNode.Kind = okClass) and (TypeNode.Line <= CaretLine) and (TypeNode.EndLine >= CaretLine) then
        ClassNode := TypeNode;
    if ClassNode = nil then
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Body := Outline.Root[Index];
        if (Body.Kind = okRoutine) and (Body.Line <= CaretLine) and (Body.EndLine >= CaretLine) and (Pos('.', Body.Name) > 0) then
          ClassNode := Outline.FindType(Copy(Body.Name, 1, LastDelimiter('.', Body.Name) - 1));
      end;
    if (ClassNode = nil) or (ClassNode.Kind <> okClass) then
      Exit;
    var ClassName := ClassNode.Name;
    var Lines := AEditor.Text.Replace(#13#10, #10).Split([#10]);
    var ClassIndent := Copy(Lines[ClassNode.Line - 1], 1, Length(Lines[ClassNode.Line - 1]) - Length(TrimLeft(Lines[ClassNode.Line - 1])));
    { the declarations to add to the class (private part) and the bodies to add (implementation) }
    var NewFields: TArray<string> := nil;
    var NewMethods: TArray<string> := nil;
    var NewBodies: TArray<string> := nil;
    var Has := function(const AName: string): Boolean
      begin
        Result := False;
        for var Member := 0 to ClassNode.Count - 1 do
          if SameText(ClassNode[Member].Name, AName) then
            Exit(True);
        for var Field in NewFields do
          if SameText(Field.Split([':'])[0].Trim, AName) then
            Exit(True);
      end;
    { properties' read / write names that are not there: F fields, Get/Set methods }
    for var Member := 0 to ClassNode.Count - 1 do
    begin
      var Prop := ClassNode[Member];
      if Prop.Kind <> okProperty then
        Continue;
      var Code := Trim(Lines[Prop.Line - 1]);
      var Words := Code.Replace(';', ' ').Split([' '], TStringSplitOptions.ExcludeEmpty);
      for var Word := 0 to High(Words) - 1 do
      begin
        var Accessor := Words[Word + 1];
        if not (SameText(Words[Word], 'read') or SameText(Words[Word], 'write')) or Has(Accessor) then
          Continue;
        if Accessor.StartsWith('F') or Accessor.StartsWith('f') then
          NewFields := NewFields + [Accessor + ': ' + Prop.Detail + ';']
        else if SameText(Words[Word], 'read') then
        begin
          NewMethods := NewMethods + ['function ' + Accessor + ': ' + Prop.Detail + ';'];
          NewBodies := NewBodies + ['function ' + ClassName + '.' + Accessor + ': ' + Prop.Detail + ';', 'begin', '', 'end;', ''];
          NewFields := NewFields + [Accessor + ':-'];
        end
        else
        begin
          NewMethods := NewMethods + ['procedure ' + Accessor + '(const AValue: ' + Prop.Detail + ');'];
          NewBodies := NewBodies + ['procedure ' + ClassName + '.' + Accessor + '(const AValue: ' + Prop.Detail + ');', 'begin', '', 'end;', ''];
          NewFields := NewFields + [Accessor + ':-'];
        end;
        Inc(Result);
      end;
    end;
    { declared methods without a body: an empty one }
    for var Member := 0 to ClassNode.Count - 1 do
    begin
      var Method := ClassNode[Member];
      if Method.Kind <> okMethod then
        Continue;
      var HasBody := False;
      for var Index := 0 to Outline.Root.Count - 1 do
        if (Outline.Root[Index].Kind = okRoutine) and SameText(Outline.Root[Index].Name, ClassName + '.' + Method.Name) then
          HasBody := True;
      if HasBody then
        Continue;
      var Code := LowerCase(Trim(Lines[Method.Line - 1]));
      if Code.Contains('abstract;') then
        Continue;
      var Kind := 'procedure';
      for var Word in ['class function', 'class procedure', 'constructor', 'destructor', 'function', 'procedure'] do
        if Code.StartsWith(Word + ' ') then
        begin
          Kind := Word;
          Break;
        end;
      { the parameters' default values are not repeated in a body }
      var Detail := Method.Detail;
      NewBodies := NewBodies + [Kind + ' ' + ClassName + '.' + Method.Name + Detail + ';', 'begin', '', 'end;', ''];
      Inc(Result);
    end;
    if Result = 0 then
      Exit;
    { the bodies first (lower in the text): before initialization / finalization / the final end. }
    var InsertAt := Length(Lines) - 1;
    for var Index := High(Lines) downto 0 do
    begin
      var Code := LowerCase(Trim(Lines[Index]));
      if (Code = 'end.') or (Code = 'initialization') or (Code = 'finalization') then
        InsertAt := Index;
      if Code = 'initialization' then
        Break;
    end;
    if Length(NewBodies) > 0 then
      InsertLines(AEditor, InsertAt, NewBodies);
    { then the class's new members: private, after its line }
    var Declarations: TArray<string> := nil;
    for var Field in NewFields do
      if not Field.EndsWith(':-') then
        Declarations := Declarations + [ClassIndent + '    ' + Field];
    for var Method in NewMethods do
      Declarations := Declarations + [ClassIndent + '    ' + Method];
    if Length(Declarations) > 0 then
    begin
      var PrivateLine := -1;
      for var Index := ClassNode.Line to Min(ClassNode.EndLine - 1, High(Lines)) do
        if SameText(Trim(Lines[Index]), 'private') then
        begin
          PrivateLine := Index;
          Break;
        end;
      if PrivateLine >= 0 then
        InsertLines(AEditor, PrivateLine + 1, Declarations)
      else
        InsertLines(AEditor, ClassNode.Line, [ClassIndent + '  private'] + Declarations);
    end;
  finally
    Outline.Free;
  end;
end;

function TIdeShell.ProjectSymbols(out APlaces: TArray<TCodePlace>): TArray<string>;
begin
  { collected in locals (a closure cannot hold the results) }
  var Names: TArray<string> := nil;
  var Places: TArray<TCodePlace> := nil;
  for var FileName in SearchFiles('*.pas;*.dpr', FFolder) do
  begin
    var Outline := Outlines.Outline(FileName, UnitText(FileName));
    var UnitLabel := '  - ' + ExtractFileName(FileName);
    var AddPlace := procedure(const AText: string; ANode: TOutlineNode)
      begin
        var Place: TCodePlace;
        Place.FileName := FileName;
        Place.Line := ANode.Line;
        Place.Column := ANode.Column;
        Names := Names + [AText + UnitLabel];
        Places := Places + [Place];
      end;
    for var TypeNode in Outline.Types do
    begin
      AddPlace(TypeNode.Name, TypeNode);
      for var Index := 0 to TypeNode.Count - 1 do
        if TypeNode[Index].Kind in [okMethod, okProperty, okField] then
          AddPlace(TypeNode.Name + '.' + TypeNode[Index].Name, TypeNode[Index]);
    end;
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Node := Outline.Root[Index];
      { a routine once (a unit's interface declaration, a program's body), the variables and constants }
      if ((Node.Kind = okRoutine) and (Pos('.', Node.Name) = 0) and ((Outline.UnitKind <> 'unit') or not Node.InImplementation)) or
        (Node.Kind in [okVar, okConst]) then
        AddPlace(Node.Name, Node);
    end;
  end;
  Result := Names;
  APlaces := Places;
end;

procedure TIdeShell.RecordPlace;
begin
  var Editor := ActiveEditor;
  if (Editor = nil) or (Tabs.ActivePage = nil) then
    Exit;
  var Place: TCodePlace;
  Place.FileName := Tabs.ActivePage.Hint;
  Place.Line := Editor.TextPosition.Line + 1;
  Place.Column := Editor.TextPosition.Char;
  { a jump after going back forgets the forward part }
  SetLength(History, HistoryIndex);
  History := History + [Place];
  HistoryIndex := Length(History);
end;

procedure TIdeShell.GoToPlace(const APlace: TCodePlace);
begin
  var Editor := OpenFile(APlace.FileName);
  if Assigned(Editor) then
  begin
    Editor.TextPosition := GetPosition(Max(1, APlace.Column), APlace.Line - 1);
    Editor.SetFocus;
  end;
end;

procedure TIdeShell.NavigateHistory(AStep: Integer);
begin
  if (AStep < 0) and (HistoryIndex > 0) then
  begin
    { going back the first time: where we are now goes on the list, to come forward to }
    if HistoryIndex = Length(History) then
    begin
      RecordPlace;
      Dec(HistoryIndex);
    end;
    Dec(HistoryIndex);
    GoToPlace(History[HistoryIndex]);
  end
  else if (AStep > 0) and (HistoryIndex < High(History)) then
  begin
    Inc(HistoryIndex);
    GoToPlace(History[HistoryIndex]);
  end;
end;

procedure TIdeShell.FindSymbolCommand;
begin
  var Places: TArray<TCodePlace>;
  var Names := ProjectSymbols(Places);
  if Length(Names) = 0 then
    Exit;
  var Index := ChooseFrom(PlainCaption(SRes(@SCmdSearchFindSymbol)), Names);
  if (Index >= 0) and (Index <= High(Places)) then
  begin
    RecordPlace;
    GoToPlace(Places[Index]);
  end;
end;

function TIdeShell.DebugRunning: Boolean;
begin
  Result := Assigned(Debugger) and Debugger.Running;
end;

procedure TIdeShell.DebugSend(const AJson: string);
begin
  if not DebugRunning then
    Exit;
  var Line := UTF8Encode(AJson + #10);
  Debugger.Input.Write(Line[1], Length(Line));
end;

function TIdeShell.HasBreakpoint(const AFile: string; ALine: Integer): Boolean;
begin
  Result := DebugBreakpoints.IndexOf(LowerCase(AFile) + '|' + IntToStr(ALine)) >= 0;
end;

{ a JSON string's text: the quotes and the backslashes }
function JsonQuote(const AText: string): string;
begin
  Result := '"' + AText.Replace('\', '\\').Replace('"', '\"') + '"';
end;

procedure TIdeShell.DebugWatch(const AExpression: string);
begin
  DebugSend('{"cmd":"watch","expr":' + JsonQuote(AExpression) + '}');
end;

procedure TIdeShell.ToggleBreakpoint;
begin
  var Editor := ActiveEditor;
  if (Editor = nil) or (Tabs.ActivePage = nil) then
    Exit;
  var FileName := Tabs.ActivePage.Hint;
  var Line := Editor.TextPosition.Line + 1;
  var Key := LowerCase(FileName) + '|' + IntToStr(Line);
  var Index := DebugBreakpoints.IndexOf(Key);
  if Index >= 0 then
  begin
    DebugBreakpoints.Delete(Index);
    BreakpointConditions.Values[Key] := '';
    BreakpointExtras.Values[Key] := '';
    DebugSend('{"cmd":"clear","file":' + JsonQuote(ExtractFileName(FileName)) + ',"line":' + IntToStr(Line) + '}');
  end
  else
  begin
    DebugBreakpoints.Add(Key);
    DebugSend(BreakpointCommand(Key));
  end;
  RefreshBreakpointList;
  Editor.Invalidate;
end;

procedure TIdeShell.ProfileRun;
begin
  if DebugRunning then
    Exit;
  SaveAll;
  BuildForDebugging := True;
  try
    BuildProject;
  finally
    BuildForDebugging := False;
  end;
  if LastBuildOk and (LastOutput <> '') then
    ProfileProgram(LastOutput, SplitArguments(RunParameters));
end;

procedure TIdeShell.DebugRun;
begin
  { paused: on }
  if DebugRunning then
  begin
    if DebugPaused then
    begin
      DebugPaused := False;
      ExecutionFile := '';
      DebugSend('{"cmd":"continue"}');
      for var Index := 0 to Tabs.PageCount - 1 do
        Tabs.Pages[Index].Invalidate;
    end;
    Exit;
  end;
  SaveAll;
  BuildForDebugging := True;
  try
    BuildProject;
  finally
    BuildForDebugging := False;
  end;
  if not LastBuildOk or (LastOutput = '') then
    Exit;
  { the program's own arguments after it (lumidbg run <program> <arguments>) }
  StartDebugger(['run', LastOutput] + SplitArguments(RunParameters), LastOutput);
end;

procedure TIdeShell.ApplyDebuggerEnvironment;
begin
  var SymbolsFlag: string := if Options.LoadAllSymbols then '1' else '0';
  SetEnvironmentVariable('LUMIDBG_MODULE_SYMBOLS', PChar(SymbolsFlag));
  SetEnvironmentVariable('LUMIDBG_SYMBOLS', PChar(Options.SymbolPath));
  var ChildrenFlag: string := if Options.DebugChildren then '1' else '0';
  SetEnvironmentVariable('LUMIDBG_CHILDREN', PChar(ChildrenFlag));
end;

procedure TIdeShell.StartDebugger(const AArguments: TArray<string>; const AProgram: string);
begin
  if Options.EventClearOnRun and Assigned(EventLog) then
    EventLog.Items.Clear;
  ApplyDebuggerEnvironment;
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := 'E:\ide\platform\bin\lumi.exe';
  FreeAndNil(Debugger);
  Debugger := TProcess.Create(nil);
  Debugger.Executable := ExtractFilePath(Lumi) + 'lumidbg.exe';
  ThreadList.Items.Clear;
  ThreadNames.Clear;
  ModuleList.Items.Clear;
  for var Argument in AArguments do
    Debugger.Parameters.Add(Argument);
  Debugger.Options := [poUsePipes, poNoConsole];
  StartLeakReport(AProgram);
  try
    Debugger.Execute;
  finally
    StopLeakReport;
  end;
  { its events, line by line, to the timer }
  var Source := Debugger;
  var Events := DebugEvents;
  TThread.CreateAnonymousThread(
    procedure
    begin
      var Pending: RawByteString := '';
      var Chunk: array[0..4095] of Byte;
      while True do
      begin
        var Count := Source.Output.Read(Chunk, SizeOf(Chunk));
        if Count <= 0 then
          Break;
        var Part: RawByteString;
        SetString(Part, PAnsiChar(@Chunk[0]), Count);
        Pending := Pending + Part;
        while Pos(#10, Pending) > 0 do
        begin
          var Line := UTF8Decode(TrimRight(Copy(Pending, 1, Pos(#10, Pending) - 1)));
          Delete(Pending, 1, Pos(#10, Pending));
          { a heap string of its own (NewStr gives nil for an empty one) }
          var Item: PString;
          New(Item);
          Item^ := Line;
          var List := Events.LockList;
          try
            List.Add(Item);
          finally
            Events.UnlockList;
          end;
        end;
      end;
    end).Start;
  Log(SRes(@SDebugStarted, [ExtractFileName(AProgram)]));
end;

{ kernel32's process list (psapi's, in kernel32 since Windows 7) }
function K32EnumProcesses(lpidProcess: PCardinal; cb: Cardinal; out lpcbNeeded: Cardinal): BOOL; stdcall;
  external 'kernel32.dll' name 'K32EnumProcesses';

function TIdeShell.RunningPrograms: TArray<TRunningProgram>;
begin
  Result := nil;
  var Ids: array[0..4095] of Cardinal;
  var Needed: Cardinal := 0;
  if not K32EnumProcesses(@Ids[0], SizeOf(Ids), Needed) then
    Exit;
  for var Index := 0 to Integer(Needed div SizeOf(Cardinal)) - 1 do
  begin
    if (Ids[Index] = 0) or (Ids[Index] = GetCurrentProcessId) then
      Continue;
    { the ones this user may look into: their program file }
    var Handle := Win32.System.Threading.OpenProcess(Win32.System.Threading.PROCESS_QUERY_LIMITED_INFORMATION, False, Ids[Index]);
    if Handle = 0 then
      Continue;
    var Buffer: array[0..1023] of WideChar;
    var Size: Cardinal := Length(Buffer);
    if Win32.System.Threading.QueryFullProcessImageNameW(Handle, Win32.System.Threading.PROCESS_NAME_WIN32, @Buffer[0], @Size) then
    begin
      var Running: TRunningProgram;
      Running.Id := Ids[Index];
      Running.FileName := string(PWideChar(@Buffer[0]));
      Result := Result + [Running];
    end;
    CloseHandle(Handle);
  end;
  { by name (a short list: inserted in order) }
  for var Index := 1 to High(Result) do
  begin
    var Moving := Result[Index];
    var At := Index;
    while (At > 0) and (CompareText(ExtractFileName(Result[At - 1].FileName), ExtractFileName(Moving.FileName)) > 0) do
    begin
      Result[At] := Result[At - 1];
      Dec(At);
    end;
    Result[At] := Moving;
  end;
end;

function TIdeShell.CommentAt(const AFileName: string; ALine: Integer): string;
begin
  Result := '';
  var Lines: TArray<string> := nil;
  var Open := EditorForFile(AFileName);
  if Assigned(Open) then
    Lines := Open.Text.Replace(#13#10, #10).Split([#10])
  else if FileExists(AFileName) then
    try
      Lines := TFile.ReadAllLines(AFileName, TEncoding.UTF8);
    except
      Exit;
    end;
  Result := DeclarationComment(Lines, ALine);
end;

function TIdeShell.ModelSource(AUnits: Boolean): string;
begin
  Result := '';
  if FFolder = '' then
    Exit;
  var Files := SearchFiles('*.pas;*.dpr', FFolder);
  if not AUnits then
  begin
    var Parsed: TArray<TOutline> := nil;
    for var FileName in Files do
      Parsed := Parsed + [Outlines.Outline(FileName, UnitText(FileName))];
    Exit(ClassDiagramSource(Parsed));
  end;
  var Names: TArray<string> := nil;
  for var FileName in Files do
    Names := Names + [ChangeFileExt(ExtractFileName(FileName), '')];
  var UsesList: TArray<TArray<string>> := nil;
  for var FileName in Files do
  begin
    var Own: TArray<string> := nil;
    for var Used in Outlines.Outline(FileName, UnitText(FileName)).UsedUnits do
      for var Name in Names do
        if SameText(Name, Used) then
          Own := Own + [Name];
    UsesList := UsesList + [Own];
  end;
  Result := UnitGraphSource(Names, UsesList);
end;

{ a drawing's pixels (32 bits, top row first) as a BMP file in a stream }
function PixelsAsBitmap(AWidth, AHeight: Integer; const APixels: TArray<Cardinal>): TMemoryStream;
var
  FileHeader: Winapi.Windows.BITMAPFILEHEADER;
  InfoHeader: Winapi.Windows.BITMAPINFOHEADER;
begin
  Result := TMemoryStream.Create;
  FillChar(FileHeader, SizeOf(FileHeader), 0);
  FillChar(InfoHeader, SizeOf(InfoHeader), 0);
  InfoHeader.biSize := SizeOf(InfoHeader);
  InfoHeader.biWidth := AWidth;
  InfoHeader.biHeight := -AHeight;
  InfoHeader.biPlanes := 1;
  InfoHeader.biBitCount := 32;
  InfoHeader.biCompression := BI_RGB;
  FileHeader.bfType := $4D42;
  FileHeader.bfOffBits := SizeOf(FileHeader) + SizeOf(InfoHeader);
  FileHeader.bfSize := FileHeader.bfOffBits + Cardinal(AWidth * AHeight * 4);
  Result.WriteBuffer(FileHeader, SizeOf(FileHeader));
  Result.WriteBuffer(InfoHeader, SizeOf(InfoHeader));
  if Length(APixels) > 0 then
    Result.WriteBuffer(APixels[0], Length(APixels) * 4);
  Result.Position := 0;
end;

procedure TIdeShell.RefreshModelView;
begin
  var Source := ModelSource(DiagramUnits);
  DiagramSource := Source;
  if Source = '' then
    Exit;
  if not TMermaid.Available then
  begin
    Log(TMermaid.LoadError);
    Exit;
  end;
  var Shell := Self;
  var Scale: Single := GetDpiForWindow(Handle) / 96;
  TThread.CreateAnonymousThread(procedure
    begin
      var Options := TMermaidOptions.Default;
      { an opaque white page: the pixels are premultiplied, a BMP keeps no alpha }
      Options.Background := '#FFFFFF';
      Options.Scale := Scale;
      var Image := TMermaid.Render(Source, Options);
      UI.Forms.Queue(procedure
        begin
          { a newer drawing asked for meanwhile: this one is old }
          if Shell.DiagramSource <> Source then
            Exit;
          if Image.Status <> smsOk then
          begin
            Shell.Log(Image.Message);
            Exit;
          end;
          var Stream := PixelsAsBitmap(Image.Width, Image.Height, Image.Pixels);
          try
            Shell.DiagramImage.LoadFromStream(Stream);
          finally
            Stream.Free;
          end;
        end);
    end).Start;
end;

function TIdeShell.NewPackageIn(const AParent: string): string;
begin
  var Number := 1;
  while DirectoryExists(TPath.Combine(AParent, 'Package' + IntToStr(Number))) do
    Inc(Number);
  var Name := 'Package' + IntToStr(Number);
  Result := TPath.Combine(AParent, Name);
  ForceDirectories(Result);
  TFile.WriteAllText(TPath.Combine(Result, 'lumi.json'), '{ "main": "' + Name + '.dpk" }' + sLineBreak, TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(Result, Name + '.dpk'), 'package ' + Name + ';' + sLineBreak + sLineBreak + '{$I package.inc}' +
    sLineBreak + sLineBreak + 'requires' + sLineBreak + '  rtl,' + sLineBreak + '  rtlwin,' + sLineBreak + '  ui;' + sLineBreak +
    sLineBreak + 'end.' + sLineBreak, TEncoding.UTF8);
end;

function TIdeShell.ActivePackageFile: string;
begin
  Result := ProjectMainFile;
  if not SameText(ExtractFileExt(Result), '.dpk') then
    Result := '';
end;

function TIdeShell.AddUnitToPackage(const APackageFile, AUnitFile: string): Boolean;
begin
  Result := False;
  if not FileExists(APackageFile) then
    Exit;
  var Text := TFile.ReadAllText(APackageFile, TEncoding.UTF8);
  var UnitName := ChangeFileExt(ExtractFileName(AUnitFile), '');
  var Entry := UnitName;
  var Lower := LowerCase(Text);
  var Contains := Pos('contains', Lower);
  if Contains > 0 then
  begin
    var Close := Pos(';', Text, Contains);
    if Close = 0 then
      Exit;
    for var Part in Copy(Text, Contains + 8, Close - Contains - 8).Split([',']) do
      if SameText(Trim(Part).Split([' '])[0], UnitName) then
        Exit;
    Insert(',' + sLineBreak + '  ' + Entry, Text, Close);
  end
  else
  begin
    { no contains yet: before the closing end. }
    var Final := Lower.LastIndexOf('end.');
    if Final < 0 then
      Exit;
    Insert('contains' + sLineBreak + '  ' + Entry + ';' + sLineBreak + sLineBreak, Text, Final + 1);
  end;
  var Open := EditorForFile(APackageFile);
  if Assigned(Open) then
    Open.Text := Text;
  TFile.WriteAllText(APackageFile, Text, TEncoding.UTF8);
  { a unit from another folder: that folder on the package project's unit path (lumi.json "paths" - a package's
    contains takes names only) }
  var PackageDir := ExtractFilePath(ExpandFileName(APackageFile));
  var UnitDir := ExtractFilePath(ExpandFileName(AUnitFile));
  var ProjectFile := PackageDir + 'lumi.json';
  if not SameText(UnitDir, PackageDir) and FileExists(ProjectFile) then
  begin
    var Doc := ParseJsonObject(TFile.ReadAllText(ProjectFile, TEncoding.UTF8));
    if Assigned(Doc) then
      try
        var Relative := ExcludeTrailingPathDelimiter(ExtractRelativePath(PackageDir, UnitDir));
        var Paths := Doc.A['paths'];
        var Listed := False;
        for var Index := 0 to Paths.Count - 1 do
          if SameText(ExcludeTrailingPathDelimiter(Paths.S[Index]), Relative) then
            Listed := True;
        if not Listed then
        begin
          Paths.Add(Relative);
          TFile.WriteAllText(ProjectFile, Doc.ToJSON(False), TEncoding.UTF8);
        end;
      finally
        Doc.Free;
      end;
  end;
  Result := True;
end;

function TIdeShell.NewComponentUnit(AAncestor: TClass; const AClassName, APage, AFolder: string): string;
begin
  var UnitName := Copy(AClassName, 2, MaxInt);
  if UnitName = '' then
    UnitName := AClassName;
  Result := TPath.Combine(AFolder, UnitName + '.pas');
  var Number := 1;
  while FileExists(Result) do
  begin
    Inc(Number);
    Result := TPath.Combine(AFolder, UnitName + IntToStr(Number) + '.pas');
  end;
  UnitName := ChangeFileExt(ExtractFileName(Result), '');
  var AncestorUnit := AAncestor.UnitName;
  var UsesList: TArray<string> := ['Classes'];
  if not SameText(AncestorUnit, 'Classes') then
    UsesList := UsesList + [AncestorUnit];
  WriteSourceFile(Result, 'unit ' + UnitName + ';' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak +
    UsesClause(UsesList) + sLineBreak + sLineBreak + 'type' + sLineBreak + '  ' + AClassName + ' = class(' + AAncestor.ClassName + ')' +
    sLineBreak + '  private' + sLineBreak + sLineBreak + '  protected' + sLineBreak + sLineBreak + '  public' + sLineBreak + sLineBreak +
    '  published' + sLineBreak + sLineBreak + '  end;' + sLineBreak + sLineBreak + 'procedure Register;' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak + 'procedure Register;' + sLineBreak + 'begin' + sLineBreak + '  RegisterComponents(''' +
    APage + ''', [' + AClassName + ']);' + sLineBreak + 'end;' + sLineBreak + sLineBreak + 'end.' + sLineBreak);
end;

function TIdeShell.SaveProjectAs(const AFolder: string): string;
begin
  Result := '';
  if FFolder = '' then
    Exit('no project');
  var Source := IncludeTrailingPathDelimiter(ExpandFileName(FFolder));
  var Target := IncludeTrailingPathDelimiter(ExpandFileName(AFolder));
  if SameText(Source, Target) or SameText(Copy(Target, 1, Length(Source)), Source) then
    Exit('the project''s own folder');
  SaveAll;
  try
    for var FileName in TDirectory.GetFiles(Source, '*', TSearchOption.soAllDirectories) do
    begin
      var Relative := Copy(FileName, Length(Source) + 1, MaxInt);
      if Relative.StartsWith('out\') or Relative.StartsWith('lib\') or Relative.StartsWith('.git\') then
        Continue;
      ForceDirectories(ExtractFilePath(Target + Relative));
      TFile.Copy(FileName, Target + Relative, True);
    end;
  except
    on E: Exception do
      Exit(E.Message);
  end;
  OpenFolder(ExcludeTrailingPathDelimiter(Target));
end;

{ a form file's value text: Url = "http://..." -> http://... }
function FormValueText(const ALine: string): string;
begin
  Result := Trim(Copy(ALine, Pos('=', ALine) + 1, MaxInt));
  if (Length(Result) >= 2) and (Result[1] = '"') and (Result[Length(Result)] = '"') then
    Result := Copy(Result, 2, Length(Result) - 2).Replace('\"', '"');
end;

function TIdeShell.ProjectDataSources: TArray<TDataSource>;
begin
  Result := nil;
  if FFolder = '' then
    Exit;
  for var FileName in SearchFiles('*.form', FFolder) do
  begin
    var Lines: TArray<string>;
    try
      Lines := TFile.ReadAllLines(FileName, TEncoding.UTF8);
    except
      Continue;
    end;
    var Index := 0;
    while Index <= High(Lines) do
    begin
      var Text := Trim(Lines[Index]);
      { Customers: TDataWindow {  - its values to the closing brace }
      if Text.EndsWith('{') and Text.Contains(': TDataWindow') then
      begin
        var Source := Default(TDataSource);
        Source.FileName := FileName;
        Source.Name := Trim(Copy(Text, 1, Pos(':', Text) - 1));
        Inc(Index);
        while (Index <= High(Lines)) and (Trim(Lines[Index]) <> '}') do
        begin
          var Value := Trim(Lines[Index]);
          if Value.StartsWith('Url ') or Value.StartsWith('Url=') then
            Source.Url := FormValueText(Value)
          else if Value.StartsWith('Columns ') or Value.StartsWith('Columns=') then
            Source.Columns := FormValueText(Value);
          Inc(Index);
        end;
        Result := Result + [Source];
      end;
      Inc(Index);
    end;
  end;
end;

function TIdeShell.DeploymentFiles(const AProgram: string): TArray<string>;
begin
  Result := nil;
  if not FileExists(AProgram) then
    Exit;
  { the platform's bin (lumi's: the packages and native libraries programs run on) }
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := 'E:\ide\platform\bin\lumi.exe';
  var Bin := ExtractFilePath(Lumi);
  var Seen := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    { the program's own folder: itself, its forms and data (out\dcu is the compiler's) }
    var OwnFolder := ExtractFilePath(ExpandFileName(AProgram));
    for var FileName in TDirectory.GetFiles(OwnFolder, '*', TSearchOption.soAllDirectories) do
      if not Copy(FileName, Length(OwnFolder) + 1, MaxInt).StartsWith('dcu\', True) and
        not SameText(ExtractFileExt(FileName), '.dbg') then
      begin
        Seen.Add(ExtractFileName(FileName));
        Result := Result + [FileName];
      end;
    { the modules it imports from bin, theirs after them; a native library a module names in its code
      (loaded when needed, sc_http.dll) }
    var Natives := TDirectory.GetFiles(Bin, '*.dll');
    var Queue: TArray<string> := [AProgram];
    while Length(Queue) > 0 do
    begin
      var Module := Queue[0];
      Delete(Queue, 0, 1);
      var Wanted: TArray<string> := nil;
      for var Import in ReadImports(Module) do
        Wanted := Wanted + [Import.Module];
      var Bytes := TFile.ReadAllBytes(Module);
      var Content := LowerCase(TEncoding.ANSI.GetString(Bytes)) + LowerCase(TEncoding.Unicode.GetString(Bytes));
      for var Native in Natives do
        if Pos(LowerCase(ExtractFileName(Native)), Content) > 0 then
          Wanted := Wanted + [ExtractFileName(Native)];
      for var Name in Wanted do
        if (Seen.IndexOf(Name) < 0) and FileExists(Bin + Name) then
        begin
          Seen.Add(Name);
          Result := Result + [Bin + Name];
          Queue := Queue + [Bin + Name];
        end;
    end;
  finally
    Seen.Free;
  end;
end;

{ a Pascal string literal from AText's first quote: 'it''s' + more -> it's (the first part only) }
function PascalLiteralText(const AText: string): string;
begin
  Result := '';
  var Index := Pos('''', AText);
  if Index = 0 then
    Exit;
  Inc(Index);
  while Index <= Length(AText) do
  begin
    if AText[Index] = '''' then
    begin
      if (Index < Length(AText)) and (AText[Index + 1] = '''') then
      begin
        Result := Result + '''';
        Inc(Index, 2);
        Continue;
      end;
      Break;
    end;
    Result := Result + AText[Index];
    Inc(Index);
  end;
end;

function TIdeShell.ProjectResourceStrings: TArray<TProjectResString>;
const
  Ends: array[0..9] of string = ('const', 'type', 'var', 'threadvar', 'function', 'procedure', 'implementation', 'uses', 'class',
    'constructor');
begin
  Result := nil;
  if FFolder = '' then
    Exit;
  for var FileName in SearchFiles('*.pas', FFolder) do
  begin
    var UnitName := ChangeFileExt(ExtractFileName(FileName), '');
    if SameText(UnitName, 'ProjectLanguages') then
      Continue;
    var Lines: TArray<string>;
    try
      Lines := TFile.ReadAllLines(FileName, TEncoding.UTF8);
    except
      Continue;
    end;
    { the interface's resourcestring sections (an implementation's strings cannot be named from another unit) }
    var InSection := False;
    for var Line in Lines do
    begin
      var Text := Trim(Line);
      var Word := LowerCase(Text);
      if Word = 'implementation' then
        Break;
      if Word = 'resourcestring' then
      begin
        InSection := True;
        Continue;
      end;
      if not InSection or (Text = '') or Text.StartsWith('//') or Text.StartsWith('{') then
        Continue;
      var Ended := False;
      for var Keyword in Ends do
        if (Word = Keyword) or Word.StartsWith(Keyword + ' ') then
          Ended := True;
      if Ended then
      begin
        InSection := False;
        Continue;
      end;
      var Equal := Pos('=', Text);
      if (Equal > 1) and IsValidIdent(Trim(Copy(Text, 1, Equal - 1))) and (Pos('''', Text) > Equal) then
      begin
        var Item := Default(TProjectResString);
        Item.UnitName := UnitName;
        Item.Name := Trim(Copy(Text, 1, Equal - 1));
        Item.Text := PascalLiteralText(Copy(Text, Equal + 1, MaxInt));
        Result := Result + [Item];
      end;
    end;
  end;
end;

function TIdeShell.ProjectLanguageCodes: TArray<string>;
begin
  Result := nil;
  var Root := TPath.Combine(FFolder, 'data\lang');
  if (FFolder <> '') and DirectoryExists(Root) then
    for var Folder in TDirectory.GetDirectories(Root) do
      Result := Result + [ExtractFileName(Folder)];
end;

function TIdeShell.ProjectLanguageFile(const ACode: string): string;
begin
  var Main := ProjectMainFile;
  var Name := if Main <> '' then ChangeFileExt(ExtractFileName(Main), '') else ExtractFileName(ExcludeTrailingPathDelimiter(FFolder));
  Result := TPath.Combine(TPath.Combine(TPath.Combine(FFolder, 'data\lang'), ACode), Name + '.lang');
end;

procedure TIdeShell.UpdateProjectLanguages;
begin
  var Strings := ProjectResourceStrings;
  { each language's file: what is translated kept, the strings new since with the text compiled in }
  for var Code in ProjectLanguageCodes do
  begin
    var LangFile := ProjectLanguageFile(Code);
    var Known := TStringList.Create;
    try
      Known.NameValueSeparator := '=';
      if FileExists(LangFile) then
        for var Line in TFile.ReadAllLines(LangFile, TEncoding.UTF8) do
          if (Pos('=', Line) > 1) and not Line.StartsWith('@') and not Line.StartsWith('#') then
            Known.Values[Copy(Line, 1, Pos('=', Line) - 1)] := Copy(Line, Pos('=', Line) + 1, MaxInt);
      var Written: TArray<string> := ['@lang=' + Code];
      for var Item in Strings do
      begin
        var Key := Item.UnitName + '.' + Item.Name;
        var Index := Known.IndexOfName(Key);
        Written := Written + [Key + '=' + (if Index >= 0 then Known.ValueFromIndex[Index] else Item.Text)];
      end;
      var Open := EditorForFile(LangFile);
      if Assigned(Open) then
        Open.Text := string.Join(sLineBreak, Written) + sLineBreak;
      TFile.WriteAllLines(LangFile, Written, TEncoding.UTF8);
    finally
      Known.Free;
    end;
  end;
  { ProjectLanguages.pas: the strings registered by unit (SCLang finds them by Unit.Name in the files) }
  var Units: TArray<string> := nil;
  for var Item in Strings do
    if not IsListed(Item.UnitName, Units) then
      Units := Units + [Item.UnitName];
  var Code := TStringList.Create;
  try
    Code.Add('unit ProjectLanguages;');
    Code.Add('');
    Code.Add('{ Made by lumiStudio (Project > Languages, Update Language Files makes it again): the project''s resource');
    Code.Add('  strings registered with SCLang, which reads them from data\lang\<code>\*.lang beside the program.');
    Code.Add('  SRes(@SName) is a string in the language chosen: TSCLang.Instance.Change(SCResolveLanguage(''auto'')). }');
    Code.Add('');
    Code.Add('interface');
    Code.Add('');
    Code.Add('implementation');
    Code.Add('');
    Code.Add('uses');
    Code.Add('  ' + string.Join(', ', ['SCLang'] + Units) + ';');
    for var UnitName in Units do
    begin
      var Entries: TArray<string> := nil;
      for var Item in Strings do
        if Item.UnitName = UnitName then
          Entries := Entries + [Format('    (Res: @%s.%s; Name: ''%s'')', [Item.UnitName, Item.Name, Item.Name])];
      Code.Add('');
      Code.Add('const');
      Code.Add(Format('  %sItems: array[0..%d] of TSCResStringItem = (', [UnitName.Replace('.', '_'), High(Entries)]));
      Code.Add(string.Join(',' + sLineBreak, Entries) + ');');
    end;
    Code.Add('');
    Code.Add('initialization');
    for var UnitName in Units do
      Code.Add(Format('  SCRegisterResStrings(''%s'', %sItems);', [UnitName, UnitName.Replace('.', '_')]));
    Code.Add('end.');
    var UnitFile := TPath.Combine(FFolder, 'ProjectLanguages.pas');
    var Open := EditorForFile(UnitFile);
    if Assigned(Open) then
      Open.Text := Code.Text;
    TFile.WriteAllText(UnitFile, Code.Text, TEncoding.UTF8);
  finally
    Code.Free;
  end;
  { the main file uses it (linked in, its initialization run) }
  var Main := ProjectMainFile;
  if FileExists(Main) then
  begin
    var Editor := EditorForFile(Main);
    if Editor = nil then
      Editor := OpenFile(Main);
    if Assigned(Editor) and AddUsesUnit(Editor, 'ProjectLanguages') then
      SaveAll;
  end;
end;

function TIdeShell.AddProjectLanguage(const ACode: string): Boolean;
begin
  Result := False;
  var Code := Trim(ACode);
  if (FFolder = '') or (Code = '') or (Pos('\', Code) > 0) or (Pos('/', Code) > 0) or (Pos('.', Code) > 0) or
    IsListed(Code, ProjectLanguageCodes) then
    Exit;
  ForceDirectories(ExtractFilePath(ProjectLanguageFile(Code)));
  UpdateProjectLanguages;
  Result := FileExists(ProjectLanguageFile(Code));
end;

function TIdeShell.RemoveProjectLanguage(const ACode: string): Boolean;
begin
  Result := False;
  if (FFolder = '') or not IsListed(ACode, ProjectLanguageCodes) then
    Exit;
  var Folder := ExtractFilePath(ProjectLanguageFile(ACode));
  var Open := EditorForFile(ProjectLanguageFile(ACode));
  if Assigned(Open) then
  begin
    Open.Modified := False;
    Tabs.ActivePage := Open.Parent as TPageTabSheet;
    CloseActive;
  end;
  TDirectory.Delete(Folder, True);
  Result := not DirectoryExists(Folder);
end;

function TIdeShell.TestProjectFolder: string;
begin
  if (TestFolder <> '') and DirectoryExists(TestFolder) then
    Exit(TestFolder);
  Result := '';
  var Projects := [FFolder] + GroupProjects;
  for var Project in Projects do
  begin
    if (Project = '') or not FileExists(TPath.Combine(Project, 'lumi.json')) then
      Continue;
    var Config := ParseJsonObject(TFile.ReadAllText(TPath.Combine(Project, 'lumi.json'), TEncoding.UTF8));
    if Config = nil then
      Continue;
    try
      var Main := TPath.Combine(Project, Config.S['main']);
      if (Config.S['main'] <> '') and FileExists(Main) and TFile.ReadAllText(Main).ToLower.Contains('lumitests') then
        Exit(Project);
    finally
      Config.Free;
    end;
  end;
end;

function TIdeShell.NewTestProjectIn(const AParent, ATested: string): string;
begin
  var Number := 1;
  while DirectoryExists(TPath.Combine(AParent, 'TestProject' + IntToStr(Number))) do
    Inc(Number);
  var Name := 'TestProject' + IntToStr(Number);
  Result := TPath.Combine(AParent, Name);
  ForceDirectories(Result);
  var Paths := '"."';
  if ATested <> '' then
    Paths := Paths + ', ' + JsonQuote(ExcludeTrailingPathDelimiter(ExtractRelativePath(IncludeTrailingPathDelimiter(Result),
      IncludeTrailingPathDelimiter(ATested))));
  TFile.WriteAllText(TPath.Combine(Result, 'lumi.json'), '{ "main": "' + Name + '.dpr", "paths": [' + Paths + '] }' + sLineBreak,
    TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(Result, Name + '.dpr'), 'program ' + Name + ';' + sLineBreak + sLineBreak + '{$APPTYPE CONSOLE}' +
    sLineBreak + sLineBreak + 'uses' + sLineBreak + '  LumiTests;' + sLineBreak + sLineBreak + 'begin' + sLineBreak + '  RunTests;' +
    sLineBreak + 'end.' + sLineBreak, TEncoding.UTF8);
end;

function TIdeShell.NewTestCase(const AUnitFile, ATestFolder: string): string;
begin
  Result := '';
  if not FileExists(AUnitFile) or (ATestFolder = '') then
    Exit;
  var Outline := Outlines.Outline(AUnitFile, TFile.ReadAllText(AUnitFile));
  if Outline.UnitKind <> 'unit' then
    Exit;
  var TestedUnit := ChangeFileExt(ExtractFileName(AUnitFile), '');
  var TestUnit := TestedUnit + 'Tests';
  { the first class, its public methods (not the constructors and destructors) }
  var Tested := '';
  var Methods: TArray<string> := nil;
  for var TypeNode in Outline.Types do
    if (Tested = '') and (TypeNode.Kind = okClass) then
    begin
      Tested := TypeNode.Name;
      for var Index := 0 to TypeNode.Count - 1 do
        if (TypeNode[Index].Kind = okMethod) and (TypeNode[Index].Visibility in [vNone, vPublic, vPublished]) and
          not SameText(TypeNode[Index].Name, 'Create') and not SameText(TypeNode[Index].Name, 'Destroy') and
          not IsListed(TypeNode[Index].Name, Methods) then
          Methods := Methods + [TypeNode[Index].Name];
    end;
  { no class: the routines of its interface }
  if Tested = '' then
    for var Index := 0 to Outline.Root.Count - 1 do
      if (Outline.Root[Index].Kind = okRoutine) and not Outline.Root[Index].InImplementation and
        not IsListed(Outline.Root[Index].Name, Methods) then
        Methods := Methods + [Outline.Root[Index].Name];
  var TestClass := 'T' + (if Tested <> '' then Copy(Tested, 2, MaxInt) else TestedUnit) + 'Tests';
  var Text := TStringBuilder.Create;
  try
    Text.AppendLine('unit ' + TestUnit + ';').AppendLine.AppendLine('interface').AppendLine.AppendLine('uses');
    Text.AppendLine('  SysUtils, fpcunit, testregistry, ' + TestedUnit + ';').AppendLine.AppendLine('type');
    Text.AppendLine('  ' + TestClass + ' = class(TTestCase)');
    if Tested <> '' then
    begin
      Text.AppendLine('  private').AppendLine('    FTested: ' + Tested + ';').AppendLine('  protected');
      Text.AppendLine('    procedure SetUp; override;').AppendLine('    procedure TearDown; override;');
    end;
    Text.AppendLine('  published');
    for var Method in Methods do
      Text.AppendLine('    procedure Test' + Method + ';');
    Text.AppendLine('  end;').AppendLine.AppendLine('implementation').AppendLine;
    if Tested <> '' then
    begin
      Text.AppendLine('procedure ' + TestClass + '.SetUp;').AppendLine('begin').AppendLine('  FTested := ' + Tested + '.Create;');
      Text.AppendLine('end;').AppendLine.AppendLine('procedure ' + TestClass + '.TearDown;').AppendLine('begin');
      Text.AppendLine('  FTested.Free;').AppendLine('end;').AppendLine;
    end;
    for var Method in Methods do
      Text.AppendLine('procedure ' + TestClass + '.Test' + Method + ';').AppendLine('begin').AppendLine('end;').AppendLine;
    Text.AppendLine('initialization').AppendLine('  RegisterTest(' + TestClass + ');').AppendLine('end.');
    Result := TPath.Combine(ATestFolder, TestUnit + '.pas');
    TFile.WriteAllText(Result, Text.ToString, TEncoding.UTF8);
  finally
    Text.Free;
  end;
  { into the test program's uses }
  var Config := ParseJsonObject(TFile.ReadAllText(TPath.Combine(ATestFolder, 'lumi.json'), TEncoding.UTF8));
  if Config = nil then
    Exit;
  try
    var Main := TPath.Combine(ATestFolder, Config.S['main']);
    if FileExists(Main) then
    begin
      var MainEditor := OpenFile(Main);
      if Assigned(MainEditor) and AddUsesUnit(MainEditor, TestUnit) then
        MainEditor.SaveToFile(Main);
    end;
  finally
    Config.Free;
  end;
end;

function TIdeShell.BuildTestProgram(const AFolder: string; out AProgram: string; ADebug: Boolean): Boolean;
begin
  AProgram := '';
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := 'E:\ide\platform\bin\lumi.exe';
  var Report := '';
  var Args: TArray<string> := ['build', AFolder, '--json'];
  if ADebug then
    Args := Args + ['--debug'];
  RunCommand(Lumi, Args, Report, [poNoConsole]);
  Result := False;
  var Start := Pos('{', Report);
  if Start > 0 then
  begin
    var Root := ParseJsonObject(Copy(Report, Start, MaxInt));
    if Assigned(Root) then
      try
        Result := Root.B['ok'];
        AProgram := Root.S['output'];
      finally
        Root.Free;
      end;
  end;
  { a build that failed: its errors in the error list, as a build's }
  if not Result then
  begin
    var KeptOutput := LastOutput;
    ApplyBuildReport(Report);
    LastOutput := KeptOutput;
  end;
end;

function TIdeShell.TestProgramLines(const AProgram: string; const AArgs: TArray<string>): TArray<string>;
begin
  var Output := '';
  RunCommand(AProgram, AArgs, Output, [poNoConsole]);
  Result := nil;
  for var Line in Output.Split([#10]) do
    if Trim(Line).StartsWith('{') then
      Result := Result + [Trim(Line)];
end;

procedure TIdeShell.RefreshTests;
begin
  var Folder := TestProjectFolder;
  if Folder = '' then
  begin
    Log(SRes(@STestsNoProject));
    TestsFound := nil;
    FillTestTree;
    Exit;
  end;
  var TestProgram: string;
  if not BuildTestProgram(Folder, TestProgram) then
    Exit;
  TestsFound := nil;
  for var Line in TestProgramLines(TestProgram, ['--list']) do
  begin
    var Event := ParseJsonObject(Line);
    if Event = nil then
      Continue;
    try
      if Event.S['event'] = 'found' then
        TestsFound := TestsFound + [Event.S['unit'] + '|' + Event.S['class'] + '|' + Event.S['method']];
    finally
      Event.Free;
    end;
  end;
  FillTestTree;
end;

procedure TIdeShell.RunTests(const AOnly: string);
begin
  var Folder := TestProjectFolder;
  if Folder = '' then
  begin
    Log(SRes(@STestsNoProject));
    Exit;
  end;
  var TestProgram: string;
  if not BuildTestProgram(Folder, TestProgram) then
    Exit;
  var Args: TArray<string> := nil;
  if AOnly <> '' then
    Args := ['--only=' + AOnly];
  ApplyTestOutput(TestProgramLines(TestProgram, Args));
end;

procedure TIdeShell.ApplyTestOutput(const ALines: TArray<string>);
begin
  var Found: TArray<string> := nil;
  for var Line in ALines do
  begin
    var Event := ParseJsonObject(Line);
    if Event = nil then
      Continue;
    try
      if Event.S['event'] = 'test' then
      begin
        var Name := Event.S['class'] + '.' + Event.S['method'];
        TestResults.Values[Name] := Event.S['status'] + '|' + IntToStr(Event.I['ms']) + '|' + Event.S['message'].Replace(#10, ' ');
        Found := Found + [Event.S['unit'] + '|' + Event.S['class'] + '|' + Event.S['method']];
      end
      else if Event.S['event'] = 'done' then
      begin
        Log(SRes(@STestsSummary, [Event.I['run'], Event.I['failed'], Event.I['errors']]));
        Notify(SRes(@STestsSummary, [Event.I['run'], Event.I['failed'], Event.I['errors']]));
      end;
    finally
      Event.Free;
    end;
  end;
  { the tests it ran are there even before a refresh }
  for var Test in Found do
    if not IsListed(Test, TestsFound) then
      TestsFound := TestsFound + [Test];
  FillTestTree;
end;

procedure TIdeShell.RunTestsCovered;
begin
  var Folder := TestProjectFolder;
  if Folder = '' then
  begin
    Log(SRes(@STestsNoProject));
    Exit;
  end;
  var TestProgram: string;
  if not BuildTestProgram(Folder, TestProgram, True) then
    Exit;
  { measured: the project's folders and the test project's }
  var Folders: TArray<string> := nil;
  for var Candidate in [FFolder] + GroupProjects + [Folder] do
    if (Candidate <> '') and not IsListed(Candidate, Folders) then
      Folders := Folders + [Candidate];
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := 'E:\ide\platform\bin\lumi.exe';
  var Answer := '';
  RunCommand(ExtractFilePath(Lumi) + 'lumidbg.exe', ['cover', string.Join(';', Folders), TestProgram], Answer, [poNoConsole]);
  var Output := '';
  CoverageLines.Clear;
  for var Line in Answer.Split([#10]) do
  begin
    var Event := ParseJsonObject(Trim(Line));
    if Event = nil then
      Continue;
    try
      if Event.S['event'] = 'output' then
        Output := Output + Event.S['text']
      else if Event.S['event'] = 'coverage' then
      begin
        var FileName := LowerCase(Event.S['file']);
        var Ran := ',';
        for var Index := 0 to Event.A['hit'].Count - 1 do
          Ran := Ran + IntToStr(Event.A['hit'].I[Index]) + ',';
        var Total := Event.A['lines'].Count;
        var Hits := 0;
        for var Index := 0 to Total - 1 do
        begin
          var Number := IntToStr(Event.A['lines'].I[Index]);
          var Hit := Ran.Contains(',' + Number + ',');
          if Hit then
            Inc(Hits);
          CoverageLines.Add(FileName + '|' + Number + (if Hit then ':h' else ':m'));
        end;
        if Total > 0 then
          Log(SRes(@SCoverageFile, [ExtractFileName(Event.S['file']), Hits, Total, Hits * 100 div Total]));
      end;
    finally
      Event.Free;
    end;
  end;
  var TestLines: TArray<string> := nil;
  for var Line in Output.Split([#10]) do
    if Trim(Line).StartsWith('{') then
      TestLines := TestLines + [Trim(Line)];
  ApplyTestOutput(TestLines);
  for var Index := 0 to Tabs.PageCount - 1 do
    Tabs.Pages[Index].Invalidate;
end;

procedure TIdeShell.DebugTest(const AOnly: string);
begin
  if DebugRunning then
    Exit;
  var Folder := TestProjectFolder;
  if Folder = '' then
  begin
    Log(SRes(@STestsNoProject));
    Exit;
  end;
  SaveAll;
  var TestProgram: string;
  if not BuildTestProgram(Folder, TestProgram, True) then
    Exit;
  var Args: TArray<string> := ['run', TestProgram];
  if AOnly <> '' then
    Args := Args + ['--only=' + AOnly];
  StartDebugger(Args, TestProgram);
end;

procedure TIdeShell.FillTestTree;
begin
  TestTree.RootNodes.Clear;
  var Units := TStringList.Create;
  try
    for var Test in TestsFound do
    begin
      var Parts := Test.Split(['|']);
      if Length(Parts) <> 3 then
        Continue;
      var UnitIndex := Units.IndexOf(Parts[0]);
      var UnitNode: TTreeNode;
      if UnitIndex >= 0 then
        UnitNode := TTreeNode(Units.Objects[UnitIndex])
      else
      begin
        UnitNode := TTreeNode(TestTree.RootNodes.Add);
        UnitNode.Text := Parts[0];
        UnitNode.Expanded := True;
        Units.AddObject(Parts[0], UnitNode);
      end;
      var ClassNode: TTreeNode := nil;
      for var Index := 0 to UnitNode.Children.Count - 1 do
        if UnitNode.Children[Index].Hint = Parts[1] then
          ClassNode := UnitNode.Children[Index];
      if ClassNode = nil then
      begin
        ClassNode := UnitNode.AddChild(Parts[1]);
        ClassNode.Hint := Parts[1];
        ClassNode.Expanded := True;
      end;
      var MethodNode := ClassNode.AddChild(Parts[2]);
      MethodNode.Hint := Parts[1] + '.' + Parts[2];
      { its last result: passed (ms), or what failed }
      var Result_ := TestResults.Values[MethodNode.Hint];
      if Result_ <> '' then
      begin
        var Fields := Result_.Split(['|'], 3);
        var Status := Fields[0];
        var Said := if Status = 'pass' then SRes(@STestPassed) else if Status = 'fail' then SRes(@STestFailed)
          else if Status = 'error' then SRes(@STestError) else SRes(@STestIgnored);
        Said := Said + ' (' + Fields[1] + ' ms)';
        if (Length(Fields) > 2) and (Fields[2] <> '') then
          Said := Said + ' ' + Fields[2];
        MethodNode.SubText := Said;
        if (Status = 'fail') or (Status = 'error') then
        begin
          ClassNode.Bold := True;
          UnitNode.Bold := True;
        end;
      end;
    end;
  finally
    Units.Free;
  end;
  TestTree.BuildFlatList;
  TestTree.Invalidate;
end;

function TIdeShell.FailedTestNames: string;
begin
  Result := '';
  for var Index := 0 to TestResults.Count - 1 do
    if TestResults.ValueFromIndex[Index].StartsWith('fail|') or TestResults.ValueFromIndex[Index].StartsWith('error|') then
      Result := Result + (if Result = '' then '' else ',') + TestResults.Names[Index];
end;

function TIdeShell.TestAtCaret(AEditor: TSCCodeEditor): string;
begin
  Result := '';
  if AEditor = nil then
    Exit;
  { the routine the caret is in: the nearest "procedure TClass.Method" above it }
  var Heading := TRegExpr.Create('^\s*(class\s+)?procedure\s+(\w+)\.(\w+)');
  try
    Heading.ModifierI := True;
    for var Line := Min(AEditor.TextPosition.Line, AEditor.Lines.Count - 1) downto 0 do
      if Heading.Exec(AEditor.Lines[Line]) then
      begin
        var ClassName_ := Heading.&Match[2];
        var Method := Heading.&Match[3];
        for var Test in TestsFound do
        begin
          var Parts := Test.Split(['|']);
          if (Length(Parts) = 3) and SameText(Parts[1], ClassName_) then
          begin
            if SameText(Parts[2], Method) then
              Exit(Parts[1] + '.' + Parts[2]);
            Result := Parts[1];
          end;
        end;
        Exit;
      end;
  finally
    Heading.Free;
  end;
end;

function TIdeShell.SelectedTestNames: string;
begin
  Result := '';
  var Node := TestTree.SelectedNode;
  if Node = nil then
    Exit;
  { a test or a class by its hint; a unit: its classes }
  if Node.Hint <> '' then
    Exit(Node.Hint);
  for var Index := 0 to Node.Children.Count - 1 do
    Result := Result + (if Result = '' then '' else ',') + Node.Children[Index].Hint;
end;

{ a test's method (or a class's declaration) in its unit }
procedure TIdeShell.OpenTest(ANode: TTreeNode);
begin
  if (ANode = nil) or (ANode.Hint = '') then
    Exit;
  var UnitNode := ANode;
  while Assigned(UnitNode.Parent) do
    UnitNode := UnitNode.Parent;
  var Folder := TestProjectFolder;
  if Folder = '' then
    Exit;
  var Files := SearchFiles(UnitNode.Text + '.pas', Folder);
  if Length(Files) = 0 then
    Exit;
  var Editor := OpenFile(Files[0]);
  if Editor = nil then
    Exit;
  var Outline := Outlines.Outline(Files[0], Editor.Text);
  var Line := 0;
  for var Index := 0 to Outline.Root.Count - 1 do
    if (Outline.Root[Index].Kind = okRoutine) and SameText(Outline.Root[Index].Name, ANode.Hint) then
      Line := Outline.Root[Index].Line;
  if Line = 0 then
    for var TypeNode in Outline.Types do
      if SameText(TypeNode.Name, ANode.Hint) then
        Line := TypeNode.Line;
  if Line > 0 then
  begin
    Editor.TextPosition := GetPosition(1, Line - 1);
    Editor.SetFocus;
  end;
end;

procedure TIdeShell.RefreshDataExplorer;
begin
  DataTree.RootNodes.Clear;
  for var Source in ProjectDataSources do
  begin
    var Node := TTreeNode(DataTree.RootNodes.Add);
    Node.Text := ChangeFileExt(ExtractFileName(Source.FileName), '') + '.' + Source.Name;
    Node.Hint := Source.Url;
    var UrlNode := Node.AddChild(Source.Url);
    UrlNode.Hint := Source.Url;
    { field:title:width[:ro] }
    for var Column in Source.Columns.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    begin
      var Parts := Trim(Column).Split([':']);
      if Length(Parts) = 0 then
        Continue;
      var ColumnNode := Node.AddChild(Parts[0] + (if Length(Parts) > 1 then '  ' + Parts[1] else ''));
      ColumnNode.Hint := Source.Url;
    end;
  end;
end;

procedure TIdeShell.ShowDataRows(const AUrl: string);
begin
  if AUrl = '' then
    Exit;
  DataRows.Text := 'GET ' + AUrl;
  var Shell := Self;
  TThread.CreateAnonymousThread(procedure
    begin
      var Shown := '';
      try
        var Client := TSCHttpClient.New;
        Client.SetTimeouts(5000, 10000, 30000);
        var Response := Client.NewRequest.Method(hmGet).Url(AUrl).Send;
        Shown := Format('HTTP %d', [Response.StatusCode]) + sLineBreak;
        var Parsed := TJsonBaseObject.Parse(Response.Body);
        if Assigned(Parsed) then
          try
            Shown := Shown + Parsed.ToJSON(False);
          finally
            Parsed.Free;
          end
        else
          Shown := Shown + Response.Body;
      except
        on E: Exception do
          Shown := E.Message;
      end;
      UI.Forms.Queue(procedure
        begin
          Shell.DataRows.Text := Shown;
        end);
    end).Start;
end;

function TIdeShell.ShowHelp: Boolean;
begin
  Result := False;
  var Editor := ActiveEditor;
  if Assigned(Editor) then
  begin
    var Tip := DeclarationTip(Editor, Editor.TextPosition);
    if Tip <> '' then
    begin
      { the tip's first line is the declaration, its last where it is; the comment between }
      var Parts := Tip.Split([sLineBreak]);
      var Markdown := '```pascal' + sLineBreak + Parts[0] + sLineBreak + '```' + sLineBreak + sLineBreak;
      for var Index := 1 to High(Parts) - 1 do
        Markdown := Markdown + Parts[Index] + sLineBreak;
      Markdown := Markdown + sLineBreak + '*' + Parts[High(Parts)] + '*' + sLineBreak;
      ShowBottomPanel('help');
      if HelpView = nil then
      begin
        HelpView := TMarkdownViewer.Create(HelpHost);
        HelpView.Parent := HelpHost;
        HelpView.Align := alClient;
      end;
      HelpView.Markdown := Markdown;
      Exit(True);
    end;
  end;
  { the platform's documents: from the IDE's folder up }
  var Root := ExtractFilePath(ParamStr(0));
  while (Length(Root) > 3) and not DirectoryExists(Root + 'docs') do
    Root := ExtractFilePath(ExcludeTrailingPathDelimiter(Root));
  if not DirectoryExists(Root + 'docs') then
    Exit;
  var Documents := TDirectory.GetFiles(Root + 'docs', '*.md');
  var Names: TArray<string> := nil;
  for var Document in Documents do
    Names := Names + [ExtractFileName(Document)];
  var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdHelpContents)), Names);
  if (Chosen >= 0) and (Chosen <= High(Documents)) then
  begin
    OpenFile(Documents[Chosen]);
    Result := True;
  end;
end;

function TIdeShell.CloneRepository(const AUrl, AParent: string; out AFolder: string): string;
begin
  { https://host/owner/name.git, git@host:owner/name, a local path: its last part without .git }
  var Name := AUrl.TrimRight(['/', '\']);
  var Cut := Name.LastIndexOfAny(['/', '\', ':']);
  if Cut >= 0 then
    Name := Copy(Name, Cut + 2, MaxInt);
  if Name.EndsWith('.git', True) then
    Name := Copy(Name, 1, Length(Name) - 4);
  if Name = '' then
    Name := 'repository';
  AFolder := IncludeTrailingPathDelimiter(AParent) + Name;
  var Output := '';
  var ExitStatus := 0;
  if (RunCommandInDir(AParent, 'git', ['clone', '--', AUrl, AFolder], Output, ExitStatus, [poNoConsole, poStderrToOutPut]) = 0) and
    (ExitStatus = 0) then
    Result := ''
  else
    Result := if Trim(Output) = '' then 'git clone ' + AUrl else Trim(Output);
end;

procedure TIdeShell.DebugAttach;
begin
  if DebugRunning then
    Exit;
  var Programs := RunningPrograms;
  var Names: TArray<string> := nil;
  for var Running in Programs do
    Names := Names + [Format('%s (%d)  %s', [ExtractFileName(Running.FileName), Running.Id, ExtractFilePath(Running.FileName)])];
  var Chosen := ChooseFrom(PlainCaption(SRes(@SCmdRunAttach)), Names);
  if (Chosen < 0) or (Chosen > High(Programs)) then
    Exit;
  StartDebugger(['attach', IntToStr(Programs[Chosen].Id)], Programs[Chosen].FileName);
end;

procedure TIdeShell.DebugStep(AInto: Boolean);
begin
  if not DebugRunning then
  begin
    DebugRun;
    Exit;
  end;
  if DebugPaused then
  begin
    DebugPaused := False;
    DebugSend(if AInto then '{"cmd":"step"}' else '{"cmd":"next"}');
  end;
end;

procedure TIdeShell.DebugStop;
begin
  if DebugRunning then
    DebugSend('{"cmd":"stop"}');
end;

procedure TIdeShell.DebugTick(Sender: TObject);
begin
  var Lines: TArray<string> := nil;
  var List := DebugEvents.LockList;
  try
    for var Index := 0 to List.Count - 1 do
    begin
      Lines := Lines + [PString(List[Index])^];
      Dispose(PString(List[Index]));
    end;
    List.Clear;
  finally
    DebugEvents.UnlockList;
  end;
  for var Line in Lines do
    try
      DebugEvent(Line);
    except
      on E: Exception do
      begin
        LastDebugError := E.ClassName + ': ' + E.Message + ' (' + Copy(Line, 1, 80) + ')';
        Log(LastDebugError);
      end;
    end;
end;

{ below, with the debugger's trees }

{ does the debugger stop at this exception (Tools > Options > Debugger): not a language exception's (no class) -
  always; a language exception's - when they are notified of and its class is not one to ignore }
function ExceptionStops(const AOptions: TIdeOptions; const AClass: string): Boolean;
begin
  if Trim(AClass) = '' then
    Exit(True);
  if not AOptions.NotifyExceptions then
    Exit(False);
  for var Ignored in AOptions.IgnoredExceptions.Split([';', ',', ' ', #13, #10], TStringSplitOptions.ExcludeEmpty) do
    if SameText(Trim(Ignored), Trim(AClass)) then
      Exit(False);
  Result := True;
end;

procedure TIdeShell.DebugEvent(const ALine: string);
begin
  var Event := ParseJsonObject(ALine);
  if Event = nil then
    Exit;
  try
    var Kind := Event.S['event'];
    { the event log: its time and what it said (stack and value answers are the panels') }
    { the kind's messages (Options > Event Log): breakpoints, the process, threads, modules, the output }
    var Category := if (Kind = 'breakpoint') or (Kind = 'stopped') or (Kind = 'where') or (Kind = 'log') then 'breakpoints'
      else if (Kind = 'started') or (Kind = 'ready') or (Kind = 'exited') or (Kind = 'error') or (Kind = 'exception') or (Kind = 'process') then 'process'
      else if Kind = 'thread' then 'thread' else if Kind = 'module' then 'module' else if Kind = 'output' then 'output' else '';
    var Logged := (Category = '') or (Pos(',' + Category + ',', ',' + Options.HiddenEvents + ',') = 0);
    if Assigned(EventLog) and Logged and (Kind <> 'stack') and (Kind <> 'value') and (Kind <> 'locals') then
    begin
      var Said := Kind;
      if Event.Contains('reason') then
        Said := Said + ' ' + Event.S['reason'];
      if Event.Contains('file') and (Event.S['file'] <> '') then
        Said := Said + Format(' %s(%d)', [ExtractFileName(Event.S['file']), Event.I['line']]);
      if Event.Contains('code') then
        Said := Said + ' ' + Event.S['code'];
      if Event.Contains('text') then
        Said := Said + ' ' + Trim(Event.S['text']);
      { a child process: its id, what happened, its program }
      if Kind = 'process' then
        Said := Said + Format(' %d %s %s', [Event.I['id'], Event.S['state'], ExtractFileName(Event.S['path'])]).TrimRight;
      if Event.Contains('value') and (Kind = 'log') then
        Said := Said + ' ' + Event.S['value'];
      EventLog.Items.Add(FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + Said);
      { its length: the oldest go }
      if Options.EventLength > 0 then
        while EventLog.Items.Count > Options.EventLength do
          EventLog.Items.Delete(0);
    end;
    if Kind = 'ready' then
    begin
      { the breakpoints, then on }
      for var Key in DebugBreakpoints do
        if BreakpointEnabled(Key) then
          DebugSend(BreakpointCommand(Key));
      for var Module in ModuleBreakpoints do
        DebugSend('{"cmd":"modulebreak","name":' + JsonQuote(Module) + '}');
      if PendingRunTo <> '' then
        DebugSend(PendingRunTo)
      else
        DebugSend('{"cmd":"continue"}');
      PendingRunTo := '';
    end
    else if (Kind = 'stopped') and (Event.S['reason'] = 'exception') and not ExceptionStops(Options, LastExceptionClass) then
    begin
      { an exception not to stop at (its class ignored, or language exceptions not notified): on to the program }
      Log(SRes(@SDebugExceptionIgnored, [LastExceptionClass]));
      DebugSend('{"cmd":"continue"}');
    end
    else if Kind = 'current' then
      MarkCurrentThread(Event.I['thread'])
    else if Kind = 'stopped' then
    begin
      DebugFrame := 0;
      if Event.Contains('thread') then
        MarkCurrentThread(Event.I['thread']);
      DebugPaused := True;
      if Event.S['reason'] = 'exception' then
        Log(SRes(@SDebugStoppedException))
      else if Event.S['reason'] = 'pause' then
        Log(SRes(@SDebugPaused));
      ExecutionLine := Event.I['line'];
      ExecutionFile := Event.S['file'];
      { the unit: the project's file of that name (the line table may hold another path) }
      var Found := ExecutionFile;
      for var Candidate in SearchFiles('*.pas;*.dpr', FFolder) do
        if SameText(ExtractFileName(Candidate), ExtractFileName(ExecutionFile)) then
          Found := Candidate;
      ExecutionFile := Found;
      if FileExists(Found) and (ExecutionLine > 0) then
      begin
        var Editor := OpenFile(Found);
        if Assigned(Editor) then
        begin
          Editor.TextPosition := GetPosition(1, ExecutionLine - 1);
          Editor.Invalidate;
        end;
      end;
      DebugSend('{"cmd":"stack"}');
      DebugSend('{"cmd":"locals"}');
      DebugSend('{"cmd":"cpu"}');
      RefreshWatches;
      Log(SRes(@SDebugStopped, [ExtractFileName(Found), ExecutionLine]));
    end
    else if Kind = 'cpu' then
      FillCpu(Event)
    else if Kind = 'stack' then
    begin
      CallStack.Items.Clear;
      CallStackPlaces := nil;
      var Frames := Event.A['frames'];
      for var Index := 0 to Frames.Count - 1 do
      begin
        var Frame := Frames.O[Index];
        var Place: TCodePlace;
        Place.FileName := Frame.S['file'];
        Place.Line := Frame.I['line'];
        Place.Column := 1;
        for var Candidate in SearchFiles('*.pas;*.dpr', FFolder) do
          if SameText(ExtractFileName(Candidate), ExtractFileName(Place.FileName)) then
            Place.FileName := Candidate;
        CallStackPlaces := CallStackPlaces + [Place];
        var Shown := if Frame.S['routine'] <> '' then Frame.S['routine']
          else if Frame.S['module'] <> '' then Frame.S['module'] + '+' + Frame.S['offset'] else Frame.S['address'];
        { the arguments' values (Delphi's Unit1.TForm1.Button1Click($2D51E80)) }
        if Frame.Contains('arguments') and (Frame.A['arguments'].Count > 0) then
        begin
          var Values: TArray<string> := nil;
          for var ArgumentIndex := 0 to Frame.A['arguments'].Count - 1 do
            Values := Values + [Frame.A['arguments'].O[ArgumentIndex].S['value']];
          Shown := Shown + '(' + string.Join(', ', Values) + ')';
        end;
        if Frame.B['known'] then
          Shown := Shown + Format('  %s(%d)', [ExtractFileName(Place.FileName), Place.Line]);
        CallStack.Items.Add(Shown);
      end;
      { stopped where the project has no source (an exception in the RTL, a pause): its first frame in the project }
      if DebugPaused and not FileExists(ExecutionFile) then
        for var Place in CallStackPlaces do
          if FileExists(Place.FileName) and SameText(Copy(Place.FileName, 1, Length(FFolder)), FFolder) and (Place.Line > 0) then
          begin
            ExecutionFile := Place.FileName;
            ExecutionLine := Place.Line;
            var Editor := OpenFile(Place.FileName);
            if Assigned(Editor) then
            begin
              Editor.TextPosition := GetPosition(1, Place.Line - 1);
              Editor.Invalidate;
            end;
            Break;
          end;
      ShowBottomPanel('callstack');
    end
    else if Kind = 'locals' then
    begin
      { the ones opened before open again (the same routine, the next stop) }
      var Opened := TStringList.Create;
      try
        KeepOpened(LocalVariables.RootNodes, Opened);
        LocalVariables.RootNodes.Clear;
        var Variables := Event.A['variables'];
        for var Index := 0 to Variables.Count - 1 do
        begin
          var Variable := Variables.O[Index];
          SetDebugNodeValue(TTreeNode(LocalVariables.RootNodes.Add), Variable.S['name'], Variable.S['name'], Variable.S['value'],
            Variable.Contains('expandable') and Variable.B['expandable'], Variable.S['type']);
        end;
        OpenAgain(LocalVariables.RootNodes, Opened);
      finally
        Opened.Free;
      end;
      LocalVariables.Invalidate;
    end
    else if Kind = 'members' then
      DebugValues.Add(Event.S['id'] + '=' + ALine)
    else if Kind = 'value' then
    begin
      var Id := Event.S['id'];
      var Text := if Event.B['ok'] then Event.S['value'] else Event.S['error'];
      if Id.StartsWith('watch:') then
      begin
        var Index := StrToIntDef(Copy(Id, 7, MaxInt), -1);
        var Row := -1;
        for var RowIndex := 0 to High(WatchRows) do
          if WatchRows[RowIndex] = Index then
            Row := RowIndex;
        if (Index >= 0) and (Index < WatchExpressions.Count) and (Row >= 0) and (Row < Watches.RootNodes.Count) and
          (DisabledWatches.IndexOf(WatchExpressions[Index]) < 0) then
        begin
          var Node := Watches.RootNodes[Row];
          SetDebugNodeValue(Node, WatchExpressions[Index], WatchExpressions[Index], Text,
            Event.B['ok'] and Event.Contains('expandable') and Event.B['expandable'], if Event.B['ok'] then Event.S['type'] else '');
          { an opened watch: its members again (they may have changed) }
          if Node.Expanded then
            LoadDebugMembers(Node, True);
          Watches.Invalidate;
        end;
      end
      else
        { the value tip's and Evaluate's: through the visualizers too }
        DebugValues.Add(Id + '=' + (if Event.B['ok'] then VisualizedValue(Event.S['type'], Text) else Text));
    end
    else if Kind = 'thread' then
    begin
      var Line := Event.S['id'];
      var At := -1;
      for var Index := 0 to ThreadList.Items.Count - 1 do
        if ThreadLineId(ThreadList.Items[Index].Caption) = Line then
          At := Index;
      if Event.S['state'] = 'exited' then
      begin
        if At >= 0 then
          ThreadList.Items.Delete(At);
        ThreadNames.Values[Line] := '';
      end
      else if At < 0 then
        ThreadList.Items.Add(ThreadLine(Line, False));
    end
    else if Kind = 'threadname' then
    begin
      { its name in its line (the current mark kept) }
      var Named := Event.S['id'];
      ThreadNames.Values[Named] := Event.S['name'];
      for var Index := 0 to ThreadList.Items.Count - 1 do
        if ThreadLineId(ThreadList.Items[Index].Caption) = Named then
          ThreadList.Items[Index].Caption := ThreadLine(Named, ThreadList.Items[Index].Caption.EndsWith('*'));
      ThreadList.Invalidate;
    end
    else if Kind = 'watch' then
    begin
      if Event.Contains('error') then
        Log(Event.S['expr'] + ': ' + Event.S['error']);
    end
    else if Kind = 'module' then
      ModuleList.Items.Add(Event.S['base'] + '   ' + Event.S['path'])
    else if Kind = 'ready' then
    begin
      { a new run: the lists start empty (its main thread and image come before) }
    end
    else if Kind = 'output' then
      Log(TrimRight(Event.S['text']))
    else if Kind = 'exception' then
    begin
      LastExceptionClass := Event.S['class'];
      LastExceptionMessage := Event.S['message'];
      if LastExceptionClass <> '' then
        Log(SRes(@SDebugLanguageException, [LastExceptionClass, LastExceptionMessage]))
      else
        Log(SRes(@SDebugException, [Event.S['code'], Event.S['address']]));
    end
    else if Kind = 'error' then
      Log(Event.S['message'])
    else if Kind = 'profile' then
    begin
      ProfileEvents.Add(ALine);
      if Event.S['kind'] = 'total' then
        ShowProfile;
    end
    else if Kind = 'exited' then
    begin
      DebugPaused := False;
      ExecutionFile := '';
      CallStack.Items.Clear;
      LocalVariables.RootNodes.Clear;
      LocalVariables.Invalidate;
      RefreshWatches;
      Log(SRes(@SLogRunEnded, [ExtractFileName(LastOutput), Event.I['code']]));
      for var Index := 0 to Tabs.PageCount - 1 do
        Tabs.Pages[Index].Invalidate;
      ShowLeaks;
    end;
  finally
    Event.Free;
  end;
end;

procedure TIdeShell.EditorLineColors(const ASender: TObject; const ALine: Integer; var AUseColors: Boolean; var AForeground: System.UITypes.TColor;
  var ABackground: System.UITypes.TColor);
begin
  { the editor's file }
  var FileName := '';
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] = ASender) then
      FileName := Tabs.Pages[Index].Hint;
  if FileName = '' then
    Exit;
  { a diff: added lines green, removed red, hunk heads blue }
  if SameText(ExtractFileExt(FileName), '.diff') and (ASender is TSCCodeEditor) and (ALine < TSCCodeEditor(ASender).Lines.Count) then
  begin
    var Text := TSCCodeEditor(ASender).Lines[ALine];
    if Text.StartsWith('+') and not Text.StartsWith('+++') then
    begin
      AUseColors := True;
      AForeground := System.UITypes.TColor($1E5E1E);
      ABackground := System.UITypes.TColor($E6F6E6);
    end
    else if Text.StartsWith('-') and not Text.StartsWith('---') then
    begin
      AUseColors := True;
      AForeground := System.UITypes.TColor($1E1E8C);
      ABackground := System.UITypes.TColor($E6E6FA);
    end
    else if Text.StartsWith('@@') then
    begin
      AUseColors := True;
      AForeground := System.UITypes.TColor($A05000);
      ABackground := System.UITypes.TColor($FFFFFF);
    end;
    Exit;
  end;
  { the line it stopped on: blue; a breakpoint's: red (Delphi's) }
  if DebugPaused and (ALine + 1 = ExecutionLine) and SameText(FileName, ExecutionFile) then
  begin
    AUseColors := True;
    AForeground := System.UITypes.TColor($FFFFFF);
    ABackground := System.UITypes.TColor($B0582A);
  end
  else if HasBreakpoint(FileName, ALine + 1) then
  begin
    AUseColors := True;
    AForeground := System.UITypes.TColor($FFFFFF);
    { switched off: grey }
    if BreakpointEnabled(LowerCase(FileName) + '|' + IntToStr(ALine + 1)) then
      ABackground := System.UITypes.TColor($3030C8)
    else
      ABackground := System.UITypes.TColor($909090);
  end
  { the last coverage run: the lines that ran green, the ones that did not red }
  else if CoverageLines.Count > 0 then
  begin
    var Key := LowerCase(FileName) + '|' + IntToStr(ALine + 1);
    if CoverageLines.IndexOf(Key + ':h') >= 0 then
    begin
      AUseColors := True;
      ABackground := System.UITypes.TColor($DCF2DC);
    end
    else if CoverageLines.IndexOf(Key + ':m') >= 0 then
    begin
      AUseColors := True;
      ABackground := System.UITypes.TColor($DCDCF8);
    end;
  end;
end;

function TIdeShell.DebugEvaluate(const AExpression: string): string;
begin
  Result := '';
  if not DebugRunning or not DebugPaused or (Trim(AExpression) = '') then
    Exit;
  Inc(DebugSerial);
  var Id := 'eval:' + IntToStr(DebugSerial);
  Result := DebugAnswer('{"cmd":"eval","expr":' + JsonQuote(AExpression) + ',"frame":' + IntToStr(DebugFrame) + ',"id":"' + Id + '"}', Id);
end;

function TIdeShell.DebugAssign(const AExpression, AValue: string): string;
begin
  Result := '';
  if not DebugRunning or not DebugPaused or (Trim(AExpression) = '') then
    Exit;
  Inc(DebugSerial);
  var Id := 'eval:' + IntToStr(DebugSerial);
  Result := DebugAnswer('{"cmd":"set","expr":' + JsonQuote(Trim(AExpression)) + ',"value":' + JsonQuote(Trim(AValue)) + ',"frame":' + IntToStr(DebugFrame) + ',"id":"' + Id + '"}', Id);
  DebugSend('{"cmd":"locals","frame":' + IntToStr(DebugFrame) + '}');
  RefreshWatches;
end;

{ a command whose answer is a "value" event with this id, waited for up to a second }
function TIdeShell.DebugAnswer(const ACommand, AId: string): string;
begin
  Result := '';
  var Id := AId;
  DebugSend(ACommand);
  var Until_ := GetTickCount64 + 1000;
  while (DebugValues.IndexOfName(Id) < 0) and DebugRunning and (GetTickCount64 < Until_) do
  begin
    Sleep(5);
    DebugTick(nil);
  end;
  var Answer := DebugValues.IndexOfName(Id);
  if Answer >= 0 then
  begin
    Result := DebugValues.ValueFromIndex[Answer];
    DebugValues.Delete(Answer);
  end;
end;

function TIdeShell.CurrentWatchGroup: string;
begin
  Result := if (WatchTabs.TabIndex > 0) and (WatchTabs.TabIndex < WatchTabs.Items.Count) then
    WatchTabs.Items[WatchTabs.TabIndex].Caption else '';
end;

procedure TIdeShell.WatchTabChange(Sender: TObject; ANewIndex: Integer; var AAllow: Boolean);
begin
  { the rows rebuilt once the tab is chosen }
  UI.Forms.Queue(procedure begin RefreshWatches; end);
end;

procedure TIdeShell.MoveWatchToGroup(const AExpression, AGroup: string);
begin
  if WatchExpressions.IndexOf(AExpression) < 0 then
    Exit;
  WatchGroups.Values[AExpression] := Trim(AGroup);
  RefreshWatches;
end;

procedure TIdeShell.RefreshWatches;
begin
  { the groups' tabs: the first, then each group named (the chosen one kept) }
  var Chosen := CurrentWatchGroup;
  var Names: TArray<string> := [SRes(@SWatchGroupDefault)];
  for var Expression in WatchExpressions do
  begin
    var Group := WatchGroups.Values[Expression];
    if (Group <> '') and not IsListed(Group, Names) then
      Names := Names + [Group];
  end;
  var SameTabs := WatchTabs.Items.Count = Length(Names);
  if SameTabs then
    for var Index := 0 to High(Names) do
      SameTabs := SameTabs and (WatchTabs.Items[Index].Caption = Names[Index]);
  if not SameTabs then
  begin
    WatchTabs.Items.Clear;
    for var Name in Names do
      WatchTabs.Items.Add(Name);
    var Back := 0;
    for var Index := 1 to High(Names) do
      if SameText(Names[Index], Chosen) then
        Back := Index;
    WatchTabs.TabIndex := Back;
  end;
  Chosen := CurrentWatchGroup;
  WatchRows := nil;
  for var Index := 0 to WatchExpressions.Count - 1 do
    if SameText(WatchGroups.Values[WatchExpressions[Index]], Chosen) then
      WatchRows := WatchRows + [Index];
  for var Row := 0 to High(WatchRows) do
  begin
    var Index := WatchRows[Row];
    var Node := if Row < Watches.RootNodes.Count then Watches.RootNodes[Row] else TTreeNode(Watches.RootNodes.Add);
    { a new expression in this place: its old members go }
    if Node.Hint <> WatchExpressions[Index] then
    begin
      Node.Children.Clear;
      Node.Expanded := False;
    end;
    Node.Text := WatchExpressions[Index];
    Node.Hint := WatchExpressions[Index];
    if DisabledWatches.IndexOf(WatchExpressions[Index]) >= 0 then
    begin
      Node.Text := WatchExpressions[Index] + ' = ' + SRes(@SWatchDisabled);
      Node.Children.Clear;
    end
    else if DebugPaused then
      DebugSend('{"cmd":"eval","expr":' + JsonQuote(WatchExpressions[Index]) + ',"frame":' + IntToStr(DebugFrame) +
        ',"id":"watch:' + IntToStr(Index) + '"}')
    else
      Node.Children.Clear;
  end;
  while Watches.RootNodes.Count > Length(WatchRows) do
    Watches.RootNodes.Delete(Watches.RootNodes.Count - 1);
  { the groups of watches no longer listed }
  for var Index := WatchGroups.Count - 1 downto 0 do
    if WatchExpressions.IndexOf(WatchGroups.Names[Index]) < 0 then
      WatchGroups.Delete(Index);
  { the switched-off ones still listed }
  for var Index := DisabledWatches.Count - 1 downto 0 do
    if WatchExpressions.IndexOf(DisabledWatches[Index]) < 0 then
      DisabledWatches.Delete(Index);
  Watches.Invalidate;
  SaveProjectDesktop;
end;

function TIdeShell.WatchIndexOf(ANode: TTreeNode): Integer;
begin
  Result := -1;
  if ANode = nil then
    Exit;
  while Assigned(ANode.Parent) do
    ANode := ANode.Parent;
  for var Index := 0 to Watches.RootNodes.Count - 1 do
    if (Watches.RootNodes[Index] = ANode) and (Index <= High(WatchRows)) then
      Exit(WatchRows[Index]);
end;

procedure TIdeShell.WatchNodeDblClick(ANode: TTreeNode);
begin
  { a watch itself (not one of its members): its expression }
  if Assigned(ANode) and (ANode.Parent = nil) then
    WatchDblClick(Watches, WatchIndexOf(ANode));
end;

{ the placeholder child: a node that has members shows its expander before they are read }
const
  DebugPlaceholder = '...';

{ the debugger's visualizers: a value as its type reads best - a TDateTime, TDate or TTime as a date and time (Windows'
  formats, the number after it), a TColor by its name or as $00BBGGRR; others as they are }
function VisualizedValue(const AType, AValue: string): string;
const
  ColorNames: array[0..21] of record Value: Int64; Name: string; end = (
    (Value: $000000; Name: 'clBlack'), (Value: $000080; Name: 'clMaroon'), (Value: $008000; Name: 'clGreen'),
    (Value: $008080; Name: 'clOlive'), (Value: $800000; Name: 'clNavy'), (Value: $800080; Name: 'clPurple'),
    (Value: $808000; Name: 'clTeal'), (Value: $808080; Name: 'clGray'), (Value: $C0C0C0; Name: 'clSilver'),
    (Value: $0000FF; Name: 'clRed'), (Value: $00FF00; Name: 'clLime'), (Value: $00FFFF; Name: 'clYellow'),
    (Value: $FF0000; Name: 'clBlue'), (Value: $FF00FF; Name: 'clFuchsia'), (Value: $FFFF00; Name: 'clAqua'),
    (Value: $FFFFFF; Name: 'clWhite'), (Value: $1FFFFFFF; Name: 'clNone'), (Value: $20000000; Name: 'clDefault'),
    (Value: $FF00000F; Name: 'clBtnFace'), (Value: $FF000005; Name: 'clWindow'), (Value: $FF000008; Name: 'clWindowText'),
    (Value: $FF00000D; Name: 'clHighlight'));
begin
  Result := AValue;
  var Kind := LowerCase(Trim(AType));
  if (Kind = 'tdatetime') or (Kind = 'tdate') or (Kind = 'ttime') then
  begin
    var Invariant := TFormatSettings.Invariant;
    var Number: Double;
    if not TryStrToFloat(Trim(AValue), Number, Invariant) then
      Exit;
    var Shown := if Kind = 'tdate' then DateToStr(Number) else if Kind = 'ttime' then TimeToStr(Number) else DateTimeToStr(Number);
    Result := Shown + ' (' + AValue + ')';
  end
  else if Kind = 'tcolor' then
  begin
    var Number: Int64;
    if not TryStrToInt64(Trim(AValue), Number) then
      Exit;
    { a negative Integer: the system colours' $FF0000xx }
    if Number < 0 then
      Number := Number and $FFFFFFFF;
    for var Named in ColorNames do
      if Named.Value = Number then
        Exit(Named.Name);
    Result := '$' + IntToHex(Number, 8);
  end;
end;

procedure TIdeShell.SetDebugNodeValue(ANode: TTreeNode; const AName, AExpression, AValue: string; AExpandable: Boolean;
  const AType: string);
begin
  ANode.Text := AName + ' = ' + VisualizedValue(AType, AValue);
  ANode.Hint := AExpression;
  if not AExpandable then
    ANode.Children.Clear
  else if ANode.Children.Count = 0 then
    ANode.AddChild(DebugPlaceholder);
end;

function TIdeShell.DebugMembers(const AExpression: string): TJsonObject;
begin
  Result := nil;
  if not DebugRunning or not DebugPaused or (Trim(AExpression) = '') then
    Exit;
  Inc(DebugSerial);
  var Id := 'members:' + IntToStr(DebugSerial);
  var Answer := DebugAnswer('{"cmd":"members","expr":' + JsonQuote(AExpression) + ',"frame":' + IntToStr(DebugFrame) + ',"id":"' + Id + '"}', Id);
  var Doc := ParseJsonObject(Answer);
  if Doc = nil then
    Exit;
  if Doc.B['ok'] and Doc.Contains('items') then
    Result := Doc
  else
    Doc.Free;
end;

{ a value shown as a string list (lumidbg's visualizer: TStringList(Count: ...)) }
function IsStringListValue(const AText: string): Boolean;
begin
  Result := AText.Contains('StringList(Count: ') or AText.Contains('Strings(Count: ');
end;

{ a string list's strings from lumidbg's members (its [0], [1], ... first, quoted): their text }
function VisualizedStrings(const AMembersJson: string): TArray<string>;
begin
  Result := nil;
  var Doc := ParseJsonObject(AMembersJson);
  if Doc = nil then
    Exit;
  try
    var Items := Doc.A['items'];
    for var Index := 0 to Items.Count - 1 do
    begin
      var Item := Items.O[Index];
      if not Item.S['name'].StartsWith('[') or not SameText(Item.S['type'], 'string') then
        Break;
      var Value := Item.S['value'];
      if (Length(Value) >= 2) and Value.StartsWith('''') and Value.EndsWith('''') then
        Value := Copy(Value, 2, Length(Value) - 2).Replace('''''', '''');
      Result := Result + [Value];
    end;
  finally
    Doc.Free;
  end;
end;

function TIdeShell.DebugStrings(const AExpression: string; out AStrings: TArray<string>): Boolean;
begin
  AStrings := nil;
  var Members := DebugMembers(AExpression);
  Result := Members <> nil;
  if not Result then
    Exit;
  try
    AStrings := VisualizedStrings(Members.ToJSON(False));
  finally
    Members.Free;
  end;
end;

procedure TIdeShell.ShowStringsVisualizer(const AExpression: string);
begin
  var Strings: TArray<string>;
  if not DebugStrings(AExpression, Strings) then
    Exit;
  var Dialog := ModalDialog(PlainCaption(SRes(@SStringsVisualizer)).Replace('...', '') + ': ' + AExpression, 520, 420);
  try
    Dialog.BorderStyle := bsSizeable;
    var Shown := TMemo.Create(Dialog);
    Shown.Parent := Dialog;
    Shown.Align := alClient;
    Shown.ReadOnly := True;
    Shown.ScrollBars := ssBoth;
    Shown.WordWrap := False;
    Shown.Text := string.Join(sLineBreak, Strings);
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

procedure TIdeShell.LoadDebugMembers(ANode: TTreeNode; AReload: Boolean);
begin
  { read already (no placeholder): only again when asked }
  var Placeholder := (ANode.Children.Count = 1) and (ANode.Children[0].Hint = '') and (ANode.Children[0].Text = DebugPlaceholder);
  if not Placeholder and not AReload then
    Exit;
  var Answer := DebugMembers(ANode.Hint);
  if Answer = nil then
    Exit;
  try
    var Items := Answer.A['items'];
    var Opened := TStringList.Create;
    try
      KeepOpened(ANode.Children, Opened);
      ANode.Children.Clear;
      for var Index := 0 to Items.Count - 1 do
      begin
        var Item := Items.O[Index];
        SetDebugNodeValue(ANode.AddChild(''), Item.S['name'], Item.S['expr'], Item.S['value'], Item.B['expandable'], Item.S['type']);
      end;
      OpenAgain(ANode.Children, Opened);
    finally
      Opened.Free;
    end;
  finally
    Answer.Free;
  end;
end;

procedure TIdeShell.DebugNodeExpand(ANode: TTreeNode);
begin
  LoadDebugMembers(ANode, False);
end;

procedure TIdeShell.KeepOpened(ANodes: TTreeNodes; AOpened: TStringList);
begin
  for var Index := 0 to ANodes.Count - 1 do
    if ANodes[Index].Expanded and (ANodes[Index].Hint <> '') then
    begin
      AOpened.Add(ANodes[Index].Hint);
      KeepOpened(ANodes[Index].Children, AOpened);
    end;
end;

procedure TIdeShell.OpenAgain(ANodes: TTreeNodes; AOpened: TStringList);
begin
  if AOpened.Count = 0 then
    Exit;
  for var Index := 0 to ANodes.Count - 1 do
  begin
    var Node := ANodes[Index];
    if (Node.Hint <> '') and (AOpened.IndexOf(Node.Hint) >= 0) and (Node.Children.Count > 0) then
    begin
      LoadDebugMembers(Node, False);
      Node.Expanded := True;
      OpenAgain(Node.Children, AOpened);
    end;
  end;
end;

procedure TIdeShell.AddWatch(const AExpression: string);
begin
  if Trim(AExpression) = '' then
    Exit;
  WatchExpressions.Add(Trim(AExpression));
  if CurrentWatchGroup <> '' then
    WatchGroups.Values[Trim(AExpression)] := CurrentWatchGroup;
  RefreshWatches;
  ShowBottomPanel('watches');
end;

{ a watch's expression changed (empty: the watch removed) }
procedure TIdeShell.WatchDblClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= WatchExpressions.Count) then
    Exit;
  var Expression := WatchExpressions[AIndex];
  if not SCInputQuery(PlainCaption(SRes(@SCmdRunAddWatch)), SRes(@SPromptExpression), Expression) then
    Exit;
  if Trim(Expression) = '' then
    WatchExpressions.Delete(AIndex)
  else
    WatchExpressions[AIndex] := Trim(Expression);
  RefreshWatches;
end;

{ the debugger's break command for "file|line" (with its condition) }
function TIdeShell.BreakpointCommand(const AKey: string): string;
begin
  var Bar := Pos('|', AKey);
  Result := '{"cmd":"break","file":' + JsonQuote(ExtractFileName(Copy(AKey, 1, Bar - 1))) + ',"line":' + Copy(AKey, Bar + 1, MaxInt);
  var Condition := BreakpointConditions.Values[AKey];
  if Condition <> '' then
    Result := Result + ',"condition":' + JsonQuote(Condition);
  var Extra := BreakpointExtra(AKey);
  try
    if Extra.I['passCount'] > 0 then
      Result := Result + ',"passCount":' + IntToStr(Extra.I['passCount']);
    if Extra.Contains('break') and not Extra.B['break'] then
      Result := Result + ',"break":false';
    if Extra.S['log'] <> '' then
      Result := Result + ',"log":' + JsonQuote(Extra.S['log']);
    if Extra.S['eval'] <> '' then
      Result := Result + ',"eval":' + JsonQuote(Extra.S['eval']);
  finally
    Extra.Free;
  end;
  Result := Result + '}';
end;

function TIdeShell.BreakpointEnabled(const AKey: string): Boolean;
begin
  Result := DisabledBreakpoints.IndexOf(AKey) < 0;
end;

procedure TIdeShell.SetBreakpointEnabled(const AKey: string; AEnabled: Boolean);
begin
  if (DebugBreakpoints.IndexOf(AKey) < 0) or (BreakpointEnabled(AKey) = AEnabled) then
    Exit;
  if AEnabled then
    DisabledBreakpoints.Delete(DisabledBreakpoints.IndexOf(AKey))
  else
    DisabledBreakpoints.Add(AKey);
  if DebugRunning then
  begin
    var Bar := Pos('|', AKey);
    if AEnabled then
      DebugSend(BreakpointCommand(AKey))
    else
      DebugSend('{"cmd":"clear","file":' + JsonQuote(ExtractFileName(Copy(AKey, 1, Bar - 1))) + ',"line":' +
        Copy(AKey, Bar + 1, MaxInt) + '}');
  end;
  RefreshBreakpointList;
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      Tabs.Pages[Index].Controls[0].Invalidate;
end;

procedure TIdeShell.BreakpointCheckClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < DebugBreakpoints.Count) then
    SetBreakpointEnabled(DebugBreakpoints[AIndex], BreakpointList.Items[AIndex].Checked);
end;

procedure TIdeShell.DeleteBreakpoints(const AKeys: TArray<string>);
begin
  for var Key in AKeys do
  begin
    var Index := DebugBreakpoints.IndexOf(Key);
    if Index < 0 then
      Continue;
    DebugBreakpoints.Delete(Index);
    if DisabledBreakpoints.IndexOf(Key) >= 0 then
      DisabledBreakpoints.Delete(DisabledBreakpoints.IndexOf(Key));
    BreakpointConditions.Values[Key] := '';
    BreakpointExtras.Values[Key] := '';
    if DebugRunning then
    begin
      var Bar := Pos('|', Key);
      DebugSend('{"cmd":"clear","file":' + JsonQuote(ExtractFileName(Copy(Key, 1, Bar - 1))) + ',"line":' +
        Copy(Key, Bar + 1, MaxInt) + '}');
    end;
  end;
  RefreshBreakpointList;
  { the gutter marks }
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      Tabs.Pages[Index].Controls[0].Invalidate;
end;

procedure TIdeShell.RefreshBreakpointList;
begin
  { the breakpoints on the editors' scroll bars }
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      RefreshOverviewMarks(TSCCodeEditor(Tabs.Pages[Index].Controls[0]), Tabs.Pages[Index].Hint);
  BreakpointList.Items.BeginUpdate;
  try
    BreakpointList.Items.Clear;
    for var Key in DebugBreakpoints do
    begin
      var Bar := Pos('|', Key);
      var Text := Format('%s(%s)', [ExtractFileName(Copy(Key, 1, Bar - 1)), Copy(Key, Bar + 1, MaxInt)]);
      var Condition := BreakpointConditions.Values[Key];
      if Condition <> '' then
        Text := Text + '   ' + Condition;
      var Extra := BreakpointExtra(Key);
      try
        if Extra.I['passCount'] > 0 then
          Text := Text + '   ' + SRes(@SBreakpointPassCount) + ' ' + IntToStr(Extra.I['passCount']);
        if Extra.S['group'] <> '' then
          Text := Text + '   [' + Extra.S['group'] + ']';
        if Extra.S['log'] <> '' then
          Text := Text + '   ' + SRes(@SBreakpointLogMessage) + ': ' + Extra.S['log'];
        if Extra.S['eval'] <> '' then
          Text := Text + '   ' + SRes(@SBreakpointEvalExpression) + ': ' + Extra.S['eval'];
        if Extra.Contains('break') and not Extra.B['break'] then
          Text := Text + '   (' + SRes(@SBreakpointBreak) + ' -)';
      finally
        Extra.Free;
      end;
      BreakpointList.Items.Add(Text).Checked := BreakpointEnabled(Key);
    end;
  finally
    BreakpointList.Items.EndUpdate;
  end;
  SaveProjectDesktop;
end;

{ a breakpoint's condition (empty: none), sent again when the program runs }
procedure TIdeShell.BreakpointDblClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= DebugBreakpoints.Count) then
    Exit;
  var Key := DebugBreakpoints[AIndex];
  if not BreakpointPropertiesDialog(Key) then
    Exit;
  if DebugRunning then
  begin
    var Bar := Pos('|', Key);
    DebugSend('{"cmd":"clear","file":' + JsonQuote(ExtractFileName(Copy(Key, 1, Bar - 1))) + ',"line":' + Copy(Key, Bar + 1, MaxInt) + '}');
    DebugSend(BreakpointCommand(Key));
  end;
  RefreshBreakpointList;
end;

function TIdeShell.BreakpointExtra(const AKey: string): TJsonObject;
begin
  Result := ParseJsonObject(BreakpointExtras.Values[AKey]);
  if Result = nil then
    Result := TJsonObject.Create;
end;

function TIdeShell.BreakpointPropertiesDialog(const AKey: string): Boolean;
begin
  Result := False;
  var Extra := BreakpointExtra(AKey);
  var Dialog := ModalDialog(SRes(@SBreakpointProperties), 460, 410);
  try
    var Bar := Pos('|', AKey);
    var Place := TSCLabel.Create(Dialog);
    Place.Parent := Dialog;
    Place.Caption := Format('%s(%s)', [ExtractFileName(Copy(AKey, 1, Bar - 1)), Copy(AKey, Bar + 1, MaxInt)]);
    Place.SetBounds(16, 12, 420, 20);
    var Top := 40;
    var AddEdit := function(const ACaption, AText: string): TSCEdit
      begin
        var Caption := TSCLabel.Create(Dialog);
        Caption.Parent := Dialog;
        Caption.Caption := ACaption;
        Caption.SetBounds(16, Top + 4, 120, 20);
        Result := TSCEdit.Create(Dialog);
        Result.Parent := Dialog;
        Result.Text := AText;
        Result.SetBounds(140, Top, 296, 28);
        Top := Top + 38;
      end;
    var ConditionBox := AddEdit(SRes(@SPromptCondition), BreakpointConditions.Values[AKey]);
    var PassLabel := TSCLabel.Create(Dialog);
    PassLabel.Parent := Dialog;
    PassLabel.Caption := SRes(@SBreakpointPassCount);
    PassLabel.SetBounds(16, Top + 4, 120, 20);
    var PassBox := TSpinEdit.Create(Dialog);
    PassBox.Parent := Dialog;
    PassBox.Min := 0;
    PassBox.Max := 1000000;
    PassBox.Value := Extra.I['passCount'];
    PassBox.SetBounds(140, Top, 120, 28);
    Top := Top + 38;
    var GroupBox := AddEdit(SRes(@SBreakpointGroup), Extra.S['group']);
    var BreakBox := TSCCheckBox.Create(Dialog);
    BreakBox.Parent := Dialog;
    BreakBox.Caption := SRes(@SBreakpointBreak);
    BreakBox.Checked := not Extra.Contains('break') or Extra.B['break'];
    BreakBox.SetBounds(140, Top, 296, 24);
    Top := Top + 34;
    var LogBox := AddEdit(SRes(@SBreakpointLogMessage), Extra.S['log']);
    var EvalBox := AddEdit(SRes(@SBreakpointEvalExpression), Extra.S['eval']);
    DialogButtons(Dialog);
    if Dialog.ShowModal <> mrOk then
      Exit;
    BreakpointConditions.Values[AKey] := Trim(ConditionBox.Text);
    var Changed := TJsonObject.Create;
    try
      if Round(PassBox.Value) > 0 then
        Changed.I['passCount'] := Round(PassBox.Value);
      if Trim(GroupBox.Text) <> '' then
        Changed.S['group'] := Trim(GroupBox.Text);
      if not BreakBox.Checked then
        Changed.B['break'] := False;
      if Trim(LogBox.Text) <> '' then
        Changed.S['log'] := Trim(LogBox.Text);
      if Trim(EvalBox.Text) <> '' then
        Changed.S['eval'] := Trim(EvalBox.Text);
      BreakpointExtras.Values[AKey] := if Changed.Count > 0 then Changed.ToJSON(True) else '';
    finally
      Changed.Free;
    end;
    Result := True;
  finally
    Dialog.Free;
    Extra.Free;
  end;
end;

procedure TIdeShell.SetWatchEnabled(const AExpression: string; AEnabled: Boolean);
begin
  var At := DisabledWatches.IndexOf(AExpression);
  if AEnabled and (At >= 0) then
    DisabledWatches.Delete(At)
  else if not AEnabled and (At < 0) and (WatchExpressions.IndexOf(AExpression) >= 0) then
    DisabledWatches.Add(AExpression);
  RefreshWatches;
end;

procedure TIdeShell.SetModuleBreakpoint(const AModule: string; AOn: Boolean);
begin
  var Module := ExtractFileName(Trim(AModule));
  if Module = '' then
    Exit;
  var At := ModuleBreakpoints.IndexOf(Module);
  if AOn and (At < 0) then
    ModuleBreakpoints.Add(Module)
  else if not AOn and (At >= 0) then
    ModuleBreakpoints.Delete(At);
  if DebugRunning then
    DebugSend('{"cmd":"modulebreak","name":' + JsonQuote(Module) + ',"on":' + LowerCase(BoolToStr(AOn, True)) + '}');
  SaveProjectDesktop;
end;

procedure TIdeShell.SetBreakpointGroupEnabled(const AGroup: string; AEnabled: Boolean);
begin
  if AGroup = '' then
    Exit;
  for var Index := 0 to DebugBreakpoints.Count - 1 do
  begin
    var Extra := BreakpointExtra(DebugBreakpoints[Index]);
    try
      if SameText(Extra.S['group'], AGroup) then
        SetBreakpointEnabled(DebugBreakpoints[Index], AEnabled);
    finally
      Extra.Free;
    end;
  end;
end;

function TIdeShell.DesktopJson: string;
begin
  var Points := TJsonArray.Create;
  for var Key in DebugBreakpoints do
  begin
    var Bar := Pos('|', Key);
    var Item := BreakpointExtra(Key);
    Item.S['file'] := Copy(Key, 1, Bar - 1);
    Item.I['line'] := StrToIntDef(Copy(Key, Bar + 1, MaxInt), 0);
    if BreakpointConditions.Values[Key] <> '' then
      Item.S['condition'] := BreakpointConditions.Values[Key];
    if not BreakpointEnabled(Key) then
      Item.B['enabled'] := False;
    Points.Add(Item);
  end;
  var WatchList := TJsonArray.Create;
  for var Expression in WatchExpressions do
    WatchList.Add(Expression);
  var Modules := TJsonArray.Create;
  for var Module in ModuleBreakpoints do
    Modules.Add(Module);
  var Disabled := TJsonArray.Create;
  for var Expression in DisabledWatches do
    Disabled.Add(Expression);
  var Groups := TJsonObject.Create;
  for var Index := 0 to WatchGroups.Count - 1 do
    if WatchGroups.ValueFromIndex[Index] <> '' then
      Groups.S[WatchGroups.Names[Index]] := WatchGroups.ValueFromIndex[Index];
  var Doc := JsonObjectOf(['breakpoints', Points, 'watches', WatchList, 'moduleBreakpoints', Modules, 'disabledWatches', Disabled,
    'watchGroups', Groups]);
  try
    Result := Doc.ToJSON(False);
  finally
    Doc.Free;
  end;
end;

procedure TIdeShell.ApplyDesktopJson(const AText: string);
begin
  var Doc := ParseJsonObject(AText);
  if Doc = nil then
    Exit;
  LoadingDesktop := True;
  try
    DebugBreakpoints.Clear;
    DisabledBreakpoints.Clear;
    BreakpointConditions.Clear;
    BreakpointExtras.Clear;
    WatchExpressions.Clear;
    ModuleBreakpoints.Clear;
    DisabledWatches.Clear;
    WatchGroups.Clear;
    if Doc.Contains('watchGroups') then
      for var Index := 0 to Doc.O['watchGroups'].Count - 1 do
        WatchGroups.Values[Doc.O['watchGroups'].Names[Index]] := Doc.O['watchGroups'].S[Doc.O['watchGroups'].Names[Index]];
    if Doc.Contains('disabledWatches') then
      for var Index := 0 to Doc.A['disabledWatches'].Count - 1 do
        DisabledWatches.Add(Doc.A['disabledWatches'].S[Index]);
    if Doc.Contains('moduleBreakpoints') then
      for var Index := 0 to Doc.A['moduleBreakpoints'].Count - 1 do
        if Doc.A['moduleBreakpoints'].S[Index] <> '' then
          ModuleBreakpoints.Add(Doc.A['moduleBreakpoints'].S[Index]);
    if Doc.Contains('breakpoints') then
      for var Index := 0 to Doc.A['breakpoints'].Count - 1 do
      begin
        var Item := Doc.A['breakpoints'].O[Index];
        if (Item.S['file'] = '') or (Item.I['line'] <= 0) then
          Continue;
        var Key := LowerCase(Item.S['file']) + '|' + IntToStr(Item.I['line']);
        DebugBreakpoints.Add(Key);
        if Item.S['condition'] <> '' then
          BreakpointConditions.Values[Key] := Item.S['condition'];
        if Item.Contains('enabled') and not Item.B['enabled'] then
          DisabledBreakpoints.Add(Key);
        var Extra := TJsonObject.Create;
        try
          for var Name in ['passCount', 'group', 'break', 'log', 'eval'] do
            if Item.Contains(Name) then
              case Item.Types[Name] of
                jdtInt, jdtLong: Extra.I[Name] := Item.I[Name];
                jdtBool: Extra.B[Name] := Item.B[Name];
              else
                Extra.S[Name] := Item.S[Name];
              end;
          if Extra.Count > 0 then
            BreakpointExtras.Values[Key] := Extra.ToJSON(True);
        finally
          Extra.Free;
        end;
      end;
    if Doc.Contains('watches') then
      for var Index := 0 to Doc.A['watches'].Count - 1 do
        if Doc.A['watches'].S[Index] <> '' then
          WatchExpressions.Add(Doc.A['watches'].S[Index]);
    RefreshBreakpointList;
    RefreshWatches;
    for var Index := 0 to Tabs.PageCount - 1 do
      if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
        Tabs.Pages[Index].Controls[0].Invalidate;
  finally
    LoadingDesktop := False;
    Doc.Free;
  end;
end;

function TIdeShell.ProjectDesktopFile: string;
begin
  { the folder's name and a hash of its whole path (FNV-1a): one file a project, none in the project's folder }
  var Hash: Cardinal := 2166136261;
  for var Letter in LowerCase(FFolder) do
    Hash := (Hash xor Ord(Letter)) * 16777619;
  Result := ExtractFilePath(RecentFile) + 'desktops' + ExtractFileName(FFolder) + '-' + IntToHex(Hash, 8) + '.json';
end;

procedure TIdeShell.SaveProjectDesktop;
begin
  if LoadingDesktop or UI.Forms.Application.Unattended or (FFolder = '') then
    Exit;
  try
    ForceDirectories(ExtractFilePath(ProjectDesktopFile));
    TFile.WriteAllText(ProjectDesktopFile, DesktopJson, TEncoding.UTF8);
  except
    { a desktop not written is not worth a message }
  end;
end;

procedure TIdeShell.LoadProjectDesktop;
begin
  if UI.Forms.Application.Unattended or (FFolder = '') then
    Exit;
  if FileExists(ProjectDesktopFile) then
    ApplyDesktopJson(TFile.ReadAllText(ProjectDesktopFile, TEncoding.UTF8))
  else
    ApplyDesktopJson('{}');
end;

function TIdeShell.GitRun(const AArguments: array of string; out AOutput: string): Boolean;
begin
  AOutput := '';
  Result := False;
  if FFolder = '' then
    Exit;
  { paths with / (the process layer drops a \ before git sees it) }
  var Arguments: TArray<string> := ['-c', 'core.quotepath=off'];
  for var Argument in AArguments do
    Arguments := Arguments + [Argument];
  { the exit code decides (git writes warnings on stderr, which RunCommand takes for a failure); stderr in the output }
  var Raw: string := '';
  var ExitStatus := -1;
  try
    Result := (RunCommandInDir(FFolder, 'git', Arguments, Raw, ExitStatus, [poNoConsole, poStderrToOutPut]) = 0) and (ExitStatus = 0);
  except
    Result := False;
  end;
  AOutput := Raw;
end;

{ "## main...origin/main [ahead 1, behind 2]" and "XY path" lines (git status --porcelain -b): the branch with
  its counts in the status bar, the changed files in the panel and beside their names in the project tree }
procedure TIdeShell.GitRefresh;
begin
  GitPaths := nil;
  GitCodes := nil;
  GitBranch := '';
  GitRoot := '';
  var Output: string;
  if GitRun(['rev-parse', '--show-toplevel'], Output) then
    GitRoot := IncludeTrailingPathDelimiter(Trim(Output).Replace('/', '\'));
  if (GitRoot <> '') and GitRun(['status', '--porcelain', '-b', '-uall', '--', '.'], Output) then
    for var Line in Output.Replace(#13, '').Split([#10]) do
    begin
      if Line.StartsWith('## ') then
      begin
        var Head := Copy(Line, 4, MaxInt);
        var Counts := '';
        var Bracket := Pos('[', Head);
        if Bracket > 0 then
        begin
          var Inside := Copy(Head, Bracket + 1, Pos(']', Head) - Bracket - 1);
          for var Part in Inside.Split([',']) do
          begin
            var Item := Trim(Part);
            if Item.StartsWith('ahead ') then
              Counts := Counts + ' ' + #$2191 + Copy(Item, 7, MaxInt)
            else if Item.StartsWith('behind ') then
              Counts := Counts + ' ' + #$2193 + Copy(Item, 8, MaxInt);
          end;
          Head := Trim(Copy(Head, 1, Bracket - 1));
        end;
        if Pos('...', Head) > 0 then
          Head := Copy(Head, 1, Pos('...', Head) - 1);
        if Head.StartsWith('No commits yet on ') then
          Head := Copy(Head, 19, MaxInt);
        GitBranch := Head + Counts;
      end
      else if Length(Line) > 3 then
      begin
        var Path := Copy(Line, 4, MaxInt);
        if Pos(' -> ', Path) > 0 then
          Path := Copy(Path, Pos(' -> ', Path) + 4, MaxInt);
        Path := Path.Trim(['"']);
        GitPaths := GitPaths + [GitRoot + Path.Replace('/', '\')];
        GitCodes := GitCodes + [if Copy(Line, 1, 2) = '??' then 'U' else Trim(Copy(Line, 1, 2))];
      end;
    end;
  { the panel: the files, checked }
  GitList.Items.BeginUpdate;
  try
    GitList.Items.Clear;
    for var Index := 0 to High(GitPaths) do
    begin
      var Shown := GitPaths[Index];
      if SameText(Copy(Shown, 1, Length(FFolder) + 1), IncludeTrailingPathDelimiter(FFolder)) then
        Shown := Copy(Shown, Length(FFolder) + 2, MaxInt);
      GitList.Items.Add(GitCodes[Index] + '   ' + Shown).Checked := True;
    end;
  finally
    GitList.Items.EndUpdate;
  end;
  { the project tree: the code as the file's badge }
  { every file's node, a form under its unit too }
  var MarkNodes: TProc<TTreeNode>;
  MarkNodes := procedure(AParent: TTreeNode)
    begin
      for var Index := 0 to AParent.Children.Count - 1 do
      begin
        var Node := TTreeNode(AParent.Children.Items[Index]);
        var Code := '';
        for var Changed := 0 to High(GitPaths) do
          if SameText(GitPaths[Changed], Node.Hint) then
            Code := GitCodes[Changed];
        Node.Badge := Code;
        MarkNodes(Node);
      end;
    end;
  if Tree.RootNodes.Count > 0 then
    MarkNodes(TTreeNode(Tree.RootNodes.Items[0]));
  var Panel := StatusBar.Panels.Find('git');
  if Assigned(Panel) then
    Panel.Text := GitBranch;
  { the open units' margins }
  for var Index := 0 to Tabs.PageCount - 1 do
    if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] is TSCCodeEditor) then
      GitMarkLines(TSCCodeEditor(Tabs.Pages[Index].Controls[0]), Tabs.Pages[Index].Hint);
end;

procedure TIdeShell.GitMarkLines(AEditor: TSCCodeEditor; const AFileName: string);
begin
  if (GitRoot = '') or (AEditor = nil) or not FileExists(AFileName) then
    Exit;
  var Code := '';
  for var Index := 0 to High(GitPaths) do
    if SameText(GitPaths[Index], AFileName) then
      Code := GitCodes[Index];
  var Count := AEditor.Lines.Count;
  var Marked: TArray<Boolean>;
  SetLength(Marked, Count);
  if (Code = 'U') or (Code = 'A') then
    for var Index := 0 to Count - 1 do
      Marked[Index] := True
  else if Code <> '' then
  begin
    var Output: string;
    if GitRun(['diff', '-U0', 'HEAD', '--', GitRelative(AFileName)], Output) then
      for var Line in Output.Replace(#13, '').Split([#10]) do
        if Line.StartsWith('@@ ') then
        begin
          { "@@ -a,b +c,d @@": d lines from c (none: removed after c) }
          var Plus := Copy(Line, Pos('+', Line) + 1, MaxInt);
          Plus := Copy(Plus, 1, Pos(' ', Plus) - 1);
          var Comma := Pos(',', Plus);
          var First := StrToIntDef(if Comma > 0 then Copy(Plus, 1, Comma - 1) else Plus, 0);
          var Lines := if Comma > 0 then StrToIntDef(Copy(Plus, Comma + 1, MaxInt), 1) else 1;
          if Lines = 0 then
          begin
            if (First >= 1) and (First <= Count) then
              Marked[First - 1] := True;
          end
          else
            for var Index := First - 1 to First + Lines - 2 do
              if (Index >= 0) and (Index < Count) then
                Marked[Index] := True;
        end;
  end;
  for var Index := 0 to Count - 1 do
  begin
    AEditor.Lines.ExcludeFlag(Index, sfLineStateNormal);
    AEditor.Lines.ExcludeFlag(Index, sfLineStateModified);
    if Marked[Index] then
      AEditor.Lines.LineState[Index] := lsModified;
  end;
  AEditor.Invalidate;
  { on the scroll bar too }
  RefreshOverviewMarks(AEditor, AFileName);
end;

{ a path as git takes it from the project folder (where it runs): relative, with / }
function TIdeShell.GitRelative(const APath: string): string;
begin
  Result := ExtractRelativePath(IncludeTrailingPathDelimiter(FFolder), APath).Replace('\', '/');
end;

procedure TIdeShell.RefreshGitHistory(const AFile: string);
begin
  GitHistoryFile := AFile;
  GitHistoryHashes := nil;
  GitHistoryList.Items.BeginUpdate;
  try
    GitHistoryList.Items.Clear;
    var Output: string;
    var Arguments: TArray<string> := ['log', '-n', '200', '--date=short', '--format=%h%x09%ad%x09%an%x09%s'];
    if AFile <> '' then
      Arguments := Arguments + ['--follow', '--', GitRelative(AFile)];
    if not GitRun(Arguments, Output) then
      Exit;
    for var Line in Output.Replace(#13#10, #10).Split([#10]) do
    begin
      var Parts := Line.Split([#9]);
      if Length(Parts) < 4 then
        Continue;
      GitHistoryHashes := GitHistoryHashes + [Parts[0]];
      GitHistoryList.Items.Add(Format('%s  %s  %s  %s', [Parts[0], Parts[1], Parts[2], Parts[3]]));
    end;
  finally
    GitHistoryList.Items.EndUpdate;
  end;
end;

procedure TIdeShell.GitShowCommit(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(GitHistoryHashes)) then
    Exit;
  var Output: string;
  var Arguments: TArray<string> := ['show', '--stat', '--patch', GitHistoryHashes[AIndex]];
  if GitHistoryFile <> '' then
    Arguments := Arguments + ['--', GitRelative(GitHistoryFile)];
  if not GitRun(Arguments, Output) then
    Exit;
  var Folder := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) + 'lumi-diff';
  ForceDirectories(Folder);
  var DiffFile := IncludeTrailingPathDelimiter(Folder) + GitHistoryHashes[AIndex] + '.diff';
  TFile.WriteAllText(DiffFile, Output, TEncoding.UTF8);
  var Editor := OpenFile(DiffFile);
  if Assigned(Editor) then
  begin
    Editor.Text := Output;
    Editor.ReadOnly := True;
  end;
end;

procedure TIdeShell.GitHistoryDblClick(ASender: TObject; AIndex: Integer);
begin
  GitShowCommit(AIndex);
end;

{ the file's change against the last commit (a new file: all of it), in a .diff tab }
procedure TIdeShell.GitShowDiff(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(GitPaths)) then
    Exit;
  var Output: string;
  if GitCodes[AIndex] = 'U' then
    GitRun(['diff', '--no-index', '--', 'NUL', GitRelative(GitPaths[AIndex])], Output)
  else
    GitRun(['diff', 'HEAD', '--', GitRelative(GitPaths[AIndex])], Output);
  var Folder := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) + 'lumi-diff';
  ForceDirectories(Folder);
  var DiffFile := Folder + ExtractFileName(GitPaths[AIndex]) + '.diff';
  TFile.WriteAllText(DiffFile, Output, TEncoding.UTF8);
  var Editor := OpenFile(DiffFile);
  if Assigned(Editor) then
  begin
    Editor.Text := Output;
    Editor.ReadOnly := True;
  end;
end;

{ the checked files added and committed (only they) }
function TIdeShell.GitCommit(const AMessage: string): Boolean;
begin
  Result := False;
  if Trim(AMessage) = '' then
    Exit;
  var Paths: TArray<string> := nil;
  for var Index := 0 to Min(GitList.Items.Count, Length(GitPaths)) - 1 do
    if GitList.Items[Index].Checked then
      Paths := Paths + [GitRelative(GitPaths[Index])];
  GitError := 'nothing checked';
  if Paths = nil then
    Exit;
  var Output: string;
  var Arguments: TArray<string> := ['add', '-A', '--'];
  if not GitRun(Arguments + Paths, Output) then
  begin
    GitError := 'add: ' + Trim(Output);
    Log(Trim(Output));
    Exit;
  end;
  Arguments := ['commit', '-q', '-m', AMessage, '--'];
  Result := GitRun(Arguments + Paths, Output);
  GitError := if Result then '' else 'commit: ' + Trim(Output);
  if Result then
    Log(SRes(@SGitCommitted, [Trim(AMessage.Split([#10])[0])]))
  else
    Log(Trim(Output));
  GitRefresh;
end;

function TIdeShell.GitBranches: TArray<string>;
begin
  Result := nil;
  var Output: string;
  if not GitRun(['branch', '--format=%(refname:short)'], Output) then
    Exit;
  for var Line in Output.Replace(#13, '').Split([#10]) do
    if Trim(Line) <> '' then
      Result := Result + [Trim(Line)];
end;

function TIdeShell.GitSwitch(const ABranch: string; ANew: Boolean): Boolean;
begin
  Result := False;
  if Trim(ABranch) = '' then
    Exit;
  var Output: string;
  Result := if ANew then GitRun(['switch', '-c', Trim(ABranch)], Output) else GitRun(['switch', Trim(ABranch)], Output);
  GitError := if Result then '' else 'switch: ' + Trim(Output);
  Log(Trim(Output));
  GitRefresh;
end;

function TIdeShell.GitBlameLine(const AFile: string; ALine: Integer): string;
begin
  Result := '';
  var Output: string;
  if not GitRun(['blame', '--porcelain', '-L', IntToStr(ALine) + ',' + IntToStr(ALine), '--', GitRelative(AFile)], Output) then
    Exit;
  var Hash := '';
  var Author := '';
  var When := '';
  var Summary := '';
  for var Line in Output.Replace(#13, '').Split([#10]) do
    if Hash = '' then
      Hash := Copy(Line, 1, 8)
    else if Line.StartsWith('author ') then
      Author := Copy(Line, 8, MaxInt)
    else if Line.StartsWith('author-time ') then
      When := FormatDateTime('yyyy-mm-dd hh:nn', EncodeDate(1970, 1, 1) + StrToInt64Def(Copy(Line, 13, MaxInt), 0) / 86400) + ' UTC'
    else if Line.StartsWith('summary ') then
      Summary := Copy(Line, 9, MaxInt);
  if (Hash = '') or Hash.StartsWith('00000000') then
    Exit;
  Result := Format('%s %s %s: %s', [Hash, Author, When, Summary]);
end;

procedure TIdeShell.GitPullPush(APush: Boolean);
begin
  var Output: string;
  var Done := if APush then GitRun(['push'], Output) else GitRun(['pull', '--ff-only'], Output);
  GitError := if Done then '' else Trim(Output);
  Log(Trim(Output));
  GitRefresh;
end;

procedure TIdeShell.GitListDblClick(ASender: TObject; AIndex: Integer);
begin
  GitShowDiff(AIndex);
end;

procedure TIdeShell.GitCommitClick(ASender: TObject);
begin
  var Message := '';
  if SCInputQueryMulti(SRes(@SGitCommit), SRes(@SGitMessage), Message) then
    GitCommit(Message);
end;

procedure TIdeShell.GitRefreshClick(ASender: TObject);
begin
  GitRefresh;
end;

{ F4: on to the caret's line (not running: started, then there) }
procedure TIdeShell.RunToCursor;
begin
  var Editor := ActiveEditor;
  if (Editor = nil) or (Tabs.ActivePage = nil) then
    Exit;
  var FileName := ExtractFileName(Tabs.ActivePage.Hint);
  var Line := Editor.TextPosition.Line + 1;
  var Command := '{"cmd":"runto","file":' + JsonQuote(FileName) + ',"line":' + IntToStr(Line) + '}';
  if not DebugRunning then
  begin
    PendingRunTo := Command;
    DebugRun;
  end
  else if DebugPaused then
  begin
    DebugPaused := False;
    ExecutionFile := '';
    DebugSend(Command);
  end;
end;

{ the selection, else the name (with its .fields) at the caret }
function TIdeShell.ExpressionAtCaret: string;
begin
  Result := '';
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  if Editor.SelectionAvailable then
    Result := Editor.SelectedText
  else
    Result := Editor.WordAtTextPosition(Editor.TextPosition, False, ['.']);
end;

procedure TIdeShell.CallStackDblClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(CallStackPlaces)) and FileExists(CallStackPlaces[AIndex].FileName) then
    GoToPlace(CallStackPlaces[AIndex]);
end;

procedure TIdeShell.ThreadSelect(ASender: TObject; AIndex: Integer);
begin
  if not DebugPaused or (AIndex < 0) or (AIndex >= ThreadList.Items.Count) then
    Exit;
  { the line: its id, then '  *' on the current one }
  var Id := StrToIntDef(ThreadLineId(ThreadList.Items[AIndex].Caption), 0);
  if Id = 0 then
    Exit;
  DebugFrame := 0;
  DebugSend('{"cmd":"thread","id":' + IntToStr(Id) + '}');
  DebugSend('{"cmd":"stack"}');
  DebugSend('{"cmd":"locals"}');
  RefreshWatches;
end;

function TIdeShell.ThreadLine(const AId: string; ACurrent: Boolean): string;
begin
  Result := AId;
  if ThreadNames.Values[AId] <> '' then
    Result := Result + '  ' + ThreadNames.Values[AId];
  if ACurrent then
    Result := Result + '  *';
end;

function TIdeShell.ThreadLineId(const ALine: string): string;
begin
  var At := Pos(' ', ALine);
  Result := if At > 0 then Copy(ALine, 1, At - 1) else Trim(ALine);
end;

procedure TIdeShell.MarkCurrentThread(AThread: Cardinal);
begin
  for var Index := 0 to ThreadList.Items.Count - 1 do
  begin
    var Id := ThreadLineId(ThreadList.Items[Index].Caption);
    var Wanted := ThreadLine(Id, Id = IntToStr(AThread));
    if ThreadList.Items[Index].Caption <> Wanted then
      ThreadList.Items[Index].Caption := Wanted;
  end;
  ThreadList.Invalidate;
end;

procedure TIdeShell.CallStackSelect(ASender: TObject; AIndex: Integer);
begin
  if DebugPaused and (AIndex >= 0) then
  begin
    DebugFrame := AIndex;
    DebugSend('{"cmd":"locals","frame":' + IntToStr(AIndex) + '}');
    RefreshWatches;
  end;
end;

function TIdeShell.FindSourceFile(const AName, AFromFile: string): string;
begin
  Result := '';
  if AName = '' then
    Exit;
  var Beside := ExtractFilePath(AFromFile);
  if (Beside <> '') and FileExists(TPath.Combine(Beside, AName)) then
    Exit(ExpandFileName(TPath.Combine(Beside, AName)));
  var Folders: TArray<string> := [];
  if FFolder <> '' then
    Folders := Folders + [FFolder];
  { the platform's sources: beside lumi's bin (a test run's IDE is elsewhere) }
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := 'E:\ide\platform\bin\lumi.exe';
  var Sources := ExpandFileName(ExtractFilePath(Lumi) + '..\source');
  if DirectoryExists(Sources) then
    Folders := Folders + [Sources];
  for var Folder in Folders do
    for var FileName in TDirectory.GetFiles(Folder, ExtractFileName(AName), TSearchOption.soAllDirectories) do
      Exit(FileName);
end;

function TIdeShell.OpenFileAtCursor: string;
begin
  Result := '';
  var Editor := ActiveEditor;
  if (Editor = nil) or (Tabs.ActivePage = nil) then
    Exit;
  var Caret := Editor.TextPosition;
  var LineText := if Caret.Line < Editor.Lines.Count then Editor.Lines[Caret.Line] else '';
  var Name := '';
  { an include directive's file }
  var Include := TRegExpr.Create('\{\$(I|INCLUDE)\s+([^}]+)\}');
  try
    Include.ModifierI := True;
    if Include.Exec(LineText) then
      Name := Trim(Include.&Match[2]).DeQuotedString('''');
  finally
    Include.Free;
  end;
  { else the (dotted) name at the caret: a unit }
  if Name = '' then
  begin
    var WordStart := Min(Caret.Char, Length(LineText) + 1);
    while (WordStart > 1) and CharInSet(LineText[WordStart - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do
      Dec(WordStart);
    var WordStop := WordStart;
    while (WordStop <= Length(LineText)) and CharInSet(LineText[WordStop], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do
      Inc(WordStop);
    Name := Copy(LineText, WordStart, WordStop - WordStart).Trim(['.']);
    if Name <> '' then
      Name := Name + '.pas';
  end;
  if Name = '' then
    Exit;
  Result := FindSourceFile(Name, Tabs.ActivePage.Hint);
  if Result = '' then
    Log(Format(SRes(@SFileAtCursorNotFound), [Name]))
  else
    OpenFile(Result);
end;

procedure TIdeShell.ToggleCaseCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  if not Editor.SelectionAvailable then
    Editor.WordAtTextPosition(Editor.TextPosition, True);
  { the editor's own swap (its AlternatingCase: each letter upper for lower and back), one undo step }
  if Editor.SelectionAvailable then
    Editor.ExecuteCommand(TKeyCommands.AlternatingCase, #0, nil);
end;

procedure TIdeShell.FindUnitCommand;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  { the name at the caret }
  var Caret := Editor.TextPosition;
  var LineText := if Caret.Line < Editor.Lines.Count then Editor.Lines[Caret.Line] else '';
  var WordStart := Min(Caret.Char, Length(LineText) + 1);
  while (WordStart > 1) and CharInSet(LineText[WordStart - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Dec(WordStart);
  var WordStop := WordStart;
  while (WordStop <= Length(LineText)) and CharInSet(LineText[WordStop], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Inc(WordStop);
  var Name := Copy(LineText, WordStart, WordStop - WordStart);
  var Units := UnitsDeclaring(Editor, Name);
  if Length(Units) = 0 then
  begin
    Log(SRes(@SDeclarationNotFound));
    Exit;
  end;
  var Chosen := 0;
  if Length(Units) > 1 then
    Chosen := ChooseFrom(PlainCaption(SRes(@SCmdRefactorFindUnit)), Units);
  if (Chosen >= 0) and (Chosen <= High(Units)) and AddUsesUnit(Editor, Units[Chosen]) then
    Log(SRes(@SUnitAdded, [Units[Chosen]]));
end;

procedure TIdeShell.CompletionExecute(const ASender: TObject; var AParams: TCompletionProposalParams);

  procedure AddItem(const AKeyword, ADescription: string);
  begin
    for var Index := 0 to AParams.Items.Count - 1 do
      if SameText(AParams.Items[Index].Keyword, AKeyword) then
        Exit;
    var Item: TTextEditorCompletionProposalItem := Default(TTextEditorCompletionProposalItem);
    Item.Keyword := AKeyword;
    Item.Description := ADescription;
    AParams.Items.Add(Item);
  end;

begin
  var Editor := if ASender is TSCCodeEditor then TSCCodeEditor(ASender) else nil;
  { after "X." (and the start of a name): X's members only }
  if Assigned(Editor) then
  begin
    var Caret := Editor.TextPosition;
    var LineText := if Caret.Line < Editor.Lines.Count then Editor.Lines[Caret.Line] else '';
    var Before := Copy(LineText, 1, Max(0, Caret.Char - 1));
    var At := Length(Before);
    while (At > 0) and CharInSet(Before[At], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
      Dec(At);
    if (At > 0) and (Before[At] = '.') then
    begin
      { the whole chain before the dot: A.B[1].C. }
      var Qualifier := ChainBefore(Before, At);
      if Qualifier <> '' then
      begin
        var Members := MemberCompletions(Editor, Qualifier, Caret.Line + 1);
        if Length(Members) > 0 then
        begin
          AParams.Items.Clear;
          for var Member in Members do
            AddItem(Member.Split(['|'])[0], Member.Split(['|'])[1]);
          Exit;
        end;
      end;
    end;
  end;
  { the project's units }
  if FFolder <> '' then
    for var UnitFile in TDirectory.GetFiles(FFolder, '*.pas') do
      AddItem(ChangeFileExt(ExtractFileName(UnitFile), ''), 'unit');
  { the components a form can use }
  for var ComponentClass in RegisteredFormClasses do
    AddItem(ComponentClass.ClassName, 'class');
  { the known units' types, routines, variables and constants (the code insight's outlines) }
  if Assigned(Editor) then
    for var Outline in KnownOutlines(Editor) do
    begin
      for var TypeNode in Outline.Types do
        AddItem(TypeNode.Name, Outline.UnitName);
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Node := Outline.Root[Index];
        if (Node.Kind = okRoutine) and (Pos('.', Node.Name) = 0) then
          AddItem(Node.Name, Outline.UnitName)
        else if Node.Kind in [okVar, okConst] then
          AddItem(Node.Name, Outline.UnitName);
      end;
    end;
end;

function TDesignEventEditor.GetValueText: string;
begin
  Result := '';
  var Shell := TIdeShell(Inspector.Owner);
  if not (Item.Instance is TComponent) then
    Exit;
  var Component := TComponent(Item.Instance);
  var Design := Shell.DesignOf(Component);
  if Assigned(Design) then
    Result := Design.Designed.Events.Values[(Component.Name + '.') + Item.Name];
end;

function TDesignEventEditor.SetValueText(const AText: string): Boolean;
begin
  Result := False;
  var Shell := TIdeShell(Inspector.Owner);
  if not (Item.Instance is TComponent) then
    Exit;
  var Component := TComponent(Item.Instance);
  var Design := Shell.DesignOf(Component);
  if Design = nil then
    Exit;
  var Key := (Component.Name + '.') + Item.Name;
  if Trim(AText) = '' then
  begin
    { cleared: the form file forgets it, the code stays (Delphi removes only empty bodies) }
    var Index := Design.Designed.Events.IndexOfName(Key);
    if Index >= 0 then
      Design.Designed.Events.Delete(Index);
    Design.Modified := True;
    Exit(True);
  end;
  if not IsValidIdent(Trim(AText)) then
    Exit;
  if not Shell.RenameEventHandler(Design, Key, Trim(AText)) then
    Shell.CreateEventHandler(Design, Component, Item.Name, Trim(AText));
  Result := True;
end;

function TImageEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TImageEditor.GetVerb(AIndex: Integer): string;
begin
  Result := SRes(@SVerbLoadPicture);
end;

procedure TImageEditor.ExecuteVerb(AIndex: Integer);
begin
  var Dialog := UI.Dialogs.TFileOpenDialog.Create(nil);
  try
    if not Dialog.Execute(0) then
      Exit;
    UI.StdCtrls.TImage(Component).Picture.LoadFromFile(Dialog.FileName);
    Designer.Modified;
  finally
    Dialog.Free;
  end;
end;

{ the class selectors (.name) a style sheet has, each once, in order }
function StyleSheetClasses(const ACss: string): TArray<string>;
begin
  Result := nil;
  var At := 1;
  var InComment := False;
  while At <= Length(ACss) do
  begin
    if InComment then
    begin
      if Copy(ACss, At, 2) = '*/' then
      begin
        InComment := False;
        Inc(At);
      end;
      Inc(At);
      Continue;
    end;
    if Copy(ACss, At, 2) = '/*' then
    begin
      InComment := True;
      Inc(At, 2);
      Continue;
    end;
    { a declaration block: its values (1.5em, url(a.b)) are not selectors }
    if ACss[At] = '{' then
    begin
      var Close := Pos('}', ACss, At);
      At := if Close = 0 then Length(ACss) + 1 else Close + 1;
      Continue;
    end;
    if (ACss[At] = '.') and (At < Length(ACss)) and CharInSet(ACss[At + 1], ['A'..'Z', 'a'..'z', '_', '-']) then
    begin
      var Start := At + 1;
      Inc(At);
      while (At <= Length(ACss)) and CharInSet(ACss[At], ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) do
        Inc(At);
      var Name := Copy(ACss, Start, At - Start);
      var Known := False;
      for var Seen in Result do
        Known := Known or (Seen = Name);
      if not Known then
        Result := Result + [Name];
      Continue;
    end;
    Inc(At);
  end;
end;

{ "a: b; c: d" to one declaration a line, and back }
function StyleToLines(const AStyle: string): string;
begin
  var Lines: TArray<string> := nil;
  for var Part in AStyle.Split([';']) do
    if Trim(Part) <> '' then
      Lines := Lines + [Trim(Part)];
  Result := string.Join(sLineBreak, Lines);
end;

function LinesToStyle(const ALines: string): string;
begin
  var Parts: TArray<string> := nil;
  for var Line in ALines.Replace(#13, '').Split([#10, ';']) do
    if Trim(Line) <> '' then
      Parts := Parts + [Trim(Line)];
  Result := string.Join('; ', Parts);
end;

function TStyleClassEditor.GetEditKind: TSCInspectorEditKind;
begin
  Result := iekComboText;
end;

procedure TStyleClassEditor.GetValues(AList: TStrings);
begin
  var Shell := TIdeShell(Inspector.Owner);
  if Shell.FFolder = '' then
    Exit;
  var Sheet := TPath.Combine(Shell.FFolder, 'app.css');
  if FileExists(Sheet) then
    for var Name in StyleSheetClasses(Shell.UnitText(Sheet)) do
      AList.Add(Name);
end;

function TStyleTextEditor.GetAttributes: TSCInspectorEditorAttributes;
begin
  Result := inherited GetAttributes + [ieaDialog];
end;

function TStyleTextEditor.Edit: Boolean;
begin
  var Text := StyleToLines(GetValueText);
  Result := SCInputQueryMulti(Item.Name, SRes(@SPromptStyle), Text) and SetValueText(LinesToStyle(Text));
end;

function TDesignEventEditor.GetEditKind: TSCInspectorEditKind;
begin
  Result := iekComboText;
end;

procedure TDesignEventEditor.GetValues(AList: TStrings);
begin
  if not (Item.Instance is TComponent) then
    Exit;
  var Shell := TIdeShell(Inspector.Owner);
  var Design := Shell.DesignOf(TComponent(Item.Instance));
  if Assigned(Design) then
  begin
    var Params := EventParamText(Item.Instance, Item.Name);
    for var Name in Shell.HandlerMethods(Design, if Params = '' then '(Sender: TObject)' else Params) do
      AList.Add(Name);
  end;
end;

{ Delphi's list dialogs filter as you type: part of the name, or a mask with * and ? }
{ how well a typed text names AName (Find Symbol): -1 not at all, lower is better - at its start, inside it, by the
  name's humps (TMF and TMaFo find TMainForm, MF MainForm; all in lower case, a letter a hump), each before the same in
  another case than typed }
function NameMatchScore(const APattern, AName: string): Integer;

  function IsHump(AAt: Integer): Boolean;
  begin
    Result := (AAt = 1) or CharInSet(AName[AAt], ['A'..'Z']) or CharInSet(AName[AAt - 1], ['_', '.', ' ']) or
      (CharInSet(AName[AAt], ['0'..'9']) and not CharInSet(AName[AAt - 1], ['0'..'9']));
  end;

  { the parts from APart on, each at a hump from AFrom on }
  function HumpsMatch(const AParts: TArray<string>; APart, AFrom: Integer): Boolean;
  begin
    if APart > High(AParts) then
      Exit(True);
    for var At := AFrom to Length(AName) - Length(AParts[APart]) + 1 do
      if IsHump(At) and SameText(Copy(AName, At, Length(AParts[APart])), AParts[APart]) and
        HumpsMatch(AParts, APart + 1, At + Length(AParts[APart])) then
        Exit(True);
    Result := False;
  end;

begin
  if APattern = '' then
    Exit(0);
  var OtherCase := if Pos(APattern, AName) > 0 then 0 else 1;
  var At := Pos(LowerCase(APattern), LowerCase(AName));
  if At = 1 then
    Exit(OtherCase);
  if At > 1 then
    Exit(2 + OtherCase);
  { a part from each capital typed }
  var AllLower := APattern = LowerCase(APattern);
  var Parts: TArray<string> := nil;
  for var Ch in APattern do
    if (Length(Parts) = 0) or AllLower or CharInSet(Ch, ['A'..'Z']) then
      Parts := Parts + [string(Ch)]
    else
      Parts[High(Parts)] := Parts[High(Parts)] + Ch;
  Result := if HumpsMatch(Parts, 0, 1) then 4 + (if AllLower then 1 else 0) else -1;
end;

procedure TListChoice.Refill;
begin
  var Mask := Trim(Filter.Text);
  List.Items.BeginUpdate;
  try
    List.Items.Clear;
    Shown := nil;
    { the best matches first (a stable order among the same) }
    var Scores: TArray<Integer> := nil;
    for var Index := 0 to High(Names) do
    begin
      var Name := ExtractFileName(Names[Index]);
      { a symbol's name, not its unit after it }
      var Named := if Pos('  - ', Name) > 0 then Copy(Name, 1, Pos('  - ', Name) - 1) else Name;
      var Score := if (Pos('*', Mask) > 0) or (Pos('?', Mask) > 0) then (if MatchesMask(Name, Mask) then 0 else -1)
        else NameMatchScore(Mask, Named);
      if Score < 0 then
        Continue;
      var Place := Length(Shown);
      while (Place > 0) and (Scores[Place - 1] > Score) do
        Dec(Place);
      Insert(Index, Shown, Place);
      Insert(Score, Scores, Place);
    end;
    for var Index in Shown do
      List.Items.Add(ExtractFileName(Names[Index]));
  finally
    List.Items.EndUpdate;
  end;
  if Length(Shown) > 0 then
    List.SelectedIndex := 0;
end;

procedure TListChoice.FilterChange(Sender: TObject);
begin
  Refill;
end;

procedure TListChoice.ItemDblClick(ASender: TObject; AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(Shown)) then
    Chosen := Shown[AIndex];
  Dialog.ModalResult := mrOk;
end;

procedure TListChoice.DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_RETURN:
      begin
        if (List.SelectedIndex >= 0) and (List.SelectedIndex <= High(Shown)) then
          Chosen := Shown[List.SelectedIndex];
        Dialog.ModalResult := mrOk;
        Key := 0;
      end;
    VK_ESCAPE:
      begin
        Dialog.ModalResult := mrCancel;
        Key := 0;
      end;
    { the arrows move in the list while typing in the filter }
    VK_UP:
      begin
        if List.SelectedIndex > 0 then
          List.SelectedIndex := List.SelectedIndex - 1;
        Key := 0;
      end;
    VK_DOWN:
      begin
        if List.SelectedIndex < High(Shown) then
          List.SelectedIndex := List.SelectedIndex + 1;
        Key := 0;
      end;
  end;
end;

function TIdeShell.ProjectUnits: TArray<string>;
begin
  Result := nil;
  if FFolder <> '' then
    for var UnitFile in TDirectory.GetFiles(FFolder, '*.pas') do
      Result := Result + [UnitFile];
end;

function TIdeShell.ProjectForms: TArray<string>;
begin
  Result := nil;
  if FFolder <> '' then
    for var FormFile in TDirectory.GetFiles(FFolder, '*.form') do
      Result := Result + [FormFile];
end;

function TIdeShell.ChooseFrom(const ACaption: string; const AItems: TArray<string>): Integer;
begin
  Result := -1;
  var Choice := TListChoice.Create;
  try
    Choice.Chosen := -1;
    Choice.Dialog := Vcl.Forms.TForm.CreateNew(Self);
    Choice.Dialog.Caption := ACaption;
    Choice.Dialog.Position := poOwnerFormCenter;
    Choice.Dialog.SetBounds(0, 0, 360, 420);
    Choice.Dialog.KeyPreview := True;
    Choice.Dialog.OnKeyDown := Choice.DialogKeyDown;
    Choice.Filter := TSCEdit.Create(Choice.Dialog);
    Choice.Filter.Parent := Choice.Dialog;
    Choice.Filter.Align := alTop;
    Choice.Filter.OnChange := Choice.FilterChange;
    Choice.List := TListBox.Create(Choice.Dialog);
    Choice.List.Parent := Choice.Dialog;
    Choice.List.Align := alClient;
    Choice.Names := AItems;
    Choice.Refill;
    Choice.List.OnDblClickItem := Choice.ItemDblClick;
    Choice.Dialog.ActiveControl := Choice.Filter;
    if Choice.Dialog.ShowModal = mrOk then
      Result := Choice.Chosen;
  finally
    Choice.Dialog.Free;
    Choice.Free;
  end;
end;

function TIdeShell.OptionsPageTitles: TArray<string>;
begin
  Result := [SRes(@SOptionsDesigner), SRes(@SOptionsLanguage), SRes(@SOptionsEditor), SRes(@SOptionsTheme),
    SRes(@SOptionsFormatter), SRes(@SOptionsDebugger), SRes(@SOptionsCompiling), SRes(@SOptionsEnvironment),
    SRes(@SOptionsCodeInsight), SRes(@SOptionsInspector), SRes(@SOptionsAutoRecover), SRes(@SOptionsEditorDisplay),
    SRes(@SOptionsKeyMappings), SRes(@SOptionsIdeEnvironment), SRes(@SOptionsLineEndings), SRes(@SOptionsSourceOptions),
    SRes(@SOptionsSearch), SRes(@SOptionsStatusBar), SRes(@SOptionsZenMode), SRes(@SInsightTitle),
    SRes(@SOptionsEventLog), SRes(@SOptionsVisualizers), SRes(@SOptionsSymbolTables)];
end;

procedure TIdeShell.ToggleZen;
begin
  if not ZenOn then
  begin
    ZenKept := [Menu.Visible, Tools.Visible, LeftDock.Visible, RightDock.Visible, BottomDock.Visible, StatusBar.Visible];
    ZenKeptState := WindowState;
    ZenOn := True;
    LeftDock.Visible := False;
    RightDock.Visible := False;
    BottomDock.Visible := False;
    if Options.ZenHideMenu then
      Menu.Visible := False;
    if Options.ZenHideTools then
      Tools.Visible := False;
    if Options.ZenHideStatus then
      StatusBar.Visible := False;
    if Options.ZenMaximize then
      WindowState := wsMaximized;
  end
  else
  begin
    ZenOn := False;
    if Length(ZenKept) = 6 then
    begin
      Menu.Visible := ZenKept[0];
      Tools.Visible := ZenKept[1];
      LeftDock.Visible := ZenKept[2];
      RightDock.Visible := ZenKept[3];
      BottomDock.Visible := ZenKept[4];
      StatusBar.Visible := ZenKept[5];
    end;
    if Options.ZenMaximize and (WindowState <> ZenKeptState) then
      WindowState := ZenKeptState;
    UpdateChrome;
  end;
  PlaceDesigns;
  if Assigned(ActiveEditor) and ActiveEditor.CanFocus then
    ActiveEditor.SetFocus;
end;

function TIdeShell.InsightEntries: TArray<TInsightEntry>;
begin
  Result := nil;
  var Entry: TInsightEntry;
  var Shown := function(const AKind: string): Boolean
    begin
      Result := Pos(',' + AKind + ',', ',' + Options.HiddenInsight + ',') = 0;
    end;
  { the commands: their titles as the menus show them, with the key; not the menus themselves }
  for var Id in CommandIds do
  begin
    if not Shown('commands') then
      Break;
    var Command := FindCommand(Id);
    if (Command = nil) or (Command.TitleText = '') or (Id = 'ide.insight') then
      Continue;
    { what the menus and tool bars offer (not the open API's own commands, nor the menus themselves) }
    var Offered := Id = 'designer.viewAsText';
    for var Item in MenuEntries do
      if (Item.Id = Id) and not Item.IsMenu then
        Offered := True;
    for var Tool in ToolEntries do
      if Tool.Id = Id then
        Offered := True;
    if not Offered then
      Continue;
    Entry.Text := PlainCaption(Command.TitleText) + (if Command.Shortcut <> '' then '  (' + Command.Shortcut + ')' else '') +
      '  - ' + SRes(@SInsightCommand);
    Entry.Kind := ikCommand;
    Entry.Value := Id;
    Result := Result + [Entry];
  end;
  { the project's files }
  if (FFolder <> '') and Shown('files') then
    for var FileName in SearchFiles('*.pas;*.dpr;*.form;*.css;lumi.json', FFolder) do
    begin
      Entry.Text := ExtractFileName(FileName) + '  - ' + SRes(@SInsightFile);
      Entry.Kind := ikFile;
      Entry.Value := FileName;
      Result := Result + [Entry];
    end;
  { the settings (Tools | Options): each by its name, choosing it opens the options }
  if Shown('settings') then
  begin
    for var Setting in [SRes(@SOptionsGridSize), SRes(@SOptionsShowGrid), SRes(@SOptionsSnapLines), SRes(@SOptionsLanguage),
      SRes(@SBuildCloseOnSuccess), SRes(@SOptionsShowNonVisual)] do
    begin
      Entry.Text := PlainCaption(Setting) + '  - ' + SRes(@SInsightSetting);
      Entry.Kind := ikSetting;
      Entry.Value := 'tools.options';
      Result := Result + [Entry];
    end;
    { Tools > Options' pages (Delphi's IDE Insight lists them): choosing one opens it }
    var Titles := OptionsPageTitles;
    for var Page := 0 to High(Titles) do
    begin
      Entry.Text := PlainCaption(Titles[Page]) + '  - ' + SRes(@SInsightOptionsPage);
      Entry.Kind := ikSetting;
      Entry.Value := 'page:' + IntToStr(Page);
      Result := Result + [Entry];
    end;
  end;
  { the recent projects }
  if Shown('recent') then
    for var Folder in RecentProjects do
    begin
      Entry.Text := ExtractFileName(ExcludeTrailingPathDelimiter(Folder)) + '  - ' + SRes(@SWelcomeRecent);
      Entry.Kind := ikRecent;
      Entry.Value := Folder;
      Result := Result + [Entry];
    end;
  { the palette's components }
  for var ComponentClass in RegisteredFormClasses do
    { controls and the non-visual components (TTimer: a tile on the form), not forms }
    if Shown('components') and ComponentClass.InheritsFrom(TComponent) and not ComponentClass.InheritsFrom(UI.Forms.TForm) then
    begin
      Entry.Text := ComponentClass.ClassName + '  - ' + SRes(@SInsightComponent);
      Entry.Kind := ikComponent;
      Entry.Value := ComponentClass.ClassName;
      Result := Result + [Entry];
    end;
end;

procedure TIdeShell.RunInsight(const AEntry: TInsightEntry);
begin
  { the ones chosen last (ten): first in the list next time }
  var Recent := [AEntry.Text];
  for var Earlier in Options.InsightRecent.Split(['|'], TStringSplitOptions.ExcludeEmpty) do
    if (Earlier <> AEntry.Text) and (Length(Recent) < 10) then
      Recent := Recent + [Earlier];
  Options.InsightRecent := string.Join('|', Recent);
  SaveOptions;
  case AEntry.Kind of
    ikSetting:
      if AEntry.Value.StartsWith('page:') then
        OptionsDialog(StrToIntDef(Copy(AEntry.Value, 6, MaxInt), 0))
      else
        ExecuteCommand(AEntry.Value);
    ikRecent: OpenFolder(AEntry.Value);
    ikCommand: ExecuteCommand(AEntry.Value);
    ikFile: OpenFile(AEntry.Value);
    ikComponent:
      for var ComponentClass in RegisteredFormClasses do
        if SameText(ComponentClass.ClassName, AEntry.Value) then
          PalettePick(Self, ComponentClass);
  end;
end;

procedure TIdeShell.ShowInsight;
begin
  var Entries := InsightEntries;
  { the ones chosen last first (Options > IDE Insight) }
  if Options.InsightRecentFirst and (Options.InsightRecent <> '') then
  begin
    var Ordered: TArray<TInsightEntry> := nil;
    var Rest: TArray<TInsightEntry> := nil;
    var Recent := Options.InsightRecent.Split(['|'], TStringSplitOptions.ExcludeEmpty);
    for var Wanted in Recent do
      for var Entry in Entries do
        if Entry.Text = Wanted then
        begin
          Ordered := Ordered + [Entry];
          Break;
        end;
    for var Entry in Entries do
      if not IsListed(Entry.Text, Recent) then
        Rest := Rest + [Entry];
    Entries := Ordered + Rest;
  end;
  var Texts: TArray<string> := nil;
  for var Entry in Entries do
    Texts := Texts + [Entry.Text];
  var Index := ChooseFrom(SRes(@SInsightTitle), Texts);
  if (Index >= 0) and (Index <= High(Entries)) then
    RunInsight(Entries[Index]);
end;

function TIdeShell.CodeTemplates: TArray<TCodeTemplate>;

  procedure ReadFrom(const AFileName: string);
  begin
    if not FileExists(AFileName) then
      Exit;
    var Doc := ParseJsonObject(TFile.ReadAllText(AFileName, TEncoding.UTF8));
    if Doc = nil then
      Exit;
    try
      if not Doc.Contains('templates') then
        Exit;
      var Items := Doc.A['templates'];
      for var Index := 0 to Items.Count - 1 do
      begin
        var Item := Items.O[Index];
        var Template: TCodeTemplate;
        Template.Name := Item.S['name'];
        Template.Description := Item.S['description'];
        Template.Text := Item.S['text'];
        if Template.Name = '' then
          Continue;
        { the user's replaces the IDE's of the same name }
        var Found := -1;
        for var Existing := 0 to High(Result) do
          if SameText(Result[Existing].Name, Template.Name) then
            Found := Existing;
        if Found >= 0 then
          Result[Found] := Template
        else
          Result := Result + [Template];
      end;
    finally
      Doc.Free;
    end;
  end;

begin
  Result := nil;
  ReadFrom(ExtractFilePath(ParamStr(0)) + 'data\templates.json');
  if not UI.Forms.Application.Unattended then
    ReadFrom(ExtractFilePath(RecentFile) + 'templates.json');
end;

procedure TIdeShell.InsertTemplate(AEditor: TSCCodeEditor; const ATemplate: TCodeTemplate; AWordToo: Boolean);
begin
  { the caret's place in the text: row and column (1-based) of '|', which goes }
  var Lines := ATemplate.Text.Replace(#13#10, #10).Split([#10]);
  var CaretRow := 0;
  var CaretColumn := 0;
  for var Index := 0 to High(Lines) do
    if (CaretRow = 0) and (Pos('|', Lines[Index]) > 0) then
    begin
      CaretRow := Index + 1;
      CaretColumn := Pos('|', Lines[Index]);
      Lines[Index] := Lines[Index].Replace('|', '');
    end;
  { the editor replaces the word before the caret: when none was typed, the keyword is typed first }
  if not AWordToo then
    AEditor.SelectedText := ATemplate.Name;
  var Item := AEditor.CompletionProposal.Snippets.Items.Add;
  try
    Item.Keyword := ATemplate.Name;
    Item.Snippet.Text := string.Join(sLineBreak, Lines);
    if CaretRow > 0 then
    begin
      Item.Position.Active := True;
      Item.Position.Row := CaretRow;
      Item.Position.Column := CaretColumn;
    end;
    var At := AEditor.TextPosition;
    Dec(At.Char);
    AEditor.InsertSnippet(Item, At);
  finally
    Item.Free;
  end;
end;

procedure TIdeShell.CodeTemplateCommand;
begin
  if Assigned(ActiveEditor) then
    CodeTemplateIn(ActiveEditor);
end;

procedure TIdeShell.CodeTemplateIn(AEditor: TSCCodeEditor);
begin
  var Editor := AEditor;
  var Templates := CodeTemplates;
  { the word just typed (the letters that end at the caret): a template's keyword expands at once (Delphi) }
  var Caret := Editor.TextPosition;
  var LineText := if Caret.Line < Editor.Lines.Count then Editor.Lines[Caret.Line] else '';
  { the editor's columns count from 1: the characters before the caret are 1 .. Char - 1 }
  var WordStart := Min(Caret.Char - 1, Length(LineText));
  while (WordStart > 0) and CharInSet(LineText[WordStart], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Dec(WordStart);
  var Word := Copy(LineText, WordStart + 1, Min(Caret.Char - 1, Length(LineText)) - WordStart);
  for var Template in Templates do
    if (Word <> '') and SameText(Template.Name, Word) then
    begin
      InsertTemplate(Editor, Template, True);
      Exit;
    end;
  { a test run never waits on the list }
  if UI.Forms.Application.Unattended then
    Exit;
  var Texts: TArray<string> := nil;
  for var Template in Templates do
    Texts := Texts + [Template.Name + '  - ' + Template.Description];
  var Index := ChooseFrom(SRes(@SCodeTemplates), Texts);
  if (Index >= 0) and (Index <= High(Templates)) then
    InsertTemplate(Editor, Templates[Index], False);
end;

function TIdeShell.CompleteBlockEnd(AEditor: TSCCodeEditor): Boolean;

  function IndentOf(const ALine: string): string;
  begin
    Result := Copy(ALine, 1, Length(ALine) - Length(TrimLeft(ALine)));
  end;

begin
  Result := False;
  var Caret := AEditor.TextPosition;
  if (Caret.Line < 1) or (Caret.Line >= AEditor.Lines.Count) then
    Exit;
  var Opening := AEditor.Lines[Caret.Line - 1];
  var Code := LowerCase(Trim(Opening));
  { the line opens a block: ends with begin, "case ... of", "= record", "= class" (with or without ancestors) }
  var Opens := (Code = 'begin') or Code.EndsWith(' begin') or (Code.StartsWith('case ') and Code.EndsWith(' of')) or
    Code.EndsWith('= record') or Code.EndsWith('= packed record') or Code.EndsWith('= class') or
    (Code.Contains('= class(') and Code.EndsWith(')'));
  if not Opens then
    Exit;
  var Indent := IndentOf(Opening);
  { already closed: the next line with code at this indent (or less) is an end }
  for var Index := Caret.Line + 1 to AEditor.Lines.Count - 1 do
  begin
    var Line := AEditor.Lines[Index];
    if Trim(Line) = '' then
      Continue;
    if Length(IndentOf(Line)) <= Length(Indent) then
    begin
      if LowerCase(Trim(Line)).StartsWith('end') then
        Exit;
      Break;
    end;
  end;
  { the end, under the caret's line; the caret stays where it is }
  InsertLines(AEditor, Caret.Line + 1, [Indent + 'end;']);
  AEditor.TextPosition := Caret;
  Result := True;
end;

procedure TIdeShell.EditorKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if not (Sender is TSCCodeEditor) then
    Exit;
  var Editor := TSCCodeEditor(Sender);
  { Esc: a peeked declaration closed }
  if (Key = VK_ESCAPE) and (Editor = PeekHost) then
    ClosePeek;
  if (Key = VK_RETURN) and (Shift = []) then
    CompleteBlockEnd(Editor);
  { the parameter hint: shown after ( or , in a call, gone after ) or Esc }
  if Key = VK_ESCAPE then
    HideParameterHint
  else if Assigned(ParameterHintWindow) and ParameterHintWindow.HandleAllocated or Options.AutoParameterHints and
    (((Key = Ord('9')) and (ssShift in Shift)) or (Key = VK_OEM_COMMA)) then
    ShowParameterHint(Editor);
end;

procedure TIdeShell.MarkDiagnostics(const ADiagnostics: TArray<TDiagnostic>; const AFrom, ATo: string);
begin
  CheckedDiagnostics := ADiagnostics;
  CheckedFrom := AFrom;
  CheckedTo := ATo;
  ShowDiagnostics;
end;

procedure TIdeShell.QuickCheck(AEditor: TSCCodeEditor; const AFileName: string);
begin
  var Kept: TArray<TDiagnostic> := nil;
  for var Diagnostic in QuickDiagnostics do
    if not SameText(Diagnostic.FileName, AFileName) then
      Kept := Kept + [Diagnostic];
  var Extension := LowerCase(ExtractFileExt(AFileName));
  if (Extension = '.pas') or (Extension = '.dpr') or (Extension = '.dpk') or (Extension = '.pp') or (Extension = '.lpr') then
    for var Found in QuickSyntaxErrors(AEditor.Text) do
    begin
      var Diagnostic: TDiagnostic;
      Diagnostic.FileName := AFileName;
      Diagnostic.Line := Found.Line;
      Diagnostic.Column := Found.Column;
      Diagnostic.Severity := 'error';
      Diagnostic.Message := Found.Message;
      Kept := Kept + [Diagnostic];
    end;
  if Options.Inspections and ((Extension = '.pas') or (Extension = '.dpr') or (Extension = '.dpk') or (Extension = '.pp') or
    (Extension = '.lpr')) then
    for var Inspection in CodeInspections(AEditor.Text) do
    begin
      if Options.DisabledInspections.Contains(',' + Inspection.Kind + ',') then
        Continue;
      var Diagnostic: TDiagnostic;
      Diagnostic.FileName := AFileName;
      Diagnostic.Line := Inspection.Line;
      Diagnostic.Column := Inspection.Column;
      Diagnostic.Severity := 'warning';
      Diagnostic.Message := Inspection.Message;
      Diagnostic.Code := Inspection.Kind;
      Kept := Kept + [Diagnostic];
    end;
  QuickDiagnostics := Kept;
  ShowDiagnostics;
  RefillErrors;
end;

function TIdeShell.MessageExplanation(const ANumber: string): string;
begin
  if MessageExplanations = nil then
  begin
    { the toolchain's English messages: "name=05027_N_text" then its explanation's "% " lines; the TeX-like marks
      (a backslash, a word, the text in braces) as their text }
    MessageExplanations := TStringList.Create;
    var Toolchain := GetEnvironmentVariable('LUMI_TOOLCHAIN');
    if Toolchain = '' then
      Toolchain := 'E:\ide\MoonCompiler\toolchain';
    var MessageFile := TPath.Combine(Toolchain, 'msg\errore.msg');
    if FileExists(MessageFile) then
    begin
      { an explanation kept when the next message (or anything else) starts }
      var Number := '';
      var Explained: TArray<string> := nil;
      var Lines := TFile.ReadAllLines(MessageFile, TEncoding.UTF8);
      var Marks := TRegExpr.Create('\\\w+\{([^}]*)\}');
      try
        for var Index := 0 to Length(Lines) do
        begin
          var Line := if Index < Length(Lines) then Lines[Index] else '';
          if Line.StartsWith('%') and (Number <> '') then
          begin
            var Said := Marks.Replace(Trim(Copy(Line, 2, MaxInt)), '$1', True);
            if (Said <> '') and not Said.StartsWith('\') then
              Explained := Explained + [Said];
            Continue;
          end;
          if (Number <> '') and (Length(Explained) > 0) then
            MessageExplanations.Values[Number] := string.Join(#10, Explained);
          Number := '';
          Explained := nil;
          if (Pos('=', Line) > 0) and not Line.StartsWith('#') then
          begin
            var Digits := Copy(Line, Pos('=', Line) + 1, 5);
            if (Length(Digits) = 5) and (StrToIntDef(Digits, -1) >= 0) then
              Number := IntToStr(StrToInt(Digits));
          end;
        end;
      finally
        Marks.Free;
      end;
    end;
  end;
  Result := MessageExplanations.Values[IntToStr(StrToIntDef(ANumber, -1))].Replace(#10, sLineBreak);
end;

procedure TIdeShell.RefreshMessageInfo;
begin
  if MessageInfoTree = nil then
    Exit;
  MessageInfoTree.RootNodes.Clear;
  var Numbers := TRegExpr.Create('\((\d{4,5})\)');
  try
    for var Diagnostic in FDiagnostics do
      if Numbers.Exec(Diagnostic.Message) then
      begin
        var Explained := MessageExplanation(Numbers.&Match[1]);
        if Explained = '' then
          Continue;
        var Node := TTreeNode(MessageInfoTree.RootNodes.Add);
        Node.Text := Format('%s(%d) %s: %s', [ExtractFileName(Diagnostic.FileName), Diagnostic.Line, Diagnostic.Severity,
          Diagnostic.Message]);
        for var Line in Explained.Split([sLineBreak]) do
          Node.AddChild(Line);
        Node.Expanded := True;
      end;
  finally
    Numbers.Free;
  end;
  MessageInfoTree.Invalidate;
end;

procedure TIdeShell.RefillErrors;
begin
  { the build's, then the open files' quick ones (Error Insight, inspections) on lines the build has not marked }
  ErrorRows := FDiagnostics;
  for var Quick in QuickDiagnostics do
  begin
    var Marked := False;
    for var Diagnostic in FDiagnostics do
      if (Diagnostic.Line = Quick.Line) and SameText(ExpandFileName(Diagnostic.FileName), ExpandFileName(Quick.FileName)) then
        Marked := True;
    if not Marked then
      ErrorRows := ErrorRows + [Quick];
  end;
  Errors.Items.BeginUpdate;
  try
    Errors.Items.Clear;
    for var Diagnostic in ErrorRows do
      Errors.Items.Add(Format('%s(%d,%d) %s: %s', [ExtractFileName(Diagnostic.FileName), Diagnostic.Line, Diagnostic.Column,
        Diagnostic.Severity, Diagnostic.Message]));
  finally
    Errors.Items.EndUpdate;
  end;
  RefreshMessageInfo;
end;

procedure TIdeShell.ShowDiagnostics;
begin
  { the check's files where they are, then the quick marks on lines it has not marked }
  var ADiagnostics: TArray<TDiagnostic> := nil;
  for var Diagnostic in CheckedDiagnostics do
  begin
    var Mapped := Diagnostic;
    if (CheckedFrom <> '') and SameText(Copy(Mapped.FileName, 1, Length(CheckedFrom)), CheckedFrom) then
      Mapped.FileName := CheckedTo + Copy(Mapped.FileName, Length(CheckedFrom) + 1, MaxInt);
    ADiagnostics := ADiagnostics + [Mapped];
  end;
  for var Quick in QuickDiagnostics do
  begin
    var Marked := False;
    for var Diagnostic in ADiagnostics do
      if (Diagnostic.Line = Quick.Line) and SameText(ExpandFileName(Diagnostic.FileName), ExpandFileName(Quick.FileName)) then
        Marked := True;
    if not Marked then
      ADiagnostics := ADiagnostics + [Quick];
  end;
  var AFrom := '';
  var ATo := '';
  InsightErrors := 0;
  for var Index := 0 to Tabs.PageCount - 1 do
  begin
    var Page := Tabs.Pages[Index];
    if (Page.ControlCount = 0) or not (Page.Controls[0] is TSCCodeEditor) then
      Continue;
    var Editor := TSCCodeEditor(Page.Controls[0]);
    var Markers: TArray<TEditorMarker> := nil;
    for var Diagnostic in ADiagnostics do
    begin
      var FileName := Diagnostic.FileName;
      if (AFrom <> '') and SameText(Copy(FileName, 1, Length(AFrom)), AFrom) then
        FileName := ATo + Copy(FileName, Length(AFrom) + 1, MaxInt);
      if not SameText(ExpandFileName(FileName), ExpandFileName(Page.Hint)) or (Diagnostic.Line < 1) then
        Continue;
      { the compiler's closing "There were N errors" is no place in the code }
      if Diagnostic.Message.StartsWith('(10026)') then
        Continue;
      var IsError := SameText(Diagnostic.Severity, 'error') or SameText(Diagnostic.Severity, 'fatal');
      { a hint (an unused local variable): grey, the code it marks not needed }
      var IsHint := SameText(Diagnostic.Severity, 'hint');
      if not IsError and not IsHint and not SameText(Diagnostic.Severity, 'warning') then
        Continue;
      if IsError then
        Inc(InsightErrors);
      { the identifier at the column (columns from 0 here), at least one character }
      var Line0 := Diagnostic.Line - 1;
      if Line0 >= Editor.Lines.Count then
        Continue;
      var LineText := Editor.Lines[Line0];
      var StartCol := Max(0, Diagnostic.Column - 1);
      var EndCol := StartCol;
      while (EndCol < Length(LineText)) and CharInSet(LineText[EndCol + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
        Inc(EndCol);
      if EndCol = StartCol then
        EndCol := Min(StartCol + 1, Max(Length(LineText), StartCol + 1));
      { what nothing uses (a hint, a unit of uses): faded - a declaration of that name alone, its whole line }
      var Faded := Options.FadeUnused and (IsHint or Diagnostic.Message.Contains(' is not used here'));
      var Sole := False;
      if IsHint then
      begin
        var Name := Copy(LineText, StartCol + 1, EndCol - StartCol);
        var Declared := Trim(LineText);
        var Lowered := LowerCase(Declared);
        for var Keyword in ['procedure ', 'function ', 'constructor ', 'destructor ', 'property ', 'class procedure ',
          'class function ', 'const ', 'type ', 'var '] do
          if Lowered.StartsWith(Keyword) then
          begin
            Declared := TrimLeft(Copy(Declared, Length(Keyword) + 1, MaxInt));
            Break;
          end;
        { the line declares this name and no other: "Name: T;", "procedure Name(...);" }
        var AfterName := TrimLeft(Copy(Declared, Length(Name) + 1, MaxInt));
        if (Name <> '') and SameText(Copy(Declared, 1, Length(Name)), Name) and (AfterName <> '') and
          CharInSet(AfterName[1], [':', '(', ';', '=']) then
          Sole := True;
        if Sole and Faded then
        begin
          StartCol := Length(LineText) - Length(TrimLeft(LineText));
          EndCol := Length(TrimRight(LineText));
        end;
      end;
      var Marker: TEditorMarker;
      Marker.Range.StartLine := Line0 + 1;
      Marker.Range.StartColumn := StartCol + 1;
      Marker.Range.EndLine := Line0 + 1;
      Marker.Range.EndColumn := EndCol + 1;
      Marker.Message := Diagnostic.Message;
      Marker.Title := '';
      Marker.Severity := if IsError then esError else if IsHint then esHint else esWarning;
      Marker.Faded := Faded;
      Marker.Fixes := DiagnosticFixes(Editor, Diagnostic, Line0, Max(0, Diagnostic.Column - 1), Sole);
      Markers := Markers + [Marker];
    end;
    Editor.SetMarkers(Markers);
  end;
end;

{ "Name := Name;" alone on its line (a dotted name) }
function IsSelfAssignment(const AStatement: string): Boolean;
begin
  Result := False;
  if not AStatement.EndsWith(';') then
    Exit;
  var Parts := Copy(AStatement, 1, Length(AStatement) - 1).Split([':=']);
  if Length(Parts) <> 2 then
    Exit;
  var Target := Trim(Parts[0]);
  Result := (Target <> '') and IsValidIdent(Target.Replace('.', '')) and SameText(Target, Trim(Parts[1]));
end;

{ a fix the IDE makes itself (a refactoring): outside the text, its id after #1 }
function IdeFix(const ATitle, AId: string): TEditorMarkerFix;
begin
  Result.Title := ATitle;
  Result.Range.StartLine := 0;
  Result.Range.StartColumn := 0;
  Result.Range.EndLine := 0;
  Result.Range.EndColumn := 0;
  Result.NewText := #1 + AId;
end;

{ a fix that puts AText for the line's characters AFrom..ATo (from 1, ATo not in it) }
function TextFix(const ATitle: string; ALine0, AFrom, ATo: Integer; const AText: string): TEditorMarkerFix;
begin
  Result.Title := ATitle;
  Result.Range.StartLine := ALine0 + 1;
  Result.Range.StartColumn := AFrom;
  Result.Range.EndLine := ALine0 + 1;
  Result.Range.EndColumn := ATo;
  Result.NewText := AText;
end;

{ Expand Selection: the smallest range around AStart..AStop (offsets in AText, its line ends LF) that is larger -
  a word, a dotted name, a bracket's inside then the bracket, the lines, a block's inside then the block (begin, try,
  case, asm, record, class ... end; repeat ... until), a routine or a type, the whole text; False: none larger }
function ExpandedRange(const AText: string; AStart, AStop: Integer; out ANewStart, ANewStop: Integer): Boolean;
var
  BestStart, BestStop: Integer;

  procedure Consider(AFrom, ATo: Integer);
  begin
    if (AFrom <= AStart) and (ATo >= AStop) and (ATo - AFrom > AStop - AStart) and
      ((BestStart < 0) or (ATo - AFrom < BestStop - BestStart)) then
    begin
      BestStart := AFrom;
      BestStop := ATo;
    end;
  end;

  function LineStart(AOffset: Integer): Integer;
  begin
    Result := Min(AOffset, Length(AText));
    while (Result > 0) and (AText[Result] <> #10) do
      Dec(Result);
  end;

  function LineStop(AOffset: Integer): Integer;
  begin
    Result := Max(AOffset, 0);
    while (Result < Length(AText)) and (AText[Result + 1] <> #10) do
      Inc(Result);
  end;

  { a whole line's offsets from its number (from 1) }
  function NthLineStart(ALine: Integer): Integer;
  begin
    Result := 0;
    var Line := 1;
    while (Line < ALine) and (Result < Length(AText)) do
    begin
      if AText[Result + 1] = #10 then
        Inc(Line);
      Inc(Result);
    end;
  end;

begin
  BestStart := -1;
  BestStop := -1;
  var Tokens := Tokenize(AText);
  var Count := Length(Tokens) - 1;
  var Brackets: TArray<Integer> := nil;
  var Blocks: TArray<Integer> := nil;
  for var Index := 0 to Count - 1 do
  begin
    var Token := Tokens[Index];
    var TokenStop := Token.Offset + Length(Token.Text);
    Consider(Token.Offset, TokenStop);
    { a dotted name from here }
    if Token.Kind = tkIdentifier then
    begin
      var Last := Index;
      while (Last + 2 < Count) and (Tokens[Last + 1].Text = '.') and (Tokens[Last + 2].Kind = tkIdentifier) do
        Inc(Last, 2);
      if Last > Index then
        Consider(Token.Offset, Tokens[Last].Offset + Length(Tokens[Last].Text));
    end;
    { brackets: their inside, then them }
    if (Token.Kind = tkSymbol) and ((Token.Text = '(') or (Token.Text = '[')) then
      Brackets := Brackets + [Index]
    else if (Token.Kind = tkSymbol) and ((Token.Text = ')') or (Token.Text = ']')) and (Brackets <> nil) then
    begin
      var Open := Brackets[High(Brackets)];
      SetLength(Brackets, Length(Brackets) - 1);
      if Index > Open + 1 then
        Consider(Tokens[Open + 1].Offset, Tokens[Index - 1].Offset + Length(Tokens[Index - 1].Text));
      Consider(Tokens[Open].Offset, TokenStop);
    end;
    { blocks: their inside, then them (with the ; after their end) }
    if Token.Kind = tkIdentifier then
    begin
      var Word := Token.Lower;
      var Opens := (Word = 'begin') or (Word = 'try') or (Word = 'case') or (Word = 'asm') or (Word = 'record') or
        (Word = 'repeat') or ((Word = 'class') and (Index > 0) and (Tokens[Index - 1].Text = '=') and
        (Tokens[Index + 1].Text <> ';') and not SameText(Tokens[Index + 1].Text, 'of'));
      if Opens then
        Blocks := Blocks + [Index]
      else if ((Word = 'end') or (Word = 'until')) and (Blocks <> nil) then
      begin
        var Open := Blocks[High(Blocks)];
        SetLength(Blocks, Length(Blocks) - 1);
        var Close := Index;
        { until: its condition up to the ; }
        if Word = 'until' then
          while (Close + 1 < Count) and (Tokens[Close + 1].Text <> ';') do
            Inc(Close);
        if Index > Open + 1 then
          Consider(Tokens[Open + 1].Offset, Tokens[Index - 1].Offset + Length(Tokens[Index - 1].Text));
        var Stop := Tokens[Close].Offset + Length(Tokens[Close].Text);
        if (Close + 1 < Count) and (Tokens[Close + 1].Text = ';') then
          Stop := Tokens[Close + 1].Offset + 1;
        Consider(Tokens[Open].Offset, Stop);
      end;
    end;
  end;
  { the lines (without the blanks around them) }
  var First := LineStart(AStart);
  var LastStop := LineStop(AStop);
  while (First < LastStop) and CharInSet(AText[First + 1], [' ', #9, #10]) do
    Inc(First);
  while (LastStop > First) and CharInSet(AText[LastStop], [' ', #9, #13]) do
    Dec(LastStop);
  Consider(First, LastStop);
  { the routines and types: their whole lines }
  var Outline := ParseOutline(AText);
  try
    for var Index := 0 to Outline.Root.Count - 1 do
      if Outline.Root[Index].EndLine >= Outline.Root[Index].Line then
        Consider(NthLineStart(Outline.Root[Index].Line), LineStop(NthLineStart(Outline.Root[Index].EndLine)));
    for var TypeNode in Outline.Types do
      if TypeNode.EndLine >= TypeNode.Line then
        Consider(NthLineStart(TypeNode.Line), LineStop(NthLineStart(TypeNode.EndLine)));
  finally
    Outline.Free;
  end;
  Consider(0, Length(AText));
  Result := BestStart >= 0;
  ANewStart := BestStart;
  ANewStop := BestStop;
end;

{ an editor position (Char from 1, Line from 0) as an offset in its text with LF line ends, and back }
function EditorOffset(AEditor: TSCCodeEditor; const APosition: TTextEditorTextPosition): Integer;
begin
  Result := 0;
  for var Line := 0 to Min(APosition.Line, AEditor.Lines.Count) - 1 do
    Inc(Result, Length(AEditor.Lines[Line]) + 1);
  Inc(Result, APosition.Char - 1);
end;

function EditorPosition(AEditor: TSCCodeEditor; AOffset: Integer): TTextEditorTextPosition;
begin
  var Line := 0;
  var Left := AOffset;
  while (Line < AEditor.Lines.Count - 1) and (Left > Length(AEditor.Lines[Line])) do
  begin
    Dec(Left, Length(AEditor.Lines[Line]) + 1);
    Inc(Line);
  end;
  Result := GetPosition(Left + 1, Line);
end;

procedure TIdeShell.ExpandSelection(AEditor: TSCCodeEditor);
begin
  if AEditor = nil then
    Exit;
  var Start, Stop: Integer;
  if AEditor.SelectionAvailable then
  begin
    Start := EditorOffset(AEditor, AEditor.SelectionStartPosition);
    Stop := EditorOffset(AEditor, AEditor.SelectionEndPosition);
  end
  else
  begin
    Start := EditorOffset(AEditor, AEditor.TextPosition);
    Stop := Start;
  end;
  var NewStart, NewStop: Integer;
  if not ExpandedRange(AEditor.Text.Replace(#13#10, #10), Start, Stop, NewStart, NewStop) then
    Exit;
  { a step after the last: kept for Shrink Selection; another selection starts again }
  if (ExpandEditor <> AEditor) or (ExpandLast <> Point(Start, Stop)) then
    ExpandHistory := nil;
  ExpandHistory := ExpandHistory + [Point(Start, Stop)];
  ExpandEditor := AEditor;
  ExpandLast := Point(NewStart, NewStop);
  AEditor.SelectionStartPosition := EditorPosition(AEditor, NewStart);
  AEditor.SelectionEndPosition := EditorPosition(AEditor, NewStop);
end;

procedure TIdeShell.ShrinkSelection(AEditor: TSCCodeEditor);
begin
  if (AEditor = nil) or (AEditor <> ExpandEditor) or (ExpandHistory = nil) then
    Exit;
  { only while the selection is Expand Selection's last }
  var Start := if AEditor.SelectionAvailable then EditorOffset(AEditor, AEditor.SelectionStartPosition)
    else EditorOffset(AEditor, AEditor.TextPosition);
  var Stop := if AEditor.SelectionAvailable then EditorOffset(AEditor, AEditor.SelectionEndPosition) else Start;
  if Point(Start, Stop) <> ExpandLast then
  begin
    ExpandHistory := nil;
    Exit;
  end;
  var Before := ExpandHistory[High(ExpandHistory)];
  SetLength(ExpandHistory, Length(ExpandHistory) - 1);
  ExpandLast := Before;
  if Before.X = Before.Y then
    AEditor.TextPosition := EditorPosition(AEditor, Before.X)
  else
  begin
    AEditor.SelectionStartPosition := EditorPosition(AEditor, Before.X);
    AEditor.SelectionEndPosition := EditorPosition(AEditor, Before.Y);
  end;
end;

{ how many edits (a character put, removed, changed, two swapped) make A into B, without regard to case }
function EditDistance(const A, B: string): Integer;
begin
  var Left := LowerCase(A);
  var Right := LowerCase(B);
  var Rows: TArray<TArray<Integer>>;
  SetLength(Rows, Length(Left) + 1, Length(Right) + 1);
  for var I := 0 to Length(Left) do
    Rows[I][0] := I;
  for var J := 0 to Length(Right) do
    Rows[0][J] := J;
  for var I := 1 to Length(Left) do
    for var J := 1 to Length(Right) do
    begin
      var Cost := if Left[I] = Right[J] then 0 else 1;
      Rows[I][J] := Min(Min(Rows[I - 1][J] + 1, Rows[I][J - 1] + 1), Rows[I - 1][J - 1] + Cost);
      if (I > 1) and (J > 1) and (Left[I] = Right[J - 1]) and (Left[I - 1] = Right[J]) then
        Rows[I][J] := Min(Rows[I][J], Rows[I - 2][J - 2] + 1);
    end;
  Result := Rows[Length(Left)][Length(Right)];
end;

{ the names in AText near AName (a typing slip: one edit, two for a longer name), the nearest first, three at most }
function SimilarNames(const AText, AName: string): TArray<string>;
begin
  Result := nil;
  var Limit := if Length(AName) <= 4 then 1 else 2;
  var Seen := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    Seen.Sorted := True;
    Seen.Duplicates := dupIgnore;
    for var Token in Tokenize(AText) do
      if (Token.Kind = tkIdentifier) and not SameText(Token.Text, AName) and not IsReservedWord(Token.Text) then
        Seen.Add(Token.Text);
    var Found: TArray<string> := nil;
    for var Distance := 1 to Limit do
      for var Candidate in Seen do
        if (Length(Found) < 3) and (EditDistance(Candidate, AName) = Distance) then
          Found := Found + [Candidate];
    Result := Found;
  finally
    Seen.Free;
  end;
end;

function TIdeShell.DiagnosticFixes(AEditor: TSCCodeEditor; const ADiagnostic: TDiagnostic; ALine0, AColumn0: Integer;
  ASole: Boolean): TArray<TEditorMarkerFix>;
begin
  Result := nil;
  var LineText := AEditor.Lines[ALine0];
  { the compiler's: a missing ; then do of - put after the code before the token it found (the line above when that
    token starts its line; not after a // comment) }
  var Message_ := ADiagnostic.Message;
  var ExpectedAt := Pos('" expected but ', Message_);
  var SyntaxAt := Pos('Syntax error, "', Message_);
  if (SyntaxAt > 0) and (ExpectedAt > SyntaxAt) then
  begin
    var WantedAt := SyntaxAt + Length('Syntax error, "');
    var Wanted := UpperCase(Copy(Message_, WantedAt, ExpectedAt - WantedAt));
    var Inserted := if Wanted = ';' then ';' else if (Wanted = 'THEN') or (Wanted = 'DO') or (Wanted = 'OF') then
      ' ' + LowerCase(Wanted) else '';
    if Inserted = '' then
      Exit;
    var AtLine := ALine0;
    var AtColumn := Min(AColumn0, Length(LineText));
    if Trim(Copy(LineText, 1, AtColumn)) = '' then
    begin
      AtLine := ALine0 - 1;
      while (AtLine >= 0) and (Trim(AEditor.Lines[AtLine]) = '') do
        Dec(AtLine);
      if (AtLine < 0) or AEditor.Lines[AtLine].Contains('//') then
        Exit;
      AtColumn := Length(TrimRight(AEditor.Lines[AtLine]));
    end
    else
      while (AtColumn > 0) and (LineText[AtColumn] = ' ') do
        Dec(AtColumn);
    Exit([TextFix(Format(SRes(@SFixInsert), [Trim(Inserted)]), AtLine, AtColumn + 1, AtColumn + 1, Inserted)]);
  end;
  { an unknown name: the names like it in the unit (a typing slip), then declare it }
  var UnknownAt := Pos('Identifier not found "', Message_);
  if UnknownAt > 0 then
  begin
    var Name := Copy(Message_, UnknownAt + Length('Identifier not found "'), MaxInt);
    Name := Copy(Name, 1, Pos('"', Name) - 1);
    if not IsValidIdent(Name) or not SameText(Copy(LineText, AColumn0 + 1, Length(Name)), Name) then
      Exit;
    for var Similar in SimilarNames(AEditor.Text, Name) do
      Result := Result + [TextFix(Format(SRes(@SFixSimilarName), [Similar]), ALine0, AColumn0 + 1,
        AColumn0 + 1 + Length(Name), Similar)];
    var Place := IntToStr(ALine0) + ':' + IntToStr(AColumn0);
    Result := Result + [IdeFix(PlainCaption(SRes(@SCmdRefactorDeclareVariable)), 'var:' + Place),
      IdeFix(PlainCaption(SRes(@SCmdRefactorDeclareField)), 'field:' + Place)];
    Exit;
  end;
  { a method declared without its body: Complete Class }
  if Message_.Contains('Forward declaration not solved') then
    Exit([IdeFix(PlainCaption(SRes(@SCompleteClass)), 'complete:' + IntToStr(ALine0))]);
  { an unused unit: it, or every unused one }
  if ADiagnostic.Message.StartsWith('unit ') and ADiagnostic.Message.Contains(' is not used here') then
  begin
    var UnitName := Copy(ADiagnostic.Message, 6, Pos(' is not used here', ADiagnostic.Message) - 6);
    Result := [IdeFix(Format(SRes(@SFixRemoveUnit), [UnitName]), 'unuses:' + UnitName),
      IdeFix(SRes(@SFixRemoveAllUnits), 'unusesAll')];
    Exit;
  end;
  { an unused declaration alone on its line: the line (and its var, when it was the only one) }
  if SameText(ADiagnostic.Severity, 'hint') and ASole then
  begin
    var First := ALine0;
    if (ALine0 > 0) and SameText(Trim(AEditor.Lines[ALine0 - 1]), 'var') and (ALine0 + 1 < AEditor.Lines.Count) and
      SameText(Trim(AEditor.Lines[ALine0 + 1]), 'begin') then
      First := ALine0 - 1;
    if ALine0 + 1 < AEditor.Lines.Count then
    begin
      var Fix: TEditorMarkerFix;
      Fix.Title := SRes(@SFixRemoveDeclaration);
      Fix.Range.StartLine := First + 1;
      Fix.Range.StartColumn := 1;
      Fix.Range.EndLine := ALine0 + 2;
      Fix.Range.EndColumn := 1;
      Fix.NewText := '';
      Result := [Fix];
    end;
    Exit;
  end;
  var Kind := ADiagnostic.Code;
  if Kind = 'boolean' then
  begin
    { "X = True", "X <> False": X; "X = False", "X <> True": not X (X a dotted name before the operator) }
    var Rest := Copy(LineText, AColumn0 + 1, MaxInt);
    var Operator_ := if Rest.StartsWith('<>') then '<>' else if Rest.StartsWith('=') then '=' else '';
    if Operator_ = '' then
      Exit;
    var WordAt := Length(Operator_) + 1;
    while (WordAt <= Length(Rest)) and (Rest[WordAt] = ' ') do
      Inc(WordAt);
    var WordEnd := WordAt;
    while (WordEnd <= Length(Rest)) and CharInSet(Rest[WordEnd], ['A'..'Z', 'a'..'z']) do
      Inc(WordEnd);
    var Literal := Copy(Rest, WordAt, WordEnd - WordAt);
    if not SameText(Literal, 'True') and not SameText(Literal, 'False') then
      Exit;
    var NameEnd := AColumn0;
    while (NameEnd > 0) and (LineText[NameEnd] = ' ') do
      Dec(NameEnd);
    var NameStart := NameEnd;
    while (NameStart > 0) and CharInSet(LineText[NameStart], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do
      Dec(NameStart);
    var Name := Copy(LineText, NameStart + 1, NameEnd - NameStart);
    if not IsValidIdent(Name.Replace('.', '')) then
      Exit;
    var Positive := (Operator_ = '=') = SameText(Literal, 'True');
    Result := [TextFix(SRes(@SFixBoolean), ALine0, NameStart + 1, AColumn0 + WordEnd,
      if Positive then Name else 'not ' + Name)];
  end
  else if Kind = 'destroy' then
    Result := [TextFix(SRes(@SFixFree), ALine0, AColumn0 + 1, AColumn0 + 1 + Length('Destroy'), 'Free')]
  else if Kind = 'raiseCast' then
  begin
    var NameEnd := AColumn0;
    while (NameEnd < Length(LineText)) and CharInSet(LineText[NameEnd + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
      Inc(NameEnd);
    var Name := Copy(LineText, AColumn0 + 1, NameEnd - AColumn0);
    Result := [TextFix(Format(SRes(@SFixCreate), [Name]), ALine0, NameEnd + 1, NameEnd + 1, '.Create')];
  end
  else if (Kind = 'self') and (ALine0 + 1 < AEditor.Lines.Count) and IsSelfAssignment(Trim(LineText)) then
  begin
    var Fix: TEditorMarkerFix;
    Fix.Title := SRes(@SFixRemoveStatement);
    Fix.Range.StartLine := ALine0 + 1;
    Fix.Range.StartColumn := 1;
    Fix.Range.EndLine := ALine0 + 2;
    Fix.Range.EndColumn := 1;
    Fix.NewText := '';
    Result := [Fix];
  end
  else if Kind = 'with' then
    Result := [IdeFix(PlainCaption(SRes(@SCmdRefactorRemoveWith)), 'with:' + IntToStr(ALine0))];
end;

procedure TIdeShell.ApplyEditorFix(AEditor: TSCCodeEditor; const AFix: TEditorMarkerFix);
begin
  if AEditor = nil then
    Exit;
  if not AFix.NewText.StartsWith(#1) then
  begin
    AEditor.ApplyMarkerFix(AFix);
    Exit;
  end;
  var Id := Copy(AFix.NewText, 2, MaxInt);
  if Id.StartsWith('unuses:') then
    RemoveUsesUnits(AEditor, [Copy(Id, 8, MaxInt)])
  else if Id = 'unusesAll' then
  begin
    { every unit the check found unused in this file }
    var Names: TArray<string> := nil;
    var FileName := '';
    for var Index := 0 to Tabs.PageCount - 1 do
      if (Tabs.Pages[Index].ControlCount > 0) and (Tabs.Pages[Index].Controls[0] = AEditor) then
        FileName := Tabs.Pages[Index].Hint;
    for var Diagnostic in CheckedDiagnostics do
      if Diagnostic.Message.StartsWith('unit ') and Diagnostic.Message.Contains(' is not used here') and
        SameText(ExtractFileName(Diagnostic.FileName), ExtractFileName(FileName)) then
        Names := Names + [Copy(Diagnostic.Message, 6, Pos(' is not used here', Diagnostic.Message) - 6)];
    RemoveUsesUnits(AEditor, Names);
  end
  else if Id.StartsWith('with:') then
  begin
    AEditor.TextPosition := GetPosition(1, StrToIntDef(Copy(Id, 6, MaxInt), 0));
    RemoveWith(AEditor);
  end
  else if Id.StartsWith('var:') or Id.StartsWith('field:') then
  begin
    { the name's place (line:column, from 0), then Declare Variable or Field }
    var Place := Copy(Id, Pos(':', Id) + 1, MaxInt).Split([':']);
    if Length(Place) = 2 then
    begin
      AEditor.TextPosition := GetPosition(StrToIntDef(Place[1], 0) + 1, StrToIntDef(Place[0], 0));
      DeclareCommand(Id.StartsWith('field:'));
    end;
  end
  else if Id.StartsWith('complete:') then
  begin
    AEditor.TextPosition := GetPosition(1, StrToIntDef(Copy(Id, 10, MaxInt), 0));
    CompleteClass(AEditor);
  end;
end;

procedure TIdeShell.EditorLightBulbClick(ASender: TObject);
begin
  QuickFixCommand;
end;

procedure TIdeShell.EditorChanged(Sender: TObject);
begin
  { a Markdown file's preview follows its text }
  if (Sender is TSCCodeEditor) and Assigned(TSCCodeEditor(Sender).Parent) then
  begin
    var Preview := TSCCodeEditor(Sender).Parent.FindComponent('MarkdownPreview');
    if Preview is TMarkdownViewer then
      TMarkdownViewer(Preview).Markdown := TSCCodeEditor(Sender).Text;
  end;
  { the names' kinds are made again at the next paint }
  NameKindsEditor := nil;
  { typing: the check waits until it stops }
  if Assigned(InsightTimer) and (Sender is TSCCodeEditor) then
  begin
    InsightTimer.Enabled := False;
    InsightTimer.Enabled := True;
  end;
end;

function TIdeShell.InsightShadow: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'lumi-insight-' + IntToStr(GetCurrentProcessId));
end;

procedure TIdeShell.InsightTick(Sender: TObject);
begin
  InsightTimer.Enabled := False;
  { the active unit's sure mistakes at once; the compiler's check (a project's) after }
  var Active := ActiveEditor;
  if Assigned(Active) and Assigned(Tabs.ActivePage) then
    QuickCheck(Active, Tabs.ActivePage.Hint);
  if InsightRunning or not HasProject then
    Exit;
  InsightRunning := True;
  var Folder := IncludeTrailingPathDelimiter(FFolder);
  var Shadow := IncludeTrailingPathDelimiter(InsightShadow);
  { the project's sources into the copy (not its compiler output), the unsaved texts over them }
  ForceDirectories(Shadow);
  for var FileName in TDirectory.GetFiles(Folder, '*', TSearchOption.soAllDirectories) do
  begin
    var Relative := Copy(FileName, Length(Folder) + 1, MaxInt);
    if Relative.StartsWith('out\') or Relative.StartsWith('lib\') or Relative.StartsWith('.git\') then
      Continue;
    ForceDirectories(ExtractFilePath(Shadow + Relative));
    TFile.Copy(FileName, Shadow + Relative, True);
  end;
  for var Index := 0 to Tabs.PageCount - 1 do
  begin
    var Page := Tabs.Pages[Index];
    { every open text: what is in the editor is what is checked }
    if (Page.ControlCount > 0) and (Page.Controls[0] is TSCCodeEditor) and
      SameText(Copy(Page.Hint, 1, Length(Folder)), Folder) then
      TFile.WriteAllText(Shadow + Copy(Page.Hint, Length(Folder) + 1, MaxInt), TSCCodeEditor(Page.Controls[0]).Text,
        TEncoding.UTF8);
  end;
  var Lumi := GetEnvironmentVariable('LUMI');
  if Lumi = '' then
    Lumi := 'E:\ide\platform\bin\lumi.exe';
  var Checked := TThread.CreateAnonymousThread(
    procedure
    begin
      var Report := '';
      try
        RunCommand(Lumi, ['check', ExcludeTrailingPathDelimiter(Shadow), '--json'], Report, [poNoConsole]);
      except
        Report := '';
      end;
      UI.Forms.Queue(
        procedure
        begin
          InsightRunning := False;
          var Found: TArray<TDiagnostic> := nil;
          var Start := Pos('{', Report);
          if Start > 0 then
          begin
            var Root := ParseJsonObject(Copy(Report, Start, MaxInt));
            if Assigned(Root) then
              try
                if Root.Contains('diagnostics') then
                begin
                  var List := Root.A['diagnostics'];
                  for var Index := 0 to List.Count - 1 do
                  begin
                    var Item := List.O[Index];
                    var Diagnostic: TDiagnostic;
                    Diagnostic.FileName := Item.S['file'];
                    Diagnostic.Line := Item.I['line'];
                    Diagnostic.Column := Item.I['column'];
                    Diagnostic.Severity := Item.S['severity'];
                    Diagnostic.Message := Item.S['message'];
        Diagnostic.Code := Item.S['code'];
                    Found := Found + [Diagnostic];
                  end;
                end;
              finally
                Root.Free;
              end;
          end;
          MarkDiagnostics(Found, Shadow, Folder);
        end);
    end);
  Checked.FreeOnTerminate := True;
  Checked.Start;
end;

procedure TIdeShell.ViewUnits;
begin
  var Units := ProjectUnits;
  var Index := ChooseFrom(PlainCaption(SRes(@SCmdViewUnits)), Units);
  if (Index >= 0) and (Index < Length(Units)) then
    OpenFile(Units[Index]);
end;

procedure TIdeShell.ViewForms;
begin
  var Forms := ProjectForms;
  var Index := ChooseFrom(PlainCaption(SRes(@SCmdViewForms)), Forms);
  if (Index >= 0) and (Index < Length(Forms)) then
    OpenDesign(Forms[Index]);
end;
procedure TIdeShell.GoToLineAsked;
begin
  var Editor := ActiveEditor;
  if Editor = nil then
    Exit;
  var Answer := IntToStr(Editor.TextPosition.Line + 1);
  if SCInputQuery(PlainCaption(SRes(@SCmdSearchGoToLine)), SRes(@SPromptLineNumber), Answer) then
  begin
    var LineNumber := StrToIntDef(Trim(Answer), 0);
    if (LineNumber >= 1) and (LineNumber <= Editor.Lines.Count) then
      Editor.GoToLine(LineNumber);
  end;
end;

procedure TIdeShell.RunProgram;
begin
  if Assigned(Running) and Running.Running then
  begin
    Log(SRes(@SLogRunBusy, [ExtractFileName(LastOutput)]));
    Exit;
  end;
  FreeAndNil(Running);
  if (LastOutput = '') or not FileExists(LastOutput) then
    Exit;
  Running := TProcess.Create(nil);
  Running.Executable := LastOutput;
  for var Argument in SplitArguments(RunParameters) do
    Running.Parameters.Add(Argument);
  Running.CurrentDirectory := ExtractFilePath(LastOutput);
  Running.Options := [];
  StartLeakReport(LastOutput);
  try
    Running.Execute;
  finally
    StopLeakReport;
  end;
  LastRunExitCode := -1;
  Log(SRes(@SLogRun, [ExtractFileName(LastOutput)]));
end;

procedure TIdeShell.ResetProgram;
begin
  if Assigned(Running) and Running.Running then
  begin
    Running.Terminate(1);
    Log(SRes(@SLogReset, [ExtractFileName(LastOutput)]));
  end;
end;

{ the program ended: its exit code, once }
procedure TIdeShell.WatchProgram;
begin
  if Assigned(Running) and not Running.Running then
  begin
    LastRunExitCode := Running.ExitCode;
    Log(SRes(@SLogRunEnded, [ExtractFileName(LastOutput), LastRunExitCode]));
    FreeAndNil(Running);
    ShowLeaks;
  end;
end;

procedure TIdeShell.StartLeakReport(const AProgram: string);
begin
  { Delphi's user overrides (Tools > Options > Environment Variables): the started program inherits them; the
    IDE's own values are put back after (StopLeakReport) }
  SavedEnvironment := nil;
  for var Line in Options.EnvironmentOverrides.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
  begin
    var At := Pos('=', Line);
    if At < 2 then
      Continue;
    var Name := Trim(Copy(Line, 1, At - 1));
    SavedEnvironment := SavedEnvironment + [Name + '=' + GetEnvironmentVariable(Name)];
    SetEnvironmentVariableW(PWideChar(UnicodeString(Name)), PWideChar(UnicodeString(Copy(Line, At + 1, MaxInt))));
  end;
  LeakProgram := '';
  LeakReport := '';
  if (AProgram = '') or not FileExists(AProgram) or ((FFolder <> '') and not LeakReportWanted(FFolder)) then
    Exit;
  LeakProgram := AProgram;
  LeakReport := ExtractFilePath(AProgram) + 'leaks.json';
  SysUtils.DeleteFile(LeakReport);
  { the started program inherits it (the IDE's own report started with the IDE) }
  SetEnvironmentVariableW('LUMI_LEAKS', PWideChar(UnicodeString(LeakReport)));
end;

procedure TIdeShell.StopLeakReport;
begin
  { nothing else the IDE starts (the compiler, a terminal) gets it }
  SetEnvironmentVariableW('LUMI_LEAKS', nil);
  for var Saved in SavedEnvironment do
  begin
    var At := Pos('=', Saved);
    var Name := Copy(Saved, 1, At - 1);
    var Value := Copy(Saved, At + 1, MaxInt);
    if Value = '' then
      SetEnvironmentVariableW(PWideChar(UnicodeString(Name)), nil)
    else
      SetEnvironmentVariableW(PWideChar(UnicodeString(Name)), PWideChar(UnicodeString(Value)));
  end;
  SavedEnvironment := nil;
end;

{ a package's source file as its debug information names it (relative to where it was built): found in the platform's
  source folder (beside the package's bin) by its path's end; not found - the name as given }
function PackageSourceFile(const AModule, AFile: string): string;
begin
  Result := AFile;
  { the nearest folder up from the package's with a source folder (bin's parent; a pilot's run folder is deeper) }
  var Root := '';
  var Folder := ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(AModule)));
  for var Depth := 1 to 8 do
  begin
    if DirectoryExists(Folder + '\source\rtl') then
    begin
      Root := Folder + '\source';
      Break;
    end;
    var Parent := ExcludeTrailingPathDelimiter(ExtractFilePath(Folder));
    if (Parent = Folder) or (Parent = '') then
      Break;
    Folder := Parent;
  end;
  if Root = '' then
    Exit;
  { its path without the leading ..\ steps: the end a match must have }
  var Tail := AFile.Replace('/', '\');
  while Tail.StartsWith('..\') or Tail.StartsWith('.\') do
    Tail := Copy(Tail, Pos('\', Tail) + 1, MaxInt);
  for var Candidate in TDirectory.GetFiles(Root, ExtractFileName(Tail), TSearchOption.soAllDirectories) do
    if Candidate.ToLower.EndsWith('\' + Tail.ToLower) then
      Exit(Candidate);
end;

procedure TIdeShell.ShowLeaks;
begin
  if (LeakReport = '') or not FileExists(LeakReport) then
    Exit;
  var Report := TStringList.Create;
  var Groups: TArray<TJsonObject> := nil;
  var Where := TStringList.Create;
  try
    Report.LoadFromFile(LeakReport, TEncoding.UTF8);
    SysUtils.DeleteFile(LeakReport);
    var Done: TJsonObject := nil;
    var ProgramName := ExtractFileName(LeakProgram);
    var Offsets: TArray<string> := nil;
    for var Line in Report do
    begin
      var Item := ParseJsonObject(Line);
      if Item = nil then
        Continue;
      Groups := Groups + [Item];
      if Item.S['kind'] = 'done' then
        Done := Item
      else
        for var Index := 0 to Item.A['stack'].Count - 1 do
        begin
          var Frame := Item.A['stack'].S[Index];
          if SameText(Copy(Frame, 1, Length(ProgramName) + 1), ProgramName + '+') then
            Offsets := Offsets + [Copy(Frame, Length(ProgramName) + 2, MaxInt)]
          { a package's: as it is (lumidbg reads the package's .dbg) }
          else if Frame.ToLower.Contains('.fpl+') then
            Offsets := Offsets + [Frame];
        end;
    end;
    { the program's return addresses: their lines, from its debug information (lumidbg where) }
    if Length(Offsets) > 0 then
    begin
      var Lumi := GetEnvironmentVariable('LUMI');
      if Lumi = '' then
        Lumi := 'E:\ide\platform\bin\lumi.exe';
      var Answer := '';
      RunCommand(ExtractFilePath(Lumi) + 'lumidbg.exe', ['where', LeakProgram] + Offsets, Answer, [poNoConsole]);
      for var Line in Answer.Split([#10]) do
      begin
        var Event := ParseJsonObject(Trim(Line));
        if Event = nil then
          Continue;
        try
          if Event.Contains('file') and Event.Contains('module') then
            Where.Values[UpperCase(Event.S['offset'])] := PackageSourceFile(Event.S['module'], Event.S['file']) + '|' +
              IntToStr(Event.I['line'])
          else if Event.Contains('file') then
          begin
            var FileName := ExpandFileName(ExtractFilePath(LeakProgram) + Event.S['file']);
            if not FileExists(FileName) and (FFolder <> '') then
              FileName := TPath.Combine(FFolder, ExtractFileName(Event.S['file']));
            Where.Values[UpperCase(Event.S['offset'])] := FileName + '|' + IntToStr(Event.I['line']);
          end;
        finally
          Event.Free;
        end;
      end;
    end;
    LeakTree.RootNodes.Clear;
    for var Item in Groups do
    begin
      if Item.S['kind'] = 'done' then
        Continue;
      var Name := Item.S['name'];
      if Item.S['kind'] = 'block' then
        Name := SRes(@SLeakBlock);
      var Group := TTreeNode(LeakTree.RootNodes.Add);
      Group.Text := SRes(@SLeakGroup, [Name, Item.I['count'], Item.L['bytes']]);
      if Item.Contains('sample') then
        Group.SubText := '''' + Item.S['sample'] + '''';
      { its stack: the program's frames as file(line) and the line's text, the packages' as they are }
      for var Index := 0 to Item.A['stack'].Count - 1 do
      begin
        var Frame := Item.A['stack'].S[Index];
        var Place := '';
        if SameText(Copy(Frame, 1, Length(ProgramName) + 1), ProgramName + '+') then
          Place := Where.Values[UpperCase(Copy(Frame, Length(ProgramName) + 2, MaxInt))]
        else
          Place := Where.Values[UpperCase(Frame)];
        var FrameNode := Group.AddChild(Frame);
        if Place <> '' then
        begin
          var Parts := Place.Split(['|']);
          var LineNumber := StrToIntDef(Parts[1], 0);
          FrameNode.Text := ExtractFileName(Parts[0]) + '(' + Parts[1] + ')';
          FrameNode.Hint := Place;
          if FileExists(Parts[0]) then
          begin
            var Source := TFile.ReadAllLines(Parts[0]);
            if (LineNumber >= 1) and (LineNumber <= Length(Source)) then
              FrameNode.SubText := Trim(Source[LineNumber - 1]);
          end;
          { the first of the program's frames: where it was made }
          if not Group.Expanded then
            Group.Expanded := True;
        end;
      end;
    end;
    LeakTree.Invalidate;
    if Assigned(Done) and (Done.I['count'] > 0) then
    begin
      Log(SRes(@SLeaksFound, [Done.I['count'], Done.L['bytes']]));
      ShowBottomPanel('leaks');
    end;
  finally
    Where.Free;
    for var Item in Groups do
      Item.Free;
    Report.Free;
  end;
end;

procedure TIdeShell.LeakNodeDblClick(ANode: TTreeNode);
begin
  if (ANode = nil) or (ANode.Hint = '') then
    Exit;
  var Parts := ANode.Hint.Split(['|']);
  if (Length(Parts) <> 2) or not FileExists(Parts[0]) then
    Exit;
  RecordPlace;
  var Editor := OpenFile(Parts[0]);
  if Editor = nil then
    Exit;
  Editor.TextPosition := GetPosition(1, StrToIntDef(Parts[1], 1) - 1);
  Editor.SetFocus;
end;

procedure TIdeShell.GoToDiagnostic(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= Length(ErrorRows)) then
    Exit;
  var Diagnostic := ErrorRows[AIndex];
  RecordPlace;
  var Editor := OpenFile(Diagnostic.FileName);
  { diagnostics count lines from 1, the editor from 0; columns from 1 in both }
  Editor.TextPosition := GetPosition(Diagnostic.Column, Diagnostic.Line - 1);
  Editor.SetFocus;
end;

procedure TIdeShell.TreeNodeDblClick(ANode: TTreeNode);
begin
  { a project of the group: it becomes the active one (Delphi's) }
  if Assigned(ANode) and (GroupFile <> '') and DirectoryExists(ANode.Hint) then
  begin
    OpenFolder(ANode.Hint);
    Exit;
  end;
  if Assigned(ANode) and (ANode.Hint <> '') and FileExists(ANode.Hint) then
    OpenFile(ANode.Hint);
end;

procedure TIdeShell.ErrorDblClick(ASender: TObject; AIndex: Integer);
begin
  GoToDiagnostic(AIndex);
end;

{ a folder and all in it, hidden and read-only ones too }
procedure RemoveTree(const AFolder: string);
begin
  var Found: TSearchRec;
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*', faAnyFile, Found) = 0 then
    try
      repeat
        if (Found.Name = '.') or (Found.Name = '..') then
          Continue;
        var Path := IncludeTrailingPathDelimiter(AFolder) + Found.Name;
        FileSetAttr(Path, 0);
        if (Found.Attr and faDirectory) <> 0 then
          RemoveTree(Path)
        else
          SysUtils.DeleteFile(Path);
      until FindNext(Found) <> 0;
    finally
      SysUtils.FindClose(Found);
    end;
  FileSetAttr(AFolder, 0);
  RemoveDir(AFolder);
end;

{ a key as the menus write it: Shift+Ctrl+Alt+<key> }
{ a key a text box edits with (its own, not the IDE's shortcut while it is focused) }
function IsTextEditingKey(const AText: string): Boolean;
begin
  Result := (AText <> '') and (Pos('|' + AText + '|', '|Del|Ctrl+Z|Shift+Ctrl+Z|Ctrl+X|Ctrl+C|Ctrl+V|Ctrl+A|') > 0);
end;

function ShortcutText(AKey: Word; AShift: TShiftState): string;
begin
  var Name := '';
  case AKey of
    VK_F1..VK_F12: Name := 'F' + IntToStr(AKey - VK_F1 + 1);
    VK_RETURN: Name := 'Enter';
    VK_DELETE: Name := 'Del';
    VK_END: Name := 'End';
    $BA: Name := ';';
    $BB: Name := '=';
    $BC: Name := ',';
    $BD: Name := '-';
    $BE: Name := '.';
    $BF: Name := '/';
    Ord('0')..Ord('9'), Ord('A')..Ord('Z'): Name := Chr(AKey);
  else
    Exit('');
  end;
  Result := '';
  if ssShift in AShift then Result := Result + 'Shift+';
  if ssCtrl in AShift then Result := Result + 'Ctrl+';
  if ssAlt in AShift then Result := Result + 'Alt+';
  Result := Result + Name;
end;

procedure TIdeShell.ShellKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { the command whose shortcut the key is }
  var Text := ShortcutText(Key, Shift * [ssShift, ssCtrl, ssAlt]);
  if TextBoxFocused and IsTextEditingKey(Text) then
    Exit;
  if (Text <> '') and RunShortcut(Text) then
    Key := 0;
end;

function TIdeShell.TextBoxFocused: Boolean;
begin
  var Focused := UI.Controls.TWinControl(Self).FocusedControl;
  Result := (Focused is SCEdit.TCustomEdit) or (Focused is SCMemo.TMemo) or (Focused is TSCTerminal);
end;

procedure TIdeShell.ShellShortCut(var Msg: TWMKey; var Handled: Boolean);
begin
  { a text box focused (the inspector's value, a search box, a dialog's field, the terminal) keeps its editing
    keys: Del and Ctrl+Z/X/C/V/A are its own there, not Edit > Delete's and the rest (the menu bar takes a
    shortcut before any control - Del deleted the component selected on the form, Ctrl+A selected them all) }
  if not TextBoxFocused then
    Exit;
  var Shift: TShiftState := [];
  if GetKeyState(VK_SHIFT) < 0 then
    Include(Shift, ssShift);
  if GetKeyState(VK_CONTROL) < 0 then
    Include(Shift, ssCtrl);
  if (Msg.Msg = WM_SYSKEYDOWN) or (GetKeyState(VK_MENU) < 0) then
    Include(Shift, ssAlt);
  if not IsTextEditingKey(ShortcutText(Msg.CharCode, Shift)) then
    Exit;
  UI.Controls.TWinControl(Self).FocusedControl.Perform(WM_KEYDOWN, Msg.CharCode, Msg.KeyData);
  Handled := True;
end;
end.
