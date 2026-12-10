# quickjs-ng 벤더링 기록

`dll/quickjs/` 는 **quickjs-ng** 의 벤더 사본이다. `sc_quickjs.dll` 의 엔진 코어로 쓰인다.

| 항목 | 값 |
| --- | --- |
| 업스트림 저장소 | https://github.com/quickjs-ng/quickjs |
| 태그 | **v0.18.0** |
| tarball | https://github.com/quickjs-ng/quickjs/archive/refs/tags/v0.18.0.tar.gz |
| 받은 날짜 | 2026-11-24 |
| 직전 버전 | v0.17.0 (2026-09-20) |
| 라이선스 | MIT (`LICENSE`) |

## 업스트림 따라가기

주의: **이 트리는 업스트림을 <u>따라간다</u>.** `TextEditor/`·`Socket/` 과 달리 새 판이 나오면 받아 올린다.
엔진의 버그 수정(파서·GC·정규식·유니코드)을 우리가 다시 발견해 고칠 이유가 없기 때문이다.

올리는 절차:

1. tarball 을 받아 푼 뒤 **벤더 파일만** 덮는다(`sc_*` · `sc_build/` · `VENDOR.md` · `bench/` 는 우리 것이니 건드리지 않는다).
2. 주의: **덮은 파일의 수정 시각을 <u>지금</u>으로 올린다.** tarball 은 원본 시각(배포일)을 보존하므로
   그대로 두면 **빌드 시스템이 기존 목적 파일보다 오래된 소스로 보고 다시 컴파일하지 않는다.**
   실측 2026-09-20: 그렇게 만든 DLL 은 새 런타임 코드에 **옛 엔진**이 섞여 있었고, 증상은
   「업스트림 신규 export 3개가 없다」 하나뿐이라 알아채기 어려웠다.
3. 아래 「우리가 가한 패치」 두 가지를 다시 적용한다(`quickjs.c` 의 `DIRECT_DISPATCH` 한 줄, 파일 끝 디버거 블록).
4. `build.ps1 -Platform Win64 -Smoke` / `-Platform Win32 -Smoke` 로 빌드·스모크.
5. **export 를 배포본과 대조**한다(`dumpbin /exports`). 사라진 것이 있으면 안 된다 — 늘어난 것은 업스트림 신규 API 다.
6. `bench/compare.ps1` 로 성능 회귀를 본다. `build-packages.ps1 -NoGen -Only FBScript` 와 델파이 프로브까지 돌린 뒤 배포한다.

### v0.17.0 → v0.18.0 (2026-11-24)

업스트림 PR 31개. 버그 수정이 대부분이다 — `JS_NewContext` 메모리 부족 때의 해제 후 사용, 심볼 값 WeakMap 해제 때의
해제 후 사용, `JSON.stringify`·`JS_ReadBigInt` 누수, `String.prototype.repeat` 큰 수, 계산된 속성 대입 순서 등.

- 바뀐 벤더 파일 19개(빌드에 들어가는 것은 `quickjs.c` · `quickjs.h` · `libunicode.c` · `quickjs-atom.h` 등). `dtoa.c` 는 변경 없음.
- export: 286 → 295. **사라진 것 없음**(늘어난 것은 동적 `import()` 의 `JS_SetDynamicImportFunc`·`JS_FinishDynamicImport` 등).
- **API 변경 둘** — 델파이 선언을 맞췄다:
  - `JSInterruptHandler` 의 첫 인자가 `JSRuntime*` → `JSContext*`. 우리 핸들러(`SCQuickJS.Classes`·`SCPaintBox.Script`)는
    `opaque` 만 쓴다.
  - `JS_LoadModule` 에 `attributes` 인자가 늘었다(델파이에서 부르는 곳 없음).
- 동작 변화: 메모리 부족과 `InternalError` 를 JS 코드가 `catch` 로 잡지 못한다(시간 상한 인터럽트와 같은 성질).
- 스모크 Win64·Win32 모두 420 PASS. 델파이: 브리지 수명·리포트 스크립트 스모크 ALL PASS, plugin·automation 시험 통과.
- 주의: 이번에는 `bench/compare.ps1` 을 돌리지 못했다 — 비교하려면 옛 판 DLL 을 따로 지어야 하는데 `build.ps1` 은
  언제나 `LIB\dll` 로 배치해 새 DLL 을 덮는다. 다음에 올릴 때는 덮기 전에 지금 DLL 을 `bench` 비교 폴더로 떠 둔다.

### v0.16.1 → v0.17.0 (2026-09-20)

업스트림 커밋 46개. 대부분 버그 수정이다 — `String.prototype.normalize` 크래시, `Promise.withResolvers`
참조 카운트, `JS_NewTypedArray` 범위 밖 읽기, `Iterator.from` 처리, `JS_FreeCStringUTF16` 슬라이스 문자열,
2의 거듭제곱 정수 해시 충돌 등.

- 바뀐 벤더 파일 13개(빌드에 들어가는 것은 `quickjs.c` · `quickjs.h` · `libregexp.c` · `libunicode.c` · `cutils.h`. `dtoa.c` 는 변경 없음).
- export: 280 → 283. **사라진 것 없음**, 추가는 `JS_GetPropertyValue` · `JS_SetPropertyValue` · `JS_NewPrivateSymbol`.
  (같은 날 우리 런타임이 6개를 더 추가해 최종 286)
- 헤더에서 `typedef struct JSClass JSClass;` 가 빠졌다 — 우리는 `JSClassID`/`JSClassDef` 만 쓰므로 영향 없다.

## 벤더링 범위

업스트림 tarball 의 **일부만** 벤더링한다. 현재 벤더링된 업스트림 파일은 45개다.

빌드에 실제로 들어가는 것은 `dtoa.c` · `libregexp.c` · `libunicode.c` · `quickjs.c`
네 개뿐이고(그 헤더들 포함), `api-test.c` · `fuzz.c` · `run-test262.c` · `qjs.c` ·
`qjsc.c` · `quickjs-libc.c` · `gen/*` 등은 **참조용으로만** 두고 컴파일하지 않는다.

벤더링하지 않는 것: `tests/` · `test262*` · `docs/` · `examples/` · `meson*` ·
`lre-test.c` · `cxxtest.cc` · `*.man` · `SECURITY.md` 등.

우리 소스(업스트림 아님, 절대 덮어쓰지 말 것):

- `sc_qjs_runtime.c` / `sc_qjs_runtime.h` — console · 타이머 · fetch · fs · os · process 등 런타임 확장
- `sc_qjs_intl.c` / `sc_qjs_intl.h` — Intl (ECMA-402). 업스트림은 Intl 없이 빌드된다
- `sc_qjs_debugger.c` / `sc_qjs_debugger.h` — 소스 계측 방식 디버거
- `sc_build/` — `sc_quickjs.dll` 전용 CMake (업스트림 `CMakeLists.txt` 은 쓰지 않는다)

### `sc_qjs_intl.c` 가 이고 있는 CLDR 자료 — 딱 한 곳

ICU 를 **런타임 바인딩**해 쓰므로 로케일 자료는 원칙적으로 우리가 들고 있지 않다.
예외가 셋이고, 전부 「ICU 의 C API 로 꺼낼 길이 없는 것」이다. 늘어나면 안 되는 자리라
여기 적어 둔다.

| 무엇 | 크기 | 왜 표인가 |
|---|---|---|
| `DUR_DOT_LANGS` — digital 지속시간의 구분자 | 6개 언어 | CLDR 의 `durationUnit`(`h:mm:ss`) 패턴에 C 진입점이 없다. C++ `MeasureFormat` 의 NUMERIC 폭이 그것을 쓰지만 capi 가 없고, `ures_*` 로 뒤지려면 데이터 꾸러미 이름(`icudt<ver>l-unit`)이 버전마다 달라 조용히 빗나간다. **Node 24/ICU 78 로 286개 로케일을 대조**해 기본이 `:` 이고 `da·fi·id·si·smn·su` 여섯만 `.` 임을 확인했다. 두 자리 시(`hh:mm:ss`)를 쓰는 로케일은 **하나도 없어** `TwoDigitHours` 는 늘 거짓이다. |
| `DUR_FB_EN` / `DUR_FB_KO` — ICU 없을 때의 단위 이름 | 10단위 × 3폭 | ICU 가 없으면 `measure-unit` 자체가 없다. 기존 폴백(숫자·날짜·상대시간·목록)과 **같은 범위**로 ko/en 만 안다. |
| `locale_is_rtl_fallback` — 쓰기 방향 | 스크립트 11 · 언어 16 | `uloc_getCharacterOrientation` 이 없을 때만 쓴다. 값이 둘뿐인 닫힌 사실 목록이라 「그럴듯한 추측」이 아니다. |

주의: **그 밖의 폴백은 자료를 지어내지 않는다.** `Intl.Locale` 의 목록 접근자는 ICU 가 없으면
**사양이 「자료 없음」에 대해 적어 둔 값**을 돌려준다(`gregory` · `emoji`/`eor` · `h23` ·
`latn` · 빈 시간대 목록 · CLDR 뿌리의 주 정보). 지역별 첫 요일이나 시간대 목록을 흉내 내지
않는다 — 「조용히 그럴듯한 틀린 값」이 「또렷한 기본값」보다 나쁘기 때문이다.

### ICU 가 없을 때 — 왜 실패시키지 않는가 (2026-09-20 결정)

폴백을 **걷어내고 또렷하게 실패**시키는 길도 있었지만 그러지 않았다. 까닭:

- `Number.prototype.toLocaleString` 은 어디서나 불린다. 그것이 던지기 시작하면 ICU 없는
  PC 에서 **앱이 통째로 죽는다** — 숫자가 조금 다르게 찍히는 것과 비교가 안 된다.
- 라이브러리들이 `typeof Intl` 로 갈래를 탄다. Intl 을 없애면 그것들이 **다른 경로**를
  타거나 죽는다(이 파일이 애초에 폴백을 둔 까닭이다).
- 폴백을 **넓히는** 길도 버렸다. CLDR 을 프로세스에 이고 들어가는 것인데, 그 경로는
  윈도우 10 1703+ 에서 **닿지 않는다**. 닿지 않는 코드에 자료를 쌓으면 그것이 낡는 것을
  아무도 눈치채지 못한다.

대신 **폴백이 조용하지 않게** 했다. 세 군데가 같은 사실을 말한다:

1. `resolvedOptions().locale` 이 **실제로 쓴 로케일**을 답한다(`'de'` 를 달라고 했는데 `'en'`).
2. `Intl.__sc`(비열거)와 `resolvedOptions()._engine` 이 `'icu'`/`'fallback'` 을 말한다.
3. **`QJS_GetIntlStatus`** — 호스트(델파이) 쪽에서 같은 것을 묻는다. 설치 검사·진단 로그에
   한 줄 남겨 두면 「그 PC 에서만 다르게 나온다」를 곧장 안다.

## 우리가 가한 패치

업스트림 소스는 **한 줄도 수정하지 않는다.** 예외는 아래 둘뿐이다.

### 1. `quickjs.c` — 파일 끝에 209줄 append

디버거용 내부 접근 함수 2개를 추가한다.

- `int sc_debug_stack_depth(JSContext *ctx)` — 현재 콜스택 깊이(프레임 수)
- `char *sc_debug_locals_json(JSContext *ctx)` — 가장 가까운 바이트코드 프레임의 인자+지역변수 JSON
- `char *sc_debug_eval_json(JSContext *ctx, const char *expr)` — **그 프레임의 스코프에서** 식을 평가해
  `{"ok":bool,"text":"..."}` JSON 반환. `with(scope)` 로 스코프를 세운다(계측된 소스는 strict 가 아니다)

  주의: 전역 스코프로 평가하면 사용자가 지금 보고 있는 지역 변수가 `not defined` 로 나온다 —
  그래서 이 함수가 `quickjs.c` 안에 있어야 한다. 내부 `JSStackFrame` 접근이 필요하다.
  세 함수가 공유하는 프레임 탐색은 `static JSValue sc_debug_scope_object(JSContext *ctx)` 로 묶었다.

**왜 quickjs.c 안에 두는가**: `JSStackFrame` · `JSFunctionBytecode` · `JSVarDef` ·
`JS_GetFunctionBytecode` 는 전부 `quickjs.c` 내부(static/비공개)라 밖에서 접근할 수 없다.

**왜 파일 맨 끝인가**: `#undef malloc` / `#undef free` / `#undef realloc` **뒤**에 두어
CRT 의 `malloc`/`free` 를 쓰게 하려는 것이다. `sc_qjs_debugger.c` 의
`QJS_DebugFreeString()` 이 CRT `free()` 로 해제하므로 짝이 맞아야 한다.
**이 배치를 바꾸면 힙이 어긋난다.**

`sc_qjs_debugger.c` 가 이 둘을 `extern` 으로 선언해 쓴다. DLL 로 export 되지는 않는다.

### 2. `quickjs.c` — `DIRECT_DISPATCH` 조건 한 줄 (2026-09-19)

```c
// 업스트림
#if defined(EMSCRIPTEN) || defined(_MSC_VER)
// 우리
#if defined(EMSCRIPTEN) || (defined(_MSC_VER) && !defined(__clang__))
```

**왜**: clang-cl 은 `_MSC_VER` 를 정의한다. 업스트림 조건대로면 clang-cl 로 빌드해도
computed goto 디스패치(`DIRECT_DISPATCH 1`)가 꺼지고 MSVC 와 같은 `switch` 디스패치가 된다.
clang 은 computed goto(`goto *label`)를 지원하므로 **진짜 MSVC(cl)에서만** 끄도록 좁혔다.
cl 빌드에는 영향이 없다(`__clang__` 이 정의되지 않으므로 조건이 그대로다).
측정치는 `bench/RESULTS.txt` — 컴파일러 몫과 computed goto 몫을 나눠 적었다.
**computed goto 몫은 기하평균 +2%**(좁은 수치 루프 +7~9%)이고, **clang-cl 로 바꾼 몫이
+21%** 다. 즉 「MSVC 가 느린 것은 computed goto 가 없어서」라는 통설은 여기서 성립하지
않았다 — 같은 switch 디스패치로 빌드한 clang 이 이미 cl 보다 21% 빨랐다.

주의: 다음 동기화 때 업스트림이 이 조건을 스스로 고쳤으면 이 패치는 버린다.

## 다음 동기화 방법

1. 순정 tarball 을 받아 푼다.

   ```
   https://github.com/quickjs-ng/quickjs/archive/refs/tags/<tag>.tar.gz
   ```

2. 현재 `quickjs.c` 끝의 209줄(`#undef realloc` 다음 줄부터 EOF 까지)을 따로 보관한다.

3. **현재 벤더본에 있는 업스트림 파일 목록을 기준으로** 순정 파일로 통째 교체한다.
   목록을 임의로 늘리지 말고, 새 버전이 새로 요구하는 소스/헤더만 추가한다
   (`quickjs.c` · `dtoa.c` · `libregexp.c` · `libunicode.c` 의 `#include "..."` 를 대조).
   `sc_qjs_*` 와 `sc_build/` 는 건드리지 않는다.

4. 보관해 둔 209줄을 새 `quickjs.c` 끝에 **그대로** 붙이고, 패치 2(`DIRECT_DISPATCH`
   조건 한 줄)를 다시 적용한다.
   `#undef malloc/free/realloc` 뒤여야 한다. 붙인 뒤 내부 구조가 바뀌지 않았는지
   실제로 대조한다 — `JSStackFrame`(`prev_frame`/`cur_func`/`arg_buf`/`var_buf`/`arg_count`),
   `JSFunctionBytecode`(`vardefs`/`arg_count`/`var_count`), `JSVarDef.var_name`,
   `JS_GetFunctionBytecode`. **컴파일이 통과했다고 의미가 같다는 뜻은 아니다.**

5. 줄바꿈: `.gitattributes` 가 `*.c`/`*.h` 를 `text eol=crlf` 로 잡는다.
   인덱스에는 LF 로 저장되므로 순정 파일(LF)을 그대로 복사하면 diff 가 내용만 남는다.
   임의로 CRLF 변환해서 넣지 말 것.

6. 빌드 · 배포:

   ```
   pwsh -File dll/quickjs/build.ps1 -Platform Win64 -Smoke
   pwsh -File dll/quickjs/build.ps1 -Platform Win32 -Smoke
   ```

   `E:\SmartWorks\LIB\dll\` · `E:\SmartWorks\LIB\dll\win32\` 로 배포된다(이름은 동일, 폴더로만 구분).
   컴파일러는 **clang-cl 고정**이다 — 없으면 설치 안내를 찍고 **멈춘다**(2026-09-20~).
   MSVC 로 지으려면 `-Compiler MSVC` 를 명시해야 하고, 그 산출물은 약 23% 느리다.
   성능 회귀는 `-Bench -NoDeploy` 로 본다(`bench/RESULTS.txt` 의 표와 비교).

7. 검증:
   - `cmake --build ... --target sc_smoke` 후 `sc_smoke.exe` 실행 (전부 PASS, rc=0)
   - **디버거 경로 확인** — 패치가 건드린 부분이다. `sc_debug_stack_depth` 는 DLL 로
     export 되지 않으므로, 엔진 소스를 직접 링크하는 별도 콘솔 프로브를 만들어
     중첩 함수에서 깊이가 증가하는지 · 지역변수 JSON 에 실제 변수명/값이 담기는지 본다.
   - `script/src/SCQuickJS.API.pas` 를 새 `quickjs.h` 와 **전수 대조**한다
     (함수 시그니처 · 상수 · 열거형 · 구조체 레이아웃).
   - `pwsh -File build-packages.ps1 -Platform Win64`

## 이력

### 2026-08-10 — v0.14.0 → v0.16.1

- 업스트림 파일 45개를 순정 v0.16.1 로 통째 교체.
- `quickjs.c` 209줄 append 를 **수정 없이 그대로** 재적용.
  v0.16.0 이 arena allocator 와 레지스터 기반 정규식 엔진을 넣었지만
  `JSFunctionBytecode` 는 바이트 단위로 동일했고, `JSStackFrame` 은 뒤쪽에
  `is_constructor` · `cur_gc_obj` 필드가 늘었을 뿐 우리가 쓰는 필드의 의미는 그대로였다.
- `script/src/SCQuickJS.API.pas` 갱신:
  - `JS_NewArrayBuffer` 시그니처 변경 반영(`free_func` → `max_len` +
    `JSReallocArrayBufferDataFunc`). `TJSFreeArrayBufferDataFunc` 제거,
    `TJSReallocArrayBufferDataFunc` 추가.
  - 전수 대조에서 나온 **기존(v0.14.0 시절부터의) 오선언**도 함께 수정:
    `JS_AddIntrinsic*` 11종과 `JS_SetConstructor` 는 `int` 를 반환하는데
    `procedure` 로 선언돼 있었다(cdecl 이라 무해했지만 잘못된 선언).
    `JSPropertyEnum.is_enumerable` 은 C `bool`(1바이트)인데 `LongBool`(4바이트)이었다.
  - v0.16.1 신규 함수 `JS_AddIntrinsicAToB` · `JS_PromiseThen` ·
    `JS_PromiseMarkAsHandled` 는 쓸 데가 없어 추가하지 않았다(YAGNI).

### 출처 혼재 정리 (이번에 해소)

v0.16.1 로 올리기 전 벤더본은 **단일 스냅샷이 아니었다.**
`quickjs.c` 는 정확히 v0.14.0 이었지만 `api-test.c` · `fuzz.c` · `run-test262.c` ·
`gen/*` 는 그보다 이전 커밋의 것이었다(순정 v0.14.0 에 있는 코드가 벤더본에 없었다).
출처 기록이 없어 파일별로 역추적해야 했다.

이번에 **깨끗한 v0.16.1 스냅샷으로 통째 교체**해 혼재를 없앴다.
앞으로는 위 "다음 동기화 방법"을 그대로 따라 이 파일을 **반드시 갱신**할 것 —
그래야 다음 동기화가 순수 diff 로 끝난다.
