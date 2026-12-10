#pragma once

/*
 * sc_qjs_debugger.h — QuickJS source-level debugger
 *
 * Breakpoints, step execution, variable inspection.
 * Works by injecting __dbg(line) calls into source before evaluation.
 */

#ifdef SCQJS_EXPORTS
#define SCQJS_API __declspec(dllexport)
#else
#define SCQJS_API __declspec(dllimport)
#endif

#include "quickjs.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Debug break callback. Called when execution hits a breakpoint or step.
   line     : current line number (1-based)
   filename : source filename (UTF-8)
   Return 0 to continue, 1 to abort execution. */
typedef int (__stdcall *QJSDebugBreakCallback)(
    int line,
    const char* filename,
    void* userData
);

/* Install debugger support into a context.
   Must be called after QJS_InstallRuntime.
   Registers __dbg() global function used by instrumented code. */
SCQJS_API void __stdcall QJS_DebugInstall(JSContext* ctx);

/* Set debug break callback. */
SCQJS_API void __stdcall QJS_DebugSetCallback(
    QJSDebugBreakCallback callback,
    void* userData
);

/* Set/clear a breakpoint. line is 1-based. */
SCQJS_API void __stdcall QJS_DebugSetBreakpoint(int line, int enabled);

/* Clear all breakpoints. */
SCQJS_API void __stdcall QJS_DebugClearBreakpoints(void);

/* Set step mode.
   0 = run (continue to next breakpoint)
   1 = step over (break at next line)
   2 = step into
   3 = step out */
SCQJS_API void __stdcall QJS_DebugSetStepMode(int mode);

/* Get current step mode. */
SCQJS_API int __stdcall QJS_DebugGetStepMode(void);

/* Instrument source code: insert __dbg(line) calls before each statement.
   Returns a new malloc'd string (caller must free). */
SCQJS_API char* __stdcall QJS_DebugInstrument(const char* source, const char* filename);

/* Free a string returned by QJS_DebugInstrument. */
SCQJS_API void __stdcall QJS_DebugFreeString(char* str);

/* Evaluate variables in current scope (JSON string).
   Returns malloc'd JSON string (caller must free with QJS_DebugFreeString). */
SCQJS_API char* __stdcall QJS_DebugGetLocals(JSContext* ctx);

/* Evaluate an expression in the paused frame's scope.
   Returns malloc'd JSON: {"ok":true,"text":"..."} or {"ok":false,"text":"error"}.
   Caller must free with QJS_DebugFreeString.

   NOTE: evaluating in the global scope instead would report the very locals the
   user is looking at as "not defined" - hence the frame scope. */
SCQJS_API char* __stdcall QJS_DebugEval(JSContext* ctx, const char* expr);

#ifdef __cplusplus
}
#endif
