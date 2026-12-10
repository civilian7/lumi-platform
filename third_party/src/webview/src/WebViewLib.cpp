/*
 * WebViewLib.cpp - DLL entry point and exported functions
 */

#include "WebViewLib.h"
#include "WebViewContext.h"
#include <string>
#include <WebView2EnvironmentOptions.h>

#define WEBVIEWLIB_API_LEVEL 1   /* 확장 API 수준 — WebViewLib.h 의 「확장 API」 절 */
#define WEBVIEWLIB_VERSION 200  /* 2.0.0 — 생성 셋에 배경색, 전역 배경색 제거, Park 추가 */

/* ---------- Helpers ---------- */

static WebViewContext* Ctx(HWebView webview) {
    return reinterpret_cast<WebViewContext*>(webview);
}

/* ---------- DLL Entry ---------- */

BOOL APIENTRY DllMain(HMODULE hModule, DWORD reason, LPVOID reserved) {
    switch (reason) {
    case DLL_PROCESS_ATTACH:
        DisableThreadLibraryCalls(hModule);
        break;
    case DLL_PROCESS_DETACH:
        break;
    }
    return TRUE;
}

/* ================================================================ */
/*  Pre-initialization                                              */
/* ================================================================ */

WVAPI int __stdcall WebView_SetWebSecurityEnabled(int enabled) {
    return SetWebSecurityEnabled(enabled != 0) ? 1 : 0;
}

WVAPI void __stdcall WebView_PreInitialize(const wchar_t* userDataFolder) {
    PreInitializeEnvironment(userDataFolder);
}

WVAPI void __stdcall WebView_Prewarm(int count, const wchar_t* userDataFolder) {
    WebViewPrewarm(count, userDataFolder);
}

/* ================================================================ */
/*  Lifecycle                                                       */
/* ================================================================ */

static COREWEBVIEW2_COLOR ArgbToColor(int argb) {
    COREWEBVIEW2_COLOR c;
    c.A = (argb >> 24) & 0xFF;
    c.R = (argb >> 16) & 0xFF;
    c.G = (argb >> 8) & 0xFF;
    c.B = argb & 0xFF;
    return c;
}

WVAPI HWebView __stdcall WebView_Create(
    HWND parentHwnd, int x, int y, int w, int h,
    const wchar_t* url, const wchar_t* userDataFolder,
    DWORD timeoutMs, int bgArgb)
{
    auto* ctx = new WebViewContext();
    if (!ctx->Create(parentHwnd, x, y, w, h, url, userDataFolder, timeoutMs, ArgbToColor(bgArgb))) {
        delete ctx;
        return nullptr;
    }
    return reinterpret_cast<HWebView>(ctx);
}

WVAPI HWebView __stdcall WebView_CreateIsolated(
    HWND parentHwnd, int x, int y, int w, int h,
    const wchar_t* url, const wchar_t* userDataFolder,
    DWORD timeoutMs, int bgArgb)
{
    auto* ctx = new WebViewContext();
    if (!ctx->CreateIsolated(parentHwnd, x, y, w, h, url, userDataFolder, timeoutMs, ArgbToColor(bgArgb))) {
        delete ctx;
        return nullptr;
    }
    return reinterpret_cast<HWebView>(ctx);
}

WVAPI HWebView __stdcall WebView_CreateAsync(
    HWND parentHwnd, int x, int y, int w, int h,
    const wchar_t* userDataFolder, int bgArgb, int flags,
    WebViewReadyCB readyCb, void* userData)
{
    auto* ctx = new WebViewContext();
    if (!ctx->CreateAsync(parentHwnd, x, y, w, h, userDataFolder, readyCb, userData,
                          ArgbToColor(bgArgb), (flags & WEBVIEW_CREATE_START_HIDDEN) != 0)) {
        delete ctx;
        return nullptr;
    }
    return reinterpret_cast<HWebView>(ctx);
}

WVAPI void __stdcall WebView_Destroy(HWebView webview) {
    if (webview) delete Ctx(webview);
}

extern bool g_fastShutdown;

WVAPI void __stdcall WebView_BeginShutdown(void) {
    g_fastShutdown = true;

    /* 주의: 예열분을 먼저 닫는다 — 아무도 쓰지 않는 컨트롤러라 붙잡고 있을 이유가 없고,
       남겨 두면 브라우저 프로세스가 종료를 기다리게 만든다. */
    WebViewClearWarmPool();
}

WVAPI int __stdcall WebView_IsReady(HWebView webview) {
    return (webview && Ctx(webview)->IsReady()) ? 1 : 0;
}

/* ================================================================ */
/*  Window Management                                               */
/* ================================================================ */

WVAPI void __stdcall WebView_Resize(HWebView webview, int x, int y, int w, int h) {
    if (webview) Ctx(webview)->Resize(x, y, w, h);
}

WVAPI void __stdcall WebView_Reparent(HWebView webview, HWND newParentHwnd) {
    if (webview) Ctx(webview)->Reparent(newParentHwnd);
}

WVAPI void __stdcall WebView_Park(HWebView webview) {
    if (webview) Ctx(webview)->Park();
}

WVAPI void __stdcall WebView_SetFocus(HWebView webview) {
    if (webview) Ctx(webview)->SetFocus();
}

WVAPI void __stdcall WebView_SetVisible(HWebView webview, int visible) {
    if (webview) Ctx(webview)->SetVisible(visible);
}

/* ================================================================ */
/*  Navigation                                                      */
/* ================================================================ */

WVAPI int __stdcall WebView_Navigate(HWebView webview, const wchar_t* url) {
    if (!webview) return 0;
    return Ctx(webview)->Navigate(url) ? 1 : 0;
}

WVAPI void __stdcall WebView_NavigateAsync(HWebView webview, const wchar_t* url) {
    if (webview) Ctx(webview)->NavigateAsync(url);
}

WVAPI void __stdcall WebView_NavigateToString(HWebView webview, const wchar_t* htmlContent) {
    if (webview) Ctx(webview)->NavigateToString(htmlContent);
}

/* ---- Navigation history / zoom (TWebBrowser GoBack/GoForward/Refresh/Stop 대응) ---- */

WVAPI void __stdcall WebView_GoBack(HWebView webview) {
    if (webview) Ctx(webview)->GoBack();
}

WVAPI void __stdcall WebView_GoForward(HWebView webview) {
    if (webview) Ctx(webview)->GoForward();
}

WVAPI void __stdcall WebView_Reload(HWebView webview) {
    if (webview) Ctx(webview)->Reload();
}

WVAPI void __stdcall WebView_Stop(HWebView webview) {
    if (webview) Ctx(webview)->Stop();
}

WVAPI int __stdcall WebView_CanGoBack(HWebView webview) {
    return (webview && Ctx(webview)->CanGoBack()) ? 1 : 0;
}

WVAPI int __stdcall WebView_CanGoForward(HWebView webview) {
    return (webview && Ctx(webview)->CanGoForward()) ? 1 : 0;
}

/* 현재 URL 을 buf(bufLen wchar) 에 복사, 전체 길이 반환(버퍼 부족해도 실제 길이) */
WVAPI int __stdcall WebView_GetSource(HWebView webview, wchar_t* buf, int bufLen) {
    return webview ? Ctx(webview)->GetSource(buf, bufLen) : 0;
}

WVAPI void __stdcall WebView_SetZoomFactor(HWebView webview, double zoom) {
    if (webview) Ctx(webview)->SetZoomFactor(zoom);
}

WVAPI double __stdcall WebView_GetZoomFactor(HWebView webview) {
    return webview ? Ctx(webview)->GetZoomFactor() : 1.0;
}

WVAPI void __stdcall WebView_SetAllowExternalDrop(HWebView webview, int allow) {
    if (webview) Ctx(webview)->SetAllowExternalDrop(allow != 0);
}

/* ================================================================ */
/*  Script Execution                                                */
/* ================================================================ */

WVAPI void __stdcall WebView_ExecuteScript(HWebView webview, const wchar_t* script) {
    if (webview) Ctx(webview)->ExecuteScript(script);
}

WVAPI int __stdcall WebView_ExecuteScriptSync(
    HWebView webview, const wchar_t* script,
    wchar_t* resultBuf, int resultBufLen, DWORD timeoutMs)
{
    if (!webview) return 0;
    return Ctx(webview)->ExecuteScriptSync(script, resultBuf, resultBufLen, timeoutMs);
}

/* ================================================================ */
/*  Messaging                                                       */
/* ================================================================ */

WVAPI void __stdcall WebView_SetMessageCallback(
    HWebView webview, WebViewMessageCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetMessageCallback(cb, userData);
}

WVAPI void __stdcall WebView_PostWebMessage(HWebView webview, const wchar_t* json) {
    if (webview) Ctx(webview)->PostWebMessage(json);
}

/* ================================================================ */
/*  Virtual Host Mapping                                            */
/* ================================================================ */

WVAPI void __stdcall WebView_AddVirtualHost(
    HWebView webview, const wchar_t* hostName, const wchar_t* folderPath)
{
    if (webview) Ctx(webview)->AddVirtualHost(hostName, folderPath);
}

/* ================================================================ */
/*  Local File System Access                                        */
/* ================================================================ */

WVAPI void __stdcall WebView_AddAllowedPath(HWebView webview, const wchar_t* path) {
    if (webview) Ctx(webview)->AddAllowedPath(path);
}

WVAPI void __stdcall WebView_EnableLocalFileAccess(HWebView webview) {
    if (webview) Ctx(webview)->EnableLocalFileAccess();
}

WVAPI void __stdcall WebView_SetArchive(HWebView webview,
    const wchar_t* archivePath, const wchar_t* password) {
    if (webview) Ctx(webview)->SetArchive(archivePath, password);
}

WVAPI void __stdcall WebView_SetArchiveMemory(HWebView webview,
    const void* data, int len, const wchar_t* password) {
    if (webview) Ctx(webview)->SetArchiveMemory((const BYTE*)data, len, password);
}

WVAPI void __stdcall WebView_SetResourceProvider(HWebView webview,
    WebViewResourceProviderCB cb, void* userData) {
    if (webview) Ctx(webview)->SetResourceProvider(cb, userData);
}

/* ================================================================ */
/*  Accelerator Keys                                                */
/* ================================================================ */

WVAPI void __stdcall WebView_SetAcceleratorKeyCallback(
    HWebView webview, WebViewAccelKeyCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetAcceleratorKeyCallback(cb, userData);
}

/* ================================================================ */
/*  Settings                                                        */
/* ================================================================ */

WVAPI void __stdcall WebView_SetSetting(
    HWebView webview, const wchar_t* settingName, int value)
{
    if (webview) Ctx(webview)->SetSetting(settingName, value);
}

/* ================================================================ */
/*  Event Callbacks                                                  */
/* ================================================================ */

WVAPI void __stdcall WebView_SetNavigationStartingCallback(
    HWebView webview, WebViewNavigationStartingCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetNavigationStartingCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetNavigationCompletedCallback(
    HWebView webview, WebViewNavigationCompletedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetNavigationCompletedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetDocumentTitleChangedCallback(
    HWebView webview, WebViewDocumentTitleChangedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetDocumentTitleChangedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetNewWindowRequestedCallback(
    HWebView webview, WebViewNewWindowRequestedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetNewWindowRequestedCallback(cb, userData);
}

WVAPI void __stdcall WebView_MoveFocus(HWebView webview, int reason)
{
    if (webview) Ctx(webview)->MoveFocus(reason);
}

WVAPI void __stdcall WebView_SetMoveFocusRequestedCallback(
    HWebView webview, WebViewMoveFocusRequestedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetMoveFocusRequestedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetSourceChangedCallback(
    HWebView webview, WebViewSourceChangedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetSourceChangedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetContentLoadingCallback(
    HWebView webview, WebViewContentLoadingCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetContentLoadingCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetHistoryChangedCallback(
    HWebView webview, WebViewHistoryChangedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetHistoryChangedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetWindowCloseRequestedCallback(
    HWebView webview, WebViewWindowCloseRequestedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetWindowCloseRequestedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetProcessFailedCallback(
    HWebView webview, WebViewProcessFailedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetProcessFailedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetDownloadStartingCallback(
    HWebView webview, WebViewDownloadStartingCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetDownloadStartingCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetStatusBarTextChangedCallback(
    HWebView webview, WebViewStatusBarTextChangedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetStatusBarTextChangedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetDownloadCompletedCallback(
    HWebView webview, WebViewDownloadCompletedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetDownloadCompletedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetDocumentCreatedScript(HWebView webview, const wchar_t* script) {
    if (webview) Ctx(webview)->SetDocumentCreatedScript(script);
}

WVAPI void __stdcall WebView_SetPreferredColorScheme(HWebView webview, int scheme) {
    if (webview) Ctx(webview)->SetPreferredColorScheme(scheme);
}

WVAPI void __stdcall WebView_SetPermissionRequestedCallback(
    HWebView webview, WebViewPermissionRequestedCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetPermissionRequestedCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetScriptDialogCallback(
    HWebView webview, WebViewScriptDialogCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetScriptDialogCallback(cb, userData);
}

WVAPI void __stdcall WebView_SetContextMenuCallback(
    HWebView webview, WebViewContextMenuCB cb, void* userData)
{
    if (webview) Ctx(webview)->SetContextMenuCallback(cb, userData);
}

/* ================================================================ */
/*  Utility                                                         */
/* ================================================================ */

WVAPI int __stdcall WebView_PrintToPdf(HWebView webview, const wchar_t* filePath,
    int orientation, double scaleFactor, int headerFooter) {
    if (!webview || !filePath) return 0;
    return Ctx(webview)->PrintToPdf(filePath, orientation, scaleFactor, headerFooter);
}

WVAPI int __stdcall WebView_PrintToPdfEx(HWebView webview, const wchar_t* filePath,
    const WebViewPrintSettings* settings, WebViewPrintCompletedCB cb, void* userData) {
    if (!webview || !filePath) return 0;
    return Ctx(webview)->PrintToPdfEx(filePath, settings, cb, userData);
}

WVAPI int __stdcall WebView_Print(HWebView webview, const WebViewPrintSettings* settings,
    int showDialog, WebViewPrintCompletedCB cb, void* userData) {
    if (!webview) return 0;
    return Ctx(webview)->Print(settings, showDialog, cb, userData);
}

WVAPI int __stdcall WebView_GetVersion(void) {
    return WEBVIEWLIB_VERSION;
}

WVAPI int __stdcall WebView_IsRuntimeInstalled(void) {
    wchar_t* versionInfo = nullptr;
    HRESULT hr = GetAvailableCoreWebView2BrowserVersionString(nullptr, &versionInfo);
    if (SUCCEEDED(hr) && versionInfo) {
        CoTaskMemFree(versionInfo);
        return 1;
    }
    return 0;
}

/* ================================================================ */
/*  확장 API (API 수준 1)                                           */
/* ================================================================ */

WVAPI int __stdcall WebView_GetApiLevel(void) {
    return WEBVIEWLIB_API_LEVEL;
}

WVAPI int __stdcall WebView_AddRequestFilter(HWebView webview, const wchar_t* uriPattern,
    int resourceContext) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->AddRequestFilter(uriPattern, resourceContext);
}

WVAPI int __stdcall WebView_RemoveRequestFilter(HWebView webview, const wchar_t* uriPattern,
    int resourceContext) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->RemoveRequestFilter(uriPattern, resourceContext);
}

WVAPI void __stdcall WebView_SetWebResourceRequestedCallback(HWebView webview,
    WebViewWebResourceRequestedCB cb, void* userData) {
    if (webview) Ctx(webview)->SetWebResourceRequestedCallback(cb, userData);
}

WVAPI int __stdcall WebView_RequestSetHeader(HWebRequest request, const wchar_t* name,
    const wchar_t* value) {
    return WebRequestSetHeader(request, name, value);
}

WVAPI int __stdcall WebView_RequestRemoveHeader(HWebRequest request, const wchar_t* name) {
    return WebRequestRemoveHeader(request, name);
}

WVAPI int __stdcall WebView_RequestSetResponse(HWebRequest request, int statusCode,
    const wchar_t* reasonPhrase, const wchar_t* headers, const void* body, int bodyLen) {
    return WebRequestSetResponse(request, statusCode, reasonPhrase, headers, body, bodyLen);
}

WVAPI int __stdcall WebView_SetWebResourceResponseReceivedCallback(HWebView webview,
    int minStatusCode, WebViewWebResourceResponseCB cb, void* userData) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->SetWebResourceResponseReceivedCallback(minStatusCode, cb, userData);
}

WVAPI int __stdcall WebView_NavigateWithRequest(HWebView webview, const wchar_t* uri,
    const wchar_t* method, const wchar_t* headers, const void* body, int bodyLen) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->NavigateWithRequest(uri, method, headers, body, bodyLen);
}

WVAPI int __stdcall WebView_AddCookie(HWebView webview, const wchar_t* name, const wchar_t* value,
    const wchar_t* domain, const wchar_t* path, int isHttpOnly, int isSecure, double expiresUnix) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->AddCookie(name, value, domain, path, isHttpOnly, isSecure, expiresUnix);
}

WVAPI int __stdcall WebView_DeleteCookies(HWebView webview, const wchar_t* name,
    const wchar_t* domain, const wchar_t* path) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->DeleteCookies(name, domain, path);
}

WVAPI int __stdcall WebView_DeleteAllCookies(HWebView webview) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->DeleteAllCookies();
}

WVAPI int __stdcall WebView_DeleteCookiesForUri(HWebView webview, const wchar_t* uri,
    WebViewResultCB cb, void* userData) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->DeleteCookiesForUri(uri, cb, userData);
}

WVAPI int __stdcall WebView_GetCookies(HWebView webview, const wchar_t* uri,
    WebViewCookiesCB cb, void* userData) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->GetCookies(uri, cb, userData);
}

WVAPI int __stdcall WebView_ClearBrowsingData(HWebView webview, int kinds, double startUnix,
    double endUnix, WebViewResultCB cb, void* userData) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->ClearBrowsingData(kinds, startUnix, endUnix, cb, userData);
}

WVAPI int __stdcall WebView_GetRasterizationScale(HWebView webview, double* scale) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->GetRasterizationScale(scale);
}

WVAPI int __stdcall WebView_SetRasterizationScale(HWebView webview, double scale) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->SetRasterizationScale(scale);
}

WVAPI int __stdcall WebView_SetShouldDetectMonitorScaleChanges(HWebView webview, int detect) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->SetShouldDetectMonitorScaleChanges(detect);
}

WVAPI int __stdcall WebView_SyncRasterizationScale(HWebView webview) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->SyncRasterizationScale();
}

WVAPI int __stdcall WebView_TrySuspend(HWebView webview, WebViewResultCB cb, void* userData) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->TrySuspend(cb, userData);
}

WVAPI int __stdcall WebView_Resume(HWebView webview) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->Resume();
}

WVAPI int __stdcall WebView_SetMemoryUsageTargetLevel(HWebView webview, int level) {
    if (!webview) return WEBVIEW_INVALID_ARG;
    return Ctx(webview)->SetMemoryUsageTargetLevel(level);
}
