#pragma once

/*
 * sc_qjs_runtime.h - QuickJS runtime extension (pure Win32)
 *
 * QJS_InstallRuntime(ctx) / QJS_InstallRuntimeEx(ctx, options) registers
 * (per feature flag, see QJS_FEATURE_*):
 *   CONSOLE       console.log/warn/error/info/debug/time/timeEnd/table
 *   TIMERS        setTimeout/setInterval/clearTimeout/clearInterval, sleep(ms)
 *   FETCH         fetch(url, options?) -> Promise {status, body, headers, ok}
 *                 options: { method, body, headers, connectTimeout, timeout, totalTimeout }
 *                 timeout = idle (no-progress) deadline, totalTimeout = wall-clock cap;
 *                 both really tear the transfer down and reject with "TimeoutError"
 *                 the promise carries __scFetchId; __scFetchAbort(id) really cancels it
 *   WEB           TextEncoder/TextDecoder (native), crypto.getRandomValues/randomUUID/
 *                 randomBytes/hash, structuredClone
 *                 (atob/btoa are quickjs-ng built-ins and are NOT overridden)
 *   MODULES       require() (+ __dirname/__filename, node_modules lookup) and, with
 *                 QJS_InstallRuntimeEx, the ES module loader on the runtime
 *   NODE_COMPAT   path.*, os.*
 *   FS            fs.readFile/writeFile/appendFile/exists/isDir/remove/mkdir/readDir/...
 *   PROCESS       process.env/cwd/platform/arch/pid/argv/stdout/stderr
 *   CHILD_PROCESS child_process.execSync
 *   INTL          Intl.NumberFormat / Intl.Collator / Intl.getCanonicalLocales +
 *                 Number|BigInt.prototype.toLocaleString, String.prototype.localeCompare
 *                 (윈도우의 icu.dll 위에 얹는다. ICU 가 없으면 내장 ko/en 폴백 —
 *                  Intl 전역은 어느 쪽이든 <반드시> 존재한다)
 *
 * All runtime state (timers, require cache, console callback, script dir, fetch jobs)
 * is PER CONTEXT. It is released by QJS_Cleanup(ctx) or, at the latest, when the
 * context itself is garbage-collected (JS_FreeContext + JS_FreeRuntime).
 *
 * QJS_ExecScript() - one-call script execution (create + run + cleanup)
 */

#ifdef SCQJS_EXPORTS
#define SCQJS_API __declspec(dllexport)
#else
#define SCQJS_API __declspec(dllimport)
#endif

#include <stddef.h>
#include <stdint.h>
#include "quickjs.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Console callback. level: "log","warn","error","info","debug". text: UTF-16. */
typedef void (__stdcall *QJSConsoleCallback)(
    const wchar_t* level,
    const wchar_t* text,
    void* userData
);

/* UI message pump used by QJS_RunEventLoopEx. */
typedef void (__stdcall *QJSPumpCallback)(void* userData);

/* ---- feature flags for QJS_InstallRuntimeEx ---- */
#define QJS_FEATURE_WEB            0x0001u
#define QJS_FEATURE_TIMERS         0x0002u
#define QJS_FEATURE_FETCH          0x0004u
#define QJS_FEATURE_CONSOLE        0x0008u
#define QJS_FEATURE_MODULES        0x0010u
#define QJS_FEATURE_NODE_COMPAT    0x0020u
#define QJS_FEATURE_FS             0x0040u
#define QJS_FEATURE_PROCESS        0x0080u
#define QJS_FEATURE_CHILD_PROCESS  0x0100u
#define QJS_FEATURE_INTL           0x0200u
#define QJS_FEATURE_ALL            0x03FFu

/* Options for QJS_InstallRuntimeEx. size must be sizeof(QJSOptions) (versioning). */
typedef struct QJSOptions {
    uint32_t size;
    uint32_t features;                  /* QJS_FEATURE_* */
    const wchar_t* scriptDir;           /* NULL = process-wide default (QJS_SetScriptDir) */
    QJSConsoleCallback consoleCallback; /* NULL = process-wide default (QJS_SetConsoleCallback) */
    void* userData;                     /* passed to consoleCallback */
} QJSOptions;

/* QJS_RunEventLoopEx result */
#define QJS_LOOP_IDLE       0   /* nothing left to do */
#define QJS_LOOP_TIMEOUT    1   /* timeoutMs elapsed */
#define QJS_LOOP_CANCELLED  2   /* *cancelFlag became non-zero */

/* Install all runtime APIs into a context (QJS_FEATURE_ALL). Call once after creating the
   context. Does NOT install the module loader (call QJS_InstallModuleLoader). */
SCQJS_API void __stdcall QJS_InstallRuntime(JSContext* ctx);

/* Install the selected features. options may be NULL (= all features, defaults).
   With QJS_FEATURE_MODULES the ES module loader is installed on the runtime as well.
   Returns 0 on success, -1 on failure. */
SCQJS_API int __stdcall QJS_InstallRuntimeEx(JSContext* ctx, const QJSOptions* options);

/* Process-wide DEFAULT console callback. Contexts without their own callback use it
   (evaluated at output time). NULL = stdout/stderr. */
SCQJS_API void __stdcall QJS_SetConsoleCallback(QJSConsoleCallback callback, void* userData);

/* Per-context console callback. NULL = fall back to the process-wide default. */
SCQJS_API void __stdcall QJS_SetContextConsoleCallback(JSContext* ctx, QJSConsoleCallback callback, void* userData);

/* Legacy timer tick (calls QJS_PollEvents internally). */
SCQJS_API int __stdcall QJS_TimerTick(JSContext* ctx);

/* Poll this context's fetch completions + due timers (non-blocking).
   Returns the number of active timers + in-flight fetches of this context. */
SCQJS_API int __stdcall QJS_PollEvents(JSContext* ctx);

/* Unified event loop: Promise jobs + this context's timers + fetch completions.
 * processMessages: UI pump callback void(__stdcall*)(void) or NULL.
 * cancelFlag: stop when non-zero, or NULL. Returns when nothing left to do. */
SCQJS_API void __stdcall QJS_RunEventLoop(JSContext* ctx, void* processMessages, int* cancelFlag);

/* Event loop with timeout (ms, <0 = infinite) and a pump callback with user data.
   While waiting it sleeps with a high resolution waitable timer; when pump != NULL it
   waits with MsgWaitForMultipleObjectsEx so window messages wake it and pump is called.
   Returns QJS_LOOP_IDLE / QJS_LOOP_TIMEOUT / QJS_LOOP_CANCELLED. */
SCQJS_API int __stdcall QJS_RunEventLoopEx(JSContext* ctx, int timeoutMs,
    QJSPumpCallback pump, void* pumpUserData, int* cancelFlag);

/* Release this context's timers, require cache and pending fetches. In-flight fetches are
   CANCELLED (not waited out) and then joined, so teardown mid-download is immediate.
   Safe to call more than once; call before JS_FreeContext. Other contexts are untouched. */
SCQJS_API void __stdcall QJS_Cleanup(JSContext* ctx);

/* Per-context default fetch timeouts in ms. connectMs covers name resolution + connect,
   receiveMs is the IDLE (no-progress) deadline for send + receive. <= 0 restores the
   built-in default (10000 / 30000).
   A single request can override both via fetch(url, { connectTimeout, timeout }) and can
   additionally set a wall-clock cap with fetch(url, { totalTimeout }).

   `timeout` is an idle deadline, not a total one: a transfer that keeps delivering bytes
   never trips it, however long it runs -- only "nothing arrived for this long" does.
   A per-context watchdog thread enforces it, because WinHTTP's own receive timeout does
   NOT honour short values on a stalled socket (measured 2026-09-20: asking 300 ms woke at
   3.1 s, asking 1500 ms woke at 4.0 s). WinHttpSetTimeouts is still applied as a backstop.
   Expiry rejects the promise with an Error named "TimeoutError" (a user/AbortSignal abort
   stays "AbortError"), and the transfer is really torn down.
   Returns 0, or -1 if the runtime is not installed on ctx. */
SCQJS_API int __stdcall QJS_SetFetchTimeouts(JSContext* ctx, int connectMs, int receiveMs);

/* Cancel every in-flight fetch of this context (the transfer really stops; the promise
   rejects with an Error named "AbortError"). Returns how many were in flight.
   From JS the same thing is done per request: `__scFetchAbort(promise.__scFetchId)`. */
SCQJS_API int __stdcall QJS_AbortFetches(JSContext* ctx);

/* Process-wide DEFAULT base directory for require()/import of non-file scripts (UTF-16). */
/* Intl 이 <무엇으로> 답하고 있는지 묻는다. 1 = 시스템 ICU, 0 = 내장 ko/en 폴백.
 *
 * 주의: 호스트가 이것을 볼 수 있어야 하는 까닭: ICU 가 없는 PC(윈도우 10 1703 미만)에서도
 *   Intl 은 <사라지지 않고> 폴백이 답한다. 그 편이 라이브러리들을 살리지만, 대신
 *   「조용히 다른 로케일의 값」이 나올 수 있다. resolvedOptions().locale 과 Intl.__sc 가
 *   스크립트 쪽에서 그것을 말해 주고, 이 함수가 <호스트 쪽에서> 같은 것을 말해 준다.
 *   설치 검사·진단 로그에 한 줄 남겨 두면 나중에 「그 PC 만 다르게 나온다」를 곧장 안다.
 *
 * AVersion/ADll 은 NULL 이어도 된다. 각각 ICU 버전("72.1.0.4")과 실제로 연 DLL 이름을
 * 받는다(폴백이면 빈 문자열). 버퍼는 늘 널로 끝난다. */
SCQJS_API int __stdcall QJS_GetIntlStatus(wchar_t* version, int versionCap,
                                          wchar_t* dll, int dllCap);

/* 이 DLL 이 지원하는 것의 비트 모음. 호스트가 <보안에 기대는> 동작이 있는지 싣기 전에 묻는다.
 *
 * 주의: 오래된 DLL 은 모르는 fetch 옵션을 <조용히> 무시한다 — redirect:'manual' 이 그렇다. 무시되면 WinHTTP 가
 *   리디렉션을 스스로 따라가 붙인 Authorization 이 허용하지 않은 호스트로 샌다(FBPlugin.Js 최종 검토 I4).
 *   옛 DLL 에는 이 함수 자체가 없으므로, 호스트는 「없음」도 「지원 안 함」으로 읽어야 한다. */
#define QJS_CAP_FETCH_REDIRECT_MANUAL 0x00000001
SCQJS_API int __stdcall QJS_GetFeatures(void);

SCQJS_API void __stdcall QJS_SetScriptDir(const wchar_t* dir);

/* Per-context base directory. NULL = fall back to the process-wide default. */
SCQJS_API void __stdcall QJS_SetContextScriptDir(JSContext* ctx, const wchar_t* dir);

/* Install the ES module loader (normalize + loader + import attributes) on a runtime. */
SCQJS_API void __stdcall QJS_InstallModuleLoader(JSRuntime* rt);

/* Fill import.meta (url, filename, dirname, main, resolve) of a module compiled with
   JS_EVAL_TYPE_MODULE | JS_EVAL_FLAG_COMPILE_ONLY. Returns 0 or -1 (exception set). */
SCQJS_API int __stdcall QJS_SetImportMeta(JSContext* ctx, JSValueConst moduleFunc, int isMain);

/* 1 if the UTF-8 source contains ES module syntax (import/export statements). */
SCQJS_API int __stdcall QJS_DetectModuleSyntax(const char* source, size_t length);

/* ---- Simple one-call execution ---- */

SCQJS_API int __stdcall QJS_ExecScript(
    const wchar_t* code,
    const wchar_t* filename,
    const wchar_t* scriptDir,
    QJSConsoleCallback consoleCb,
    void* userData
);

#ifdef __cplusplus
}
#endif
