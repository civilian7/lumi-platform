# 메모장 예제

Windows 메모장을 form 기반으로 옮긴 예제입니다. 화면 배치와 메뉴, 단축키는 `.form` 파일에 있고, 코드에는 각 기능이 하는 일만 있습니다.

![메모장](../output/notepad.png)

## 폴더

| 폴더 | 내용 |
|---|---|
| `src` | 소스. `Notepad.fpr`, 본 창 `NotepadForm`, 찾기·바꾸기 창 `FindForm`, 아이콘 `Notepad.ico` |
| `bin` | 빌드한 `Notepad.exe`가 놓이는 곳 (프로젝트의 `outputDir`) |
| `output` | 화면 캡처 같은 확인용 산출물 |
| `docs` | 이 문서 |

컴파일러가 만드는 중간 파일은 `out`에 쌓입니다. 이 폴더는 git이 무시합니다.

## 실행

```
lumi run samples/notepad
```

파일 이름을 인자로 주면 그 파일을 엽니다.

## 기능은 액션으로

메뉴 항목에는 `Action`만 걸려 있고, 캡션과 단축키는 액션에서 가져옵니다. 한 기능을 메뉴, 단축키, 나중에 만들 도구 모음 어디에 걸어도 처리하는 곳은 한 군데입니다.

| 메뉴 | 액션 | 단축키 | 처리 |
|---|---|---|---|
| 파일 | `ActNew` `ActOpen` `ActSave` `ActSaveAs` `ActExit` | Ctrl+N, O, S, Shift+S | `NotepadForm`의 `...Execute` |
| 편집 | `ActUndo` `ActCut` `ActCopy` `ActPaste` `ActDelete` `ActSelectAll` | Ctrl+Z, X, C, V, Del, A | 표준 `TEditAction`. 코드 없음 |
| 편집 | `ActFind` `ActFindNext` `ActFindPrevious` `ActReplace` | Ctrl+F, F3, Shift+F3, Ctrl+H | `FindForm` |
| 편집 | `ActGoTo` `ActTimeDate` | Ctrl+G, F5 | `NotepadForm` |
| 서식 | `ActWordWrap` `ActFont` | | `NotepadForm` |
| 보기 | `ActZoomIn` `ActZoomOut` `ActZoomReset` `ActStatusBar` | Ctrl+=, Ctrl+-, Ctrl+0 | `NotepadForm` |
| 도움말 | `ActAbout` | | `NotepadForm` |

`.form`에서 단축키는 숫자로 씁니다(`Ctrl` = 16384, `Shift` = 8192, `Alt` = 32768에 키 코드를 더한 값). 어떤 키인지는 같은 줄의 주석에 적어 두었습니다.

## 파일을 다루는 방식

- 인코딩은 BOM으로 알아보고, 없으면 UTF-8로 읽습니다. 저장할 때는 읽은 인코딩과 BOM 유무를 그대로 지킵니다. 새 문서는 BOM 없는 UTF-8입니다.
- 줄 끝(CRLF, LF, CR)과 마지막 줄의 줄 바꿈 유무도 읽은 그대로 저장합니다.
- 상태 표시줄에 줄과 열, 배율, 줄 끝, 인코딩이 나옵니다.
- 저장하지 않은 변경이 있으면 제목 앞에 `*`가 붙고, 닫거나 새 문서를 열기 전에 저장 여부를 묻습니다.

## 편집 키

편집 상자(`TMemo`)와 입력칸(`TEdit`)은 Windows 기본 동작을 따릅니다.

| 키 | 동작 |
|---|---|
| Ctrl+Home, Ctrl+End | 문서 처음, 끝 (`TEdit`은 Home, End가 같습니다) |
| Ctrl+←, Ctrl+→ | 낱말 단위 이동. Shift를 더하면 선택 |
| Ctrl+Backspace, Ctrl+Delete | 앞, 뒤 낱말 지우기 |
| Ctrl+Insert, Shift+Insert, Shift+Delete | 복사, 붙여넣기, 잘라내기 |
| Ctrl+Shift+Z | 다시 실행 |
| 더블클릭, 트리플클릭 | 낱말 선택, 줄 선택 (`TMemo`) |
| ↑, ↓ | 짧은 줄을 지나도 처음 가로 위치로 돌아옵니다 |
| ←, → | 선택이 있으면 선택의 시작, 끝으로 접힙니다 |
| Home, End | 줄바꿈된 행의 처음, 끝 |

## 넣지 않은 것

인쇄, 쪽 설정, 저장 대화상자에서 인코딩 고르기, 탭, 다크 모드 전환은 없습니다.
