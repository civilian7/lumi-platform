# FPC Windows 바인딩 끊기 · Windows API 를 Win32.* 하나로 (2026-12-05, 제1과제)

사용자 결정(2026-12-05): FPC 의존성을 끊고 Windows API 를 통합하는 것을 제1과제로 한다.

## 목표

- Windows API 의 출처는 `source\rtl\win32` 의 `Win32.*`(tools\win32gen 이 Microsoft 메타데이터에서 생성, MSVC 크기 검증) **하나**.
- FPC 의 Windows 바인딩 — `windows`·`messages`(rtl/win) 와 winunits-base(`activex`·`commctrl`·`commdlg`·`comobj`·
  `dwmapi`·`multimon`·`ole2`·`shellapi`·`shlobj`·`tlhelp32`·`uxtheme`·`winspool` 등) — 를 manifest 에서 뺀다.
- `Winapi.*`(델파이 이름)는 남긴다: 옮겨 온 코드가 컴파일되게 하는 **호환층**이되, 속은 `Win32.*` 를 내보내고
  델파이 이름·별칭만 얹는다(FPC 유닛을 내보내지 않는다).

## 현황(조사 2026-12-05)

| 의존 | 쓰는 곳 |
|---|---|
| `Winapi.Windows`(속: FPC windows) | 334 파일 |
| `Winapi.Messages`(속: FPC messages) | 143 |
| `Winapi.ActiveX`·`ShellAPI`·`ShlObj`·`CommCtrl`·`UxTheme`·`DwmApi`·`System.Win.ComObj` | 약 40 |
| FPC `windows` 등 직접 | 약 20 (ui·sc·vclcompat) |
| 가져온 FPC RTL 중 `windows` 사용 | 약 20 (registry·process·pipes·rtti·fpwinmonitor·system.ioutils·system.diagnostics·exeinfo·sysutils dati.inc …) |
| 이미 Win32.* 인 것 | `Winapi.D2D1`·`DXGI`·`D3DCommon`·`Imm` 등, FPC RTL 의 winrtl 경유 부분 |

생성 바인딩과 델파이식 사용의 차이:
- 이름: Win32.* 는 W 판만(`CreateWindowExW`). 델파이 코드는 접미사 없는 이름(`CreateWindowEx`)·`PChar`.
- 형 이름: 델파이 `TRect`·`TPoint`·`TMsg`·`TWndClassEx`·`PRect`… 와 메타데이터 이름(`RECT`·`MSG`·`WNDCLASSEXW`).
- 인자: 스타일 형은 `Cardinal` 별칭이라 그대로 된다. `out`/`var`/포인터 차이는 함수마다 다르다.
- 상수·메시지 레코드: `WM_*` 상수와 `TWMSize`·`TMessage` 같은 메시지 레코드는 델파이 `Winapi.Messages` 것.

## 측정(tools\fpccut\measure.py, 2026-12-05)

FPC Windows 계열이 선언한 이름 23,719 중 Win32.*·다른 RTL·우리 코드 어디에도 없는 것 8,063. 그중 우리 소스가
쓰는 것 **296개, 4,190회**(보고서 out\fpccut\missing.json, 이름마다 쓰는 파일):

| 묶음 | 수 | 사용 | 예 | 해법 |
|---|---|---|---|---|
| 함수 | 117 | 2,344 | MulDiv(1477)·RGB·GetR/G/BValue·PostMessage·SendMessage·DeleteFile·LoadLibrary·OutputDebugString | 접미사 없는 이름 → W 별칭(생성), 매크로는 Win32.Macros, 빠진 것(MulDiv)은 win32gen.json include 에 |
| 형 | 100 | 597 | TWMKey·TWMSize·TWMTimer… 메시지 레코드, TLogFont, TContext | 메시지 레코드는 Winapi.Messages 에 델파이 정의대로, T/P 별칭은 생성 |
| 이름 | 25 | 1,105 | HRESULT·LOGFONT·STARTUPINFO·kernel32/user32 | 메타데이터 이름(LOGFONTW) 별칭, DLL 이름 상수 |
| 상수 | 54 | 144 | SIZE_T·UINT_PTR·SERVICE_*·SC_MANAGER_* | 해당 namespace 를 include 에 |

측정은 근사다(선언 정규식·이름 겹침). 정확한 목록은 단계 1의 시험 빌드가 준다.

## 단계

1. **측정**: `Winapi.Windows`·`Winapi.Messages` 를 Win32.* 내보내기로 바꾼 시험판으로 전체를 빌드해 빠진 이름을
   모은다(이름·형·인자 형태별 개수). 이 목록이 다음 단계의 입력.
2. **델파이 호환 이름의 생성**: 빠진 것 대부분은 규칙으로 만들 수 있다(접미사 없는 이름 → W, `T`/`P` 형 별칭,
   델파이 쪽 overload). 손으로 쓰지 않고 win32gen 의 설정(win32gen.json)에서 `Winapi.*` 호환 유닛을 생성한다 —
   단일 출처·빌드 시 검증(AI 친화 설계 원칙).
3. **Winapi.Messages**: 메시지 상수는 Win32.* 에서, 메시지 레코드(`TMessage`·`TWM*`)는 델파이 정의대로 한 번 쓴다
   (메타데이터에 없음).
4. **나머지 Winapi.*·직접 사용 약 20 파일**을 옮긴다.
5. **FPC RTL 유닛 약 20개**를 Win32.*(winrtl) 로 옮긴다.
6. manifest·paths.txt·rtlwin.dpk 에서 FPC Windows 유닛을 뺀다. 남은 참조가 있으면 빌드가 실패하므로 그것이 검증.
7. 셀프 테스트·파일럿·run_tests, rtlwin 크기 비교.

## 결과(2026-12-05)

단계 1~6 완료. FPC 의 `windows`·`messages`·winunits-base(activex·commctrl·commdlg·dwmapi·multimon·ole2·
shellapi·shlobj·tlhelp32·uxtheme·winspool)와 `rtl\win\wininc` 는 플랫폼에서 빠졌다(소스 삭제, manifest·units.txt·
paths.txt·rtlwin.dpk 정리). lib 어디에도 그 ppu 가 없고, 남은 참조는 빌드 실패로 드러난다.

- **Winapi.* 는 RTL 층**: FPC 유닛(comobj·registry·process·pipes·fpwinmonitor·system.ioutils·
  system.diagnostics·dateutils)이 FPC `windows` 대신 `Winapi.Windows`·`Winapi.ActiveX` 를 쓰므로, `lumi lib` 가
  `source\rtl\winapi` 전부를 FPC RTL 과 한 번에(fpcrtl_all, `lib\win64\fpc`) 빌드한다. 그 뒤 단계·build-studio 의
  검색 경로에서는 winapi 소스를 뺐다(다른 옵션으로 다시 컴파일되면 ppu 가 어긋남). 유닛마다 `{$mode unleashed}`.
- **유닛 범위 Winapi**: `platform.cfg`·`net.cfg`·static.cfg 에 `-FNWinapi`(델파이 기본 범위와 같음) — `uses Windows`
  가 `Winapi.Windows`. FPC 시절의 `-UaWinapi.X=X` 별칭은 지웠다(SC 코드가 이 별칭으로 FPC windows 를 쓰고 있었다).
- **System 형 가림**: 메타데이터의 `VARIANT`·`PVARIANT` 가 대소문자 무시로 `System.Variant` 를 가리고 있었다
  (`uses Winapi.Windows` 만으로 `var V: Variant` 가 레코드). 생성기 RtlNames 로 `VARIANT_` 로 바꾸고 델파이 이름
  `TVariantArg` 를 Winapi.ActiveX 에 둔다. `PUnicodeString` 도 같은 처리.
- **COM 메서드의 nil 인자**: metadata 가 [Optional] 을 빠뜨린 출력 인자(ITypeInfo.Invoke 의 pVarResult 등)는
  생성기 `ComPointerParams` 표로 포인터(델파이와 같음).
- **크기 검사**: 2266개 비교(전 1757). MINIDUMP 콜백(CONTEXT 가 `#pragma pack(4)` 안) 은 `align.padBefore`,
  POINTER_32 필드는 `fieldTypes` 로 맞춤. 가변 길이 배열·SDK 보다 새 메타데이터(XSTATE_CONFIGURATION)는 알려진 차이.
- rtlwin100.fpl 5,329,427 → 4,752,403 바이트.
- 흰 화면 문제(파일럿 colors=1, ImageApp 픽셀 #FFFFFF)는 이번 변경 전 커밋(231ae1b)에서도 똑같이 나서 이 작업과
  무관하다 — 따로 조사.

남은 것: winunits-base 의 comobj·comconst 를 플랫폼 자체 구현으로 바꿀지.

## FPC 를 바라보지 않게 (2026-12-05, 이어서)

사용자 "fpc를 바라보지 않도록 모두 조치해" — 우리 코드·설정, RTL 유닛 이름, 도구, 툴체인 경로 넷 다.

- **우리 코드**: IFDEF FPC 갈래 정리(SC·net 23파일), IDE 의 TProcess·RegExpr 를 TSCProcess·TRegEx 로.
- **RTL 유닛은 델파이 이름**: `tools\rtlimport\rtlimport.py` 의 RENAMES 가 복사본의 파일과 `unit` 줄을 바꾼다
  (sysutils → System.SysUtils, classes → System.Classes, registry → System.Win.Registry, comobj → System.Win.ComObj,
  db → Data.DB ... 23개). `units.txt` 셋째 열이 플랫폼 이름. `platform.cfg` 는 델파이 기본 범위
  `-FNWinapi -FNSystem.Win -FNSystem -FNData` 만 두고 `-Ua` 별칭은 하나도 없다 — `uses SysUtils` 도
  `uses System.SysUtils` 도 같은 유닛. 델파이에 짝이 없는 FPC 유닛(fgl·md5·lnfodwrf 등)은 이름 그대로.
- **예외 — generics**: generics.collections·generics.defaults 는 FPC 이름 그대로 두고
  `source\rtl\System.Generics.Collections`·`.Defaults` 가 `uses export` 로 넘긴다. 점 이름으로 바꾸면
  `TDictionary<K, V>.Create(TIStringComparer.Ordinal)` 의 오버로드 고르기가 깨지는 컴파일러 결함
  (작업 공간의 `docs\compiler-backlog.md`).
- **컴파일러 수정 2건**(MoonCompiler platform 브랜치): `sync` 가 Classes 를 `SYSTEM.CLASSES` 로도 찾음(pexpr),
  짧은 이름이 -FN 범위를 붙여 패키지 안 유닛이면 그 이름으로 등록(fppu registerunit — 아니면 `uses SysUtils`
  프로그램이 rtl 패키지 대신 System.SysUtils.o 를 정적으로 끌어와 RESSTR 기호가 비었다).
- **도구도 플랫폼 RTL 위로**: `build-tools.ps1` 이 lumi 보다 먼저 같은 입력(System 급 유닛·네이티브 오브젝트만
  툴체인에서, 나머지는 source\rtl\fpc·win32·winapi)으로 stage-0 RTL 을 `out\tools\rtl` 에 빌드하고, 도구는
  그 위에서 컴파일된다(`-dLUMI_TOOLS`: leaktrack 이 빠짐 — IDE 가 프로그램에 준 LUMI_LEAKS 를 lumidbg 가
  물려받아 보고서를 쥐고 있었다). lumi·lumilsp·lumidbg 의 JSON 은 fpjson 대신 Net.Json, lumi 의 /health
  확인은 fphttpclient 대신 Winsock.
- **Win32 바인딩**: NTSTATUS 가 부호 있는 정수라 `ExceptionCode = $E0465043` 이 늘 거짓이었다.
  win32gen `fieldTypes`(EXCEPTION_RECORD*.ExceptionCode: Cardinal)·`constantTypes`(NTSTATUS 상수 → Cardinal)
  로 델파이(DWORD)와 같게.
- **lumidbg**: 프로그램의 끝을 OS 에 돌려준 뒤(핸들이 닫힌 뒤) `exited` 를 알린다.
- **툴체인에서 오는 것(컴파일러 계약)**: ppcx64, moon-base.cfg, System 급 ppu(system·objpas·sysinit·sysdelay·
  fpintres), 네이티브 오브젝트(moonzlib_*.o·libmoonpcre*.a), fpcres, 툴체인 fpc.cfg 에서 -Ua·-FN 을 뺀 static.cfg.
  도구가 아직 FPC 이름으로 쓰는 RTL 유닛: Process(TProcess), DOM·XMLRead.

## 위험

- 334 파일이 한 번에 바뀌는 층이라, 단계 1의 측정 없이 손대면 오류가 수천 개 나올 수 있다 — 측정부터.
- 메시지 레코드·COM(ActiveX·ComObj)의 형이 다르면 런타임에만 드러나는 오류(크기·호출 규약)가 생길 수 있다 —
  win32 크기 검사(MSVC 1616/1757 비교)와 셀프 테스트로 잡는다.
- 컴파일러 수정이 필요해 보이면 docs\compiler-backlog.md 에 적고 도구·라이브러리로 우회한다.

## RTL 정리 (2026-12-05, 이어서)

사용자 "source/rtl 은 여전히 정리가 미흡함. fpc 의존성을 최소화하고 나머지들도 정리해" — 범위 "전부".

- **배치는 델파이처럼**: `source\rtl\fpc`(FPC 트리 rtl\...·packages\*\src) 를 없애고 `sys`(System.SysUtils·Types·
  TypInfo·Variants·Character ...)·`common`(System.Classes·Math·StrUtils·IOUtils·Generics.*·RegularExpressions ...)·
  `win`(Winapi.*·System.Win.*·winrtl·sharedtypes·leaktrack)·`data`(Data.DB·FmtBcd·memds) 로. `winapi` 폴더는
  델파이의 rtl\win 처럼 `win` 에 합쳤다. `win32` 는 생성 바인딩 그대로. 파일은 `.pas`, 델파이에 이름이 있는
  유닛은 그 철자(System.IOUtils.pas). git mv 라 이력이 이어진다. 출처는 `source\rtl\ORIGIN.md`.
- **빌드 파일**: `fpc.cfg`·`manifest.txt`·`paths.txt` 와 `tools\rtlimport\units.txt` 대신 `source\rtl\rtl.cfg`·
  `paths.txt`·`units.txt`(플랫폼 이름 한 줄씩). lumi lib 는 `lib\win64\rtl` 에(전 `lib\win64\fpc`).
  `tools\rtlimport` 는 은퇴.
- **조건 갈래 걷기**: `tools\unifdef`(파스칼 unifdef, 삼가 평가) 로 Win64·x86-64·이 컴파일러에서 정해지는
  `{$IFDEF}` 를 소스에서 풀었다 — 131파일, 조건 1554개, 갈래 1196개, 6,488줄 감소. 정의 목록
  `tools\unifdef\win64.defines` 는 `ppcx64 -va` 의 "Macro defined/undefined" 최종 상태(95개).
- **죽은 유닛 삭제**: regexpr, process·pipes(fcl-process), dom·dtdmodel·xmlread·xmlreader·xmltextreader·xmlutils
  (fcl-xml), uriparser. 도구는 `tools\common\LumiRun`(CreateProcess·파이프)·`LumiXml`(.dproj 읽기) 로.
  System.NetEncoding 의 쓰지 않던 xmlread 참조도 뺐다. 똑같은 varerror.inc 두 벌은 하나로.
- **래퍼 정리**: widestrutils 와 System.WideStrUtils(전달 + PWideChar 루틴) 를 System.WideStrUtils 하나로.
- **generics 도 델파이 이름**: generics.collections·generics.defaults → System.Generics.Collections·.Defaults(전달
  유닛 삭제). 예전 컴파일러 결함은 6cf2dd2c 뒤로 재현되지 않는다(작업 공간의 `docs\compiler-backlog.md`).
- **종료 코드 217**: 셀프 테스트의 인터페이스 변수(ISCStyleScope)가 디자인 표면이 닫힌 뒤 풀리며 해제된 폼의
  `_Release` 를 불렀다. 쓰고 바로 nil.
