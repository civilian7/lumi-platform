unit SHDocVw_TLB;

{ The type library SHDocVw 1.1 (ieframe.dll), imported by Component > Import Component: its interfaces, dispinterfaces,
  enumerations, records, the creators of its classes (CoX.Create) and the classes of its controls. Import it again rather than
  changing it. }

interface

{$REGION 'uses'}
uses
  Winapi.Windows,
  Winapi.ActiveX,
  System.Classes,
  Vcl.OleControl,
  System.Win.ComObj;
{$ENDREGION}

const
  SHDocVw_TLBMajorVersion = 1;
  SHDocVw_TLBMinorVersion = 1;

  LIBID_SHDocVw: TGUID = '{EAB22AC0-30C1-11CF-A7EB-0000C05BAE0B}';

  IID_IWebBrowser: TGUID = '{EAB22AC1-30C1-11CF-A7EB-0000C05BAE0B}';
  DIID_IWebBrowserDisp: TGUID = '{EAB22AC1-30C1-11CF-A7EB-0000C05BAE0B}';
  DIID_DWebBrowserEvents: TGUID = '{EAB22AC2-30C1-11CF-A7EB-0000C05BAE0B}';
  IID_IWebBrowserApp: TGUID = '{0002DF05-0000-0000-C000-000000000046}';
  DIID_IWebBrowserAppDisp: TGUID = '{0002DF05-0000-0000-C000-000000000046}';
  IID_IWebBrowser2: TGUID = '{D30C1661-CDAF-11D0-8A3E-00C04FC9E26E}';
  DIID_IWebBrowser2Disp: TGUID = '{D30C1661-CDAF-11D0-8A3E-00C04FC9E26E}';
  DIID_DWebBrowserEvents2: TGUID = '{34A715A0-6587-11D0-924A-0020AFC7AC4D}';
  CLASS_WebBrowser_V1: TGUID = '{EAB22AC3-30C1-11CF-A7EB-0000C05BAE0B}';
  CLASS_WebBrowser: TGUID = '{8856F961-340A-11D0-A96B-00C04FD705A2}';
  CLASS_InternetExplorer: TGUID = '{0002DF01-0000-0000-C000-000000000046}';
  CLASS_InternetExplorerMedium: TGUID = '{D5E8041D-920F-45E9-B8FB-B1DEB82C6E5E}';
  CLASS_ShellBrowserWindow: TGUID = '{C08AFD90-F2A1-11D1-8455-00A0C91F3880}';
  DIID_DShellWindowsEvents: TGUID = '{FE4106E0-399A-11D0-A48C-00A0C90A8F39}';
  IID_IShellWindows: TGUID = '{85CB6900-4D95-11CF-960C-0080C7F4EE85}';
  DIID_IShellWindowsDisp: TGUID = '{85CB6900-4D95-11CF-960C-0080C7F4EE85}';
  CLASS_ShellWindows: TGUID = '{9BA05972-F6A8-11CF-A442-00A0C90A8F39}';
  IID_IShellUIHelper: TGUID = '{729FE2F8-1EA8-11D1-8F85-00C04FC2FBE1}';
  DIID_IShellUIHelperDisp: TGUID = '{729FE2F8-1EA8-11D1-8F85-00C04FC2FBE1}';
  IID_IShellUIHelper2: TGUID = '{A7FE6EDA-1932-4281-B881-87B31B8BC52C}';
  DIID_IShellUIHelper2Disp: TGUID = '{A7FE6EDA-1932-4281-B881-87B31B8BC52C}';
  IID_IShellUIHelper3: TGUID = '{528DF2EC-D419-40BC-9B6D-DCDBF9C1B25D}';
  DIID_IShellUIHelper3Disp: TGUID = '{528DF2EC-D419-40BC-9B6D-DCDBF9C1B25D}';
  IID_IShellUIHelper4: TGUID = '{B36E6A53-8073-499E-824C-D776330A333E}';
  DIID_IShellUIHelper4Disp: TGUID = '{B36E6A53-8073-499E-824C-D776330A333E}';
  IID_IShellUIHelper5: TGUID = '{A2A08B09-103D-4D3F-B91C-EA455CA82EFA}';
  DIID_IShellUIHelper5Disp: TGUID = '{A2A08B09-103D-4D3F-B91C-EA455CA82EFA}';
  IID_IShellUIHelper6: TGUID = '{987A573E-46EE-4E89-96AB-DDF7F8FDC98C}';
  DIID_IShellUIHelper6Disp: TGUID = '{987A573E-46EE-4E89-96AB-DDF7F8FDC98C}';
  IID_IShellUIHelper7: TGUID = '{60E567C8-9573-4AB2-A264-637C6C161CB1}';
  DIID_IShellUIHelper7Disp: TGUID = '{60E567C8-9573-4AB2-A264-637C6C161CB1}';
  IID_IShellUIHelper8: TGUID = '{66DEBCF2-05B0-4F07-B49B-B96241A65DB2}';
  DIID_IShellUIHelper8Disp: TGUID = '{66DEBCF2-05B0-4F07-B49B-B96241A65DB2}';
  IID_IShellUIHelper9: TGUID = '{6CDF73B0-7F2F-451F-BC0F-63E0F3284E54}';
  DIID_IShellUIHelper9Disp: TGUID = '{6CDF73B0-7F2F-451F-BC0F-63E0F3284E54}';
  CLASS_ShellUIHelper: TGUID = '{64AB4BB7-111E-11D1-8F79-00C04FC2FBE1}';
  DIID_DShellNameSpaceEvents: TGUID = '{55136806-B2DE-11D1-B9F2-00A0C98BC547}';
  IID_IShellFavoritesNameSpace: TGUID = '{55136804-B2DE-11D1-B9F2-00A0C98BC547}';
  DIID_IShellFavoritesNameSpaceDisp: TGUID = '{55136804-B2DE-11D1-B9F2-00A0C98BC547}';
  IID_IShellNameSpace: TGUID = '{E572D3C9-37BE-4AE2-825D-D521763E3108}';
  DIID_IShellNameSpaceDisp: TGUID = '{E572D3C9-37BE-4AE2-825D-D521763E3108}';
  CLASS_ShellNameSpace: TGUID = '{55136805-B2DE-11D1-B9F2-00A0C98BC547}';
  IID_IScriptErrorList: TGUID = '{F3470F24-15FD-11D2-BB2E-00805FF7EFCA}';
  DIID_IScriptErrorListDisp: TGUID = '{F3470F24-15FD-11D2-BB2E-00805FF7EFCA}';
  CLASS_CScriptErrorList: TGUID = '{EFD01300-160F-11D2-BB2E-00805FF7EFCA}';

  { CommandStateChangeConstants }
  CSC_UPDATECOMMANDS = -1;
  CSC_NAVIGATEFORWARD = $00000001;
  CSC_NAVIGATEBACK = $00000002;
  { OLECMDID }
  OLECMDID_OPEN = $00000001;
  OLECMDID_NEW = $00000002;
  OLECMDID_SAVE = $00000003;
  OLECMDID_SAVEAS = $00000004;
  OLECMDID_SAVECOPYAS = $00000005;
  OLECMDID_PRINT = $00000006;
  OLECMDID_PRINTPREVIEW = $00000007;
  OLECMDID_PAGESETUP = $00000008;
  OLECMDID_SPELL = $00000009;
  OLECMDID_PROPERTIES = $0000000A;
  OLECMDID_CUT = $0000000B;
  OLECMDID_COPY = $0000000C;
  OLECMDID_PASTE = $0000000D;
  OLECMDID_PASTESPECIAL = $0000000E;
  OLECMDID_UNDO = $0000000F;
  OLECMDID_REDO = $00000010;
  OLECMDID_SELECTALL = $00000011;
  OLECMDID_CLEARSELECTION = $00000012;
  OLECMDID_ZOOM = $00000013;
  OLECMDID_GETZOOMRANGE = $00000014;
  OLECMDID_UPDATECOMMANDS = $00000015;
  OLECMDID_REFRESH = $00000016;
  OLECMDID_STOP = $00000017;
  OLECMDID_HIDETOOLBARS = $00000018;
  OLECMDID_SETPROGRESSMAX = $00000019;
  OLECMDID_SETPROGRESSPOS = $0000001A;
  OLECMDID_SETPROGRESSTEXT = $0000001B;
  OLECMDID_SETTITLE = $0000001C;
  OLECMDID_SETDOWNLOADSTATE = $0000001D;
  OLECMDID_STOPDOWNLOAD = $0000001E;
  OLECMDID_ONTOOLBARACTIVATED = $0000001F;
  OLECMDID_FIND = $00000020;
  OLECMDID_DELETE = $00000021;
  OLECMDID_HTTPEQUIV = $00000022;
  OLECMDID_HTTPEQUIV_DONE = $00000023;
  OLECMDID_ENABLE_INTERACTION = $00000024;
  OLECMDID_ONUNLOAD = $00000025;
  OLECMDID_PROPERTYBAG2 = $00000026;
  OLECMDID_PREREFRESH = $00000027;
  OLECMDID_SHOWSCRIPTERROR = $00000028;
  OLECMDID_SHOWMESSAGE = $00000029;
  OLECMDID_SHOWFIND = $0000002A;
  OLECMDID_SHOWPAGESETUP = $0000002B;
  OLECMDID_SHOWPRINT = $0000002C;
  OLECMDID_CLOSE = $0000002D;
  OLECMDID_ALLOWUILESSSAVEAS = $0000002E;
  OLECMDID_DONTDOWNLOADCSS = $0000002F;
  OLECMDID_UPDATEPAGESTATUS = $00000030;
  OLECMDID_PRINT2 = $00000031;
  OLECMDID_PRINTPREVIEW2 = $00000032;
  OLECMDID_SETPRINTTEMPLATE = $00000033;
  OLECMDID_GETPRINTTEMPLATE = $00000034;
  OLECMDID_PAGEACTIONBLOCKED = $00000037;
  OLECMDID_PAGEACTIONUIQUERY = $00000038;
  OLECMDID_FOCUSVIEWCONTROLS = $00000039;
  OLECMDID_FOCUSVIEWCONTROLSQUERY = $0000003A;
  OLECMDID_SHOWPAGEACTIONMENU = $0000003B;
  OLECMDID_ADDTRAVELENTRY = $0000003C;
  OLECMDID_UPDATETRAVELENTRY = $0000003D;
  OLECMDID_UPDATEBACKFORWARDSTATE = $0000003E;
  OLECMDID_OPTICAL_ZOOM = $0000003F;
  OLECMDID_OPTICAL_GETZOOMRANGE = $00000040;
  OLECMDID_WINDOWSTATECHANGED = $00000041;
  OLECMDID_ACTIVEXINSTALLSCOPE = $00000042;
  OLECMDID_UPDATETRAVELENTRY_DATARECOVERY = $00000043;
  OLECMDID_SHOWTASKDLG = $00000044;
  OLECMDID_POPSTATEEVENT = $00000045;
  OLECMDID_VIEWPORT_MODE = $00000046;
  OLECMDID_LAYOUT_VIEWPORT_WIDTH = $00000047;
  OLECMDID_VISUAL_VIEWPORT_EXCLUDE_BOTTOM = $00000048;
  OLECMDID_USER_OPTICAL_ZOOM = $00000049;
  OLECMDID_PAGEAVAILABLE = $0000004A;
  OLECMDID_GETUSERSCALABLE = $0000004B;
  OLECMDID_UPDATE_CARET = $0000004C;
  OLECMDID_ENABLE_VISIBILITY = $0000004D;
  OLECMDID_MEDIA_PLAYBACK = $0000004E;
  OLECMDID_SETFAVICON = $0000004F;
  OLECMDID_SET_HOST_FULLSCREENMODE = $00000050;
  OLECMDID_EXITFULLSCREEN = $00000051;
  OLECMDID_SCROLLCOMPLETE = $00000052;
  OLECMDID_ONBEFOREUNLOAD = $00000053;
  OLECMDID_SHOWMESSAGE_BLOCKABLE = $00000054;
  OLECMDID_SHOWTASKDLG_BLOCKABLE = $00000055;
  { OLECMDF }
  OLECMDF_SUPPORTED = $00000001;
  OLECMDF_ENABLED = $00000002;
  OLECMDF_LATCHED = $00000004;
  OLECMDF_NINCHED = $00000008;
  OLECMDF_INVISIBLE = $00000010;
  OLECMDF_DEFHIDEONCTXTMENU = $00000020;
  { OLECMDEXECOPT }
  OLECMDEXECOPT_DODEFAULT = $00000000;
  OLECMDEXECOPT_PROMPTUSER = $00000001;
  OLECMDEXECOPT_DONTPROMPTUSER = $00000002;
  OLECMDEXECOPT_SHOWHELP = $00000003;
  { tagREADYSTATE }
  READYSTATE_UNINITIALIZED = $00000000;
  READYSTATE_LOADING = $00000001;
  READYSTATE_LOADED = $00000002;
  READYSTATE_INTERACTIVE = $00000003;
  READYSTATE_COMPLETE = $00000004;
  { SecureLockIconConstants }
  secureLockIconUnsecure = $00000000;
  secureLockIconMixed = $00000001;
  secureLockIconSecureUnknownBits = $00000002;
  secureLockIconSecure40Bit = $00000003;
  secureLockIconSecure56Bit = $00000004;
  secureLockIconSecureFortezza = $00000005;
  secureLockIconSecure128Bit = $00000006;
  { NewProcessCauseConstants }
  ProtectedModeRedirect = $00000001;
  { ShellWindowTypeConstants }
  SWC_EXPLORER = $00000000;
  SWC_BROWSER = $00000001;
  SWC_3RDPARTY = $00000002;
  SWC_CALLBACK = $00000004;
  SWC_DESKTOP = $00000008;
  { ShellWindowFindWindowOptions }
  SWFO_NEEDDISPATCH = $00000001;
  SWFO_INCLUDEPENDING = $00000002;
  SWFO_COOKIEPASSED = $00000004;

type
  IWebBrowser = interface;
  IWebBrowserDisp = dispinterface;
  DWebBrowserEvents = dispinterface;
  IWebBrowserApp = interface;
  IWebBrowserAppDisp = dispinterface;
  IWebBrowser2 = interface;
  IWebBrowser2Disp = dispinterface;
  DWebBrowserEvents2 = dispinterface;
  DShellWindowsEvents = dispinterface;
  IShellWindows = interface;
  IShellWindowsDisp = dispinterface;
  IShellUIHelper = interface;
  IShellUIHelperDisp = dispinterface;
  IShellUIHelper2 = interface;
  IShellUIHelper2Disp = dispinterface;
  IShellUIHelper3 = interface;
  IShellUIHelper3Disp = dispinterface;
  IShellUIHelper4 = interface;
  IShellUIHelper4Disp = dispinterface;
  IShellUIHelper5 = interface;
  IShellUIHelper5Disp = dispinterface;
  IShellUIHelper6 = interface;
  IShellUIHelper6Disp = dispinterface;
  IShellUIHelper7 = interface;
  IShellUIHelper7Disp = dispinterface;
  IShellUIHelper8 = interface;
  IShellUIHelper8Disp = dispinterface;
  IShellUIHelper9 = interface;
  IShellUIHelper9Disp = dispinterface;
  DShellNameSpaceEvents = dispinterface;
  IShellFavoritesNameSpace = interface;
  IShellFavoritesNameSpaceDisp = dispinterface;
  IShellNameSpace = interface;
  IShellNameSpaceDisp = dispinterface;
  IScriptErrorList = interface;
  IScriptErrorListDisp = dispinterface;

  CommandStateChangeConstants = TOleEnum;
  OLECMDID = TOleEnum;
  OLECMDF = TOleEnum;
  OLECMDEXECOPT = TOleEnum;
  tagREADYSTATE = TOleEnum;
  SecureLockIconConstants = TOleEnum;
  NewProcessCauseConstants = TOleEnum;
  ShellWindowTypeConstants = TOleEnum;
  ShellWindowFindWindowOptions = TOleEnum;

  IWebBrowser = interface(IDispatch)
    ['{EAB22AC1-30C1-11CF-A7EB-0000C05BAE0B}']
    procedure GoBack; safecall;
    procedure GoForward; safecall;
    procedure GoHome; safecall;
    procedure GoSearch; safecall;
    procedure Navigate(const URL: WideString; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant); safecall;
    procedure Refresh; safecall;
    procedure Refresh2(var Level: OleVariant); safecall;
    procedure Stop; safecall;
    function Get_Application: IDispatch; safecall;
    function Get_Parent: IDispatch; safecall;
    function Get_Container: IDispatch; safecall;
    function Get_Document: IDispatch; safecall;
    function Get_TopLevelContainer: WordBool; safecall;
    function Get_Type: WideString; safecall;
    function Get_Left: Integer; safecall;
    procedure Set_Left(pl: Integer); safecall;
    function Get_Top: Integer; safecall;
    procedure Set_Top(pl: Integer); safecall;
    function Get_Width: Integer; safecall;
    procedure Set_Width(pl: Integer); safecall;
    function Get_Height: Integer; safecall;
    procedure Set_Height(pl: Integer); safecall;
    function Get_LocationName: WideString; safecall;
    function Get_LocationURL: WideString; safecall;
    function Get_Busy: WordBool; safecall;
    property Application: IDispatch read Get_Application;
    property Parent: IDispatch read Get_Parent;
    property Container: IDispatch read Get_Container;
    property Document: IDispatch read Get_Document;
    property TopLevelContainer: WordBool read Get_TopLevelContainer;
    property Type_: WideString read Get_Type;
    property Left: Integer read Get_Left write Set_Left;
    property Top: Integer read Get_Top write Set_Top;
    property Width: Integer read Get_Width write Set_Width;
    property Height: Integer read Get_Height write Set_Height;
    property LocationName: WideString read Get_LocationName;
    property LocationURL: WideString read Get_LocationURL;
    property Busy: WordBool read Get_Busy;
  end;

  IWebBrowserDisp = dispinterface
    ['{EAB22AC1-30C1-11CF-A7EB-0000C05BAE0B}']
    procedure GoBack; dispid 100;
    procedure GoForward; dispid 101;
    procedure GoHome; dispid 102;
    procedure GoSearch; dispid 103;
    procedure Navigate(const URL: WideString; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant); dispid 104;
    procedure Refresh; dispid -550;
    procedure Refresh2(var Level: OleVariant); dispid 105;
    procedure Stop; dispid 106;
    property Application: IDispatch readonly dispid 200;
    property Parent: IDispatch readonly dispid 201;
    property Container: IDispatch readonly dispid 202;
    property Document: IDispatch readonly dispid 203;
    property TopLevelContainer: WordBool readonly dispid 204;
    property Type_: WideString readonly dispid 205;
    property Left: Integer dispid 206;
    property Top: Integer dispid 207;
    property Width: Integer dispid 208;
    property Height: Integer dispid 209;
    property LocationName: WideString readonly dispid 210;
    property LocationURL: WideString readonly dispid 211;
    property Busy: WordBool readonly dispid 212;
  end;

  DWebBrowserEvents = dispinterface
    ['{EAB22AC2-30C1-11CF-A7EB-0000C05BAE0B}']
    procedure BeforeNavigate(const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Cancel: WordBool); dispid 100;
    procedure NavigateComplete(const URL: WideString); dispid 101;
    procedure StatusTextChange(const Text: WideString); dispid 102;
    procedure ProgressChange(Progress: Integer; ProgressMax: Integer); dispid 108;
    procedure DownloadComplete; dispid 104;
    procedure CommandStateChange(Command: Integer; Enable: WordBool); dispid 105;
    procedure DownloadBegin; dispid 106;
    procedure NewWindow(const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Processed: WordBool); dispid 107;
    procedure TitleChange(const Text: WideString); dispid 113;
    procedure FrameBeforeNavigate(const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Cancel: WordBool); dispid 200;
    procedure FrameNavigateComplete(const URL: WideString); dispid 201;
    procedure FrameNewWindow(const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Processed: WordBool); dispid 204;
    procedure Quit(var Cancel: WordBool); dispid 103;
    procedure WindowMove; dispid 109;
    procedure WindowResize; dispid 110;
    procedure WindowActivate; dispid 111;
    procedure PropertyChange(const Property_: WideString); dispid 112;
  end;

  IWebBrowserApp = interface(IWebBrowser)
    ['{0002DF05-0000-0000-C000-000000000046}']
    procedure Quit; safecall;
    procedure ClientToWindow(var pcx: Integer; var pcy: Integer); safecall;
    procedure PutProperty(const Property_: WideString; const vtValue: OleVariant); safecall;
    function GetProperty(const Property_: WideString): OleVariant; safecall;
    function Get_Name: WideString; safecall;
    function Get_HWND: Int64; safecall;
    function Get_FullName: WideString; safecall;
    function Get_Path: WideString; safecall;
    function Get_Visible: WordBool; safecall;
    procedure Set_Visible(pBool: WordBool); safecall;
    function Get_StatusBar: WordBool; safecall;
    procedure Set_StatusBar(pBool: WordBool); safecall;
    function Get_StatusText: WideString; safecall;
    procedure Set_StatusText(const StatusText_: WideString); safecall;
    function Get_ToolBar: Integer; safecall;
    procedure Set_ToolBar(Value: Integer); safecall;
    function Get_MenuBar: WordBool; safecall;
    procedure Set_MenuBar(Value: WordBool); safecall;
    function Get_FullScreen: WordBool; safecall;
    procedure Set_FullScreen(pbFullScreen: WordBool); safecall;
    property Name: WideString read Get_Name;
    property HWND: Int64 read Get_HWND;
    property FullName: WideString read Get_FullName;
    property Path: WideString read Get_Path;
    property Visible: WordBool read Get_Visible write Set_Visible;
    property StatusBar: WordBool read Get_StatusBar write Set_StatusBar;
    property StatusText: WideString read Get_StatusText write Set_StatusText;
    property ToolBar: Integer read Get_ToolBar write Set_ToolBar;
    property MenuBar: WordBool read Get_MenuBar write Set_MenuBar;
    property FullScreen: WordBool read Get_FullScreen write Set_FullScreen;
  end;

  IWebBrowserAppDisp = dispinterface
    ['{0002DF05-0000-0000-C000-000000000046}']
    procedure GoBack; dispid 100;
    procedure GoForward; dispid 101;
    procedure GoHome; dispid 102;
    procedure GoSearch; dispid 103;
    procedure Navigate(const URL: WideString; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant); dispid 104;
    procedure Refresh; dispid -550;
    procedure Refresh2(var Level: OleVariant); dispid 105;
    procedure Stop; dispid 106;
    procedure Quit; dispid 300;
    procedure ClientToWindow(var pcx: Integer; var pcy: Integer); dispid 301;
    procedure PutProperty(const Property_: WideString; const vtValue: OleVariant); dispid 302;
    function GetProperty(const Property_: WideString): OleVariant; dispid 303;
    property Application: IDispatch readonly dispid 200;
    property Parent: IDispatch readonly dispid 201;
    property Container: IDispatch readonly dispid 202;
    property Document: IDispatch readonly dispid 203;
    property TopLevelContainer: WordBool readonly dispid 204;
    property Type_: WideString readonly dispid 205;
    property Left: Integer dispid 206;
    property Top: Integer dispid 207;
    property Width: Integer dispid 208;
    property Height: Integer dispid 209;
    property LocationName: WideString readonly dispid 210;
    property LocationURL: WideString readonly dispid 211;
    property Busy: WordBool readonly dispid 212;
    property Name: WideString readonly dispid 0;
    property HWND: Int64 readonly dispid -515;
    property FullName: WideString readonly dispid 400;
    property Path: WideString readonly dispid 401;
    property Visible: WordBool dispid 402;
    property StatusBar: WordBool dispid 403;
    property StatusText: WideString dispid 404;
    property ToolBar: Integer dispid 405;
    property MenuBar: WordBool dispid 406;
    property FullScreen: WordBool dispid 407;
  end;

  IWebBrowser2 = interface(IWebBrowserApp)
    ['{D30C1661-CDAF-11D0-8A3E-00C04FC9E26E}']
    procedure Navigate2(var URL: OleVariant; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant); safecall;
    function QueryStatusWB(cmdID: OLECMDID): OLECMDF; safecall;
    procedure ExecWB(cmdID: OLECMDID; cmdexecopt: OLECMDEXECOPT; var pvaIn: OleVariant; var pvaOut: OleVariant); safecall;
    procedure ShowBrowserBar(var pvaClsid: OleVariant; var pvarShow: OleVariant; var pvarSize: OleVariant); safecall;
    function Get_ReadyState: tagREADYSTATE; safecall;
    function Get_Offline: WordBool; safecall;
    procedure Set_Offline(pbOffline: WordBool); safecall;
    function Get_Silent: WordBool; safecall;
    procedure Set_Silent(pbSilent: WordBool); safecall;
    function Get_RegisterAsBrowser: WordBool; safecall;
    procedure Set_RegisterAsBrowser(pbRegister: WordBool); safecall;
    function Get_RegisterAsDropTarget: WordBool; safecall;
    procedure Set_RegisterAsDropTarget(pbRegister: WordBool); safecall;
    function Get_TheaterMode: WordBool; safecall;
    procedure Set_TheaterMode(pbRegister: WordBool); safecall;
    function Get_AddressBar: WordBool; safecall;
    procedure Set_AddressBar(Value: WordBool); safecall;
    function Get_Resizable: WordBool; safecall;
    procedure Set_Resizable(Value: WordBool); safecall;
    property ReadyState: tagREADYSTATE read Get_ReadyState;
    property Offline: WordBool read Get_Offline write Set_Offline;
    property Silent: WordBool read Get_Silent write Set_Silent;
    property RegisterAsBrowser: WordBool read Get_RegisterAsBrowser write Set_RegisterAsBrowser;
    property RegisterAsDropTarget: WordBool read Get_RegisterAsDropTarget write Set_RegisterAsDropTarget;
    property TheaterMode: WordBool read Get_TheaterMode write Set_TheaterMode;
    property AddressBar: WordBool read Get_AddressBar write Set_AddressBar;
    property Resizable: WordBool read Get_Resizable write Set_Resizable;
  end;

  IWebBrowser2Disp = dispinterface
    ['{D30C1661-CDAF-11D0-8A3E-00C04FC9E26E}']
    procedure GoBack; dispid 100;
    procedure GoForward; dispid 101;
    procedure GoHome; dispid 102;
    procedure GoSearch; dispid 103;
    procedure Navigate(const URL: WideString; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant); dispid 104;
    procedure Refresh; dispid -550;
    procedure Refresh2(var Level: OleVariant); dispid 105;
    procedure Stop; dispid 106;
    procedure Quit; dispid 300;
    procedure ClientToWindow(var pcx: Integer; var pcy: Integer); dispid 301;
    procedure PutProperty(const Property_: WideString; const vtValue: OleVariant); dispid 302;
    function GetProperty(const Property_: WideString): OleVariant; dispid 303;
    procedure Navigate2(var URL: OleVariant; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant); dispid 500;
    function QueryStatusWB(cmdID: OLECMDID): OLECMDF; dispid 501;
    procedure ExecWB(cmdID: OLECMDID; cmdexecopt: OLECMDEXECOPT; var pvaIn: OleVariant; var pvaOut: OleVariant); dispid 502;
    procedure ShowBrowserBar(var pvaClsid: OleVariant; var pvarShow: OleVariant; var pvarSize: OleVariant); dispid 503;
    property Application: IDispatch readonly dispid 200;
    property Parent: IDispatch readonly dispid 201;
    property Container: IDispatch readonly dispid 202;
    property Document: IDispatch readonly dispid 203;
    property TopLevelContainer: WordBool readonly dispid 204;
    property Type_: WideString readonly dispid 205;
    property Left: Integer dispid 206;
    property Top: Integer dispid 207;
    property Width: Integer dispid 208;
    property Height: Integer dispid 209;
    property LocationName: WideString readonly dispid 210;
    property LocationURL: WideString readonly dispid 211;
    property Busy: WordBool readonly dispid 212;
    property Name: WideString readonly dispid 0;
    property HWND: Int64 readonly dispid -515;
    property FullName: WideString readonly dispid 400;
    property Path: WideString readonly dispid 401;
    property Visible: WordBool dispid 402;
    property StatusBar: WordBool dispid 403;
    property StatusText: WideString dispid 404;
    property ToolBar: Integer dispid 405;
    property MenuBar: WordBool dispid 406;
    property FullScreen: WordBool dispid 407;
    property ReadyState: tagREADYSTATE readonly dispid -525;
    property Offline: WordBool dispid 550;
    property Silent: WordBool dispid 551;
    property RegisterAsBrowser: WordBool dispid 552;
    property RegisterAsDropTarget: WordBool dispid 553;
    property TheaterMode: WordBool dispid 554;
    property AddressBar: WordBool dispid 555;
    property Resizable: WordBool dispid 556;
  end;

  DWebBrowserEvents2 = dispinterface
    ['{34A715A0-6587-11D0-924A-0020AFC7AC4D}']
    procedure StatusTextChange(const Text: WideString); dispid 102;
    procedure ProgressChange(Progress: Integer; ProgressMax: Integer); dispid 108;
    procedure CommandStateChange(Command: Integer; Enable: WordBool); dispid 105;
    procedure DownloadBegin; dispid 106;
    procedure DownloadComplete; dispid 104;
    procedure TitleChange(const Text: WideString); dispid 113;
    procedure PropertyChange(const szProperty: WideString); dispid 112;
    procedure BeforeNavigate2(const pDisp: IDispatch; var URL: OleVariant; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant; var Cancel: WordBool); dispid 250;
    procedure NewWindow2(var ppDisp: IDispatch; var Cancel: WordBool); dispid 251;
    procedure NavigateComplete2(const pDisp: IDispatch; var URL: OleVariant); dispid 252;
    procedure DocumentComplete(const pDisp: IDispatch; var URL: OleVariant); dispid 259;
    procedure OnQuit; dispid 253;
    procedure OnVisible(Visible: WordBool); dispid 254;
    procedure OnToolBar(ToolBar: WordBool); dispid 255;
    procedure OnMenuBar(MenuBar: WordBool); dispid 256;
    procedure OnStatusBar(StatusBar: WordBool); dispid 257;
    procedure OnFullScreen(FullScreen: WordBool); dispid 258;
    procedure OnTheaterMode(TheaterMode: WordBool); dispid 260;
    procedure WindowSetResizable(Resizable: WordBool); dispid 262;
    procedure WindowSetLeft(Left: Integer); dispid 264;
    procedure WindowSetTop(Top: Integer); dispid 265;
    procedure WindowSetWidth(Width: Integer); dispid 266;
    procedure WindowSetHeight(Height: Integer); dispid 267;
    procedure WindowClosing(IsChildWindow: WordBool; var Cancel: WordBool); dispid 263;
    procedure ClientToHostWindow(var CX: Integer; var CY: Integer); dispid 268;
    procedure SetSecureLockIcon(SecureLockIcon: Integer); dispid 269;
    procedure FileDownload(ActiveDocument: WordBool; var Cancel: WordBool); dispid 270;
    procedure NavigateError(const pDisp: IDispatch; var URL: OleVariant; var Frame: OleVariant; var StatusCode: OleVariant; var Cancel: WordBool); dispid 271;
    procedure PrintTemplateInstantiation(const pDisp: IDispatch); dispid 225;
    procedure PrintTemplateTeardown(const pDisp: IDispatch); dispid 226;
    procedure UpdatePageStatus(const pDisp: IDispatch; var nPage: OleVariant; var fDone: OleVariant); dispid 227;
    procedure PrivacyImpactedStateChange(bImpacted: WordBool); dispid 272;
    procedure NewWindow3(var ppDisp: IDispatch; var Cancel: WordBool; dwFlags: Cardinal; const bstrUrlContext: WideString; const bstrUrl: WideString); dispid 273;
    procedure SetPhishingFilterStatus(PhishingFilterStatus: Integer); dispid 282;
    procedure WindowStateChanged(dwWindowStateFlags: Cardinal; dwValidFlagsMask: Cardinal); dispid 283;
    procedure NewProcess(lCauseFlag: Integer; const pWB2: IDispatch; var Cancel: WordBool); dispid 284;
    procedure ThirdPartyUrlBlocked(var URL: OleVariant; dwCount: Cardinal); dispid 285;
    procedure RedirectXDomainBlocked(const pDisp: IDispatch; var StartURL: OleVariant; var RedirectURL: OleVariant; var Frame: OleVariant; var StatusCode: OleVariant); dispid 286;
    procedure BeforeScriptExecute(const pDispWindow: IDispatch); dispid 290;
    procedure WebWorkerStarted(dwUniqueID: Cardinal; const bstrWorkerLabel: WideString); dispid 288;
    procedure WebWorkerFinsihed(dwUniqueID: Cardinal); dispid 289;
  end;

  DShellWindowsEvents = dispinterface
    ['{FE4106E0-399A-11D0-A48C-00A0C90A8F39}']
    procedure WindowRegistered(lCookie: Integer); dispid 200;
    procedure WindowRevoked(lCookie: Integer); dispid 201;
  end;

  IShellWindows = interface(IDispatch)
    ['{85CB6900-4D95-11CF-960C-0080C7F4EE85}']
    function Get_Count: Integer; safecall;
    function Item(const index: OleVariant): IDispatch; safecall;
    function _NewEnum: IUnknown; safecall;
    procedure Register(const pid: IDispatch; HWND: Integer; swClass: Integer; out plCookie: Integer); safecall;
    procedure RegisterPending(lThreadId: Integer; var pvarloc: OleVariant; var pvarlocRoot: OleVariant; swClass: Integer; out plCookie: Integer); safecall;
    procedure Revoke(lCookie: Integer); safecall;
    procedure OnNavigate(lCookie: Integer; var pvarloc: OleVariant); safecall;
    procedure OnActivated(lCookie: Integer; fActive: WordBool); safecall;
    function FindWindowSW(var pvarloc: OleVariant; var pvarlocRoot: OleVariant; swClass: Integer; out pHWND: Integer; swfwOptions: Integer): IDispatch; safecall;
    procedure OnCreated(lCookie: Integer; const punk: IUnknown); safecall;
    procedure ProcessAttachDetach(fAttach: WordBool); safecall;
    property Count: Integer read Get_Count;
  end;

  IShellWindowsDisp = dispinterface
    ['{85CB6900-4D95-11CF-960C-0080C7F4EE85}']
    function Item(const index: OleVariant): IDispatch; dispid 0;
    function _NewEnum: IUnknown; dispid -4;
    procedure Register(const pid: IDispatch; HWND: Integer; swClass: Integer; var plCookie: Integer); dispid 1610743811;
    procedure RegisterPending(lThreadId: Integer; var pvarloc: OleVariant; var pvarlocRoot: OleVariant; swClass: Integer; var plCookie: Integer); dispid 1610743812;
    procedure Revoke(lCookie: Integer); dispid 1610743813;
    procedure OnNavigate(lCookie: Integer; var pvarloc: OleVariant); dispid 1610743814;
    procedure OnActivated(lCookie: Integer; fActive: WordBool); dispid 1610743815;
    function FindWindowSW(var pvarloc: OleVariant; var pvarlocRoot: OleVariant; swClass: Integer; var pHWND: Integer; swfwOptions: Integer): IDispatch; dispid 1610743816;
    procedure OnCreated(lCookie: Integer; const punk: IUnknown); dispid 1610743817;
    procedure ProcessAttachDetach(fAttach: WordBool); dispid 1610743818;
    property Count: Integer readonly dispid 1610743808;
  end;

  IShellUIHelper = interface(IDispatch)
    ['{729FE2F8-1EA8-11D1-8F85-00C04FC2FBE1}']
    procedure ResetFirstBootMode; safecall;
    procedure ResetSafeMode; safecall;
    procedure RefreshOfflineDesktop; safecall;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); safecall;
    procedure AddChannel(const URL: WideString); safecall;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); safecall;
    function IsSubscribed(const URL: WideString): WordBool; safecall;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); safecall;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); safecall;
    procedure AutoCompleteSaveForm(var Form: OleVariant); safecall;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); safecall;
    procedure AutoCompleteAttach(var Reserved: OleVariant); safecall;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; safecall;
  end;

  IShellUIHelperDisp = dispinterface
    ['{729FE2F8-1EA8-11D1-8F85-00C04FC2FBE1}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
  end;

  IShellUIHelper2 = interface(IShellUIHelper)
    ['{A7FE6EDA-1932-4281-B881-87B31B8BC52C}']
    procedure AddSearchProvider(const URL: WideString); safecall;
    procedure RunOnceShown; safecall;
    procedure SkipRunOnce; safecall;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); safecall;
    function SqmEnabled: WordBool; safecall;
    function PhishingEnabled: WordBool; safecall;
    function BrandImageUri: WideString; safecall;
    procedure SkipTabsWelcome; safecall;
    procedure DiagnoseConnection; safecall;
    procedure CustomizeClearType(fSet: WordBool); safecall;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; safecall;
    function IsSearchMigrated: WordBool; safecall;
    function DefaultSearchProvider: WideString; safecall;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); safecall;
    function RunOnceHasShown: WordBool; safecall;
    function SearchGuideUrl: WideString; safecall;
  end;

  IShellUIHelper2Disp = dispinterface
    ['{A7FE6EDA-1932-4281-B881-87B31B8BC52C}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
  end;

  IShellUIHelper3 = interface(IShellUIHelper2)
    ['{528DF2EC-D419-40BC-9B6D-DCDBF9C1B25D}']
    procedure AddService(const URL: WideString); safecall;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; safecall;
    function InPrivateFilteringEnabled: WordBool; safecall;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); safecall;
    procedure BuildNewTabPage; safecall;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); safecall;
    procedure SetActivitiesVisible(fVisible: WordBool); safecall;
    procedure ContentDiscoveryReset; safecall;
    function IsSuggestedSitesEnabled: WordBool; safecall;
    procedure EnableSuggestedSites(fEnable: WordBool); safecall;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); safecall;
    procedure ShowTabsHelp; safecall;
    procedure ShowInPrivateHelp; safecall;
  end;

  IShellUIHelper3Disp = dispinterface
    ['{528DF2EC-D419-40BC-9B6D-DCDBF9C1B25D}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
    procedure AddService(const URL: WideString); dispid 30;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; dispid 31;
    function InPrivateFilteringEnabled: WordBool; dispid 37;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); dispid 32;
    procedure BuildNewTabPage; dispid 33;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); dispid 34;
    procedure SetActivitiesVisible(fVisible: WordBool); dispid 35;
    procedure ContentDiscoveryReset; dispid 36;
    function IsSuggestedSitesEnabled: WordBool; dispid 38;
    procedure EnableSuggestedSites(fEnable: WordBool); dispid 39;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); dispid 40;
    procedure ShowTabsHelp; dispid 41;
    procedure ShowInPrivateHelp; dispid 42;
  end;

  IShellUIHelper4 = interface(IShellUIHelper3)
    ['{B36E6A53-8073-499E-824C-D776330A333E}']
    function msIsSiteMode: WordBool; safecall;
    procedure msSiteModeShowThumbBar; safecall;
    function msSiteModeAddThumbBarButton(const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; safecall;
    procedure msSiteModeUpdateThumbBarButton(const ButtonID: OleVariant; fEnabled: WordBool; fVisible: WordBool); safecall;
    procedure msSiteModeSetIconOverlay(const IconUrl: WideString; var pvarDescription: OleVariant); safecall;
    procedure msSiteModeClearIconOverlay; safecall;
    procedure msAddSiteMode; safecall;
    procedure msSiteModeCreateJumpList(const bstrHeader: WideString); safecall;
    procedure msSiteModeAddJumpListItem(const bstrName: WideString; const bstrActionUri: WideString; const bstrIconUri: WideString; var pvarWindowType: OleVariant); safecall;
    procedure msSiteModeClearJumpList; safecall;
    procedure msSiteModeShowJumpList; safecall;
    function msSiteModeAddButtonStyle(const uiButtonID: OleVariant; const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; safecall;
    procedure msSiteModeShowButtonStyle(const uiButtonID: OleVariant; const uiStyleID: OleVariant); safecall;
    procedure msSiteModeActivate; safecall;
    function msIsSiteModeFirstRun(fPreserveState: WordBool): OleVariant; safecall;
    procedure msAddTrackingProtectionList(const URL: WideString; const bstrFilterName: WideString); safecall;
    function msTrackingProtectionEnabled: WordBool; safecall;
    function msActiveXFilteringEnabled: WordBool; safecall;
  end;

  IShellUIHelper4Disp = dispinterface
    ['{B36E6A53-8073-499E-824C-D776330A333E}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
    procedure AddService(const URL: WideString); dispid 30;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; dispid 31;
    function InPrivateFilteringEnabled: WordBool; dispid 37;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); dispid 32;
    procedure BuildNewTabPage; dispid 33;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); dispid 34;
    procedure SetActivitiesVisible(fVisible: WordBool); dispid 35;
    procedure ContentDiscoveryReset; dispid 36;
    function IsSuggestedSitesEnabled: WordBool; dispid 38;
    procedure EnableSuggestedSites(fEnable: WordBool); dispid 39;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); dispid 40;
    procedure ShowTabsHelp; dispid 41;
    procedure ShowInPrivateHelp; dispid 42;
    function msIsSiteMode: WordBool; dispid 43;
    procedure msSiteModeShowThumbBar; dispid 47;
    function msSiteModeAddThumbBarButton(const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 48;
    procedure msSiteModeUpdateThumbBarButton(const ButtonID: OleVariant; fEnabled: WordBool; fVisible: WordBool); dispid 46;
    procedure msSiteModeSetIconOverlay(const IconUrl: WideString; var pvarDescription: OleVariant); dispid 44;
    procedure msSiteModeClearIconOverlay; dispid 45;
    procedure msAddSiteMode; dispid 49;
    procedure msSiteModeCreateJumpList(const bstrHeader: WideString); dispid 51;
    procedure msSiteModeAddJumpListItem(const bstrName: WideString; const bstrActionUri: WideString; const bstrIconUri: WideString; var pvarWindowType: OleVariant); dispid 52;
    procedure msSiteModeClearJumpList; dispid 53;
    procedure msSiteModeShowJumpList; dispid 56;
    function msSiteModeAddButtonStyle(const uiButtonID: OleVariant; const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 54;
    procedure msSiteModeShowButtonStyle(const uiButtonID: OleVariant; const uiStyleID: OleVariant); dispid 55;
    procedure msSiteModeActivate; dispid 58;
    function msIsSiteModeFirstRun(fPreserveState: WordBool): OleVariant; dispid 59;
    procedure msAddTrackingProtectionList(const URL: WideString; const bstrFilterName: WideString); dispid 57;
    function msTrackingProtectionEnabled: WordBool; dispid 60;
    function msActiveXFilteringEnabled: WordBool; dispid 61;
  end;

  IShellUIHelper5 = interface(IShellUIHelper4)
    ['{A2A08B09-103D-4D3F-B91C-EA455CA82EFA}']
    function msProvisionNetworks(const bstrProvisioningXml: WideString): OleVariant; safecall;
    procedure msReportSafeUrl; safecall;
    procedure msSiteModeRefreshBadge; safecall;
    procedure msSiteModeClearBadge; safecall;
    procedure msDiagnoseConnectionUILess; safecall;
    procedure msLaunchNetworkClientHelp; safecall;
    procedure msChangeDefaultBrowser(fChange: WordBool); safecall;
  end;

  IShellUIHelper5Disp = dispinterface
    ['{A2A08B09-103D-4D3F-B91C-EA455CA82EFA}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
    procedure AddService(const URL: WideString); dispid 30;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; dispid 31;
    function InPrivateFilteringEnabled: WordBool; dispid 37;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); dispid 32;
    procedure BuildNewTabPage; dispid 33;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); dispid 34;
    procedure SetActivitiesVisible(fVisible: WordBool); dispid 35;
    procedure ContentDiscoveryReset; dispid 36;
    function IsSuggestedSitesEnabled: WordBool; dispid 38;
    procedure EnableSuggestedSites(fEnable: WordBool); dispid 39;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); dispid 40;
    procedure ShowTabsHelp; dispid 41;
    procedure ShowInPrivateHelp; dispid 42;
    function msIsSiteMode: WordBool; dispid 43;
    procedure msSiteModeShowThumbBar; dispid 47;
    function msSiteModeAddThumbBarButton(const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 48;
    procedure msSiteModeUpdateThumbBarButton(const ButtonID: OleVariant; fEnabled: WordBool; fVisible: WordBool); dispid 46;
    procedure msSiteModeSetIconOverlay(const IconUrl: WideString; var pvarDescription: OleVariant); dispid 44;
    procedure msSiteModeClearIconOverlay; dispid 45;
    procedure msAddSiteMode; dispid 49;
    procedure msSiteModeCreateJumpList(const bstrHeader: WideString); dispid 51;
    procedure msSiteModeAddJumpListItem(const bstrName: WideString; const bstrActionUri: WideString; const bstrIconUri: WideString; var pvarWindowType: OleVariant); dispid 52;
    procedure msSiteModeClearJumpList; dispid 53;
    procedure msSiteModeShowJumpList; dispid 56;
    function msSiteModeAddButtonStyle(const uiButtonID: OleVariant; const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 54;
    procedure msSiteModeShowButtonStyle(const uiButtonID: OleVariant; const uiStyleID: OleVariant); dispid 55;
    procedure msSiteModeActivate; dispid 58;
    function msIsSiteModeFirstRun(fPreserveState: WordBool): OleVariant; dispid 59;
    procedure msAddTrackingProtectionList(const URL: WideString; const bstrFilterName: WideString); dispid 57;
    function msTrackingProtectionEnabled: WordBool; dispid 60;
    function msActiveXFilteringEnabled: WordBool; dispid 61;
    function msProvisionNetworks(const bstrProvisioningXml: WideString): OleVariant; dispid 62;
    procedure msReportSafeUrl; dispid 63;
    procedure msSiteModeRefreshBadge; dispid 64;
    procedure msSiteModeClearBadge; dispid 65;
    procedure msDiagnoseConnectionUILess; dispid 66;
    procedure msLaunchNetworkClientHelp; dispid 67;
    procedure msChangeDefaultBrowser(fChange: WordBool); dispid 68;
  end;

  IShellUIHelper6 = interface(IShellUIHelper5)
    ['{987A573E-46EE-4E89-96AB-DDF7F8FDC98C}']
    procedure msStopPeriodicTileUpdate; safecall;
    procedure msStartPeriodicTileUpdate(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); safecall;
    procedure msStartPeriodicTileUpdateBatch(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); safecall;
    procedure msClearTile; safecall;
    procedure msEnableTileNotificationQueue(fChange: WordBool); safecall;
    function msPinnedSiteState: OleVariant; safecall;
    procedure msEnableTileNotificationQueueForSquare150x150(fChange: WordBool); safecall;
    procedure msEnableTileNotificationQueueForWide310x150(fChange: WordBool); safecall;
    procedure msEnableTileNotificationQueueForSquare310x310(fChange: WordBool); safecall;
    procedure msScheduledTileNotification(const bstrNotificationXml: WideString; const bstrNotificationId: WideString; const bstrNotificationTag: WideString; const startTime: OleVariant; const expirationTime: OleVariant); safecall;
    procedure msRemoveScheduledTileNotification(const bstrNotificationId: WideString); safecall;
    procedure msStartPeriodicBadgeUpdate(const pollingUri: WideString; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); safecall;
    procedure msStopPeriodicBadgeUpdate; safecall;
    procedure msLaunchInternetOptions; safecall;
  end;

  IShellUIHelper6Disp = dispinterface
    ['{987A573E-46EE-4E89-96AB-DDF7F8FDC98C}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
    procedure AddService(const URL: WideString); dispid 30;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; dispid 31;
    function InPrivateFilteringEnabled: WordBool; dispid 37;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); dispid 32;
    procedure BuildNewTabPage; dispid 33;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); dispid 34;
    procedure SetActivitiesVisible(fVisible: WordBool); dispid 35;
    procedure ContentDiscoveryReset; dispid 36;
    function IsSuggestedSitesEnabled: WordBool; dispid 38;
    procedure EnableSuggestedSites(fEnable: WordBool); dispid 39;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); dispid 40;
    procedure ShowTabsHelp; dispid 41;
    procedure ShowInPrivateHelp; dispid 42;
    function msIsSiteMode: WordBool; dispid 43;
    procedure msSiteModeShowThumbBar; dispid 47;
    function msSiteModeAddThumbBarButton(const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 48;
    procedure msSiteModeUpdateThumbBarButton(const ButtonID: OleVariant; fEnabled: WordBool; fVisible: WordBool); dispid 46;
    procedure msSiteModeSetIconOverlay(const IconUrl: WideString; var pvarDescription: OleVariant); dispid 44;
    procedure msSiteModeClearIconOverlay; dispid 45;
    procedure msAddSiteMode; dispid 49;
    procedure msSiteModeCreateJumpList(const bstrHeader: WideString); dispid 51;
    procedure msSiteModeAddJumpListItem(const bstrName: WideString; const bstrActionUri: WideString; const bstrIconUri: WideString; var pvarWindowType: OleVariant); dispid 52;
    procedure msSiteModeClearJumpList; dispid 53;
    procedure msSiteModeShowJumpList; dispid 56;
    function msSiteModeAddButtonStyle(const uiButtonID: OleVariant; const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 54;
    procedure msSiteModeShowButtonStyle(const uiButtonID: OleVariant; const uiStyleID: OleVariant); dispid 55;
    procedure msSiteModeActivate; dispid 58;
    function msIsSiteModeFirstRun(fPreserveState: WordBool): OleVariant; dispid 59;
    procedure msAddTrackingProtectionList(const URL: WideString; const bstrFilterName: WideString); dispid 57;
    function msTrackingProtectionEnabled: WordBool; dispid 60;
    function msActiveXFilteringEnabled: WordBool; dispid 61;
    function msProvisionNetworks(const bstrProvisioningXml: WideString): OleVariant; dispid 62;
    procedure msReportSafeUrl; dispid 63;
    procedure msSiteModeRefreshBadge; dispid 64;
    procedure msSiteModeClearBadge; dispid 65;
    procedure msDiagnoseConnectionUILess; dispid 66;
    procedure msLaunchNetworkClientHelp; dispid 67;
    procedure msChangeDefaultBrowser(fChange: WordBool); dispid 68;
    procedure msStopPeriodicTileUpdate; dispid 69;
    procedure msStartPeriodicTileUpdate(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 70;
    procedure msStartPeriodicTileUpdateBatch(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 75;
    procedure msClearTile; dispid 71;
    procedure msEnableTileNotificationQueue(fChange: WordBool); dispid 72;
    function msPinnedSiteState: OleVariant; dispid 73;
    procedure msEnableTileNotificationQueueForSquare150x150(fChange: WordBool); dispid 76;
    procedure msEnableTileNotificationQueueForWide310x150(fChange: WordBool); dispid 77;
    procedure msEnableTileNotificationQueueForSquare310x310(fChange: WordBool); dispid 78;
    procedure msScheduledTileNotification(const bstrNotificationXml: WideString; const bstrNotificationId: WideString; const bstrNotificationTag: WideString; const startTime: OleVariant; const expirationTime: OleVariant); dispid 79;
    procedure msRemoveScheduledTileNotification(const bstrNotificationId: WideString); dispid 80;
    procedure msStartPeriodicBadgeUpdate(const pollingUri: WideString; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 81;
    procedure msStopPeriodicBadgeUpdate; dispid 82;
    procedure msLaunchInternetOptions; dispid 74;
  end;

  IShellUIHelper7 = interface(IShellUIHelper6)
    ['{60E567C8-9573-4AB2-A264-637C6C161CB1}']
    procedure SetExperimentalFlag(const bstrFlagString: WideString; vfFlag: WordBool); safecall;
    function GetExperimentalFlag(const bstrFlagString: WideString): WordBool; safecall;
    procedure SetExperimentalValue(const bstrValueString: WideString; dwValue: Cardinal); safecall;
    function GetExperimentalValue(const bstrValueString: WideString): Cardinal; safecall;
    procedure ResetAllExperimentalFlagsAndValues; safecall;
    function GetNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; safecall;
    procedure SetNeedIEAutoLaunchFlag(const bstrUrl: WideString; flag: WordBool); safecall;
    function HasNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; safecall;
    procedure LaunchIE(const bstrUrl: WideString; automated: WordBool); safecall;
  end;

  IShellUIHelper7Disp = dispinterface
    ['{60E567C8-9573-4AB2-A264-637C6C161CB1}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
    procedure AddService(const URL: WideString); dispid 30;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; dispid 31;
    function InPrivateFilteringEnabled: WordBool; dispid 37;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); dispid 32;
    procedure BuildNewTabPage; dispid 33;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); dispid 34;
    procedure SetActivitiesVisible(fVisible: WordBool); dispid 35;
    procedure ContentDiscoveryReset; dispid 36;
    function IsSuggestedSitesEnabled: WordBool; dispid 38;
    procedure EnableSuggestedSites(fEnable: WordBool); dispid 39;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); dispid 40;
    procedure ShowTabsHelp; dispid 41;
    procedure ShowInPrivateHelp; dispid 42;
    function msIsSiteMode: WordBool; dispid 43;
    procedure msSiteModeShowThumbBar; dispid 47;
    function msSiteModeAddThumbBarButton(const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 48;
    procedure msSiteModeUpdateThumbBarButton(const ButtonID: OleVariant; fEnabled: WordBool; fVisible: WordBool); dispid 46;
    procedure msSiteModeSetIconOverlay(const IconUrl: WideString; var pvarDescription: OleVariant); dispid 44;
    procedure msSiteModeClearIconOverlay; dispid 45;
    procedure msAddSiteMode; dispid 49;
    procedure msSiteModeCreateJumpList(const bstrHeader: WideString); dispid 51;
    procedure msSiteModeAddJumpListItem(const bstrName: WideString; const bstrActionUri: WideString; const bstrIconUri: WideString; var pvarWindowType: OleVariant); dispid 52;
    procedure msSiteModeClearJumpList; dispid 53;
    procedure msSiteModeShowJumpList; dispid 56;
    function msSiteModeAddButtonStyle(const uiButtonID: OleVariant; const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 54;
    procedure msSiteModeShowButtonStyle(const uiButtonID: OleVariant; const uiStyleID: OleVariant); dispid 55;
    procedure msSiteModeActivate; dispid 58;
    function msIsSiteModeFirstRun(fPreserveState: WordBool): OleVariant; dispid 59;
    procedure msAddTrackingProtectionList(const URL: WideString; const bstrFilterName: WideString); dispid 57;
    function msTrackingProtectionEnabled: WordBool; dispid 60;
    function msActiveXFilteringEnabled: WordBool; dispid 61;
    function msProvisionNetworks(const bstrProvisioningXml: WideString): OleVariant; dispid 62;
    procedure msReportSafeUrl; dispid 63;
    procedure msSiteModeRefreshBadge; dispid 64;
    procedure msSiteModeClearBadge; dispid 65;
    procedure msDiagnoseConnectionUILess; dispid 66;
    procedure msLaunchNetworkClientHelp; dispid 67;
    procedure msChangeDefaultBrowser(fChange: WordBool); dispid 68;
    procedure msStopPeriodicTileUpdate; dispid 69;
    procedure msStartPeriodicTileUpdate(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 70;
    procedure msStartPeriodicTileUpdateBatch(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 75;
    procedure msClearTile; dispid 71;
    procedure msEnableTileNotificationQueue(fChange: WordBool); dispid 72;
    function msPinnedSiteState: OleVariant; dispid 73;
    procedure msEnableTileNotificationQueueForSquare150x150(fChange: WordBool); dispid 76;
    procedure msEnableTileNotificationQueueForWide310x150(fChange: WordBool); dispid 77;
    procedure msEnableTileNotificationQueueForSquare310x310(fChange: WordBool); dispid 78;
    procedure msScheduledTileNotification(const bstrNotificationXml: WideString; const bstrNotificationId: WideString; const bstrNotificationTag: WideString; const startTime: OleVariant; const expirationTime: OleVariant); dispid 79;
    procedure msRemoveScheduledTileNotification(const bstrNotificationId: WideString); dispid 80;
    procedure msStartPeriodicBadgeUpdate(const pollingUri: WideString; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 81;
    procedure msStopPeriodicBadgeUpdate; dispid 82;
    procedure msLaunchInternetOptions; dispid 74;
    procedure SetExperimentalFlag(const bstrFlagString: WideString; vfFlag: WordBool); dispid 85;
    function GetExperimentalFlag(const bstrFlagString: WideString): WordBool; dispid 84;
    procedure SetExperimentalValue(const bstrValueString: WideString; dwValue: Cardinal); dispid 86;
    function GetExperimentalValue(const bstrValueString: WideString): Cardinal; dispid 87;
    procedure ResetAllExperimentalFlagsAndValues; dispid 92;
    function GetNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; dispid 89;
    procedure SetNeedIEAutoLaunchFlag(const bstrUrl: WideString; flag: WordBool); dispid 90;
    function HasNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; dispid 88;
    procedure LaunchIE(const bstrUrl: WideString; automated: WordBool); dispid 91;
  end;

  IShellUIHelper8 = interface(IShellUIHelper7)
    ['{66DEBCF2-05B0-4F07-B49B-B96241A65DB2}']
    function GetCVListData: WideString; safecall;
    function GetCVListLocalData: WideString; safecall;
    function GetEMIEListData: WideString; safecall;
    function GetEMIEListLocalData: WideString; safecall;
    procedure OpenFavoritesPane; safecall;
    procedure OpenFavoritesSettings; safecall;
    procedure LaunchInHVSI(const bstrUrl: WideString); safecall;
  end;

  IShellUIHelper8Disp = dispinterface
    ['{66DEBCF2-05B0-4F07-B49B-B96241A65DB2}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
    procedure AddService(const URL: WideString); dispid 30;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; dispid 31;
    function InPrivateFilteringEnabled: WordBool; dispid 37;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); dispid 32;
    procedure BuildNewTabPage; dispid 33;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); dispid 34;
    procedure SetActivitiesVisible(fVisible: WordBool); dispid 35;
    procedure ContentDiscoveryReset; dispid 36;
    function IsSuggestedSitesEnabled: WordBool; dispid 38;
    procedure EnableSuggestedSites(fEnable: WordBool); dispid 39;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); dispid 40;
    procedure ShowTabsHelp; dispid 41;
    procedure ShowInPrivateHelp; dispid 42;
    function msIsSiteMode: WordBool; dispid 43;
    procedure msSiteModeShowThumbBar; dispid 47;
    function msSiteModeAddThumbBarButton(const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 48;
    procedure msSiteModeUpdateThumbBarButton(const ButtonID: OleVariant; fEnabled: WordBool; fVisible: WordBool); dispid 46;
    procedure msSiteModeSetIconOverlay(const IconUrl: WideString; var pvarDescription: OleVariant); dispid 44;
    procedure msSiteModeClearIconOverlay; dispid 45;
    procedure msAddSiteMode; dispid 49;
    procedure msSiteModeCreateJumpList(const bstrHeader: WideString); dispid 51;
    procedure msSiteModeAddJumpListItem(const bstrName: WideString; const bstrActionUri: WideString; const bstrIconUri: WideString; var pvarWindowType: OleVariant); dispid 52;
    procedure msSiteModeClearJumpList; dispid 53;
    procedure msSiteModeShowJumpList; dispid 56;
    function msSiteModeAddButtonStyle(const uiButtonID: OleVariant; const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 54;
    procedure msSiteModeShowButtonStyle(const uiButtonID: OleVariant; const uiStyleID: OleVariant); dispid 55;
    procedure msSiteModeActivate; dispid 58;
    function msIsSiteModeFirstRun(fPreserveState: WordBool): OleVariant; dispid 59;
    procedure msAddTrackingProtectionList(const URL: WideString; const bstrFilterName: WideString); dispid 57;
    function msTrackingProtectionEnabled: WordBool; dispid 60;
    function msActiveXFilteringEnabled: WordBool; dispid 61;
    function msProvisionNetworks(const bstrProvisioningXml: WideString): OleVariant; dispid 62;
    procedure msReportSafeUrl; dispid 63;
    procedure msSiteModeRefreshBadge; dispid 64;
    procedure msSiteModeClearBadge; dispid 65;
    procedure msDiagnoseConnectionUILess; dispid 66;
    procedure msLaunchNetworkClientHelp; dispid 67;
    procedure msChangeDefaultBrowser(fChange: WordBool); dispid 68;
    procedure msStopPeriodicTileUpdate; dispid 69;
    procedure msStartPeriodicTileUpdate(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 70;
    procedure msStartPeriodicTileUpdateBatch(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 75;
    procedure msClearTile; dispid 71;
    procedure msEnableTileNotificationQueue(fChange: WordBool); dispid 72;
    function msPinnedSiteState: OleVariant; dispid 73;
    procedure msEnableTileNotificationQueueForSquare150x150(fChange: WordBool); dispid 76;
    procedure msEnableTileNotificationQueueForWide310x150(fChange: WordBool); dispid 77;
    procedure msEnableTileNotificationQueueForSquare310x310(fChange: WordBool); dispid 78;
    procedure msScheduledTileNotification(const bstrNotificationXml: WideString; const bstrNotificationId: WideString; const bstrNotificationTag: WideString; const startTime: OleVariant; const expirationTime: OleVariant); dispid 79;
    procedure msRemoveScheduledTileNotification(const bstrNotificationId: WideString); dispid 80;
    procedure msStartPeriodicBadgeUpdate(const pollingUri: WideString; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 81;
    procedure msStopPeriodicBadgeUpdate; dispid 82;
    procedure msLaunchInternetOptions; dispid 74;
    procedure SetExperimentalFlag(const bstrFlagString: WideString; vfFlag: WordBool); dispid 85;
    function GetExperimentalFlag(const bstrFlagString: WideString): WordBool; dispid 84;
    procedure SetExperimentalValue(const bstrValueString: WideString; dwValue: Cardinal); dispid 86;
    function GetExperimentalValue(const bstrValueString: WideString): Cardinal; dispid 87;
    procedure ResetAllExperimentalFlagsAndValues; dispid 92;
    function GetNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; dispid 89;
    procedure SetNeedIEAutoLaunchFlag(const bstrUrl: WideString; flag: WordBool); dispid 90;
    function HasNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; dispid 88;
    procedure LaunchIE(const bstrUrl: WideString; automated: WordBool); dispid 91;
    function GetCVListData: WideString; dispid 93;
    function GetCVListLocalData: WideString; dispid 94;
    function GetEMIEListData: WideString; dispid 95;
    function GetEMIEListLocalData: WideString; dispid 96;
    procedure OpenFavoritesPane; dispid 97;
    procedure OpenFavoritesSettings; dispid 98;
    procedure LaunchInHVSI(const bstrUrl: WideString); dispid 99;
  end;

  IShellUIHelper9 = interface(IShellUIHelper8)
    ['{6CDF73B0-7F2F-451F-BC0F-63E0F3284E54}']
    function GetOSSku: Cardinal; safecall;
  end;

  IShellUIHelper9Disp = dispinterface
    ['{6CDF73B0-7F2F-451F-BC0F-63E0F3284E54}']
    procedure ResetFirstBootMode; dispid 1;
    procedure ResetSafeMode; dispid 2;
    procedure RefreshOfflineDesktop; dispid 3;
    procedure AddFavorite(const URL: WideString; var Title: OleVariant); dispid 4;
    procedure AddChannel(const URL: WideString); dispid 5;
    procedure AddDesktopComponent(const URL: WideString; const Type_: WideString; var Left: OleVariant; var Top: OleVariant; var Width: OleVariant; var Height: OleVariant); dispid 6;
    function IsSubscribed(const URL: WideString): WordBool; dispid 7;
    procedure NavigateAndFind(const URL: WideString; const strQuery: WideString; var varTargetFrame: OleVariant); dispid 8;
    procedure ImportExportFavorites(fImport: WordBool; const strImpExpPath: WideString); dispid 9;
    procedure AutoCompleteSaveForm(var Form: OleVariant); dispid 10;
    procedure AutoScan(const strSearch: WideString; const strFailureUrl: WideString; var pvarTargetFrame: OleVariant); dispid 11;
    procedure AutoCompleteAttach(var Reserved: OleVariant); dispid 12;
    function ShowBrowserUI(const bstrName: WideString; var pvarIn: OleVariant): OleVariant; dispid 13;
    procedure AddSearchProvider(const URL: WideString); dispid 14;
    procedure RunOnceShown; dispid 15;
    procedure SkipRunOnce; dispid 16;
    procedure CustomizeSettings(fSQM: WordBool; fPhishing: WordBool; const bstrLocale: WideString); dispid 17;
    function SqmEnabled: WordBool; dispid 18;
    function PhishingEnabled: WordBool; dispid 19;
    function BrandImageUri: WideString; dispid 20;
    procedure SkipTabsWelcome; dispid 21;
    procedure DiagnoseConnection; dispid 22;
    procedure CustomizeClearType(fSet: WordBool); dispid 23;
    function IsSearchProviderInstalled(const URL: WideString): Cardinal; dispid 24;
    function IsSearchMigrated: WordBool; dispid 25;
    function DefaultSearchProvider: WideString; dispid 26;
    procedure RunOnceRequiredSettingsComplete(fComplete: WordBool); dispid 27;
    function RunOnceHasShown: WordBool; dispid 28;
    function SearchGuideUrl: WideString; dispid 29;
    procedure AddService(const URL: WideString); dispid 30;
    function IsServiceInstalled(const URL: WideString; const Verb: WideString): Cardinal; dispid 31;
    function InPrivateFilteringEnabled: WordBool; dispid 37;
    procedure AddToFavoritesBar(const URL: WideString; const Title: WideString; var Type_: OleVariant); dispid 32;
    procedure BuildNewTabPage; dispid 33;
    procedure SetRecentlyClosedVisible(fVisible: WordBool); dispid 34;
    procedure SetActivitiesVisible(fVisible: WordBool); dispid 35;
    procedure ContentDiscoveryReset; dispid 36;
    function IsSuggestedSitesEnabled: WordBool; dispid 38;
    procedure EnableSuggestedSites(fEnable: WordBool); dispid 39;
    procedure NavigateToSuggestedSites(const bstrRelativeUrl: WideString); dispid 40;
    procedure ShowTabsHelp; dispid 41;
    procedure ShowInPrivateHelp; dispid 42;
    function msIsSiteMode: WordBool; dispid 43;
    procedure msSiteModeShowThumbBar; dispid 47;
    function msSiteModeAddThumbBarButton(const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 48;
    procedure msSiteModeUpdateThumbBarButton(const ButtonID: OleVariant; fEnabled: WordBool; fVisible: WordBool); dispid 46;
    procedure msSiteModeSetIconOverlay(const IconUrl: WideString; var pvarDescription: OleVariant); dispid 44;
    procedure msSiteModeClearIconOverlay; dispid 45;
    procedure msAddSiteMode; dispid 49;
    procedure msSiteModeCreateJumpList(const bstrHeader: WideString); dispid 51;
    procedure msSiteModeAddJumpListItem(const bstrName: WideString; const bstrActionUri: WideString; const bstrIconUri: WideString; var pvarWindowType: OleVariant); dispid 52;
    procedure msSiteModeClearJumpList; dispid 53;
    procedure msSiteModeShowJumpList; dispid 56;
    function msSiteModeAddButtonStyle(const uiButtonID: OleVariant; const bstrIconURL: WideString; const bstrTooltip: WideString): OleVariant; dispid 54;
    procedure msSiteModeShowButtonStyle(const uiButtonID: OleVariant; const uiStyleID: OleVariant); dispid 55;
    procedure msSiteModeActivate; dispid 58;
    function msIsSiteModeFirstRun(fPreserveState: WordBool): OleVariant; dispid 59;
    procedure msAddTrackingProtectionList(const URL: WideString; const bstrFilterName: WideString); dispid 57;
    function msTrackingProtectionEnabled: WordBool; dispid 60;
    function msActiveXFilteringEnabled: WordBool; dispid 61;
    function msProvisionNetworks(const bstrProvisioningXml: WideString): OleVariant; dispid 62;
    procedure msReportSafeUrl; dispid 63;
    procedure msSiteModeRefreshBadge; dispid 64;
    procedure msSiteModeClearBadge; dispid 65;
    procedure msDiagnoseConnectionUILess; dispid 66;
    procedure msLaunchNetworkClientHelp; dispid 67;
    procedure msChangeDefaultBrowser(fChange: WordBool); dispid 68;
    procedure msStopPeriodicTileUpdate; dispid 69;
    procedure msStartPeriodicTileUpdate(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 70;
    procedure msStartPeriodicTileUpdateBatch(const pollingUris: OleVariant; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 75;
    procedure msClearTile; dispid 71;
    procedure msEnableTileNotificationQueue(fChange: WordBool); dispid 72;
    function msPinnedSiteState: OleVariant; dispid 73;
    procedure msEnableTileNotificationQueueForSquare150x150(fChange: WordBool); dispid 76;
    procedure msEnableTileNotificationQueueForWide310x150(fChange: WordBool); dispid 77;
    procedure msEnableTileNotificationQueueForSquare310x310(fChange: WordBool); dispid 78;
    procedure msScheduledTileNotification(const bstrNotificationXml: WideString; const bstrNotificationId: WideString; const bstrNotificationTag: WideString; const startTime: OleVariant; const expirationTime: OleVariant); dispid 79;
    procedure msRemoveScheduledTileNotification(const bstrNotificationId: WideString); dispid 80;
    procedure msStartPeriodicBadgeUpdate(const pollingUri: WideString; const startTime: OleVariant; const uiUpdateRecurrence: OleVariant); dispid 81;
    procedure msStopPeriodicBadgeUpdate; dispid 82;
    procedure msLaunchInternetOptions; dispid 74;
    procedure SetExperimentalFlag(const bstrFlagString: WideString; vfFlag: WordBool); dispid 85;
    function GetExperimentalFlag(const bstrFlagString: WideString): WordBool; dispid 84;
    procedure SetExperimentalValue(const bstrValueString: WideString; dwValue: Cardinal); dispid 86;
    function GetExperimentalValue(const bstrValueString: WideString): Cardinal; dispid 87;
    procedure ResetAllExperimentalFlagsAndValues; dispid 92;
    function GetNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; dispid 89;
    procedure SetNeedIEAutoLaunchFlag(const bstrUrl: WideString; flag: WordBool); dispid 90;
    function HasNeedIEAutoLaunchFlag(const bstrUrl: WideString): WordBool; dispid 88;
    procedure LaunchIE(const bstrUrl: WideString; automated: WordBool); dispid 91;
    function GetCVListData: WideString; dispid 93;
    function GetCVListLocalData: WideString; dispid 94;
    function GetEMIEListData: WideString; dispid 95;
    function GetEMIEListLocalData: WideString; dispid 96;
    procedure OpenFavoritesPane; dispid 97;
    procedure OpenFavoritesSettings; dispid 98;
    procedure LaunchInHVSI(const bstrUrl: WideString); dispid 99;
    function GetOSSku: Cardinal; dispid 103;
  end;

  DShellNameSpaceEvents = dispinterface
    ['{55136806-B2DE-11D1-B9F2-00A0C98BC547}']
    procedure FavoritesSelectionChange(cItems: Integer; hItem: Integer; const strName: WideString; const strUrl: WideString; cVisits: Integer; const strDate: WideString; fAvailableOffline: Integer); dispid 1;
    procedure SelectionChange; dispid 2;
    procedure DoubleClick; dispid 3;
    procedure Initialized; dispid 4;
  end;

  IShellFavoritesNameSpace = interface(IDispatch)
    ['{55136804-B2DE-11D1-B9F2-00A0C98BC547}']
    procedure MoveSelectionUp; safecall;
    procedure MoveSelectionDown; safecall;
    procedure ResetSort; safecall;
    procedure NewFolder; safecall;
    procedure Synchronize; safecall;
    procedure Import; safecall;
    procedure Export; safecall;
    procedure InvokeContextMenuCommand(const strCommand: WideString); safecall;
    procedure MoveSelectionTo; safecall;
    function Get_SubscriptionsEnabled: WordBool; safecall;
    function CreateSubscriptionForSelection: WordBool; safecall;
    function DeleteSubscriptionForSelection: WordBool; safecall;
    procedure SetRoot(const bstrFullPath: WideString); safecall;
    property SubscriptionsEnabled: WordBool read Get_SubscriptionsEnabled;
  end;

  IShellFavoritesNameSpaceDisp = dispinterface
    ['{55136804-B2DE-11D1-B9F2-00A0C98BC547}']
    procedure MoveSelectionUp; dispid 1;
    procedure MoveSelectionDown; dispid 2;
    procedure ResetSort; dispid 3;
    procedure NewFolder; dispid 4;
    procedure Synchronize; dispid 5;
    procedure Import; dispid 6;
    procedure Export; dispid 7;
    procedure InvokeContextMenuCommand(const strCommand: WideString); dispid 8;
    procedure MoveSelectionTo; dispid 9;
    function CreateSubscriptionForSelection: WordBool; dispid 11;
    function DeleteSubscriptionForSelection: WordBool; dispid 12;
    procedure SetRoot(const bstrFullPath: WideString); dispid 13;
    property SubscriptionsEnabled: WordBool readonly dispid 10;
  end;

  IShellNameSpace = interface(IShellFavoritesNameSpace)
    ['{E572D3C9-37BE-4AE2-825D-D521763E3108}']
    function Get_EnumOptions: Integer; safecall;
    procedure Set_EnumOptions(pgrfEnumFlags: Integer); safecall;
    function Get_SelectedItem: IDispatch; safecall;
    procedure Set_SelectedItem(const pItem: IDispatch); safecall;
    function Get_Root: OleVariant; safecall;
    procedure Set_Root(const pvar: OleVariant); safecall;
    function Get_Depth: Integer; safecall;
    procedure Set_Depth(piDepth: Integer); safecall;
    function Get_Mode: Cardinal; safecall;
    procedure Set_Mode(puMode: Cardinal); safecall;
    function Get_Flags: Cardinal; safecall;
    procedure Set_Flags(pdwFlags: Cardinal); safecall;
    procedure Set_TVFlags(dwFlags: Cardinal); safecall;
    function Get_TVFlags: Cardinal; safecall;
    function Get_Columns: WideString; safecall;
    procedure Set_Columns(const bstrColumns: WideString); safecall;
    function Get_CountViewTypes: Integer; safecall;
    procedure SetViewType(iType: Integer); safecall;
    function SelectedItems: IDispatch; safecall;
    procedure Expand(const var_: OleVariant; iDepth: Integer); safecall;
    procedure UnselectAll; safecall;
    property EnumOptions: Integer read Get_EnumOptions write Set_EnumOptions;
    property SelectedItem: IDispatch read Get_SelectedItem write Set_SelectedItem;
    property Root: OleVariant read Get_Root write Set_Root;
    property Depth: Integer read Get_Depth write Set_Depth;
    property Mode: Cardinal read Get_Mode write Set_Mode;
    property Flags: Cardinal read Get_Flags write Set_Flags;
    property TVFlags: Cardinal read Get_TVFlags write Set_TVFlags;
    property Columns: WideString read Get_Columns write Set_Columns;
    property CountViewTypes: Integer read Get_CountViewTypes;
  end;

  IShellNameSpaceDisp = dispinterface
    ['{E572D3C9-37BE-4AE2-825D-D521763E3108}']
    procedure MoveSelectionUp; dispid 1;
    procedure MoveSelectionDown; dispid 2;
    procedure ResetSort; dispid 3;
    procedure NewFolder; dispid 4;
    procedure Synchronize; dispid 5;
    procedure Import; dispid 6;
    procedure Export; dispid 7;
    procedure InvokeContextMenuCommand(const strCommand: WideString); dispid 8;
    procedure MoveSelectionTo; dispid 9;
    function CreateSubscriptionForSelection: WordBool; dispid 11;
    function DeleteSubscriptionForSelection: WordBool; dispid 12;
    procedure SetRoot(const bstrFullPath: WideString); dispid 13;
    procedure SetViewType(iType: Integer); dispid 23;
    function SelectedItems: IDispatch; dispid 24;
    procedure Expand(const var_: OleVariant; iDepth: Integer); dispid 25;
    procedure UnselectAll; dispid 26;
    property SubscriptionsEnabled: WordBool readonly dispid 10;
    property EnumOptions: Integer dispid 14;
    property SelectedItem: IDispatch dispid 15;
    property Root: OleVariant dispid 16;
    property Depth: Integer dispid 17;
    property Mode: Cardinal dispid 18;
    property Flags: Cardinal dispid 19;
    property TVFlags: Cardinal dispid 20;
    property Columns: WideString dispid 21;
    property CountViewTypes: Integer readonly dispid 22;
  end;

  IScriptErrorList = interface(IDispatch)
    ['{F3470F24-15FD-11D2-BB2E-00805FF7EFCA}']
    procedure advanceError; safecall;
    procedure retreatError; safecall;
    function canAdvanceError: Integer; safecall;
    function canRetreatError: Integer; safecall;
    function getErrorLine: Integer; safecall;
    function getErrorChar: Integer; safecall;
    function getErrorCode: Integer; safecall;
    function getErrorMsg: WideString; safecall;
    function getErrorUrl: WideString; safecall;
    function getAlwaysShowLockState: Integer; safecall;
    function getDetailsPaneOpen: Integer; safecall;
    procedure setDetailsPaneOpen(fDetailsPaneOpen: Integer); safecall;
    function getPerErrorDisplay: Integer; safecall;
    procedure setPerErrorDisplay(fPerErrorDisplay: Integer); safecall;
  end;

  IScriptErrorListDisp = dispinterface
    ['{F3470F24-15FD-11D2-BB2E-00805FF7EFCA}']
    procedure advanceError; dispid 10;
    procedure retreatError; dispid 11;
    function canAdvanceError: Integer; dispid 12;
    function canRetreatError: Integer; dispid 13;
    function getErrorLine: Integer; dispid 14;
    function getErrorChar: Integer; dispid 15;
    function getErrorCode: Integer; dispid 16;
    function getErrorMsg: WideString; dispid 17;
    function getErrorUrl: WideString; dispid 18;
    function getAlwaysShowLockState: Integer; dispid 23;
    function getDetailsPaneOpen: Integer; dispid 19;
    procedure setDetailsPaneOpen(fDetailsPaneOpen: Integer); dispid 20;
    function getPerErrorDisplay: Integer; dispid 21;
    procedure setPerErrorDisplay(fPerErrorDisplay: Integer); dispid 22;
  end;

  { WebBrowser_V1, its default interface }
  CoWebBrowser_V1 = class
    class function Create: IWebBrowser;
    class function CreateRemote(const AMachineName: string): IWebBrowser;
  end;

  { WebBrowser, its default interface }
  CoWebBrowser = class
    class function Create: IWebBrowser2;
    class function CreateRemote(const AMachineName: string): IWebBrowser2;
  end;

  { InternetExplorer, its default interface }
  CoInternetExplorer = class
    class function Create: IWebBrowser2;
    class function CreateRemote(const AMachineName: string): IWebBrowser2;
  end;

  { InternetExplorerMedium, its default interface }
  CoInternetExplorerMedium = class
    class function Create: IWebBrowser2;
    class function CreateRemote(const AMachineName: string): IWebBrowser2;
  end;

  { ShellWindows, its default interface }
  CoShellWindows = class
    class function Create: IShellWindows;
    class function CreateRemote(const AMachineName: string): IShellWindows;
  end;

  { ShellUIHelper, its default interface }
  CoShellUIHelper = class
    class function Create: IShellUIHelper9;
    class function CreateRemote(const AMachineName: string): IShellUIHelper9;
  end;

  { ShellNameSpace, its default interface }
  CoShellNameSpace = class
    class function Create: IShellNameSpace;
    class function CreateRemote(const AMachineName: string): IShellNameSpace;
  end;

  TWebBrowser_V1BeforeNavigateEvent = procedure(ASender: TObject; const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Cancel: WordBool) of object;
  TWebBrowser_V1NavigateCompleteEvent = procedure(ASender: TObject; const URL: WideString) of object;
  TWebBrowser_V1StatusTextChangeEvent = procedure(ASender: TObject; const Text: WideString) of object;
  TWebBrowser_V1ProgressChangeEvent = procedure(ASender: TObject; Progress: Integer; ProgressMax: Integer) of object;
  TWebBrowser_V1DownloadCompleteEvent = procedure(ASender: TObject) of object;
  TWebBrowser_V1CommandStateChangeEvent = procedure(ASender: TObject; Command: Integer; Enable: WordBool) of object;
  TWebBrowser_V1DownloadBeginEvent = procedure(ASender: TObject) of object;
  TWebBrowser_V1NewWindowEvent = procedure(ASender: TObject; const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Processed: WordBool) of object;
  TWebBrowser_V1TitleChangeEvent = procedure(ASender: TObject; const Text: WideString) of object;
  TWebBrowser_V1FrameBeforeNavigateEvent = procedure(ASender: TObject; const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Cancel: WordBool) of object;
  TWebBrowser_V1FrameNavigateCompleteEvent = procedure(ASender: TObject; const URL: WideString) of object;
  TWebBrowser_V1FrameNewWindowEvent = procedure(ASender: TObject; const URL: WideString; Flags: Integer; const TargetFrameName: WideString; var PostData: OleVariant; const Headers: WideString; var Processed: WordBool) of object;
  TWebBrowser_V1QuitEvent = procedure(ASender: TObject; var Cancel: WordBool) of object;
  TWebBrowser_V1WindowMoveEvent = procedure(ASender: TObject) of object;
  TWebBrowser_V1WindowResizeEvent = procedure(ASender: TObject) of object;
  TWebBrowser_V1WindowActivateEvent = procedure(ASender: TObject) of object;
  TWebBrowser_V1PropertyChangeEvent = procedure(ASender: TObject; const Property_: WideString) of object;

  { WebBrowser_V1, an ActiveX control: its default interface (DefaultInterface), its events }
  TWebBrowser_V1 = class(TOleControl)
  private
    FOnBeforeNavigate: TWebBrowser_V1BeforeNavigateEvent;
    FOnNavigateComplete: TWebBrowser_V1NavigateCompleteEvent;
    FOnStatusTextChange: TWebBrowser_V1StatusTextChangeEvent;
    FOnProgressChange: TWebBrowser_V1ProgressChangeEvent;
    FOnDownloadComplete: TWebBrowser_V1DownloadCompleteEvent;
    FOnCommandStateChange: TWebBrowser_V1CommandStateChangeEvent;
    FOnDownloadBegin: TWebBrowser_V1DownloadBeginEvent;
    FOnNewWindow: TWebBrowser_V1NewWindowEvent;
    FOnTitleChange: TWebBrowser_V1TitleChangeEvent;
    FOnFrameBeforeNavigate: TWebBrowser_V1FrameBeforeNavigateEvent;
    FOnFrameNavigateComplete: TWebBrowser_V1FrameNavigateCompleteEvent;
    FOnFrameNewWindow: TWebBrowser_V1FrameNewWindowEvent;
    FOnQuit: TWebBrowser_V1QuitEvent;
    FOnWindowMove: TWebBrowser_V1WindowMoveEvent;
    FOnWindowResize: TWebBrowser_V1WindowResizeEvent;
    FOnWindowActivate: TWebBrowser_V1WindowActivateEvent;
    FOnPropertyChange: TWebBrowser_V1PropertyChangeEvent;
    function GetDefaultInterface: IWebBrowser;
  protected
    procedure DoEvent(ADispId: Integer; const AArguments: TArray<OleVariant>; var AResult: OleVariant); override;
  public
    constructor Create(AOwner: TComponent); override;
    property DefaultInterface: IWebBrowser read GetDefaultInterface;
  published
    property OnBeforeNavigate: TWebBrowser_V1BeforeNavigateEvent read FOnBeforeNavigate write FOnBeforeNavigate;
    property OnNavigateComplete: TWebBrowser_V1NavigateCompleteEvent read FOnNavigateComplete write FOnNavigateComplete;
    property OnStatusTextChange: TWebBrowser_V1StatusTextChangeEvent read FOnStatusTextChange write FOnStatusTextChange;
    property OnProgressChange: TWebBrowser_V1ProgressChangeEvent read FOnProgressChange write FOnProgressChange;
    property OnDownloadComplete: TWebBrowser_V1DownloadCompleteEvent read FOnDownloadComplete write FOnDownloadComplete;
    property OnCommandStateChange: TWebBrowser_V1CommandStateChangeEvent read FOnCommandStateChange write FOnCommandStateChange;
    property OnDownloadBegin: TWebBrowser_V1DownloadBeginEvent read FOnDownloadBegin write FOnDownloadBegin;
    property OnNewWindow: TWebBrowser_V1NewWindowEvent read FOnNewWindow write FOnNewWindow;
    property OnTitleChange: TWebBrowser_V1TitleChangeEvent read FOnTitleChange write FOnTitleChange;
    property OnFrameBeforeNavigate: TWebBrowser_V1FrameBeforeNavigateEvent read FOnFrameBeforeNavigate write FOnFrameBeforeNavigate;
    property OnFrameNavigateComplete: TWebBrowser_V1FrameNavigateCompleteEvent read FOnFrameNavigateComplete write FOnFrameNavigateComplete;
    property OnFrameNewWindow: TWebBrowser_V1FrameNewWindowEvent read FOnFrameNewWindow write FOnFrameNewWindow;
    property OnQuit: TWebBrowser_V1QuitEvent read FOnQuit write FOnQuit;
    property OnWindowMove: TWebBrowser_V1WindowMoveEvent read FOnWindowMove write FOnWindowMove;
    property OnWindowResize: TWebBrowser_V1WindowResizeEvent read FOnWindowResize write FOnWindowResize;
    property OnWindowActivate: TWebBrowser_V1WindowActivateEvent read FOnWindowActivate write FOnWindowActivate;
    property OnPropertyChange: TWebBrowser_V1PropertyChangeEvent read FOnPropertyChange write FOnPropertyChange;
  end;

  TWebBrowserStatusTextChangeEvent = procedure(ASender: TObject; const Text: WideString) of object;
  TWebBrowserProgressChangeEvent = procedure(ASender: TObject; Progress: Integer; ProgressMax: Integer) of object;
  TWebBrowserCommandStateChangeEvent = procedure(ASender: TObject; Command: Integer; Enable: WordBool) of object;
  TWebBrowserDownloadBeginEvent = procedure(ASender: TObject) of object;
  TWebBrowserDownloadCompleteEvent = procedure(ASender: TObject) of object;
  TWebBrowserTitleChangeEvent = procedure(ASender: TObject; const Text: WideString) of object;
  TWebBrowserPropertyChangeEvent = procedure(ASender: TObject; const szProperty: WideString) of object;
  TWebBrowserBeforeNavigate2Event = procedure(ASender: TObject; const pDisp: IDispatch; var URL: OleVariant; var Flags: OleVariant; var TargetFrameName: OleVariant; var PostData: OleVariant; var Headers: OleVariant; var Cancel: WordBool) of object;
  TWebBrowserNewWindow2Event = procedure(ASender: TObject; var ppDisp: IDispatch; var Cancel: WordBool) of object;
  TWebBrowserNavigateComplete2Event = procedure(ASender: TObject; const pDisp: IDispatch; var URL: OleVariant) of object;
  TWebBrowserDocumentCompleteEvent = procedure(ASender: TObject; const pDisp: IDispatch; var URL: OleVariant) of object;
  TWebBrowserOnQuitEvent = procedure(ASender: TObject) of object;
  TWebBrowserOnVisibleEvent = procedure(ASender: TObject; Visible: WordBool) of object;
  TWebBrowserOnToolBarEvent = procedure(ASender: TObject; ToolBar: WordBool) of object;
  TWebBrowserOnMenuBarEvent = procedure(ASender: TObject; MenuBar: WordBool) of object;
  TWebBrowserOnStatusBarEvent = procedure(ASender: TObject; StatusBar: WordBool) of object;
  TWebBrowserOnFullScreenEvent = procedure(ASender: TObject; FullScreen: WordBool) of object;
  TWebBrowserOnTheaterModeEvent = procedure(ASender: TObject; TheaterMode: WordBool) of object;
  TWebBrowserWindowSetResizableEvent = procedure(ASender: TObject; Resizable: WordBool) of object;
  TWebBrowserWindowSetLeftEvent = procedure(ASender: TObject; Left: Integer) of object;
  TWebBrowserWindowSetTopEvent = procedure(ASender: TObject; Top: Integer) of object;
  TWebBrowserWindowSetWidthEvent = procedure(ASender: TObject; Width: Integer) of object;
  TWebBrowserWindowSetHeightEvent = procedure(ASender: TObject; Height: Integer) of object;
  TWebBrowserWindowClosingEvent = procedure(ASender: TObject; IsChildWindow: WordBool; var Cancel: WordBool) of object;
  TWebBrowserClientToHostWindowEvent = procedure(ASender: TObject; var CX: Integer; var CY: Integer) of object;
  TWebBrowserSetSecureLockIconEvent = procedure(ASender: TObject; SecureLockIcon: Integer) of object;
  TWebBrowserFileDownloadEvent = procedure(ASender: TObject; ActiveDocument: WordBool; var Cancel: WordBool) of object;
  TWebBrowserNavigateErrorEvent = procedure(ASender: TObject; const pDisp: IDispatch; var URL: OleVariant; var Frame: OleVariant; var StatusCode: OleVariant; var Cancel: WordBool) of object;
  TWebBrowserPrintTemplateInstantiationEvent = procedure(ASender: TObject; const pDisp: IDispatch) of object;
  TWebBrowserPrintTemplateTeardownEvent = procedure(ASender: TObject; const pDisp: IDispatch) of object;
  TWebBrowserUpdatePageStatusEvent = procedure(ASender: TObject; const pDisp: IDispatch; var nPage: OleVariant; var fDone: OleVariant) of object;
  TWebBrowserPrivacyImpactedStateChangeEvent = procedure(ASender: TObject; bImpacted: WordBool) of object;
  TWebBrowserNewWindow3Event = procedure(ASender: TObject; var ppDisp: IDispatch; var Cancel: WordBool; dwFlags: Cardinal; const bstrUrlContext: WideString; const bstrUrl: WideString) of object;
  TWebBrowserSetPhishingFilterStatusEvent = procedure(ASender: TObject; PhishingFilterStatus: Integer) of object;
  TWebBrowserWindowStateChangedEvent = procedure(ASender: TObject; dwWindowStateFlags: Cardinal; dwValidFlagsMask: Cardinal) of object;
  TWebBrowserNewProcessEvent = procedure(ASender: TObject; lCauseFlag: Integer; const pWB2: IDispatch; var Cancel: WordBool) of object;
  TWebBrowserThirdPartyUrlBlockedEvent = procedure(ASender: TObject; var URL: OleVariant; dwCount: Cardinal) of object;
  TWebBrowserRedirectXDomainBlockedEvent = procedure(ASender: TObject; const pDisp: IDispatch; var StartURL: OleVariant; var RedirectURL: OleVariant; var Frame: OleVariant; var StatusCode: OleVariant) of object;
  TWebBrowserBeforeScriptExecuteEvent = procedure(ASender: TObject; const pDispWindow: IDispatch) of object;
  TWebBrowserWebWorkerStartedEvent = procedure(ASender: TObject; dwUniqueID: Cardinal; const bstrWorkerLabel: WideString) of object;
  TWebBrowserWebWorkerFinsihedEvent = procedure(ASender: TObject; dwUniqueID: Cardinal) of object;

  { WebBrowser, an ActiveX control: its default interface (DefaultInterface), its events }
  TWebBrowser = class(TOleControl)
  private
    FOnStatusTextChange: TWebBrowserStatusTextChangeEvent;
    FOnProgressChange: TWebBrowserProgressChangeEvent;
    FOnCommandStateChange: TWebBrowserCommandStateChangeEvent;
    FOnDownloadBegin: TWebBrowserDownloadBeginEvent;
    FOnDownloadComplete: TWebBrowserDownloadCompleteEvent;
    FOnTitleChange: TWebBrowserTitleChangeEvent;
    FOnPropertyChange: TWebBrowserPropertyChangeEvent;
    FOnBeforeNavigate2: TWebBrowserBeforeNavigate2Event;
    FOnNewWindow2: TWebBrowserNewWindow2Event;
    FOnNavigateComplete2: TWebBrowserNavigateComplete2Event;
    FOnDocumentComplete: TWebBrowserDocumentCompleteEvent;
    FOnOnQuit: TWebBrowserOnQuitEvent;
    FOnOnVisible: TWebBrowserOnVisibleEvent;
    FOnOnToolBar: TWebBrowserOnToolBarEvent;
    FOnOnMenuBar: TWebBrowserOnMenuBarEvent;
    FOnOnStatusBar: TWebBrowserOnStatusBarEvent;
    FOnOnFullScreen: TWebBrowserOnFullScreenEvent;
    FOnOnTheaterMode: TWebBrowserOnTheaterModeEvent;
    FOnWindowSetResizable: TWebBrowserWindowSetResizableEvent;
    FOnWindowSetLeft: TWebBrowserWindowSetLeftEvent;
    FOnWindowSetTop: TWebBrowserWindowSetTopEvent;
    FOnWindowSetWidth: TWebBrowserWindowSetWidthEvent;
    FOnWindowSetHeight: TWebBrowserWindowSetHeightEvent;
    FOnWindowClosing: TWebBrowserWindowClosingEvent;
    FOnClientToHostWindow: TWebBrowserClientToHostWindowEvent;
    FOnSetSecureLockIcon: TWebBrowserSetSecureLockIconEvent;
    FOnFileDownload: TWebBrowserFileDownloadEvent;
    FOnNavigateError: TWebBrowserNavigateErrorEvent;
    FOnPrintTemplateInstantiation: TWebBrowserPrintTemplateInstantiationEvent;
    FOnPrintTemplateTeardown: TWebBrowserPrintTemplateTeardownEvent;
    FOnUpdatePageStatus: TWebBrowserUpdatePageStatusEvent;
    FOnPrivacyImpactedStateChange: TWebBrowserPrivacyImpactedStateChangeEvent;
    FOnNewWindow3: TWebBrowserNewWindow3Event;
    FOnSetPhishingFilterStatus: TWebBrowserSetPhishingFilterStatusEvent;
    FOnWindowStateChanged: TWebBrowserWindowStateChangedEvent;
    FOnNewProcess: TWebBrowserNewProcessEvent;
    FOnThirdPartyUrlBlocked: TWebBrowserThirdPartyUrlBlockedEvent;
    FOnRedirectXDomainBlocked: TWebBrowserRedirectXDomainBlockedEvent;
    FOnBeforeScriptExecute: TWebBrowserBeforeScriptExecuteEvent;
    FOnWebWorkerStarted: TWebBrowserWebWorkerStartedEvent;
    FOnWebWorkerFinsihed: TWebBrowserWebWorkerFinsihedEvent;
    function GetDefaultInterface: IWebBrowser2;
  protected
    procedure DoEvent(ADispId: Integer; const AArguments: TArray<OleVariant>; var AResult: OleVariant); override;
  public
    constructor Create(AOwner: TComponent); override;
    property DefaultInterface: IWebBrowser2 read GetDefaultInterface;
  published
    property OnStatusTextChange: TWebBrowserStatusTextChangeEvent read FOnStatusTextChange write FOnStatusTextChange;
    property OnProgressChange: TWebBrowserProgressChangeEvent read FOnProgressChange write FOnProgressChange;
    property OnCommandStateChange: TWebBrowserCommandStateChangeEvent read FOnCommandStateChange write FOnCommandStateChange;
    property OnDownloadBegin: TWebBrowserDownloadBeginEvent read FOnDownloadBegin write FOnDownloadBegin;
    property OnDownloadComplete: TWebBrowserDownloadCompleteEvent read FOnDownloadComplete write FOnDownloadComplete;
    property OnTitleChange: TWebBrowserTitleChangeEvent read FOnTitleChange write FOnTitleChange;
    property OnPropertyChange: TWebBrowserPropertyChangeEvent read FOnPropertyChange write FOnPropertyChange;
    property OnBeforeNavigate2: TWebBrowserBeforeNavigate2Event read FOnBeforeNavigate2 write FOnBeforeNavigate2;
    property OnNewWindow2: TWebBrowserNewWindow2Event read FOnNewWindow2 write FOnNewWindow2;
    property OnNavigateComplete2: TWebBrowserNavigateComplete2Event read FOnNavigateComplete2 write FOnNavigateComplete2;
    property OnDocumentComplete: TWebBrowserDocumentCompleteEvent read FOnDocumentComplete write FOnDocumentComplete;
    property OnOnQuit: TWebBrowserOnQuitEvent read FOnOnQuit write FOnOnQuit;
    property OnOnVisible: TWebBrowserOnVisibleEvent read FOnOnVisible write FOnOnVisible;
    property OnOnToolBar: TWebBrowserOnToolBarEvent read FOnOnToolBar write FOnOnToolBar;
    property OnOnMenuBar: TWebBrowserOnMenuBarEvent read FOnOnMenuBar write FOnOnMenuBar;
    property OnOnStatusBar: TWebBrowserOnStatusBarEvent read FOnOnStatusBar write FOnOnStatusBar;
    property OnOnFullScreen: TWebBrowserOnFullScreenEvent read FOnOnFullScreen write FOnOnFullScreen;
    property OnOnTheaterMode: TWebBrowserOnTheaterModeEvent read FOnOnTheaterMode write FOnOnTheaterMode;
    property OnWindowSetResizable: TWebBrowserWindowSetResizableEvent read FOnWindowSetResizable write FOnWindowSetResizable;
    property OnWindowSetLeft: TWebBrowserWindowSetLeftEvent read FOnWindowSetLeft write FOnWindowSetLeft;
    property OnWindowSetTop: TWebBrowserWindowSetTopEvent read FOnWindowSetTop write FOnWindowSetTop;
    property OnWindowSetWidth: TWebBrowserWindowSetWidthEvent read FOnWindowSetWidth write FOnWindowSetWidth;
    property OnWindowSetHeight: TWebBrowserWindowSetHeightEvent read FOnWindowSetHeight write FOnWindowSetHeight;
    property OnWindowClosing: TWebBrowserWindowClosingEvent read FOnWindowClosing write FOnWindowClosing;
    property OnClientToHostWindow: TWebBrowserClientToHostWindowEvent read FOnClientToHostWindow write FOnClientToHostWindow;
    property OnSetSecureLockIcon: TWebBrowserSetSecureLockIconEvent read FOnSetSecureLockIcon write FOnSetSecureLockIcon;
    property OnFileDownload: TWebBrowserFileDownloadEvent read FOnFileDownload write FOnFileDownload;
    property OnNavigateError: TWebBrowserNavigateErrorEvent read FOnNavigateError write FOnNavigateError;
    property OnPrintTemplateInstantiation: TWebBrowserPrintTemplateInstantiationEvent read FOnPrintTemplateInstantiation write FOnPrintTemplateInstantiation;
    property OnPrintTemplateTeardown: TWebBrowserPrintTemplateTeardownEvent read FOnPrintTemplateTeardown write FOnPrintTemplateTeardown;
    property OnUpdatePageStatus: TWebBrowserUpdatePageStatusEvent read FOnUpdatePageStatus write FOnUpdatePageStatus;
    property OnPrivacyImpactedStateChange: TWebBrowserPrivacyImpactedStateChangeEvent read FOnPrivacyImpactedStateChange write FOnPrivacyImpactedStateChange;
    property OnNewWindow3: TWebBrowserNewWindow3Event read FOnNewWindow3 write FOnNewWindow3;
    property OnSetPhishingFilterStatus: TWebBrowserSetPhishingFilterStatusEvent read FOnSetPhishingFilterStatus write FOnSetPhishingFilterStatus;
    property OnWindowStateChanged: TWebBrowserWindowStateChangedEvent read FOnWindowStateChanged write FOnWindowStateChanged;
    property OnNewProcess: TWebBrowserNewProcessEvent read FOnNewProcess write FOnNewProcess;
    property OnThirdPartyUrlBlocked: TWebBrowserThirdPartyUrlBlockedEvent read FOnThirdPartyUrlBlocked write FOnThirdPartyUrlBlocked;
    property OnRedirectXDomainBlocked: TWebBrowserRedirectXDomainBlockedEvent read FOnRedirectXDomainBlocked write FOnRedirectXDomainBlocked;
    property OnBeforeScriptExecute: TWebBrowserBeforeScriptExecuteEvent read FOnBeforeScriptExecute write FOnBeforeScriptExecute;
    property OnWebWorkerStarted: TWebBrowserWebWorkerStartedEvent read FOnWebWorkerStarted write FOnWebWorkerStarted;
    property OnWebWorkerFinsihed: TWebBrowserWebWorkerFinsihedEvent read FOnWebWorkerFinsihed write FOnWebWorkerFinsihed;
  end;

procedure Register;

implementation

class function CoWebBrowser_V1.Create: IWebBrowser;
begin
  Result := CreateComObject(CLASS_WebBrowser_V1) as IWebBrowser;
end;

class function CoWebBrowser_V1.CreateRemote(const AMachineName: string): IWebBrowser;
begin
  Result := CreateRemoteComObject(AMachineName, CLASS_WebBrowser_V1) as IWebBrowser;
end;

class function CoWebBrowser.Create: IWebBrowser2;
begin
  Result := CreateComObject(CLASS_WebBrowser) as IWebBrowser2;
end;

class function CoWebBrowser.CreateRemote(const AMachineName: string): IWebBrowser2;
begin
  Result := CreateRemoteComObject(AMachineName, CLASS_WebBrowser) as IWebBrowser2;
end;

class function CoInternetExplorer.Create: IWebBrowser2;
begin
  Result := CreateComObject(CLASS_InternetExplorer) as IWebBrowser2;
end;

class function CoInternetExplorer.CreateRemote(const AMachineName: string): IWebBrowser2;
begin
  Result := CreateRemoteComObject(AMachineName, CLASS_InternetExplorer) as IWebBrowser2;
end;

class function CoInternetExplorerMedium.Create: IWebBrowser2;
begin
  Result := CreateComObject(CLASS_InternetExplorerMedium) as IWebBrowser2;
end;

class function CoInternetExplorerMedium.CreateRemote(const AMachineName: string): IWebBrowser2;
begin
  Result := CreateRemoteComObject(AMachineName, CLASS_InternetExplorerMedium) as IWebBrowser2;
end;

class function CoShellWindows.Create: IShellWindows;
begin
  Result := CreateComObject(CLASS_ShellWindows) as IShellWindows;
end;

class function CoShellWindows.CreateRemote(const AMachineName: string): IShellWindows;
begin
  Result := CreateRemoteComObject(AMachineName, CLASS_ShellWindows) as IShellWindows;
end;

class function CoShellUIHelper.Create: IShellUIHelper9;
begin
  Result := CreateComObject(CLASS_ShellUIHelper) as IShellUIHelper9;
end;

class function CoShellUIHelper.CreateRemote(const AMachineName: string): IShellUIHelper9;
begin
  Result := CreateRemoteComObject(AMachineName, CLASS_ShellUIHelper) as IShellUIHelper9;
end;

class function CoShellNameSpace.Create: IShellNameSpace;
begin
  Result := CreateComObject(CLASS_ShellNameSpace) as IShellNameSpace;
end;

class function CoShellNameSpace.CreateRemote(const AMachineName: string): IShellNameSpace;
begin
  Result := CreateRemoteComObject(AMachineName, CLASS_ShellNameSpace) as IShellNameSpace;
end;

constructor TWebBrowser_V1.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ClassId := '{EAB22AC3-30C1-11CF-A7EB-0000C05BAE0B}';
end;

function TWebBrowser_V1.GetDefaultInterface: IWebBrowser;
begin
  Result := Unknown as IWebBrowser;
end;

procedure TWebBrowser_V1.DoEvent(ADispId: Integer; const AArguments: TArray<OleVariant>; var AResult: OleVariant);
begin
  inherited DoEvent(ADispId, AArguments, AResult);
  case ADispId of
    100:
      if Assigned(FOnBeforeNavigate) then
      begin
        var A0: WideString := AArguments[0];
        var A1: Integer := AArguments[1];
        var A2: WideString := AArguments[2];
        var A3: OleVariant := AArguments[3];
        var A4: WideString := AArguments[4];
        var A5: WordBool := AArguments[5];
        FOnBeforeNavigate(Self, A0, A1, A2, A3, A4, A5);
        OleSetByRef(AArguments[3], A3);
        OleSetByRef(AArguments[5], A5);
      end;
    101:
      if Assigned(FOnNavigateComplete) then
      begin
        var A0: WideString := AArguments[0];
        FOnNavigateComplete(Self, A0);
      end;
    102:
      if Assigned(FOnStatusTextChange) then
      begin
        var A0: WideString := AArguments[0];
        FOnStatusTextChange(Self, A0);
      end;
    108:
      if Assigned(FOnProgressChange) then
      begin
        var A0: Integer := AArguments[0];
        var A1: Integer := AArguments[1];
        FOnProgressChange(Self, A0, A1);
      end;
    104:
      if Assigned(FOnDownloadComplete) then
      begin
        FOnDownloadComplete(Self);
      end;
    105:
      if Assigned(FOnCommandStateChange) then
      begin
        var A0: Integer := AArguments[0];
        var A1: WordBool := AArguments[1];
        FOnCommandStateChange(Self, A0, A1);
      end;
    106:
      if Assigned(FOnDownloadBegin) then
      begin
        FOnDownloadBegin(Self);
      end;
    107:
      if Assigned(FOnNewWindow) then
      begin
        var A0: WideString := AArguments[0];
        var A1: Integer := AArguments[1];
        var A2: WideString := AArguments[2];
        var A3: OleVariant := AArguments[3];
        var A4: WideString := AArguments[4];
        var A5: WordBool := AArguments[5];
        FOnNewWindow(Self, A0, A1, A2, A3, A4, A5);
        OleSetByRef(AArguments[3], A3);
        OleSetByRef(AArguments[5], A5);
      end;
    113:
      if Assigned(FOnTitleChange) then
      begin
        var A0: WideString := AArguments[0];
        FOnTitleChange(Self, A0);
      end;
    200:
      if Assigned(FOnFrameBeforeNavigate) then
      begin
        var A0: WideString := AArguments[0];
        var A1: Integer := AArguments[1];
        var A2: WideString := AArguments[2];
        var A3: OleVariant := AArguments[3];
        var A4: WideString := AArguments[4];
        var A5: WordBool := AArguments[5];
        FOnFrameBeforeNavigate(Self, A0, A1, A2, A3, A4, A5);
        OleSetByRef(AArguments[3], A3);
        OleSetByRef(AArguments[5], A5);
      end;
    201:
      if Assigned(FOnFrameNavigateComplete) then
      begin
        var A0: WideString := AArguments[0];
        FOnFrameNavigateComplete(Self, A0);
      end;
    204:
      if Assigned(FOnFrameNewWindow) then
      begin
        var A0: WideString := AArguments[0];
        var A1: Integer := AArguments[1];
        var A2: WideString := AArguments[2];
        var A3: OleVariant := AArguments[3];
        var A4: WideString := AArguments[4];
        var A5: WordBool := AArguments[5];
        FOnFrameNewWindow(Self, A0, A1, A2, A3, A4, A5);
        OleSetByRef(AArguments[3], A3);
        OleSetByRef(AArguments[5], A5);
      end;
    103:
      if Assigned(FOnQuit) then
      begin
        var A0: WordBool := AArguments[0];
        FOnQuit(Self, A0);
        OleSetByRef(AArguments[0], A0);
      end;
    109:
      if Assigned(FOnWindowMove) then
      begin
        FOnWindowMove(Self);
      end;
    110:
      if Assigned(FOnWindowResize) then
      begin
        FOnWindowResize(Self);
      end;
    111:
      if Assigned(FOnWindowActivate) then
      begin
        FOnWindowActivate(Self);
      end;
    112:
      if Assigned(FOnPropertyChange) then
      begin
        var A0: WideString := AArguments[0];
        FOnPropertyChange(Self, A0);
      end;
  end;
end;

constructor TWebBrowser.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ClassId := '{8856F961-340A-11D0-A96B-00C04FD705A2}';
end;

function TWebBrowser.GetDefaultInterface: IWebBrowser2;
begin
  Result := Unknown as IWebBrowser2;
end;

procedure TWebBrowser.DoEvent(ADispId: Integer; const AArguments: TArray<OleVariant>; var AResult: OleVariant);
begin
  inherited DoEvent(ADispId, AArguments, AResult);
  case ADispId of
    102:
      if Assigned(FOnStatusTextChange) then
      begin
        var A0: WideString := AArguments[0];
        FOnStatusTextChange(Self, A0);
      end;
    108:
      if Assigned(FOnProgressChange) then
      begin
        var A0: Integer := AArguments[0];
        var A1: Integer := AArguments[1];
        FOnProgressChange(Self, A0, A1);
      end;
    105:
      if Assigned(FOnCommandStateChange) then
      begin
        var A0: Integer := AArguments[0];
        var A1: WordBool := AArguments[1];
        FOnCommandStateChange(Self, A0, A1);
      end;
    106:
      if Assigned(FOnDownloadBegin) then
      begin
        FOnDownloadBegin(Self);
      end;
    104:
      if Assigned(FOnDownloadComplete) then
      begin
        FOnDownloadComplete(Self);
      end;
    113:
      if Assigned(FOnTitleChange) then
      begin
        var A0: WideString := AArguments[0];
        FOnTitleChange(Self, A0);
      end;
    112:
      if Assigned(FOnPropertyChange) then
      begin
        var A0: WideString := AArguments[0];
        FOnPropertyChange(Self, A0);
      end;
    250:
      if Assigned(FOnBeforeNavigate2) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: OleVariant := AArguments[1];
        var A2: OleVariant := AArguments[2];
        var A3: OleVariant := AArguments[3];
        var A4: OleVariant := AArguments[4];
        var A5: OleVariant := AArguments[5];
        var A6: WordBool := AArguments[6];
        FOnBeforeNavigate2(Self, A0, A1, A2, A3, A4, A5, A6);
        OleSetByRef(AArguments[1], A1);
        OleSetByRef(AArguments[2], A2);
        OleSetByRef(AArguments[3], A3);
        OleSetByRef(AArguments[4], A4);
        OleSetByRef(AArguments[5], A5);
        OleSetByRef(AArguments[6], A6);
      end;
    251:
      if Assigned(FOnNewWindow2) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: WordBool := AArguments[1];
        FOnNewWindow2(Self, A0, A1);
        OleSetByRef(AArguments[0], A0);
        OleSetByRef(AArguments[1], A1);
      end;
    252:
      if Assigned(FOnNavigateComplete2) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: OleVariant := AArguments[1];
        FOnNavigateComplete2(Self, A0, A1);
        OleSetByRef(AArguments[1], A1);
      end;
    259:
      if Assigned(FOnDocumentComplete) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: OleVariant := AArguments[1];
        FOnDocumentComplete(Self, A0, A1);
        OleSetByRef(AArguments[1], A1);
      end;
    253:
      if Assigned(FOnOnQuit) then
      begin
        FOnOnQuit(Self);
      end;
    254:
      if Assigned(FOnOnVisible) then
      begin
        var A0: WordBool := AArguments[0];
        FOnOnVisible(Self, A0);
      end;
    255:
      if Assigned(FOnOnToolBar) then
      begin
        var A0: WordBool := AArguments[0];
        FOnOnToolBar(Self, A0);
      end;
    256:
      if Assigned(FOnOnMenuBar) then
      begin
        var A0: WordBool := AArguments[0];
        FOnOnMenuBar(Self, A0);
      end;
    257:
      if Assigned(FOnOnStatusBar) then
      begin
        var A0: WordBool := AArguments[0];
        FOnOnStatusBar(Self, A0);
      end;
    258:
      if Assigned(FOnOnFullScreen) then
      begin
        var A0: WordBool := AArguments[0];
        FOnOnFullScreen(Self, A0);
      end;
    260:
      if Assigned(FOnOnTheaterMode) then
      begin
        var A0: WordBool := AArguments[0];
        FOnOnTheaterMode(Self, A0);
      end;
    262:
      if Assigned(FOnWindowSetResizable) then
      begin
        var A0: WordBool := AArguments[0];
        FOnWindowSetResizable(Self, A0);
      end;
    264:
      if Assigned(FOnWindowSetLeft) then
      begin
        var A0: Integer := AArguments[0];
        FOnWindowSetLeft(Self, A0);
      end;
    265:
      if Assigned(FOnWindowSetTop) then
      begin
        var A0: Integer := AArguments[0];
        FOnWindowSetTop(Self, A0);
      end;
    266:
      if Assigned(FOnWindowSetWidth) then
      begin
        var A0: Integer := AArguments[0];
        FOnWindowSetWidth(Self, A0);
      end;
    267:
      if Assigned(FOnWindowSetHeight) then
      begin
        var A0: Integer := AArguments[0];
        FOnWindowSetHeight(Self, A0);
      end;
    263:
      if Assigned(FOnWindowClosing) then
      begin
        var A0: WordBool := AArguments[0];
        var A1: WordBool := AArguments[1];
        FOnWindowClosing(Self, A0, A1);
        OleSetByRef(AArguments[1], A1);
      end;
    268:
      if Assigned(FOnClientToHostWindow) then
      begin
        var A0: Integer := AArguments[0];
        var A1: Integer := AArguments[1];
        FOnClientToHostWindow(Self, A0, A1);
        OleSetByRef(AArguments[0], A0);
        OleSetByRef(AArguments[1], A1);
      end;
    269:
      if Assigned(FOnSetSecureLockIcon) then
      begin
        var A0: Integer := AArguments[0];
        FOnSetSecureLockIcon(Self, A0);
      end;
    270:
      if Assigned(FOnFileDownload) then
      begin
        var A0: WordBool := AArguments[0];
        var A1: WordBool := AArguments[1];
        FOnFileDownload(Self, A0, A1);
        OleSetByRef(AArguments[1], A1);
      end;
    271:
      if Assigned(FOnNavigateError) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: OleVariant := AArguments[1];
        var A2: OleVariant := AArguments[2];
        var A3: OleVariant := AArguments[3];
        var A4: WordBool := AArguments[4];
        FOnNavigateError(Self, A0, A1, A2, A3, A4);
        OleSetByRef(AArguments[1], A1);
        OleSetByRef(AArguments[2], A2);
        OleSetByRef(AArguments[3], A3);
        OleSetByRef(AArguments[4], A4);
      end;
    225:
      if Assigned(FOnPrintTemplateInstantiation) then
      begin
        var A0: IDispatch := AArguments[0];
        FOnPrintTemplateInstantiation(Self, A0);
      end;
    226:
      if Assigned(FOnPrintTemplateTeardown) then
      begin
        var A0: IDispatch := AArguments[0];
        FOnPrintTemplateTeardown(Self, A0);
      end;
    227:
      if Assigned(FOnUpdatePageStatus) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: OleVariant := AArguments[1];
        var A2: OleVariant := AArguments[2];
        FOnUpdatePageStatus(Self, A0, A1, A2);
        OleSetByRef(AArguments[1], A1);
        OleSetByRef(AArguments[2], A2);
      end;
    272:
      if Assigned(FOnPrivacyImpactedStateChange) then
      begin
        var A0: WordBool := AArguments[0];
        FOnPrivacyImpactedStateChange(Self, A0);
      end;
    273:
      if Assigned(FOnNewWindow3) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: WordBool := AArguments[1];
        var A2: Cardinal := AArguments[2];
        var A3: WideString := AArguments[3];
        var A4: WideString := AArguments[4];
        FOnNewWindow3(Self, A0, A1, A2, A3, A4);
        OleSetByRef(AArguments[0], A0);
        OleSetByRef(AArguments[1], A1);
      end;
    282:
      if Assigned(FOnSetPhishingFilterStatus) then
      begin
        var A0: Integer := AArguments[0];
        FOnSetPhishingFilterStatus(Self, A0);
      end;
    283:
      if Assigned(FOnWindowStateChanged) then
      begin
        var A0: Cardinal := AArguments[0];
        var A1: Cardinal := AArguments[1];
        FOnWindowStateChanged(Self, A0, A1);
      end;
    284:
      if Assigned(FOnNewProcess) then
      begin
        var A0: Integer := AArguments[0];
        var A1: IDispatch := AArguments[1];
        var A2: WordBool := AArguments[2];
        FOnNewProcess(Self, A0, A1, A2);
        OleSetByRef(AArguments[2], A2);
      end;
    285:
      if Assigned(FOnThirdPartyUrlBlocked) then
      begin
        var A0: OleVariant := AArguments[0];
        var A1: Cardinal := AArguments[1];
        FOnThirdPartyUrlBlocked(Self, A0, A1);
        OleSetByRef(AArguments[0], A0);
      end;
    286:
      if Assigned(FOnRedirectXDomainBlocked) then
      begin
        var A0: IDispatch := AArguments[0];
        var A1: OleVariant := AArguments[1];
        var A2: OleVariant := AArguments[2];
        var A3: OleVariant := AArguments[3];
        var A4: OleVariant := AArguments[4];
        FOnRedirectXDomainBlocked(Self, A0, A1, A2, A3, A4);
        OleSetByRef(AArguments[1], A1);
        OleSetByRef(AArguments[2], A2);
        OleSetByRef(AArguments[3], A3);
        OleSetByRef(AArguments[4], A4);
      end;
    290:
      if Assigned(FOnBeforeScriptExecute) then
      begin
        var A0: IDispatch := AArguments[0];
        FOnBeforeScriptExecute(Self, A0);
      end;
    288:
      if Assigned(FOnWebWorkerStarted) then
      begin
        var A0: Cardinal := AArguments[0];
        var A1: WideString := AArguments[1];
        FOnWebWorkerStarted(Self, A0, A1);
      end;
    289:
      if Assigned(FOnWebWorkerFinsihed) then
      begin
        var A0: Cardinal := AArguments[0];
        FOnWebWorkerFinsihed(Self, A0);
      end;
  end;
end;

procedure Register;
begin
  RegisterComponents('ActiveX', [TWebBrowser_V1, TWebBrowser]);
end;

initialization
  RegisterClass(TWebBrowser_V1);
  RegisterClass(TWebBrowser);

end.
