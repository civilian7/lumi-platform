unit IdeStrings;

{ The IDE shell's screen text: Korean originals here, other languages in
  data\lang\<code>\ide.lang (key IdeStrings.<name>; an empty or missing value
  falls back to the original). Read through SRes(@SName) so a language change
  shows at once. }

interface

uses
  SCLang;

const
  { the product and its codename (not translated) }
  ProductName = 'lumiStudio';
  ProductCodename = 'seoul';

resourcestring
  SShellCaption = 'lumiStudio';
  SPanelProject = '프로젝트';
  SPanelEditors = '편집기';
  SViewCode = '코드';
  SViewDesign = '디자인';
  SViewHistory = '기록';
  SWelcomeTab = '시작 페이지';
  SWelcomeNew = '새로 만들기';
  SWelcomeOpen = '열기';
  SWelcomeRecent = '최근 프로젝트';
  SPanelInspector = '속성';
  SPanelOutput = '출력';
  SPanelErrors = '오류 목록';
  SLogFolder = '폴더: %s';
  SLogOpen = '열기: %s';
  SLogSave = '저장: %s';
  SLogBuild = '빌드: %s';
  SLogBuildOk = '빌드 성공';
  SLogBuildFailed = '빌드 실패: 진단 %d개';
  SLogBuildUnreadable = '빌드 결과를 읽지 못했습니다: %s';
  SLogLanguage = '언어: %s';
  SPanelTerminal = '터미널';
  SPanelStructure = '구조';
  SPanelPalette = '도구 팔레트';
  SLogNotYet = '%s: 아직 지원하지 않습니다';
  SStatusModified = '수정됨';
  SStatusInsert = '삽입';
  SStatusOverwrite = '겹쳐 쓰기';
  SStructureUses = '사용 유닛';
  SStructureTypes = '형';
  SStructureRoutines = '프로시저';
  SLogRun = '실행: %s';
  SLogRunEnded = '%s 끝남 (종료 코드 %d)';
  SLogRunBusy = '%s 이(가) 아직 실행 중입니다 (Ctrl+F2 로 끝내기)';
  SLogReset = '%s 끝냄';
  SPromptLineNumber = '줄 번호';
  SAskSave = '%s 의 바뀐 내용을 저장할까요?';
  SMenuFile = '파일';
  SMenuOpenFolder = '폴더 열기...';
  SMenuSave = '저장';
  SMenuExit = '끝내기';
  SMenuBuild = '빌드';
  SMenuBuildProject = '프로젝트 빌드';
  SMenuView = '보기';
  SMenuTerminal = '터미널';
  SMenuLanguage = '언어';
  SMenuKorean = '한국어';
  SMenuEnglish = 'English';
  SLogTerminalMissing = '터미널을 열 수 없습니다: sc_shell.dll 이 없습니다';

{ the system's UI language as a language code: 'ko' for Korean, else 'en' }
function SystemLanguageCode: string;

{ an IDE screen text by its name (SWelcomeNew), in the current language; '' when there is none }
function IdeText(const AName: string): string;

implementation

uses
  Winapi.Windows, SysUtils;

function SystemLanguageCode: string;
begin
  Result := if (GetUserDefaultUILanguage and $3FF) = LANG_KOREAN then 'ko' else 'en';
end;

const
  IdeStringItems: array[0..48] of TSCResStringItem = (
    (Res: @SShellCaption; Name: 'SShellCaption'),
    (Res: @SPanelProject; Name: 'SPanelProject'),
    (Res: @SPanelEditors; Name: 'SPanelEditors'),
    (Res: @SViewCode; Name: 'SViewCode'),
    (Res: @SViewDesign; Name: 'SViewDesign'),
    (Res: @SViewHistory; Name: 'SViewHistory'),
    (Res: @SWelcomeTab; Name: 'SWelcomeTab'),
    (Res: @SWelcomeNew; Name: 'SWelcomeNew'),
    (Res: @SWelcomeOpen; Name: 'SWelcomeOpen'),
    (Res: @SWelcomeRecent; Name: 'SWelcomeRecent'),
    (Res: @SPanelInspector; Name: 'SPanelInspector'),
    (Res: @SPanelOutput; Name: 'SPanelOutput'),
    (Res: @SPanelErrors; Name: 'SPanelErrors'),
    (Res: @SLogFolder; Name: 'SLogFolder'),
    (Res: @SLogOpen; Name: 'SLogOpen'),
    (Res: @SLogSave; Name: 'SLogSave'),
    (Res: @SLogBuild; Name: 'SLogBuild'),
    (Res: @SLogBuildOk; Name: 'SLogBuildOk'),
    (Res: @SLogBuildFailed; Name: 'SLogBuildFailed'),
    (Res: @SLogBuildUnreadable; Name: 'SLogBuildUnreadable'),
    (Res: @SLogLanguage; Name: 'SLogLanguage'),
    (Res: @SPanelTerminal; Name: 'SPanelTerminal'),
    (Res: @SMenuFile; Name: 'SMenuFile'),
    (Res: @SMenuOpenFolder; Name: 'SMenuOpenFolder'),
    (Res: @SMenuSave; Name: 'SMenuSave'),
    (Res: @SMenuExit; Name: 'SMenuExit'),
    (Res: @SMenuBuild; Name: 'SMenuBuild'),
    (Res: @SMenuBuildProject; Name: 'SMenuBuildProject'),
    (Res: @SMenuView; Name: 'SMenuView'),
    (Res: @SMenuTerminal; Name: 'SMenuTerminal'),
    (Res: @SMenuLanguage; Name: 'SMenuLanguage'),
    (Res: @SMenuKorean; Name: 'SMenuKorean'),
    (Res: @SMenuEnglish; Name: 'SMenuEnglish'),
    (Res: @SLogTerminalMissing; Name: 'SLogTerminalMissing'),
    (Res: @SPanelStructure; Name: 'SPanelStructure'),
    (Res: @SPanelPalette; Name: 'SPanelPalette'),
    (Res: @SLogNotYet; Name: 'SLogNotYet'),
    (Res: @SStatusModified; Name: 'SStatusModified'),
    (Res: @SStatusInsert; Name: 'SStatusInsert'),
    (Res: @SStatusOverwrite; Name: 'SStatusOverwrite'),
    (Res: @SStructureUses; Name: 'SStructureUses'),
    (Res: @SStructureTypes; Name: 'SStructureTypes'),
    (Res: @SStructureRoutines; Name: 'SStructureRoutines'),
    (Res: @SLogRun; Name: 'SLogRun'),
    (Res: @SLogRunEnded; Name: 'SLogRunEnded'),
    (Res: @SLogRunBusy; Name: 'SLogRunBusy'),
    (Res: @SLogReset; Name: 'SLogReset'),
    (Res: @SPromptLineNumber; Name: 'SPromptLineNumber'),
    (Res: @SAskSave; Name: 'SAskSave'));

function IdeText(const AName: string): string;
begin
  Result := '';
  for var Item in IdeStringItems do
    if CompareText(Item.Name, AName) = 0 then
      Exit(SRes(Item.Res));
end;

initialization
  SCRegisterResStrings('IdeStrings', IdeStringItems);
end.
