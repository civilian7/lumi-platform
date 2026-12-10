/*
 * WebViewContext.h - WebView2 instance state (internal)
 */

#ifndef WEBVIEWCONTEXT_H
#define WEBVIEWCONTEXT_H

#include <windows.h>
#include <atomic>
#include <string>
#include <vector>
#include <utility>
#include <memory>
#include <wrl.h>
#include "WebView2.h"
#include "WebView2EnvironmentOptions.h"
#include "WebViewLib.h"
#include "BundleArchive.h"

using Microsoft::WRL::Callback;
using Microsoft::WRL::ComPtr;

/* 주의: 번들/리소스(zip·호스트 콜백)를 서빙하는 주소.
 *
 * 주의: <b>스킴이 `https` 가 아닌 것이 성능의 핵심이다 — 되돌리지 말 것.</b>
 * WebView2 는 가로채기(WebResourceRequested)를 걸어 두어도 그 앞에서 <b>호스트 이름 해석을
 * 먼저 기다린다</b>. `local` 같은 단일 라벨은 LLMNR/NetBIOS, `*.local` 은 mDNS 로 가는데
 * 둘 다 응답이 없어 <b>2초 타임아웃</b>을 다 채운다. 그 결과는 가로채기에 쓰이지도 않으니
 * 2초가 통째로 버려진다 — 페이지는 멀쩡히 뜨기 때문에 오래도록 「웹뷰는 원래 2초 걸린다」로
 * 통했다.
 *
 * 실측(2026-09-11, 같은 페이지·같은 컨트롤. 스크립트 첫 줄이 도는 시각):
 *     file://                   92 ms
 *     https://local/          2016 ms   ← 단일 라벨(구형 주소)
 *     https://mdedit.local/   2021 ms   ← mDNS
 *     https://mdedit/         2020 ms
 *     https://x.invalid/        96 ms
 *     https://x.localhost/      96 ms
 *
 * 주의: <b>가상 호스트 매핑(SetVirtualHostNameToFolderMapping)에는 `.localhost` 를 쓴다</b>
 * (RFC 6761 — 질의 없이 루프백으로 끝난다. `.invalid` 도 빠르지만 DNS 질의는 나가서
 * 망분리에서 되레 타임아웃을 물 수 있다).
 *
 * 주의: <b>zip/콜백 서빙(WebResourceRequested)은 사용자 정의 스킴으로 간다</b> —
 * MakeEnvOptions() 가 환경에 등록한다. 스킴에는 호스트 해석이 아예 없으므로 위의 함정을
 * 원천적으로 비껴간다. 실측(같은 zip, 같은 컨트롤. 페이지의 ready 시각):
 *     https://local/z/index.html   2119 ms
 *     scres://local/z/index.html    199 ms
 *
 * 주의: <b>가상 호스트 매핑 쪽을 스킴으로 옮기지는 않았다</b> — 매핑은 `.localhost` 로 이미
 * 빠르고, 스킴으로 옮기면 AddVirtualHost 의 공개 계약(호스트 이름을 받는다)이 바뀐다.
 *
 * 주의: LEGACY 는 바깥 소비자가 박아 둔 옛 주소다. 계속 받아 주지만 <b>2초를 문다</b>. */
#define SCRES_SCHEME            L"scres"
#define LOCAL_URL_PREFIX        L"scres://local/"
#define LOCAL_URL_PREFIX_LEGACY L"https://local/"

/* 교차 출처 제한을 켤지 — 첫 환경을 만들기 전에만 먹는다(false 면 이미 늦었다). */
bool SetWebSecurityEnabled(bool enabled);

/* Global pre-initialized environment */
void PreInitializeEnvironment(const wchar_t* userDataFolder);
ComPtr<ICoreWebView2Environment> GetCachedEnvironment();
std::wstring GetDllBasePath();

/* Pump message loop waiting for event */
bool PumpWaitForEvent(HANDLE hEvent, DWORD timeoutMs);

/* 주의: 예열 컨트롤러 풀 — 컨트롤러 생성이 기동의 절반을 넘는다.
 *
 * 실측(2026-09-11, 같은 PC. Create → 탐색 완료):
 *     about:blank 만              100~152 ms   ← 순수 컨트롤러 생성
 *     마크다운 편집기 전체        211~231 ms
 * 즉 <b>페이지를 아무리 줄여도 120ms 는 남는다</b>. 그 비용을 사용자가 기다리지 않는
 * 시점(앱 기동 직후·유휴)으로 옮기는 것이 이 풀이다.
 *
 * 미리 만든 컨트롤러를 화면 밖 파킹 창에 붙여 두었다가, Create 때 put_ParentWindow 로
 * 옮겨 붙인다. 하나 꺼내면 곧바로 다시 채운다.
 * 주의: <b>꺼낸 뒤의 마무리는 반드시 비동기</b>다 — 호출자는 준비 콜백이 나중에 오리라 보고
 *   코드를 짜므로, 그 자리에서 재진입하면 Create 가 끝나기 전에 ready 가 와 버린다.
 */
void WebViewPrewarm(int count, const wchar_t* userDataFolder);
void WebViewClearWarmPool();

/* 가로챈 요청 손잡이(HWebRequest)에 대한 일 — 호스트 콜백이 도는 동안만 부른다. */
int WebRequestSetHeader(HWebRequest request, const wchar_t* name, const wchar_t* value);
int WebRequestRemoveHeader(HWebRequest request, const wchar_t* name);
int WebRequestSetResponse(HWebRequest request, int statusCode, const wchar_t* reasonPhrase,
                          const wchar_t* headers, const void* body, int bodyLen);

class WebViewContext {
public:
    WebViewContext();
    ~WebViewContext();

    /* Synchronous creation: returns true on success */
    bool Create(HWND parentHwnd, int x, int y, int w, int h,
                const wchar_t* url, const wchar_t* userDataFolder, DWORD timeoutMs,
                COREWEBVIEW2_COLOR bgColor);

    /* 교차 출처 제한을 켠 격리 환경에서 동기 생성(WebView_CreateIsolated). 폴더 필수·공용 폴더면 거절. */
    bool CreateIsolated(HWND parentHwnd, int x, int y, int w, int h,
                        const wchar_t* url, const wchar_t* userDataFolder, DWORD timeoutMs,
                        COREWEBVIEW2_COLOR bgColor);

    /* Asynchronous creation: returns true if started, readyCb called on completion */
    bool CreateAsync(HWND parentHwnd, int x, int y, int w, int h,
                     const wchar_t* userDataFolder,
                     WebViewReadyCB readyCb, void* readyUserData,
                     COREWEBVIEW2_COLOR bgColor, bool startHidden);

    /* State */
    bool IsReady() const { return m_ready; }

    /* Window management */
    void Resize(int x, int y, int w, int h);
    void ApplyPendingResize();
    void Reparent(HWND newParentHwnd);
    /* 호스트 창이 곧 사라진다 — 컨트롤러를 보관 창에 맡긴다(WebView_Park). */
    void Park();
    void SetFocus();
    void MoveFocus(int reason);
    void SetVisible(int visible);

    /* Navigation */
    bool Navigate(const wchar_t* url);
    void NavigateAsync(const wchar_t* url);
    void NavigateToString(const wchar_t* htmlContent);

    /* Navigation history / zoom (TWebBrowser GoBack/GoForward/Refresh/Stop 대응) */
    void GoBack();
    void GoForward();
    void Reload();
    void Stop();
    bool CanGoBack();
    bool CanGoForward();
    int  GetSource(wchar_t* buf, int bufLen);
    void SetZoomFactor(double zoom);
    double GetZoomFactor();
    /* 외부(다른 앱·탐색기)에서 끌어온 것을 WebView2 가 받을지.
       FALSE 면 WebView2 가 사양해 호스트 창의 IDropTarget 으로 떨어진다 —
       호스트가 파일 경로를 그대로 받고 싶을 때 쓴다(웹 File 객체에는 경로가 없다). */
    void SetAllowExternalDrop(bool allow);

    /* Script execution */
    void ExecuteScript(const wchar_t* script);
    int ExecuteScriptSync(const wchar_t* script, wchar_t* resultBuf,
                          int resultBufLen, DWORD timeoutMs);

    /* Messaging */
    void SetMessageCallback(WebViewMessageCB cb, void* userData);
    void PostWebMessage(const wchar_t* json);

    /* Virtual host */
    void AddVirtualHost(const wchar_t* hostName, const wchar_t* folderPath);

    /* Local file access */
    void AddAllowedPath(const wchar_t* path);
    void EnableLocalFileAccess();

    /* a bundle (tar+zstd) served before the file system; the password is ignored (it was a zip's) */
    void SetArchive(const wchar_t* archivePath, const wchar_t* password);
    /* a bundle in memory: the buffer is copied */
    void SetArchiveMemory(const BYTE* data, int len, const wchar_t* password);

    /* Resource provider — Delphi 콜백이 바이트를 직접 제공(아카이브/파일시스템보다 우선) */
    void SetResourceProvider(WebViewResourceProviderCB cb, void* userData);

    /* Accelerator keys */
    void SetAcceleratorKeyCallback(WebViewAccelKeyCB cb, void* userData);

    /* Event callbacks */
    void SetNavigationStartingCallback(WebViewNavigationStartingCB cb, void* userData);
    void SetNavigationCompletedCallback(WebViewNavigationCompletedCB cb, void* userData);
    void SetDocumentTitleChangedCallback(WebViewDocumentTitleChangedCB cb, void* userData);
    void SetNewWindowRequestedCallback(WebViewNewWindowRequestedCB cb, void* userData);
    void SetSourceChangedCallback(WebViewSourceChangedCB cb, void* userData);
    void SetMoveFocusRequestedCallback(WebViewMoveFocusRequestedCB cb, void* userData);
    void SetContentLoadingCallback(WebViewContentLoadingCB cb, void* userData);
    void SetHistoryChangedCallback(WebViewHistoryChangedCB cb, void* userData);
    void SetWindowCloseRequestedCallback(WebViewWindowCloseRequestedCB cb, void* userData);
    void SetProcessFailedCallback(WebViewProcessFailedCB cb, void* userData);
    void SetDownloadStartingCallback(WebViewDownloadStartingCB cb, void* userData);
    void SetStatusBarTextChangedCallback(WebViewStatusBarTextChangedCB cb, void* userData);
    void SetDownloadCompletedCallback(WebViewDownloadCompletedCB cb, void* userData);
    void SetPermissionRequestedCallback(WebViewPermissionRequestedCB cb, void* userData);
    void SetScriptDialogCallback(WebViewScriptDialogCB cb, void* userData);
    void SetContextMenuCallback(WebViewContextMenuCB cb, void* userData);
    void SetDocumentCreatedScript(const wchar_t* script);
    void SetPreferredColorScheme(int scheme);

    /* 메시지 창이 미뤄 둔 대화상자·메뉴를 이제 실행한다(WebView2 이벤트 스택 밖). */
    void RunScriptDialog(ICoreWebView2ScriptDialogOpeningEventArgs* args);
    void RunContextMenu(ICoreWebView2ContextMenuRequestedEventArgs* args);

    /* Print */
    int PrintToPdf(const wchar_t* filePath, int orientation,
                   double scaleFactor, int headerFooter);
    int PrintToPdfEx(const wchar_t* filePath, const WebViewPrintSettings* settings,
                     WebViewPrintCompletedCB cb, void* userData);
    int Print(const WebViewPrintSettings* settings, int showDialog,
              WebViewPrintCompletedCB cb, void* userData);
    /* 설정 한 벌을 WebView2 객체로 옮긴다. 못 만들면 nullptr. */
    Microsoft::WRL::ComPtr<ICoreWebView2PrintSettings> MakePrintSettings(
        const WebViewPrintSettings* settings);

    /* Settings */
    void SetSetting(const wchar_t* settingName, int value);

    /* ---- 확장 API (WebViewLib.h 의 「확장 API」 절) ---- */
    int  AddRequestFilter(const wchar_t* pattern, int context);
    int  RemoveRequestFilter(const wchar_t* pattern, int context);
    void SetWebResourceRequestedCallback(WebViewWebResourceRequestedCB cb, void* userData);
    int  SetWebResourceResponseReceivedCallback(int minStatus, WebViewWebResourceResponseCB cb, void* userData);
    int  NavigateWithRequest(const wchar_t* uri, const wchar_t* method, const wchar_t* headers,
                             const void* body, int bodyLen);
    int  AddCookie(const wchar_t* name, const wchar_t* value, const wchar_t* domain,
                   const wchar_t* path, int isHttpOnly, int isSecure, double expiresUnix);
    int  DeleteCookies(const wchar_t* name, const wchar_t* domain, const wchar_t* path);
    int  DeleteAllCookies();
    int  DeleteCookiesForUri(const wchar_t* uri, WebViewResultCB cb, void* userData);
    int  GetCookies(const wchar_t* uri, WebViewCookiesCB cb, void* userData);
    int  ClearBrowsingData(int kinds, double startUnix, double endUnix,
                           WebViewResultCB cb, void* userData);
    int  GetRasterizationScale(double* scale);
    int  SetRasterizationScale(double scale);
    int  SetShouldDetectMonitorScaleChanges(int detect);
    int  SyncRasterizationScale();
    int  TrySuspend(WebViewResultCB cb, void* userData);
    int  Resume();
    int  SetMemoryUsageTargetLevel(int level);

    /* 예열 풀에서 꺼낸 컨트롤러를 이 컨텍스트가 받는다(파킹 창 WndProc 이 부른다). */
    void AdoptWarmController(ICoreWebView2Controller* controller);
    /* 이 컨텍스트의 생존 표식 — 비동기로 미룬 일이 해제 뒤 실행되는 것을 막는다. */
    std::shared_ptr<std::atomic<bool>> AliveToken() const { return m_alive; }

private:
    /* 주의: 이 컨텍스트가 아직 살아 있는가 — <b>메시지를 펌핑하는 동안 죽을 수 있다</b>.
     *
     *   PumpWaitForEvent 는 중첩 메시지 루프라, 그 안에서 호스트가 탭을 닫으면
     *   WebView_Destroy 가 <b>같은 스레드에서 재진입해</b> 이 객체를 지운다. 펌핑에서
     *   돌아온 코드는 이미 해제된 m_webview 를 계속 만져 AV 로 간다(사용자 신고
     *   2026-09-10: 바이너리 파일을 열었다 닫을 때 sc_webview.dll 에서 AV).
     *
     *   플래그를 <b>객체 밖</b>(shared_ptr)에 두는 것이 핵심이다 — 객체 안에 두면
     *   그것을 읽는 것 자체가 해제된 메모리 접근이다. 소멸자가 false 로 내리고,
     *   펌핑하는 쪽은 <b>펌핑 전에</b> 사본을 들고 있다가 돌아와서 확인한다. */
    std::shared_ptr<std::atomic<bool>> m_alive =
        std::make_shared<std::atomic<bool>>(true);

    void OnWebViewCreated(HRESULT hr, ICoreWebView2Controller* controller);
    void EnsureResourceHandler();   /* 리소스 요청 핸들러를 1회만 설치(가드) */
    void WireDownloadHandler();   /* DownloadStarting/Completed 공용 등록(1회) */
    void WireStatusBarHandler();  /* StatusBarTextChanged 등록(1회) */

    /* 주의: <b>준비 전에 온 설정·등록은 하나도 버리지 않는다.</b>
     *
     *   호스트는 <c>WebView_CreateAsync</c> 가 핸들을 돌려준 <b>직후</b>에 콜백과 설정을
     *   건다 — 그 시점에는 컨트롤러가 아직 없다. 예전에는 그런 호출이 <b>조용히
     *   return</b> 해서, 다운로드는 실제로 일어나는데 콜백만 오지 않고(실측 2026-09-20:
     *   early 0회 / ready 뒤 1회) 줌·설정·가상 호스트도 그대로 사라졌다. 오류도 반환값도
     *   로그도 없어 「가끔 이벤트가 안 온다」로만 보인다.
     *
     *   그래서 <b>기억해 두었다가 컨트롤러가 생기는 자리에서 한꺼번에 입힌다</b> —
     *   이 저장소가 이미 <c>m_docScript</c>·<c>m_colorScheme</c>·<c>m_allowExternalDrop</c>
     *   에 쓰던 방식 그대로다. 호출 순서는 이제 결과를 바꾸지 않는다.
     *
     *   주의: <b>순간 명령</b>(ExecuteScript·PostWebMessage·포커스·히스토리)은 여기 들지
     *   않는다 — 미뤄 두면 호스트가 부탁한 그 순간의 문서가 아닌 다른 문서에 대고 실행된다.
     *   그것들은 하지 않되 <c>OutputDebugStringW</c> 로 <b>말은 한다</b>. */
    void ApplyDeferredState();
    /* 설정 한 건을 지금 입힌다. 웹뷰가 없으면 false(호출자가 보관한다). */
    bool ApplySettingNow(const std::wstring& name, int value);
    /* 가상 호스트 매핑 한 건을 지금 건다. 웹뷰가 없으면 false. */
    bool ApplyVirtualHostNow(const std::wstring& hostName, const std::wstring& folderPath);
    std::wstring LocalUrlToFilePath(const std::wstring& url) const;
    bool IsPathAllowed(const std::wstring& filePath) const;
    std::wstring GetMimeType(const std::wstring& filePath) const;
    /* 이 주소가 「우리 페이지」인가 — 권한 기본 판정에 쓴다. */
    bool IsTrustedOrigin(const std::wstring& uri) const;
    /* 기본 메뉴 설정을 「호스트가 원한 값 또는 메뉴 콜백이 있음」으로 맞춘다. */
    void ApplyContextMenuSetting();

    /* Parent window */
    HWND m_parentHwnd = nullptr;
    RECT m_bounds = {};

    /* Resize debounce: apply put_Bounds at most once per frame (~16ms) */
    bool m_resizePending = false;

    /* ---- 준비 전에 받아 둔 것들 (ApplyDeferredState 주석 참조) ---- */
    /* 들어온 차례 그대로 되입힌다 — 같은 이름을 두 번 주면 나중 것이 이겨야 한다. */
    std::vector<std::pair<std::wstring, int>> m_pendingSettings;
    /* 아직 걸지 못한 가상 호스트 매핑(이름은 m_virtualHosts 에 따로 쌓인다). */
    std::vector<std::pair<std::wstring, std::wstring>> m_pendingHostMaps;
    /* 준비 전에 부탁받은 탐색 — 마지막 것만 산다. 둘 중 하나만 차 있다. */
    std::wstring m_pendingNavUrl;
    std::wstring m_pendingNavHtml;
    double m_zoomFactor = 1.0;
    int    m_visible = -1;   /* -1 = 정한 적 없음(컨트롤러 기본값을 건드리지 않는다) */
    /* 준비 전에 부탁받은 부모 바꾸기 — 생성 인자는 이미 넘어간 뒤라 나중에 옮겨야 한다. */
    HWND   m_pendingParent = nullptr;
    /* 생성 인자로 받은 기본 배경색 — 호스트 창으로 옮기기 전에 입힌다. */
    COREWEBVIEW2_COLOR m_bgColor = { 255, 255, 255, 255 };
    /* 숨겨서 낳으라 했는가(WEBVIEW_CREATE_START_HIDDEN). */
    bool m_startHidden = false;

    /* WebView2 objects */
    ComPtr<ICoreWebView2Environment> m_env;
    ComPtr<ICoreWebView2Controller>  m_controller;
    /* 컨트롤러가 만들어지기 전에 지정될 수 있다 — 만들어질 때 다시 입힌다. */
    bool                             m_allowExternalDrop = true;
    ComPtr<ICoreWebView2>            m_webview;
    bool m_ready = false;

    /* Creation sync */
    HANDLE m_createEvent = nullptr;

    /* Async ready callback */
    WebViewReadyCB m_readyCb = nullptr;
    void*          m_readyUserData = nullptr;

    /* Message callback */
    WebViewMessageCB m_messageCb = nullptr;
    void*            m_messageUserData = nullptr;

    /* Accelerator key callback */
    WebViewAccelKeyCB m_accelKeyCb = nullptr;
    void*             m_accelKeyUserData = nullptr;

    /* Event callbacks */
    WebViewNavigationStartingCB   m_navStartingCb = nullptr;
    void*                         m_navStartingUserData = nullptr;
    WebViewNavigationCompletedCB  m_navCompletedCb = nullptr;
    void*                         m_navCompletedUserData = nullptr;
    WebViewDocumentTitleChangedCB m_titleChangedCb = nullptr;
    void*                         m_titleChangedUserData = nullptr;
    WebViewNewWindowRequestedCB   m_newWindowCb = nullptr;
    void*                         m_newWindowUserData = nullptr;
    WebViewSourceChangedCB        m_sourceChangedCb = nullptr;
    void*                         m_sourceChangedUserData = nullptr;
    WebViewMoveFocusRequestedCB   m_moveFocusReqCb = nullptr;
    void*                         m_moveFocusReqUserData = nullptr;
    WebViewContentLoadingCB       m_contentLoadingCb = nullptr;
    void*                         m_contentLoadingUserData = nullptr;
    WebViewHistoryChangedCB       m_historyChangedCb = nullptr;
    void*                         m_historyChangedUserData = nullptr;
    WebViewWindowCloseRequestedCB m_windowCloseCb = nullptr;
    void*                         m_windowCloseUserData = nullptr;
    WebViewProcessFailedCB        m_processFailedCb = nullptr;
    void*                         m_processFailedUserData = nullptr;
    WebViewDownloadStartingCB     m_downloadStartingCb = nullptr;
    void*                         m_downloadStartingUserData = nullptr;
    WebViewStatusBarTextChangedCB m_statusBarCb = nullptr;
    void*                         m_statusBarUserData = nullptr;
    WebViewDownloadCompletedCB    m_downloadCompletedCb = nullptr;
    void*                         m_downloadCompletedUserData = nullptr;
    bool                          m_downloadHandlerRegistered = false;
    bool                          m_statusBarHandlerRegistered = false;
    WebViewPermissionRequestedCB  m_permissionCb = nullptr;
    void*                         m_permissionUserData = nullptr;
    WebViewScriptDialogCB         m_scriptDialogCb = nullptr;
    void*                         m_scriptDialogUserData = nullptr;
    WebViewContextMenuCB          m_contextMenuCb = nullptr;
    void*                         m_contextMenuUserData = nullptr;
    /* 호스트가 SetSetting("contextMenus") 로 <b>기본 메뉴를 원한다</b>고 했는가.
       주의: 실제 설정값과 따로 든다 — 메뉴 콜백을 받으려면 설정을 켜야 하는데(꺼져 있으면
       이벤트가 오지 않는다), 그렇다고 호스트가 원하지 않은 기본 메뉴를 띄우면 안 된다. */
    bool                          m_defaultMenusWanted = false;

    /* 문서 생성 시 스크립트 — 웹뷰가 생기기 전에 와도 들고 있다가 생성 때 건다. */
    std::wstring                  m_docScript;
    /* 지금 걸려 있는 스크립트의 WebView2 id(바꿀 때 뗀다). 등록 완료 콜백에서 채운다. */
    std::wstring                  m_docScriptId;
    /* 등록을 부탁했는데 id 가 아직 안 왔다 — 그 사이 또 바뀌면 도착한 id 를 곧바로 뗀다. */
    int                           m_docScriptGen = 0;
    /* -1 = 정하지 않음(건드리지 않는다) · 0 AUTO · 1 LIGHT · 2 DARK */
    int                           m_colorScheme = -1;
    void ApplyDocumentCreatedScript();
    void ApplyPreferredColorScheme();

    /* AddVirtualHost 로 건 호스트 — 권한 기본 판정에서 「우리 페이지」로 본다. */
    std::vector<std::wstring>     m_virtualHosts;

    /* Local file access */
    std::vector<std::wstring> m_allowedPaths;
    bool m_localFileAccessEnabled = false;
    bool m_resHandlerInstalled = false;   /* WebResourceRequested 핸들러 설치 여부 */

    /* Archive support */
    std::unique_ptr<BundleArchive> m_archive;

    /* Resource provider (Delphi 콜백) */
    WebViewResourceProviderCB m_resProvider = nullptr;
    void*                     m_resProviderUser = nullptr;

    /* ---- 요청 가로채기 · 응답 관찰 ---- */
    /* WebResourceRequested 를 한 번만 건다 — 내장 서빙과 호스트 필터가 이 처리기 하나를 함께 쓴다.
       주의: 처리기를 둘로 나누면 둘 다 모든 필터의 요청을 받는다(WebView2 는 어느 필터에 걸렸는지
       알려 주지 않는다). 그러면 내장 서빙이 호스트 필터에 걸린 외부 요청에 400 을 답한다. */
    void EnsureRequestEvent();
    HRESULT OnWebResourceRequested(ICoreWebView2WebResourceRequestedEventArgs* args);
    /* scres:// · https://local/ 요청을 zip·호스트 콜백·파일로 답한다. */
    HRESULT ServeLocalResource(ICoreWebView2WebResourceRequestedEventArgs* args);
    bool MatchesHostFilter(const std::wstring& uri, int context) const;
    void WireResponseReceived();
    void UnwireResponseReceived();

    bool m_requestEventWired = false;
    /* TrySuspend 가 잠재우려고 컨트롤러를 숨겼다 — Resume 이 되살린다. */
    bool m_hiddenForSuspend = false;
    /* 호스트가 더한 필터 — 준비 전에 온 것은 m_hostFiltersApplied 가 false 인 동안 들고만 있다. */
    std::vector<std::pair<std::wstring, int>> m_hostFilters;
    bool m_hostFiltersApplied = false;
    WebViewWebResourceRequestedCB m_webReqCb = nullptr;
    void*                         m_webReqUserData = nullptr;

    WebViewWebResourceResponseCB  m_respCb = nullptr;
    void*                         m_respUserData = nullptr;
    int                           m_respMinStatus = 0;
    bool                          m_respWired = false;
    EventRegistrationToken        m_respToken = {};
};

#endif /* WEBVIEWCONTEXT_H */
