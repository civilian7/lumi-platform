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

## 단계

1. **측정**: `Winapi.Windows`·`Winapi.Messages` 를 Win32.* 내보내기로 바꾼 시험판으로 전체를 빌드해 빠진 이름을
   모은다(이름·형·인자 형태별 개수). 이 목록이 다음 단계의 입력.
2. **델파이 호환 이름의 생성**: 빠진 것 대부분은 규칙으로 만들 수 있다(접미사 없는 이름 → W, `T`/`P` 형 별칭,
   델파이 쪽 overload). 손으로 쓰지 않고 win32gen 의 설정(win32gen.json)에서 `Winapi.*` 호환 유닛을 생성한다 —
   단일 출처·빌드 시 검증([[AI 친화 설계]]).
3. **Winapi.Messages**: 메시지 상수는 Win32.* 에서, 메시지 레코드(`TMessage`·`TWM*`)는 델파이 정의대로 한 번 쓴다
   (메타데이터에 없음).
4. **나머지 Winapi.*·직접 사용 약 20 파일**을 옮긴다.
5. **FPC RTL 유닛 약 20개**를 Win32.*(winrtl) 로 옮긴다.
6. manifest·paths.txt·rtlwin.dpk 에서 FPC Windows 유닛을 뺀다. 남은 참조가 있으면 빌드가 실패하므로 그것이 검증.
7. 셀프 테스트·파일럿·run_tests, rtlwin 크기 비교.

## 위험

- 334 파일이 한 번에 바뀌는 층이라, 단계 1의 측정 없이 손대면 오류가 수천 개 나올 수 있다 — 측정부터.
- 메시지 레코드·COM(ActiveX·ComObj)의 형이 다르면 런타임에만 드러나는 오류(크기·호출 규약)가 생길 수 있다 —
  win32 크기 검사(MSVC 1616/1757 비교)와 셀프 테스트로 잡는다.
- 컴파일러 수정이 필요해 보이면 docs\compiler-backlog.md 에 적고 도구·라이브러리로 우회한다.
