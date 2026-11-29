/// <summary>
///   워크스페이스 탭 공용 인터페이스.
///   탭 타입별 `is TSCXxxTab` 분기를 `Supports(Tab, IXxx)` 로 치환해 Workspace 의
///   탭 타입 의존을 제거한다. 새 탭 타입 추가 시 Workspace 를 건드리지 않아도 됨.
///   인터페이스 역할 분리:
///     - ISCTabDocument    : 파일 수명 (FilePath/Modified/Save/Reload/CanClose)
///     - ISCTabExecutable  : 실행 가능 탭 (SQL/Python/Script — Execute 메서드)
///     - ISCTabPrintable   : 인쇄/PDF 내보내기 가능 탭
///     - ISCTabSearchable  : 에디터 Ctrl+F 검색 지원 탭
///     - ISCTabCancelable  : 실행 중단 가능 탭 (ESC 로 워커 kill)
///   구현은 각 탭 클래스에서 직접 (`TSCXxxTab = class(TSCPageTabSheet, ISCTabDocument)`).
///   기본 구현이 필요하면 TSCPageTabSheet 에 implements 지시어 사용.
/// </summary>
unit SCTabDocument;

interface

type
  /// <summary>
  ///   파일/문서 수명 관리 인터페이스. 저장/복원/수정 여부 등 공통 조작.
  /// </summary>
  ISCTabDocument = interface
    ['{5A2D7F3E-8C6B-4E9A-9F4D-1B2C3D4E5F60}']
    /// <summary>탭에 연결된 파일 경로를 반환. 연결된 파일이 없으면 빈 문자열.</summary>
    function GetFilePath: string;
    /// <summary>저장하지 않은 변경사항이 있는지 반환.</summary>
    function GetModified: Boolean;
    /// <summary>탭 목록에 표시할 문서 제목을 반환.</summary>
    function GetTitle: string;
    /// <summary>
    ///   탭 저장. FilePath 가 비었으면 SaveAs 로 위임.
    /// </summary>
    procedure Save;
    /// <summary>
    ///   다른 이름으로 저장. 경로는 호출자가 다이얼로그로 받아 전달.
    /// </summary>
    procedure SaveAs(const APath: string);
    /// <summary>
    ///   디스크에서 다시 읽어와 변경사항 버림.
    /// </summary>
    procedure Reload;
    /// <summary>
    ///   탭을 닫아도 안전한지 판정. Modified 이면 사용자 확인 다이얼로그 표시 후 True/False 반환.
    ///   저장 여부는 구현자가 결정 (Save 호출 또는 버림).
    /// </summary>
    function CanClose: Boolean;
    /// <summary>탭에 연결된 파일 경로. 연결된 파일이 없으면 빈 문자열.</summary>
    property FilePath: string read GetFilePath;
    /// <summary>저장하지 않은 변경사항이 있는지 여부.</summary>
    property Modified: Boolean read GetModified;
    /// <summary>탭 목록에 표시할 문서 제목.</summary>
    property Title: string read GetTitle;
  end;

  /// <summary>
  ///   실행 가능한 탭. SQL 쿼리/Python 셀/스크립트 실행 등.
  /// </summary>
  ISCTabExecutable = interface
    ['{6B3E8A4F-9D7C-5F0B-A054-2C3D4E5F6071}']
    /// <summary>
    ///   현재 탭의 기본 실행 동작 (F5 / Ctrl+Enter 기본 바인딩).
    /// </summary>
    procedure Execute;
    /// <summary>
    ///   실행 가능 상태 (연결 상태·문법 오류 없음 등 종합 판정).
    /// </summary>
    function CanExecute: Boolean;
  end;

  /// <summary>
  ///   인쇄/PDF 내보내기 가능한 탭.
  /// </summary>
  ISCTabPrintable = interface
    ['{7C4F9B50-AE8D-6A1C-B165-3D4E5F607182}']
    /// <summary>탭의 내용을 호출자가 지정한 경로에 PDF로 저장.</summary>
    procedure ExportPdf(const APath: string);
    /// <summary>현재 탭의 내용을 인쇄할 수 있는지 여부.</summary>
    function CanPrint: Boolean;
    /// <summary>
    ///   인쇄 가능 여부 — CanPrint 와 동일 (CanPrint 는 컴파일러 충돌 가능성 회피용 별칭).
    /// </summary>
    function IsPrintable: Boolean;
    /// <summary>
    ///   인쇄 다이얼로그 표시 후 사용자 확인 시 인쇄 실행. 구현체가 PrintDialog/PrintSetup 처리.
    /// </summary>
    procedure Print;
  end;

  /// <summary>
  ///   Ctrl+F 검색/치환 지원 탭.
  /// </summary>
  ISCTabSearchable = interface
    ['{8D50AC61-BF9E-7B2D-C276-4E5F60718293}']
    /// <summary>현재 탭의 에디터에서 텍스트를 찾는 UI를 표시.</summary>
    procedure ShowFind;
    /// <summary>현재 탭의 에디터에서 찾은 텍스트를 바꾸는 UI를 표시.</summary>
    procedure ShowReplace;
  end;

  /// <summary>
  ///   실행 중단 가능 탭. ESC 눌렀을 때 워커 프로세스 kill 등.
  /// </summary>
  ISCTabCancelable = interface
    ['{9E61BD72-C0AF-8C3E-D387-5F607182A3A4}']
    /// <summary>
    ///   현재 실행 중인 작업을 중단. 비실행 상태면 no-op.
    /// </summary>
    procedure CancelExecution;
    /// <summary>
    ///   현재 실행 중인지 여부.
    /// </summary>
    function IsExecuting: Boolean;
  end;

implementation

end.
