# lumi 플랫폼

[English](README.md) | **한국어**

윈도우 업무용 앱을 만드는 플랫폼과 전용 IDE인 **lumiStudio** 입니다. 화면은 선언형 폼 파일과 델파이 호환 파스칼 코드로 만듭니다. 데이터는 데이터 컴포넌트로 REST 서비스나 데이터베이스에서 가져옵니다. 모든 기능을 명령줄로 쓸 수 있어서 사람도, AI 에이전트도 같은 방식으로 다룹니다.

버전 0.3.0 · Windows 10 이상, x64 · [MIT 라이선스](LICENSE)

![lumiStudio 폼 디자이너](docs/images/lumistudio-designer.png)

![lumiStudio 코드 편집기](docs/images/lumistudio-code.png)

## 들어 있는 것

- **lumiStudio(IDE):** 증분 파서와 언어 서버를 쓰는 코드 편집기, 폼 디자이너, 오브젝트 인스펙터, 프로젝트·패키지 관리, 디버거, Git 패널, API 클라이언트가 있습니다. IDE 명령을 AI 도구에 열어 주는 MCP 서버도 들어 있고 화면은 한국어와 영어를 지원합니다.
- **`lumi`(명령줄 도구):** 프로젝트 빌드·검사·실행·테스트, 플랫폼 패키지 재빌드, IDE 명령 호출을 합니다.
- **컴포넌트 라이브러리(`Vcl.*`):** 창 없는 Direct2D 컨트롤입니다. 키보드·마우스 동작은 윈도우 표준을 따르고 CSS로 모양을 정하며 밝은·어두운 테마를 지원합니다. 모든 컨트롤이 UI 자동화에 노출되고 데이터 컨트롤, 차트, 그리드, 리포트도 있습니다.
- **런타임 패키지(`.fpl`):** 앱이 불러다 쓰거나, 패키지 없이 빌드하면 실행 파일에 정적으로 묶입니다.
- **샘플(`samples/`):** 폼과 액션으로 만든 메모장 복제본 같은 예제가 있습니다.

## 설치

[Releases](https://github.com/civilian7/lumi-platform/releases) 페이지에서 `lumi-setup-<버전>.exe` 를 받아 실행합니다. 관리자 권한 없이 현재 사용자에게 설치하며(대화상자에서 모든 사용자도 고를 수 있습니다), 컴파일러와 플랫폼 라이브러리, 샘플이 함께 들어 있고 `lumi` 를 PATH 에 추가할 수도 있습니다. 새 버전은 lumiStudio 가 직접 알려 줍니다. 도움말 > 업데이트 확인과 하루 한 번 시작할 때 확인하며, 도구 > 옵션 > IDE 환경에서 끌 수 있습니다.

소스에서 직접 빌드하려면 아래를 따르세요.

## 시작하기

Free Pascal 기반의 델파이 호환 컴파일러인 [MoonCompiler](https://github.com/civilian7/MoonCompiler) 툴체인이 필요합니다. 빌드는 기본으로 `..\MoonCompiler\toolchain` 을 찾고 다른 곳에 두었다면 환경 변수 `LUMI_TOOLCHAIN` 으로 알려 줍니다.

```text
.\build-tools.ps1                 lumi, 언어 서버, 플랫폼 라이브러리, 디자인 호스트를 빌드
.\bin\lumi.exe lib                소스를 고친 뒤 플랫폼 패키지를 다시 빌드
.\build-studio.ps1                lumiStudio 를 빌드하고 실행
.\bin\lumi.exe run samples\notepad
python -I tests\run_tests.py      회귀 테스트 실행
```

인자 없이 `lumi` 를 실행하면 명령 목록이 나옵니다. 명령줄, 빌드 구조, 패키지, 스타일, 제목 표시줄, 자동화, 앱 서비스는 [docs/platform-reference.md](docs/platform-reference.md)(영어)에 있습니다.

## 문서

- [플랫폼 참조](docs/platform-reference.md)(영어)
- [설계 문서](docs/design)
- [알려진 문제](docs/known-issues.md)(영어)
- [오픈소스 라이선스](docs/open-source-licenses.md)
- [감사의 글](docs/acknowledgements.md)

## 라이선스

플랫폼은 [MIT 라이선스](LICENSE)로 공개합니다. `source/net` 의 유닛은 Delphi-Cross-Socket에서 나온 것이라 LGPL-3.0을 유지합니다. 자세한 내용은 [source/net/LICENSE.md](source/net/LICENSE.md) 를 보세요. 서드파티 컴포넌트와 라이선스는 [docs/open-source-licenses.md](docs/open-source-licenses.md) 에 정리되어 있습니다.
