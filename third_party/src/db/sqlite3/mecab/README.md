# mecab-ko 정적 라이브러리 (sc_sqlite3 FTS5 "mecab" 토크나이저용)

`fts5_mecab.cpp`(FTS5 한국어 형태소 토크나이저)가 링크하는 mecab-ko 정적 라이브러리와 헤더.

## 파일
- `mecab.h` — mecab C API 헤더(정적 링크용으로 패치됨, 아래 참조)
- `libmecab_static.a` — mecab-ko 정적 아카이브 **x64**(MSVC COFF, /MD, ~14MB)
- `x86/libmecab_static.a` — mecab-ko 정적 아카이브 **x86**(32비트 sc_sqlite3 용, ~11.5MB)

CMakeLists 가 `CMAKE_SIZEOF_VOID_P` 로 아키텍처별 lib 를 선택한다(64=`mecab/`, 32=`mecab/x86/`).

> `.gitignore` 가 `*.a` 를 무시하므로 `libmecab_static.a` 는 `git add -f` 로 강제 추가했다.
> 이 아카이브는 아래 소스 패치가 모두 적용된 빌드 산출물이다(재빌드 없이 그대로 링크 가능).

## 빌드 출처
- 소스: `Pusnow/mecab-ko-msvc` (meson 빌드, `dll/_mecabsrc/` 에 클론 — 저장소에는 미포함)
- 사전: mecab-ko-dic (~330MB) — DLL 에 포함하지 않고 외부 폴더로 배포(런타임 `dicdir` 지정)

## 빌드 절차 (재현용)
```bat
:: 안정 툴셋 14.44 사용(VS2026 Insiders 14.50 은 구형 MeCab C++ 빌드 실패)
call vcvars64.bat -vcvars_ver=14.44.35207
cd dll\_mecabsrc
set CXXFLAGS=/DNOMINMAX /D_HAS_AUTO_PTR_ETC=1 /D_SILENCE_ALL_CXX17_DEPRECATION_WARNINGS /D_CRT_SECURE_NO_WARNINGS
set CFLAGS=/DNOMINMAX /D_CRT_SECURE_NO_WARNINGS
meson setup builddir4 -Dbuild_static=true -Dbuild_dic=false -Db_vscrt=md --buildtype=release
meson compile -C builddir4
:: → builddir4\liblibmecab.a 를 이 폴더의 libmecab_static.a 로 복사

:: --- 32비트(x86) --- (동일 소스/패치, vcvars32 로만 변경)
call vcvars32.bat -vcvars_ver=14.44.35207
meson setup builddir_x86 -Dbuild_static=true -Dbuild_dic=false -Db_vscrt=md --buildtype=release
meson compile -C builddir_x86
:: → builddir_x86\liblibmecab.a 를 이 폴더의 x86\libmecab_static.a 로 복사
```

## 적용한 소스 패치 (C++17/MSVC 신형 STL 호환 + 정적 링크)
현대 MSVC(c++17 기본) + 신형 STL 은 구형 MeCab(C++98) 을 그대로 빌드하지 못한다.

1. **`src/darts.h`, `src/char_property.h`, `src/viterbi.cpp`** — `register` 키워드 제거
   (C++17 에서 제거됨, `/permissive-` 하에 오류 C3878)
2. **`src/dictionary.cpp`** — `std::binary_function` 상속 제거(C++17 에서 제거, STL 이스케이프
   해치도 신형에서 삭제됨). 미사용 typedef 베이스이므로 `struct pair_1st_cmp { ... }` 로 단순화
3. **`src/libmecab.cpp`** — Win32 `DllMain`+`TlsAlloc` 스레드 에러버퍼를 컴파일러 `thread_local`
   (`__declspec(thread)`)로 대체. 정적 링크 시 호스트 DLL(sc_sqlite3)의 `DllMain` 과 충돌(LNK2005)
   하므로 `DllMain` 의존성 제거
4. **`mecab.h`(이 폴더의 사본)** — `MECAB_STATIC` 정의 시 `MECAB_DLL_EXTERN` 을 `__declspec(dllimport)`
   대신 일반 `extern` 으로(정적 링크). `fts5_mecab.cpp` 가 include 전에 `#define MECAB_STATIC`

## CRT 호환
정적 lib 는 14.44, sc_sqlite3.dll 은 14.50 으로 빌드되지만 둘 다 `/MD`(공유 ucrt/vcruntime140)이고
mecab 은 `extern "C"` C API 경계로만 노출되어 STL ABI 가 교차하지 않으므로 호환된다.
