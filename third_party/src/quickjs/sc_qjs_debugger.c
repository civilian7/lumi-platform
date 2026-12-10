/*
 * sc_qjs_debugger.c — QuickJS source-level debugger
 *
 * Approach: source instrumentation
 * Before evaluation, each line gets a __dbg(lineNo) call prepended.
 * The __dbg() C function checks breakpoints and step mode.
 */

#define SCQJS_EXPORTS
#include "sc_qjs_debugger.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>

/* ======================================================================
 *  State
 * ====================================================================== */

#define MAX_BREAKPOINTS 256

/* quickjs.c 내부(콜스택 깊이 + 진짜 지역변수 JSON) — 같은 DLL 에 링크됨. */
extern int   sc_debug_stack_depth(JSContext* ctx);
extern char* sc_debug_locals_json(JSContext* ctx);
extern char* sc_debug_eval_json(JSContext* ctx, const char* expr);

static QJSDebugBreakCallback g_dbg_callback = NULL;
static void* g_dbg_userdata = NULL;
static int g_breakpoints[MAX_BREAKPOINTS]; /* line numbers, 0 = unused */
static int g_step_mode = 0; /* 0=run, 1=step over, 2=step into, 3=step out */
static int g_last_line = 0;
static int g_last_depth = 0; /* 마지막 __dbg 시점의 콜스택 깊이 */
static int g_step_depth = 0; /* 스텝 오버/아웃 기준 깊이(요청 시점 깊이로 고정) */
static const char* g_current_filename = "<unknown>";
static JSContext* g_dbg_ctx = NULL;

static int is_breakpoint(int line) {
    for (int i = 0; i < MAX_BREAKPOINTS; i++) {
        if (g_breakpoints[i] == line) return 1;
    }
    return 0;
}

/* ======================================================================
 *  __dbg(line) — called from instrumented code
 * ====================================================================== */

static JSValue js_dbg(JSContext* ctx, JSValueConst this_val,
    int argc, JSValueConst* argv)
{
    int line = 0;
    if (argc >= 1) JS_ToInt32(ctx, &line, argv[0]);

    int depth = sc_debug_stack_depth(ctx);
    g_last_depth = depth;
    g_dbg_ctx = ctx;

    int should_break = 0;

    if (is_breakpoint(line)) {
        /* 브레이크포인트: 스텝 모드와 무관하게 항상 중단 */
        should_break = 1;
    } else if (g_step_mode == 2) {
        /* step into: 매 줄(깊이 무관) */
        should_break = 1;
    } else if (g_step_mode == 1) {
        /* step over: 같은/얕은 깊이의 새 줄에서만 중단 → 호출한 함수 안은 건너뜀 */
        if (depth <= g_step_depth && line != g_last_line)
            should_break = 1;
    } else if (g_step_mode == 3) {
        /* step out: 현재 함수보다 얕은 깊이로 돌아오면 중단 */
        if (depth < g_step_depth)
            should_break = 1;
    }

    g_last_line = line;

    if (should_break && g_dbg_callback) {
        /* pause: step mode → 0 (user must set next action) */
        g_step_mode = 0;
        int abort = g_dbg_callback(line, g_current_filename, g_dbg_userdata);
        if (abort) {
            return JS_ThrowInternalError(ctx, "Debug: execution aborted at line %d", line);
        }
    }

    return JS_UNDEFINED;
}

/* ======================================================================
 *  Source instrumentation
 * ====================================================================== */

SCQJS_API char* __stdcall QJS_DebugInstrument(const char* source, const char* filename) {
    if (!source) return NULL;

    g_current_filename = filename ? filename : "<script>";

    int src_len = (int)strlen(source);
    /* Worst case: each line gets ~20 chars prepended */
    int buf_size = src_len * 2 + 4096;
    char* out = (char*)malloc(buf_size);
    int pos = 0;
    int line = 1;

    const char* p = source;
    int at_line_start = 1;
    /* 주의: 블록 주석 안인지. 이걸 추적하지 않으면 두 가지가 깨진다:
       (1) 여러 줄 주석 안쪽 줄에 __dbg(n); 이 삽입돼 주석이 끊긴다,
       (2) 주석 안의 아포스트로피(don't 같은)가 문자열 시작으로 오인돼
           그 뒤 코드가 통째로 "문자열" 로 먹힌다. */
    int in_block_comment = 0;

    while (*p) {
        if (at_line_start) {
            /* Skip empty lines, comments, string continuations */
            const char* trimmed = p;
            while (*trimmed == ' ' || *trimmed == '\t') trimmed++;

            /* Don't instrument blank lines, lines starting with a line comment,
               or anything inside a block comment (including its closing line). */
            if (!in_block_comment &&
                *trimmed != '\n' && *trimmed != '\r' && *trimmed != '\0' &&
                !(trimmed[0] == '/' && trimmed[1] == '/')) {
                pos += snprintf(out + pos, buf_size - pos, "__dbg(%d);", line);
            }
            at_line_start = 0;
        }

        if (*p == '\n') {
            out[pos++] = *p++;
            line++;
            at_line_start = 1;
        } else if (*p == '\r') {
            out[pos++] = *p++;
            if (*p == '\n') { out[pos++] = *p++; }
            line++;
            at_line_start = 1;
        } else if (in_block_comment) {
            /* 주석 안 — 닫힘만 본다. 따옴표도 코드도 해석하지 않는다. */
            if (p[0] == '*' && p[1] == '/') {
                out[pos++] = *p++;
                out[pos++] = *p++;
                in_block_comment = 0;
            } else {
                out[pos++] = *p++;
            }
        } else if (p[0] == '/' && p[1] == '*') {
            out[pos++] = *p++;
            out[pos++] = *p++;
            in_block_comment = 1;
        } else if (p[0] == '/' && p[1] == '/') {
            /* 줄 주석 — 줄 끝까지 그대로 옮긴다. 안에 따옴표가 있어도 무시한다. */
            while (*p && *p != '\n' && *p != '\r') {
                out[pos++] = *p++;
            }
        } else {
            /* Copy character, handle strings to avoid inserting inside them */
            if (*p == '"' || *p == '\'' || *p == '`') {
                char quote = *p;
                out[pos++] = *p++;
                while (*p && *p != quote) {
                    if (*p == '\\' && p[1]) { out[pos++] = *p++; out[pos++] = *p++; }
                    else {
                        if (*p == '\n') line++;
                        out[pos++] = *p++;
                    }
                }
                if (*p == quote) out[pos++] = *p++;
            } else {
                out[pos++] = *p++;
            }
        }

        if (pos >= buf_size - 64) {
            buf_size *= 2;
            out = (char*)realloc(out, buf_size);
        }
    }
    out[pos] = '\0';
    return out;
}

SCQJS_API void __stdcall QJS_DebugFreeString(char* str) {
    free(str);
}

/* ======================================================================
 *  Variable inspection
 * ====================================================================== */

SCQJS_API char* __stdcall QJS_DebugGetLocals(JSContext* ctx) {
    if (!ctx) return NULL;

    /* 현재 스크립트 프레임의 인자+지역 변수(진짜 지역 스코프). 브레이크 콜백 안에서
       호출되므로 정지 지점 함수의 지역 스코프가 대상이다. */
    char* locals = sc_debug_locals_json(ctx);
    if (locals)
        return locals;

    /* 폴백: 최상위/전역 스코프(스크립트 프레임이 없을 때). */
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue json = JS_JSONStringify(ctx, global, JS_UNDEFINED, JS_UNDEFINED);
    JS_FreeValue(ctx, global);

    if (JS_IsException(json)) {
        JS_FreeValue(ctx, JS_GetException(ctx));
        return _strdup("{}");
    }

    const char* str = JS_ToCString(ctx, json);
    JS_FreeValue(ctx, json);

    char* result = str ? _strdup(str) : _strdup("{}");
    if (str) JS_FreeCString(ctx, str);
    return result;
}

/* ======================================================================
 *  Public API
 * ====================================================================== */

SCQJS_API void __stdcall QJS_DebugInstall(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JS_SetPropertyStr(ctx, global, "__dbg",
        JS_NewCFunction(ctx, js_dbg, "__dbg", 1));
    JS_FreeValue(ctx, global);
    g_dbg_ctx = ctx;
}

SCQJS_API void __stdcall QJS_DebugSetCallback(QJSDebugBreakCallback callback, void* userData) {
    g_dbg_callback = callback;
    g_dbg_userdata = userData;
}

SCQJS_API void __stdcall QJS_DebugSetBreakpoint(int line, int enabled) {
    if (enabled) {
        for (int i = 0; i < MAX_BREAKPOINTS; i++) {
            if (g_breakpoints[i] == line) return; /* already set */
            if (g_breakpoints[i] == 0) {
                g_breakpoints[i] = line;
                return;
            }
        }
    } else {
        for (int i = 0; i < MAX_BREAKPOINTS; i++) {
            if (g_breakpoints[i] == line) {
                g_breakpoints[i] = 0;
                return;
            }
        }
    }
}

SCQJS_API void __stdcall QJS_DebugClearBreakpoints(void) {
    memset(g_breakpoints, 0, sizeof(g_breakpoints));
}

SCQJS_API void __stdcall QJS_DebugSetStepMode(int mode) {
    g_step_mode = mode;
    /* step over(1)/step out(3): 현재(요청 시점) 깊이를 기준으로 고정한다.
       QJS_DebugSetStepMode 는 브레이크 콜백 안(js_dbg 실행 중)에서 호출되므로
       g_last_depth 가 곧 현재 정지 지점의 깊이다. */
    if (mode == 1 || mode == 3)
        g_step_depth = g_last_depth;
}

SCQJS_API int __stdcall QJS_DebugGetStepMode(void) {
    return g_step_mode;
}

SCQJS_API char* __stdcall QJS_DebugEval(JSContext* ctx, const char* expr) {
    if (!ctx || !expr) return NULL;

    /* 정지 지점 프레임의 스코프에서 평가한다 — 전역으로 평가하면 눈앞의 지역 변수가
       "not defined" 로 나온다. 구현은 quickjs.c 안에 있다(내부 구조체 접근이 필요). */
    return sc_debug_eval_json(ctx, expr);
}
