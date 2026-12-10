/*
 * sc_qjs_runtime.c — QuickJS runtime extension (pure Win32, no libuv)
 *
 * - console.log/warn/error/info/debug/time/timeEnd/table (host callback)
 * - setTimeout / setInterval / clearTimeout / clearInterval (min-heap + QPC)
 * - fetch(url, options?) -> Promise, 네트워크는 워커 스레드
 * - sleep(ms) -> Promise
 * - fs / path / os / process / child_process
 * - require() + ES module loader (상대경로·node_modules·JSON 모듈·import.meta)
 * - crypto.getRandomValues/randomUUID/randomBytes/hash, TextEncoder/TextDecoder
 *
 * 주의: 런타임 상태는 전부 <컨텍스트별>이다(SCState). 예전에는 타이머 배열·require 캐시·
 *   console 콜백·script dir 이 모두 프로세스 전역이어서, 컨텍스트 하나를 정리하면
 *   다른 컨텍스트의 타이머까지 사라졌다. QJS_SetConsoleCallback / QJS_SetScriptDir 은
 *   "기본값"으로 남아, 자기 값을 지정하지 않은 컨텍스트가 그것을 본다(구버전 호환).
 */

/* CMake 가 이미 정의해 주지만, 단독 컴파일(구문 점검 등)도 되게 둔다. */
#ifndef SCQJS_EXPORTS
#define SCQJS_EXPORTS
#endif
#include "sc_qjs_runtime.h"
#include "sc_qjs_intl.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#include <windows.h>
#include <winhttp.h>
#include <bcrypt.h>

#pragma comment(lib, "winhttp.lib")
#pragma comment(lib, "bcrypt.lib")

/* process.arch / os.arch() 값. Node.js 규약을 따른다(x64 / ia32 / arm64 / arm).
   주의: 예전에는 "x64" 로 하드코딩돼 있어 32비트 빌드가 자기 아키텍처를 거짓으로 보고했다.
   sc_quickjs.dll 을 win32 로도 배포하기 시작하면서 실제로 드러난 문제다. */
#if defined(_M_X64) || defined(__x86_64__)
#  define SC_QJS_ARCH "x64"
#elif defined(_M_IX86) || defined(__i386__)
#  define SC_QJS_ARCH "ia32"
#elif defined(_M_ARM64) || defined(__aarch64__)
#  define SC_QJS_ARCH "arm64"
#elif defined(_M_ARM) || defined(__arm__)
#  define SC_QJS_ARCH "arm"
#else
#  error "sc_qjs_runtime: 알 수 없는 아키텍처 — SC_QJS_ARCH 를 정의하십시오."
#endif

#define SC_PATH_MAX 1024

/* ======================================================================
 *  Utilities
 * ====================================================================== */

static wchar_t* utf8_to_wide(const char* utf8) {
    if (!utf8) return NULL;
    int len = MultiByteToWideChar(CP_UTF8, 0, utf8, -1, NULL, 0);
    if (len <= 0) return NULL;
    wchar_t* wide = (wchar_t*)malloc(len * sizeof(wchar_t));
    if (!wide) return NULL;
    MultiByteToWideChar(CP_UTF8, 0, utf8, -1, wide, len);
    return wide;
}

static char* wide_to_utf8(const wchar_t* wide) {
    if (!wide) return NULL;
    int len = WideCharToMultiByte(CP_UTF8, 0, wide, -1, NULL, 0, NULL, NULL);
    if (len <= 0) return NULL;
    char* utf8 = (char*)malloc(len);
    if (!utf8) return NULL;
    WideCharToMultiByte(CP_UTF8, 0, wide, -1, utf8, len, NULL, NULL);
    return utf8;
}

static char* str_dup(const char* s) {
    if (!s) return NULL;
    size_t len = strlen(s) + 1;
    char* d = (char*)malloc(len);
    if (d) memcpy(d, s, len);
    return d;
}

static wchar_t* wstr_dup(const wchar_t* s) {
    if (!s) return NULL;
    size_t n = wcslen(s) + 1;
    wchar_t* d = (wchar_t*)malloc(n * sizeof(wchar_t));
    if (d) memcpy(d, s, n * sizeof(wchar_t));
    return d;
}

/* 동적 버퍼에 문자열을 이어붙인다. 실패 시 *buf 를 free 하고 0 반환. */
static int sb_append(char** buf, size_t* cap, size_t* pos, const char* src, size_t n) {
    if (*pos + n + 1 > *cap) {
        size_t ncap = (*cap ? *cap : 256);
        while (*pos + n + 1 > ncap) ncap *= 2;
        char* nb = (char*)realloc(*buf, ncap);
        if (!nb) { free(*buf); *buf = NULL; return 0; }
        *buf = nb; *cap = ncap;
    }
    memcpy(*buf + *pos, src, n);
    *pos += n;
    return 1;
}

/* 고해상도 시계. 주의: GetTickCount64 는 분해능이 10~16ms 라 setTimeout(50) 이 64ms 뒤에
   불리는 일이 흔했다 — 50ms 정밀도를 요구하는 코드가 그때마다 어긋났다. */
static LARGE_INTEGER g_qpc_freq;

static int64_t tick_now(void) {
    LARGE_INTEGER c;
    QueryPerformanceCounter(&c);
    return c.QuadPart;
}

static int64_t ms_to_ticks(int64_t ms) {
    return (ms * g_qpc_freq.QuadPart) / 1000;
}

static double ticks_to_ms(int64_t t) {
    return (double)t * 1000.0 / (double)g_qpc_freq.QuadPart;
}

/* ======================================================================
 *  Per-context state
 * ====================================================================== */

#define SCSTATE_MAGIC 0x53435154u  /* 'SCQT' */

typedef struct SCTimer {
    int      id;
    int      removed;       /* clearTimeout 표시 — 실제 해제는 폴 루프에서 */
    int      is_interval;
    int64_t  delay_ticks;
    int64_t  fire_at;
    uint64_t seq;           /* 같은 시각이면 등록 순서대로(안정) */
    JSValue  func;
    int      n_args;
    JSValue* args;
} SCTimer;

typedef struct SCRequireEntry {
    char*   path;
    JSValue module;         /* { exports: ... } */
} SCRequireEntry;

typedef struct SCConsoleTimer {
    char*   name;
    int64_t start;
} SCConsoleTimer;

struct SCFetchJob;

typedef struct SCState {
    uint32_t magic;
    JSContext* ctx;
    JSRuntime* rt;          /* 컨텍스트가 죽은 뒤에도 남는 안전망(rt_finalizer)용 */
    uint32_t features;

    wchar_t* script_dir;                /* NULL = 프로세스 기본값 */
    QJSConsoleCallback console_cb;
    void* console_ud;
    int   has_console_cb;               /* 0 = 프로세스 기본값으로 폴백 */
    void* user_data;

    /* 타이머 — 최소 힙 + id 해시(둘 다 가변 크기) */
    SCTimer** heap;
    int       heap_len;
    int       heap_cap;
    SCTimer** map;                      /* 개방 주소법. NULL=빈칸, TOMB=지운 자리 */
    int       map_cap;
    int       map_len;                  /* 살아 있는 항목 수 */
    int       map_used;                 /* 항목 + 묘비 — 적재율은 이것으로 잰다 */
    int       timer_count;              /* 살아 있는(제거 표시 없는) 타이머 수 */
    int       next_timer_id;
    uint64_t  timer_seq;

    /* require 캐시 */
    SCRequireEntry* req;
    int req_len;
    int req_cap;

    /* require 실행 중인 모듈의 디렉터리 스택(중첩 require 의 기준 경로) */
    char** dir_stack;
    int    dir_len;
    int    dir_cap;

    /* console.time 라벨 */
    SCConsoleTimer* ctimers;
    int ctimer_len;
    int ctimer_cap;

    /* fetch */
    struct SCFetchJob** fetch_done;
    int fetch_done_len;
    int fetch_done_cap;
    volatile LONG active_fetch;
    struct SCFetchJob* fetch_live;      /* 진행 중이라 아직 취소할 수 있는 job (g_lock 보호) */
    void* http_session;                 /* HINTERNET — 컨텍스트가 공유한다(아래 주의: 참조) */
    int fetch_next_id;
    int fetch_connect_ms;               /* 0 = 내장 기본값 */
    int fetch_receive_ms;

    /* fetch 기한 감시(워치독) — 이 컨텍스트에 하나. 첫 fetch 때 만든다. */
    struct SCFetchJob* fetch_wd_list;   /* 기한이 걸린 job (g_lock 보호) */
    void*  fetch_wd_thread;             /* HANDLE */
    void*  fetch_wd_event;              /* HANDLE — 자동 리셋 */
    volatile LONG fetch_wd_stop;

    struct SCState* next;
} SCState;

#define TIMER_TOMB ((SCTimer*)(uintptr_t)1)

static CRITICAL_SECTION g_lock;          /* fetch 완료 큐 + 상태 목록 보호 */
static int g_lock_init = 0;
static SCState* g_states = NULL;

/* 프로세스 전역 기본값 — 컨텍스트가 자기 값을 갖지 않을 때만 쓰인다. */
static QJSConsoleCallback g_console_cb = NULL;
static void* g_console_userdata = NULL;
static wchar_t g_script_dir[SC_PATH_MAX] = {0};

BOOL WINAPI DllMain(HINSTANCE inst, DWORD reason, LPVOID reserved) {
    (void)inst; (void)reserved;
    if (reason == DLL_PROCESS_ATTACH) {
        InitializeCriticalSection(&g_lock);
        g_lock_init = 1;
        QueryPerformanceFrequency(&g_qpc_freq);
        if (g_qpc_freq.QuadPart <= 0) g_qpc_freq.QuadPart = 1000;
    } else if (reason == DLL_PROCESS_DETACH) {
        if (g_lock_init) { DeleteCriticalSection(&g_lock); g_lock_init = 0; }
    }
    return TRUE;
}

static SCState* state_of(JSContext* ctx) {
    if (!ctx) return NULL;
    SCState* st = (SCState*)JS_GetContextOpaque(ctx);
    if (st && st->magic == SCSTATE_MAGIC && st->ctx == ctx) return st;
    return NULL;
}

static SCState* state_create(JSContext* ctx) {
    SCState* st = (SCState*)calloc(1, sizeof(SCState));
    if (!st) return NULL;
    st->magic = SCSTATE_MAGIC;
    st->ctx = ctx;
    st->next_timer_id = 1;
    JS_SetContextOpaque(ctx, st);
    if (g_lock_init) EnterCriticalSection(&g_lock);
    st->next = g_states;
    g_states = st;
    if (g_lock_init) LeaveCriticalSection(&g_lock);
    return st;
}

static void state_unlink(SCState* st) {
    if (g_lock_init) EnterCriticalSection(&g_lock);
    SCState** pp = &g_states;
    while (*pp) {
        if (*pp == st) { *pp = st->next; break; }
        pp = &(*pp)->next;
    }
    if (g_lock_init) LeaveCriticalSection(&g_lock);
}

/* ======================================================================
 *  Console
 * ====================================================================== */

static void console_emit(SCState* st, const char* level, const char* text) {
    QJSConsoleCallback cb = (st && st->has_console_cb) ? st->console_cb : g_console_cb;
    void* ud = (st && st->has_console_cb) ? st->console_ud : g_console_userdata;
    if (cb) {
        wchar_t* wlevel = utf8_to_wide(level);
        wchar_t* wtext = utf8_to_wide(text);
        cb(wlevel ? wlevel : L"log", wtext ? wtext : L"", ud);
        free(wlevel); free(wtext);
    } else {
        FILE* out = (strcmp(level, "error") == 0 || strcmp(level, "warn") == 0) ? stderr : stdout;
        fprintf(out, "[%s] %s\n", level, text);
    }
}

static JSValue js_console_output(JSContext* ctx, int argc, JSValueConst* argv, const char* level) {
    char* buf = NULL;
    size_t cap = 0, pos = 0;

    for (int i = 0; i < argc; i++) {
        if (i > 0 && !sb_append(&buf, &cap, &pos, " ", 1)) return JS_ThrowOutOfMemory(ctx);

        const char* s = NULL;
        JSValue json = JS_UNDEFINED;
        if (JS_IsObject(argv[i]) && !JS_IsNull(argv[i]) && !JS_IsFunction(ctx, argv[i])) {
            json = JS_JSONStringify(ctx, argv[i], JS_UNDEFINED, JS_UNDEFINED);
            if (!JS_IsException(json)) {
                s = JS_ToCString(ctx, json);
            } else {
                JSValue exc = JS_GetException(ctx); JS_FreeValue(ctx, exc);
                json = JS_UNDEFINED;
            }
        }
        if (!s) s = JS_ToCString(ctx, argv[i]);
        if (s) {
            int okp = sb_append(&buf, &cap, &pos, s, strlen(s));
            JS_FreeCString(ctx, s);
            JS_FreeValue(ctx, json);
            if (!okp) return JS_ThrowOutOfMemory(ctx);
        } else {
            JS_FreeValue(ctx, json);
        }
    }

    if (!buf) { buf = (char*)malloc(1); if (!buf) return JS_ThrowOutOfMemory(ctx); }
    buf[pos] = '\0';

    console_emit(state_of(ctx), level, buf);
    free(buf);
    return JS_UNDEFINED;
}

#define CONSOLE_FN(name, level) \
static JSValue js_console_##name(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) { \
    (void)this_val; \
    return js_console_output(ctx, argc, argv, level); \
}
CONSOLE_FN(log, "log")
CONSOLE_FN(warn, "warn")
CONSOLE_FN(error, "error")
CONSOLE_FN(info, "info")
CONSOLE_FN(debug, "debug")

/* 잡히지 않은 예외를 console.error 로 알린다. 스택이 있으면 함께 낸다.
   주의: 예전에는 타이머 콜백의 예외를 조용히 버려, 콜백 안의 오타가 "아무 일도 일어나지
   않음" 으로만 나타났다. 무엇이 실패했는지 알 길이 전혀 없었다. */
static void report_exception(JSContext* ctx, const char* where) {
    JSValue exc = JS_GetException(ctx);
    char* buf = NULL; size_t cap = 0, pos = 0;

    sb_append(&buf, &cap, &pos, where, strlen(where));
    sb_append(&buf, &cap, &pos, ": ", 2);

    const char* msg = JS_ToCString(ctx, exc);
    if (msg) { sb_append(&buf, &cap, &pos, msg, strlen(msg)); JS_FreeCString(ctx, msg); }

    if (JS_IsObject(exc)) {
        JSValue stk = JS_GetPropertyStr(ctx, exc, "stack");
        if (!JS_IsUndefined(stk) && !JS_IsException(stk)) {
            const char* s = JS_ToCString(ctx, stk);
            if (s && *s) {
                sb_append(&buf, &cap, &pos, "\n", 1);
                sb_append(&buf, &cap, &pos, s, strlen(s));
            }
            if (s) JS_FreeCString(ctx, s);
        }
        JS_FreeValue(ctx, stk);
    }
    JS_FreeValue(ctx, exc);

    if (buf) {
        buf[pos] = '\0';
        console_emit(state_of(ctx), "error", buf);
        free(buf);
    }
}

/* Unhandled Promise rejection → console.error 출력 */
static void promise_rejection_tracker(JSContext* ctx, JSValueConst promise,
    JSValueConst reason, bool is_handled, void* opaque)
{
    (void)promise; (void)opaque;
    if (is_handled) return;
    const char* msg = JS_ToCString(ctx, reason);
    if (msg) {
        char* buf = NULL; size_t cap = 0, pos = 0;
        sb_append(&buf, &cap, &pos, "Unhandled promise rejection: ", 28);
        sb_append(&buf, &cap, &pos, msg, strlen(msg));
        if (buf) { buf[pos] = '\0'; console_emit(state_of(ctx), "error", buf); free(buf); }
        JS_FreeCString(ctx, msg);
    }
}

static void install_console(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue console = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, console, "log",   JS_NewCFunction(ctx, js_console_log,   "log",   1));
    JS_SetPropertyStr(ctx, console, "warn",  JS_NewCFunction(ctx, js_console_warn,  "warn",  1));
    JS_SetPropertyStr(ctx, console, "error", JS_NewCFunction(ctx, js_console_error, "error", 1));
    JS_SetPropertyStr(ctx, console, "info",  JS_NewCFunction(ctx, js_console_info,  "info",  1));
    JS_SetPropertyStr(ctx, console, "debug", JS_NewCFunction(ctx, js_console_debug, "debug", 1));
    JS_SetPropertyStr(ctx, global, "console", console);
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  Timers — 최소 힙(가변 크기) + id 해시
 *
 *  주의: 예전 구현은 고정 배열 256칸을 선형 탐색했고, 가득 차면 setTimeout 이 조용히
 *    -1 을 돌려줬다(예외도 로그도 없다). 그리고 timer_poll 이 슬롯을 순회하면서
 *    콜백을 부르는 구조라, 콜백이 자기 자신을 clearInterval 하면 그 자리에서
 *    JS_FreeValue 가 돌아 <호출 중인 함수>가 해제됐다 — 전형적인 UAF 다.
 * ====================================================================== */

static void timer_destroy(JSContext* ctx, SCTimer* t) {
    JS_FreeValue(ctx, t->func);
    if (t->args) {
        for (int k = 0; k < t->n_args; k++) JS_FreeValue(ctx, t->args[k]);
        free(t->args);
    }
    free(t);
}

static uint32_t timer_hash(int id) {
    return (uint32_t)id * 2654435761u;
}

static int timer_map_grow(SCState* st, int want);

static void timer_map_put_raw(SCTimer** map, int cap, SCTimer* t) {
    uint32_t mask = (uint32_t)cap - 1;
    uint32_t i = timer_hash(t->id) & mask;
    while (map[i] && map[i] != TIMER_TOMB) i = (i + 1) & mask;
    map[i] = t;
}

static int timer_map_put(SCState* st, SCTimer* t) {
    if (!timer_map_grow(st, st->map_used + 1)) return 0;
    timer_map_put_raw(st->map, st->map_cap, t);
    st->map_len++;
    st->map_used++;
    return 1;
}

static int timer_map_grow(SCState* st, int want) {
    /* 주의: 적재율은 묘비까지 세어 잰다. 살아 있는 항목만 세면, 타이머를 쉼 없이 만들고
       지우는 프로그램에서 표가 묘비로 가득 차 탐사가 O(n) 이 된다 — 그래도 답은
       맞으므로 테스트로는 드러나지 않고 느려지기만 한다. */
    if (st->map_cap && want * 2 <= st->map_cap) return 1;
    /* 다시 심으면 묘비가 사라진다 — 새 크기는 <살아 있는> 항목 수로 잡는다.
       묘비만 많았다면 크기는 그대로 두고 표만 정리된다. */
    int need = st->map_len + 1;
    int ncap = st->map_cap ? st->map_cap : 64;
    while (need * 2 > ncap) ncap *= 2;
    SCTimer** nm = (SCTimer**)calloc(ncap, sizeof(SCTimer*));
    if (!nm) return 0;
    for (int i = 0; i < st->map_cap; i++) {
        SCTimer* t = st->map[i];
        if (t && t != TIMER_TOMB) timer_map_put_raw(nm, ncap, t);
    }
    free(st->map);
    st->map = nm;
    st->map_cap = ncap;
    st->map_used = st->map_len;
    return 1;
}

static SCTimer* timer_map_find(SCState* st, int id) {
    if (!st->map) return NULL;
    uint32_t mask = (uint32_t)st->map_cap - 1;
    uint32_t i = timer_hash(id) & mask;
    for (int n = 0; n < st->map_cap; n++) {
        SCTimer* t = st->map[i];
        if (!t) return NULL;
        if (t != TIMER_TOMB && t->id == id) return t;
        i = (i + 1) & mask;
    }
    return NULL;
}

static void timer_map_del(SCState* st, int id) {
    if (!st->map) return;
    uint32_t mask = (uint32_t)st->map_cap - 1;
    uint32_t i = timer_hash(id) & mask;
    for (int n = 0; n < st->map_cap; n++) {
        SCTimer* t = st->map[i];
        if (!t) return;
        if (t != TIMER_TOMB && t->id == id) { st->map[i] = TIMER_TOMB; st->map_len--; return; }
        i = (i + 1) & mask;
    }
}

static int timer_earlier(const SCTimer* a, const SCTimer* b) {
    if (a->fire_at != b->fire_at) return a->fire_at < b->fire_at;
    return a->seq < b->seq;
}

static int heap_push(SCState* st, SCTimer* t) {
    if (st->heap_len == st->heap_cap) {
        int ncap = st->heap_cap ? st->heap_cap * 2 : 32;
        SCTimer** nh = (SCTimer**)realloc(st->heap, ncap * sizeof(SCTimer*));
        if (!nh) return 0;
        st->heap = nh; st->heap_cap = ncap;
    }
    int i = st->heap_len++;
    st->heap[i] = t;
    while (i > 0) {
        int p = (i - 1) / 2;
        if (!timer_earlier(st->heap[i], st->heap[p])) break;
        SCTimer* tmp = st->heap[i]; st->heap[i] = st->heap[p]; st->heap[p] = tmp;
        i = p;
    }
    return 1;
}

static SCTimer* heap_pop(SCState* st) {
    if (st->heap_len == 0) return NULL;
    SCTimer* top = st->heap[0];
    st->heap[0] = st->heap[--st->heap_len];
    int i = 0;
    for (;;) {
        int l = i * 2 + 1, r = l + 1, m = i;
        if (l < st->heap_len && timer_earlier(st->heap[l], st->heap[m])) m = l;
        if (r < st->heap_len && timer_earlier(st->heap[r], st->heap[m])) m = r;
        if (m == i) break;
        SCTimer* tmp = st->heap[i]; st->heap[i] = st->heap[m]; st->heap[m] = tmp;
        i = m;
    }
    return top;
}

static int timer_add(SCState* st, JSValue func, int delay, int is_interval,
                     int n_args, JSValueConst* args) {
    JSContext* ctx = st->ctx;
    SCTimer* t = (SCTimer*)calloc(1, sizeof(SCTimer));
    if (!t) return -1;
    t->id = st->next_timer_id++;
    t->is_interval = is_interval;
    t->delay_ticks = ms_to_ticks(delay);
    t->fire_at = tick_now() + t->delay_ticks;
    t->seq = st->timer_seq++;
    t->func = JS_DupValue(ctx, func);
    if (n_args > 0 && args) {
        t->args = (JSValue*)malloc(sizeof(JSValue) * n_args);
        if (t->args) {
            t->n_args = n_args;
            for (int k = 0; k < n_args; k++) t->args[k] = JS_DupValue(ctx, args[k]);
        }
    }
    if (!timer_map_put(st, t) || !heap_push(st, t)) {
        timer_map_del(st, t->id);
        timer_destroy(ctx, t);
        return -1;
    }
    st->timer_count++;
    return t->id;
}

static void timer_remove(SCState* st, int id) {
    SCTimer* t = timer_map_find(st, id);
    if (!t || t->removed) return;
    /* 주의: 여기서 해제하지 않는다 — 콜백이 자기 자신을 지우는 중일 수 있다.
       표시만 남기고, 실제 해제는 폴 루프가 호출을 마친 뒤에 한다. */
    t->removed = 1;
    st->timer_count--;
}

static void timer_cleanup(SCState* st) {
    JSContext* ctx = st->ctx;
    for (int i = 0; i < st->heap_len; i++) timer_destroy(ctx, st->heap[i]);
    free(st->heap); st->heap = NULL; st->heap_len = st->heap_cap = 0;
    free(st->map); st->map = NULL; st->map_cap = st->map_len = st->map_used = 0;
    st->timer_count = 0;
}

/* 이 컨텍스트의 마이크로태스크를 모두 비운다. */
static int run_microtasks(JSContext* ctx) {
    JSRuntime* rt = JS_GetRuntime(ctx);
    JSContext* pctx = NULL;
    int n = 0;
    for (;;) {
        int r = JS_ExecutePendingJob(rt, &pctx);
        if (r <= 0) {
            if (r < 0 && pctx) report_exception(pctx, "Uncaught (in job)");
            if (r <= 0) break;
        }
        n++;
    }
    return n;
}

/* 기한이 지난 타이머를 발화한다. 발화 수를 돌려준다. */
static int timer_poll(SCState* st) {
    if (!st || st->heap_len == 0) return 0;
    JSContext* ctx = st->ctx;
    int fired = 0;
    /* 기준 시각을 한 번만 읽는다 — 0ms interval 이 같은 폴에서 무한히 재발화하지 않는다. */
    int64_t now = tick_now();

    while (st->heap_len > 0 && st->heap[0]->fire_at <= now) {
        SCTimer* t = heap_pop(st);
        if (t->removed) { timer_map_del(st, t->id); timer_destroy(ctx, t); continue; }

        /* 주의: 호출 전에 함수·인자를 복제한다. 콜백이 clearInterval(자기 id) 를 부르면
           표시만 남지만, 그래도 슬롯이 이 호출 도중 해제되지 않는다는 보장을 코드로
           명시해 둔다(D1). */
        JSValue fn = JS_DupValue(ctx, t->func);
        JSValue* av = NULL;
        if (t->n_args > 0) {
            av = (JSValue*)malloc(sizeof(JSValue) * t->n_args);
            if (av) for (int k = 0; k < t->n_args; k++) av[k] = JS_DupValue(ctx, t->args[k]);
        }

        JSValue ret = JS_Call(ctx, fn, JS_UNDEFINED, av ? t->n_args : 0, av);
        if (JS_IsException(ret)) report_exception(ctx, "Uncaught (in timer callback)");
        JS_FreeValue(ctx, ret);
        JS_FreeValue(ctx, fn);
        if (av) {
            for (int k = 0; k < t->n_args; k++) JS_FreeValue(ctx, av[k]);
            free(av);
        }
        fired++;

        /* 주의: 콜백 사이마다 마이크로태스크 체크포인트. 없으면 setTimeout(A);setTimeout(B)
           에서 A 가 만든 promise.then 이 B 뒤로 밀려 "A B m" 이 된다 — 브라우저·Node
           는 "A m B" 다. */
        run_microtasks(ctx);

        if (t->removed || !t->is_interval) {
            timer_map_del(st, t->id);
            if (!t->removed) st->timer_count--;
            timer_destroy(ctx, t);
        } else {
            t->fire_at = tick_now() + t->delay_ticks;
            t->seq = st->timer_seq++;
            if (!heap_push(st, t)) { timer_map_del(st, t->id); st->timer_count--; timer_destroy(ctx, t); }
        }
    }
    return fired;
}

/* 다음 타이머까지 남은 밀리초. 타이머가 없으면 -1. */
static int timer_next_delay_ms(SCState* st) {
    if (!st || st->heap_len == 0) return -1;
    int64_t d = st->heap[0]->fire_at - tick_now();
    if (d <= 0) return 0;
    double ms = ticks_to_ms(d);
    if (ms > 1000.0) ms = 1000.0;
    return (int)(ms + 0.5);
}

static JSValue timer_set(JSContext* ctx, int argc, JSValueConst* argv, int is_interval) {
    SCState* st = state_of(ctx);
    if (!st) return JS_ThrowInternalError(ctx, "timers not installed on this context");
    if (argc < 1) return JS_ThrowTypeError(ctx, "setTimeout requires a callback");
    if (JS_IsString(argv[0])) {
        /* 주의: 문자열 콜백(암묵적 eval)은 지원하지 않는다. 예전에는 undefined 를 돌려주고
           아무 일도 하지 않아, 코드를 옮겨온 사람이 원인을 찾지 못했다. */
        return JS_ThrowTypeError(ctx, "setTimeout/setInterval: string argument is not supported, pass a function");
    }
    if (!JS_IsFunction(ctx, argv[0]))
        return JS_ThrowTypeError(ctx, "setTimeout/setInterval: callback must be a function");

    int delay = 0;
    if (argc >= 2) {
        if (JS_ToInt32(ctx, &delay, argv[1])) return JS_EXCEPTION;
    }
    if (delay < 0) delay = 0;
    if (is_interval && delay < 1) delay = 1;

    int n_extra = argc > 2 ? argc - 2 : 0;
    int id = timer_add(st, argv[0], delay, is_interval, n_extra, n_extra > 0 ? &argv[2] : NULL);
    if (id < 0) return JS_ThrowOutOfMemory(ctx);
    return JS_NewInt32(ctx, id);
}

static JSValue js_setTimeout(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    return timer_set(ctx, argc, argv, 0);
}

static JSValue js_setInterval(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    return timer_set(ctx, argc, argv, 1);
}

static JSValue js_clearTimeout(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    SCState* st = state_of(ctx);
    if (!st) return JS_UNDEFINED;
    int id = 0;
    if (argc >= 1 && !JS_IsUndefined(argv[0]) && !JS_IsNull(argv[0])) {
        if (JS_ToInt32(ctx, &id, argv[0])) { JS_FreeValue(ctx, JS_GetException(ctx)); return JS_UNDEFINED; }
    }
    if (id > 0) timer_remove(st, id);
    return JS_UNDEFINED;
}

static void install_timers(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JS_SetPropertyStr(ctx, global, "setTimeout",    JS_NewCFunction(ctx, js_setTimeout,   "setTimeout",    2));
    JS_SetPropertyStr(ctx, global, "setInterval",   JS_NewCFunction(ctx, js_setInterval,  "setInterval",   2));
    JS_SetPropertyStr(ctx, global, "clearTimeout",  JS_NewCFunction(ctx, js_clearTimeout, "clearTimeout",  1));
    JS_SetPropertyStr(ctx, global, "clearInterval", JS_NewCFunction(ctx, js_clearTimeout, "clearInterval", 1));
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  fetch() — 비동기 (워커 스레드 = 네트워크 I/O, 메인 스레드 = JS resolve)
 *
 *  QuickJS 는 단일 스레드이므로, 워커 스레드에서는 WinHTTP 네트워크만 수행하고
 *  JS API 는 일절 호출하지 않는다. 완료된 결과(raw)는 락 보호 큐에 넣고,
 *  메인 스레드의 이벤트 루프가 fetch_drain() 으로 비우며 그 안에서만 resolve 한다.
 *
 *  ── 취소(AbortSignal) ────────────────────────────────────────────────
 *  fetch() 가 돌려주는 Promise 에 `__scFetchId`(정수)를 달아 두고,
 *  `__scFetchAbort(id)` 가 그 요청의 WinHTTP 핸들을 <메인 스레드에서> 닫는다.
 *  동기 모드 WinHTTP 의 취소는 그것이 유일한 길이다 — 진행 중이던
 *  WinHttpReceiveResponse / WinHttpReadData 가 곧바로 실패로 깨어난다.
 *
 *  주의: 다른 스레드에서 핸들을 닫아도 되는 까닭: 「취소 표시 + 핸들 회수」와
 *    「취소 확인 + 다음 WinHTTP 호출 시작」이 <같은 g_lock> 으로 직렬화된다.
 *    취소가 먼저면 워커는 그 뒤로 WinHTTP 를 한 번도 부르지 않고, 워커가 먼저면
 *    진행 중인 호출이 취소로 끊긴다. 핸들은 <가져가는 쪽이 NULL 로 만들어> 정확히
 *    한 번만 닫힌다.
 *  주의: job 은 참조 계수로 산다 — 대기(메인)·워커·취소자가 각각 하나씩 들고, 0 이 될 때
 *    비로소 free 된다. 그래서 늦게 끝난 워커가 해제된 job 을 만질 일이 없다.
 *  주의: 취소 뒤에 도착한 완료는 버리지 않고 그대로 큐에 올려 Promise 를 AbortError 로
 *    거절한다 — JS 래퍼가 이미 signal.reason 으로 거절했으면 그쪽에서 삼킨다.
 *
 *  ── WinHTTP 세션은 컨텍스트가 하나만 연다 ────────────────────────────
 *  주의: 예전에는 요청마다 WinHttpOpen 으로 세션을 새로 열었는데, 그 세션은 닫아도
 *    <커널 핸들을 하나 돌려주지 않는다>. 실측(2026-09-20): 요청 200회에 핸들이 정확히
 *    200개 늘었고 3초를 더 기다려도 그대로였다. 같은 루프를 세션 하나로 돌면 +1 이다.
 *    오래 도는 호스트에서는 fetch 횟수만큼 핸들이 새는 셈이었다.
 *    덤으로 프록시 자동 검색(WPAD)도 세션마다 한 번씩 치러, 요청 하나에 수백 ms~3초가
 *    얹히고 있었다. 세션을 공유하면 그 비용도 처음 한 번뿐이다.
 *  주의: 세션을 공유하면 WinHTTP 의 자동 쿠키 처리가 <그 컨텍스트 안에서> 이어진다.
 *    컨텍스트끼리는 여전히 갈라져 있다.
 *  주의: 세션은 취소가 건드리지 않는다 — 끊는 것은 요청·연결 핸들뿐이다. 세션은 그 컨텍스트의
 *    모든 요청을 조인한 뒤(QJS_Cleanup / rt_finalizer) 닫는다.
 *
 *  ── 기한 감시(워치독) ────────────────────────────────────────────────
 *  주의: WinHTTP 의 수신 타임아웃은 <멈춘 소켓에서 우리가 준 값을 지키지 않는다>.
 *    실측(2026-09-20): 300ms 를 줘도 3.1초, 1500ms 를 줘도 4.0초에 깨어났다. 그래서
 *    `fetch(url, { timeout: 300 })` 은 이름만 300ms 였고 전송은 그동안 계속 돌았다.
 *    취소 장치는 이미 있으니(핸들을 닫으면 동기 호출이 곧바로 깨어난다) <기한을 우리가
 *    재고> 만료되면 그 취소 경로를 부르면 된다. WinHttpSetTimeouts 는 그대로 둔다 —
 *    우리 스레드가 어떤 이유로 늦어도 결국 깨어나는 최후 보루다.
 *
 *  주의: 어떤 모양으로 세느냐 — 「컨텍스트마다 스레드 하나」를 골랐다.
 *    - job 마다 waitable timer: 요청마다 커널 핸들이 하나씩 생긴다. 바로 앞 커밋에서
 *      <요청당 핸들 누수>를 없앤 참이라 같은 것을 다시 들일 수 없다.
 *    - 프로세스 전역 스레드 하나: 가장 싸지만 <끝낼 자리가 없다>. DLL 이 내려갈 때
 *      스레드를 조인하는 것은 로더 락 때문에 금지라, 남은 스레드가 사라진 g_lock 을
 *      만질 위험이 남는다.
 *    - 컨텍스트마다 하나(이것): 끝내는 자리가 이미 있다 — QJS_Cleanup / rt_finalizer 가
 *      이 컨텍스트의 워커를 조인하는 바로 그 자리에서 함께 조인한다. 컨텍스트는 호스트당
 *      한둘이고 오래 살며, fetch 를 한 번도 안 쓰는 컨텍스트는 스레드를 만들지 않는다.
 *      (Socket\src\Net.HttpClient.pas 의 TSCHttpTimeoutScheduler 가 같은 선택이다 —
 *       클라이언트마다 하나, 가장 이른 기한까지만 잠든다.)
 *  주의: 자료구조는 <단순 연결 목록>이다. 힙이 아니다 — 한 컨텍스트의 동시 진행 요청은
 *    많아야 수십이라, 깨어날 때마다 전부 훑어도 최소 힙의 부기(슬롯 추적·sift)보다 싸다.
 *  주의: 진척은 목록을 건드리지 않는다. 워커는 wd_tick 만 갱신하고, 만료되어 깨어난 워치독이
 *    그 시각으로 <다시 재어> 아직이면 다시 잔다(게으른 재검사 — HttpClient 와 같다).
 *
 *  ── 기한의 뜻 ────────────────────────────────────────────────────────
 *    connectTimeout : 이름 해석 + 연결. 예전 그대로 WinHTTP 가 맡는다.
 *    timeout        : <무진척 기한>(idle) — 「이만큼 아무것도 못 받으면 끊는다」.
 *                     WinHTTP 의 수신 타임아웃과 같은 뜻이라, 느리지만 <계속 오고 있는>
 *                     전송은 아무리 오래 걸려도 끊기지 않는다.
 *    totalTimeout   : <총 기한> — fetch() 를 부른 때로부터 이만큼 지나면 진척과 무관하게
 *                     끊는다. 요청별 옵션으로만 둔다(컨텍스트 기본값을 두지 않는다 —
 *                     큰 다운로드는 오래 걸리는 것이 정상이라 전역 총 기한은 함정이다).
 *    응답 헤더가 오기 <전>에는 무진척 예산을 connectTimeout + timeout 으로 둔다.
 *    그 구간은 WinHTTP 가 해석·연결·송신을 각각 따로 재는 자리이고, 바닥 문제가 나는
 *    곳도 아니어서 우리가 조일 이유가 없다.
 *
 *  주의: 거절 이름은 <이유를 말해야 한다>: 사용자가 끊었으면 AbortError, 기한이 지났으면
 *    TimeoutError. AbortSignal.timeout(ms) 은 JS 층이 signal.reason(TimeoutError)으로
 *    거절하므로 네이티브가 덮어쓰지 않는다.
 * ====================================================================== */

#define SC_FETCH_DEFAULT_CONNECT_MS 10000
#define SC_FETCH_DEFAULT_RECEIVE_MS 30000

/* 한 바퀴에 처리하는 만료 개수. 넘치면 wait=0 으로 곧장 한 바퀴 더 돈다. */
#define SC_FETCH_WD_BATCH 32

typedef struct SCFetchJob {
    SCState* st;
    JSContext* ctx;
    volatile LONG refcnt;
    volatile LONG aborted;
    int  id;

    /* g_lock 보호 — 가져가는 쪽이 NULL 로 만든다(이중 닫기 방지).
       세션은 컨텍스트 것이라 여기 없다. */
    HINTERNET hConnect;
    HINTERNET hRequest;

    int connect_ms;
    int receive_ms;
    int total_ms;                    /* 0 = 총 기한 없음 */
    int no_redirect;   /* redirect:'manual' — WinHTTP 의 자동 따라가기를 끈다 */

    /* 워치독 — 전부 g_lock 보호. wd_armed 가 1 인 동안 워치독이 ref 를 하나 들고 있다. */
    struct SCFetchJob* wd_next;
    int   wd_armed;
    DWORD wd_tick;                   /* 마지막 진척 시각(GetTickCount) */
    DWORD wd_start;                  /* fetch() 를 부른 시각 */
    int   wd_budget_ms;              /* 지금 단계의 무진척 허용 시간. <=0 이면 무진척 기한 없음 */
    volatile LONG timed_out;         /* 1 = 취소의 원인이 기한 만료다 */
    volatile LONG timed_out_total;   /* 1 = 무진척이 아니라 <총 기한>이 지났다 */

    char* url;
    char* method;
    char* body;
    char* headers;
    JSValue resolve;
    JSValue reject;
    int status;
    char* resp_body;
    int resp_len;
    char* resp_headers;
    char* err_msg;   /* NULL 이면 성공 */
    int   err_abort; /* 1 = 취소로 끝났다 */

    struct SCFetchJob* live_next;
} SCFetchJob;

static void fetch_job_addref(SCFetchJob* job) {
    InterlockedIncrement(&job->refcnt);
}

/* 마지막 참조가 사라질 때만 실제로 해제한다. 주의: JSValue 는 여기서 건드리지 않는다 —
   워커 스레드에서도 불리기 때문이다(해제는 메인의 fetch_drain 이 한다). */
static void fetch_job_release(SCFetchJob* job) {
    if (InterlockedDecrement(&job->refcnt) != 0) return;
    free(job->url); free(job->method); free(job->body); free(job->headers);
    free(job->resp_body); free(job->resp_headers); free(job->err_msg);
    free(job);
}

/* 취소되지 않았으면 1. 주의: 이 검사와 취소자의 「표시 + 핸들 회수」가 같은 락으로
   직렬화되므로, 1 을 받은 뒤 시작한 호출은 <진행 중> 상태에서만 끊긴다. */
static int fetch_alive(SCFetchJob* job) {
    int ok;
    EnterCriticalSection(&g_lock);
    ok = !job->aborted;
    LeaveCriticalSection(&g_lock);
    return ok;
}

/* 새로 만든 핸들을 job 에 맡긴다. 이미 취소됐으면 여기서 닫고 0 을 돌려준다. */
static int fetch_publish(SCFetchJob* job, HINTERNET* slot, HINTERNET h) {
    int ok = 0;
    EnterCriticalSection(&g_lock);
    if (!job->aborted) { *slot = h; ok = 1; }
    LeaveCriticalSection(&g_lock);
    if (!ok) WinHttpCloseHandle(h);
    return ok;
}

/* 아직 남아 있는 핸들을 전부 가져온다(가져간 자리는 NULL). 닫기는 락 밖에서 한다 —
   WinHttpCloseHandle 이 진행 중인 호출이 깨어날 때까지 기다릴 수 있기 때문이다. */
static void fetch_take_handles(SCFetchJob* job, HINTERNET* hc, HINTERNET* hr) {
    EnterCriticalSection(&g_lock);
    *hr = job->hRequest; job->hRequest = NULL;
    *hc = job->hConnect; job->hConnect = NULL;
    LeaveCriticalSection(&g_lock);
}

static void fetch_close_handles(HINTERNET hc, HINTERNET hr) {
    if (hr) WinHttpCloseHandle(hr);
    if (hc) WinHttpCloseHandle(hc);
}

/* ── 기한 감시(워치독) ───────────────────────────────────────────────── */

/* 이 job 에 남은 시간(ms). 이미 지났으면 0, 기한이 없으면 -1.
   ATOTAL 이 있으면 「총 기한 쪽이 먼저다」를 1/0 으로 돌려준다. 주의: g_lock 안에서만. */
static int fetch_wd_left(SCFetchJob* job, DWORD now, int* atotal) {
    int left = -1;
    int total_first = 0;

    if (job->wd_budget_ms > 0) {
        int used = (int)(DWORD)(now - job->wd_tick);   /* 뺄셈이 감싸므로 49일 경계도 안전 */
        left = job->wd_budget_ms - used;
        if (left < 0) left = 0;
    }
    if (job->total_ms > 0) {
        int used = (int)(DWORD)(now - job->wd_start);
        int rest = job->total_ms - used;
        if (rest < 0) rest = 0;
        if (left < 0 || rest < left) { left = rest; total_first = 1; }
    }
    if (atotal) *atotal = total_first;
    return left;
}

/* 목록에서 빼고 워치독 ref 를 놓는다. 주의: 뺀 쪽이 놓는다 — 그래야 정확히 한 번이다.
   호출자는 g_lock 을 들고 있어야 하고, 돌려받은 job 을 락 밖에서 release 한다. */
static SCFetchJob* fetch_wd_unlink_locked(SCState* st, SCFetchJob* job) {
    SCFetchJob** pp = &st->fetch_wd_list;
    while (*pp) {
        if (*pp == job) {
            *pp = job->wd_next;
            job->wd_next = NULL;
            job->wd_armed = 0;
            return job;
        }
        pp = &(*pp)->wd_next;
    }
    return NULL;
}

static DWORD WINAPI fetch_watchdog(LPVOID arg) {
    SCState* st = (SCState*)arg;
    HANDLE ev = (HANDLE)st->fetch_wd_event;

    /* 주의: 시험용 훅 — 「워치독이 늦게 끝나는 경우」를 재현한다. 멈춤 신호를 받고도 이만큼
       더 도는 스레드를 만들어, fetch_watchdog_stop 이 <정말 끝날 때까지> 기다리는지
       잰다. 기한이 있던 시절에는 이 지연이 그 기한을 넘기는 순간 닫힌 핸들과 해제된
       상태를 만졌다. 환경변수가 없으면 이 코드는 없는 것과 같다. */
    DWORD exit_delay = 0;
    {
        char b[16];
        DWORD n = GetEnvironmentVariableA("SC_QJS_FETCH_WD_EXIT_DELAY_MS", b, (DWORD)sizeof(b));
        if (n > 0 && n < sizeof(b)) exit_delay = (DWORD)strtoul(b, NULL, 10);
    }

    for (;;) {
        SCFetchJob* fired[SC_FETCH_WD_BATCH];
        HINTERNET hc[SC_FETCH_WD_BATCH], hr[SC_FETCH_WD_BATCH];
        int n = 0;
        DWORD wait = INFINITE;

        EnterCriticalSection(&g_lock);
        {
            DWORD now = GetTickCount();
            SCFetchJob* j = st->fetch_wd_list;
            while (j && n < SC_FETCH_WD_BATCH) {
                SCFetchJob* next = j->wd_next;
                int total_first = 0;
                int left = j->aborted ? 0 : fetch_wd_left(j, now, &total_first);

                if (left == 0) {
                    /* 만료 — 또는 이미 다른 이유로 끊긴 job(그때는 표시하지 않고 빼기만 한다). */
                    if (!j->aborted) {
                        j->aborted = 1;
                        j->timed_out = 1;
                        j->timed_out_total = total_first ? 1 : 0;
                    }
                    hr[n] = j->hRequest; j->hRequest = NULL;
                    hc[n] = j->hConnect; j->hConnect = NULL;
                    fired[n++] = fetch_wd_unlink_locked(st, j);
                }
                else
                if (left > 0 && (DWORD)left < wait) {
                    wait = (DWORD)left;
                }
                j = next;
            }
            if (n == SC_FETCH_WD_BATCH) wait = 0;   /* 아직 다 못 봤다 — 곧장 한 바퀴 더 */
        }
        LeaveCriticalSection(&g_lock);

        /* 주의: 핸들 닫기는 락 밖에서 — WinHttpCloseHandle 은 진행 중인 호출이 깨어날 때까지
           기다릴 수 있고, 그 워커가 g_lock 을 원하면 교착이다. */
        for (int i = 0; i < n; i++) {
            fetch_close_handles(hc[i], hr[i]);
            if (fired[i]) fetch_job_release(fired[i]);
        }

        if (st->fetch_wd_stop) break;
        WaitForSingleObject(ev, wait);
        if (st->fetch_wd_stop) break;
    }

    if (exit_delay) Sleep(exit_delay);

    /* 남은 항목의 ref 를 놓는다(정상 경로에서는 이미 비어 있다). */
    for (;;) {
        SCFetchJob* job = NULL;
        EnterCriticalSection(&g_lock);
        if (st->fetch_wd_list) job = fetch_wd_unlink_locked(st, st->fetch_wd_list);
        LeaveCriticalSection(&g_lock);
        if (!job) break;
        fetch_job_release(job);
    }
    return 0;
}

/* 첫 arm 때 스레드를 만든다. 주의: g_lock 밖에서 부른다(CreateThread 는 느릴 수 있다).
   메인 스레드(js_fetch)만 부르므로 경쟁이 없다. */
static int fetch_watchdog_start(SCState* st) {
    if (st->fetch_wd_thread) return 1;
    if (!st->fetch_wd_event) {
        st->fetch_wd_event = CreateEventW(NULL, FALSE, FALSE, NULL);   /* 자동 리셋 */
        if (!st->fetch_wd_event) return 0;
    }
    st->fetch_wd_stop = 0;
    st->fetch_wd_thread = CreateThread(NULL, 0, fetch_watchdog, st, 0, NULL);
    return st->fetch_wd_thread != NULL;
}

/* 이 컨텍스트의 워커를 모두 조인한 뒤에 부른다(QJS_Cleanup / rt_finalizer).
 *
 * 주의: <기한 없이> 기다린다. 예전에는 WaitForSingleObject(th, 5000) 이었는데, 5초가
 *   지나면 워치독이 <아직 도는 채로> CloseHandle(ev) 와 상태 해제로 넘어갔다 —
 *   워치독은 진입 때 붙잡은 ev 로 계속 기다리고 g_lock 안에서 st->fetch_wd_list 를
 *   읽으므로, 닫힌 핸들과 해제된 SCState 를 만진다. 관측된 적은 없지만 그 5초는
 *   「멈추지 않게 해 주는 장치」가 아니라 <멈춤을 훼손으로 바꾸는 장치>였다.
 *
 * 무한 대기가 <끝난다는 보장>은 이렇게 선다:
 *   ① 이 함수에 들어오기 전에 이 컨텍스트의 워커가 모두 조인돼 있다(호출 계약).
 *      그래서 워치독이 닫을 WinHTTP 핸들은 이미 놀고 있고 CloseHandle 이 막히지 않는다.
 *   ② stop 을 먼저 쓰고 SetEvent 한다. 워치독의 대기는 그 신호로 깨어나고, 깨어난 뒤
 *      바로 stop 을 본다. 자동 리셋 이벤트라 <대기에 들어가기 전에> 신호가 와도
 *      그 신호는 남아 있어 다음 대기가 즉시 돌아온다 — 신호를 놓치는 창이 없다.
 *   ③ 우리는 g_lock 을 <놓은 채> 기다린다. 워치독이 그 락을 기다리다 굶지 않는다.
 *
 * 참조계수로 「마지막 참조자가 정리」하는 길도 있었지만, 그러면 ev·스레드 핸들의 수명이
 * SCState 와 갈라져 <누가 언제 닫는가>가 코드 두 군데로 흩어진다. 여기서 확실히 조인하는
 * 편이 읽는 사람이 한 곳에서 다 볼 수 있다. */
static void fetch_watchdog_stop(SCState* st) {
    HANDLE th = (HANDLE)st->fetch_wd_thread;
    HANDLE ev = (HANDLE)st->fetch_wd_event;
    st->fetch_wd_thread = NULL;
    /* 주의: event 는 g_lock 안에서 떼어 낸다 — fetch_touch 가 락 안에서 그것을 집어 가므로,
       그러지 않으면 닫힌 핸들에 SetEvent 를 부를 수 있다. */
    if (g_lock_init) EnterCriticalSection(&g_lock);
    st->fetch_wd_event = NULL;
    if (g_lock_init) LeaveCriticalSection(&g_lock);
    InterlockedExchange(&st->fetch_wd_stop, 1);
    if (ev) SetEvent(ev);
    if (th) {
        WaitForSingleObject(th, INFINITE);
        CloseHandle(th);
    }
    if (ev) CloseHandle(ev);
}

/* 기한을 건다(job 이 live 목록에 오른 뒤, 워커에 넘기기 전에 부른다). */
static void fetch_wd_arm(SCFetchJob* job, int budget_ms) {
    SCState* st = job->st;
    HANDLE ev;
    if (!st->fetch_wd_thread) return;              /* 스레드를 못 만들었다 — WinHTTP 에 맡긴다 */
    if (budget_ms <= 0 && job->total_ms <= 0) return;

    fetch_job_addref(job);                         /* 워치독 ref */
    EnterCriticalSection(&g_lock);
    job->wd_tick = GetTickCount();
    job->wd_start = job->wd_tick;
    job->wd_budget_ms = budget_ms;
    job->wd_armed = 1;
    job->wd_next = st->fetch_wd_list;
    st->fetch_wd_list = job;
    ev = (HANDLE)st->fetch_wd_event;
    LeaveCriticalSection(&g_lock);
    if (ev) SetEvent(ev);
}

/* 끝난 job 을 목록에서 뺀다(워커 스레드). 이미 워치독이 가져갔으면 아무 일도 없다. */
static void fetch_wd_disarm(SCFetchJob* job) {
    SCFetchJob* got = NULL;
    if (!g_lock_init) return;
    EnterCriticalSection(&g_lock);
    if (job->wd_armed) got = fetch_wd_unlink_locked(job->st, job);
    LeaveCriticalSection(&g_lock);
    if (got) fetch_job_release(got);
}

/* 진척을 알린다(워커 스레드). ABUDGET_MS > 0 이면 단계가 바뀐 것이라 예산까지 바꾼다.
   주의: 예산이 <줄어드는> 전이(연결 → 수신)는 기한을 앞당기므로 워치독을 깨워야 한다.
     그냥 진척(ABUDGET_MS == 0)은 기한을 뒤로 미룰 뿐이라 깨우지 않는다 — 만료로 깨어난
     워치독이 새 wd_tick 으로 다시 재어 아직이면 다시 잔다(게으른 재검사). */
static void fetch_touch(SCFetchJob* job, int budget_ms) {
    HANDLE ev = NULL;
    if (!g_lock_init) return;
    EnterCriticalSection(&g_lock);
    job->wd_tick = GetTickCount();
    if (budget_ms > 0 && budget_ms != job->wd_budget_ms) {
        job->wd_budget_ms = budget_ms;
        ev = (HANDLE)job->st->fetch_wd_event;
    }
    LeaveCriticalSection(&g_lock);
    if (ev) SetEvent(ev);
}

/* 이 컨텍스트의 WinHTTP 세션. 없으면 만든다(락 밖에서 만들고 넣을 때만 잠근다 —
   WinHttpOpen 이 프록시 검색으로 수 초를 쓸 수 있어 락 안에서 부르면 안 된다). */
static HINTERNET fetch_session(SCState* st) {
    HINTERNET h;
    EnterCriticalSection(&g_lock);
    h = (HINTERNET)st->http_session;
    LeaveCriticalSection(&g_lock);
    if (h) return h;

    HINTERNET made = WinHttpOpen(L"lumiquickjs/1.0", WINHTTP_ACCESS_TYPE_DEFAULT_PROXY,
        WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
    if (!made) return NULL;

    EnterCriticalSection(&g_lock);
    if (st->http_session) {
        h = (HINTERNET)st->http_session;   /* 다른 워커가 먼저 넣었다 */
    } else {
        st->http_session = made;
        h = made;
        made = NULL;
    }
    LeaveCriticalSection(&g_lock);
    if (made) WinHttpCloseHandle(made);
    return h;
}

/* 모든 요청을 조인한 뒤에만 부른다. */
static void fetch_session_close(SCState* st) {
    HINTERNET h;
    if (!g_lock_init) return;
    EnterCriticalSection(&g_lock);
    h = (HINTERNET)st->http_session;
    st->http_session = NULL;
    LeaveCriticalSection(&g_lock);
    if (h) WinHttpCloseHandle(h);
}

/* 순수 네트워크 I/O — 워커 스레드에서 실행. JS API 호출 금지. */
static void fetch_network(SCFetchJob* job) {
    URL_COMPONENTS uc;
    wchar_t host[256] = {0}, urlpath[2048] = {0};
    wchar_t* wurl = NULL;
    HINTERNET hSession = NULL;
    HINTERNET hConnect = NULL;
    HINTERNET hRequest = NULL;
    DWORD body_len = 0;
    BOOL ok = FALSE;
    char* resp = NULL;
    DWORD total = 0, avail = 0, nread = 0;
    int read_failed = 0;

    if (!fetch_alive(job)) goto cancelled;

    wurl = utf8_to_wide(job->url);
    memset(&uc, 0, sizeof(uc));
    uc.dwStructSize = sizeof(uc);
    uc.lpszHostName = host; uc.dwHostNameLength = 256;
    uc.lpszUrlPath = urlpath; uc.dwUrlPathLength = 2048;

    if (!wurl || !WinHttpCrackUrl(wurl, 0, 0, &uc)) {
        free(wurl);
        job->err_msg = str_dup("fetch: invalid URL");
        goto cleanup;
    }

    hSession = fetch_session(job->st);
    if (!hSession) { free(wurl); job->err_msg = str_dup("fetch: WinHttpOpen failed"); goto cleanup; }
    if (!fetch_alive(job)) { free(wurl); goto cancelled; }

    hConnect = WinHttpConnect(hSession, host, uc.nPort, 0);
    if (!hConnect) {
        free(wurl);
        if (!fetch_alive(job)) goto cancelled;
        job->err_msg = str_dup("fetch: connect failed");
        goto cleanup;
    }
    if (!fetch_publish(job, &job->hConnect, hConnect)) { free(wurl); goto cancelled; }

    {
        DWORD flags = (uc.nScheme == INTERNET_SCHEME_HTTPS) ? WINHTTP_FLAG_SECURE : 0;
        wchar_t* wmethod = utf8_to_wide(job->method ? job->method : "GET");
        hRequest = WinHttpOpenRequest(hConnect, wmethod, urlpath, NULL,
            WINHTTP_NO_REFERER, WINHTTP_DEFAULT_ACCEPT_TYPES, flags);
        free(wmethod);
        free(wurl);
    }
    if (!hRequest) {
        if (!fetch_alive(job)) goto cancelled;
        job->err_msg = str_dup("fetch: request failed");
        goto cleanup;
    }
    if (!fetch_publish(job, &job->hRequest, hRequest)) goto cancelled;

    /* 해석·연결은 connect_ms, 송신·수신은 receive_ms. 요청별 값이 없으면 컨텍스트
       기본값, 그것도 없으면 SC_FETCH_DEFAULT_* (예전 하드코딩 값과 같다). */
    WinHttpSetTimeouts(hRequest, job->connect_ms, job->connect_ms, job->receive_ms, job->receive_ms);

    if (job->no_redirect) {
        DWORD feat = WINHTTP_DISABLE_REDIRECTS;
        WinHttpSetOption(hRequest, WINHTTP_OPTION_DISABLE_FEATURE, &feat, sizeof(feat));
    }

    if (job->headers) {
        wchar_t* wh = utf8_to_wide(job->headers);
        if (wh) { WinHttpAddRequestHeaders(hRequest, wh, (DWORD)-1, WINHTTP_ADDREQ_FLAG_ADD); free(wh); }
    }

    body_len = job->body ? (DWORD)strlen(job->body) : 0;
    if (!fetch_alive(job)) goto cancelled;
    ok = WinHttpSendRequest(hRequest, WINHTTP_NO_ADDITIONAL_HEADERS, 0,
        job->body ? (LPVOID)job->body : WINHTTP_NO_REQUEST_DATA, body_len, body_len, 0);
    if (ok) {
        /* 송신까지 끝났다 — 여기서부터가 「받고 있는가」를 재는 구간이라, 무진척 예산을
           connect+receive 에서 receive 로 좁힌다. 기한이 앞당겨지므로 워치독을 깨운다. */
        fetch_touch(job, job->receive_ms);
        if (!fetch_alive(job)) goto cancelled;
        ok = WinHttpReceiveResponse(hRequest, NULL);
    }

    if (!ok) {
        if (!fetch_alive(job)) goto cancelled;
        job->err_msg = str_dup("fetch: HTTP request failed");
        goto cleanup;
    }

    {
        DWORD sc = 0, sz = sizeof(sc);
        WinHttpQueryHeaders(hRequest, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, NULL, &sc, &sz, NULL);
        job->status = (int)sc;
    }

    /* 주의: 읽기 실패와 정상 종료(avail == 0)를 가른다. 예전에는 둘을 같이 break 해서,
       수신 타임아웃이나 연결 끊김으로 <잘린 응답>이 성공으로 나갔다 — 호출자는
       200 OK 에 반 토막 본문을 받고도 알 길이 없었다. */
    fetch_touch(job, 0);                 /* 헤더가 왔다 — 무진척 시계를 되감는다 */

    for (;;) {
        if (!fetch_alive(job)) goto cancelled;
        if (!WinHttpQueryDataAvailable(hRequest, &avail)) { read_failed = 1; break; }
        if (avail == 0) break;
        {
            char* tmp = (char*)realloc(resp, total + avail + 1);
            if (!tmp) { read_failed = 1; break; }
            resp = tmp;
        }
        if (!fetch_alive(job)) goto cancelled;
        if (!WinHttpReadData(hRequest, resp + total, avail, &nread)) { read_failed = 1; break; }
        if (nread == 0) break;
        total += nread;
        /* 주의: 한 덩어리라도 왔으면 진척이다 — 느리지만 <계속 오는> 전송은 timeout 이 아무리
           짧아도 끊기지 않는다. 끊기는 것은 「이만큼 아무것도 안 온」 전송뿐이다. */
        fetch_touch(job, 0);
    }
    if (!fetch_alive(job)) goto cancelled;
    if (read_failed) {
        job->status = 0;
        job->err_msg = str_dup("fetch: response read failed");
        goto cleanup;
    }

    if (resp) resp[total] = '\0';
    job->resp_body = resp;
    job->resp_len = (int)total;
    resp = NULL;

    {
        DWORD hdr_len = 0;
        WinHttpQueryHeaders(hRequest, WINHTTP_QUERY_RAW_HEADERS_CRLF, NULL, NULL, &hdr_len, NULL);
        if (hdr_len > 0) {
            wchar_t* hdr_buf = (wchar_t*)malloc(hdr_len);
            if (hdr_buf) {
                WinHttpQueryHeaders(hRequest, WINHTTP_QUERY_RAW_HEADERS_CRLF, NULL, hdr_buf, &hdr_len, NULL);
                job->resp_headers = wide_to_utf8(hdr_buf);
                free(hdr_buf);
            }
        }
    }
    goto cleanup;

cancelled:
    job->err_abort = 1;
    if (!job->err_msg) {
        job->err_msg = str_dup(job->timed_out
            ? (job->timed_out_total ? "fetch: total timeout exceeded" : "fetch: timed out")
            : "fetch: aborted");
    }
    free(job->resp_body); job->resp_body = NULL; job->resp_len = 0;
    free(job->resp_headers); job->resp_headers = NULL;
    job->status = 0;

cleanup:
    free(resp);
    {
        HINTERNET hc, hr;
        fetch_take_handles(job, &hc, &hr);
        fetch_close_handles(hc, hr);
    }
}

/* 완료 큐에 넣는다(워커 스레드에서도 불린다). 실패하면 0. */
static int fetch_push_done(SCFetchJob* job) {
    int ok = 0;
    SCState* st = job->st;
    EnterCriticalSection(&g_lock);
    if (st->fetch_done_len == st->fetch_done_cap) {
        int ncap = st->fetch_done_cap ? st->fetch_done_cap * 2 : 16;
        SCFetchJob** nb = (SCFetchJob**)realloc(st->fetch_done, ncap * sizeof(SCFetchJob*));
        if (nb) { st->fetch_done = nb; st->fetch_done_cap = ncap; }
    }
    if (st->fetch_done_len < st->fetch_done_cap) {
        st->fetch_done[st->fetch_done_len++] = job;
        ok = 1;
    }
    LeaveCriticalSection(&g_lock);
    return ok;
}

/* 살아 있는 목록에서 뺀다 — 이 뒤로는 취소 대상이 아니다. */
static void fetch_live_remove(SCState* st, SCFetchJob* job) {
    EnterCriticalSection(&g_lock);
    SCFetchJob** pp = &st->fetch_live;
    while (*pp) {
        if (*pp == job) { *pp = job->live_next; job->live_next = NULL; break; }
        pp = &(*pp)->live_next;
    }
    LeaveCriticalSection(&g_lock);
}

/* 네트워크를 수행하고 결과를 메인 스레드로 넘긴다(워커·동기폴백 공통).
   주의: push 를 active_fetch 감소보다 <먼저> 한다 — 이벤트 루프가 active 를 먼저 읽고
     완료 큐를 나중에 읽으므로, 이 순서라야 "둘 다 0" 을 잘못 보지 않는다. */
static void fetch_finish(SCFetchJob* job) {
    SCState* st = job->st;
    fetch_network(job);
    fetch_wd_disarm(job);
    fetch_live_remove(st, job);
    if (!fetch_push_done(job)) {
        /* 완료 큐 확장 실패(사실상 미발생). Promise 는 메인 소유라 settle 되지 못하고
           누수하지만, 계수는 정리해 이벤트 루프가 멈추지 않게 한다. */
        fetch_job_release(job);          /* 대기(메인) ref */
    }
    InterlockedDecrement(&st->active_fetch);
    fetch_job_release(job);              /* 워커 ref */
}

static DWORD WINAPI fetch_worker(LPVOID arg) {
    fetch_finish((SCFetchJob*)arg);
    return 0;
}

/* 살아 있는 요청 하나를 찾아 전송을 끊는다. 실제로 끊었으면 1.
   이미 끝났거나 모르는 id 면 0 — 완료 후 취소는 무해한 no-op 이다. */
static int fetch_abort_id(SCState* st, int id) {
    SCFetchJob* job = NULL;
    HINTERNET hc = NULL, hr = NULL;

    if (!g_lock_init) return 0;
    EnterCriticalSection(&g_lock);
    for (SCFetchJob* j = st->fetch_live; j; j = j->live_next) {
        if (j->id == id) { job = j; break; }
    }
    if (job) {
        InterlockedIncrement(&job->refcnt);   /* 핸들을 닫는 동안 job 이 사라지지 않게 */
        job->aborted = 1;
        hr = job->hRequest; job->hRequest = NULL;
        hc = job->hConnect; job->hConnect = NULL;
    }
    LeaveCriticalSection(&g_lock);
    if (!job) return 0;

    fetch_close_handles(hc, hr);
    fetch_job_release(job);
    return 1;
}

/* 이 컨텍스트의 진행 중인 요청을 전부 끊는다(컨텍스트·런타임 파괴 경로). */
static void fetch_abort_all(SCState* st) {
    if (!g_lock_init) return;
    for (;;) {
        int id = 0;
        EnterCriticalSection(&g_lock);
        for (SCFetchJob* j = st->fetch_live; j; j = j->live_next) {
            if (!j->aborted) { id = j->id; break; }
        }
        LeaveCriticalSection(&g_lock);
        if (!id) break;
        fetch_abort_id(st, id);
    }
}

/* 아직 settle 되지 않은 요청 수. 주의: active 를 <먼저>, 완료 큐를 <나중에> 읽는다 —
   워커가 push 후 decrement 하므로 이 순서라야 놓치지 않는다. */
static int fetch_pending(SCState* st) {
    if (!st) return 0;
    int active = (int)st->active_fetch;
    int queued = 0;
    if (g_lock_init) {
        EnterCriticalSection(&g_lock);
        queued = st->fetch_done_len;
        LeaveCriticalSection(&g_lock);
    }
    return active + queued;
}

/* 메인 스레드 전용 — 이 컨텍스트의 완료 큐를 비우고 Promise 를 settle 한다. */
static void fetch_drain(SCState* st) {
    if (!st || !g_lock_init) return;
    for (;;) {
        SCFetchJob* job = NULL;
        EnterCriticalSection(&g_lock);
        if (st->fetch_done_len > 0) job = st->fetch_done[--st->fetch_done_len];
        LeaveCriticalSection(&g_lock);
        if (!job) break;

        JSContext* ctx = job->ctx;
        if (job->err_msg) {
            JSValue err = JS_NewError(ctx);
            JS_SetPropertyStr(ctx, err, "message", JS_NewString(ctx, job->err_msg));
            /* 취소로 끝난 요청은 DOMException 과 같은 이름을 준다 — signal 없이 네이티브
               fetch 를 직접 쓴 쪽도 원인을 구분할 수 있어야 한다.
               주의: 끊긴 <이유>까지 이름으로 가른다: 사람이 끊었으면 AbortError, 기한이
                 지났으면 TimeoutError. 둘을 뭉뚱그리면 호출자가 재시도 여부를 정할 수 없다. */
            if (job->err_abort) {
                JS_SetPropertyStr(ctx, err, "name",
                    JS_NewString(ctx, job->timed_out ? "TimeoutError" : "AbortError"));
            }
            JSValue r = JS_Call(ctx, job->reject, JS_UNDEFINED, 1, (JSValueConst*)&err);
            JS_FreeValue(ctx, r);
            JS_FreeValue(ctx, err);
        } else {
            JSValue result = JS_NewObject(ctx);
            JS_SetPropertyStr(ctx, result, "status", JS_NewInt32(ctx, job->status));
            JS_SetPropertyStr(ctx, result, "ok", JS_NewBool(ctx, job->status >= 200 && job->status < 300));
            JS_SetPropertyStr(ctx, result, "body",
                job->resp_body ? JS_NewStringLen(ctx, job->resp_body, job->resp_len) : JS_NewString(ctx, ""));
            JS_SetPropertyStr(ctx, result, "headers", JS_NewString(ctx, job->resp_headers ? job->resp_headers : ""));
            JSValue r = JS_Call(ctx, job->resolve, JS_UNDEFINED, 1, (JSValueConst*)&result);
            JS_FreeValue(ctx, r);
            JS_FreeValue(ctx, result);
        }

        JS_FreeValue(ctx, job->resolve);
        JS_FreeValue(ctx, job->reject);
        job->resolve = JS_UNDEFINED;
        job->reject = JS_UNDEFINED;
        fetch_job_release(job);          /* 대기(메인) ref */
    }
}

static JSValue js_fetch(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    SCState* st = state_of(ctx);
    if (!st) return JS_ThrowInternalError(ctx, "fetch not installed on this context");
    if (argc < 1) return JS_ThrowTypeError(ctx, "fetch requires a URL");

    const char* url = JS_ToCString(ctx, argv[0]);
    if (!url) return JS_ThrowTypeError(ctx, "invalid URL");

    const char* method = NULL;
    const char* body = NULL;
    const char* headers = NULL;
    int connect_ms = st->fetch_connect_ms > 0 ? st->fetch_connect_ms : SC_FETCH_DEFAULT_CONNECT_MS;
    int receive_ms = st->fetch_receive_ms > 0 ? st->fetch_receive_ms : SC_FETCH_DEFAULT_RECEIVE_MS;
    int total_ms = 0;
    int no_redirect = 0;

    if (argc >= 2 && JS_IsObject(argv[1])) {
        JSValue v;
        v = JS_GetPropertyStr(ctx, argv[1], "method");
        if (JS_IsString(v)) method = JS_ToCString(ctx, v);
        JS_FreeValue(ctx, v);
        v = JS_GetPropertyStr(ctx, argv[1], "body");
        if (JS_IsString(v)) body = JS_ToCString(ctx, v);
        JS_FreeValue(ctx, v);
        v = JS_GetPropertyStr(ctx, argv[1], "headers");
        if (JS_IsString(v)) headers = JS_ToCString(ctx, v);
        JS_FreeValue(ctx, v);
        /* 요청별 타임아웃(ms). 0 이하·비숫자는 무시하고 기본값을 쓴다. */
        v = JS_GetPropertyStr(ctx, argv[1], "connectTimeout");
        if (JS_IsNumber(v)) { int32_t n = 0; if (!JS_ToInt32(ctx, &n, v) && n > 0) connect_ms = n; }
        JS_FreeValue(ctx, v);
        v = JS_GetPropertyStr(ctx, argv[1], "timeout");
        if (JS_IsNumber(v)) { int32_t n = 0; if (!JS_ToInt32(ctx, &n, v) && n > 0) receive_ms = n; }
        JS_FreeValue(ctx, v);
        /* 총 기한 — 진척과 무관하게 이만큼 지나면 끊는다(요청별 옵션만 둔다). */
        v = JS_GetPropertyStr(ctx, argv[1], "totalTimeout");
        if (JS_IsNumber(v)) { int32_t n = 0; if (!JS_ToInt32(ctx, &n, v) && n > 0) total_ms = n; }
        JS_FreeValue(ctx, v);
        /* redirect:'manual' — 3xx 를 따라가지 않고 그대로 돌려준다. 주의: JS 등급(FBPlugin.Js)이
           단계마다 호스트를 다시 검사하며 스스로 따라간다 — 자동으로 따라가면 붙인
           Authorization 이 허용하지 않은 호스트로 새어 나간다. */
        v = JS_GetPropertyStr(ctx, argv[1], "redirect");
        if (JS_IsString(v)) {
            const char* r = JS_ToCString(ctx, v);
            if (r) { no_redirect = (strcmp(r, "manual") == 0); JS_FreeCString(ctx, r); }
        }
        JS_FreeValue(ctx, v);
    }

    JSValue resolving[2];
    JSValue promise = JS_NewPromiseCapability(ctx, resolving);

    SCFetchJob* job = (SCFetchJob*)calloc(1, sizeof(SCFetchJob));
    if (!job) {
        JS_FreeValue(ctx, resolving[0]); JS_FreeValue(ctx, resolving[1]);
        JS_FreeValue(ctx, promise);
        JS_FreeCString(ctx, url);
        if (method) JS_FreeCString(ctx, method);
        if (body) JS_FreeCString(ctx, body);
        if (headers) JS_FreeCString(ctx, headers);
        return JS_ThrowOutOfMemory(ctx);
    }

    job->st = st;
    job->ctx = ctx;
    job->refcnt = 1;                     /* 대기(메인) ref — fetch_drain 이 놓는다 */
    job->connect_ms = connect_ms;
    job->receive_ms = receive_ms;
    job->total_ms = total_ms;
    job->no_redirect = no_redirect;
    job->url = str_dup(url);
    job->method = method ? str_dup(method) : NULL;
    job->body = body ? str_dup(body) : NULL;
    job->headers = headers ? str_dup(headers) : NULL;
    job->resolve = JS_DupValue(ctx, resolving[0]);
    job->reject = JS_DupValue(ctx, resolving[1]);

    JS_FreeValue(ctx, resolving[0]);
    JS_FreeValue(ctx, resolving[1]);
    JS_FreeCString(ctx, url);
    if (method) JS_FreeCString(ctx, method);
    if (body) JS_FreeCString(ctx, body);
    if (headers) JS_FreeCString(ctx, headers);

    /* 워커에 넘기기 <전에> 취소 목록에 올린다 — 스레드풀 큐에 있는 동안 abort 가
       오면 핸들이 생기기도 전에 표시만 남기고, 워커가 그것을 보고 곧장 물러난다. */
    EnterCriticalSection(&g_lock);
    if (st->fetch_next_id <= 0) st->fetch_next_id = 1;
    job->id = st->fetch_next_id++;
    job->live_next = st->fetch_live;
    st->fetch_live = job;
    LeaveCriticalSection(&g_lock);

    /* 취소 손잡이 — JS 래퍼가 이 id 로 __scFetchAbort() 를 부른다. */
    JS_DefinePropertyValueStr(ctx, promise, "__scFetchId",
        JS_NewInt32(ctx, job->id), JS_PROP_CONFIGURABLE);

    /* 기한을 건다. 응답 헤더가 오기 전까지는 예산을 connect+receive 로 둔다(위 주의: 참조).
       주의: 워커에 넘기기 <전>에 건다 — 스레드풀 큐에서 오래 대기해도 기한이 흐른다. */
    fetch_watchdog_start(st);
    fetch_wd_arm(job, connect_ms + receive_ms);

    InterlockedIncrement(&st->active_fetch);
    fetch_job_addref(job);               /* 워커 ref */
    if (!QueueUserWorkItem(fetch_worker, job, WT_EXECUTELONGFUNCTION)) {
        fetch_finish(job);               /* 스레드풀 큐잉 실패 — 동기 폴백 */
    }
    return promise;
}

/* __scFetchAbort(id) — 진행 중이면 전송을 끊고 true. 끝났거나 모르는 id 면 false. */
static JSValue js_fetch_abort(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    SCState* st = state_of(ctx);
    if (!st || argc < 1) return JS_FALSE;
    int32_t id = 0;
    if (JS_ToInt32(ctx, &id, argv[0])) return JS_EXCEPTION;
    if (id <= 0) return JS_FALSE;
    return JS_NewBool(ctx, fetch_abort_id(st, id));
}

static void install_fetch(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JS_SetPropertyStr(ctx, global, "fetch", JS_NewCFunction(ctx, js_fetch, "fetch", 2));
    JS_SetPropertyStr(ctx, global, "__scFetchAbort",
        JS_NewCFunction(ctx, js_fetch_abort, "__scFetchAbort", 1));
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  fs — file system (synchronous, Win32 API)
 * ====================================================================== */

/* 재귀 디렉토리 생성 (중간 경로까지) */
static void mkdirp_w(const wchar_t* path) {
    wchar_t tmp[SC_PATH_MAX];
    wcsncpy(tmp, path, SC_PATH_MAX - 1); tmp[SC_PATH_MAX - 1] = 0;
    size_t len = wcslen(tmp);
    if (len == 0) return;
    if (tmp[len - 1] == L'\\' || tmp[len - 1] == L'/') tmp[len - 1] = 0;
    for (wchar_t* p = tmp + 1; *p; p++) {
        if (*p == L'\\' || *p == L'/') {
            wchar_t c = *p; *p = 0;
            CreateDirectoryW(tmp, NULL);
            *p = c;
        }
    }
    CreateDirectoryW(tmp, NULL);
}

static JSValue js_fs_readFile(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_ThrowTypeError(ctx, "readFile: path required");
    const char* path = JS_ToCString(ctx, argv[0]);
    if (!path) return JS_ThrowTypeError(ctx, "readFile: path required");

    /* readFile(path, 'binary') → ArrayBuffer, 그 외 → UTF-8 문자열(BOM 제거) */
    int binary = 0;
    if (argc > 1 && JS_IsString(argv[1])) {
        const char* e = JS_ToCString(ctx, argv[1]);
        if (e) { binary = (strcmp(e, "binary") == 0); JS_FreeCString(ctx, e); }
    }

    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    HANDLE hFile = CreateFileW(wpath, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    free(wpath);
    if (hFile == INVALID_HANDLE_VALUE) return JS_ThrowReferenceError(ctx, "file not found");

    DWORD size = GetFileSize(hFile, NULL);
    if (size == INVALID_FILE_SIZE) { CloseHandle(hFile); return JS_ThrowReferenceError(ctx, "readFile: cannot get size"); }

    /* 빈 파일은 에러가 아니다 — 빈 결과를 돌려준다. */
    if (size == 0) {
        CloseHandle(hFile);
        if (binary) return JS_NewArrayBufferCopy(ctx, (const uint8_t*)"", 0);
        return JS_NewStringLen(ctx, "", 0);
    }

    char* buf = (char*)malloc(size + 1);
    if (!buf) { CloseHandle(hFile); return JS_ThrowOutOfMemory(ctx); }
    DWORD rd = 0;
    if (!ReadFile(hFile, buf, size, &rd, NULL)) { free(buf); CloseHandle(hFile); return JS_ThrowReferenceError(ctx, "readFile: read failed"); }
    CloseHandle(hFile);

    JSValue result;
    if (binary) {
        result = JS_NewArrayBufferCopy(ctx, (const uint8_t*)buf, rd);
    } else {
        buf[rd] = '\0';
        char* start = buf;
        if (rd >= 3 && (unsigned char)buf[0]==0xEF && (unsigned char)buf[1]==0xBB && (unsigned char)buf[2]==0xBF) start = buf + 3;
        result = JS_NewStringLen(ctx, start, rd - (DWORD)(start - buf));
    }
    free(buf);
    return result;
}

/* encoding helper: "utf8" (default, with BOM), "utf8-nobom"/"ascii"/"binary" */
static int parse_encoding(JSContext* ctx, int argc, JSValueConst* argv, int idx) {
    if (argc > idx && JS_IsString(argv[idx])) {
        const char* enc = JS_ToCString(ctx, argv[idx]);
        int r = 0;
        if (enc) {
            if (!strcmp(enc, "utf8-nobom") || !strcmp(enc, "ascii") || !strcmp(enc, "binary")) r = 1;
            JS_FreeCString(ctx, enc);
        }
        return r;
    }
    return 0; /* default: utf8 with BOM */
}

static const unsigned char UTF8_BOM[3] = { 0xEF, 0xBB, 0xBF };

static JSValue js_fs_writeFile(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_ThrowTypeError(ctx, "writeFile: path required");
    const char* path = JS_ToCString(ctx, argv[0]);
    if (!path) return JS_ThrowTypeError(ctx, "writeFile: path required");
    const char* content = (argc >= 2) ? JS_ToCString(ctx, argv[1]) : NULL;
    int enc = parse_encoding(ctx, argc, argv, 2);
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    HANDLE hFile = CreateFileW(wpath, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    free(wpath);
    if (hFile == INVALID_HANDLE_VALUE) { if (content) JS_FreeCString(ctx, content); return JS_ThrowReferenceError(ctx, "cannot create file"); }
    DWORD written = 0;
    if (enc == 0) { WriteFile(hFile, UTF8_BOM, 3, &written, NULL); }
    if (content) { WriteFile(hFile, content, (DWORD)strlen(content), &written, NULL); JS_FreeCString(ctx, content); }
    CloseHandle(hFile); return JS_UNDEFINED;
}

static JSValue js_fs_appendFile(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_ThrowTypeError(ctx, "appendFile: path required");
    const char* path = JS_ToCString(ctx, argv[0]);
    if (!path) return JS_ThrowTypeError(ctx, "appendFile: path required");
    const char* content = (argc >= 2) ? JS_ToCString(ctx, argv[1]) : NULL;
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    HANDLE hFile = CreateFileW(wpath, FILE_APPEND_DATA, 0, NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    free(wpath);
    if (hFile == INVALID_HANDLE_VALUE) { if (content) JS_FreeCString(ctx, content); return JS_ThrowReferenceError(ctx, "cannot open file"); }
    DWORD written = 0;
    if (content) { WriteFile(hFile, content, (DWORD)strlen(content), &written, NULL); JS_FreeCString(ctx, content); }
    CloseHandle(hFile); return JS_UNDEFINED;
}

static JSValue js_fs_exists(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_FALSE;
    const char* path = JS_ToCString(ctx, argv[0]); if (!path) return JS_FALSE;
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    DWORD attr = wpath ? GetFileAttributesW(wpath) : INVALID_FILE_ATTRIBUTES; free(wpath);
    return JS_NewBool(ctx, attr != INVALID_FILE_ATTRIBUTES);
}

static JSValue js_fs_isDir(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_FALSE;
    const char* path = JS_ToCString(ctx, argv[0]); if (!path) return JS_FALSE;
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    DWORD attr = wpath ? GetFileAttributesW(wpath) : INVALID_FILE_ATTRIBUTES; free(wpath);
    return JS_NewBool(ctx, attr != INVALID_FILE_ATTRIBUTES && (attr & FILE_ATTRIBUTE_DIRECTORY));
}

static JSValue js_fs_remove(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_UNDEFINED;
    const char* path = JS_ToCString(ctx, argv[0]); if (!path) return JS_UNDEFINED;
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    if (wpath) { DeleteFileW(wpath); free(wpath); }
    return JS_UNDEFINED;
}

static JSValue js_fs_mkdir(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_UNDEFINED;
    const char* path = JS_ToCString(ctx, argv[0]); if (!path) return JS_UNDEFINED;
    int recursive = 0;
    if (argc >= 2 && JS_IsObject(argv[1])) {
        JSValue rv = JS_GetPropertyStr(ctx, argv[1], "recursive");
        recursive = JS_ToBool(ctx, rv) > 0;
        JS_FreeValue(ctx, rv);
    }
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    if (wpath) {
        if (recursive) mkdirp_w(wpath);
        else CreateDirectoryW(wpath, NULL);
        free(wpath);
    }
    return JS_UNDEFINED;
}

static JSValue js_fs_readDir(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_NewArray(ctx);
    const char* path = JS_ToCString(ctx, argv[0]); if (!path) return JS_NewArray(ctx);
    char pattern[SC_PATH_MAX]; snprintf(pattern, sizeof(pattern), "%s\\*", path); JS_FreeCString(ctx, path);
    wchar_t* wp = utf8_to_wide(pattern); WIN32_FIND_DATAW fd;
    HANDLE hFind = wp ? FindFirstFileW(wp, &fd) : INVALID_HANDLE_VALUE; free(wp);
    JSValue arr = JS_NewArray(ctx); if (hFind == INVALID_HANDLE_VALUE) return arr;
    uint32_t idx = 0;
    do {
        if (wcscmp(fd.cFileName, L".") == 0 || wcscmp(fd.cFileName, L"..") == 0) continue;
        JSValue entry = JS_NewObject(ctx);
        char* name = wide_to_utf8(fd.cFileName);
        JS_SetPropertyStr(ctx, entry, "name", JS_NewString(ctx, name ? name : ""));
        JS_SetPropertyStr(ctx, entry, "isDir", JS_NewBool(ctx, (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0));
        JS_SetPropertyUint32(ctx, arr, idx++, entry);
        free(name);
    } while (FindNextFileW(hFind, &fd));
    FindClose(hFind); return arr;
}

static JSValue js_fs_fileSize(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_NewInt32(ctx, 0);
    const char* path = JS_ToCString(ctx, argv[0]); if (!path) return JS_NewInt32(ctx, 0);
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    HANDLE hFile = wpath ? CreateFileW(wpath, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL) : INVALID_HANDLE_VALUE;
    free(wpath);
    if (hFile == INVALID_HANDLE_VALUE) return JS_NewInt32(ctx, 0);
    LARGE_INTEGER li; li.QuadPart = 0; GetFileSizeEx(hFile, &li); CloseHandle(hFile);
    return JS_NewFloat64(ctx, (double)li.QuadPart);
}

static JSValue js_fs_stat(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_ThrowTypeError(ctx, "stat: path required");
    const char* path = JS_ToCString(ctx, argv[0]);
    if (!path) return JS_ThrowTypeError(ctx, "stat: path required");
    wchar_t* wpath = utf8_to_wide(path); JS_FreeCString(ctx, path);
    WIN32_FILE_ATTRIBUTE_DATA fad;
    BOOL ok = wpath && GetFileAttributesExW(wpath, GetFileExInfoStandard, &fad);
    free(wpath);
    if (!ok) return JS_ThrowReferenceError(ctx, "stat: file not found");

    LARGE_INTEGER sz; sz.HighPart = fad.nFileSizeHigh; sz.LowPart = fad.nFileSizeLow;
    int isDir = (fad.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
    ULARGE_INTEGER ft; ft.HighPart = fad.ftLastWriteTime.dwHighDateTime; ft.LowPart = fad.ftLastWriteTime.dwLowDateTime;
    double mtime = (double)((ft.QuadPart - 116444736000000000ULL) / 10000ULL);

    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "size", JS_NewFloat64(ctx, (double)sz.QuadPart));
    JS_SetPropertyStr(ctx, o, "isDirectory", JS_NewBool(ctx, isDir));
    JS_SetPropertyStr(ctx, o, "isFile", JS_NewBool(ctx, !isDir));
    JS_SetPropertyStr(ctx, o, "mtimeMs", JS_NewFloat64(ctx, mtime));
    return o;
}

static JSValue js_fs_copyFile(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 2) return JS_ThrowTypeError(ctx, "copyFile: src, dest required");
    const char* src = JS_ToCString(ctx, argv[0]);
    const char* dst = JS_ToCString(ctx, argv[1]);
    JSValue r = JS_TRUE;
    if (src && dst) {
        wchar_t* ws = utf8_to_wide(src); wchar_t* wd = utf8_to_wide(dst);
        if (!ws || !wd || !CopyFileW(ws, wd, FALSE)) r = JS_ThrowReferenceError(ctx, "copyFile: failed");
        free(ws); free(wd);
    }
    if (src) JS_FreeCString(ctx, src);
    if (dst) JS_FreeCString(ctx, dst);
    return r;
}

static JSValue js_fs_rename(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 2) return JS_ThrowTypeError(ctx, "rename: oldPath, newPath required");
    const char* a = JS_ToCString(ctx, argv[0]);
    const char* b = JS_ToCString(ctx, argv[1]);
    JSValue r = JS_TRUE;
    if (a && b) {
        wchar_t* wa = utf8_to_wide(a); wchar_t* wb = utf8_to_wide(b);
        if (!wa || !wb || !MoveFileExW(wa, wb, MOVEFILE_REPLACE_EXISTING)) r = JS_ThrowReferenceError(ctx, "rename: failed");
        free(wa); free(wb);
    }
    if (a) JS_FreeCString(ctx, a);
    if (b) JS_FreeCString(ctx, b);
    return r;
}

static void install_fs(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue fs = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, fs, "readFile",   JS_NewCFunction(ctx, js_fs_readFile,   "readFile",   1));
    JS_SetPropertyStr(ctx, fs, "writeFile",  JS_NewCFunction(ctx, js_fs_writeFile,  "writeFile",  2));
    JS_SetPropertyStr(ctx, fs, "appendFile", JS_NewCFunction(ctx, js_fs_appendFile, "appendFile", 2));
    JS_SetPropertyStr(ctx, fs, "exists",     JS_NewCFunction(ctx, js_fs_exists,     "exists",     1));
    JS_SetPropertyStr(ctx, fs, "isDir",      JS_NewCFunction(ctx, js_fs_isDir,      "isDir",      1));
    JS_SetPropertyStr(ctx, fs, "remove",     JS_NewCFunction(ctx, js_fs_remove,     "remove",     1));
    JS_SetPropertyStr(ctx, fs, "mkdir",      JS_NewCFunction(ctx, js_fs_mkdir,      "mkdir",      1));
    JS_SetPropertyStr(ctx, fs, "readDir",    JS_NewCFunction(ctx, js_fs_readDir,    "readDir",    1));
    JS_SetPropertyStr(ctx, fs, "fileSize",   JS_NewCFunction(ctx, js_fs_fileSize,   "fileSize",   1));
    JS_SetPropertyStr(ctx, fs, "stat",       JS_NewCFunction(ctx, js_fs_stat,       "stat",       1));
    JS_SetPropertyStr(ctx, fs, "copyFile",   JS_NewCFunction(ctx, js_fs_copyFile,   "copyFile",   2));
    JS_SetPropertyStr(ctx, fs, "rename",     JS_NewCFunction(ctx, js_fs_rename,     "rename",     2));
    JS_SetPropertyStr(ctx, global, "fs", fs);
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  path utilities
 * ====================================================================== */

static JSValue js_path_join(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    char result[SC_PATH_MAX] = {0};
    for (int i = 0; i < argc; i++) {
        const char* part = JS_ToCString(ctx, argv[i]); if (!part) continue;
        if (i == 0) strncpy(result, part, SC_PATH_MAX - 1);
        else { strncat(result, "\\", SC_PATH_MAX - strlen(result) - 1); strncat(result, part, SC_PATH_MAX - strlen(result) - 1); }
        JS_FreeCString(ctx, part);
    }
    return JS_NewString(ctx, result);
}

static JSValue js_path_resolve(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_NewString(ctx, "");
    const char* p = JS_ToCString(ctx, argv[0]); if (!p) return JS_NewString(ctx, "");
    wchar_t* wp = utf8_to_wide(p); JS_FreeCString(ctx, p);
    wchar_t full[SC_PATH_MAX] = {0};
    if (wp) GetFullPathNameW(wp, SC_PATH_MAX, full, NULL);
    free(wp);
    char* r = wide_to_utf8(full); JSValue result = JS_NewString(ctx, r ? r : ""); free(r);
    return result;
}

static JSValue js_path_basename(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_NewString(ctx, "");
    const char* p = JS_ToCString(ctx, argv[0]); if (!p) return JS_NewString(ctx, "");
    const char* last = strrchr(p, '\\'); if (!last) last = strrchr(p, '/');
    JSValue result = JS_NewString(ctx, last ? last + 1 : p); JS_FreeCString(ctx, p); return result;
}

static JSValue js_path_dirname(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_NewString(ctx, "");
    const char* p = JS_ToCString(ctx, argv[0]); if (!p) return JS_NewString(ctx, "");
    char buf[SC_PATH_MAX]; strncpy(buf, p, SC_PATH_MAX - 1); buf[SC_PATH_MAX-1] = '\0'; JS_FreeCString(ctx, p);
    char* last = strrchr(buf, '\\'); if (!last) last = strrchr(buf, '/');
    if (last) *last = '\0'; else buf[0] = '\0';
    return JS_NewString(ctx, buf);
}

static JSValue js_path_extname(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_NewString(ctx, "");
    const char* p = JS_ToCString(ctx, argv[0]); if (!p) return JS_NewString(ctx, "");
    const char* dot = strrchr(p, '.'); const char* sep = strrchr(p, '\\'); if (!sep) sep = strrchr(p, '/');
    JSValue result = (dot && (!sep || dot > sep)) ? JS_NewString(ctx, dot) : JS_NewString(ctx, "");
    JS_FreeCString(ctx, p); return result;
}

static JSValue js_path_isAbsolute(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_FALSE;
    const char* p = JS_ToCString(ctx, argv[0]); if (!p) return JS_FALSE;
    int abs = (p[0] == '\\' || p[0] == '/' || (p[0] && p[1] == ':'));
    JS_FreeCString(ctx, p); return JS_NewBool(ctx, abs);
}

static void install_path(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue p = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, p, "join",       JS_NewCFunction(ctx, js_path_join,       "join",       2));
    JS_SetPropertyStr(ctx, p, "resolve",    JS_NewCFunction(ctx, js_path_resolve,    "resolve",    1));
    JS_SetPropertyStr(ctx, p, "basename",   JS_NewCFunction(ctx, js_path_basename,   "basename",   1));
    JS_SetPropertyStr(ctx, p, "dirname",    JS_NewCFunction(ctx, js_path_dirname,    "dirname",    1));
    JS_SetPropertyStr(ctx, p, "extname",    JS_NewCFunction(ctx, js_path_extname,    "extname",    1));
    JS_SetPropertyStr(ctx, p, "isAbsolute", JS_NewCFunction(ctx, js_path_isAbsolute, "isAbsolute", 1));
    JS_SetPropertyStr(ctx, global, "path", p);
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  crypto
 * ====================================================================== */

/* DOMException 이 있으면 그것으로, 없으면 name 을 세운 Error 로 던진다. */
static JSValue throw_dom_exception(JSContext* ctx, const char* name, const char* msg) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue ctor = JS_GetPropertyStr(ctx, global, "DOMException");
    JSValue err;
    if (JS_IsFunction(ctx, ctor)) {
        JSValue args[2];
        args[0] = JS_NewString(ctx, msg);
        args[1] = JS_NewString(ctx, name);
        err = JS_CallConstructor(ctx, ctor, 2, (JSValueConst*)args);
        JS_FreeValue(ctx, args[0]); JS_FreeValue(ctx, args[1]);
    } else {
        err = JS_NewError(ctx);
        JS_SetPropertyStr(ctx, err, "message", JS_NewString(ctx, msg));
        JS_SetPropertyStr(ctx, err, "name", JS_NewString(ctx, name));
    }
    JS_FreeValue(ctx, ctor);
    JS_FreeValue(ctx, global);
    if (JS_IsException(err)) return err;
    return JS_Throw(ctx, err);
}

static JSValue js_crypto_getRandomValues(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_ThrowTypeError(ctx, "getRandomValues requires a TypedArray");
    int t = JS_GetTypedArrayType(argv[0]);
    if (t < 0) return JS_ThrowTypeError(ctx, "getRandomValues: argument is not an integer TypedArray");
    if (t == JS_TYPED_ARRAY_FLOAT16 || t == JS_TYPED_ARRAY_FLOAT32 || t == JS_TYPED_ARRAY_FLOAT64)
        return JS_ThrowTypeError(ctx, "getRandomValues: float TypedArray is not allowed");

    size_t off = 0, len = 0, bpe = 0;
    JSValue buf = JS_GetTypedArrayBuffer(ctx, argv[0], &off, &len, &bpe);
    if (JS_IsException(buf)) return buf;
    size_t total = 0;
    uint8_t* p = JS_GetArrayBuffer(ctx, &total, buf);
    JS_FreeValue(ctx, buf);
    if (!p) return JS_ThrowTypeError(ctx, "getRandomValues: detached buffer");

    /* 스펙 상한 — 넘으면 QuotaExceededError. */
    if (len > 65536)
        return throw_dom_exception(ctx, "QuotaExceededError",
            "getRandomValues: byteLength exceeds 65536");

    if (len > 0 && BCryptGenRandom(NULL, p + off, (ULONG)len, BCRYPT_USE_SYSTEM_PREFERRED_RNG) != 0)
        return JS_ThrowInternalError(ctx, "getRandomValues: BCryptGenRandom failed");

    /* 스펙대로 <같은 배열>을 돌려준다(체이닝 가능). */
    return JS_DupValue(ctx, argv[0]);
}

static JSValue js_crypto_randomUUID(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    unsigned char bytes[16];
    BCryptGenRandom(NULL, bytes, 16, BCRYPT_USE_SYSTEM_PREFERRED_RNG);
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    char uuid[37];
    snprintf(uuid, sizeof(uuid),
        "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
        bytes[0],bytes[1],bytes[2],bytes[3],bytes[4],bytes[5],bytes[6],bytes[7],
        bytes[8],bytes[9],bytes[10],bytes[11],bytes[12],bytes[13],bytes[14],bytes[15]);
    return JS_NewString(ctx, uuid);
}

static JSValue js_crypto_randomBytes(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    int n = 16; if (argc >= 1) JS_ToInt32(ctx, &n, argv[0]); if (n < 1) n = 1; if (n > 65536) n = 65536;
    unsigned char* buf = (unsigned char*)malloc(n);
    if (!buf) return JS_ThrowOutOfMemory(ctx);
    BCryptGenRandom(NULL, buf, n, BCRYPT_USE_SYSTEM_PREFERRED_RNG);
    char* hex = (char*)malloc(n * 2 + 1);
    if (!hex) { free(buf); return JS_ThrowOutOfMemory(ctx); }
    for (int i = 0; i < n; i++) snprintf(hex + i*2, 3, "%02x", buf[i]);
    free(buf);
    JSValue result = JS_NewString(ctx, hex); free(hex); return result;
}

static JSValue js_crypto_hash(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 2) return JS_ThrowTypeError(ctx, "crypto.hash(algorithm, data)");
    const char* algo = JS_ToCString(ctx, argv[0]);
    size_t data_len = 0; const char* data = JS_ToCStringLen(ctx, &data_len, argv[1]);
    if (!algo || !data) { if (algo) JS_FreeCString(ctx, algo); if (data) JS_FreeCString(ctx, data); return JS_UNDEFINED; }
    LPCWSTR alg_id = BCRYPT_SHA256_ALGORITHM;
    if (_stricmp(algo, "sha1") == 0) alg_id = BCRYPT_SHA1_ALGORITHM;
    else if (_stricmp(algo, "sha384") == 0) alg_id = BCRYPT_SHA384_ALGORITHM;
    else if (_stricmp(algo, "sha512") == 0) alg_id = BCRYPT_SHA512_ALGORITHM;
    else if (_stricmp(algo, "md5") == 0) alg_id = BCRYPT_MD5_ALGORITHM;
    JS_FreeCString(ctx, algo);
    BCRYPT_ALG_HANDLE hAlg = NULL; BCRYPT_HASH_HANDLE hHash = NULL;
    DWORD hash_len = 0, dummy = 0;
    BCryptOpenAlgorithmProvider(&hAlg, alg_id, NULL, 0);
    BCryptGetProperty(hAlg, BCRYPT_HASH_LENGTH, (PUCHAR)&hash_len, sizeof(hash_len), &dummy, 0);
    unsigned char* hash_buf = (unsigned char*)malloc(hash_len ? hash_len : 1);
    BCryptCreateHash(hAlg, &hHash, NULL, 0, NULL, 0, 0);
    BCryptHashData(hHash, (PUCHAR)data, (ULONG)data_len, 0);
    BCryptFinishHash(hHash, hash_buf, hash_len, 0);
    BCryptDestroyHash(hHash); BCryptCloseAlgorithmProvider(hAlg, 0);
    JS_FreeCString(ctx, data);
    char* hex = (char*)malloc(hash_len * 2 + 1);
    for (DWORD i = 0; i < hash_len; i++) snprintf(hex + i*2, 3, "%02x", hash_buf[i]);
    free(hash_buf);
    JSValue result = JS_NewString(ctx, hex); free(hex); return result;
}

static void install_crypto(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue c = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, c, "getRandomValues", JS_NewCFunction(ctx, js_crypto_getRandomValues, "getRandomValues", 1));
    JS_SetPropertyStr(ctx, c, "randomUUID",  JS_NewCFunction(ctx, js_crypto_randomUUID,  "randomUUID",  0));
    JS_SetPropertyStr(ctx, c, "randomBytes", JS_NewCFunction(ctx, js_crypto_randomBytes, "randomBytes", 1));
    JS_SetPropertyStr(ctx, c, "hash",        JS_NewCFunction(ctx, js_crypto_hash,        "hash",        2));
    JS_SetPropertyStr(ctx, global, "crypto", c);
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  TextEncoder / TextDecoder (WHATWG Encoding)
 *
 *  주의: JS 폴리필을 대신한다. 1MB 왕복이 761ms/501ms 걸리던 자리다. 폴리필은
 *    `typeof TextEncoder === 'undefined'` 를 보고 물러나므로, 이 설치는 반드시
 *    폴리필보다 <먼저> 일어나야 한다(QJS_InstallRuntime 이 그 순서를 보장한다).
 * ====================================================================== */

enum {
    SC_ENC_UTF8 = 0,
    SC_ENC_UTF16LE,
    SC_ENC_UTF16BE,
    SC_ENC_CP949,
    SC_ENC_CP1252,
    SC_ENC_CP932
};

static const char* enc_canonical_name(int enc) {
    switch (enc) {
        case SC_ENC_UTF16LE: return "utf-16le";
        case SC_ENC_UTF16BE: return "utf-16be";
        case SC_ENC_CP949:   return "euc-kr";
        case SC_ENC_CP1252:  return "windows-1252";
        case SC_ENC_CP932:   return "shift_jis";
        default:             return "utf-8";
    }
}

static UINT enc_codepage(int enc) {
    switch (enc) {
        case SC_ENC_CP949:  return 949;
        case SC_ENC_CP1252: return 1252;
        case SC_ENC_CP932:  return 932;
        default:            return CP_UTF8;
    }
}

/* 라벨을 표준화(소문자·양끝 공백 제거)해서 고른다. 모르는 라벨은 -1. */
static int enc_from_label(const char* label) {
    char buf[64];
    size_t n = 0;
    if (!label) return SC_ENC_UTF8;
    while (*label && (*label == ' ' || *label == '\t' || *label == '\n' || *label == '\r' || *label == '\f')) label++;
    while (*label && n < sizeof(buf) - 1) {
        char c = *label++;
        if (c >= 'A' && c <= 'Z') c = (char)(c - 'A' + 'a');
        buf[n++] = c;
    }
    while (n > 0 && (buf[n-1] == ' ' || buf[n-1] == '\t' || buf[n-1] == '\n' || buf[n-1] == '\r' || buf[n-1] == '\f')) n--;
    buf[n] = '\0';
    if (n == 0) return SC_ENC_UTF8;

    if (!strcmp(buf, "utf-8") || !strcmp(buf, "utf8") || !strcmp(buf, "unicode-1-1-utf-8") || !strcmp(buf, "unicode11utf8")) return SC_ENC_UTF8;
    if (!strcmp(buf, "utf-16") || !strcmp(buf, "utf-16le") || !strcmp(buf, "utf16") || !strcmp(buf, "utf16le")
        || !strcmp(buf, "ucs-2") || !strcmp(buf, "unicode") || !strcmp(buf, "unicodefeff") || !strcmp(buf, "iso-10646-ucs-2")) return SC_ENC_UTF16LE;
    if (!strcmp(buf, "utf-16be") || !strcmp(buf, "utf16be") || !strcmp(buf, "unicodefffe")) return SC_ENC_UTF16BE;
    if (!strcmp(buf, "euc-kr") || !strcmp(buf, "cp949") || !strcmp(buf, "windows-949") || !strcmp(buf, "korean")
        || !strcmp(buf, "ks_c_5601-1987") || !strcmp(buf, "ks_c_5601-1989") || !strcmp(buf, "ksc5601") || !strcmp(buf, "ksc_5601")
        || !strcmp(buf, "iso-ir-149")) return SC_ENC_CP949;
    if (!strcmp(buf, "windows-1252") || !strcmp(buf, "cp1252") || !strcmp(buf, "latin1") || !strcmp(buf, "iso-8859-1")
        || !strcmp(buf, "iso8859-1") || !strcmp(buf, "ascii") || !strcmp(buf, "us-ascii") || !strcmp(buf, "cp819")
        || !strcmp(buf, "x-cp1252") || !strcmp(buf, "l1")) return SC_ENC_CP1252;
    if (!strcmp(buf, "shift_jis") || !strcmp(buf, "shift-jis") || !strcmp(buf, "sjis") || !strcmp(buf, "ms932")
        || !strcmp(buf, "ms_kanji") || !strcmp(buf, "windows-31j") || !strcmp(buf, "cp932") || !strcmp(buf, "csshiftjis")
        || !strcmp(buf, "x-sjis")) return SC_ENC_CP932;
    return -1;
}

typedef struct SCDecoder {
    int enc;
    int fatal;
    int ignore_bom;
    int bom_done;
    /* UTF-8 증분 상태(WHATWG 디코더) */
    uint32_t cp;
    int needed;
    int seen;
    int lower;
    int upper;
    /* 이어붙일 바이트 / 대기 중인 상위 서로게이트 */
    uint8_t carry[8];
    int carry_len;
    int pend_hi;   /* -1 = 없음 */
} SCDecoder;

static JSClassDef sc_decoder_class_def;

static void sc_decoder_finalizer(JSRuntime* rt, JSValue val) {
    SCDecoder* d = (SCDecoder*)JS_GetOpaque(val, sc_qjs_class_id(rt, &sc_decoder_class_def));
    if (d) free(d);
}

static JSClassDef sc_decoder_class_def = {
    "TextDecoder",
    sc_decoder_finalizer,
    NULL, NULL, NULL
};

/* 코드포인트 하나를 UTF-8 로 덧붙인다. */
static int out_cp(char** buf, size_t* cap, size_t* pos, uint32_t cp) {
    char t[4];
    int n;
    if (cp < 0x80) { t[0] = (char)cp; n = 1; }
    else if (cp < 0x800) { t[0] = (char)(0xC0 | (cp >> 6)); t[1] = (char)(0x80 | (cp & 0x3F)); n = 2; }
    else if (cp < 0x10000) {
        t[0] = (char)(0xE0 | (cp >> 12)); t[1] = (char)(0x80 | ((cp >> 6) & 0x3F)); t[2] = (char)(0x80 | (cp & 0x3F)); n = 3;
    } else {
        t[0] = (char)(0xF0 | (cp >> 18)); t[1] = (char)(0x80 | ((cp >> 12) & 0x3F));
        t[2] = (char)(0x80 | ((cp >> 6) & 0x3F)); t[3] = (char)(0x80 | (cp & 0x3F)); n = 4;
    }
    return sb_append(buf, cap, pos, t, (size_t)n);
}

/* UTF-16 코드 유닛 하나를 처리해 UTF-8 로 낸다(서로게이트 짝 맞추기 포함). */
static int out_utf16_unit(SCDecoder* d, uint32_t u, char** buf, size_t* cap, size_t* pos, int fatal_err) {
    if (d->pend_hi >= 0) {
        if (u >= 0xDC00 && u <= 0xDFFF) {
            uint32_t cp = 0x10000 + (((uint32_t)d->pend_hi - 0xD800) << 10) + (u - 0xDC00);
            d->pend_hi = -1;
            return out_cp(buf, cap, pos, cp);
        }
        d->pend_hi = -1;
        if (fatal_err) return -1;
        if (!out_cp(buf, cap, pos, 0xFFFD)) return 0;
    }
    if (u >= 0xD800 && u <= 0xDBFF) { d->pend_hi = (int)u; return 1; }
    if (u >= 0xDC00 && u <= 0xDFFF) {
        if (fatal_err) return -1;
        return out_cp(buf, cap, pos, 0xFFFD);
    }
    return out_cp(buf, cap, pos, u);
}

/* WHATWG UTF-8 디코더(증분). 실패(fatal)면 -1. */
static int decode_utf8_chunk(SCDecoder* d, const uint8_t* src, size_t len,
                             char** buf, size_t* cap, size_t* pos) {
    size_t i = 0;
    while (i < len) {
        uint8_t b = src[i];
        if (d->needed == 0) {
            i++;
            if (b <= 0x7F) { if (!out_cp(buf, cap, pos, b)) return 0; continue; }
            if (b >= 0xC2 && b <= 0xDF) { d->needed = 1; d->cp = b & 0x1Fu; d->lower = 0x80; d->upper = 0xBF; continue; }
            if (b >= 0xE0 && b <= 0xEF) {
                d->lower = (b == 0xE0) ? 0xA0 : 0x80;
                d->upper = (b == 0xED) ? 0x9F : 0xBF;
                d->needed = 2; d->cp = b & 0x0Fu; continue;
            }
            if (b >= 0xF0 && b <= 0xF4) {
                d->lower = (b == 0xF0) ? 0x90 : 0x80;
                d->upper = (b == 0xF4) ? 0x8F : 0xBF;
                d->needed = 3; d->cp = b & 0x07u; continue;
            }
            if (d->fatal) return -1;
            if (!out_cp(buf, cap, pos, 0xFFFD)) return 0;
            continue;
        }
        if (b < (uint8_t)d->lower || b > (uint8_t)d->upper) {
            /* 잘못된 이어붙임 — 상태를 접고 <이 바이트를 다시 처리>한다. */
            d->cp = 0; d->needed = 0; d->seen = 0; d->lower = 0x80; d->upper = 0xBF;
            if (d->fatal) return -1;
            if (!out_cp(buf, cap, pos, 0xFFFD)) return 0;
            continue;
        }
        d->lower = 0x80; d->upper = 0xBF;
        d->cp = (d->cp << 6) | (uint32_t)(b & 0x3Fu);
        d->seen++;
        i++;
        if (d->seen == d->needed) {
            uint32_t cp = d->cp;
            d->cp = 0; d->needed = 0; d->seen = 0;
            if (!out_cp(buf, cap, pos, cp)) return 0;
        }
    }
    return 1;
}

static JSValue js_text_decoder_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    int enc = SC_ENC_UTF8;
    if (argc >= 1 && !JS_IsUndefined(argv[0])) {
        const char* label = JS_ToCString(ctx, argv[0]);
        if (!label) return JS_EXCEPTION;
        enc = enc_from_label(label);
        JS_FreeCString(ctx, label);
        if (enc < 0) return JS_ThrowRangeError(ctx, "TextDecoder: unsupported encoding label");
    }
    int fatal = 0, ignore_bom = 0;
    if (argc >= 2 && JS_IsObject(argv[1])) {
        JSValue v = JS_GetPropertyStr(ctx, argv[1], "fatal");
        fatal = JS_ToBool(ctx, v) > 0; JS_FreeValue(ctx, v);
        v = JS_GetPropertyStr(ctx, argv[1], "ignoreBOM");
        ignore_bom = JS_ToBool(ctx, v) > 0; JS_FreeValue(ctx, v);
    }

    JSValue proto = JS_GetPropertyStr(ctx, new_target, "prototype");
    if (JS_IsException(proto)) return proto;
    JSValue obj = JS_NewObjectProtoClass(ctx, proto, sc_qjs_class_id(JS_GetRuntime(ctx), &sc_decoder_class_def));
    JS_FreeValue(ctx, proto);
    if (JS_IsException(obj)) return obj;

    SCDecoder* d = (SCDecoder*)calloc(1, sizeof(SCDecoder));
    if (!d) { JS_FreeValue(ctx, obj); return JS_ThrowOutOfMemory(ctx); }
    d->enc = enc;
    d->fatal = fatal;
    d->ignore_bom = ignore_bom;
    d->lower = 0x80;
    d->upper = 0xBF;
    d->pend_hi = -1;
    JS_SetOpaque(obj, d);

    JS_SetPropertyStr(ctx, obj, "encoding", JS_NewString(ctx, enc_canonical_name(enc)));
    JS_SetPropertyStr(ctx, obj, "fatal", JS_NewBool(ctx, fatal));
    JS_SetPropertyStr(ctx, obj, "ignoreBOM", JS_NewBool(ctx, ignore_bom));
    return obj;
}

/* ArrayBuffer / TypedArray 의 바이트를 빌린다(복사하지 않는다). */
static const uint8_t* borrow_bytes(JSContext* ctx, JSValueConst v, size_t* plen) {
    *plen = 0;
    if (JS_IsArrayBuffer(v)) {
        size_t n = 0;
        uint8_t* p = JS_GetArrayBuffer(ctx, &n, v);
        if (!p) return NULL;
        *plen = n;
        return p;
    }
    size_t off = 0, len = 0, bpe = 0;
    JSValue buf = JS_GetTypedArrayBuffer(ctx, v, &off, &len, &bpe);
    if (JS_IsException(buf)) return NULL;
    size_t n = 0;
    uint8_t* p = JS_GetArrayBuffer(ctx, &n, buf);
    JS_FreeValue(ctx, buf);
    if (!p) return NULL;
    *plen = len;
    return p + off;
}

/* 레거시 코드페이지(949/1252/932)를 UTF-16 경유로 푼다. */
static int decode_legacy(SCDecoder* d, const uint8_t* src, size_t len, int stream,
                         char** buf, size_t* cap, size_t* pos) {
    UINT cp = enc_codepage(d->enc);
    size_t use = len;
    int keep = 0;
    if (stream && len > 0) {
        /* 꼬리가 잘린 멀티바이트 시퀀스면 다음 chunk 로 미룬다(최대 3바이트). */
        for (keep = 0; keep <= 3 && (size_t)keep <= len; keep++) {
            int n = (int)(len - keep);
            if (n == 0) break;
            if (MultiByteToWideChar(cp, MB_ERR_INVALID_CHARS, (const char*)src, n, NULL, 0) > 0) break;
        }
        if (keep > 3 || (size_t)keep > len) keep = 0;
        use = len - (size_t)keep;
    }

    if (use > 0) {
        DWORD flags = d->fatal ? MB_ERR_INVALID_CHARS : 0;
        int wlen = MultiByteToWideChar(cp, flags, (const char*)src, (int)use, NULL, 0);
        if (wlen <= 0) {
            if (d->fatal) return -1;
            wlen = MultiByteToWideChar(cp, 0, (const char*)src, (int)use, NULL, 0);
            if (wlen <= 0) return 1;
        }
        wchar_t* w = (wchar_t*)malloc((size_t)wlen * sizeof(wchar_t));
        if (!w) return 0;
        MultiByteToWideChar(cp, 0, (const char*)src, (int)use, w, wlen);
        for (int i = 0; i < wlen; i++) {
            int r = out_utf16_unit(d, (uint32_t)(uint16_t)w[i], buf, cap, pos, d->fatal);
            if (r <= 0) { free(w); return r; }
        }
        free(w);
    }

    d->carry_len = 0;
    if (keep > 0 && keep <= (int)sizeof(d->carry)) {
        memcpy(d->carry, src + use, (size_t)keep);
        d->carry_len = keep;
    }
    return 1;
}

static JSValue js_text_decoder_decode(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCDecoder* d = (SCDecoder*)JS_GetOpaque2(ctx, this_val, sc_qjs_class_id(JS_GetRuntime(ctx), &sc_decoder_class_def));
    if (!d) return JS_EXCEPTION;

    int stream = 0;
    if (argc >= 2 && JS_IsObject(argv[1])) {
        JSValue v = JS_GetPropertyStr(ctx, argv[1], "stream");
        stream = JS_ToBool(ctx, v) > 0;
        JS_FreeValue(ctx, v);
    }

    const uint8_t* in = NULL;
    size_t in_len = 0;
    if (argc >= 1 && !JS_IsUndefined(argv[0]) && !JS_IsNull(argv[0])) {
        in = borrow_bytes(ctx, argv[0], &in_len);
        if (!in && in_len == 0 && JS_HasException(ctx)) return JS_EXCEPTION;
    }

    /* 앞 chunk 에서 남은 바이트를 붙인다. */
    uint8_t* owned = NULL;
    const uint8_t* src = in;
    size_t len = in_len;
    if (d->carry_len > 0) {
        owned = (uint8_t*)malloc((size_t)d->carry_len + in_len + 1);
        if (!owned) return JS_ThrowOutOfMemory(ctx);
        memcpy(owned, d->carry, (size_t)d->carry_len);
        if (in_len) memcpy(owned + d->carry_len, in, in_len);
        len = (size_t)d->carry_len + in_len;
        src = owned;
        d->carry_len = 0;
    }

    /* BOM — 스트림의 맨 앞에서 한 번만 본다. */
    if (!d->bom_done) {
        size_t need = (d->enc == SC_ENC_UTF8) ? 3 : ((d->enc == SC_ENC_UTF16LE || d->enc == SC_ENC_UTF16BE) ? 2 : 0);
        if (need == 0) {
            d->bom_done = 1;
        } else if (len >= need) {
            if (!d->ignore_bom) {
                if (d->enc == SC_ENC_UTF8 && src[0] == 0xEF && src[1] == 0xBB && src[2] == 0xBF) { src += 3; len -= 3; }
                else if (d->enc == SC_ENC_UTF16LE && src[0] == 0xFF && src[1] == 0xFE) { src += 2; len -= 2; }
                else if (d->enc == SC_ENC_UTF16BE && src[0] == 0xFE && src[1] == 0xFF) { src += 2; len -= 2; }
            }
            d->bom_done = 1;
        } else if (stream) {
            /* 아직 판단할 바이트가 모자라다 — 다음 chunk 를 기다린다. */
            if (len > 0) { memcpy(d->carry, src, len); d->carry_len = (int)len; }
            free(owned);
            return JS_NewStringLen(ctx, "", 0);
        } else {
            d->bom_done = 1;
        }
    }

    char* buf = NULL;
    size_t cap = 0, pos = 0;
    int rc = 1;

    if (d->enc == SC_ENC_UTF8) {
        rc = decode_utf8_chunk(d, src, len, &buf, &cap, &pos);
        if (rc > 0 && !stream && d->needed != 0) {
            d->cp = 0; d->needed = 0; d->seen = 0; d->lower = 0x80; d->upper = 0xBF;
            if (d->fatal) rc = -1;
            else if (!out_cp(&buf, &cap, &pos, 0xFFFD)) rc = 0;
        }
    } else if (d->enc == SC_ENC_UTF16LE || d->enc == SC_ENC_UTF16BE) {
        size_t i = 0;
        int le = (d->enc == SC_ENC_UTF16LE);
        while (i + 1 < len) {
            uint32_t u = le ? (uint32_t)(src[i] | (src[i+1] << 8))
                            : (uint32_t)((src[i] << 8) | src[i+1]);
            rc = out_utf16_unit(d, u, &buf, &cap, &pos, d->fatal);
            if (rc <= 0) break;
            i += 2;
        }
        if (rc > 0) {
            size_t rest = len - i;
            if (stream) {
                if (rest > 0) { memcpy(d->carry, src + i, rest); d->carry_len = (int)rest; }
            } else {
                if (rest > 0 || d->pend_hi >= 0) {
                    d->pend_hi = -1;
                    if (d->fatal) rc = -1;
                    else if (!out_cp(&buf, &cap, &pos, 0xFFFD)) rc = 0;
                }
            }
        }
    } else {
        rc = decode_legacy(d, src, len, stream, &buf, &cap, &pos);
    }

    free(owned);

    if (rc <= 0) {
        free(buf);
        if (rc < 0) return JS_ThrowTypeError(ctx, "TextDecoder: the encoded data was not valid");
        return JS_ThrowOutOfMemory(ctx);
    }

    if (!stream) {
        /* 스트림이 끝났으니 상태를 초기화한다 — 같은 객체를 다시 쓸 수 있다. */
        d->bom_done = 0;
        d->carry_len = 0;
        d->pend_hi = -1;
        d->cp = 0; d->needed = 0; d->seen = 0; d->lower = 0x80; d->upper = 0xBF;
    }

    JSValue r = JS_NewStringLen(ctx, buf ? buf : "", pos);
    free(buf);
    return r;
}

/* 문자열을 <짝 없는 서로게이트가 없는> UTF-8 로 만든다. 호출자가 free. */
static char* encode_wellformed_utf8(JSContext* ctx, JSValueConst v, size_t* out_len) {
    size_t len = 0;
    const char* s = JS_ToCStringLen(ctx, &len, v);
    if (!s) return NULL;
    char* out = (char*)malloc(len + 1);
    if (!out) { JS_FreeCString(ctx, s); return NULL; }
    size_t j = 0;
    for (size_t i = 0; i < len; ) {
        unsigned char c = (unsigned char)s[i];
        /* 주의: QuickJS 는 짝 없는 서로게이트를 WTF-8(ED A0..BF xx)로 남긴다.
           WHATWG 는 U+FFFD 로 바꾸라고 한다 — 길이가 3바이트로 같아 제자리 치환된다. */
        if (c == 0xED && i + 2 < len && (unsigned char)s[i+1] >= 0xA0 && (unsigned char)s[i+1] <= 0xBF) {
            out[j++] = (char)0xEF; out[j++] = (char)0xBF; out[j++] = (char)0xBD;
            i += 3;
        } else {
            out[j++] = s[i++];
        }
    }
    out[j] = '\0';
    JS_FreeCString(ctx, s);
    *out_len = j;
    return out;
}

static JSValue js_text_encoder_encode(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1 || JS_IsUndefined(argv[0])) return JS_NewUint8ArrayCopy(ctx, (const uint8_t*)"", 0);
    size_t n = 0;
    char* u8 = encode_wellformed_utf8(ctx, argv[0], &n);
    if (!u8) return JS_EXCEPTION;
    JSValue r = JS_NewUint8ArrayCopy(ctx, (const uint8_t*)u8, n);
    free(u8);
    return r;
}

static JSValue js_text_encoder_encodeInto(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 2) return JS_ThrowTypeError(ctx, "encodeInto(source, destination)");
    size_t dst_len = 0;
    uint8_t* dst = JS_GetUint8Array(ctx, &dst_len, argv[1]);
    if (!dst) return JS_EXCEPTION;

    size_t n = 0;
    char* u8 = encode_wellformed_utf8(ctx, argv[0], &n);
    if (!u8) return JS_EXCEPTION;

    size_t written = 0;
    uint64_t read_units = 0;
    size_t i = 0;
    while (i < n) {
        unsigned char c = (unsigned char)u8[i];
        size_t seq = (c < 0x80) ? 1 : ((c & 0xE0) == 0xC0) ? 2 : ((c & 0xF0) == 0xE0) ? 3 : 4;
        if (written + seq > dst_len) break;
        memcpy(dst + written, u8 + i, seq);
        written += seq;
        i += seq;
        read_units += (seq == 4) ? 2 : 1;   /* UTF-16 코드 유닛 수 */
    }
    free(u8);

    JSValue r = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, r, "read", JS_NewInt64(ctx, (int64_t)read_units));
    JS_SetPropertyStr(ctx, r, "written", JS_NewInt64(ctx, (int64_t)written));
    return r;
}

static JSValue js_text_encoder_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    JSValue proto = JS_GetPropertyStr(ctx, new_target, "prototype");
    if (JS_IsException(proto)) return proto;
    JSValue obj = JS_NewObjectProto(ctx, proto);
    JS_FreeValue(ctx, proto);
    if (JS_IsException(obj)) return obj;
    JS_SetPropertyStr(ctx, obj, "encoding", JS_NewString(ctx, "utf-8"));
    return obj;
}

static void install_text_codec(JSContext* ctx) {
    JSRuntime* rt = JS_GetRuntime(ctx);
    JSClassID decoder_class_id = sc_qjs_class_id(rt, &sc_decoder_class_def);

    JSValue global = JS_GetGlobalObject(ctx);

    JSValue enc_proto = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, enc_proto, "encode",     JS_NewCFunction(ctx, js_text_encoder_encode,     "encode",     1));
    JS_SetPropertyStr(ctx, enc_proto, "encodeInto", JS_NewCFunction(ctx, js_text_encoder_encodeInto, "encodeInto", 2));
    JSValue enc_ctor = JS_NewCFunction2(ctx, (JSCFunction*)js_text_encoder_ctor, "TextEncoder", 0, JS_CFUNC_constructor, 0);
    /* 주의: JS_SetConstructor 가 ctor.prototype 을 <쓰기 금지>로 박는다. 그 뒤에
       JS_SetPropertyStr(…,"prototype",…) 를 또 부르면 TypeError 가 컨텍스트에 남아
       <다음 JS_Eval 이 엉뚱하게 실패한다> — 여기서는 참조만 놓는다. */
    JS_SetConstructor(ctx, enc_ctor, enc_proto);
    JS_FreeValue(ctx, enc_proto);
    JS_SetPropertyStr(ctx, global, "TextEncoder", enc_ctor);

    JSValue dec_proto = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, dec_proto, "decode", JS_NewCFunction(ctx, js_text_decoder_decode, "decode", 2));
    JS_SetClassProto(ctx, decoder_class_id, JS_DupValue(ctx, dec_proto));
    JSValue dec_ctor = JS_NewCFunction2(ctx, (JSCFunction*)js_text_decoder_ctor, "TextDecoder", 2, JS_CFUNC_constructor, 0);
    JS_SetConstructor(ctx, dec_ctor, dec_proto);
    JS_FreeValue(ctx, dec_proto);
    JS_SetPropertyStr(ctx, global, "TextDecoder", dec_ctor);

    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  process / os / child_process
 * ====================================================================== */

static JSValue js_process_cwd(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    wchar_t buf[SC_PATH_MAX]; GetCurrentDirectoryW(SC_PATH_MAX, buf);
    char* r = wide_to_utf8(buf); JSValue result = JS_NewString(ctx, r ? r : ""); free(r); return result;
}

static JSValue js_process_env_get(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_UNDEFINED;
    const char* name = JS_ToCString(ctx, argv[0]); if (!name) return JS_UNDEFINED;
    wchar_t* wname = utf8_to_wide(name); JS_FreeCString(ctx, name);
    wchar_t val[4096]; DWORD len = wname ? GetEnvironmentVariableW(wname, val, 4096) : 0;
    free(wname);
    if (len == 0) return JS_UNDEFINED;
    char* r = wide_to_utf8(val); JSValue result = JS_NewString(ctx, r ? r : ""); free(r); return result;
}

static JSValue js_process_stdout_write(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_FALSE;
    const char* s = JS_ToCString(ctx, argv[0]);
    if (s) {
        SCState* st = state_of(ctx);
        QJSConsoleCallback cb = (st && st->has_console_cb) ? st->console_cb : g_console_cb;
        if (cb) {
            console_emit(st, "log", s);
        } else {
            fputs(s, stdout);
        }
        JS_FreeCString(ctx, s);
    }
    return JS_TRUE;
}

static void install_process(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue p = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, p, "cwd", JS_NewCFunction(ctx, js_process_cwd, "cwd", 0));
    JS_SetPropertyStr(ctx, p, "platform", JS_NewString(ctx, "win32"));
    JS_SetPropertyStr(ctx, p, "arch", JS_NewString(ctx, SC_QJS_ARCH));
    JS_SetPropertyStr(ctx, p, "pid", JS_NewInt32(ctx, (int)GetCurrentProcessId()));
    JS_SetPropertyStr(ctx, p, "version", JS_NewString(ctx, "v1.0.0-sc"));
    JS_SetPropertyStr(ctx, p, "argv", JS_NewArray(ctx));

    JSValue env = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, env, "get", JS_NewCFunction(ctx, js_process_env_get, "get", 1));
    JS_SetPropertyStr(ctx, p, "env", env);

    JSValue stdout_obj = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, stdout_obj, "write", JS_NewCFunction(ctx, js_process_stdout_write, "write", 1));
    JS_SetPropertyStr(ctx, p, "stdout", stdout_obj);
    JSValue stderr_obj = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, stderr_obj, "write", JS_NewCFunction(ctx, js_process_stdout_write, "write", 1));
    JS_SetPropertyStr(ctx, p, "stderr", stderr_obj);

    JS_SetPropertyStr(ctx, global, "process", p);
    JS_FreeValue(ctx, global);
}

static JSValue js_os_hostname(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    wchar_t buf[256]; DWORD sz = 256; GetComputerNameW(buf, &sz);
    char* r = wide_to_utf8(buf); JSValue result = JS_NewString(ctx, r ? r : ""); free(r); return result;
}

static JSValue js_os_tmpdir(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    wchar_t buf[SC_PATH_MAX]; GetTempPathW(SC_PATH_MAX, buf);
    char* r = wide_to_utf8(buf); JSValue result = JS_NewString(ctx, r ? r : ""); free(r); return result;
}

static JSValue js_os_homedir(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    wchar_t buf[SC_PATH_MAX];
    DWORD len = GetEnvironmentVariableW(L"USERPROFILE", buf, SC_PATH_MAX);
    char* r = (len > 0) ? wide_to_utf8(buf) : NULL;
    JSValue result = JS_NewString(ctx, r ? r : ""); free(r); return result;
}

static JSValue js_os_arch(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    return JS_NewString(ctx, SC_QJS_ARCH);
}

static JSValue js_os_cpus(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    SYSTEM_INFO si; GetSystemInfo(&si);
    JSValue arr = JS_NewArray(ctx);
    for (DWORD i = 0; i < si.dwNumberOfProcessors; i++) {
        JSValue cpu = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, cpu, "model", JS_NewString(ctx, "unknown"));
        JS_SetPropertyStr(ctx, cpu, "speed", JS_NewInt32(ctx, 0));
        JS_SetPropertyUint32(ctx, arr, i, cpu);
    }
    return arr;
}

static JSValue js_os_totalmem(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    MEMORYSTATUSEX ms; ms.dwLength = sizeof(ms);
    GlobalMemoryStatusEx(&ms);
    return JS_NewFloat64(ctx, (double)ms.ullTotalPhys);
}

static JSValue js_os_freemem(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val; (void)argc; (void)argv;
    MEMORYSTATUSEX ms; ms.dwLength = sizeof(ms);
    GlobalMemoryStatusEx(&ms);
    return JS_NewFloat64(ctx, (double)ms.ullAvailPhys);
}

static void install_os(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "hostname", JS_NewCFunction(ctx, js_os_hostname, "hostname", 0));
    JS_SetPropertyStr(ctx, o, "tmpdir",   JS_NewCFunction(ctx, js_os_tmpdir,   "tmpdir",   0));
    JS_SetPropertyStr(ctx, o, "homedir",  JS_NewCFunction(ctx, js_os_homedir,  "homedir",  0));
    JS_SetPropertyStr(ctx, o, "arch",     JS_NewCFunction(ctx, js_os_arch,     "arch",     0));
    JS_SetPropertyStr(ctx, o, "cpus",     JS_NewCFunction(ctx, js_os_cpus,     "cpus",     0));
    JS_SetPropertyStr(ctx, o, "totalmem", JS_NewCFunction(ctx, js_os_totalmem, "totalmem", 0));
    JS_SetPropertyStr(ctx, o, "freemem",  JS_NewCFunction(ctx, js_os_freemem,  "freemem",  0));
    JS_SetPropertyStr(ctx, o, "platform", JS_NewString(ctx, "win32"));
    JS_SetPropertyStr(ctx, o, "EOL", JS_NewString(ctx, "\r\n"));
    JS_SetPropertyStr(ctx, global, "os", o);
    JS_FreeValue(ctx, global);
}

static JSValue js_cp_execSync(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_ThrowTypeError(ctx, "execSync: command required");
    const char* cmd = JS_ToCString(ctx, argv[0]);
    if (!cmd) return JS_ThrowTypeError(ctx, "execSync: invalid command");
    wchar_t* wcmd = utf8_to_wide(cmd);
    JS_FreeCString(ctx, cmd);
    if (!wcmd) return JS_ThrowOutOfMemory(ctx);

    FILE* pipe = _wpopen(wcmd, L"rb");
    free(wcmd);
    if (!pipe) return JS_ThrowReferenceError(ctx, "execSync: failed to start process");

    char* out = NULL; size_t len = 0;
    char buf[4096]; size_t n;
    while ((n = fread(buf, 1, sizeof(buf), pipe)) > 0) {
        char* nb = (char*)realloc(out, len + n + 1);
        if (!nb) { free(out); out = NULL; len = 0; break; }
        out = nb; memcpy(out + len, buf, n); len += n;
    }
    _pclose(pipe);

    JSValue result;
    if (out && len > 0) {
        /* 콘솔 출력은 OEM 코드페이지 — UTF-16 경유 UTF-8 로 변환(한글 보존) */
        int wlen = MultiByteToWideChar(CP_OEMCP, 0, out, (int)len, NULL, 0);
        if (wlen > 0) {
            wchar_t* w = (wchar_t*)malloc((wlen + 1) * sizeof(wchar_t));
            MultiByteToWideChar(CP_OEMCP, 0, out, (int)len, w, wlen);
            w[wlen] = 0;
            char* u8 = wide_to_utf8(w);
            free(w);
            result = JS_NewString(ctx, u8 ? u8 : "");
            free(u8);
        } else {
            result = JS_NewStringLen(ctx, out, (int)len);
        }
    } else {
        result = JS_NewString(ctx, "");
    }
    free(out);
    return result;
}

static void install_child_process(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue cp = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, cp, "execSync", JS_NewCFunction(ctx, js_cp_execSync, "execSync", 1));
    JS_SetPropertyStr(ctx, global, "child_process", cp);
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  모듈 해석 — 경로 유틸
 * ====================================================================== */

static void path_to_backslash(char* s) {
    for (; *s; s++) if (*s == '/') *s = '\\';
}

static int path_is_abs(const char* p) {
    if (!p || !*p) return 0;
    if (p[0] == '\\' || p[0] == '/') return 1;
    if (p[0] && p[1] == ':' && (p[2] == '\\' || p[2] == '/' || p[2] == '\0')) return 1;
    return 0;
}

static void path_dir_of(const char* p, char* out, size_t n) {
    strncpy(out, p ? p : "", n - 1); out[n - 1] = '\0';
    char* a = strrchr(out, '\\');
    char* b = strrchr(out, '/');
    char* last = (a > b) ? a : b;
    if (last) *last = '\0'; else out[0] = '\0';
}

static int path_full(const char* in, char* out, size_t n) {
    wchar_t* w = utf8_to_wide(in);
    if (!w) return 0;
    wchar_t full[SC_PATH_MAX] = {0};
    DWORD r = GetFullPathNameW(w, SC_PATH_MAX, full, NULL);
    free(w);
    if (r == 0 || r >= SC_PATH_MAX) return 0;
    char* u = wide_to_utf8(full);
    if (!u) return 0;
    strncpy(out, u, n - 1); out[n - 1] = '\0';
    free(u);
    return 1;
}

static int file_exists(const char* p) {
    wchar_t* w = utf8_to_wide(p); if (!w) return 0;
    DWORD a = GetFileAttributesW(w); free(w);
    return a != INVALID_FILE_ATTRIBUTES && !(a & FILE_ATTRIBUTE_DIRECTORY);
}

static int dir_exists(const char* p) {
    wchar_t* w = utf8_to_wide(p); if (!w) return 0;
    DWORD a = GetFileAttributesW(w); free(w);
    return a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_DIRECTORY) != 0;
}

static char* read_file_utf8(const char* path, int* out_len) {
    wchar_t* wpath = utf8_to_wide(path); if (!wpath) return NULL;
    HANDLE hFile = CreateFileW(wpath, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    free(wpath);
    if (hFile == INVALID_HANDLE_VALUE) return NULL;
    DWORD size = GetFileSize(hFile, NULL);
    if (size == INVALID_FILE_SIZE) { CloseHandle(hFile); return NULL; }
    char* buf = (char*)malloc(size + 1);
    if (!buf) { CloseHandle(hFile); return NULL; }
    DWORD rd = 0;
    if (size > 0 && !ReadFile(hFile, buf, size, &rd, NULL)) { free(buf); CloseHandle(hFile); return NULL; }
    CloseHandle(hFile); buf[rd] = '\0';
    char* start = buf;
    if (rd >= 3 && (unsigned char)buf[0]==0xEF && (unsigned char)buf[1]==0xBB && (unsigned char)buf[2]==0xBF) { start = buf + 3; rd -= 3; }
    if (start != buf) memmove(buf, start, rd + 1);
    if (out_len) *out_len = (int)rd;
    return buf;
}

/* 이미 모듈 확장자가 붙어 있는가. 주의: .mjs 뒤에 .js 를 덧붙이지 않기 위한 판정이다. */
static int has_module_ext(const char* p) {
    size_t n = strlen(p);
    if (n > 4 && _stricmp(p + n - 4, ".mjs") == 0) return 1;
    if (n > 4 && _stricmp(p + n - 4, ".cjs") == 0) return 1;
    if (n > 5 && _stricmp(p + n - 5, ".json") == 0) return 1;
    if (n > 3 && _stricmp(p + n - 3, ".js") == 0) return 1;
    return 0;
}

static int ends_with_json(const char* p) {
    size_t n = strlen(p);
    return n > 5 && _stricmp(p + n - 5, ".json") == 0;
}

static int pkg_main_of(JSContext* ctx, const char* pkgdir, char* out, size_t n, int esm);

/* 파일 후보를 훑어 실제 경로를 out 에 채운다. 찾으면 1.
   esm: import 경로면 1, require 경로면 0 (package.json 조건 선택이 갈린다). */
static int resolve_as_file(JSContext* ctx, const char* base, char* out, size_t n, int esm) {
    static const char* exts[] = { ".js", ".mjs", ".cjs", ".json" };
    char cand[SC_PATH_MAX];

    if (file_exists(base)) { strncpy(out, base, n - 1); out[n - 1] = '\0'; return 1; }

    if (!has_module_ext(base)) {
        for (int i = 0; i < 4; i++) {
            snprintf(cand, sizeof(cand), "%s%s", base, exts[i]);
            if (file_exists(cand)) { strncpy(out, cand, n - 1); out[n - 1] = '\0'; return 1; }
        }
    }

    if (dir_exists(base)) {
        if (pkg_main_of(ctx, base, out, n, esm)) return 1;
        for (int i = 0; i < 4; i++) {
            snprintf(cand, sizeof(cand), "%s\\index%s", base, exts[i]);
            if (file_exists(cand)) { strncpy(out, cand, n - 1); out[n - 1] = '\0'; return 1; }
        }
    }
    return 0;
}

/* package.json 의 exports/module/main 에서 진입 파일을 고른다.
   주의: import 와 require 는 고르는 차례가 다르다. 같게 두면 require('pkg') 가
   ESM 진입점(module 필드)을 집어 CommonJS 래퍼 안에서 평가하고,
   "SyntaxError: unsupported keyword: export" 가 난다 — 실측으로 걸렸다. */
static int pkg_main_of(JSContext* ctx, const char* pkgdir, char* out, size_t n, int esm) {
    char pj[SC_PATH_MAX];
    snprintf(pj, sizeof(pj), "%s\\package.json", pkgdir);
    int len = 0;
    char* src = read_file_utf8(pj, &len);
    if (!src) return 0;

    JSValue o = JS_ParseJSON(ctx, src, (size_t)len, pj);
    free(src);
    if (JS_IsException(o)) { JS_FreeValue(ctx, JS_GetException(ctx)); return 0; }

    char rel[SC_PATH_MAX];
    rel[0] = '\0';

    /* exports — 문자열이거나, "." 키가 문자열/조건부 객체 */
    JSValue ex = JS_GetPropertyStr(ctx, o, "exports");
    if (JS_IsString(ex)) {
        const char* s = JS_ToCString(ctx, ex);
        if (s) { strncpy(rel, s, sizeof(rel) - 1); rel[sizeof(rel)-1] = '\0'; JS_FreeCString(ctx, s); }
    } else if (JS_IsObject(ex)) {
        JSValue dot = JS_GetPropertyStr(ctx, ex, ".");
        JSValue pick = JS_IsUndefined(dot) ? JS_DupValue(ctx, ex) : JS_DupValue(ctx, dot);
        JS_FreeValue(ctx, dot);
        if (JS_IsString(pick)) {
            const char* s = JS_ToCString(ctx, pick);
            if (s) { strncpy(rel, s, sizeof(rel) - 1); rel[sizeof(rel)-1] = '\0'; JS_FreeCString(ctx, s); }
        } else if (JS_IsObject(pick)) {
            static const char* esm_keys[] = { "import", "module", "default", "require", "node" };
            static const char* cjs_keys[] = { "require", "node", "default", "import", "module" };
            const char** keys = esm ? esm_keys : cjs_keys;
            for (int i = 0; i < 5 && rel[0] == '\0'; i++) {
                JSValue v = JS_GetPropertyStr(ctx, pick, keys[i]);
                if (JS_IsString(v)) {
                    const char* s = JS_ToCString(ctx, v);
                    if (s) { strncpy(rel, s, sizeof(rel) - 1); rel[sizeof(rel)-1] = '\0'; JS_FreeCString(ctx, s); }
                } else if (JS_IsObject(v)) {
                    JSValue d = JS_GetPropertyStr(ctx, v, "default");
                    if (JS_IsString(d)) {
                        const char* s = JS_ToCString(ctx, d);
                        if (s) { strncpy(rel, s, sizeof(rel) - 1); rel[sizeof(rel)-1] = '\0'; JS_FreeCString(ctx, s); }
                    }
                    JS_FreeValue(ctx, d);
                }
                JS_FreeValue(ctx, v);
            }
        }
        JS_FreeValue(ctx, pick);
    }
    JS_FreeValue(ctx, ex);

    static const char* esm_fields[] = { "module", "main" };
    static const char* cjs_fields[] = { "main", "module" };
    const char** fields = esm ? esm_fields : cjs_fields;
    for (int i = 0; i < 2 && rel[0] == '\0'; i++) {
        JSValue v = JS_GetPropertyStr(ctx, o, fields[i]);
        if (JS_IsString(v)) {
            const char* s = JS_ToCString(ctx, v);
            if (s) { strncpy(rel, s, sizeof(rel) - 1); rel[sizeof(rel)-1] = '\0'; JS_FreeCString(ctx, s); }
        }
        JS_FreeValue(ctx, v);
    }
    JS_FreeValue(ctx, o);

    if (rel[0] == '\0') return 0;
    path_to_backslash(rel);

    char joined[SC_PATH_MAX], full[SC_PATH_MAX];
    snprintf(joined, sizeof(joined), "%s\\%s", pkgdir, rel);
    if (!path_full(joined, full, sizeof(full))) return 0;

    if (file_exists(full)) { strncpy(out, full, n - 1); out[n - 1] = '\0'; return 1; }
    /* main 이 확장자 없이 적혀 있거나 디렉터리를 가리키는 경우 */
    static const char* exts[] = { ".js", ".mjs", ".cjs", ".json" };
    char cand[SC_PATH_MAX];
    if (!has_module_ext(full)) {
        for (int i = 0; i < 4; i++) {
            snprintf(cand, sizeof(cand), "%s%s", full, exts[i]);
            if (file_exists(cand)) { strncpy(out, cand, n - 1); out[n - 1] = '\0'; return 1; }
        }
    }
    if (dir_exists(full)) {
        for (int i = 0; i < 4; i++) {
            snprintf(cand, sizeof(cand), "%s\\index%s", full, exts[i]);
            if (file_exists(cand)) { strncpy(out, cand, n - 1); out[n - 1] = '\0'; return 1; }
        }
    }
    return 0;
}

/* node_modules 를 위로 거슬러 올라가며 찾는다. */
static int resolve_bare(JSContext* ctx, const char* from_dir, const char* spec, char* out, size_t n, int esm) {
    char pkg[SC_PATH_MAX], sub[SC_PATH_MAX];
    const char* slash = strchr(spec, '/');
    if (spec[0] == '@' && slash) {
        const char* s2 = strchr(slash + 1, '/');
        size_t plen = s2 ? (size_t)(s2 - spec) : strlen(spec);
        if (plen >= sizeof(pkg)) return 0;
        memcpy(pkg, spec, plen); pkg[plen] = '\0';
        strncpy(sub, s2 ? s2 + 1 : "", sizeof(sub) - 1); sub[sizeof(sub)-1] = '\0';
    } else {
        size_t plen = slash ? (size_t)(slash - spec) : strlen(spec);
        if (plen >= sizeof(pkg)) return 0;
        memcpy(pkg, spec, plen); pkg[plen] = '\0';
        strncpy(sub, slash ? slash + 1 : "", sizeof(sub) - 1); sub[sizeof(sub)-1] = '\0';
    }
    path_to_backslash(pkg);
    path_to_backslash(sub);

    char dir[SC_PATH_MAX];
    strncpy(dir, from_dir && *from_dir ? from_dir : ".", sizeof(dir) - 1); dir[sizeof(dir)-1] = '\0';
    if (!path_full(dir, dir, sizeof(dir))) return 0;

    for (;;) {
        char pkgdir[SC_PATH_MAX];
        snprintf(pkgdir, sizeof(pkgdir), "%s\\node_modules\\%s", dir, pkg);
        if (dir_exists(pkgdir)) {
            if (sub[0] == '\0') {
                if (resolve_as_file(ctx, pkgdir, out, n, esm)) return 1;
            } else {
                char cand[SC_PATH_MAX];
                snprintf(cand, sizeof(cand), "%s\\%s", pkgdir, sub);
                char full[SC_PATH_MAX];
                if (path_full(cand, full, sizeof(full)) && resolve_as_file(ctx, full, out, n, esm)) return 1;
            }
        }
        char parent[SC_PATH_MAX];
        path_dir_of(dir, parent, sizeof(parent));
        if (parent[0] == '\0' || strcmp(parent, dir) == 0) break;
        strncpy(dir, parent, sizeof(dir) - 1); dir[sizeof(dir)-1] = '\0';
    }
    return 0;
}

/* 'fs' · 'path' · 'os' · 'child_process' · 'crypto' 는 같은 이름의 전역 객체로 잇는다.
   주의: 'node:' 접두어도 같은 것으로 본다 — 요즘 패키지는 그 형태로 적는다. */
static const char* builtin_global_name(const char* spec) {
    const char* s = spec;
    if (strncmp(s, "node:", 5) == 0) s += 5;
    if (!strcmp(s, "fs") || !strcmp(s, "path") || !strcmp(s, "os")
        || !strcmp(s, "child_process") || !strcmp(s, "crypto")) return s;
    return NULL;
}

static char* js_dup_cstr(JSContext* ctx, const char* s) {
    size_t n = strlen(s) + 1;
    char* p = (char*)js_malloc(ctx, n);
    if (p) memcpy(p, s, n);
    return p;
}

/* 이 컨텍스트의 기준 디렉터리(UTF-8). */
static void state_base_dir(SCState* st, char* out, size_t n) {
    const wchar_t* w = (st && st->script_dir) ? st->script_dir : g_script_dir;
    char* u = (w && *w) ? wide_to_utf8(w) : NULL;
    strncpy(out, u ? u : ".", n - 1);
    out[n - 1] = '\0';
    free(u);
}

/* import 지정자를 실제 파일 경로로 바꾼다. 찾지 못하면 최선의 추측을 돌려준다. */
static void resolve_specifier(JSContext* ctx, const char* base_dir, const char* spec, char* out, size_t n, int esm) {
    char joined[SC_PATH_MAX * 2], full[SC_PATH_MAX];

    if (path_is_abs(spec)) {
        strncpy(joined, spec, sizeof(joined) - 1); joined[sizeof(joined)-1] = '\0';
        path_to_backslash(joined);
        if (path_full(joined, full, sizeof(full)) && resolve_as_file(ctx, full, out, n, esm)) return;
        strncpy(out, full, n - 1); out[n - 1] = '\0';
        return;
    }

    int relative = (spec[0] == '.' && (spec[1] == '/' || spec[1] == '\\' ||
                   (spec[1] == '.' && (spec[2] == '/' || spec[2] == '\\'))));
    if (!relative) {
        /* 베어 지정자('pkg' · 'pkg/sub/file' · '@scope/pkg') — node_modules 를 먼저 본다. */
        if (resolve_bare(ctx, base_dir, spec, out, n, esm)) return;
    }

    snprintf(joined, sizeof(joined), "%s\\%s", base_dir, spec);
    path_to_backslash(joined);
    if (path_full(joined, full, sizeof(full)) && resolve_as_file(ctx, full, out, n, esm)) return;
    strncpy(out, full, n - 1); out[n - 1] = '\0';
}

/* ======================================================================
 *  ES module loader
 * ====================================================================== */

static char* module_normalize(JSContext* ctx, const char* base_name, const char* name, void* opaque) {
    (void)opaque;
    SCState* st = state_of(ctx);

    const char* bi = builtin_global_name(name);
    if (bi) return js_dup_cstr(ctx, bi);

    char base_dir[SC_PATH_MAX];
    if (base_name && (strchr(base_name, '\\') || strchr(base_name, '/'))) {
        path_dir_of(base_name, base_dir, sizeof(base_dir));
    } else {
        state_base_dir(st, base_dir, sizeof(base_dir));
    }

    char out[SC_PATH_MAX];
    resolve_specifier(ctx, base_dir, name, out, sizeof(out), 1);
    return js_dup_cstr(ctx, out);
}

static int builtin_module_init(JSContext* ctx, JSModuleDef* m) {
    JSValue nv = JS_GetModulePrivateValue(ctx, m);
    const char* gname = JS_ToCString(ctx, nv);
    JS_FreeValue(ctx, nv);
    if (!gname) return -1;

    JSValue global = JS_GetGlobalObject(ctx);
    JSValue obj = JS_GetPropertyStr(ctx, global, gname);
    JS_FreeValue(ctx, global);
    JS_FreeCString(ctx, gname);

    JS_SetModuleExport(ctx, m, "default", JS_DupValue(ctx, obj));

    JSPropertyEnum* tab = NULL;
    uint32_t len = 0;
    if (JS_IsObject(obj) && JS_GetOwnPropertyNames(ctx, &tab, &len, obj, JS_GPN_STRING_MASK | JS_GPN_ENUM_ONLY) == 0) {
        for (uint32_t i = 0; i < len; i++) {
            const char* pn = JS_AtomToCString(ctx, tab[i].atom);
            if (pn) {
                JSValue v = JS_GetProperty(ctx, obj, tab[i].atom);
                JS_SetModuleExport(ctx, m, pn, v);
                JS_FreeCString(ctx, pn);
            }
        }
        JS_FreePropertyEnum(ctx, tab, len);
    }
    JS_FreeValue(ctx, obj);
    return 0;
}

static JSModuleDef* make_builtin_module(JSContext* ctx, const char* gname) {
    JSModuleDef* m = JS_NewCModule(ctx, gname, builtin_module_init);
    if (!m) return NULL;
    JS_AddModuleExport(ctx, m, "default");

    JSValue global = JS_GetGlobalObject(ctx);
    JSValue obj = JS_GetPropertyStr(ctx, global, gname);
    JS_FreeValue(ctx, global);

    JSPropertyEnum* tab = NULL;
    uint32_t len = 0;
    if (JS_IsObject(obj) && JS_GetOwnPropertyNames(ctx, &tab, &len, obj, JS_GPN_STRING_MASK | JS_GPN_ENUM_ONLY) == 0) {
        for (uint32_t i = 0; i < len; i++) {
            const char* pn = JS_AtomToCString(ctx, tab[i].atom);
            if (pn) { JS_AddModuleExport(ctx, m, pn); JS_FreeCString(ctx, pn); }
        }
        JS_FreePropertyEnum(ctx, tab, len);
    }
    JS_FreeValue(ctx, obj);

    JS_SetModulePrivateValue(ctx, m, JS_NewString(ctx, gname));
    return m;
}

static int json_module_init(JSContext* ctx, JSModuleDef* m) {
    JSValue v = JS_GetModulePrivateValue(ctx, m);
    JS_SetModuleExport(ctx, m, "default", v);
    return 0;
}

static JSModuleDef* make_json_module(JSContext* ctx, const char* path, const char* src, int len) {
    JSValue v = JS_ParseJSON(ctx, src, (size_t)len, path);
    if (JS_IsException(v)) return NULL;
    JSModuleDef* m = JS_NewCModule(ctx, path, json_module_init);
    if (!m) { JS_FreeValue(ctx, v); return NULL; }
    JS_AddModuleExport(ctx, m, "default");
    JS_SetModulePrivateValue(ctx, m, v);
    return m;
}

static int attrs_want_json(JSContext* ctx, JSValueConst attributes) {
    if (!JS_IsObject(attributes)) return 0;
    JSValue t = JS_GetPropertyStr(ctx, attributes, "type");
    int r = 0;
    if (JS_IsString(t)) {
        const char* s = JS_ToCString(ctx, t);
        if (s) { r = (strcmp(s, "json") == 0); JS_FreeCString(ctx, s); }
    }
    JS_FreeValue(ctx, t);
    return r;
}

static int module_check_attrs(JSContext* ctx, void* opaque, JSValueConst attributes) {
    (void)opaque;
    if (!JS_IsObject(attributes)) return 0;
    JSValue t = JS_GetPropertyStr(ctx, attributes, "type");
    int ok = 1;
    if (!JS_IsUndefined(t)) {
        const char* s = JS_ToCString(ctx, t);
        ok = (s && strcmp(s, "json") == 0);
        if (s) JS_FreeCString(ctx, s);
    }
    JS_FreeValue(ctx, t);
    if (!ok) {
        JS_ThrowTypeError(ctx, "import attribute 'type' only supports \"json\"");
        return -1;
    }
    return 0;
}

static JSModuleDef* module_loader2(JSContext* ctx, const char* module_name, void* opaque, JSValueConst attributes) {
    (void)opaque;
    const char* bi = builtin_global_name(module_name);
    if (bi) return make_builtin_module(ctx, bi);

    int src_len = 0;
    char* src = read_file_utf8(module_name, &src_len);
    if (!src) { JS_ThrowReferenceError(ctx, "module not found: %s", module_name); return NULL; }

    if (attrs_want_json(ctx, attributes) || ends_with_json(module_name)) {
        JSModuleDef* m = make_json_module(ctx, module_name, src, src_len);
        free(src);
        return m;
    }

    JSValue func = JS_Eval(ctx, src, (size_t)src_len, module_name,
                           JS_EVAL_TYPE_MODULE | JS_EVAL_FLAG_COMPILE_ONLY);
    free(src);
    if (JS_IsException(func)) return NULL;
    QJS_SetImportMeta(ctx, func, 0);
    JSModuleDef* m = (JSModuleDef*)JS_VALUE_GET_PTR(func);
    JS_FreeValue(ctx, func);
    return m;
}

/* ======================================================================
 *  require()
 * ====================================================================== */

static JSValue* require_cache_find(SCState* st, const char* path) {
    for (int i = 0; i < st->req_len; i++)
        if (strcmp(st->req[i].path, path) == 0) return &st->req[i].module;
    return NULL;
}

static void require_cache_put(SCState* st, const char* path, JSValue module) {
    if (st->req_len == st->req_cap) {
        int ncap = st->req_cap ? st->req_cap * 2 : 16;
        SCRequireEntry* nb = (SCRequireEntry*)realloc(st->req, ncap * sizeof(SCRequireEntry));
        if (!nb) return;
        st->req = nb; st->req_cap = ncap;
    }
    st->req[st->req_len].path = str_dup(path);
    st->req[st->req_len].module = JS_DupValue(st->ctx, module);
    st->req_len++;
}

static void require_cache_cleanup(SCState* st) {
    for (int i = 0; i < st->req_len; i++) {
        free(st->req[i].path);
        JS_FreeValue(st->ctx, st->req[i].module);
    }
    free(st->req); st->req = NULL; st->req_len = st->req_cap = 0;
}

static void dir_stack_push(SCState* st, const char* dir) {
    if (st->dir_len == st->dir_cap) {
        int ncap = st->dir_cap ? st->dir_cap * 2 : 8;
        char** nb = (char**)realloc(st->dir_stack, ncap * sizeof(char*));
        if (!nb) return;
        st->dir_stack = nb; st->dir_cap = ncap;
    }
    st->dir_stack[st->dir_len++] = str_dup(dir);
}

static void dir_stack_pop(SCState* st) {
    if (st->dir_len > 0) free(st->dir_stack[--st->dir_len]);
}

static JSValue js_require(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    SCState* st = state_of(ctx);
    if (!st) return JS_ThrowInternalError(ctx, "require not installed on this context");
    if (argc < 1) return JS_ThrowTypeError(ctx, "require() needs a module name");
    const char* name = JS_ToCString(ctx, argv[0]);
    if (!name) return JS_ThrowTypeError(ctx, "require() argument must be a string");

    const char* bi = builtin_global_name(name);
    if (bi) {
        JSValue global = JS_GetGlobalObject(ctx);
        JSValue v = JS_GetPropertyStr(ctx, global, bi);
        JS_FreeValue(ctx, global);
        JS_FreeCString(ctx, name);
        return v;
    }

    char base_dir[SC_PATH_MAX];
    if (st->dir_len > 0) {
        strncpy(base_dir, st->dir_stack[st->dir_len - 1], sizeof(base_dir) - 1);
        base_dir[sizeof(base_dir) - 1] = '\0';
    } else {
        state_base_dir(st, base_dir, sizeof(base_dir));
    }

    char resolved[SC_PATH_MAX];
    resolve_specifier(ctx, base_dir, name, resolved, sizeof(resolved), 0);
    JS_FreeCString(ctx, name);

    JSValue* cached = require_cache_find(st, resolved);
    if (cached) return JS_GetPropertyStr(ctx, *cached, "exports");

    int src_len = 0;
    char* src = read_file_utf8(resolved, &src_len);
    if (!src) return JS_ThrowReferenceError(ctx, "module not found: %s", resolved);

    JSValue module = JS_NewObject(ctx);

    if (ends_with_json(resolved)) {
        JSValue json = JS_ParseJSON(ctx, src, (size_t)src_len, resolved);
        free(src);
        if (JS_IsException(json)) { JS_FreeValue(ctx, module); return json; }
        JS_SetPropertyStr(ctx, module, "exports", json);
        require_cache_put(st, resolved, module);
        JSValue r = JS_GetPropertyStr(ctx, module, "exports");
        JS_FreeValue(ctx, module);
        return r;
    }

    JS_SetPropertyStr(ctx, module, "exports", JS_NewObject(ctx));
    /* 주의: 실행 <전에> 캐시에 넣는다 — 순환 require 에서 무한 재진입을 끊는다. */
    require_cache_put(st, resolved, module);

    size_t wrapped_len = (size_t)src_len + 256;
    char* wrapped = (char*)malloc(wrapped_len);
    if (!wrapped) { free(src); JS_FreeValue(ctx, module); return JS_ThrowOutOfMemory(ctx); }
    snprintf(wrapped, wrapped_len,
        "(function(exports, require, module, __filename, __dirname){%s\n})", src);
    free(src);

    JSValue fn = JS_Eval(ctx, wrapped, strlen(wrapped), resolved, JS_EVAL_TYPE_GLOBAL);
    free(wrapped);
    if (JS_IsException(fn)) { JS_FreeValue(ctx, module); return fn; }

    char dir[SC_PATH_MAX];
    path_dir_of(resolved, dir, sizeof(dir));

    JSValue global = JS_GetGlobalObject(ctx);
    JSValue req_fn = JS_GetPropertyStr(ctx, global, "require");
    JS_FreeValue(ctx, global);

    JSValue args[5];
    args[0] = JS_GetPropertyStr(ctx, module, "exports");
    args[1] = req_fn;
    args[2] = JS_DupValue(ctx, module);
    args[3] = JS_NewString(ctx, resolved);
    args[4] = JS_NewString(ctx, dir);

    dir_stack_push(st, dir);
    JSValue ret = JS_Call(ctx, fn, JS_UNDEFINED, 5, (JSValueConst*)args);
    dir_stack_pop(st);

    for (int i = 0; i < 5; i++) JS_FreeValue(ctx, args[i]);
    JS_FreeValue(ctx, fn);

    if (JS_IsException(ret)) { JS_FreeValue(ctx, module); return ret; }
    JS_FreeValue(ctx, ret);

    JSValue exports = JS_GetPropertyStr(ctx, module, "exports");
    JS_FreeValue(ctx, module);
    return exports;
}

static void install_require(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JS_SetPropertyStr(ctx, global, "require", JS_NewCFunction(ctx, js_require, "require", 1));
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  sleep, structuredClone, console.time/timeEnd/table
 * ====================================================================== */

static JSValue js_structuredClone(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_UNDEFINED;
    JSValue json = JS_JSONStringify(ctx, argv[0], JS_UNDEFINED, JS_UNDEFINED);
    if (JS_IsException(json)) return json;
    const char* s = JS_ToCString(ctx, json); JS_FreeValue(ctx, json);
    if (!s) return JS_UNDEFINED;
    JSValue result = JS_ParseJSON(ctx, s, strlen(s), "<clone>");
    JS_FreeCString(ctx, s); return result;
}

static JSValue js_sleep(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    SCState* st = state_of(ctx);
    if (!st) return JS_ThrowInternalError(ctx, "sleep not installed on this context");
    int ms = 0; if (argc >= 1) JS_ToInt32(ctx, &ms, argv[0]); if (ms < 0) ms = 0;
    JSValue resolving[2];
    JSValue promise = JS_NewPromiseCapability(ctx, resolving);
    timer_add(st, resolving[0], ms, 0, 0, NULL);
    JS_FreeValue(ctx, resolving[0]);
    JS_FreeValue(ctx, resolving[1]);
    return promise;
}

static JSValue js_console_time(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    SCState* st = state_of(ctx);
    if (!st) return JS_UNDEFINED;
    const char* label = (argc >= 1) ? JS_ToCString(ctx, argv[0]) : NULL;
    const char* name = label ? label : "default";
    if (st->ctimer_len == st->ctimer_cap) {
        int ncap = st->ctimer_cap ? st->ctimer_cap * 2 : 8;
        SCConsoleTimer* nb = (SCConsoleTimer*)realloc(st->ctimers, ncap * sizeof(SCConsoleTimer));
        if (nb) { st->ctimers = nb; st->ctimer_cap = ncap; }
    }
    if (st->ctimer_len < st->ctimer_cap) {
        st->ctimers[st->ctimer_len].name = str_dup(name);
        st->ctimers[st->ctimer_len].start = tick_now();
        st->ctimer_len++;
    }
    if (label) JS_FreeCString(ctx, label);
    return JS_UNDEFINED;
}

static JSValue js_console_timeEnd(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    SCState* st = state_of(ctx);
    if (!st) return JS_UNDEFINED;
    const char* label = (argc >= 1) ? JS_ToCString(ctx, argv[0]) : NULL;
    const char* name = label ? label : "default";
    for (int i = 0; i < st->ctimer_len; i++) {
        if (strcmp(st->ctimers[i].name, name) == 0) {
            double elapsed = ticks_to_ms(tick_now() - st->ctimers[i].start);
            char buf[192]; snprintf(buf, sizeof(buf), "%s: %.3fms", name, elapsed);
            console_emit(st, "log", buf);
            free(st->ctimers[i].name);
            st->ctimers[i] = st->ctimers[--st->ctimer_len];
            break;
        }
    }
    if (label) JS_FreeCString(ctx, label);
    return JS_UNDEFINED;
}

static JSValue js_console_table(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    if (argc < 1) return JS_UNDEFINED;
    JSValue indent = JS_NewInt32(ctx, 2);
    JSValue json = JS_JSONStringify(ctx, argv[0], JS_UNDEFINED, indent);
    JS_FreeValue(ctx, indent);
    if (!JS_IsException(json)) {
        js_console_output(ctx, 1, (JSValueConst*)&json, "log");
        JS_FreeValue(ctx, json);
    }
    return JS_UNDEFINED;
}

static void install_console_extras(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue console = JS_GetPropertyStr(ctx, global, "console");
    if (JS_IsObject(console)) {
        JS_SetPropertyStr(ctx, console, "time",    JS_NewCFunction(ctx, js_console_time,    "time",    1));
        JS_SetPropertyStr(ctx, console, "timeEnd", JS_NewCFunction(ctx, js_console_timeEnd, "timeEnd", 1));
        JS_SetPropertyStr(ctx, console, "table",   JS_NewCFunction(ctx, js_console_table,   "table",   1));
    }
    JS_FreeValue(ctx, console);
    JS_FreeValue(ctx, global);
}

/* 주의: atob/btoa 는 quickjs-ng 내장(js_base64_funcs)을 그대로 쓴다.
   예전에는 여기서 덮어썼는데, 그 구현은 btoa 가 0xFF 를 넘는 문자를 걸러내지 않고
   UTF-8 바이트를 그대로 흘려보냈고(스펙은 InvalidCharacterError), atob 은 잘못된
   문자를 만나면 조용히 멈췄다. 내장 쪽이 스펙에 맞다 — 덮지 않는다. */
static void install_web_extras(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JS_SetPropertyStr(ctx, global, "structuredClone", JS_NewCFunction(ctx, js_structuredClone, "structuredClone", 1));
    JS_FreeValue(ctx, global);
}

static void install_sleep(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JS_SetPropertyStr(ctx, global, "sleep", JS_NewCFunction(ctx, js_sleep, "sleep", 1));
    JS_FreeValue(ctx, global);
}

/* ======================================================================
 *  Public API
 * ====================================================================== */

/* 'C:\a b\m.js' → 'file:///C:/a%20b/m.js' */
static void to_file_url(const char* path, char* out, size_t n) {
    static const char* hex = "0123456789ABCDEF";
    size_t j = 0;
    const char* pre = "file:///";
    for (const char* p = pre; *p && j + 1 < n; p++) out[j++] = *p;
    for (const char* p = path; *p && j + 4 < n; p++) {
        unsigned char c = (unsigned char)*p;
        if (c == '\\') { out[j++] = '/'; }
        else if (c == ' ') { out[j++] = '%'; out[j++] = '2'; out[j++] = '0'; }
        else if (c == '#' || c == '?' || c == '%') { out[j++] = '%'; out[j++] = hex[c >> 4]; out[j++] = hex[c & 15]; }
        else out[j++] = (char)c;
    }
    out[j] = '\0';
}

static JSValue js_import_meta_resolve(JSContext* ctx, JSValueConst this_val, int argc,
                                      JSValueConst* argv, int magic, JSValue* func_data) {
    (void)this_val; (void)magic;
    if (argc < 1) return JS_ThrowTypeError(ctx, "import.meta.resolve(specifier)");
    const char* spec = JS_ToCString(ctx, argv[0]);
    if (!spec) return JS_EXCEPTION;
    const char* dir = JS_ToCString(ctx, func_data[0]);
    char resolved[SC_PATH_MAX], url[SC_PATH_MAX * 2];
    resolve_specifier(ctx, dir ? dir : ".", spec, resolved, sizeof(resolved), 1);
    to_file_url(resolved, url, sizeof(url));
    if (dir) JS_FreeCString(ctx, dir);
    JS_FreeCString(ctx, spec);
    return JS_NewString(ctx, url);
}

SCQJS_API int __stdcall QJS_SetImportMeta(JSContext* ctx, JSValueConst moduleFunc, int isMain) {
    JSModuleDef* m = (JSModuleDef*)JS_VALUE_GET_PTR(moduleFunc);
    if (!m) return -1;

    JSAtom name_atom = JS_GetModuleName(ctx, m);
    const char* name = JS_AtomToCString(ctx, name_atom);
    JS_FreeAtom(ctx, name_atom);
    if (!name) return -1;

    JSValue meta = JS_GetImportMeta(ctx, m);
    if (JS_IsException(meta)) { JS_FreeCString(ctx, name); return -1; }

    char url[SC_PATH_MAX * 2];
    char dir[SC_PATH_MAX];
    to_file_url(name, url, sizeof(url));
    path_dir_of(name, dir, sizeof(dir));

    JS_DefinePropertyValueStr(ctx, meta, "url", JS_NewString(ctx, url), JS_PROP_C_W_E);
    JS_DefinePropertyValueStr(ctx, meta, "filename", JS_NewString(ctx, name), JS_PROP_C_W_E);
    JS_DefinePropertyValueStr(ctx, meta, "dirname", JS_NewString(ctx, dir), JS_PROP_C_W_E);
    JS_DefinePropertyValueStr(ctx, meta, "main", JS_NewBool(ctx, isMain != 0), JS_PROP_C_W_E);

    JSValue data = JS_NewString(ctx, dir);
    JSValue resolve = JS_NewCFunctionData(ctx, js_import_meta_resolve, 1, 0, 1, (JSValueConst*)&data);
    JS_FreeValue(ctx, data);
    JS_DefinePropertyValueStr(ctx, meta, "resolve", resolve, JS_PROP_C_W_E);

    JS_FreeValue(ctx, meta);
    JS_FreeCString(ctx, name);
    return 0;
}

/* 지원 비트 — 자세한 까닭은 sc_qjs_runtime.h 의 주석. 새 보안 동작을 넣으면 비트를 더한다. */
SCQJS_API int __stdcall QJS_GetFeatures(void) {
    return QJS_CAP_FETCH_REDIRECT_MANUAL;
}

/* ICU 상태를 호스트에 알린다. 자세한 까닭은 sc_qjs_runtime.h 의 주석. */
SCQJS_API int __stdcall QJS_GetIntlStatus(wchar_t* version, int versionCap,
                                          wchar_t* dll, int dllCap) {
    int ok = sc_qjs_intl_icu_available();
    if (version && versionCap > 0) {
        version[0] = 0;
        MultiByteToWideChar(CP_UTF8, 0, sc_qjs_intl_icu_version(), -1, version, versionCap);
        version[versionCap - 1] = 0;
    }
    if (dll && dllCap > 0) {
        dll[0] = 0;
        MultiByteToWideChar(CP_UTF8, 0, sc_qjs_intl_icu_dll(), -1, dll, dllCap);
        dll[dllCap - 1] = 0;
    }
    return ok;
}

SCQJS_API int __stdcall QJS_DetectModuleSyntax(const char* source, size_t length) {
    if (!source) return 0;
    return JS_DetectModule(source, length) ? 1 : 0;
}

SCQJS_API void __stdcall QJS_InstallModuleLoader(JSRuntime* rt) {
    JS_SetModuleLoaderFunc2(rt, module_normalize, module_loader2, module_check_attrs, NULL);
}

/* 런타임이 통째로 사라질 때 남은 상태의 C 메모리만 회수한다.
   주의: 이 시점에는 JSValue 를 건드리면 안 된다 — 가리키는 객체가 이미 없다. */
static void state_free_c_only(SCState* st) {
    for (int i = 0; i < st->heap_len; i++) {
        free(st->heap[i]->args);
        free(st->heap[i]);
    }
    free(st->heap);
    free(st->map);
    for (int i = 0; i < st->req_len; i++) free(st->req[i].path);
    free(st->req);
    for (int i = 0; i < st->dir_len; i++) free(st->dir_stack[i]);
    free(st->dir_stack);
    for (int i = 0; i < st->ctimer_len; i++) free(st->ctimers[i].name);
    free(st->ctimers);
    /* QJS_Cleanup 을 부르지 않은 호스트를 위한 안전망 — 남은 워커를 끊고 기다린 뒤
       C 메모리만 회수한다. 기다리지 않으면 워커가 해제된 SCState 를 만진다. */
    fetch_abort_all(st);
    while ((int)st->active_fetch > 0) Sleep(1);
    fetch_watchdog_stop(st);
    if (g_lock_init) EnterCriticalSection(&g_lock);
    for (int i = 0; i < st->fetch_done_len; i++) fetch_job_release(st->fetch_done[i]);
    st->fetch_done_len = 0;
    if (g_lock_init) LeaveCriticalSection(&g_lock);
    fetch_session_close(st);
    free(st->fetch_done);
    free(st->script_dir);
    st->magic = 0;
    free(st);
}

static void __cdecl rt_finalizer(JSRuntime* rt, void* arg) {
    (void)arg;
    for (;;) {
        SCState* st = NULL;
        if (g_lock_init) EnterCriticalSection(&g_lock);
        for (SCState* s = g_states; s; s = s->next) {
            if (s->rt == rt) { st = s; break; }
        }
        if (g_lock_init) LeaveCriticalSection(&g_lock);
        if (!st) break;
        state_unlink(st);
        state_free_c_only(st);
    }
}

SCQJS_API void __stdcall QJS_Cleanup(JSContext* ctx) {
    SCState* st = state_of(ctx);
    if (!st) return;

    /* 진행 중인 fetch 워커가 이 context 를 참조하므로, 모두 완료/드레인될 때까지
       기다린다. 그러지 않으면 context 파괴 후 use-after-free.
       주의: 먼저 <끊는다> — 예전에는 기다리기만 해서, 5초짜리 다운로드 중에 컨텍스트를
       닫으면 그 5초 동안 호스트가 멈춰 있었다.
       주의: 다른 컨텍스트의 fetch 는 기다리지 않는다 — 예전 구현은 전역 카운터를 봐서
       남의 요청이 끝날 때까지 붙잡혀 있었다. */
    fetch_abort_all(st);
    for (;;) {
        fetch_drain(st);
        if (fetch_pending(st) == 0) break;
        Sleep(1);
    }
    /* 주의: 워커를 모두 조인한 <뒤>에 멈춘다 — 그래야 워치독이 진행 중인 job 을 만질 일이 없다. */
    fetch_watchdog_stop(st);

    timer_cleanup(st);
    require_cache_cleanup(st);
    for (int i = 0; i < st->dir_len; i++) free(st->dir_stack[i]);
    free(st->dir_stack); st->dir_stack = NULL; st->dir_len = st->dir_cap = 0;
    for (int i = 0; i < st->ctimer_len; i++) free(st->ctimers[i].name);
    free(st->ctimers); st->ctimers = NULL; st->ctimer_len = st->ctimer_cap = 0;
    fetch_session_close(st);
    free(st->fetch_done); st->fetch_done = NULL; st->fetch_done_len = st->fetch_done_cap = 0;

    state_unlink(st);
    JS_SetContextOpaque(ctx, NULL);
    free(st->script_dir);
    st->magic = 0;
    free(st);
}

static int install_features(JSContext* ctx, SCState* st, uint32_t feat, int with_loader) {
    JSRuntime* rt = JS_GetRuntime(ctx);
    JS_SetHostPromiseRejectionTracker(rt, promise_rejection_tracker, NULL);

    if (feat & QJS_FEATURE_CONSOLE) { install_console(ctx); install_console_extras(ctx); }
    /* 주의: TextEncoder/TextDecoder 는 JS 폴리필보다 <먼저> 놓여야 한다. 폴리필은
       `typeof TextEncoder === 'undefined'` 를 보고 물러나기 때문이다. */
    if (feat & QJS_FEATURE_WEB) { install_text_codec(ctx); install_crypto(ctx); install_web_extras(ctx); }
    if (feat & QJS_FEATURE_TIMERS) { install_timers(ctx); install_sleep(ctx); }
    if (feat & QJS_FEATURE_FETCH) install_fetch(ctx);
    if (feat & QJS_FEATURE_FS) install_fs(ctx);
    if (feat & QJS_FEATURE_NODE_COMPAT) { install_path(ctx); install_os(ctx); }
    if (feat & QJS_FEATURE_PROCESS) install_process(ctx);
    if (feat & QJS_FEATURE_CHILD_PROCESS) install_child_process(ctx);
    /* 주의: Intl 은 폴리필보다 <먼저> 놓인다 — 폴리필·라이브러리가 `typeof Intl` 로 갈래를
       타기 때문이다. ICU 가 없어도 sc_qjs_install_intl 은 Intl 을 만든다(내장 폴백). */
    if (feat & QJS_FEATURE_INTL) sc_qjs_install_intl(ctx);
    if (feat & QJS_FEATURE_MODULES) {
        install_require(ctx);
        if (with_loader) QJS_InstallModuleLoader(rt);
    }
    st->features |= feat;
    return 0;
}

SCQJS_API int __stdcall QJS_InstallRuntimeEx(JSContext* ctx, const QJSOptions* options) {
    if (!ctx) return -1;
    SCState* st = state_of(ctx);
    if (!st) {
        st = state_create(ctx);
        if (!st) return -1;
        st->rt = JS_GetRuntime(ctx);
        JS_AddRuntimeFinalizer(st->rt, rt_finalizer, NULL);
    }

    uint32_t feat = QJS_FEATURE_ALL;
    if (options) {
        /* size 는 버전 표식이다 — 낡은 호출자가 짧은 구조체를 넘기면 거절한다. */
        if (options->size != (uint32_t)sizeof(QJSOptions)) return -1;
        feat = options->features;
        if (options->scriptDir) {
            free(st->script_dir);
            st->script_dir = wstr_dup(options->scriptDir);
        }
        if (options->consoleCallback) {
            st->console_cb = options->consoleCallback;
            st->console_ud = options->userData;
            st->has_console_cb = 1;
        }
        st->user_data = options->userData;
    }
    return install_features(ctx, st, feat, (feat & QJS_FEATURE_MODULES) ? 1 : 0);
}

SCQJS_API void __stdcall QJS_InstallRuntime(JSContext* ctx) {
    if (!ctx) return;
    SCState* st = state_of(ctx);
    if (!st) {
        st = state_create(ctx);
        if (!st) return;
        st->rt = JS_GetRuntime(ctx);
        JS_AddRuntimeFinalizer(st->rt, rt_finalizer, NULL);
    }
    /* 구버전 계약 그대로: 전 기능을 설치하되 모듈 로더는 건드리지 않는다
       (호출자가 QJS_InstallModuleLoader 를 따로 부른다). */
    install_features(ctx, st, QJS_FEATURE_ALL, 0);
}

SCQJS_API void __stdcall QJS_SetConsoleCallback(QJSConsoleCallback callback, void* userData) {
    g_console_cb = callback;
    g_console_userdata = userData;
}

SCQJS_API void __stdcall QJS_SetContextConsoleCallback(JSContext* ctx, QJSConsoleCallback callback, void* userData) {
    SCState* st = state_of(ctx);
    if (!st) return;
    st->console_cb = callback;
    st->console_ud = userData;
    st->has_console_cb = (callback != NULL);
}

SCQJS_API void __stdcall QJS_SetScriptDir(const wchar_t* dir) {
    if (dir) { wcsncpy(g_script_dir, dir, SC_PATH_MAX - 1); g_script_dir[SC_PATH_MAX - 1] = L'\0'; }
    else g_script_dir[0] = L'\0';
}

SCQJS_API void __stdcall QJS_SetContextScriptDir(JSContext* ctx, const wchar_t* dir) {
    SCState* st = state_of(ctx);
    if (!st) return;
    free(st->script_dir);
    st->script_dir = dir ? wstr_dup(dir) : NULL;
}

SCQJS_API int __stdcall QJS_PollEvents(JSContext* ctx) {
    SCState* st = state_of(ctx);
    if (!st) return 0;
    fetch_drain(st);
    timer_poll(st);
    return st->timer_count + fetch_pending(st);
}

SCQJS_API int __stdcall QJS_SetFetchTimeouts(JSContext* ctx, int connectMs, int receiveMs) {
    SCState* st = state_of(ctx);
    if (!st) return -1;
    st->fetch_connect_ms = connectMs > 0 ? connectMs : 0;
    st->fetch_receive_ms = receiveMs > 0 ? receiveMs : 0;
    return 0;
}

SCQJS_API int __stdcall QJS_AbortFetches(JSContext* ctx) {
    SCState* st = state_of(ctx);
    if (!st) return 0;
    int n = 0;
    if (g_lock_init) {
        EnterCriticalSection(&g_lock);
        for (SCFetchJob* j = st->fetch_live; j; j = j->live_next) n++;
        LeaveCriticalSection(&g_lock);
    }
    fetch_abort_all(st);
    return n;
}

SCQJS_API int __stdcall QJS_TimerTick(JSContext* ctx) {
    return QJS_PollEvents(ctx);
}

#ifndef CREATE_WAITABLE_TIMER_HIGH_RESOLUTION
#define CREATE_WAITABLE_TIMER_HIGH_RESOLUTION 0x00000002
#endif

/* ms 만큼 쉰다. 주의: Sleep 은 분해능이 15ms 라 50ms 대기가 64ms 가 된다 —
   고해상도 대기 타이머를 쓰면 1ms 단위로 맞는다. */
static void sc_wait(HANDLE htimer, int ms, QJSPumpCallback pump, void* ud) {
    if (ms < 0) ms = 1;
    if (ms == 0) { if (pump) pump(ud); return; }
    if (htimer) {
        LARGE_INTEGER due;
        due.QuadPart = -((LONGLONG)ms * 10000);
        SetWaitableTimer(htimer, &due, 0, NULL, NULL, FALSE);
        if (pump) {
            MsgWaitForMultipleObjectsEx(1, &htimer, (DWORD)ms, QS_ALLINPUT, MWMO_INPUTAVAILABLE);
            pump(ud);
        } else {
            WaitForSingleObject(htimer, (DWORD)ms + 50);
        }
    } else {
        if (pump) {
            MsgWaitForMultipleObjectsEx(0, NULL, (DWORD)ms, QS_ALLINPUT, MWMO_INPUTAVAILABLE);
            pump(ud);
        } else {
            Sleep((DWORD)ms);
        }
    }
}

SCQJS_API int __stdcall QJS_RunEventLoopEx(JSContext* ctx, int timeoutMs,
    QJSPumpCallback pump, void* pumpUserData, int* cancelFlag)
{
    SCState* st = state_of(ctx);
    JSRuntime* rt = JS_GetRuntime(ctx);
    int64_t deadline = (timeoutMs >= 0) ? (tick_now() + ms_to_ticks(timeoutMs)) : 0;
    HANDLE htimer = CreateWaitableTimerExW(NULL, NULL, CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS);
    if (!htimer) htimer = CreateWaitableTimerW(NULL, FALSE, NULL);
    int rc = QJS_LOOP_IDLE;

    for (;;) {
        if (cancelFlag && *cancelFlag) { rc = QJS_LOOP_CANCELLED; break; }

        int jobs = run_microtasks(ctx);
        if (st) fetch_drain(st);
        int fired = st ? timer_poll(st) : 0;

        if (pump && jobs == 0 && fired == 0) pump(pumpUserData);

        int timers = st ? st->timer_count : 0;
        int fetches = fetch_pending(st);
        if (jobs == 0 && fired == 0 && !JS_IsJobPending(rt) && timers == 0 && fetches == 0) {
            rc = QJS_LOOP_IDLE;
            break;
        }

        if (timeoutMs >= 0 && tick_now() >= deadline) { rc = QJS_LOOP_TIMEOUT; break; }

        if (fired == 0 && jobs == 0 && !JS_IsJobPending(rt)) {
            int wait = st ? timer_next_delay_ms(st) : -1;
            if (wait < 0) wait = 5;                 /* fetch 대기 */
            if (fetches > 0 && wait > 5) wait = 5;  /* 완료 큐를 자주 본다 */
            if (timeoutMs >= 0) {
                double left = ticks_to_ms(deadline - tick_now());
                if (left < 0) left = 0;
                if (wait > (int)left) wait = (int)left;
            }
            sc_wait(htimer, wait, pump, pumpUserData);
        }
    }

    if (htimer) CloseHandle(htimer);
    return rc;
}

/* 구버전 시그니처 — processMessages 는 void(__stdcall*)(void) 다. */
typedef void (__stdcall *QJSProcessMessages)(void);

static void __stdcall legacy_pump(void* ud) {
    ((QJSProcessMessages)ud)();
}

SCQJS_API void __stdcall QJS_RunEventLoop(JSContext* ctx, void* processMessages, int* cancelFlag) {
    QJS_RunEventLoopEx(ctx, -1, processMessages ? legacy_pump : NULL, processMessages, cancelFlag);
}

SCQJS_API int __stdcall QJS_ExecScript(
    const wchar_t* code,
    const wchar_t* filename,
    const wchar_t* scriptDir,
    QJSConsoleCallback consoleCb,
    void* userData)
{
    if (!code) return 1;

    JSRuntime* rt = JS_NewRuntime();
    if (!rt) return 1;
    JS_SetMemoryLimit(rt, 64 * 1024 * 1024);
    JS_SetMaxStackSize(rt, 1024 * 1024);

    JSContext* ctx = JS_NewContext(rt);
    if (!ctx) { JS_FreeRuntime(rt); return 1; }

    QJSOptions opt;
    memset(&opt, 0, sizeof(opt));
    opt.size = (uint32_t)sizeof(opt);
    opt.features = QJS_FEATURE_ALL;
    opt.scriptDir = scriptDir;
    opt.consoleCallback = consoleCb;
    opt.userData = userData;
    QJS_InstallRuntimeEx(ctx, &opt);

    char* code_utf8 = wide_to_utf8(code);
    char* file_utf8 = filename ? wide_to_utf8(filename) : str_dup("<script>");
    size_t code_len = code_utf8 ? strlen(code_utf8) : 0;

    /* 모듈 이름은 <경로>여야 상대 import 와 import.meta.dirname 이 선다.
       파일명에 구분자가 없으면 scriptDir 을 앞에 붙인다. */
    char modname[SC_PATH_MAX];
    const char* fname = file_utf8 ? file_utf8 : "<script>";
    if (!strchr(fname, '\\') && !strchr(fname, '/')) {
        char base_dir[SC_PATH_MAX];
        state_base_dir(state_of(ctx), base_dir, sizeof(base_dir));
        snprintf(modname, sizeof(modname), "%s\\%s", base_dir, fname);
    } else {
        strncpy(modname, fname, sizeof(modname) - 1);
        modname[sizeof(modname) - 1] = '\0';
    }

    JSValue result;
    if (code_utf8 && JS_DetectModule(code_utf8, code_len)) {
        /* 주의: import.meta 는 <평가 전>에 채워야 한다 — COMPILE_ONLY 로 한 번 끊는다. */
        JSValue fn = JS_Eval(ctx, code_utf8, code_len, modname,
                             JS_EVAL_TYPE_MODULE | JS_EVAL_FLAG_COMPILE_ONLY);
        if (JS_IsException(fn)) {
            result = fn;
        } else {
            QJS_SetImportMeta(ctx, fn, 1);
            result = JS_EvalFunction(ctx, fn);
        }
    } else {
        result = JS_Eval(ctx, code_utf8 ? code_utf8 : "", code_len, modname, JS_EVAL_TYPE_GLOBAL);
    }

    int success = 1;
    if (JS_IsException(result)) {
        report_exception(ctx, "Uncaught");
        success = 0;
    }
    JS_FreeValue(ctx, result);

    if (success)
        QJS_RunEventLoopEx(ctx, -1, NULL, NULL, NULL);

    QJS_Cleanup(ctx);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);
    free(code_utf8);
    free(file_utf8);

    return success ? 0 : 1;
}
