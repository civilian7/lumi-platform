/* WebViewLib.h - sc_webview.dll Public API */

#ifndef WEBVIEWLIB_H
#define WEBVIEWLIB_H

#include <windows.h>

#ifdef WEBVIEWLIB_EXPORTS
#define WVAPI __declspec(dllexport)
#else
#define WVAPI __declspec(dllimport)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* ========== Handle Types ========== */

typedef void* HWebView;

/* ========== Callback Types ========== */

/* Message callback: JS postMessage received */
typedef void (__stdcall *WebViewMessageCB)(
    HWebView       webview,
    const wchar_t *messageJson,
    void          *userData
);

/* Resource provider callback: 호스트가 https://local/{uri} 요청에 바이트를 직접 제공.
   Return: 1 = 처리함(outData/outLen 유효, 즉시 응답), 0 = 미처리(아카이브/파일시스템 폴백).
   outData 는 콜백 반환 직후(동일 스레드) 네이티브가 즉시 복사하므로, 호출 동안만
   유효하면 됨(예: 호스트의 인스턴스 필드/리소스 LockResource 포인터). outMime 선택. */
typedef int (__stdcall *WebViewResourceProviderCB)(
    const wchar_t  *uri,
    void           *userData,
    const BYTE    **outData,
    int            *outLen,
    const wchar_t **outMime
);

/* Accelerator Key callback: key event filtering */
typedef int (__stdcall *WebViewAccelKeyCB)(
    HWebView webview,
    UINT     virtualKey,
    int      isCtrl,
    int      isShift,
    int      isAlt,
    void    *userData
);
/* Return: 1 = forward to host, 0 = WebView2 handles */

/* Ready callback: controller creation completed (for async Create) */
typedef void (__stdcall *WebViewReadyCB)(
    HWebView webview,
    void    *userData
);

/* Navigation starting callback. Set *cancel=1 to cancel navigation. */
typedef void (__stdcall *WebViewNavigationStartingCB)(
    HWebView       webview,
    const wchar_t *uri,
    int            isRedirected,
    int           *cancel,
    void          *userData
);

/* Navigation completed callback. */
typedef void (__stdcall *WebViewNavigationCompletedCB)(
    HWebView webview,
    int      isSuccess,
    int      httpStatusCode,
    void    *userData
);

/* Document title changed callback. */
typedef void (__stdcall *WebViewDocumentTitleChangedCB)(
    HWebView       webview,
    const wchar_t *title,
    void          *userData
);

/* New window requested callback. Set *handled=1 to prevent popup. */
typedef void (__stdcall *WebViewNewWindowRequestedCB)(
    HWebView       webview,
    const wchar_t *uri,
    int           *handled,
    void          *userData
);

/* Source changed callback. */
typedef void (__stdcall *WebViewSourceChangedCB)(
    HWebView webview,
    int      isNewDocument,
    void    *userData
);

/* Move-focus-requested callback.
 * Fired when the page hands focus back to the host: the user pressed Tab on the
 * last focusable element (reason=1 next) or Shift+Tab on the first (reason=2 previous).
 * Without this the host can move focus *into* the page but never gets it back. */
typedef void (__stdcall *WebViewMoveFocusRequestedCB)(
    HWebView webview,
    int      reason,   /* 1 = next, 2 = previous */
    void    *userData
);

/* Content loading callback (DOM loading started). */
typedef void (__stdcall *WebViewContentLoadingCB)(
    HWebView webview,
    void    *userData
);

/* History changed callback (back/forward state changed). */
typedef void (__stdcall *WebViewHistoryChangedCB)(
    HWebView webview,
    void    *userData
);

/* Window close requested callback (JS window.close()). */
typedef void (__stdcall *WebViewWindowCloseRequestedCB)(
    HWebView webview,
    void    *userData
);

/* Process failed callback. */
typedef void (__stdcall *WebViewProcessFailedCB)(
    HWebView webview,
    int      failureKind,
    void    *userData
);

/* Download starting callback. Set *cancel=1 to cancel download. */
typedef void (__stdcall *WebViewDownloadStartingCB)(
    HWebView       webview,
    const wchar_t *uri,
    const wchar_t *resultFilePath,
    int           *cancel,
    void          *userData
);

typedef void (__stdcall *WebViewStatusBarTextChangedCB)(
    HWebView       webview,
    const wchar_t *text,
    void          *userData
);

/* downloadState: 0=InProgress, 1=Interrupted, 2=Completed */
typedef void (__stdcall *WebViewDownloadCompletedCB)(
    HWebView       webview,
    const wchar_t *uri,
    const wchar_t *resultFilePath,
    int            downloadState,
    void          *userData
);

/* 페이지가 권한(카메라·마이크·위치·클립보드 읽기 …)을 요청했다.
   kind 는 COREWEBVIEW2_PERMISSION_KIND 그대로다.
   *state 는 들어올 때 <b>네이티브의 기본 판정</b>이 담겨 있다 —
   0 = DEFAULT(브라우저가 사용자에게 묻는다) · 1 = ALLOW · 2 = DENY.
   건드리지 않으면 그 판정대로 간다. 기본 판정은 「우리 페이지면 허용, 아니면 묻기」다
   (우리 페이지 = scres: · file: · about: · data: · 루프백 · *.localhost · AddVirtualHost 로 건 호스트).
   주의: WebView2 이벤트 스택 위에서 <b>동기로</b> 불린다 — 판정만 하고 나간다.
   모달 창을 띄우지 않는다(묻는 일은 state=0 으로 브라우저에 맡긴다). */
typedef void (__stdcall *WebViewPermissionRequestedCB)(
    HWebView       webview,
    const wchar_t *uri,
    int            kind,
    int            isUserInitiated,
    int           *state,
    void          *userData
);

/* JS 의 alert·confirm·prompt·beforeunload 가 떴다.
   kind: 0=alert, 1=confirm, 2=prompt, 3=beforeunload (COREWEBVIEW2_SCRIPT_DIALOG_KIND).
   Return: 1 = 확인(accept), 0 = 취소.
   prompt 에서 확인이면 resultBuf 에 입력값을 널 종료로 쓴다(resultBufLen 은 널 포함 글자 수).
   주의: <b>WebView2 이벤트 스택 밖에서</b> 불린다 — 네이티브가 deferral 을 잡고 메시지로 미룬 뒤
   부른다. 그래서 여기서 <b>모달 대화상자를 띄워도 된다</b>. 그동안 페이지 스크립트는 멈춰 있다.
   주의: 콜백이 없으면 지금까지처럼 조용히 취소된다(alert 는 그냥 지나가고 confirm 은 false). */
typedef int (__stdcall *WebViewScriptDialogCB)(
    HWebView       webview,
    int            kind,
    const wchar_t *uri,
    const wchar_t *message,
    const wchar_t *defaultText,
    wchar_t       *resultBuf,
    int            resultBufLen,
    void          *userData
);

/* 컨텍스트 메뉴 항목 하나 — WebView2 가 기본 메뉴에 넣으려던 것. 최상위 항목만 온다
   (하위 메뉴는 kind=4 로 오고 children 은 싣지 않는다). */
typedef struct WebViewContextMenuItem {
    int            commandId;   /* 고르면 이 값을 돌려준다 */
    int            kind;        /* 0=command 1=checkbox 2=radio 3=separator 4=submenu */
    int            isEnabled;
    int            isChecked;
    const wchar_t *name;        /* 로캘과 무관한 식별자 — "copy"·"paste"·"selectAll" … */
    const wchar_t *label;       /* 화면 글자. 가속키 자리에 '&' 가 있다 */
    const wchar_t *shortcut;    /* "Ctrl+C" 처럼 표시용 */
} WebViewContextMenuItem;

/* 컨텍스트 메뉴 요청 한 건. 주의: structSize 를 먼저 본다 — 이 구조체는 뒤로 늘어난다. */
typedef struct WebViewContextMenuInfo {
    int            structSize;
    int            x;           /* 웹뷰 왼쪽 위 기준 좌표(WebView2 의 Location) */
    int            y;
    int            targetKind;  /* 0=page 1=image 2=selectedText 3=audio 4=video */
    int            isEditable;
    const wchar_t *pageUri;
    const wchar_t *linkUri;     /* 링크 위가 아니면 빈 문자열 */
    const wchar_t *sourceUri;   /* 그림·미디어 위가 아니면 빈 문자열 */
    const wchar_t *selectionText;
    int            itemCount;
    const WebViewContextMenuItem *items;
} WebViewContextMenuInfo;

#define WEBVIEW_MENU_NONE    (-1)   /* 아무것도 하지 않는다(호스트가 처리했거나 닫았다) */
#define WEBVIEW_MENU_DEFAULT (-2)   /* WebView2 의 기본 메뉴를 띄운다 — 기본 메뉴가 켜져 있을 때만 */

/* 오른쪽 클릭 등으로 컨텍스트 메뉴가 요청됐다.
   Return: 고른 항목의 commandId, 또는 WEBVIEW_MENU_NONE / WEBVIEW_MENU_DEFAULT.
   주의: WebView2 이벤트 스택 <b>밖에서</b> 불린다(ScriptDialog 와 같다) — 모달 팝업을 띄워도 된다.
   info 와 그 안의 문자열은 <b>콜백이 도는 동안만</b> 유효하다.
   주의: 콜백을 걸면 WebView2 의 기본 메뉴 설정(AreDefaultContextMenusEnabled)이 켜진다 —
   꺼져 있으면 이 이벤트 자체가 오지 않기 때문이다. 기본 메뉴는 여전히 뜨지 않는다
   (호스트가 WEBVIEW_MENU_DEFAULT 를 돌려주고, SetSetting("contextMenus",1) 로 켜 둔 때만 뜬다).
   주의: 페이지가 contextmenu 에서 preventDefault 하면 이 콜백은 오지 않는다. */
typedef int (__stdcall *WebViewContextMenuCB)(
    HWebView                      webview,
    const WebViewContextMenuInfo *info,
    void                         *userData
);

/* ========== Pre-initialization ========== */

/* 교차 출처 제한(web security)을 켤지. 기본은 <b>끔</b>(0) — 이 DLL 의 옛 동작 그대로다.
   주의: <b>첫 환경을 만들기 전에만</b> 먹는다(WebView_PreInitialize·WebView_Create 보다 먼저).
   브라우저 인자는 환경마다 한 번 정해지고 프로세스가 끝날 때까지 바뀌지 않는다.
   Return: 1 = 반영됨, 0 = 이미 늦었다(환경이 만들어졌거나 만드는 중).
   주의: 끈 상태의 뜻: 이 DLL 로 띄운 <b>모든</b> 페이지가 CORS·동일 출처 정책 없이 돈다.
   외부 사이트를 띄우는 앱은 1 을 준다. */
WVAPI int __stdcall WebView_SetWebSecurityEnabled(int enabled);

WVAPI void __stdcall WebView_PreInitialize(
    const wchar_t *userDataFolder
);

/* 컨트롤러를 미리 만들어 둔다(count 개, 상한 4). 0 이면 비운다.
   주의: 환경 예열(WebView_PreInitialize)이 덮는 것은 ~550ms 의 환경 생성뿐이고, 컨트롤러
   생성 100~150ms 는 그대로 남는다. 그 100~150ms 를 사용자가 기다리지 않는 시점으로
   옮기는 것이 이쪽이다(근거·실측은 WebViewContext.h). */
WVAPI void __stdcall WebView_Prewarm(
    int count,
    const wchar_t *userDataFolder
);

/* ========== Lifecycle ========== */

/* 주의: 판 번호 200(2026-10-08): 생성 셋이 <b>배경색</b>을 인자로 받고, 전역 배경색(WebView_SetDefaultBgColor)은
   없앴다. 시그니처가 바뀌었으므로 호스트는 WebView_GetVersion 이 200 인지 먼저 확인해야 한다 — 이름이 같고
   인자가 다른 DLL 이 섞이면 스택이 조용히 틀어진다. */

/* 숨겨서 낳는다 — 호스트가 WebView_SetVisible(…, 1) 을 부를 때까지 보이지 않는다. */
#define WEBVIEW_CREATE_START_HIDDEN 0x1

/* bgArgb: 기본 배경색(0xAARRGGBB). 첫 칠 전과 페이지가 투명한 자리에 보인다. */
WVAPI HWebView __stdcall WebView_Create(
    HWND           parentHwnd,
    int            x,
    int            y,
    int            w,
    int            h,
    const wchar_t *url,
    const wchar_t *userDataFolder,
    DWORD          timeoutMs,
    int            bgArgb
);

/* WebView_Create 와 같되 <b>교차 출처 제한을 켠 별도 환경</b>에서 만든다 — 외부 사이트를 띄울 때.
 *
 *   주의: 공용 환경은 기본이 --disable-web-security 라(WebView_SetWebSecurityEnabled), 거기 띄운 외부
 *   페이지는 교차 출처 요청으로 localhost·사내망 응답을 읽을 수 있다. 이 환경은 그 인자를 빼고
 *   만든다. 공용 환경의 설정과 상관없이 늘 켜져 있다.
 *   주의: userDataFolder 는 <b>필수</b>이고 공용 환경의 폴더와 <b>달라야</b> 한다 — 같은 폴더의 환경끼리
 *   인자가 다르면 생성이 실패한다. 비었거나 같으면 nullptr. 환경은 폴더마다 하나를 만들어 재사용한다.
 *   주의: 예열 풀(WebView_Prewarm)은 쓰지 않는다. */
WVAPI HWebView __stdcall WebView_CreateIsolated(
    HWND           parentHwnd,
    int            x,
    int            y,
    int            w,
    int            h,
    const wchar_t *url,
    const wchar_t *userDataFolder,
    DWORD          timeoutMs,
    int            bgArgb
);

/* 주의: <b>돌아온 핸들에 곧바로 설정·콜백을 걸어도 된다</b>(2026-09-20~).
 *
 *   컨트롤러는 아직 없지만 라이브러리가 부탁을 <b>기억해 두었다가</b> 만들어지는 자리에서,
 *   <b>첫 탐색보다 먼저</b> 한꺼번에 입힌다. 즉 호출 순서가 결과를 바꾸지 않는다.
 *
 *   주의: <b>그전에는 조용히 버려졌다</b> — 특히 WebView_SetDownloadStartingCallback 을 여기서
 *   걸면 <b>다운로드는 실제로 일어나는데(파일이 떨어진다) 콜백만 오지 않았다.</b> 오류도
 *   반환값도 로그도 없었다(실측 2026-09-20: 직후 0회 / 준비 뒤 1회).
 *
 *   <b>미리 불러도 되는 것</b>: 모든 WebView_Set*Callback · WebView_SetSetting ·
 *   WebView_AddVirtualHost · WebView_AddAllowedPath · WebView_EnableLocalFileAccess ·
 *   WebView_SetArchive(Memory) · WebView_SetResourceProvider · WebView_SetDocumentCreatedScript ·
 *   WebView_SetPreferredColorScheme · WebView_SetZoomFactor · WebView_SetVisible ·
 *   WebView_SetAllowExternalDrop · WebView_Resize · WebView_Reparent ·
 *   WebView_NavigateAsync / WebView_NavigateToString(마지막 부탁만 산다).
 *
 *   <b>준비된 뒤라야 하는 것</b>(지금 그 문서에 대한 <b>순간</b> 명령이라 미룰 수 없다):
 *   WebView_ExecuteScript(Sync) · WebView_PostWebMessage · WebView_SetFocus ·
 *   WebView_MoveFocus · WebView_GoBack/GoForward/Reload/Stop · WebView_Navigate(동기) ·
 *   WebView_Print* · WebView_GetSource.
 *   주의: 이것들은 <b>조용히 넘어가지 않는다</b> — 반환값이 있으면 0/false 로 알리고,
 *   void 인 것은 OutputDebugStringW 로 한 줄 남긴다. 문서마다 걸어야 할 스크립트라면
 *   WebView_SetDocumentCreatedScript 가 그 자리다.
 *
 *   배경색(0xAARRGGBB)을 생성과 함께 받는다. 컨트롤러는 언제나 보관 창에서 낳아 색·보임을 정한 <b>뒤에</b>
 *   호스트 창으로 옮긴다 — 호스트 창에 기본색 프레임이 생기지 않는다.
 *   flags: WEBVIEW_CREATE_START_HIDDEN 이면 숨긴 채 붙는다. */
WVAPI HWebView __stdcall WebView_CreateAsync(
    HWND           parentHwnd,
    int            x,
    int            y,
    int            w,
    int            h,
    const wchar_t *userDataFolder,
    int            bgArgb,
    int            flags,
    WebViewReadyCB readyCb,
    void          *userData
);

WVAPI void __stdcall WebView_Destroy(HWebView webview);

/* Fast-shutdown mode. 앱 종료 직전에 호출하면 이후 WebView_Destroy 호출이
   controller->Close() 동기 대기를 건너뛴다. 브라우저 자식 프로세스는
   호스트 exe 종료 시 자동 정리된다. */
WVAPI void __stdcall WebView_BeginShutdown(void);

WVAPI int __stdcall WebView_IsReady(HWebView webview);

/* ========== Window Management ========== */

WVAPI void __stdcall WebView_Resize(
    HWebView webview,
    int      x,
    int      y,
    int      w,
    int      h
);

/* 옮기기 전의 보임 상태를 되살린다 — 숨겨서 낳은 웹뷰는 숨긴 채 옮겨진다. */
WVAPI void __stdcall WebView_Reparent(
    HWebView webview,
    HWND     newParentHwnd
);

/* 호스트 창이 곧 사라진다 — 컨트롤러를 보관 창에 맡긴다. 되붙일 때는 WebView_Reparent.
   보임 상태는 그대로 둔다. */
WVAPI void __stdcall WebView_Park(HWebView webview);

WVAPI void __stdcall WebView_SetFocus(HWebView webview);

/* Move focus into the page with a direction.
 * reason: 0 = programmatic, 1 = next (Tab), 2 = previous (Shift+Tab).
 * Entering with 2 lands on the page's LAST focusable element, which is what
 * Shift+Tab from the control after the browser must do. */
WVAPI void __stdcall WebView_MoveFocus(HWebView webview, int reason);

WVAPI void __stdcall WebView_SetVisible(
    HWebView webview,
    int      visible
);

/* ========== Navigation ========== */

WVAPI int __stdcall WebView_Navigate(
    HWebView       webview,
    const wchar_t *url
);

WVAPI void __stdcall WebView_NavigateAsync(
    HWebView       webview,
    const wchar_t *url
);

WVAPI void __stdcall WebView_NavigateToString(
    HWebView       webview,
    const wchar_t *htmlContent
);

/* ========== Navigation history / zoom ========== */

WVAPI void   __stdcall WebView_GoBack(HWebView webview);
WVAPI void   __stdcall WebView_GoForward(HWebView webview);
WVAPI void   __stdcall WebView_Reload(HWebView webview);
WVAPI void   __stdcall WebView_Stop(HWebView webview);
WVAPI int    __stdcall WebView_CanGoBack(HWebView webview);
WVAPI int    __stdcall WebView_CanGoForward(HWebView webview);
WVAPI int    __stdcall WebView_GetSource(HWebView webview, wchar_t *buf, int bufLen);
WVAPI void   __stdcall WebView_SetZoomFactor(HWebView webview, double zoom);
WVAPI double __stdcall WebView_GetZoomFactor(HWebView webview);
/* 외부(탐색기·다른 앱)에서 끌어온 것을 WebView2 가 받을지. 0 이면 사양해서
   호스트 창의 드롭 대상으로 넘긴다 — 호스트가 파일 경로를 그대로 받고 싶을 때 쓴다.
   런타임이 오래돼 ICoreWebView2Controller4 가 없으면 조용히 무시된다. */
WVAPI void   __stdcall WebView_SetAllowExternalDrop(HWebView webview, int allow);

/* ========== Script Execution ========== */

/* 모든 문서가 만들어질 때 <b>페이지 스크립트보다 먼저</b> 돌 스크립트를 정한다(한 벌. 다시 부르면 바꾼다).
   NULL·빈 문자열이면 뗀다. 웹뷰가 생기기 전에 불러도 되고, 생길 때 건다.
   주의: <b>첫 칠 전에 테마를 심는 자리</b>다 — ready 뒤에 메시지로 보내면 그 사이 한두 프레임은
   페이지 기본색으로 그려진다(흰 판·검은 판 번쩍임의 뿌리).
   주의: 이미 떠 있는 문서에는 먹지 않는다 — 다음 탐색부터다. 지금 문서는 ExecuteScript 로 따로 민다.
   주의: 문서가 막 생긴 때라 document.documentElement 가 아직 없을 수 있다. */
WVAPI void __stdcall WebView_SetDocumentCreatedScript(
    HWebView       webview,
    const wchar_t *script
);

/* 페이지가 보는 prefers-color-scheme 과 크로미움 기본 UI(스크롤바·폼 컨트롤)의 밝음/어두움.
   0 = AUTO(OS 를 따른다) · 1 = LIGHT · 2 = DARK.
   주의: <b>프로필 단위</b>다 — 같은 프로필을 쓰는 웹뷰 모두에 먹는다. 앱 테마는 앱 전체의 것이라
   문제가 되지 않는다. 런타임이 낡아(ICoreWebView2_13 없음) 못 하면 조용히 넘어간다. */
WVAPI void __stdcall WebView_SetPreferredColorScheme(
    HWebView webview,
    int      scheme
);

WVAPI void __stdcall WebView_ExecuteScript(
    HWebView       webview,
    const wchar_t *script
);

WVAPI int __stdcall WebView_ExecuteScriptSync(
    HWebView       webview,
    const wchar_t *script,
    wchar_t       *resultBuf,
    int            resultBufLen,
    DWORD          timeoutMs
);

/* ========== Messaging ========== */

WVAPI void __stdcall WebView_SetMessageCallback(
    HWebView         webview,
    WebViewMessageCB cb,
    void            *userData
);

WVAPI void __stdcall WebView_PostWebMessage(
    HWebView       webview,
    const wchar_t *json
);

/* ========== Virtual Host Mapping ========== */

WVAPI void __stdcall WebView_AddVirtualHost(
    HWebView       webview,
    const wchar_t *hostName,
    const wchar_t *folderPath
);

/* ========== Local File System Access ========== */

WVAPI void __stdcall WebView_AddAllowedPath(
    HWebView       webview,
    const wchar_t *path
);

WVAPI void __stdcall WebView_EnableLocalFileAccess(
    HWebView webview
);

WVAPI void __stdcall WebView_SetArchive(
    HWebView       webview,
    const wchar_t *archivePath,
    const wchar_t *password
);

/* In-memory zip — 버퍼는 내부 복사(무-디스크). data/len 의 zip 바이트. */
WVAPI void __stdcall WebView_SetArchiveMemory(
    HWebView       webview,
    const void    *data,
    int            len,
    const wchar_t *password
);

/* Resource provider — 호스트 콜백이 https://local/{uri} 바이트를 직접 제공. */
WVAPI void __stdcall WebView_SetResourceProvider(
    HWebView                  webview,
    WebViewResourceProviderCB cb,
    void                     *userData
);

/* ========== Accelerator Keys ========== */

WVAPI void __stdcall WebView_SetAcceleratorKeyCallback(
    HWebView          webview,
    WebViewAccelKeyCB  cb,
    void              *userData
);

/* ========== Event Callbacks ========== */

WVAPI void __stdcall WebView_SetNavigationStartingCallback(
    HWebView                      webview,
    WebViewNavigationStartingCB   cb,
    void                         *userData
);

WVAPI void __stdcall WebView_SetNavigationCompletedCallback(
    HWebView                       webview,
    WebViewNavigationCompletedCB   cb,
    void                          *userData
);

WVAPI void __stdcall WebView_SetDocumentTitleChangedCallback(
    HWebView                        webview,
    WebViewDocumentTitleChangedCB   cb,
    void                           *userData
);

WVAPI void __stdcall WebView_SetNewWindowRequestedCallback(
    HWebView                      webview,
    WebViewNewWindowRequestedCB   cb,
    void                         *userData
);

WVAPI void __stdcall WebView_SetMoveFocusRequestedCallback(
    HWebView webview, WebViewMoveFocusRequestedCB cb, void* userData);

WVAPI void __stdcall WebView_SetSourceChangedCallback(
    HWebView                 webview,
    WebViewSourceChangedCB   cb,
    void                    *userData
);

WVAPI void __stdcall WebView_SetContentLoadingCallback(
    HWebView                  webview,
    WebViewContentLoadingCB   cb,
    void                     *userData
);

WVAPI void __stdcall WebView_SetHistoryChangedCallback(
    HWebView                  webview,
    WebViewHistoryChangedCB   cb,
    void                     *userData
);

WVAPI void __stdcall WebView_SetWindowCloseRequestedCallback(
    HWebView                        webview,
    WebViewWindowCloseRequestedCB   cb,
    void                           *userData
);

WVAPI void __stdcall WebView_SetProcessFailedCallback(
    HWebView                  webview,
    WebViewProcessFailedCB    cb,
    void                     *userData
);

WVAPI void __stdcall WebView_SetDownloadStartingCallback(
    HWebView                    webview,
    WebViewDownloadStartingCB   cb,
    void                       *userData
);

WVAPI void __stdcall WebView_SetStatusBarTextChangedCallback(
    HWebView                       webview,
    WebViewStatusBarTextChangedCB  cb,
    void                          *userData
);

WVAPI void __stdcall WebView_SetDownloadCompletedCallback(
    HWebView                    webview,
    WebViewDownloadCompletedCB  cb,
    void                       *userData
);

WVAPI void __stdcall WebView_SetPermissionRequestedCallback(
    HWebView                      webview,
    WebViewPermissionRequestedCB  cb,
    void                         *userData
);

WVAPI void __stdcall WebView_SetScriptDialogCallback(
    HWebView               webview,
    WebViewScriptDialogCB  cb,
    void                  *userData
);

WVAPI void __stdcall WebView_SetContextMenuCallback(
    HWebView              webview,
    WebViewContextMenuCB  cb,
    void                 *userData
);

/* ========== Settings ========== */

WVAPI void __stdcall WebView_SetSetting(
    HWebView       webview,
    const wchar_t *settingName,
    int            value
);

/* ========== Print ========== */

/* 인쇄 설정 한 벌. 호스트가 채워서 넘긴다.

   주의: <b>structSize 를 반드시 채운다</b> — 이 구조체는 앞으로 늘어난다. 뒤에 붙은 필드는
   그만큼을 <u>보낸 쪽이 알고 있을 때만</u> 읽는다. 그래야 옛 exe 와 새 DLL 이 섞여도
   엉뚱한 메모리를 읽지 않는다(그 조합은 실제로 생긴다 — DLL 은 여러 앱이 공유한다).

   주의: 값이 0 이면 「정하지 않음」이고 WebView2 의 기본값을 쓴다. 길이는 <b>인치</b>다
   (WebView2 의 단위가 그렇다 — mm 로 바꾸는 것은 부르는 쪽의 몫). */
typedef struct WebViewPrintSettings {
    int    structSize;         /* sizeof(WebViewPrintSettings) */
    int    orientation;        /* 0=portrait, 1=landscape */
    double scaleFactor;        /* 1.0 = 100%. 0 이면 1.0 */
    double pageWidth;          /* inch. 0 이면 기본 */
    double pageHeight;         /* inch. 0 이면 기본 */
    double marginTop;          /* inch */
    double marginBottom;
    double marginLeft;
    double marginRight;
    int    printBackgrounds;   /* 0=off, 1=on. 주의: 코드 블록·표 바탕색이 나오려면 1 이어야 한다 */
    int    headerAndFooter;    /* 0=off, 1=on. 쪽번호·날짜는 이것으로만 찍힌다 */
    const wchar_t *headerTitle;/* 머리글 글자. NULL 이면 문서 제목 */
    const wchar_t *footerUri;  /* 바닥글 주소. NULL 이면 현재 URI */
    const wchar_t *printerName;/* WebView_Print 의 대화상자 없는 인쇄에서만. NULL 이면 기본 프린터 */
} WebViewPrintSettings;

/* PDF 굽기가 끝났다. 주의: <b>메인 스레드에서</b> 불린다(WebView2 콜백이 그렇다). */
typedef void (__stdcall *WebViewPrintCompletedCB)(int success, void *userData);

/* Print the current page to a PDF file.
   orientation: 0=portrait, 1=landscape
   scaleFactor: 1.0 = 100%
   headerFooter: 0=off, 1=on
   Returns 1 on success, 0 on failure. Synchronous (blocks up to 30s).

   주의: <b>새 코드는 WebView_PrintToPdfEx 를 쓴다.</b> 이것은 <b>최대 30초 창을 멈추고</b>,
   그 30초가 메시지 펌프를 도는 동안 사용자가 창을 닫으면 해제 중인 컨트롤을 건드릴 수 있다 —
   「닫히지 않는 앱」을 만드는 것과 같은 모양이다. 이 판은 <b>이미 쓰고 있는 앱을 위해</b>
   남긴다(내부에서 Ex 를 부르고 기다린다). */
WVAPI int __stdcall WebView_PrintToPdf(
    HWebView       webview,
    const wchar_t *filePath,
    int            orientation,
    double         scaleFactor,
    int            headerFooter
);

/* PDF 로 굽는다 — <b>기다리지 않는다</b>. 끝나면 cb 가 불린다(cb 가 NULL 이면 알리지 않는다).
   settings 가 NULL 이면 전부 기본값.
   Returns 1 = 보냈다, 0 = 보내지 못했다(준비 전이거나 런타임이 이 기능을 모른다).
   주의: <b>1 은 「보냈다」이지 「구웠다」가 아니다</b> — 결과는 cb 로만 온다. */
WVAPI int __stdcall WebView_PrintToPdfEx(
    HWebView                    webview,
    const wchar_t              *filePath,
    const WebViewPrintSettings *settings,
    WebViewPrintCompletedCB     cb,
    void                       *userData
);

/* 프린터로 인쇄한다.
   showDialog = 1 → 브라우저의 인쇄 미리보기를 띄운다(사용자가 프린터·쪽수를 고른다).
                   주의: 이때 settings 는 <b>쓰이지 않는다</b> — 대화상자가 자기 설정을 쓴다.
   showDialog = 0 → 대화상자 없이 settings 대로 곧바로 찍는다. 끝나면 cb.
   Returns 1 = 보냈다, 0 = 보내지 못했다.
   주의: <b>화면 그대로 찍힌다</b> — 종이와 PDF 와 화면이 같은 CSS 를 쓴다. */
WVAPI int __stdcall WebView_Print(
    HWebView                    webview,
    const WebViewPrintSettings *settings,
    int                         showDialog,
    WebViewPrintCompletedCB     cb,
    void                       *userData
);

/* ========== Utility ========== */

WVAPI int __stdcall WebView_GetVersion(void);

WVAPI int __stdcall WebView_IsRuntimeInstalled(void);

/* ========== 확장 API (API 수준 1) ==========
 *
 * 요청 가로채기 · 요청 탐색 · 쿠키와 탐색 데이터 · 래스터 배율 · 일시 중단 · 응답 관찰.
 *
 * 주의: WebView_GetVersion(ABI 판 200)은 그대로다 — 이 묶음은 뒤에 <b>덧붙인</b> export 라 옛 호스트와
 * 섞여도 아무것도 틀어지지 않는다. 새 호스트는 WebView_GetApiLevel 이 있는지(GetProcAddress)와
 * 값이 1 이상인지로 이 묶음을 쓸 수 있는지 가른다. 판 번호를 올리면 판 200 과 「같은지」를 보는
 * 옛 호스트가 웹뷰를 아예 만들지 않는다.
 *
 * 반환 코드는 아래 WEBVIEW_* 하나다. 1 이 성공인 것은 기존 export 와 같다.
 * 주의: 런타임이 낡아 해당 인터페이스가 없으면 WEBVIEW_NOT_SUPPORTED 를 돌려준다 —
 * 모든 새 인터페이스를 QueryInterface 로 확인한 뒤에만 부른다. */

#define WEBVIEW_OK              1
#define WEBVIEW_FAILED          0     /* WebView2 가 실패 HRESULT 를 돌려줬다 */
#define WEBVIEW_NOT_READY      (-1)   /* 컨트롤러가 아직 없다(순간 명령이라 미루지 않는다) */
#define WEBVIEW_NOT_SUPPORTED  (-2)   /* 설치된 런타임에 그 인터페이스가 없다 */
#define WEBVIEW_INVALID_ARG    (-3)

/* 이 DLL 이 아는 확장 API 수준. 1 = 이 절의 export 전부. */
WVAPI int __stdcall WebView_GetApiLevel(void);

/* 비동기 명령의 끝을 알린다. result 의 뜻은 명령마다 다르다(각 export 설명).
   주의: 메인 스레드에서 불린다. 웹뷰가 그 사이 해제됐으면 result = WEBVIEW_NOT_READY 로 <b>한 번은</b>
   불린다 — 호스트가 userData 로 넘긴 힙 객체를 놓을 자리가 늘 있게 하기 위해서다. 다만 WebView2 가
   완료를 끝내 알리지 않으면(브라우저 프로세스가 죽는 등) 불리지 않는다. */
typedef void (__stdcall *WebViewResultCB)(
    HWebView webview,
    int      result,
    void    *userData
);

/* ---------- 요청 가로채기 (WebResourceRequested) ---------- */

/* 가로챈 요청 한 건의 손잡이 — 콜백이 도는 동안만 유효하다. */
typedef void* HWebRequest;

/* 주의: structSize 를 먼저 본다 — 이 구조체는 뒤로 늘어난다. 문자열은 콜백 동안만 유효하다. */
typedef struct WebViewWebRequestInfo {
    int            structSize;
    HWebRequest    request;          /* WebView_Request* 에 넘긴다 */
    const wchar_t *uri;
    const wchar_t *method;
    const wchar_t *headers;          /* "Name: value" 줄을 \r\n 으로 이은 것 */
    int            resourceContext;  /* COREWEBVIEW2_WEB_RESOURCE_CONTEXT */
} WebViewWebRequestInfo;

/* 호스트 필터에 걸린 요청 — 걸린 것만 온다.
   Return: 1 = 호스트가 처리했다(DLL 의 내장 서빙 scres:// 를 건너뛴다), 0 = 넘긴다.
   주의: WebView2 이벤트 스택 위에서 <b>동기로</b> 불린다 — 머리말을 고치거나 응답을 정하고 바로 나간다.
   모달 창을 띄우거나 메시지를 펌핑하지 않는다. */
typedef int (__stdcall *WebViewWebResourceRequestedCB)(
    HWebView                     webview,
    const WebViewWebRequestInfo *info,
    void                        *userData
);

/* 가로챌 요청의 필터를 더한다. uriPattern 은 WebView2 의 와일드카드(* 와 ?), resourceContext 는
   COREWEBVIEW2_WEB_RESOURCE_CONTEXT(0 = 전부). 준비 전에 불러도 된다 — 생기는 자리에서 건다.
   주의: 필터에 걸린 요청만 호스트로 건너간다. 걸리지 않은 요청에는 비용이 없다. */
WVAPI int __stdcall WebView_AddRequestFilter(
    HWebView       webview,
    const wchar_t *uriPattern,
    int            resourceContext
);

/* 더한 필터를 뗀다(같은 문자열·같은 문맥). 없으면 WEBVIEW_INVALID_ARG. */
WVAPI int __stdcall WebView_RemoveRequestFilter(
    HWebView       webview,
    const wchar_t *uriPattern,
    int            resourceContext
);

WVAPI void __stdcall WebView_SetWebResourceRequestedCallback(
    HWebView                       webview,
    WebViewWebResourceRequestedCB  cb,
    void                          *userData
);

/* 가로챈 요청의 머리말을 넣거나 바꾼다 — 허용한 출처에만 Authorization 을 싣는 자리다. */
WVAPI int __stdcall WebView_RequestSetHeader(
    HWebRequest    request,
    const wchar_t *name,
    const wchar_t *value
);

WVAPI int __stdcall WebView_RequestRemoveHeader(
    HWebRequest    request,
    const wchar_t *name
);

/* 가로챈 요청에 호스트가 응답을 준다(네트워크로 나가지 않는다). headers 는 "Name: value" 줄을
   \r\n 으로 이은 것. body 는 그대로 복사한다. */
WVAPI int __stdcall WebView_RequestSetResponse(
    HWebRequest    request,
    int            statusCode,
    const wchar_t *reasonPhrase,
    const wchar_t *headers,
    const void    *body,
    int            bodyLen
);

/* ---------- 응답 관찰 (WebResourceResponseReceived) ---------- */

/* 응답 한 건의 상태 코드 — 401 로 세션이 끝난 것을 알아채는 자리다. */
typedef void (__stdcall *WebViewWebResourceResponseCB)(
    HWebView       webview,
    const wchar_t *uri,
    int            statusCode,
    void          *userData
);

/* minStatusCode 이상인 응답만 호스트로 건너간다(예: 400). cb 가 NULL 이면 이벤트를 뗀다.
   주의: 이 이벤트는 모든 응답에 온다 — 콜백이 없을 때는 아예 등록하지 않는다.
   ICoreWebView2_2 가 없으면 WEBVIEW_NOT_SUPPORTED. 준비 전에 부르면 생기는 자리에서 건다. */
WVAPI int __stdcall WebView_SetWebResourceResponseReceivedCallback(
    HWebView                      webview,
    int                           minStatusCode,
    WebViewWebResourceResponseCB  cb,
    void                         *userData
);

/* ---------- 요청 탐색 ---------- */

/* 메서드·머리말·본문을 정해 탐색한다(ICoreWebView2Environment2 + ICoreWebView2_2).
   headers 는 "Name: value" 줄을 \r\n 으로 이은 것, body 는 바이트 그대로(NULL·0 이면 없음). */
WVAPI int __stdcall WebView_NavigateWithRequest(
    HWebView       webview,
    const wchar_t *uri,
    const wchar_t *method,
    const wchar_t *headers,
    const void    *body,
    int            bodyLen
);

/* ---------- 쿠키 · 탐색 데이터 ---------- */

/* 쿠키 하나를 넣거나 바꾼다. expiresUnix 는 1970 기준 초, 0 이하이면 세션 쿠키. */
WVAPI int __stdcall WebView_AddCookie(
    HWebView       webview,
    const wchar_t *name,
    const wchar_t *value,
    const wchar_t *domain,
    const wchar_t *path,
    int            isHttpOnly,
    int            isSecure,
    double         expiresUnix
);

/* 이름·도메인·경로가 맞는 쿠키를 지운다(name 필수). */
WVAPI int __stdcall WebView_DeleteCookies(
    HWebView       webview,
    const wchar_t *name,
    const wchar_t *domain,
    const wchar_t *path
);

/* 이 프로필의 쿠키를 모두 지운다. */
WVAPI int __stdcall WebView_DeleteAllCookies(HWebView webview);

/* uri 로 보낼 쿠키를 모두 지운다 — 이름을 몰라도 한 출처를 비운다. 끝나면 cb(result = 지운 개수,
   실패면 음수). Return 은 「보냈다」만 뜻한다. */
WVAPI int __stdcall WebView_DeleteCookiesForUri(
    HWebView        webview,
    const wchar_t  *uri,
    WebViewResultCB cb,
    void           *userData
);

/* uri 로 보낼 쿠키를 "a=1; b=2" 꼴로 받는다(HttpOnly 포함). result 는 개수, 실패면 음수. */
typedef void (__stdcall *WebViewCookiesCB)(
    HWebView       webview,
    int            result,
    const wchar_t *cookies,
    void          *userData
);

WVAPI int __stdcall WebView_GetCookies(
    HWebView         webview,
    const wchar_t   *uri,
    WebViewCookiesCB cb,
    void            *userData
);

/* 탐색 데이터를 지운다(ICoreWebView2_13 프로필 + ICoreWebView2Profile2).
   kinds 는 COREWEBVIEW2_BROWSING_DATA_KINDS 비트 묶음, 0 이면 전부.
   endUnix > startUnix 이면 그 시간 범위(1970 기준 초)만 지운다.
   끝나면 cb(result = WEBVIEW_OK 또는 WEBVIEW_FAILED).
   주의: <b>프로필 단위</b>다 — 같은 프로필을 쓰는 웹뷰 모두의 데이터가 지워진다. */
WVAPI int __stdcall WebView_ClearBrowsingData(
    HWebView        webview,
    int             kinds,
    double          startUnix,
    double          endUnix,
    WebViewResultCB cb,
    void           *userData
);

/* ---------- 래스터 배율 (ICoreWebView2Controller3) ---------- */

WVAPI int __stdcall WebView_GetRasterizationScale(HWebView webview, double *scale);
WVAPI int __stdcall WebView_SetRasterizationScale(HWebView webview, double scale);
WVAPI int __stdcall WebView_SetShouldDetectMonitorScaleChanges(HWebView webview, int detect);

/* 지금 부모 창의 DPI 로 래스터 배율을 맞추고 부모 위치 변화를 알린다.
   주의: 부모를 DPI 가 다른 창으로 옮긴 뒤(Reparent) 부른다 — 컨트롤러는 모니터 배율만 따라가므로
   같은 모니터 안에서 DPI 가 다른 창으로 가면 옛 배율로 그린다. 배율이 같으면 아무것도 바꾸지 않는다. */
WVAPI int __stdcall WebView_SyncRasterizationScale(HWebView webview);

/* ---------- 일시 중단 · 메모리 (ICoreWebView2_3 · ICoreWebView2_19) ---------- */

/* 렌더러를 잠재운다. 끝나면 cb(result = 1 잠들었다, 0 못 잠들었다).
   주의: WebView2 는 <b>숨긴 웹뷰만</b> 잠재운다 — 그래서 보이는 컨트롤러는 여기서 숨기고 잠재운다.
   WebView_Resume 이 그 숨김을 되돌린다. 화면에 보이는 웹뷰에 부르면 그 자리가 비어 보인다. */
WVAPI int __stdcall WebView_TrySuspend(
    HWebView        webview,
    WebViewResultCB cb,
    void           *userData
);

WVAPI int __stdcall WebView_Resume(HWebView webview);

/* 0 = NORMAL, 1 = LOW. ICoreWebView2_19 가 없으면 WEBVIEW_NOT_SUPPORTED. */
WVAPI int __stdcall WebView_SetMemoryUsageTargetLevel(HWebView webview, int level);

#ifdef __cplusplus
}
#endif

#endif /* WEBVIEWLIB_H */
