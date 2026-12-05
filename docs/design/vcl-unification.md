# UI 통합: ui·vclcompat·sc → Vcl.* (2026-12-05~)

사용자 지시: "source\ui, vclcompat 그리고 sc\ 폴더안의 것들도 기능별로 통합. sc*.pas 와 TSC* 는 sc 를 모두
떼어냄(델파이용에서 온 것이라 TEdit 등으로 교체가 불가능해 만든 것; 여긴 바닥부터 새로 만드니 TSC 로 갈 이유
없음). Vcl.*.pas 유닛명."

## 결정 (AskUserQuestion, 모두 권장안)

- 같은 이름이 계층으로 겹치면(UI.Forms.TForm ← SCPlatformForms.TCustomForm ← SCForm.TSCForm 등) **계층을
  합친다**: UI 기반 + vclcompat 어댑터 + SC 기반을 델파이 이름의 한 계층으로.
- 화면 없는 SC 유닛은 **용도별 이름공간**: System.*(core·holiday), Net.*(net), Data.Export.*·Data.Excel.*,
  System.Script.*(QuickJS). 화면 것만 Vcl.*.
- 컨트롤은 **델파이에 있는 것은 델파이 유닛으로 합치고**(Vcl.StdCtrls·ExtCtrls·ComCtrls·Grids·Menus·Dialogs·
  DBCtrls ...), 없는 것은 기능별 유닛(SCKanban → Vcl.Kanban).

이름 표는 한 곳: `tools\vclport\plan.py`(묶음 GROUPS, 이름공간 NON_VISUAL, 예외 RENAMES). 검사는
`tools\vclport\check.py`(합친 뒤 interface uses 순환, 패키지 경계).

## 실측 (2026-12-05)

- 유닛 660개(ui 23, vclcompat 16, sc 621) → 대상 532개, 합치는 묶음 26개.
- TSC 형 905개(Win32 의 SC_* 구조체 TSCAction 등은 대상 아님 — ui·vclcompat·sc 가 선언한 것만),
  참조 약 1만 7천 곳(498파일). 언어 자원 키는 유닛 이름이 접두어(gen-resstrings 가 소스에서 생성).
- **TSC → T 이름 충돌 48개**(Win32 구조체 제외):
  - 계층 합치기: TCustomControl·TGraphicControl·TCustomForm·TForm·TFormClass·TFrame·THintWindow·TImage·
    TImageList·TDataModule·TCaptionButton·TCommand·TStyle·TStyleState·TPadding·TBorderStyle·TScrollBarKind·
    TBevelStyle·TImeMode·TTextAlign·TOpenDialog·TSaveDialog·TPixelFormat·TFontStyle(s)·TColor·TTimer ...
  - RTL 과 겹침(대체 구현이거나 보조): TSCRegistry↔TRegistry, TSCStopWatch↔TStopwatch, TSCValue↔TValue,
    TSCPath↔TPath, TSCEncoding↔TEncoding, TSCHash↔THash, TSCRegex↔TRegEx, TSCThreadPool↔TThreadPool,
    TSCTimeZone↔TTimeZone, TSCPersistent↔TPersistent, TSCStrings↔TStrings, TSCItem↔TItem(Generics) ...
    — 하나씩: RTL 쪽으로 합치거나(기능을 RTL 클래스에) 뜻이 드러나는 다른 이름.
  - SC 안끼리: TSCLink↔TLink(SCUpdate.Packages), TSCMd5↔TMD5, TSCTerminal↔TTerminal.
- **델파이 묶음과 SC 의존 층이 어긋남**: 26개 묶음 중 18개는 지금 바로 합칠 수 있고(순환 없음),
  핵심 8개(Vcl.Controls·Forms·Graphics·StdCtrls·ComCtrls·Menus·Dialogs·DBCtrls)는 묶으면 interface 순환이
  생긴다. 상호 참조 17쌍, 예: 버튼(SCButtons)이 메뉴(SCBar)를 쓰고 메뉴가 버튼 그리기(SCButtonRender)·
  리스트박스를 씀, SCStyle 이 SCColor·SCUITypes 를 쓰는데 UI.Graphics·UI.Controls 가 UI.Styles 를 씀,
  SCHintWindow(Controls) 가 SCRichText(ComCtrls) 를 씀. 코드에서 의존을 끊거나 멤버를 옮겨야 한다.
- **패키지**: 묶음 대부분이 ui·sc·controls·sceditor·scextra 패키지에 걸친다. 패키지는 이미지당 내보내기
  65535 한도로 `tools\splitsc\layers.py` 가 층을 나눈 것 — 통합 뒤 패키지 구성을 다시 계산해야 한다.

## 단계

1. **이름 1:1** — 유닛을 하나씩 새 이름으로(합치지 않고: SCButtons → Vcl.Buttons 처럼 그 유닛만의 이름),
   충돌 없는 TSC* → T*. 참조·dpk·언어 자원·IDE·시험·샘플 전부 도구로. 빌드·셀프 테스트로 확인.
2. **합치기** — 바로 되는 18개 묶음을 합침(도구: interface·implementation·initialization 병합, uses 합집합).
3. **의존 끊기** — 핵심 8개 묶음의 상호 참조 17쌍을 코드에서 풀고 합침.
4. **계층 합치기** — 겹치는 형 48개를 하나씩(TForm·TCustomControl 계층, RTL 과 겹치는 것).
5. **폴더·패키지** — 기능별 폴더(source\vcl ...)와 패키지 구성(layers.py 재계산).
6. 파일럿 한 번, 문서·메모리.
