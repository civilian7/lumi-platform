/* sc_quickjs 런타임 보강 스모크
 *
 * 여기서 재는 것은 "DLL 이 계약대로 도는가" 다. 갈래는 다음과 같다:
 *   1) 종합 스크립트        — console/타이머/fetch/fs/os/process (QJS_ExecScript)
 *   2) 타이머               — 자기 자신 clearInterval · 1500개 · A m B 순서 · 예외 보고 · 정밀도
 *   3) 컨텍스트 격리        — 한쪽을 QJS_Cleanup 해도 다른 쪽 타이머가 산다
 *   4) 모듈/require         — 상대경로 · .mjs · 절대경로 · import.meta · JSON · node_modules
 *   5) Web API              — crypto.getRandomValues · TextEncoder/TextDecoder · atob/btoa
 *   6) 옵션(기능 플래그)
 *   7) Intl                 — NumberFormat · Collator · 로케일 해석 · ICU 없을 때의 폴백
 *   8) Intl 2단계           — DateTimeFormat · PluralRules · RelativeTimeFormat
 *   9) Intl 3단계           — formatToParts · ListFormat · Segmenter · DisplayNames ·
 *                             supportedValuesOf · Locale · 반올림 옵션
 *  9-b) Intl 4단계          — DurationFormat · Intl.Locale 의 목록 접근자
 *  9-c) 클래스 ID           — 두 번째 런타임에서도 Intl·TextDecoder 의 ID 가 뒤에 등록하는
 *                             클래스의 ID 와 겹치지 않는다
 *  10) fetch 취소·타임아웃  — __scFetchAbort 가 <실제로> 전송을 끊는가, 요청별/컨텍스트
 *                             타임아웃, 200회 중단 후 핸들·메모리, 다운로드 중 컨텍스트 파괴,
 *                             기한 감시(워치독) — 짧은 timeout 이 실제로 지켜지는가·
 *                             느린 전송은 살아남는가·200회 타임아웃의 핸들·
 *                             워치독이 늦게 끝나도 멈춤이 기다리는가
 *                             (테스트용 HTTP 서버를 이 파일 안에 둔다 — 외부 의존 없이
 *                              전송 속도를 우리가 정해야 타이밍이 결정적이다)
 */
#include <winsock2.h>
#include <ws2tcpip.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <io.h>
#include <fcntl.h>
#include <windows.h>
#include <psapi.h>
#include "sc_qjs_runtime.h"

#pragma comment(lib, "ws2_32.lib")
#pragma comment(lib, "psapi.lib")

/* 이 스모크가 도는 아키텍처의 기대값. sc_qjs_runtime.c 의 SC_QJS_ARCH 와 짝이다.
   주의: 예전에는 'x64' 를 하드코딩해, 32비트 빌드에서 런타임이 자기 아키텍처를 거짓으로
   보고하는 동안에도 이 테스트가 통과했다(둘 다 틀려서 맞아떨어졌다). */
#if defined(_M_X64) || defined(__x86_64__)
#  define SC_SMOKE_ARCH L"x64"
#elif defined(_M_IX86) || defined(__i386__)
#  define SC_SMOKE_ARCH L"ia32"
#elif defined(_M_ARM64) || defined(__aarch64__)
#  define SC_SMOKE_ARCH L"arm64"
#elif defined(_M_ARM) || defined(__arm__)
#  define SC_SMOKE_ARCH L"arm"
#else
#  error "sc_smoke: 알 수 없는 아키텍처 — SC_SMOKE_ARCH 를 정의하십시오."
#endif

static int g_pass = 0, g_fail = 0;
static int g_timer_exc_reported = 0;   /* 타이머 콜백 예외가 console.error 로 나왔는가 */

static void __stdcall on_log(const wchar_t* level, const wchar_t* text, void* ud) {
    (void)ud;
    if (wcsncmp(text, L"PASS", 4) == 0) g_pass++;
    else if (wcsncmp(text, L"FAIL", 4) == 0) g_fail++;
    if (wcscmp(level, L"error") == 0 && wcsstr(text, L"in timer callback") != NULL)
        g_timer_exc_reported++;
    wprintf(L"[%s] %s\n", level, text);
}

static void expect(int cond, const wchar_t* name) {
    if (cond) { g_pass++; wprintf(L"[log] PASS %s\n", name); }
    else      { g_fail++; wprintf(L"[log] FAIL %s\n", name); }
}

/* ---------------------------------------------------------------- 1. 종합 */

static void test_script(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        /* console 동적 버퍼 — 4096 초과 긴 로그가 잘리지 않는지 */
        L"let big = 'x'.repeat(20000);"
        L"console.log(big);"
        L"out(big.length === 20000, 'console 긴 문자열 생성');"
        L"setTimeout((a, b) => out(a === 'P' && b === 'Q', 'setTimeout 가변인자'), 0, 'P', 'Q');"
        L"setTimeout(() => out(true, 'setTimeout 발화'), 0);"
        L"Promise.resolve(42).then(v => out(v === 42, 'Promise then'));"
        L"const c = structuredClone({a:1,b:[2,3]});"
        L"out(c.a === 1 && c.b[1] === 3, 'structuredClone 기본');"
        L"out(typeof crypto.randomUUID() === 'string', 'crypto.randomUUID');"
        L"out(typeof process.env.get === 'function', 'process.env.get 존재');"
        /* 비동기 fetch — 비차단 + 이벤트루프에서 settle (localhost:1 즉시 실패) */
        L"const flog = [];"
        L"const fp = fetch('http://127.0.0.1:1/');"
        L"flog.push('sync');"
        L"out(flog.length === 1, 'fetch 비차단(호출 직후 동기코드 실행)');"
        L"out(typeof fp.then === 'function', 'fetch 가 Promise 반환');"
        L"fp.then(r => out(r.status >= 0, 'fetch settled(resolve)'))"
        L"  .catch(e => out(true, 'fetch settled(reject)'));"
        L"out(child_process.execSync('echo sc_ok').indexOf('sc_ok') >= 0, 'execSync');"
        L"out(Array.isArray(process.argv) && process.pid > 0 && process.arch === '" SC_SMOKE_ARCH L"', 'process argv/pid/arch');"
        L"out(typeof process.stdout.write === 'function', 'process.stdout.write');"
        L"out(os.cpus().length > 0 && os.totalmem() > 0 && os.freemem() > 0, 'os cpus/mem');"
        L"out(os.arch() === '" SC_SMOKE_ARCH L"' && os.arch() === process.arch && os.EOL === '\\r\\n', 'os arch/EOL');"
        L"const _td = os.tmpdir();"
        L"out(fs.stat(_td).isDirectory, 'fs.stat dir');"
        L"const _f1 = _td + 'scqjs_a.txt', _f2 = _td + 'scqjs_b.txt';"
        L"fs.writeFile(_f1, 'data1234', 'utf8-nobom');"
        L"out(fs.stat(_f1).size === 8 && fs.stat(_f1).isFile, 'fs.stat size/isFile');"
        L"fs.copyFile(_f1, _f2); out(fs.exists(_f2), 'fs.copyFile');"
        L"fs.rename(_f2, _f1); out(fs.exists(_f1) && !fs.exists(_f2), 'fs.rename');"
        L"fs.remove(_f1);";

    int rc = QJS_ExecScript(code, L"<smoke>", L".", on_log, NULL);
    expect(rc == 0, L"QJS_ExecScript rc=0");
}

/* ---------------------------------------------------------------- 2. 타이머 */

static void test_timers(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        /* D1 — 콜백 안에서 자기 자신을 clearInterval 한다. 예전에는 UAF 로 죽었다. */
        L"let selfCleared = 0;"
        L"for (let i = 0; i < 300; i++) {"
        L"  let h = setInterval(function () { selfCleared++; clearInterval(h); }, 1);"
        L"}"
        /* D7 — 256칸 고정 배열이 아니다. 1500개가 전부 발화해야 한다. */
        L"let many = 0, badId = 0;"
        L"for (let i = 0; i < 1500; i++) { let id = setTimeout(() => { many++; }, 0); if (id <= 0) badId++; }"
        L"out(badId === 0, 'setTimeout 1500개가 모두 유효한 id 반환');"
        /* 콜백 사이 마이크로태스크 체크포인트 — 기대 순서 A m B */
        L"let order = '';"
        L"setTimeout(() => { order += 'A'; Promise.resolve().then(() => { order += 'm'; }); }, 0);"
        L"setTimeout(() => { order += 'B'; }, 0);"
        /* 콜백 예외는 삼키지 않고 보고한다 */
        L"setTimeout(() => { throw new Error('sc_smoke_timer_boom'); }, 0);"
        /* 정밀도 — GetTickCount64(15ms) 가 아니라 QPC */
        L"const t0 = Date.now();"
        L"setTimeout(() => { const d = Date.now() - t0; out(d >= 45 && d <= 75, 'setTimeout(50) 정밀도 ' + d + 'ms'); }, 50);"
        /* 문자열 콜백은 TypeError */
        L"let threw = false;"
        L"try { setTimeout('1+1', 0); } catch (e) { threw = (e instanceof TypeError); }"
        L"out(threw, 'setTimeout(문자열) → TypeError');"
        /* 집계 */
        L"setTimeout(() => {"
        L"  out(selfCleared === 300, '자기 자신 clearInterval 300회 (' + selfCleared + ')');"
        L"  out(many === 1500, '타이머 1500개 전부 발화 (' + many + ')');"
        L"  out(order === 'AmB', '타이머 사이 마이크로태스크 체크포인트 (' + order + ')');"
        L"}, 120);";

    g_timer_exc_reported = 0;
    int rc = QJS_ExecScript(code, L"<timers>", L".", on_log, NULL);
    expect(rc == 0, L"타이머 스크립트 rc=0");
    expect(g_timer_exc_reported > 0, L"타이머 콜백 예외가 console.error 로 보고됨");
}

/* ---------------------------------------------------------------- 3. 격리 */

static int g_ctx_a_fired = 0, g_ctx_b_fired = 0;

static void __stdcall on_log_a(const wchar_t* level, const wchar_t* text, void* ud) {
    (void)level; (void)ud;
    if (wcsstr(text, L"A-tick")) g_ctx_a_fired++;
}
static void __stdcall on_log_b(const wchar_t* level, const wchar_t* text, void* ud) {
    (void)level; (void)ud;
    if (wcsstr(text, L"B-tick")) g_ctx_b_fired++;
}

static void test_isolation(void) {
    JSRuntime* rt = JS_NewRuntime();
    JSContext* a = JS_NewContext(rt);
    JSContext* b = JS_NewContext(rt);

    QJSOptions oa;
    memset(&oa, 0, sizeof(oa));
    oa.size = (uint32_t)sizeof(oa);
    oa.features = QJS_FEATURE_CONSOLE | QJS_FEATURE_TIMERS;
    oa.consoleCallback = on_log_a;
    QJS_InstallRuntimeEx(a, &oa);

    QJSOptions ob = oa;
    ob.consoleCallback = on_log_b;
    QJS_InstallRuntimeEx(b, &ob);

    const char* src_a = "setTimeout(()=>console.log('A-tick'),10);";
    const char* src_b = "setTimeout(()=>console.log('B-tick'),10);";
    JS_FreeValue(a, JS_Eval(a, src_a, strlen(src_a), "<a>", JS_EVAL_TYPE_GLOBAL));
    JS_FreeValue(b, JS_Eval(b, src_b, strlen(src_b), "<b>", JS_EVAL_TYPE_GLOBAL));

    expect(QJS_PollEvents(a) == 1, L"컨텍스트 A 의 활성 타이머는 1개");
    expect(QJS_PollEvents(b) == 1, L"컨텍스트 B 의 활성 타이머는 1개");

    /* 주의: A 를 정리해도 B 의 타이머는 살아 있어야 한다.
       예전에는 전역 배열 하나를 공유해, 한쪽 정리가 다른 쪽까지 지웠다. */
    QJS_Cleanup(a);
    expect(QJS_PollEvents(b) == 1, L"A 정리 후에도 B 타이머 생존");

    QJS_RunEventLoopEx(b, 500, NULL, NULL, NULL);
    expect(g_ctx_a_fired == 0, L"정리된 A 의 타이머는 발화하지 않음");
    expect(g_ctx_b_fired == 1, L"B 의 타이머는 정상 발화");

    QJS_Cleanup(b);
    JS_FreeContext(a);
    JS_FreeContext(b);
    JS_FreeRuntime(rt);
}

/* ---------------------------------------------------------------- 4. 모듈 */

static void write_text(const wchar_t* path, const char* text) {
    HANDLE h = CreateFileW(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (h == INVALID_HANDLE_VALUE) return;
    DWORD w = 0;
    WriteFile(h, text, (DWORD)strlen(text), &w, NULL);
    CloseHandle(h);
}

static void test_modules(void) {
    wchar_t base[MAX_PATH], p[MAX_PATH];
    GetTempPathW(MAX_PATH, base);
    wcscat(base, L"scqjs_smoke");
    CreateDirectoryW(base, NULL);

    swprintf(p, MAX_PATH, L"%s\\nested", base); CreateDirectoryW(p, NULL);
    swprintf(p, MAX_PATH, L"%s\\node_modules", base); CreateDirectoryW(p, NULL);
    swprintf(p, MAX_PATH, L"%s\\node_modules\\tinypkg", base); CreateDirectoryW(p, NULL);

    /* 상대 import 는 <가져오는 모듈>의 디렉터리를 기준으로 풀려야 한다. */
    swprintf(p, MAX_PATH, L"%s\\top.mjs", base);
    write_text(p, "import deep from './nested/deep.mjs';\nexport const value = 'top+' + deep;\n");
    swprintf(p, MAX_PATH, L"%s\\nested\\deep.mjs", base);
    write_text(p, "import sib from './sibling.mjs';\nexport default 'deep+' + sib;\n");
    swprintf(p, MAX_PATH, L"%s\\nested\\sibling.mjs", base);
    write_text(p, "export default 'sib';\n");

    swprintf(p, MAX_PATH, L"%s\\plain.js", base);
    write_text(p, "export const plain = 'plain-esm';\n");

    swprintf(p, MAX_PATH, L"%s\\data.json", base);
    write_text(p, "{\"name\":\"scqjs\",\"n\":7}\n");

    /* require 용 CommonJS — __dirname/__filename 과 중첩 require */
    swprintf(p, MAX_PATH, L"%s\\cjs_a.js", base);
    write_text(p, "const b = require('./nested/cjs_b.js');\n"
                  "module.exports = { dir: __dirname, file: __filename, b: b.who };\n");
    swprintf(p, MAX_PATH, L"%s\\nested\\cjs_b.js", base);
    write_text(p, "const c = require('./cjs_c.js');\nmodule.exports = { who: 'b+' + c };\n");
    swprintf(p, MAX_PATH, L"%s\\nested\\cjs_c.js", base);
    write_text(p, "module.exports = 'c';\n");

    /* node_modules 의 베어 지정자 — package.json 의 module/main */
    swprintf(p, MAX_PATH, L"%s\\node_modules\\tinypkg\\package.json", base);
    write_text(p, "{\"name\":\"tinypkg\",\"version\":\"1.0.0\",\"module\":\"./esm.mjs\",\"main\":\"./cjs.js\"}\n");
    swprintf(p, MAX_PATH, L"%s\\node_modules\\tinypkg\\esm.mjs", base);
    write_text(p, "export default 'tiny-esm';\n");
    swprintf(p, MAX_PATH, L"%s\\node_modules\\tinypkg\\cjs.js", base);
    write_text(p, "module.exports = 'tiny-cjs';\n");

    /* 절대경로 import 대상 */
    swprintf(p, MAX_PATH, L"%s\\abs.mjs", base);
    write_text(p, "export default 'abs-ok';\n");

    /* JS 리터럴에 쓸 수 있게 역슬래시를 두 번 적는다. */
    wchar_t esc[MAX_PATH * 2];
    size_t j = 0;
    for (const wchar_t* s = base; *s && j < MAX_PATH * 2 - 3; s++) {
        esc[j++] = *s;
        if (*s == L'\\') esc[j++] = L'\\';
    }
    esc[j] = 0;

    wchar_t code[8192];
    swprintf(code, 8192,
        L"import { value } from './top.mjs';"
        L"import { plain } from './plain.js';"
        L"import data from './data.json' with { type: 'json' };"
        L"import absmod from '%s\\\\abs.mjs';"
        L"import tiny from 'tinypkg';"
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"out(value === 'top+deep+sib', '중첩 상대 import (' + value + ')');"
        L"out(plain === 'plain-esm', '.js 확장자 ESM import');"
        L"out(data.n === 7, \"JSON 모듈 with { type:'json' }\");"
        L"out(absmod === 'abs-ok', '절대경로 import');"
        L"out(tiny === 'tiny-esm', 'node_modules 베어 지정자 (' + tiny + ')');"
        L"out(typeof import.meta.url === 'string' && import.meta.url.indexOf('file:///') === 0, 'import.meta.url (' + import.meta.url + ')');"
        L"out(typeof import.meta.dirname === 'string' && import.meta.dirname.length > 0, 'import.meta.dirname');"
        L"out(typeof import.meta.filename === 'string', 'import.meta.filename');"
        L"const ca = require('./cjs_a.js');"
        L"out(ca.b === 'b+c', 'require 중첩 상대경로 (' + ca.b + ')');"
        L"out(ca.dir.indexOf('scqjs_smoke') >= 0, 'require __dirname (' + ca.dir + ')');"
        L"out(ca.file.indexOf('cjs_a.js') >= 0, 'require __filename');"
        L"out(require('./data.json').name === 'scqjs', 'require JSON');"
        L"out(require('tinypkg') === 'tiny-cjs', 'require node_modules (main)');"
        L"out(typeof require('path').join === 'function', \"require('path') 내장 매핑\");"
        , esc);

    int rc = QJS_ExecScript(code, L"<modules>", base, on_log, NULL);
    expect(rc == 0, L"모듈 스크립트 rc=0");

    /* 'fs' 를 ESM 으로 import 하는 경로는 별도 스크립트에서 본다. */
    const wchar_t* code2 =
        L"import fsmod, { readFile } from 'fs';"
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"out(typeof fsmod.readFile === 'function', \"import 'fs' default\");"
        L"out(typeof readFile === 'function', \"import 'fs' named\");";
    expect(QJS_ExecScript(code2, L"<builtin>", base, on_log, NULL) == 0, L"내장 모듈 import rc=0");
}

/* ---------------------------------------------------------------- 5. Web API */

static void test_web(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        /* crypto.getRandomValues */
        L"const a = new Uint8Array(16);"
        L"out(crypto.getRandomValues(a) === a, 'getRandomValues 가 같은 배열 반환');"
        L"out(a.some(v => v !== 0), 'getRandomValues 가 바이트를 채움');"
        L"let q = null;"
        L"try { crypto.getRandomValues(new Uint8Array(65537)); } catch (e) { q = e; }"
        L"out(q && q.name === 'QuotaExceededError', '65536 초과 → QuotaExceededError (' + (q && q.name) + ')');"
        L"let ft = null;"
        L"try { crypto.getRandomValues(new Float32Array(4)); } catch (e) { ft = e; }"
        L"out(ft instanceof TypeError, 'Float32Array → TypeError');"
        L"out(crypto.getRandomValues(new Uint32Array(4)) instanceof Uint32Array, 'Uint32Array 허용');"
        /* TextEncoder */
        L"const te = new TextEncoder();"
        L"out(te.encoding === 'utf-8', 'TextEncoder.encoding');"
        L"const eh = te.encode('한');"
        L"out(eh.length === 3 && eh[0] === 0xED && eh[1] === 0x95 && eh[2] === 0x9C, 'encode 한글 UTF-8');"
        L"const lone = te.encode('a\\uD800b');"
        L"out(lone.length === 5 && lone[1] === 0xEF && lone[2] === 0xBF && lone[3] === 0xBD, '짝 없는 서로게이트 → U+FFFD');"
        L"const dst = new Uint8Array(4);"
        L"const ei = te.encodeInto('한글', dst);"
        L"out(ei.read === 1 && ei.written === 3, 'encodeInto 부분 쓰기 (read=' + ei.read + ', written=' + ei.written + ')');"
        L"const dst2 = new Uint8Array(4);"
        L"const ei2 = te.encodeInto('\\u{1F600}', dst2);"
        L"out(ei2.read === 2 && ei2.written === 4, 'encodeInto 서로게이트 쌍은 read=2');"
        /* TextDecoder */
        L"const td = new TextDecoder();"
        L"out(td.encoding === 'utf-8' && td.fatal === false, 'TextDecoder 기본값');"
        L"out(td.decode(new Uint8Array([0xED,0x95,0x9C])) === '한', 'decode 한글');"
        L"out(td.decode(new Uint8Array([0xEF,0xBB,0xBF,0x61])) === 'a', 'BOM 제거');"
        L"out(new TextDecoder('utf-8',{ignoreBOM:true}).decode(new Uint8Array([0xEF,0xBB,0xBF,0x61])).length === 2, 'ignoreBOM');"
        L"out(td.decode(new Uint8Array([0xC3,0x28])) === '\\uFFFD(', '잘못된 시퀀스 → U+FFFD');"
        L"out(td.decode(new Uint8Array([0x61,0xED,0xA0,0x80,0x62])).indexOf('\\uFFFD') === 1, '서로게이트 인코딩 거부');"
        L"let df = null;"
        L"try { new TextDecoder('utf-8',{fatal:true}).decode(new Uint8Array([0xC3,0x28])); } catch (e) { df = e; }"
        L"out(df instanceof TypeError, 'fatal:true → TypeError');"
        /* 스트리밍 — 한 글자가 chunk 경계에 걸린다 */
        L"const ts = new TextDecoder();"
        L"const s1 = ts.decode(new Uint8Array([0xED,0x95]), {stream:true});"
        L"const s2 = ts.decode(new Uint8Array([0x9C]));"
        L"out(s1 === '' && s2 === '한', '스트리밍 경계 (' + s1 + '|' + s2 + ')');"
        /* 레거시 인코딩 */
        L"out(new TextDecoder('euc-kr').decode(new Uint8Array([0xC7,0xD1])) === '한', 'euc-kr 디코드');"
        L"out(new TextDecoder('cp949').encoding === 'euc-kr', 'cp949 라벨 → euc-kr');"
        L"out(new TextDecoder('windows-1252').decode(new Uint8Array([0xE9])) === '\\u00E9', 'windows-1252 디코드');"
        L"out(new TextDecoder('utf-16le').decode(new Uint8Array([0x5C,0xD5])) === '한', 'utf-16le 디코드');"
        L"out(new TextDecoder('utf-16be').decode(new Uint8Array([0xD5,0x5C])) === '한', 'utf-16be 디코드');"
        L"let bad = null;"
        L"try { new TextDecoder('no-such-encoding'); } catch (e) { bad = e; }"
        L"out(bad instanceof RangeError, '모르는 라벨 → RangeError');"
        /* 왕복 */
        L"const rt = '한글 abc \\u{1F600} end';"
        L"out(new TextDecoder().decode(new TextEncoder().encode(rt)) === rt, 'encode/decode 왕복');"
        /* atob/btoa — quickjs-ng 내장(우리가 덮지 않는다) */
        L"out(btoa('abc') === 'YWJj', 'btoa 기본');"
        L"out(atob('YWJj') === 'abc', 'atob 기본');"
        L"out(btoa('\\u00FF') === '/w==', 'btoa Latin-1 상단');"
        L"out(atob('/w==').charCodeAt(0) === 255, 'atob Latin-1 상단');"
        L"out(btoa('a') === 'YQ==' && btoa('ab') === 'YWI=', 'btoa 패딩');"
        L"let be = null;"
        L"try { btoa('한'); } catch (e) { be = e; }"
        L"out(be !== null, 'btoa(U+00FF 초과) 는 예외');"
        L"let ae = null;"
        L"try { atob('a'); } catch (e) { ae = e; }"
        L"out(ae !== null, 'atob(길이 1) 는 예외');";

    expect(QJS_ExecScript(code, L"<web>", L".", on_log, NULL) == 0, L"Web API 스크립트 rc=0");
}

/* ---------------------------------------------------------------- 6. 옵션 */

static void test_options(void) {
    /* QJS_FEATURE_WEB 만 설치하면 fs·child_process 가 없어야 한다(Web 프리셋). */
    JSRuntime* rt = JS_NewRuntime();
    JSContext* ctx = JS_NewContext(rt);

    QJSOptions o;
    memset(&o, 0, sizeof(o));
    o.size = (uint32_t)sizeof(o);
    o.features = QJS_FEATURE_WEB | QJS_FEATURE_CONSOLE | QJS_FEATURE_TIMERS;
    o.consoleCallback = on_log;
    expect(QJS_InstallRuntimeEx(ctx, &o) == 0, L"QJS_InstallRuntimeEx(WEB|CONSOLE|TIMERS)");

    const char* src =
        "const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        "out(typeof TextEncoder === 'function', '플래그 WEB → TextEncoder 있음');"
        "out(typeof setTimeout === 'function', '플래그 TIMERS → setTimeout 있음');"
        "out(typeof fs === 'undefined', '플래그 FS 없음 → fs 없음');"
        "out(typeof child_process === 'undefined', '플래그 CHILD_PROCESS 없음 → child_process 없음');"
        "out(typeof process === 'undefined', '플래그 PROCESS 없음 → process 없음');";
    JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<opt>", JS_EVAL_TYPE_GLOBAL));

    /* 잘못된 size 는 거절한다(버전 표식). */
    QJSOptions bad = o;
    bad.size = 4;
    expect(QJS_InstallRuntimeEx(ctx, &bad) == -1, L"size 불일치 옵션은 거절");

    QJS_Cleanup(ctx);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);
}

/* ---------------------------------------------------------------- 7. Intl */

/* ICU 가 있을 때만 기대할 수 있는 것과, 어느 쪽이든 기대해야 하는 것을 갈라 잰다. */
static void test_intl(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"const icu = Intl.__sc.icu;"
        /* 주의: Intl 은 ICU 유무와 무관하게 <반드시> 있어야 한다 — 라이브러리들이
           `typeof Intl` 로 갈래를 타기 때문이다. */
        L"out(typeof Intl === 'object', 'Intl 전역 존재');"
        L"out(typeof Intl.NumberFormat === 'function', 'Intl.NumberFormat');"
        L"out(typeof Intl.Collator === 'function', 'Intl.Collator');"
        L"out(typeof Intl.getCanonicalLocales === 'function', 'Intl.getCanonicalLocales');"
        L"console.log('    ICU: ' + JSON.stringify(Intl.__sc));"
        /* 묶기 — quickjs-ng 기본은 '1234567.891' 이다(묶지 않는다) */
        L"out((1234567.891).toLocaleString('ko-KR') === '1,234,567.891', 'ko-KR 그룹+소수');"
        L"out((1234567.891).toLocaleString('en-US') === '1,234,567.891', 'en-US 그룹+소수');"
        L"out((1234).toLocaleString('en-US', {useGrouping:false}) === '1234', 'useGrouping:false');"
        /* 주의: ICU 기본 반올림은 half-even 이다 — 스켈레톤에 half-up 을 적지 않으면 '2' 가 된다. */
        L"out((2.5).toLocaleString('en-US', {maximumFractionDigits:0}) === '3', 'ECMA-402 기본 반올림(halfExpand)');"
        L"out((2.5).toLocaleString('en-US', {maximumFractionDigits:0, roundingMode:'halfEven'}) === '2', 'roundingMode:halfEven');"
        L"out(new Intl.NumberFormat('en-US',{minimumFractionDigits:2}).format(1) === '1.00', 'minimumFractionDigits');"
        L"out(new Intl.NumberFormat('en-US',{maximumSignificantDigits:3}).format(1234.5) === '1,230', 'maximumSignificantDigits');"
        /* 통화 / 퍼센트 */
        L"out(new Intl.NumberFormat('ko-KR',{style:'currency',currency:'KRW'}).format(1234567) === '\\u20A91,234,567', 'KRW 통화');"
        L"out(new Intl.NumberFormat('en-US',{style:'currency',currency:'USD'}).format(1234.5) === '$1,234.50', 'USD 통화');"
        L"out(new Intl.NumberFormat('en-US',{style:'percent'}).format(0.256) === '26%', '퍼센트');"
        /* 특수값 */
        L"out((NaN).toLocaleString('en-US') === 'NaN', 'NaN');"
        L"out((Infinity).toLocaleString('en-US') === '\\u221E', 'Infinity');"
        L"out((1e21).toLocaleString('en-US') === '1,000,000,000,000,000,000,000', '1e21 전개');"
        L"out((0).toLocaleString('en-US') === '0', '0');"
        /* format 은 바인딩된 함수다 — [..].map(nf.format) 이 그렇게 쓰인다 */
        L"const nf = new Intl.NumberFormat('en-US');"
        L"out([1000,2000].map(nf.format).join(';') === '1,000;2,000', 'format 은 바인딩된 함수');"
        /* Collator */
        L"const c = new Intl.Collator('en-US');"
        L"out(typeof c.compare === 'function', 'Collator.compare');"
        L"out(['b','a','c'].sort(c.compare).join('') === 'abc', 'compare 로 정렬');"
        L"out(new Intl.Collator('en',{numeric:true}).compare('item2','item10') === -1, 'numeric:true');"
        L"out(new Intl.Collator('en',{sensitivity:'base'}).compare('A','a') === 0, \"sensitivity:'base'\");"
        L"out(''.localeCompare instanceof Function && 'a'.localeCompare('a') === 0, 'localeCompare 같음');"
        /* 로케일 해석 */
        L"out(Intl.getCanonicalLocales('KO-kr')[0] === 'ko-KR', 'getCanonicalLocales 정규화');"
        L"out(Intl.getCanonicalLocales(['ko-KR','EN-us']).join(',') === 'ko-KR,en-US', '배열 인자');"
        L"let bad = null; try { Intl.getCanonicalLocales('not a tag'); } catch (e) { bad = e; }"
        L"out(bad instanceof RangeError, '잘못된 태그 → RangeError');"
        L"out(new Intl.NumberFormat('ko-KR').resolvedOptions().locale.indexOf('ko') === 0, 'resolvedOptions().locale');"
        L"out(Array.isArray(Intl.NumberFormat.supportedLocalesOf(['ko-KR'])), 'supportedLocalesOf');"
        /* 옵션 검증 */
        L"let e1 = null; try { new Intl.NumberFormat('en',{style:'currency'}); } catch (e) { e1 = e; }"
        L"out(e1 instanceof TypeError, 'style:currency + currency 없음 → TypeError');"
        L"let e2 = null; try { new Intl.NumberFormat('en',{style:'nope'}); } catch (e) { e2 = e; }"
        L"out(e2 instanceof RangeError, '모르는 style → RangeError');"
        L"let e3 = null; try { new Intl.NumberFormat('en',{style:'unit',unit:'nope'}); } catch (e) { e3 = e; }"
        L"out(e3 instanceof RangeError, '모르는 unit → RangeError');"
        /* formatToParts — 3단계에서 실제로 구현됐다 */
        L"out(JSON.stringify(nf.formatToParts(-12345.678)) === JSON.stringify(["
        L"  {type:'minusSign',value:'-'},{type:'integer',value:'12'},{type:'group',value:','},"
        L"  {type:'integer',value:'345'},{type:'decimal',value:'.'},{type:'fraction',value:'678'}])"
        L"    , 'NumberFormat.formatToParts');"
        /* BigInt */
        L"out((12345678901234567890n).toLocaleString('en-US') === (icu ? '12,345,678,901,234,567,890' : "
        L"  (12345678901234567890n).toLocaleString('en-US')), 'BigInt toLocaleString');"
        /* ICU 가 있을 때만 — 없으면 건너뛰지 않고 '폴백이 무엇을 했는지'를 잰다 */
        L"if (icu) {"
        L"  out((1234567.891).toLocaleString('de-DE') === '1.234.567,891', 'de-DE 구분자');"
        L"  out(new Intl.NumberFormat('en-US',{notation:'compact'}).format(1234567) === '1.2M', 'compact 표기');"
        L"  out(new Intl.Collator('en').compare('a','B') === -1, \"ICU 대조: 'a' < 'B'\");"
        L"  out(new Intl.NumberFormat('en-US',{style:'unit',unit:'meter'}).format(5) === '5 m', 'unit:meter');"
        L"  out(new Intl.NumberFormat('en-US').resolvedOptions()._engine === 'icu', 'ICU 엔진 사용');"
        L"} else {"
        L"  out(new Intl.NumberFormat('en-US').resolvedOptions()._engine === 'fallback', '폴백 엔진 사용');"
        L"}";

    expect(QJS_ExecScript(code, L"<intl>", L".", on_log, NULL) == 0, L"Intl 스크립트 rc=0");
}

/* ---------------------------------------------------------------- 8. Intl 2단계 */

/* 주의: 비교하는 문자열은 <시간대를 못 박은> 것만 쓴다. 이 PC 는 Asia/Seoul 이라
   timeZone 을 빼면 다른 PC 에서 다른 답이 나와 테스트가 거짓으로 깨진다.
   주의: en-US 의 오전/오후 앞 공백은 ICU 버전마다 U+0020 / U+202F 로 갈린다 —
   그 글자가 끼는 문자열은 <그대로 비교하지 않는다>(24시제나 ko 로 잰다). */
static void test_intl2(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"const icu = Intl.__sc.icu;"
        L"const D = Date.UTC(2026, 8, 20, 6, 4, 5, 123);"
        /* 존재 계약 — ICU 유무와 무관하다 */
        L"out(typeof Intl.DateTimeFormat === 'function', 'Intl.DateTimeFormat');"
        L"out(typeof Intl.PluralRules === 'function', 'Intl.PluralRules');"
        L"out(typeof Intl.RelativeTimeFormat === 'function', 'Intl.RelativeTimeFormat');"
        L"out(typeof Date.prototype.toLocaleString === 'function' &&"
        L"    typeof Date.prototype.toLocaleDateString === 'function' &&"
        L"    typeof Date.prototype.toLocaleTimeString === 'function', 'Date.prototype.toLocale*String');"
        L"out(Intl.__sc.phase === 4, 'Intl.__sc.phase === 4');"
        /* DateTimeFormat — 기본/스타일 */
        L"out(new Intl.DateTimeFormat('en-US',{timeZone:'UTC'}).format(D) === '9/20/2026', 'en-US 기본 날짜');"
        L"out(new Intl.DateTimeFormat('ko-KR',{timeZone:'UTC'}).format(D) === '2026. 9. 20.', 'ko-KR 기본 날짜');"
        L"out(new Intl.DateTimeFormat('ko-KR',{dateStyle:'full',timeZone:'UTC'}).format(D)"
        L"    === '2026\\uB144 9\\uC6D4 20\\uC77C \\uC77C\\uC694\\uC77C', 'ko-KR dateStyle:full');"
        L"out(new Intl.DateTimeFormat('en-US',{dateStyle:'medium',timeZone:'UTC'}).format(D) === 'Sep 20, 2026', 'en-US dateStyle:medium');"
        /* 시각 체계 — 24시제라 오전/오후 공백 문제가 없다 */
        L"out(new Intl.DateTimeFormat('en-US',{hour:'2-digit',minute:'2-digit',hourCycle:'h23',timeZone:'UTC'}).format(D)"
        L"    === '06:04', 'hourCycle:h23');"
        L"out(new Intl.DateTimeFormat('en-US',{hour:'2-digit',minute:'2-digit',hour12:false,timeZone:'UTC'}).format(D)"
        L"    === '06:04', 'hour12:false');"
        L"out(new Intl.DateTimeFormat('en-US',{hour:'numeric',hourCycle:'h11',timeZone:'UTC'}).resolvedOptions().hourCycle"
        L"    === 'h11', \"resolvedOptions().hourCycle === 'h11'\");"
        /* 시간대 */
        L"out(new Intl.DateTimeFormat('en-US',{timeZone:'utc'}).resolvedOptions().timeZone === 'UTC', \"timeZone 'utc' -> 'UTC'\");"
        L"out(new Intl.DateTimeFormat('en-US',{timeZone:'+09:00'}).resolvedOptions().timeZone === '+09:00', 'timeZone 오프셋');"
        L"out(new Intl.DateTimeFormat('en-US',{hour:'2-digit',minute:'2-digit',hourCycle:'h23',timeZone:'+09:00'}).format(D)"
        L"    === '15:04', '오프셋 시간대가 실제로 먹는다');"
        L"let tz = null; try { new Intl.DateTimeFormat('en-US',{timeZone:'Mars/Olympus'}); } catch (e) { tz = e; }"
        L"out(tz instanceof RangeError, '모르는 시간대 -> RangeError');"
        /* 옵션 검증 */
        L"let m1 = null; try { new Intl.DateTimeFormat('en-US',{dateStyle:'full',year:'numeric'}); } catch (e) { m1 = e; }"
        L"out(m1 instanceof TypeError, 'dateStyle + 개별 필드 -> TypeError');"
        L"let m2 = null; try { new Intl.DateTimeFormat('en-US',{fractionalSecondDigits:4}); } catch (e) { m2 = e; }"
        L"out(m2 instanceof RangeError, 'fractionalSecondDigits:4 -> RangeError');"
        L"let m3 = null; try { new Intl.DateTimeFormat('en-US',{weekday:'nope'}); } catch (e) { m3 = e; }"
        L"out(m3 instanceof RangeError, '모르는 weekday -> RangeError');"
        /* 특수값 */
        L"let m4 = null; try { new Intl.DateTimeFormat('en-US').format(NaN); } catch (e) { m4 = e; }"
        L"out(m4 instanceof RangeError, 'format(NaN) -> RangeError');"
        L"out(new Date(NaN).toLocaleString('en-US') === 'Invalid Date', 'Invalid Date 는 예외가 아니다');"
        /* 바인딩된 format */
        L"const df = new Intl.DateTimeFormat('en-US',{timeZone:'UTC'});"
        L"out([D, D].map(df.format).join(';') === '9/20/2026;9/20/2026', 'DateTimeFormat.format 은 바인딩된 함수');"
        /* formatRange — 같은 값이면 사양대로 한 번의 포맷이다 */
        L"out(df.formatRange(D, D) === '9/20/2026', 'formatRange(같은 값) = 한 번의 포맷');"
        L"out(new Intl.DateTimeFormat('en-US',{dateStyle:'medium',timeZone:'UTC'})"
        L"      .formatRange(D, D + 5*86400000).indexOf('Sep 20') === 0, 'formatRange(다른 날)');"
        /* formatToParts — 3단계에서 실제로 구현됐다 */
        L"out(JSON.stringify(df.formatToParts(D)) === JSON.stringify(["
        L"  {type:'month',value:'9'},{type:'literal',value:'/'},{type:'day',value:'20'},"
        L"  {type:'literal',value:'/'},{type:'year',value:'2026'}]),"
        L"  'DateTimeFormat.formatToParts');"
        /* Date.prototype 단축 경로 */
        L"out(new Date(D).toLocaleDateString('en-US',{timeZone:'UTC'}) === '9/20/2026', 'toLocaleDateString');"
        L"out(new Date(D).toLocaleString('ko-KR',{timeZone:'UTC'}).indexOf('2026. 9. 20.') === 0, 'toLocaleString(ko)');"
        L"out(new Date(D).toLocaleTimeString('en-US',{timeZone:'UTC',hourCycle:'h23'}) === '06:04:05', 'toLocaleTimeString(h23)');"
        /* PluralRules */
        L"const prE = new Intl.PluralRules('en');"
        L"out([0,1,2,3].map(n => prE.select(n)).join(',') === 'other,one,other,other', 'en cardinal');"
        L"const prO = new Intl.PluralRules('en',{type:'ordinal'});"
        L"out([1,2,3,4,11,21].map(n => prO.select(n)).join(',') === 'one,two,few,other,other,one', 'en ordinal 1st/2nd/3rd/4th');"
        /* 주의: 한국어는 복수 범주가 하나뿐이다 - 영어 규칙을 들이밀면 여기서 깨진다. */
        L"const prK = new Intl.PluralRules('ko');"
        L"out([0,1,2,100].map(n => prK.select(n)).join(',') === 'other,other,other,other', 'ko 는 복수 범주가 other 하나');"
        L"out(JSON.stringify(prK.resolvedOptions().pluralCategories) === '[\"other\"]', 'ko pluralCategories');"
        L"out(JSON.stringify(prE.resolvedOptions().pluralCategories) === '[\"one\",\"other\"]', 'en pluralCategories');"
        L"out(prE.resolvedOptions().locale === 'en' && prE.resolvedOptions().type === 'cardinal', 'PluralRules resolvedOptions');"
        L"out(new Intl.PluralRules('en-US').resolvedOptions().locale === 'en', '복수 규칙은 언어 단위로 해석된다');"
        L"let m6 = null; try { new Intl.PluralRules('en',{type:'nope'}); } catch (e) { m6 = e; }"
        L"out(m6 instanceof RangeError, '모르는 type -> RangeError');"
        L"out(Array.isArray(Intl.PluralRules.supportedLocalesOf(['en-US'])), 'PluralRules.supportedLocalesOf');"
        /* RelativeTimeFormat */
        L"out(new Intl.RelativeTimeFormat('en').format(-3,'day') === '3 days ago', 'en -3 day');"
        L"out(new Intl.RelativeTimeFormat('en').format(1,'month') === 'in 1 month', 'en +1 month');"
        L"out(new Intl.RelativeTimeFormat('en',{numeric:'auto'}).format(-1,'day') === 'yesterday', \"en numeric:'auto'\");"
        L"out(new Intl.RelativeTimeFormat('ko').format(3,'month') === '3\\uAC1C\\uC6D4 \\uD6C4', 'ko +3 month');"
        L"out(new Intl.RelativeTimeFormat('ko',{numeric:'auto'}).format(1,'day') === '\\uB0B4\\uC77C', \"ko numeric:'auto' -> 내일\");"
        L"out(new Intl.RelativeTimeFormat('en').format(2,'days') === 'in 2 days', '복수형 단위 이름도 받는다');"
        L"const rto = new Intl.RelativeTimeFormat('ko',{numeric:'auto',style:'narrow'}).resolvedOptions();"
        L"out(rto.locale === 'ko' && rto.numeric === 'auto' && rto.style === 'narrow', 'RelativeTimeFormat resolvedOptions');"
        L"let m7 = null; try { new Intl.RelativeTimeFormat('en').format(1,'fortnight'); } catch (e) { m7 = e; }"
        L"out(m7 instanceof RangeError, '모르는 unit -> RangeError');"
        L"let m8 = null; try { new Intl.RelativeTimeFormat('en').format(Infinity,'day'); } catch (e) { m8 = e; }"
        L"out(m8 instanceof RangeError, '무한대 -> RangeError');"
        /* 같은 스켈레톤/로케일이면 캐시를 탄다 - 결과가 흔들리지 않아야 한다 */
        L"let same = true;"
        L"for (let i = 0; i < 200; i++) { if (new Date(D).toLocaleString('ko-KR',{timeZone:'UTC'}) !== new Date(D).toLocaleString('ko-KR',{timeZone:'UTC'})) same = false; }"
        L"out(same, '포매터 캐시를 타도 결과가 같다');"
        /* ICU 가 있을 때만 잴 수 있는 것 */
        L"if (icu) {"
        L"  out(new Intl.DateTimeFormat('de-DE',{dateStyle:'long',timeZone:'UTC'}).format(D) === '20. September 2026', 'de-DE dateStyle:long');"
        L"  out(new Intl.DateTimeFormat('en-US',{hour:'2-digit',minute:'2-digit',hourCycle:'h23',timeZone:'Asia/Seoul'}).format(D)"
        L"      === '15:04', 'IANA 시간대(Asia/Seoul)');"
        L"  out(new Intl.DateTimeFormat('en-US',{hour:'2-digit',minute:'2-digit',hourCycle:'h23',timeZone:'America/New_York'}).format(D)"
        L"      === '02:04', 'IANA 시간대(America/New_York, DST 중)');"
        /* 주의: ECMAScript 는 외삽 그레고리력이다 - ICU 기본값(1582년 전환)이면 3월 17일이 된다. */
        L"  out(new Intl.DateTimeFormat('en-US',{era:'short',year:'numeric',month:'short',day:'numeric',timeZone:'UTC'})"
        L"        .format(Date.UTC(-44, 2, 15)).indexOf('Mar 15') === 0, '기원전 날짜도 외삽 그레고리력');"
        L"  out(new Intl.PluralRules('ru').select(2) === 'few', 'ru cardinal few');"
        L"  out(new Intl.RelativeTimeFormat('en',{style:'short'}).format(2,'hour') === 'in 2 hr.', \"style:'short'\");"
        L"  out(new Intl.DateTimeFormat('en-US').resolvedOptions()._engine === 'icu', 'DateTimeFormat 이 ICU 를 쓴다');"
        L"  out(Intl.__sc.dateInterval === true, 'udtitvfmt_* 가 있다');"
        L"} else {"
        L"  out(new Intl.DateTimeFormat('en-US').resolvedOptions()._engine === 'fallback', 'DateTimeFormat 폴백');"
        L"}";

    expect(QJS_ExecScript(code, L"<intl2>", L".", on_log, NULL) == 0, L"Intl 2단계 스크립트 rc=0");
}

/* ---------------------------------------------------------------- 9. Intl 3단계 */

/* 주의: 조각(parts)은 <구조로> 잰다 — JSON 으로 통째 비교하면 한 글자가 달라도 어디가
   달랐는지 알 수 없고, 로케일 데이터가 조금 바뀌면 통째로 빨개진다. 여기서는
   「어떤 갈래가 어떤 차례로 나왔는가」를 본다(값은 결정적인 것만 짚는다). */
static void test_intl3(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"const icu = Intl.__sc.icu;"
        L"const types = (a) => a.map(p => p.type).join(',');"
        L"const vals = (a) => a.map(p => p.value).join('');"
        L"const D = Date.UTC(2026, 8, 20, 6, 4, 5, 123);"
        /* 존재 계약 — ICU 유무와 무관하다 */
        L"out(typeof Intl.ListFormat === 'function', 'Intl.ListFormat');"
        L"out(typeof Intl.Segmenter === 'function', 'Intl.Segmenter');"
        L"out(typeof Intl.DisplayNames === 'function', 'Intl.DisplayNames');"
        L"out(typeof Intl.Locale === 'function', 'Intl.Locale');"
        L"out(typeof Intl.supportedValuesOf === 'function', 'Intl.supportedValuesOf');"
        /* --- NumberFormat.formatToParts --- */
        L"const nf = new Intl.NumberFormat('en-US');"
        L"out(types(nf.formatToParts(-12345.678)) === 'minusSign,integer,group,integer,decimal,fraction',"
        L"    'NumberFormat parts 갈래');"
        L"out(vals(nf.formatToParts(-12345.678)) === nf.format(-12345.678), 'parts 를 이으면 format 과 같다');"
        L"out(types(nf.formatToParts(NaN)) === 'nan' && types(nf.formatToParts(Infinity)) === 'infinity',"
        L"    'NaN/Infinity parts');"
        L"out(types(new Intl.NumberFormat('en-US',{style:'currency',currency:'USD'}).formatToParts(1234.5))"
        L"    === 'currency,integer,group,integer,decimal,fraction', '통화 parts');"
        L"out(types(new Intl.NumberFormat('en-US',{style:'percent'}).formatToParts(0.256))"
        L"    === 'integer,percentSign', '퍼센트 parts');"
        /* --- 반올림 옵션 --- */
        L"out(new Intl.NumberFormat('en-US',{minimumFractionDigits:2,maximumFractionDigits:2,"
        L"    roundingIncrement:5}).format(1.234) === '1.25', 'roundingIncrement:5 (0.05 단위)');"
        /* 주의: 증분은 maximumFractionDigits 자리로 내린 값이다 - 10/1자리면 1.0 단위다. */
        L"out(new Intl.NumberFormat('en-US',{minimumFractionDigits:1,maximumFractionDigits:1,"
        L"    roundingIncrement:10}).format(1.234) === '1.0', 'roundingIncrement:10 (1.0 단위)');"
        L"out(new Intl.NumberFormat('en-US',{minimumFractionDigits:2,"
        L"    trailingZeroDisplay:'stripIfInteger'}).format(3) === '3', 'trailingZeroDisplay');"
        L"let r1 = null; try { new Intl.NumberFormat('en',{roundingIncrement:3}); } catch (e) { r1 = e; }"
        L"out(r1 instanceof RangeError, '허용되지 않는 roundingIncrement -> RangeError');"
        L"let r2 = null; try { new Intl.NumberFormat('en',{maximumSignificantDigits:3,roundingIncrement:5}); }"
        L"  catch (e) { r2 = e; }"
        L"out(r2 instanceof TypeError, 'roundingIncrement + 유효숫자 -> TypeError');"
        /* --- resolvedOptions 모양이 사양과 같다 --- */
        L"out(JSON.stringify(nf.resolvedOptions()) === JSON.stringify({locale:'en-US',numberingSystem:'latn',"
        L"  style:'decimal',minimumIntegerDigits:1,minimumFractionDigits:0,maximumFractionDigits:3,"
        L"  useGrouping:'auto',notation:'standard',signDisplay:'auto',roundingIncrement:1,"
        L"  roundingMode:'halfExpand',roundingPriority:'auto',trailingZeroDisplay:'auto'}),"
        L"  'NumberFormat resolvedOptions 키·차례가 사양대로');"
        /* 주의: 진단 값은 살려 두되 <비열거>여야 한다 — 안 그러면 JSON.stringify 가 사양과 어긋난다. */
        L"out(nf.resolvedOptions()._engine === (icu ? 'icu' : 'fallback'), '_engine 은 여전히 읽을 수 있다');"
        L"out(Object.keys(nf.resolvedOptions()).indexOf('_engine') < 0, '_engine 은 열거되지 않는다');"
        L"out(Object.keys(Intl).length === 0, 'Object.keys(Intl) 는 빈 배열');"
        L"out(Object.keys(Intl.NumberFormat.prototype).length === 0, '프로토타입 메서드는 비열거');"
        L"out(Object.prototype.toString.call(Intl) === '[object Intl]', 'Intl[Symbol.toStringTag]');"
        /* --- DateTimeFormat parts --- */
        L"const df = new Intl.DateTimeFormat('en-US',{timeZone:'UTC'});"
        L"out(types(df.formatToParts(D)) === 'month,literal,day,literal,year', 'DateTimeFormat parts 갈래');"
        L"out(vals(df.formatToParts(D)) === df.format(D), 'date parts 를 이으면 format 과 같다');"
        L"const dfm = new Intl.DateTimeFormat('en-US',{dateStyle:'medium',timeZone:'UTC'});"
        L"const rp = dfm.formatRangeToParts(D, D + 5*86400000);"
        L"out(rp.every(p => p.source === 'shared' || p.source === 'startRange' || p.source === 'endRange'),"
        L"    'formatRangeToParts 의 source 는 셋 중 하나');"
        L"out(rp.some(p => p.source === 'startRange') && rp.some(p => p.source === 'endRange'),"
        L"    'formatRangeToParts 가 양끝을 가른다');"
        L"out(dfm.formatRangeToParts(D, D).every(p => p.source === 'shared'),"
        L"    '두 끝이 같으면 전부 shared');"
        /* --- RelativeTimeFormat parts --- */
        L"const rtf = new Intl.RelativeTimeFormat('en');"
        L"out(JSON.stringify(rtf.formatToParts(-3,'day')) === JSON.stringify(["
        L"  {type:'integer',value:'3',unit:'day'},{type:'literal',value:' days ago'}]),"
        L"  'RelativeTimeFormat parts');"
        L"out(JSON.stringify(new Intl.RelativeTimeFormat('en',{numeric:'auto'}).formatToParts(-1,'day'))"
        L"    === JSON.stringify([{type:'literal',value:'yesterday'}]), 'auto 는 literal 하나');"
        /* --- ListFormat --- */
        L"out(new Intl.ListFormat('en').format(['a','b','c']) === 'a, b, and c', 'ListFormat en 접속');"
        L"out(new Intl.ListFormat('en',{type:'disjunction'}).format(['a','b']) === 'a or b', 'ListFormat en 선택');"
        L"out(new Intl.ListFormat('ko').format(['\\uD558\\uB098','\\uB458','\\uC14B']) ==="
        L"    '\\uD558\\uB098, \\uB458 \\uBC0F \\uC14B', 'ListFormat ko 접속');"
        L"out(new Intl.ListFormat('en').format([]) === '' && new Intl.ListFormat('en').format(['x']) === 'x',"
        L"    'ListFormat 0개·1개');"
        L"out(types(new Intl.ListFormat('en').formatToParts(['a','b','c']))"
        L"    === 'element,literal,element,literal,element', 'ListFormat parts');"
        L"out(new Intl.ListFormat('en').format(new Set(['a','b'])) === 'a and b', 'ListFormat 은 반복자도 받는다');"
        L"let l1 = null; try { new Intl.ListFormat('en').format(['a',1]); } catch (e) { l1 = e; }"
        L"out(l1 instanceof TypeError, '문자열 아닌 원소 -> TypeError');"
        L"const lro = new Intl.ListFormat('ko',{type:'unit',style:'short'}).resolvedOptions();"
        L"out(lro.locale === 'ko' && lro.type === 'unit' && lro.style === 'short', 'ListFormat resolvedOptions');"
        /* --- Segmenter --- */
        /* 주의: 자소는 <결합 문자·서로게이트 쌍·한글 자모·ZWJ 이모지·CRLF> 를 쪼개지 않아야 한다. */
        L"const g = [...new Intl.Segmenter('ko').segment("
        L"  '\\uD55C\\uAE00\\uAC00\\u0301e\\uD83D\\uDC68\\u200D\\uD83D\\uDC69\\u200D\\uD83D\\uDC67\\r\\n')]"
        L"  .map(s => s.segment);"
        L"out(g.length === 6, '자소 6덩이: ' + g.length);"
        L"out(g[2] === '\\uAC00\\u0301', '결합 문자를 떼지 않는다');"
        L"out(g[4] === '\\uD83D\\uDC68\\u200D\\uD83D\\uDC69\\u200D\\uD83D\\uDC67', 'ZWJ 이모지는 한 덩이');"
        L"out(g[5] === '\\r\\n', 'CRLF 는 한 덩이');"
        L"out([...new Intl.Segmenter('ko').segment('\\u1112\\u1161\\u11AB')].length === 1,"
        L"    '한글 자모 조합은 한 덩이');"
        L"const w = [...new Intl.Segmenter('en',{granularity:'word'}).segment('Hello, world! 123')];"
        L"out(w.length === 7 && w[0].segment === 'Hello' && w[0].isWordLike === true &&"
        L"    w[1].isWordLike === false, '단어 나누기 + isWordLike');"
        L"out(w[3].index === 7 && w[3].input === 'Hello, world! 123', 'index 와 input');"
        L"const segs = new Intl.Segmenter('en',{granularity:'word'}).segment('Hello, world');"
        L"out(segs.containing(3).segment === 'Hello' && segs.containing(5).segment === ',',"
        L"    'Segments.containing');"
        L"out(segs.containing(-1) === undefined && segs.containing(100) === undefined,"
        L"    '범위 밖 containing 은 undefined');"
        L"const sro = new Intl.Segmenter('ko',{granularity:'sentence'}).resolvedOptions();"
        L"out(sro.locale === 'ko' && sro.granularity === 'sentence', 'Segmenter resolvedOptions');"
        L"let s1 = null; try { new Intl.Segmenter('en',{granularity:'nope'}); } catch (e) { s1 = e; }"
        L"out(s1 instanceof RangeError, '모르는 granularity -> RangeError');"
        /* --- DisplayNames --- */
        L"out(new Intl.DisplayNames('ko',{type:'region'}).of('US') === '\\uBBF8\\uAD6D', 'DisplayNames ko 지역');"
        L"out(String(new Intl.DisplayNames('en',{type:'region'}).of('KR')).indexOf('Korea') >= 0,"
        L"    'DisplayNames en 지역');"
        L"out(new Intl.DisplayNames('en',{type:'region',fallback:'code'}).of('QQ') === 'QQ', \"fallback:'code'\");"
        L"out(new Intl.DisplayNames('en',{type:'region',fallback:'none'}).of('QQ') === undefined, \"fallback:'none'\");"
        L"let d1 = null; try { new Intl.DisplayNames('en',{}); } catch (e) { d1 = e; }"
        L"out(d1 instanceof TypeError, 'type 없음 -> TypeError');"
        L"let d2 = null; try { new Intl.DisplayNames('en',{type:'region'}).of('X'); } catch (e) { d2 = e; }"
        L"out(d2 instanceof RangeError, '잘못된 코드 -> RangeError');"
        L"let d3 = null; try { Intl.DisplayNames('en',{type:'region'}); } catch (e) { d3 = e; }"
        L"out(d3 instanceof TypeError, 'new 없이 부르면 TypeError');"
        /* --- supportedValuesOf --- */
        L"out(Intl.supportedValuesOf('unit').length === 45, 'supportedValuesOf(unit) 45개');"
        L"out(Intl.supportedValuesOf('unit').indexOf('meter') >= 0, 'unit 에 meter 가 있다');"
        L"out(Intl.supportedValuesOf('calendar').indexOf('gregory') >= 0, 'calendar 에 gregory');"
        /* 주의: 'UTC' 는 이 목록에 <없다> — 사양이 원하는 것은 「지역을 가리키는」 시간대이고
             Node 도 그렇다(ICU 의 CANONICAL_LOCATION). 자리 없는 Etc/GMT+3 . CET 도 없다. */
        L"out(Intl.supportedValuesOf('timeZone').indexOf('Asia/Seoul') >= 0, 'timeZone 에 Asia/Seoul');"
        L"out(Intl.supportedValuesOf('collation').indexOf('standard') < 0 &&"
        L"    Intl.supportedValuesOf('collation').indexOf('search') < 0,"
        L"    \"collation 에 'standard'/'search' 는 없다\");"
        L"['calendar','collation','currency','numberingSystem','timeZone','unit'].forEach(k => {"
        L"  const v = Intl.supportedValuesOf(k);"
        L"  const sorted = v.slice().sort().join(',') === v.join(',');"
        L"  const uniq = new Set(v).size === v.length;"
        L"  out(Array.isArray(v) && sorted && uniq, 'supportedValuesOf(' + k + ') 정렬·중복없음');"
        L"});"
        L"let v1 = null; try { Intl.supportedValuesOf('nope'); } catch (e) { v1 = e; }"
        L"out(v1 instanceof RangeError, '모르는 key -> RangeError');"
        /* --- Collator 의 -u- 확장 --- */
        L"const c1 = new Intl.Collator('en-US-u-kn-true').resolvedOptions();"
        L"out(c1.numeric === true && c1.locale.indexOf('kn') >= 0, '-u-kn 이 resolvedOptions 에 반영된다');"
        L"const c2 = new Intl.Collator('en-US-u-kf-upper').resolvedOptions();"
        L"out(c2.caseFirst === 'upper' && c2.locale.indexOf('kf-upper') >= 0, '-u-kf 반영');"
        L"out(new Intl.Collator('en-US-u-kn-true',{numeric:false}).resolvedOptions().numeric === false,"
        L"    '옵션이 -u- 확장을 이긴다');"
        /* --- Intl.Locale --- */
        L"const lc = new Intl.Locale('ko-Kore-KR-u-ca-buddhist-nu-latn-kn');"
        L"out(lc.baseName === 'ko-Kore-KR' && lc.language === 'ko' && lc.script === 'Kore' &&"
        L"    lc.region === 'KR', 'Locale 부분태그');"
        L"out(lc.calendar === 'buddhist' && lc.numberingSystem === 'latn' && lc.numeric === true,"
        L"    'Locale -u- 접근자');"
        L"out(new Intl.Locale('en-US',{calendar:'gregory',hourCycle:'h23'}).toString()"
        L"    === 'en-US-u-ca-gregory-hc-h23', 'Locale 옵션');"
        L"out(new Intl.NumberFormat(new Intl.Locale('ko-KR')).resolvedOptions().locale.indexOf('ko') === 0,"
        L"    'Intl.Locale 을 locales 인자로 쓸 수 있다');"
        L"let g1 = null; try { Intl.Locale('ko'); } catch (e) { g1 = e; }"
        L"out(g1 instanceof TypeError, 'Intl.Locale 은 new 가 필요하다');"
        /* --- ICU 가 있을 때만 --- */
        L"if (icu) {"
        L"  out(new Intl.NumberFormat('en-US').formatRange(1,10) === '1\\u201310', 'formatRange');"
        L"  out(new Intl.NumberFormat('en-US').formatRange(3,3) === '~3', 'formatRange(같은 값)');"
        L"  const fr = new Intl.NumberFormat('en-US',{style:'currency',currency:'USD'}).formatRangeToParts(3,5);"
        L"  out(fr.filter(p => p.source === 'startRange').length > 0 &&"
        L"      fr.filter(p => p.source === 'endRange').length > 0, 'formatRangeToParts');"
        L"  out(new Intl.Locale('ko').maximize().toString() === 'ko-Kore-KR', 'Locale.maximize');"
        L"  out(new Intl.Locale('en-Latn-US').minimize().toString() === 'en', 'Locale.minimize');"
        L"  out(Intl.supportedValuesOf('timeZone').length > 300, 'timeZone 목록이 ICU 에서 온다');"
        L"  out(Intl.supportedValuesOf('currency').length > 100, 'currency 목록이 ICU 에서 온다');"
        L"  out(new Intl.DisplayNames('en',{type:'calendar'}).of('gregory').indexOf('Gregorian') === 0,"
        L"      'DisplayNames 달력 이름');"
        L"  out(Intl.__sc.numberParts && Intl.__sc.dateParts && Intl.__sc.listParts,"
        L"      'parts 용 ICU 심볼이 모두 있다');"
        L"} else {"
        L"  out(new Intl.NumberFormat('en-US').resolvedOptions()._engine === 'fallback', '폴백 엔진');"
        L"}";

    expect(QJS_ExecScript(code, L"<intl3>", L".", on_log, NULL) == 0, L"Intl 3단계 스크립트 rc=0");
}

/* ------------------------------------------------ 9-b. Intl 4단계
 *
 * DurationFormat 과 Intl.Locale 의 목록 접근자. 기대값은 Node 24(ICU 78)와 대조해
 * 뽑았고, CLDR 판에 따라 흔들리는 단위 이름은 여기 넣지 않는다 — 여기서 재는 것은
 * <사양이 정한 짜임새>(어느 단위가 어떤 차례로 나오는가, 0 은 언제 보이는가, 소수부가
 * 어디에 붙는가, 어떤 입력이 어떤 예외인가)다.
 */
static void test_intl4(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"const icu = Intl.__sc.icu;"
        L"const types = (a) => a.map(p => p.type).join(',');"
        L"const units = (a) => a.map(p => p.unit === undefined ? '-' : p.unit).join(',');"
        L"const vals = (a) => a.map(p => p.value).join('');"
        L"const D = (l, o) => new Intl.DurationFormat(l, o);"
        /* --- 존재 계약 --- */
        L"out(typeof Intl.DurationFormat === 'function', 'Intl.DurationFormat');"
        L"out(typeof Intl.DurationFormat.supportedLocalesOf === 'function', 'DurationFormat.supportedLocalesOf');"
        L"out(Object.prototype.toString.call(D('en')) === '[object Intl.DurationFormat]',"
        L"    'DurationFormat[Symbol.toStringTag]');"
        L"out(Object.keys(Intl).length === 0, 'Object.keys(Intl) 는 여전히 빈 배열');"
        L"out(Object.keys(Intl.DurationFormat.prototype).length === 0, '프로토타입 메서드는 비열거');"
        L"out(Intl.__sc.phase === 4, '__sc.phase 가 4');"
        /* --- 기본 스타일(en 은 CLDR 판이 달라도 흔들리지 않는다) --- */
        L"out(D('en').format({years:1}) === '1 yr', 'short 기본');"
        L"out(D('en').format({years:2}) === '2 yrs', 'short 복수');"
        L"out(D('en',{style:'long'}).format({hours:1,minutes:2,seconds:3})"
        L"    === '1 hour, 2 minutes, 3 seconds', 'long 세 단위');"
        L"out(D('en',{style:'narrow'}).format({years:1,months:2}) === '1y 2m', 'narrow 는 공백으로 잇는다');"
        L"out(D('en').format({years:0}) === '', '0 은 auto 라 아무것도 내지 않는다');"
        L"out(D('en',{style:'long',yearsDisplay:'always'}).format({years:0}) === '0 years',"
        L"    'yearsDisplay:always 면 0 도 낸다');"
        /* --- digital: 구분자와 2자리 채우기는 <우리가> 짓는다(ICU 무관) --- */
        L"out(D('en',{style:'digital'}).format({hours:1,minutes:2,seconds:3}) === '1:02:03', 'digital h:mm:ss');"
        L"out(D('en',{style:'digital'}).format({seconds:0}) === '0:00:00', 'digital 은 0 도 전부 낸다');"
        L"out(D('en',{style:'digital'}).format({minutes:5}) === '0:05:00', 'digital 분만');"
        L"out(D('en',{style:'digital'}).format({hours:1,minutes:2,seconds:3,milliseconds:456})"
        L"    === '1:02:03.456', 'digital 밀리초는 초의 소수부');"
        L"out(D('en',{style:'digital'}).format({seconds:3,milliseconds:20,microseconds:300,nanoseconds:4000})"
        L"    === '0:00:03.020304', 'ms/us/ns 가 한 소수로 접힌다');"
        L"out(D('en',{style:'digital',fractionalDigits:2}).format({milliseconds:1500})"
        L"    === '0:00:01.50', 'fractionalDigits:2');"
        L"out(D('en',{style:'digital',fractionalDigits:0}).format({hours:1,minutes:2,seconds:3,milliseconds:456})"
        L"    === '1:02:03', 'fractionalDigits:0 은 버린다(trunc)');"
        L"out(D('en',{style:'digital'}).format({minutes:-30}) === '-0:30:00', '음수는 맨 앞에 부호 하나');"
        L"out(D('en',{style:'digital'}).format({hours:-1,minutes:-2,seconds:-3}) === '-1:02:03',"
        L"    '부호는 한 번만 나온다');"
        /* 주의: 구분자는 로케일 자료다 — da/fi/id/si/smn/su 만 '.' 다(CLDR 대조) */
        L"out(D('da',{style:'digital'}).format({hours:1,minutes:2,seconds:3}) === '1.02.03', 'da 는 마침표 구분');"
        L"out(D('fi',{style:'digital'}).format({hours:1,minutes:2,seconds:3}) === '1.02.03', 'fi 는 마침표 구분');"
        L"out(D('ko',{style:'digital'}).format({hours:1,minutes:2,seconds:3}) === '1:02:03', 'ko 는 쌍점 구분');"
        /* --- 단위 옵션 --- */
        L"out(D('en',{style:'short',hours:'2-digit',minutes:'2-digit'}).format({hours:1,minutes:2,seconds:3})"
        L"    === '01:02:03', 'hours:2-digit 이면 분·초도 2자리로 끌려온다');"
        L"out(D('en',{style:'digital',hoursDisplay:'auto'}).format({minutes:2}) === '02:00',"
        L"    'hoursDisplay:auto 면 0시는 사라지고 분이 2자리로 남는다');"
        L"out(D('en',{style:'digital',secondsDisplay:'auto'}).format({minutes:5}) === '0:05',"
        L"    'secondsDisplay:auto');"
        L"out(D('en',{style:'long',minutes:'numeric',seconds:'numeric'}).format({hours:1,minutes:2,seconds:3})"
        L"    === '1 hour, 2:03', '숫자꼴은 한 덩이로 묶이고 앞 단위는 목록으로 이어진다');"
        L"out(D('en',{style:'narrow',daysDisplay:'always'}).format({days:1,hours:0,minutes:0,seconds:0})"
        L"    === '1d', 'narrow daysDisplay:always');"
        /* --- formatToParts: 조각의 갈래·unit·이어붙임 --- */
        L"const p1 = D('en').formatToParts({years:1});"
        L"out(types(p1) === 'integer,literal,unit' && units(p1) === 'year,year,year',"
        L"    '숫자 안의 literal 에도 unit 이 붙는다');"
        L"const p2 = D('en').formatToParts({years:1,months:2});"
        L"out(units(p2).indexOf('year,year,year,-,month') === 0, '목록을 잇는 literal 에는 unit 이 없다');"
        L"const p3 = D('en',{style:'digital'}).formatToParts({hours:1,minutes:2,seconds:3});"
        L"out(types(p3) === 'integer,literal,integer,literal,integer' &&"
        L"    units(p3) === 'hour,-,minute,-,second', 'digital 조각');"
        L"out(vals(p3) === D('en',{style:'digital'}).format({hours:1,minutes:2,seconds:3}),"
        L"    '조각을 이으면 format 과 같다');"
        L"const p4 = D('en',{style:'digital'}).formatToParts({hours:1,minutes:2,seconds:3,milliseconds:456});"
        L"out(types(p4) === 'integer,literal,integer,literal,integer,decimal,fraction' &&"
        L"    units(p4).endsWith('second,second,second'), '소수부는 초에 붙는다');"
        /* --- resolvedOptions: 키·차례·값이 사양대로 --- */
        L"const ro = D('en',{style:'digital'}).resolvedOptions();"
        L"out(Object.keys(ro).length === 23, 'resolvedOptions 키 23개 (' + Object.keys(ro).length + ')');"
        L"out(Object.keys(ro).slice(0,5).join(',') === 'locale,numberingSystem,style,years,yearsDisplay',"
        L"    'resolvedOptions 앞머리 차례');"
        L"out(ro.hours === 'numeric' && ro.minutes === '2-digit' && ro.seconds === '2-digit',"
        L"    'digital 의 시·분·초 스타일');"
        L"out(ro.hoursDisplay === 'always' && ro.yearsDisplay === 'auto', 'digital 의 display 기본값');"
        L"out(ro.milliseconds === 'numeric', 'fractional 은 numeric 으로 보고된다');"
        L"out(ro.fractionalDigits === undefined, '안 준 fractionalDigits 는 키가 없다');"
        L"out(D('en',{fractionalDigits:2}).resolvedOptions().fractionalDigits === 2, '준 fractionalDigits');"
        L"out(ro._engine === (icu ? 'icu' : 'fallback'), 'DurationFormat _engine');"
        L"out(Object.keys(ro).indexOf('_engine') < 0, '_engine 은 비열거');"
        /* --- 오류 경로 --- */
        L"const thr = (f) => { try { f(); return null; } catch (e) { return e; } };"
        L"out(thr(() => D('en').format('P1Y')) instanceof RangeError, '문자열 -> RangeError');"
        L"out(thr(() => D('en').format(1)) instanceof TypeError, '숫자 -> TypeError');"
        L"out(thr(() => D('en').format({})) instanceof TypeError, '빈 객체 -> TypeError');"
        L"out(thr(() => D('en').format({years:1.5})) instanceof RangeError, '정수가 아니면 RangeError');"
        L"out(thr(() => D('en').format({years:1,months:-1})) instanceof RangeError, '부호가 섞이면 RangeError');"
        L"out(thr(() => D('en',{style:'nope'})) instanceof RangeError, '모르는 style -> RangeError');"
        L"out(thr(() => D('en',{years:'numeric'})) instanceof RangeError, 'years 는 numeric 을 받지 않는다');"
        L"out(thr(() => D('en',{fractionalDigits:10})) instanceof RangeError, 'fractionalDigits 0~9');"
        L"out(thr(() => D('en',{milliseconds:'numeric',millisecondsDisplay:'always'})) instanceof RangeError,"
        L"    '소수부로 붙는 단위는 always 로 둘 수 없다');"
        L"out(thr(() => D('en',{hours:'numeric',days:'numeric'})) instanceof RangeError,"
        L"    'days 는 numeric 을 받지 않는다');"
        L"out(thr(() => Intl.DurationFormat('en')) instanceof TypeError, 'new 없이 부르면 TypeError');"
        /* --- Intl.Locale 목록 접근자 --- */
        L"const L = (t) => new Intl.Locale(t);"
        L"['getCalendars','getCollations','getHourCycles','getNumberingSystems','getTimeZones',"
        L" 'getTextInfo','getWeekInfo'].forEach(m =>"
        L"  out(typeof Intl.Locale.prototype[m] === 'function', 'Intl.Locale.prototype.' + m));"
        L"out(L('ko-KR-u-ca-buddhist').getCalendars().join() === 'buddhist', '-u-ca- 가 있으면 그것 하나');"
        L"out(L('en-US-u-hc-h23').getHourCycles().join() === 'h23', '-u-hc- 가 있으면 그것 하나');"
        L"out(L('en-US-u-nu-arab').getNumberingSystems().join() === 'arab', '-u-nu- 가 있으면 그것 하나');"
        L"out(L('en').getTimeZones() === undefined, '지역이 없으면 getTimeZones 는 undefined');"
        L"out(Array.isArray(L('en-US').getTimeZones()), '지역이 있으면 배열');"
        L"const hc = L('en-US').getHourCycles();"
        L"out(hc.length === 1 && /^h(11|12|23|24)$/.test(hc[0]), 'getHourCycles 는 한 개');"
        L"out(L('en-US').getNumberingSystems().length === 1, 'getNumberingSystems 는 한 개');"
        L"const wi = L('en-US').getWeekInfo();"
        L"out(Object.keys(wi).join() === 'firstDay,weekend', 'getWeekInfo 는 firstDay·weekend 뿐');"
        L"out(wi.firstDay >= 1 && wi.firstDay <= 7, 'firstDay 는 1~7');"
        L"out(Array.isArray(wi.weekend) && wi.weekend.every(d => d >= 1 && d <= 7), 'weekend 는 1~7 의 배열');"
        L"out(wi.weekend.slice().sort().join() === wi.weekend.join(), 'weekend 는 오름차순');"
        L"out(L('en-US-u-fw-wed').getWeekInfo().firstDay === 3, '-u-fw- 가 firstDay 를 덮는다');"
        L"out(L('en').getTextInfo().direction === 'ltr', 'en 은 ltr');"
        L"out(L('ar').getTextInfo().direction === 'rtl', 'ar 은 rtl');"
        L"out(L('he').getTextInfo().direction === 'rtl', 'he 는 rtl');"
        L"out(L('ko-KR').getCollations().indexOf('standard') < 0 &&"
        L"    L('ko-KR').getCollations().indexOf('search') < 0,"
        L"    \"getCollations 에 'standard'/'search' 는 없다\");"
        L"const co = L('ko-KR').getCollations();"
        L"out(co.slice().sort().join() === co.join(), 'getCollations 는 정렬돼 있다');"
        /* --- ICU 가 있을 때만 확인되는 로케일 자료 --- */
        L"if (icu) {"
        L"  out(Intl.__sc.localeInfo === 'icu', '__sc.localeInfo = icu');"
        L"  out(L('ko-KR').getCalendars().indexOf('gregory') >= 0 &&"
        L"      L('ko-KR').getCalendars().indexOf('dangi') >= 0, 'ko-KR 달력에 gregory·dangi');"
        L"  out(L('ko-KR').getTimeZones().join() === 'Asia/Seoul', 'ko-KR 시간대');"
        L"  out(L('en-US').getWeekInfo().firstDay === 7, 'en-US 는 일요일 시작');"
        L"  out(L('de-DE').getWeekInfo().firstDay === 1, 'de-DE 는 월요일 시작');"
        L"  out(L('he-IL').getWeekInfo().weekend.join() === '5,6', 'he-IL 주말은 금·토');"
        L"  out(L('en-US').getWeekInfo().weekend.join() === '6,7', 'en-US 주말은 토·일');"
        L"  out(L('ko-KR').getNumberingSystems().join() === 'latn', 'ko-KR 숫자체계');"
        L"  out(D('ko').format({years:1,months:2}) === '1\\uB144 2\\uAC1C\\uC6D4', 'ko short');"
        L"  out(D('ko',{style:'long'}).format({hours:1,minutes:2,seconds:3})"
        L"      === '1\\uC2DC\\uAC04 2\\uBD84 3\\uCD08', 'ko long');"
        L"  out(D('en',{style:'short'}).format({seconds:1234567}) === '1,234,567 sec', '묶기는 켜져 있다');"
        L"  out(D('en',{style:'digital'}).format({seconds:1234567}) === '0:00:1234567',"
        L"      'digital 의 숫자는 묶지 않는다');"
        L"  out(D('en',{numberingSystem:'arab'}).format({years:1}) === '\\u0661 yr',"
        L"      'numberingSystem 옵션');"
        L"} else {"
        L"  out(Intl.__sc.localeInfo === 'fallback', '__sc.localeInfo = fallback');"
        L"}";

    expect(QJS_ExecScript(code, L"<intl4>", L".", on_log, NULL) == 0, L"Intl 4단계 스크립트 rc=0");
}

/* ---------------------------------------------------------------- 9-c. 클래스 ID */

/* 주의: 클래스 ID 는 런타임마다 매긴다. 첫 런타임의 ID 를 다음 런타임에서 그대로 쓰면, 그 뒤에
   클래스를 등록하는 쪽(델파이 자동화의 SCElement·SCMatcher 등)이 같은 번호를 받아 그 객체가
   Intl 파이널라이저로 풀리고 힙이 깨진다. 런타임을 셋 차례로 만들어 매번 확인한다. */
static void test_class_ids(void) {
    const char* src = "[new Intl.NumberFormat('en'), new Intl.Collator('en'), new TextDecoder()]";
    for (int round = 1; round <= 3; round++) {
        JSRuntime* rt = JS_NewRuntime();
        JSContext* ctx = JS_NewContext(rt);
        QJS_InstallRuntime(ctx);

        JSClassID fresh = 0;
        JS_NewClassID(rt, &fresh);
        static JSClassDef probe_def = { "SmokeProbe", NULL, NULL, NULL, NULL };
        int registered = JS_NewClass(rt, fresh, &probe_def) == 0;

        JSValue arr = JS_Eval(ctx, src, strlen(src), "<class-ids>", JS_EVAL_TYPE_GLOBAL);
        int clash = JS_IsException(arr);
        for (uint32_t i = 0; !clash && i < 3; i++) {
            JSValue v = JS_GetPropertyUint32(ctx, arr, i);
            if (JS_GetClassID(v) == fresh) clash = 1;
            JS_FreeValue(ctx, v);
        }
        JS_FreeValue(ctx, arr);

        wchar_t name[96];
        swprintf(name, 96, L"%d번째 런타임: 새 클래스 등록 성공", round);
        expect(registered, name);
        swprintf(name, 96, L"%d번째 런타임: Intl·TextDecoder 의 ID 가 새 클래스와 다르다", round);
        expect(!clash, name);

        QJS_Cleanup(ctx);
        JS_FreeContext(ctx);
        JS_FreeRuntime(rt);
    }
}

/* ICU 를 일부러 못 찾게 하고, 그래도 Intl 이 살아 있는지 본다.
   주의: 이것이 이 기능의 가장 중요한 계약이다 — ICU 없는 PC(윈도우 10 1903 미만)에서
     Intl 이 사라지면 그것을 쓰는 라이브러리가 통째로 다른 경로를 탄다. */
static void test_intl_fallback(void) {
    wchar_t exe[MAX_PATH];
    GetModuleFileNameW(NULL, exe, MAX_PATH);

    wchar_t cmd[MAX_PATH + 64];
    swprintf(cmd, MAX_PATH + 64, L"\"%s\" --intl-fallback", exe);

    /* 주의: 자식 출력을 파일로 돌린다 — 같은 콘솔 핸들에 둘이 쓰면 부모의 줄이 잘린다
       (실측: "] PASS ..." 처럼 앞이 날아간 줄이 나왔다). 실패했을 때만 꺼내 보여 준다. */
    wchar_t logPath[MAX_PATH];
    GetTempPathW(MAX_PATH, logPath);
    wcscat(logPath, L"scqjs_intl_fallback.txt");

    SECURITY_ATTRIBUTES sa;
    memset(&sa, 0, sizeof(sa));
    sa.nLength = sizeof(sa);
    sa.bInheritHandle = TRUE;
    HANDLE hOut = CreateFileW(logPath, GENERIC_WRITE, FILE_SHARE_READ, &sa,
                              CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);

    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    memset(&si, 0, sizeof(si));
    si.cb = sizeof(si);
    memset(&pi, 0, sizeof(pi));
    if (hOut != INVALID_HANDLE_VALUE) {
        si.dwFlags = STARTF_USESTDHANDLES;
        si.hStdOutput = hOut;
        si.hStdError = hOut;
        si.hStdInput = GetStdHandle(STD_INPUT_HANDLE);
    }

    SetEnvironmentVariableW(L"SC_QJS_ICU_DLL", L"sc_no_such_icu.dll");
    BOOL ok = CreateProcessW(NULL, cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi);
    SetEnvironmentVariableW(L"SC_QJS_ICU_DLL", NULL);

    if (!ok) {
        if (hOut != INVALID_HANDLE_VALUE) CloseHandle(hOut);
        expect(0, L"ICU 없음 자식 프로세스 생성");
        return;
    }
    WaitForSingleObject(pi.hProcess, 30000);
    DWORD rc = 1;
    GetExitCodeProcess(pi.hProcess, &rc);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    if (hOut != INVALID_HANDLE_VALUE) CloseHandle(hOut);

    expect(rc == 0, L"ICU 없이도 Intl 이 살아 있다(자식 프로세스)");
    if (rc != 0) {
        FILE* fp = _wfopen(logPath, L"rb");
        if (fp) {
            char line[512];
            while (fgets(line, sizeof(line), fp)) wprintf(L"    (자식) %hs", line);
            fclose(fp);
        }
    }
}

/* 자식 프로세스 모드 — SC_QJS_ICU_DLL 이 없는 DLL 을 가리킨 채 최소 계약만 잰다. */
static int run_intl_fallback_child(void) {
    const wchar_t* code =
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"out(typeof Intl === 'object', 'Intl 존재');"
        L"out(Intl.__sc.icu === false, 'ICU 없음으로 판정');"
        L"out((1234567.891).toLocaleString('ko-KR') === '1,234,567.891', '폴백 그룹+소수');"
        L"out(new Intl.NumberFormat('ko-KR',{style:'currency',currency:'KRW'}).format(1234567) === '\\u20A91,234,567', '폴백 KRW');"
        L"out(new Intl.NumberFormat('en-US',{style:'percent'}).format(0.256) === '26%', '폴백 퍼센트');"
        L"out((2.5).toLocaleString('en-US',{maximumFractionDigits:0}) === '3', '폴백 halfExpand');"
        L"out(new Intl.Collator('en',{numeric:true}).compare('item2','item10') === -1, '폴백 numeric 대조');"
        L"out(new Intl.Collator('en',{sensitivity:'base'}).compare('A','a') === 0, '폴백 base 대조');"
        L"out(new Intl.NumberFormat('en-US').resolvedOptions()._engine === 'fallback', 'resolvedOptions 가 폴백이라고 답함');"
        L"out(new Intl.NumberFormat('ko-KR').resolvedOptions().locale === 'ko', '폴백 locale 은 실제로 쓴 것(ko)');"
        /* --- 2단계 생성자도 ICU 없이 살아 있어야 한다 --- */
        L"const D = Date.UTC(2026, 8, 20, 6, 4, 5, 123);"
        L"out(typeof Intl.DateTimeFormat === 'function' && typeof Intl.PluralRules === 'function' &&"
        L"    typeof Intl.RelativeTimeFormat === 'function', '2단계 생성자 셋이 모두 존재');"
        L"out(Intl.__sc.dateTimeFormat === 'fallback' && Intl.__sc.pluralRules === 'fallback' &&"
        L"    Intl.__sc.relativeTimeFormat === 'fallback', '__sc 가 셋 다 폴백이라고 답함');"
        L"out(new Intl.DateTimeFormat('en-US',{timeZone:'UTC'}).format(D) === '9/20/2026', '폴백 en-US 날짜');"
        L"out(new Intl.DateTimeFormat('ko-KR',{timeZone:'UTC'}).format(D) === '2026. 9. 20.', '폴백 ko-KR 날짜');"
        L"out(new Intl.DateTimeFormat('ko-KR',{dateStyle:'full',timeZone:'UTC'}).format(D)"
        L"    === '2026\\uB144 9\\uC6D4 20\\uC77C \\uC77C\\uC694\\uC77C', '폴백 ko dateStyle:full');"
        L"out(new Intl.DateTimeFormat('en-US',{dateStyle:'medium',timeZone:'UTC'}).format(D) === 'Sep 20, 2026', '폴백 en dateStyle:medium');"
        /* 주의: 한국어 오전/오후 - 폴백이 AM/PM 을 내면 화면이 곧바로 이상해진다 */
        L"out(new Intl.DateTimeFormat('ko-KR',{hour:'numeric',minute:'2-digit',timeZone:'UTC'}).format(D)"
        L"    === '\\uC624\\uC804 6:04', '폴백 ko 오전');"
        L"out(new Intl.DateTimeFormat('ko-KR',{hour:'numeric',minute:'2-digit',timeZone:'+09:00'}).format(D)"
        L"    === '\\uC624\\uD6C4 3:04', '폴백 ko 오후 + 오프셋 시간대');"
        L"out(new Intl.DateTimeFormat('en-US',{hour:'2-digit',minute:'2-digit',hourCycle:'h23',timeZone:'UTC'}).format(D)"
        L"    === '06:04', '폴백 24시제');"
        L"out(new Date(D).toLocaleDateString('en-US',{timeZone:'UTC'}) === '9/20/2026', '폴백 toLocaleDateString');"
        L"out(new Date(NaN).toLocaleString('en-US') === 'Invalid Date', '폴백 Invalid Date');"
        L"out(new Intl.DateTimeFormat('en-US',{timeZone:'utc'}).resolvedOptions().timeZone === 'UTC', '폴백 timeZone 정규화');"
        /* 주의: 폴백이 지원하는 시간대는 UTC·고정 오프셋·이 PC 의 시간대뿐이다 - 나머지는
             조용히 틀린 시각을 내는 대신 또렷하게 거절한다. */
        L"let z = null; try { new Intl.DateTimeFormat('en-US',{timeZone:'America/New_York'}); } catch (e) { z = e; }"
        L"out(z instanceof RangeError, '폴백은 모르는 IANA 시간대를 거절한다');"
        L"out(new Intl.DateTimeFormat('en-US').resolvedOptions()._engine === 'fallback', '폴백 DateTimeFormat _engine');"
        L"out([0,1,2,3].map(n => new Intl.PluralRules('en').select(n)).join(',') === 'other,one,other,other', '폴백 en cardinal');"
        L"out([1,2,3,4,11,21].map(n => new Intl.PluralRules('en',{type:'ordinal'}).select(n)).join(',')"
        L"    === 'one,two,few,other,other,one', '폴백 en ordinal');"
        L"out([0,1,2,100].map(n => new Intl.PluralRules('ko').select(n)).join(',') === 'other,other,other,other', '폴백 ko 는 전부 other');"
        L"out(new Intl.RelativeTimeFormat('en').format(-3,'day') === '3 days ago', '폴백 en 상대시간');"
        L"out(new Intl.RelativeTimeFormat('en',{numeric:'auto'}).format(-1,'day') === 'yesterday', '폴백 en 상대시간 auto');"
        L"out(new Intl.RelativeTimeFormat('ko').format(3,'month') === '3\\uAC1C\\uC6D4 \\uD6C4', '폴백 ko 상대시간');"
        L"out(new Intl.RelativeTimeFormat('ko',{numeric:'auto'}).format(1,'day') === '\\uB0B4\\uC77C', '폴백 ko 상대시간 auto');"
        /* --- 3단계 생성자도 ICU 없이 살아 있어야 한다 --- */
        L"const types = (a) => a.map(p => p.type).join(',');"
        L"const vals = (a) => a.map(p => p.value).join('');"
        L"out(typeof Intl.ListFormat === 'function' && typeof Intl.Segmenter === 'function' &&"
        L"    typeof Intl.DisplayNames === 'function' && typeof Intl.Locale === 'function' &&"
        L"    typeof Intl.supportedValuesOf === 'function', '3단계 생성자가 모두 존재');"
        L"out(Intl.__sc.phase === 4 && Intl.__sc.listFormat === 'fallback' &&"
        L"    Intl.__sc.segmenter === 'fallback' && Intl.__sc.displayNames === 'fallback',"
        L"    '__sc 가 3단계도 폴백이라고 답함');"
        /* 주의: 폴백의 조각은 <우리가 지은 글자>라 정확해야 한다 - 이으면 format 과 같다. */
        L"const fnf = new Intl.NumberFormat('en-US');"
        L"out(types(fnf.formatToParts(-12345.678)) === 'minusSign,integer,group,integer,decimal,fraction',"
        L"    '폴백 NumberFormat parts');"
        L"out(vals(fnf.formatToParts(-12345.678)) === fnf.format(-12345.678), '폴백 parts 를 이으면 format');"
        L"out(types(fnf.formatToParts(NaN)) === 'nan', '폴백 NaN parts');"
        L"out(types(new Intl.NumberFormat('ko-KR',{style:'currency',currency:'KRW'}).formatToParts(1234567))"
        L"    === 'currency,integer,group,integer,group,integer', '폴백 통화 parts');"
        L"const fdf = new Intl.DateTimeFormat('en-US',{timeZone:'UTC'});"
        L"out(types(fdf.formatToParts(D)) === 'month,literal,day,literal,year', '폴백 날짜 parts');"
        L"out(vals(fdf.formatToParts(D)) === fdf.format(D), '폴백 날짜 parts 를 이으면 format');"
        L"out(new Intl.DateTimeFormat('en-US',{dateStyle:'medium',timeZone:'UTC'})"
        L"      .formatRangeToParts(D,D).every(p => p.source === 'shared'), '폴백 구간 parts(같은 값)');"
        L"out(JSON.stringify(new Intl.RelativeTimeFormat('en').formatToParts(-3,'day')) ==="
        L"    JSON.stringify([{type:'integer',value:'3',unit:'day'},{type:'literal',value:' days ago'}]),"
        L"    '폴백 상대시간 parts');"
        L"out(new Intl.ListFormat('en').format(['a','b','c']) === 'a, b, and c', '폴백 ListFormat en');"
        L"out(new Intl.ListFormat('ko').format(['\\uD558\\uB098','\\uB458','\\uC14B']) ==="
        L"    '\\uD558\\uB098, \\uB458 \\uBC0F \\uC14B', '폴백 ListFormat ko');"
        L"out(types(new Intl.ListFormat('en').formatToParts(['a','b']))"
        L"    === 'element,literal,element', '폴백 ListFormat parts');"
        /* 주의: 폴백 자소 나누기 - 결합 문자 . 자모 . ZWJ 이모지 . 국기 . CRLF */
        L"const fg = [...new Intl.Segmenter('ko').segment("
        L"  '\\uD55C\\uAE00\\uAC00\\u0301e\\uD83D\\uDC68\\u200D\\uD83D\\uDC69\\u200D\\uD83D\\uDC67"
        L"\\uD83C\\uDDF0\\uD83C\\uDDF7\\r\\n')].map(s => s.segment);"
        L"out(fg.length === 7, '폴백 자소 7덩이: ' + fg.length);"
        L"out(fg[2] === '\\uAC00\\u0301', '폴백 결합 문자');"
        L"out(fg[4] === '\\uD83D\\uDC68\\u200D\\uD83D\\uDC69\\u200D\\uD83D\\uDC67', '폴백 ZWJ 이모지');"
        L"out(fg[5] === '\\uD83C\\uDDF0\\uD83C\\uDDF7', '폴백 국기(지역 표시자 2개)');"
        L"out(fg[6] === '\\r\\n', '폴백 CRLF');"
        L"out([...new Intl.Segmenter('ko').segment('\\u1112\\u1161\\u11AB')].length === 1,"
        L"    '폴백 한글 자모 조합');"
        L"const fw = [...new Intl.Segmenter('en',{granularity:'word'}).segment('Hello, world! 123')];"
        L"out(fw.length === 7 && fw[0].segment === 'Hello' && fw[0].isWordLike === true,"
        L"    '폴백 단어 나누기');"
        L"out([...new Intl.Segmenter('en',{granularity:'sentence'}).segment('One. Two! Three?')]"
        L"      .map(s => s.segment).join('|') === 'One. |Two! |Three?', '폴백 문장 나누기');"
        L"out(new Intl.DisplayNames('ko',{type:'region'}).of('US') === '\\uBBF8\\uAD6D', '폴백 DisplayNames ko');"
        L"out(new Intl.DisplayNames('en',{type:'region'}).of('KR') === 'South Korea', '폴백 DisplayNames en');"
        L"out(new Intl.DisplayNames('en',{type:'region',fallback:'none'}).of('QQ') === undefined,"
        L"    \"폴백 DisplayNames fallback:'none'\");"
        L"out(Intl.supportedValuesOf('unit').length === 45, '폴백 supportedValuesOf(unit)');"
        L"out(Intl.supportedValuesOf('timeZone').indexOf('UTC') >= 0, '폴백 supportedValuesOf(timeZone)');"
        L"const flc = new Intl.Locale('ko-KR-u-ca-buddhist-kn');"
        L"out(flc.toString() === 'ko-KR-u-ca-buddhist-kn' && flc.language === 'ko' &&"
        L"    flc.region === 'KR' && flc.calendar === 'buddhist' && flc.numeric === true,"
        L"    '폴백 Intl.Locale');"
        L"out(new Intl.Collator('en-US-u-kn-true').resolvedOptions().numeric === true,"
        L"    '폴백에서도 -u-kn 이 먹는다');"
        L"out(Object.keys(fnf.resolvedOptions()).indexOf('_engine') < 0, '폴백 _engine 도 비열거');"
        /* --- 4단계도 ICU 없이 살아 있어야 한다 --- */
        L"const FD = (l, o) => new Intl.DurationFormat(l, o);"
        L"out(typeof Intl.DurationFormat === 'function' &&"
        L"    typeof Intl.Locale.prototype.getWeekInfo === 'function', '4단계 API 가 존재');"
        L"out(Intl.__sc.durationFormat === 'fallback' && Intl.__sc.localeInfo === 'fallback',"
        L"    '__sc 가 4단계도 폴백이라고 답함');"
        /* 주의: digital 은 폴백에서도 <온전하다> — 숫자와 ':' 는 ICU 가 아니라 우리가 짓는다. */
        L"out(FD('en',{style:'digital'}).format({hours:1,minutes:2,seconds:3}) === '1:02:03',"
        L"    '폴백 digital');"
        L"out(FD('en',{style:'digital'}).format({hours:1,minutes:2,seconds:3,milliseconds:456})"
        L"    === '1:02:03.456', '폴백 digital 소수부');"
        L"out(FD('en',{style:'digital'}).format({minutes:-30}) === '-0:30:00', '폴백 digital 음수');"
        L"out(FD('da',{style:'digital'}).format({hours:1,minutes:2,seconds:3}) === '1.02.03',"
        L"    '폴백에서도 da 는 마침표 구분');"
        /* 단위 이름은 ko/en 표만 안다 — 무엇이 답했는지는 locale 이 말한다. */
        L"out(FD('en').format({years:1}) === '1 yr' && FD('en').format({years:2}) === '2 yrs',"
        L"    '폴백 short 단위 이름');"
        L"out(FD('en',{style:'long'}).format({hours:1,minutes:2,seconds:3})"
        L"    === '1 hour, 2 minutes, 3 seconds', '폴백 long');"
        L"out(FD('en',{style:'narrow'}).format({years:1,months:2}) === '1y 2m', '폴백 narrow');"
        L"out(FD('ko').format({years:1,months:2}) === '1\\uB144 2\\uAC1C\\uC6D4', '폴백 ko');"
        L"out(FD('de').resolvedOptions().locale === 'en', '폴백 locale 은 실제로 쓴 것(en)');"
        L"out(FD('en').resolvedOptions()._engine === 'fallback', '폴백 DurationFormat _engine');"
        L"const fp = FD('en').formatToParts({years:1,months:2});"
        L"out(fp.map(p => p.type).join(',') === 'integer,literal,unit,literal,integer,literal,unit',"
        L"    '폴백 조각 갈래');"
        L"out(fp.map(p => p.value).join('') === FD('en').format({years:1,months:2}),"
        L"    '폴백 조각을 이으면 format');"
        L"out(fp[3].unit === undefined && fp[0].unit === 'year', '폴백도 목록 literal 에는 unit 이 없다');"
        /* Intl.Locale 목록 접근자 — 사양이 「자료 없음」에 대해 적어 둔 값 */
        L"const FL = (t) => new Intl.Locale(t);"
        L"out(FL('ko-KR').getCalendars().join() === 'gregory', '폴백 getCalendars');"
        L"out(FL('ko-KR').getCollations().join() === 'emoji,eor', '폴백 getCollations');"
        L"out(FL('ko-KR').getHourCycles().join() === 'h23', '폴백 getHourCycles');"
        L"out(FL('ko-KR').getNumberingSystems().join() === 'latn', '폴백 getNumberingSystems');"
        L"out(FL('ko-KR').getTimeZones().length === 0, '폴백 getTimeZones 는 빈 목록');"
        L"out(FL('en').getTimeZones() === undefined, '폴백도 지역이 없으면 undefined');"
        L"out(FL('ko-KR-u-ca-buddhist').getCalendars().join() === 'buddhist', '폴백도 -u-ca- 는 지킨다');"
        L"out(FL('en').getTextInfo().direction === 'ltr' && FL('ar').getTextInfo().direction === 'rtl' &&"
        L"    FL('he-IL').getTextInfo().direction === 'rtl' && FL('ur-PK').getTextInfo().direction === 'rtl',"
        L"    '폴백 쓰기 방향');"
        L"out(JSON.stringify(FL('en-US').getWeekInfo()) === JSON.stringify({firstDay:1,weekend:[6,7]}),"
        L"    '폴백 주 정보는 CLDR 뿌리 값');"
        L"out(FL('en-US').getWeekInfo()._engine === 'fallback' &&"
        L"    FL('en-US').getTextInfo()._engine === 'fallback', '폴백 목록 접근자 _engine');"
        L"out(FL('en-US-u-fw-sun').getWeekInfo().firstDay === 7, '폴백도 -u-fw- 는 지킨다');";

    g_pass = g_fail = 0;
    QJS_ExecScript(code, L"<intl-fallback>", L".", on_log, NULL);
    wprintf(L"[log] (자식) %d PASS, %d FAIL\n", g_pass, g_fail);
    return g_fail ? 1 : 0;
}

/* ------------------------------------------------ 10. fetch 취소 / 타임아웃 */

/* 전송 속도를 우리가 정하는 최소 HTTP 서버.
 *   GET /slow?n=<덩어리수>&ms=<간격>&stall=<멈춤>
 *                                     — 헤더를 보내고 stall ms 를 멈춘 뒤(기본 0)
 *                                       n*16KB 를 ms 간격으로 흘린다(기본 100*50 = 5초)
 *   GET /drip                         — 헤더와 첫 256바이트만 보내고 40초를 멈춘다
 *                                       (수신 타임아웃이 드러나는 유일한 모양 — 응답을
 *                                        아예 안 보내면 그 대기가 WinHttpSendRequest 안에
 *                                        묻혀 타임아웃 설정과 무관하게 ~4초가 된다)
 *   그 밖                             — 즉시 200 "ok"
 *
 * 주의: 외부 서버에 기대지 않는 까닭: "중단이 전송을 정말 끊었는가" 는 <서버가 클라이언트의
 *   이탈을 봤는가> 로만 증명된다. 그러려면 서버가 우리 것이어야 한다. */

#define SC_SLOW_CHUNK 16384

typedef struct SlowServer {
    SOCKET listener;
    int    port;
    HANDLE accept_thread;
    volatile LONG stop;
    volatile LONG conns;       /* 받은 연결 수 */
    volatile LONG completed;   /* 끝까지 보낸 응답 수 */
    volatile LONG dropped;     /* 클라이언트가 먼저 끊어 중간에 실패한 응답 수 */
    volatile LONG live;        /* 도는 핸들러 수 */
} SlowServer;

typedef struct SlowConn {
    SlowServer* srv;
    SOCKET s;
} SlowConn;

static int slow_qint(const char* req, const char* key, int dflt) {
    const char* p = strstr(req, key);
    if (!p) return dflt;
    p += strlen(key);
    int v = atoi(p);
    return v > 0 ? v : dflt;
}

static DWORD WINAPI slow_conn_proc(LPVOID arg) {
    static char payload[SC_SLOW_CHUNK];   /* 내용은 상관없다 — 읽기만 한다 */
    SlowConn* c = (SlowConn*)arg;
    SlowServer* srv = c->srv;
    SOCKET s = c->s;
    char req[4096];
    int got = 0;
    free(c);

    req[0] = '\0';
    while (got < (int)sizeof(req) - 1) {
        int n = recv(s, req + got, (int)sizeof(req) - 1 - got, 0);
        if (n <= 0) break;
        got += n;
        req[got] = '\0';
        if (strstr(req, "\r\n\r\n")) break;
    }

    if (strstr(req, "GET /redir ")) {
        char resp[256];
        int rlen = sprintf(resp,
            "HTTP/1.1 302 Found\r\nLocation: /fast\r\n"
            "Content-Length: 0\r\nConnection: close\r\n\r\n");
        send(s, resp, rlen, 0);
        InterlockedIncrement(&srv->completed);
    } else if (strstr(req, "/drip")) {
        char hdr[256];
        int hlen = sprintf(hdr,
            "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\n"
            "Content-Length: 1048576\r\nConnection: close\r\n\r\n");
        send(s, hdr, hlen, 0);
        send(s, payload, 256, 0);
        for (int i = 0; i < 1600 && !srv->stop; i++) Sleep(25);
        InterlockedIncrement(&srv->dropped);
    } else if (strstr(req, "/slow")) {
        int chunks = slow_qint(req, "n=", 100);
        int gap = slow_qint(req, "ms=", 50);
        int stall = slow_qint(req, "stall=", 0);
        char hdr[256];
        int hlen = sprintf(hdr,
            "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\n"
            "Content-Length: %d\r\nConnection: close\r\n\r\n",
            chunks * SC_SLOW_CHUNK);
        int ok = (send(s, hdr, hlen, 0) == hlen);
        /* 주의: stall — 헤더만 보내고 이만큼 <아무것도 보내지 않는다>. 「받는 중이 아니다」를
           만드는 유일한 모양이고, 그 뒤 다시 흘려 보내야 <클라이언트가 떠났음을 서버가
           관측>할 수 있다(/drip 은 끝까지 멈춰 있어 이탈을 증명하지 못한다). */
        for (int i = 0; ok && i < stall / 25 && !srv->stop; i++) Sleep(25);
        for (int i = 0; ok && i < chunks; i++) {
            Sleep(gap);
            if (srv->stop) { ok = 0; break; }
            if (send(s, payload, SC_SLOW_CHUNK, 0) != SC_SLOW_CHUNK) ok = 0;
        }
        if (ok) InterlockedIncrement(&srv->completed);
        else    InterlockedIncrement(&srv->dropped);
    } else {
        char resp[256];
        int rlen = sprintf(resp,
            "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n"
            "Content-Length: 2\r\nConnection: close\r\n\r\nok");
        send(s, resp, rlen, 0);
        InterlockedIncrement(&srv->completed);
    }

    shutdown(s, SD_BOTH);
    closesocket(s);
    InterlockedDecrement(&srv->live);
    return 0;
}

static DWORD WINAPI slow_accept_proc(LPVOID arg) {
    SlowServer* srv = (SlowServer*)arg;
    for (;;) {
        SOCKET s = accept(srv->listener, NULL, NULL);
        if (s == INVALID_SOCKET) break;
        if (srv->stop) { closesocket(s); break; }
        InterlockedIncrement(&srv->conns);
        InterlockedIncrement(&srv->live);
        SlowConn* c = (SlowConn*)malloc(sizeof(SlowConn));
        if (!c) { closesocket(s); InterlockedDecrement(&srv->live); continue; }
        c->srv = srv; c->s = s;
        HANDLE h = CreateThread(NULL, 0, slow_conn_proc, c, 0, NULL);
        if (h) CloseHandle(h);
        else { closesocket(s); free(c); InterlockedDecrement(&srv->live); }
    }
    return 0;
}

static int slow_server_start(SlowServer* srv) {
    WSADATA wsa;
    struct sockaddr_in a;
    int alen = (int)sizeof(a);
    memset(srv, 0, sizeof(*srv));
    srv->listener = INVALID_SOCKET;
    if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) return 0;
    srv->listener = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (srv->listener == INVALID_SOCKET) return 0;
    memset(&a, 0, sizeof(a));
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    a.sin_port = 0;                      /* 임의 포트 — 다른 세션과 부딪치지 않게 */
    if (bind(srv->listener, (struct sockaddr*)&a, sizeof(a)) != 0) return 0;
    if (listen(srv->listener, 64) != 0) return 0;
    if (getsockname(srv->listener, (struct sockaddr*)&a, &alen) != 0) return 0;
    srv->port = ntohs(a.sin_port);
    srv->accept_thread = CreateThread(NULL, 0, slow_accept_proc, srv, 0, NULL);
    return srv->accept_thread != NULL;
}

static void slow_server_quiesce(SlowServer* srv) {
    for (int i = 0; i < 300 && srv->live > 0; i++) Sleep(10);
}

static void slow_server_stop(SlowServer* srv) {
    srv->stop = 1;
    closesocket(srv->listener);
    if (srv->accept_thread) {
        WaitForSingleObject(srv->accept_thread, 3000);
        CloseHandle(srv->accept_thread);
        srv->accept_thread = NULL;
    }
    slow_server_quiesce(srv);
    WSACleanup();
}

static DWORD proc_handles(void) {
    DWORD n = 0;
    if (!GetProcessHandleCount(GetCurrentProcess(), &n)) n = 0;
    return n;
}

static SIZE_T proc_private_kb(void) {
    PROCESS_MEMORY_COUNTERS_EX pmc;
    memset(&pmc, 0, sizeof(pmc));
    pmc.cb = sizeof(pmc);
    if (!GetProcessMemoryInfo(GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS*)&pmc, sizeof(pmc))) return 0;
    return pmc.PrivateUsage / 1024;
}

/* 10-a. 취소가 실제로 전송을 끊는가 + 요청별 타임아웃 */
static void test_fetch_abort(void) {
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"취소 테스트 서버 시작"); return; }
    expect(1, L"취소 테스트 서버 시작");

    wchar_t code[8192];
    swprintf(code, 8192,
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"const U = 'http://127.0.0.1:%d';"
        L"const SLOW = U + '/slow?n=100&ms=50';"   /* 5초짜리 전송 */
        L"out(typeof __scFetchAbort === 'function', '__scFetchAbort 설치');"
        /* (1) 다운로드 중 중단 — 5초 전송이 훨씬 일찍 끝나야 한다 */
        L"const p1 = fetch(SLOW);"
        L"const id1 = p1.__scFetchId;"
        L"out(typeof id1 === 'number' && id1 > 0, 'fetch Promise 에 __scFetchId');"
        L"const t1 = Date.now();"
        L"setTimeout(() => out(__scFetchAbort(id1) === true, '진행 중 취소는 true'), 300);"
        L"p1.then(() => out(false, '취소했는데 완료됐다'), e => {"
        L"  const dt = Date.now() - t1;"
        L"  out(e && e.name === 'AbortError', '취소 → AbortError (' + (e && e.name) + ')');"
        L"  out(dt < 2500, '5초 전송이 취소로 끊긴다 (' + dt + 'ms)');"
        L"});"
        /* (2) 보내기 전 취소 — 워커가 시작하기도 전에 표시만 남는다 */
        L"const p2 = fetch(SLOW);"
        L"out(__scFetchAbort(p2.__scFetchId) === true, 'fetch 직후 즉시 취소도 true');"
        L"const t2 = Date.now();"
        L"p2.then(() => out(false, '즉시 취소했는데 완료됐다'),"
        L"        e => out(e && e.name === 'AbortError' && Date.now() - t2 < 2000, '보내기 전 취소 → AbortError'));"
        /* (3) 완료 후 취소는 무해한 no-op */
        L"const p3 = fetch(U + '/fast');"
        L"const id3 = p3.__scFetchId;"
        L"p3.then(r => {"
        L"  out(r.status === 200 && r.body === 'ok', '완료 응답 본문 ok');"
        L"  out(__scFetchAbort(id3) === false, '완료 후 취소는 false(no-op)');"
        L"  out(__scFetchAbort(987654321) === false, '모르는 id 취소는 false');"
        L"  out(__scFetchAbort(0) === false, 'id 0 취소는 false');"
        L"}, e => out(false, '/fast 실패: ' + e.message));"
        , srv.port);

    expect(QJS_ExecScript(code, L"<fetch-abort>", L".", on_log, NULL) == 0, L"fetch 취소 스크립트 rc=0");

    slow_server_quiesce(&srv);
    wprintf(L"    서버: 연결 %ld, 완료 %ld, 이탈 %ld\n", srv.conns, srv.completed, srv.dropped);
    /* 주의: 이것이 "정말 끊겼다" 의 유일한 증거다 — 서버가 보내던 중 연결이 사라졌다. */
    expect(srv.dropped >= 1, L"서버가 클라이언트 이탈을 관측(전송이 실제로 끊겼다)");
    expect(srv.completed >= 1, L"취소하지 않은 요청은 정상 완료");
    slow_server_stop(&srv);
}

/* 10-b. 타임아웃 — 컨텍스트 기본값(QJS_SetFetchTimeouts)과 요청별 덮어쓰기
 *
 * 주의: 같은 경로를 두 번 돌아 <차이>를 본다. 그리고 차이를 <올라가는 쪽>으로 잰다 —
 *   WinHTTP 의 수신 타임아웃은 멈춘 소켓에서 3~4초의 바닥을 갖는 듯해(실측 2026-09-20:
 *   300ms 를 줘도 3.1초, 1500ms 를 줘도 4.0초) 작은 값끼리 비교하면 아무것도 증명하지
 *   못한다. 「요청별로 <더 길게> 줬더니 실제로 더 오래 기다렸다」는 그 바닥에 걸리지 않는다. */
static void test_fetch_timeouts(void) {
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"타임아웃 테스트 서버 시작"); return; }

    JSRuntime* rt = JS_NewRuntime();
    JSContext* ctx = JS_NewContext(rt);
    QJSOptions o;
    memset(&o, 0, sizeof(o));
    o.size = (uint32_t)sizeof(o);
    o.features = QJS_FEATURE_ALL;
    o.consoleCallback = on_log;
    QJS_InstallRuntimeEx(ctx, &o);

    expect(QJS_SetFetchTimeouts(ctx, 5000, 500) == 0, L"QJS_SetFetchTimeouts");
    expect(QJS_SetFetchTimeouts(NULL, 1, 1) == -1, L"런타임 없는 ctx 는 -1");

    char src[2048];
    sprintf(src,
        "const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        "const U = 'http://127.0.0.1:%d/drip';"
        "const timed = opt => { const t = Date.now();"
        "  return fetch(U, opt).then(() => -1, () => Date.now() - t); };"
        /* 컨텍스트 기본 500ms(내장 30초를 대신한다) → 요청별 9000ms 로 덮어쓰기 */
        "timed({}).then(a => timed({ timeout: 9000 }).then(b => {"
        "  console.log('    컨텍스트 기본 500ms: ' + a + 'ms, 요청별 9000ms: ' + b + 'ms');"
        "  out(a > 0 && b > 0, '두 요청 모두 타임아웃으로 끝났다');"
        "  out(a < 15000, '컨텍스트 기본값이 내장 30초를 대신한다 (' + a + 'ms)');"
        "  out(b - a >= 2500, '요청별 timeout 이 컨텍스트 기본값을 덮는다 (차 ' + (b - a) + 'ms)');"
        "}));", srv.port);
    JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<fetch-timeout>", JS_EVAL_TYPE_GLOBAL));
    QJS_RunEventLoopEx(ctx, 60000, NULL, NULL, NULL);

    QJS_Cleanup(ctx);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);
    slow_server_stop(&srv);
}

/* 10-c. redirect: 'manual' — 따라가지 않고 3xx 를 그대로 준다(JS 등급의 수동 따라가기가 기대는 자리) */
static void test_fetch_redirect(void) {
    /* 호스트(FBPlugin.Js)는 이 비트가 없으면 JS 확장을 싣지 않는다 — 옛 DLL 은 redirect:'manual' 을 조용히 무시한다. */
    expect((QJS_GetFeatures() & QJS_CAP_FETCH_REDIRECT_MANUAL) != 0, L"QJS_GetFeatures 가 redirect manual 비트를 알린다");
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"리디렉션 테스트 서버 시작"); return; }

    wchar_t code[4096];
    swprintf(code, 4096,
        L"const out = (c, m) => console.log((c ? 'PASS ' : 'FAIL ') + m);"
        L"const U = 'http://127.0.0.1:%d';"
        L"fetch(U + '/redir', { redirect: 'manual' }).then(r => {"
        L"  out(r.status === 302, 'manual 은 302 를 그대로 (' + r.status + ')');"
        L"  out(/Location: \\/fast/i.test(r.headers), 'Location 머리가 온다');"
        L"  return fetch(U + '/redir');"
        L"}).then(r => out(r.status === 200 && r.body === 'ok', '기본은 따라간다 (' + r.status + ')'),"
        L"        e => out(false, '리디렉션 실패: ' + e.message));"
        , srv.port);

    expect(QJS_ExecScript(code, L"<fetch-redirect>", L".", on_log, NULL) == 0, L"리디렉션 스크립트 rc=0");
    slow_server_stop(&srv);
}

/* 10-c. 200회 중단 — job·버퍼·핸들이 남지 않는가 */
static void test_fetch_abort_leak(void) {
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"누수 테스트 서버 시작"); return; }

    JSRuntime* rt = JS_NewRuntime();
    JSContext* ctx = JS_NewContext(rt);
    QJSOptions o;
    memset(&o, 0, sizeof(o));
    o.size = (uint32_t)sizeof(o);
    o.features = QJS_FEATURE_ALL;
    o.consoleCallback = on_log;
    QJS_InstallRuntimeEx(ctx, &o);

    /* 루프 본체 — 한 번에 하나씩 띄우고 15ms 뒤에 끊는다.
       주의: 끝났다고 알리는 시점은 "마지막 abort 를 불렀을 때" 가 아니라 "n 개가 모두 settle
         됐을 때" 다 — 예전에 그것을 안 기다려 done=199 로 새는 것처럼 보였다. */
    const char* src =
        "globalThis.__done = 0;"
        "globalThis.__bad = 0;"
        "globalThis.runAborts = function (url, n, cb) {"
        "  let i = 0;"
        "  const wait = () => { if (__done + __bad >= n) cb(); else setTimeout(wait, 5); };"
        "  const step = () => {"
        "    if (i >= n) { wait(); return; }"
        "    i++;"
        "    const p = fetch(url);"
        "    const id = p.__scFetchId;"
        "    p.then(() => { __bad++; }, e => { if (e && e.name === 'AbortError') __done++; else __bad++; });"
        "    setTimeout(() => { __scFetchAbort(id); setTimeout(step, 0); }, 15);"
        "  };"
        "  step();"
        "};"
        "globalThis.batch = function (url, n, tag) {"
        "  __done = 0; __bad = 0;"
        "  return new Promise(res => runAborts(url, n, () => {"
        "    console.log((__done === n && __bad === 0 ? 'PASS ' : 'FAIL ') +"
        "      tag + ' ' + n + '회 중단 전부 AbortError (done=' + __done + ', bad=' + __bad + ')');"
        "    res();"
        "  }));"
        "};";
    JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<leak-setup>", JS_EVAL_TYPE_GLOBAL));

    /* 주의: 두 차례로 나눠 잰다. 1회차는 스레드풀·WinHTTP 의 일회성 성장이 섞이므로
       <2회차의 증가분>만이 "요청마다 새는가" 를 말해 준다. */
    char run[512];
    DWORD h[3];
    SIZE_T m[3];
    const wchar_t* tag[2] = { L"1회차", L"2회차" };

    sprintf(run, "batch('http://127.0.0.1:%d/slow?n=200&ms=20', 20, '예열');", srv.port);
    JS_FreeValue(ctx, JS_Eval(ctx, run, strlen(run), "<leak-warm>", JS_EVAL_TYPE_GLOBAL));
    QJS_RunEventLoopEx(ctx, 60000, NULL, NULL, NULL);
    slow_server_quiesce(&srv);
    Sleep(300);
    h[0] = proc_handles();
    m[0] = proc_private_kb();

    for (int k = 0; k < 2; k++) {
        sprintf(run, "batch('http://127.0.0.1:%d/slow?n=200&ms=20', 200, '%s');",
            srv.port, k == 0 ? "1st" : "2nd");
        JS_FreeValue(ctx, JS_Eval(ctx, run, strlen(run), "<leak-loop>", JS_EVAL_TYPE_GLOBAL));
        QJS_RunEventLoopEx(ctx, 180000, NULL, NULL, NULL);
        slow_server_quiesce(&srv);
        Sleep(300);
        h[k + 1] = proc_handles();
        m[k + 1] = proc_private_kb();
        wprintf(L"    %s 200회: 핸들 %lu -> %lu (차 %+ld), private %llu -> %llu KB (차 %+lld)\n",
            tag[k], h[k], h[k + 1], (long)h[k + 1] - (long)h[k],
            (unsigned long long)m[k], (unsigned long long)m[k + 1],
            (long long)m[k + 1] - (long long)m[k]);
    }

    {
        char run2[512];
        DWORD hb = proc_handles();
        sprintf(run2,
            "globalThis.__n = 0;"
            "globalThis.seq = function (url, n, cb) { const step = () => {"
            "  if (__n >= n) { cb(); return; } __n++;"
            "  fetch(url).then(step, step); }; step(); };"
            "__n = 0; seq('http://127.0.0.1:%d/fast', 200, () => console.log('    (대조) 정상 200회 완료'));",
            srv.port);
        JS_FreeValue(ctx, JS_Eval(ctx, run2, strlen(run2), "<leak-ok>", JS_EVAL_TYPE_GLOBAL));
        QJS_RunEventLoopEx(ctx, 180000, NULL, NULL, NULL);
        slow_server_quiesce(&srv);
        Sleep(300);
        DWORD he = proc_handles();
        wprintf(L"    (대조) 중단 없는 200회: 핸들 %lu -> %lu (차 %+ld)\n", hb, he, (long)he - (long)hb);
    }
    expect((long)h[2] - (long)h[1] <= 32, L"200회 중단을 되풀이해도 핸들 수가 안정적");
    expect((long long)m[2] - (long long)m[1] <= 2048, L"200회 중단을 되풀이해도 메모리가 안정적(<=2MB)");

    QJS_Cleanup(ctx);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);
    slow_server_stop(&srv);
}

/* 10-d. 다운로드 중 컨텍스트/런타임 파괴 */
static void test_fetch_teardown(void) {
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"파괴 테스트 서버 시작"); return; }

    char src[256];
    sprintf(src, "globalThis.p = fetch('http://127.0.0.1:%d/slow?n=200&ms=50');"
                 "globalThis.p.then(() => {}, () => {});", srv.port);

    /* (1) QJS_Cleanup — 진행 중인 전송을 끊고 즉시 돌아와야 한다(예전에는 10초 전송이
           끝날 때까지 호스트가 멈춰 있었다). */
    {
        JSRuntime* rt = JS_NewRuntime();
        JSContext* ctx = JS_NewContext(rt);
        QJSOptions o;
        memset(&o, 0, sizeof(o));
        o.size = (uint32_t)sizeof(o);
        o.features = QJS_FEATURE_ALL;
        o.consoleCallback = on_log;
        QJS_InstallRuntimeEx(ctx, &o);
        JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<teardown>", JS_EVAL_TYPE_GLOBAL));
        QJS_RunEventLoopEx(ctx, 400, NULL, NULL, NULL);   /* 전송이 도는 중 */
        expect(QJS_AbortFetches(ctx) >= 0, L"QJS_AbortFetches 호출 가능");

        DWORD t0 = GetTickCount();
        QJS_Cleanup(ctx);
        DWORD dt = GetTickCount() - t0;
        JS_FreeContext(ctx);
        JS_FreeRuntime(rt);
        wprintf(L"    다운로드 중 QJS_Cleanup: %lu ms (전송 전체는 10000ms)\n", dt);
        expect(dt < 3000, L"다운로드 중 QJS_Cleanup 이 곧바로 끝난다");
    }

    /* (2) QJS_Cleanup 을 건너뛰고 런타임을 통째로 없애도 죽지 않아야 한다
           (rt_finalizer 안전망 — 워커를 끊고 조인한 뒤 C 메모리만 회수한다). */
    {
        JSRuntime* rt = JS_NewRuntime();
        JSContext* ctx = JS_NewContext(rt);
        QJSOptions o;
        memset(&o, 0, sizeof(o));
        o.size = (uint32_t)sizeof(o);
        o.features = QJS_FEATURE_ALL;
        o.consoleCallback = on_log;
        QJS_InstallRuntimeEx(ctx, &o);
        JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<teardown2>", JS_EVAL_TYPE_GLOBAL));
        QJS_RunEventLoopEx(ctx, 400, NULL, NULL, NULL);
        DWORD t0 = GetTickCount();
        JS_FreeContext(ctx);
        JS_FreeRuntime(rt);
        DWORD dt = GetTickCount() - t0;
        wprintf(L"    Cleanup 없이 런타임 파괴: %lu ms\n", dt);
        expect(dt < 3000, L"Cleanup 없이 런타임을 없애도 멈추지 않는다");
    }

    slow_server_quiesce(&srv);
    expect(srv.dropped >= 2, L"파괴가 두 전송을 모두 끊었다(서버가 이탈을 관측)");
    slow_server_stop(&srv);
}

/* 10-e. 기한 감시(워치독) — 짧은 timeout 이 <실제로> 지켜지는가
 *
 * 주의: 재는 모양이 중요하다. 「멈춘 전송」과 「느린 전송」은 다르다 —
 *   timeout 은 <무진척> 기한이라, 헤더만 오고 입을 다문 서버(stall)는 끊고
 *   150ms 마다 꼬박꼬박 흘려 보내는 서버는 timeout 이 300ms 라도 끊지 않는다.
 *   그래서 /slow 에 stall 을 뒀다 — 멈췄다가 <다시 보내야> 서버가 이탈을 관측한다. */
static void test_fetch_deadline(void) {
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"기한 테스트 서버 시작"); return; }

    JSRuntime* rt = JS_NewRuntime();
    JSContext* ctx = JS_NewContext(rt);
    QJSOptions o;
    memset(&o, 0, sizeof(o));
    o.size = (uint32_t)sizeof(o);
    o.features = QJS_FEATURE_ALL;
    o.consoleCallback = on_log;
    QJS_InstallRuntimeEx(ctx, &o);

    char src[4096];
    sprintf(src,
        "const out = (c,m) => console.log((c?'PASS ':'FAIL ')+m);"
        "const U = 'http://127.0.0.1:%d';"
        "const STALL = U + '/slow?n=60&ms=50&stall=4000';"
        "const timed = (u,o) => { const t = Date.now(); return fetch(u,o).then("
        "  r => ({ dt: Date.now()-t, ok:true, status:r.status, len:r.body.length }),"
        "  e => ({ dt: Date.now()-t, ok:false, name:e&&e.name, msg:e&&e.message })); };"
        "const check = (r, ms, tag) => {"
        "  console.log('    ' + tag + ': ' + r.dt + 'ms (요청 ' + ms + 'ms) ' +"
        "    (r.ok ? ('완료 ' + r.len + 'B') : (r.name + ' / ' + r.msg)));"
        "  out(!r.ok && r.name === 'TimeoutError', tag + ' → TimeoutError');"
        "  out(r.dt >= ms - 60 && r.dt <= ms + 300, tag + ' 이 ~' + ms + 'ms 에 거절된다 (' + r.dt + 'ms)');"
        "};"
        "timed(STALL, { timeout: 300 }).then(a => { check(a, 300, 'timeout 300ms');"
        "  return timed(STALL, { timeout: 1000 }); }).then(b => { check(b, 1000, 'timeout 1s');"
        "  return timed(STALL, { timeout: 3000 }); }).then(c => { check(c, 3000, 'timeout 3s');"
        /* 건강한 느린 전송 — 기한의 절반 간격으로 계속 오면 끊기면 안 된다 */
        "  return timed(U + '/slow?n=12&ms=150', { timeout: 300 }); }).then(d => {"
        "  console.log('    건강한 느린 전송(150ms 간격 x12, timeout 300ms): ' + d.dt + 'ms');"
        "  out(d.ok && d.status === 200 && d.len === 12*16384,"
        "      '계속 오고 있는 전송은 timeout 이 짧아도 끊기지 않는다');"
        "  out(d.dt >= 1500, '그 전송이 기한(300ms)보다 훨씬 오래 걸렸다 (' + d.dt + 'ms)');"
        /* totalTimeout — 진척이 있어도 총 기한은 자른다 */
        "  return timed(U + '/slow?n=40&ms=150', { timeout: 5000, totalTimeout: 600 }); }).then(e => {"
        "  console.log('    totalTimeout 600ms(진척 중): ' + e.dt + 'ms ' + (e.ok ? '완료' : e.name + ' / ' + e.msg));"
        "  out(!e.ok && e.name === 'TimeoutError' && e.dt <= 1200,"
        "      'totalTimeout 은 진척과 무관하게 자른다 (' + e.dt + 'ms)');"
        /* 사람이 끊은 것은 여전히 AbortError — 이유가 뭉개지면 재시도 여부를 정할 수 없다 */
        "  const p = fetch(STALL, { timeout: 9000 }); const id = p.__scFetchId; const t = Date.now();"
        "  setTimeout(() => __scFetchAbort(id), 200);"
        "  return p.then(() => ({ ok:true }), err => ({ ok:false, name:err.name, dt:Date.now()-t }));"
        "}).then(f => {"
        "  out(!f.ok && f.name === 'AbortError', '사람이 끊은 것은 AbortError 그대로 (' + f.name + ')');"
        "});", srv.port);
    JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<fetch-deadline>", JS_EVAL_TYPE_GLOBAL));
    expect(QJS_RunEventLoopEx(ctx, 60000, NULL, NULL, NULL) == QJS_LOOP_IDLE, L"기한 스크립트가 끝까지 돌았다");

    QJS_Cleanup(ctx);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);

    slow_server_quiesce(&srv);
    wprintf(L"    서버: 연결 %ld, 완료 %ld, 이탈 %ld\n", srv.conns, srv.completed, srv.dropped);
    expect(srv.dropped >= 3, L"기한 만료가 전송을 정말 끊었다(서버가 이탈을 관측)");
    expect(srv.completed >= 1, L"끊기지 않은 느린 전송은 정상 완료");
    slow_server_stop(&srv);
}

/* 10-f. 200회 타임아웃 — 핸들·메모리가 안정적인가 + 기한이 걸린 채 파괴 */
static void test_fetch_timeout_leak(void) {
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"타임아웃 누수 테스트 서버 시작"); return; }

    JSRuntime* rt = JS_NewRuntime();
    JSContext* ctx = JS_NewContext(rt);
    QJSOptions o;
    memset(&o, 0, sizeof(o));
    o.size = (uint32_t)sizeof(o);
    o.features = QJS_FEATURE_ALL;
    o.consoleCallback = on_log;
    QJS_InstallRuntimeEx(ctx, &o);

    const char* src =
        "globalThis.__done = 0;"
        "globalThis.__bad = 0;"
        "globalThis.batchT = function (url, n, tag) {"
        "  __done = 0; __bad = 0;"
        "  return new Promise(res => { let i = 0;"
        "    const step = () => { if (i >= n) { res2(); return; } i++;"
        "      fetch(url, { timeout: 50 }).then(() => { __bad++; step(); },"
        "        e => { if (e && e.name === 'TimeoutError') __done++; else __bad++; step(); });"
        "    };"
        "    const res2 = () => { console.log((__done === n && __bad === 0 ? 'PASS ' : 'FAIL ') +"
        "      tag + ' ' + n + '회 타임아웃 전부 TimeoutError (done=' + __done + ', bad=' + __bad + ')');"
        "      res(); };"
        "    step(); });"
        "};";
    JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<timeout-leak-setup>", JS_EVAL_TYPE_GLOBAL));

    /* 주의: 1회차는 스레드풀·워치독 스레드의 일회성 성장이 섞인다 — 2회차의 증가분만이
       "요청마다 새는가" 를 말해 준다. */
    char run[512];
    DWORD h[3];
    SIZE_T m[3];
    const wchar_t* tag[2] = { L"1회차", L"2회차" };

    sprintf(run, "batchT('http://127.0.0.1:%d/slow?n=10&ms=50&stall=400', 20, '예열');", srv.port);
    JS_FreeValue(ctx, JS_Eval(ctx, run, strlen(run), "<timeout-warm>", JS_EVAL_TYPE_GLOBAL));
    QJS_RunEventLoopEx(ctx, 60000, NULL, NULL, NULL);
    slow_server_quiesce(&srv);
    Sleep(300);
    h[0] = proc_handles();
    m[0] = proc_private_kb();

    for (int k = 0; k < 2; k++) {
        sprintf(run, "batchT('http://127.0.0.1:%d/slow?n=10&ms=50&stall=400', 200, '%s');",
            srv.port, k == 0 ? "1st" : "2nd");
        JS_FreeValue(ctx, JS_Eval(ctx, run, strlen(run), "<timeout-loop>", JS_EVAL_TYPE_GLOBAL));
        QJS_RunEventLoopEx(ctx, 180000, NULL, NULL, NULL);
        slow_server_quiesce(&srv);
        Sleep(300);
        h[k + 1] = proc_handles();
        m[k + 1] = proc_private_kb();
        wprintf(L"    %s 200회 타임아웃: 핸들 %lu -> %lu (차 %+ld), private %llu -> %llu KB (차 %+lld)\n",
            tag[k], h[k], h[k + 1], (long)h[k + 1] - (long)h[k],
            (unsigned long long)m[k], (unsigned long long)m[k + 1],
            (long long)m[k + 1] - (long long)m[k]);
    }
    expect((long)h[2] - (long)h[1] <= 32, L"200회 타임아웃을 되풀이해도 핸들 수가 안정적");
    expect((long long)m[2] - (long long)m[1] <= 2048, L"200회 타임아웃을 되풀이해도 메모리가 안정적(<=2MB)");

    QJS_Cleanup(ctx);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);

    /* 기한이 <걸린 채> 컨텍스트를 없앤다 — 워치독이 사라진 job 을 만지면 여기서 죽는다. */
    {
        char src2[256];
        sprintf(src2, "globalThis.p = fetch('http://127.0.0.1:%d/slow?n=60&ms=50&stall=4000',"
                      " { timeout: 5000 }); globalThis.p.then(() => {}, () => {});", srv.port);
        for (int k = 0; k < 2; k++) {
            JSRuntime* rt2 = JS_NewRuntime();
            JSContext* ctx2 = JS_NewContext(rt2);
            QJSOptions o2;
            memset(&o2, 0, sizeof(o2));
            o2.size = (uint32_t)sizeof(o2);
            o2.features = QJS_FEATURE_ALL;
            o2.consoleCallback = on_log;
            QJS_InstallRuntimeEx(ctx2, &o2);
            JS_FreeValue(ctx2, JS_Eval(ctx2, src2, strlen(src2), "<wd-teardown>", JS_EVAL_TYPE_GLOBAL));
            QJS_RunEventLoopEx(ctx2, 120, NULL, NULL, NULL);
            DWORD t0 = GetTickCount();
            if (k == 0) QJS_Cleanup(ctx2);     /* 정상 경로 */
            JS_FreeContext(ctx2);
            JS_FreeRuntime(rt2);               /* k==1 은 Cleanup 없이 — rt_finalizer 안전망 */
            DWORD dt = GetTickCount() - t0;
            expect(dt < 3000, k == 0 ? L"기한이 걸린 채 QJS_Cleanup 이 곧바로 끝난다"
                                     : L"기한이 걸린 채 Cleanup 없이 파괴해도 멈추지 않는다");
        }
    }

    slow_server_stop(&srv);
}

/* 10-g. 워치독이 <늦게> 끝나는 경우 — 멈춤이 끝까지 기다리는가
 *
 * 주의: 재현할 수 없으면 고쳤는지도 알 수 없다. 그래서 워치독에 시험용 지연 훅을 두었다
 *   (SC_QJS_FETCH_WD_EXIT_DELAY_MS). 멈춤 신호를 받고도 그만큼 더 도는 스레드를 만들어
 *   fetch_watchdog_stop 이 <정말 끝날 때까지> 기다리는지 잰다.
 *
 * 주의: 지연을 옛 기한(5초)보다 크게 잡는 것이 이 시험의 전부다. 5초보다 짧으면 옛 코드도
 *   통과하므로 아무것도 증명하지 못한다 — 5.5초여야 「기한을 걷어냈다」가 드러난다.
 *   옛 코드에서는 여기서 CloseHandle(ev) 와 상태 해제가 워치독보다 먼저 일어나,
 *   잠든 워치독이 깨어나 해제된 SCState 의 목록을 훑었다. */
static void test_fetch_watchdog_join(void) {
    SlowServer srv;
    if (!slow_server_start(&srv)) { expect(0, L"워치독 조인 테스트 서버 시작"); return; }

    SetEnvironmentVariableW(L"SC_QJS_FETCH_WD_EXIT_DELAY_MS", L"5500");

    JSRuntime* rt = JS_NewRuntime();
    JSContext* ctx = JS_NewContext(rt);
    QJSOptions o;
    memset(&o, 0, sizeof(o));
    o.size = (uint32_t)sizeof(o);
    o.features = QJS_FEATURE_ALL;
    o.consoleCallback = on_log;
    QJS_InstallRuntimeEx(ctx, &o);

    char src[256];
    sprintf(src, "globalThis.p = fetch('http://127.0.0.1:%d/slow?n=60&ms=50&stall=4000',"
                 " { timeout: 5000 }); globalThis.p.then(() => {}, () => {});", srv.port);
    JS_FreeValue(ctx, JS_Eval(ctx, src, strlen(src), "<wd-join>", JS_EVAL_TYPE_GLOBAL));
    QJS_RunEventLoopEx(ctx, 150, NULL, NULL, NULL);   /* 기한이 걸린 채로 둔다 */

    DWORD t0 = GetTickCount();
    QJS_Cleanup(ctx);
    DWORD dt = GetTickCount() - t0;
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);

    SetEnvironmentVariableW(L"SC_QJS_FETCH_WD_EXIT_DELAY_MS", NULL);

    wprintf(L"    워치독 종료 지연 5500ms -> QJS_Cleanup %lu ms\n", dt);
    expect(dt >= 5400, L"워치독이 늦게 끝나도 멈춤이 끝까지 기다린다(기한 없음)");
    expect(dt < 20000, L"그래도 무한정 붙잡히지는 않는다");

    slow_server_quiesce(&srv);
    slow_server_stop(&srv);
}

static int sc_smoke_main(void);

int main(int argc, char** argv) {
    /* 주의: 자식 프로세스 모드 — ICU 없음을 흉내 내려면 <새 프로세스>여야 한다.
       ICU 로딩은 프로세스당 한 번(INIT_ONCE)이라 같은 프로세스에서 환경변수를 바꿔도
       이미 열린 ICU 가 그대로 쓰인다. */
    if (argc > 1 && strcmp(argv[1], "--intl-fallback") == 0) {
        _setmode(_fileno(stdout), _O_U8TEXT);
        return run_intl_fallback_child();
    }
    return sc_smoke_main();
}

static int sc_smoke_main(void) {
    /* stdout 을 와이드(UTF-8) 모드로 둔다 — 이후 출력은 반드시 wprintf 만 쓴다.
       주의: 기본 "C" 로케일에서는 wprintf 가 비ASCII 를 전부 '?' 로 바꿔 한글이 사라지고,
       그렇다고 setlocale(LC_ALL, "") 로 시스템 코드페이지(949)에 맞추면 이번엔 콘솔이
       UTF-8(65001)일 때 전부 깨진다. _O_U8TEXT 는 코드페이지와 무관하게 옳다. */
    _setmode(_fileno(stdout), _O_U8TEXT);

    test_script();
    test_timers();
    test_isolation();
    test_modules();
    test_web();
    test_options();
    test_intl();
    test_intl2();
    test_intl3();
    test_intl4();
    test_class_ids();
    test_intl_fallback();
    test_fetch_abort();
    test_fetch_timeouts();
    test_fetch_redirect();
    test_fetch_abort_leak();
    test_fetch_teardown();
    test_fetch_deadline();
    test_fetch_timeout_leak();
    test_fetch_watchdog_join();

    wprintf(L"\n=== %d PASS, %d FAIL ===\n", g_pass, g_fail);
    return g_fail ? 1 : 0;
}
