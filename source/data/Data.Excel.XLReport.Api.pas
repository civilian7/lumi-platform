unit Data.Excel.XLReport.Api;

{$WARN SYMBOL_PLATFORM OFF}

interface

const
  SCXLReportDll = 'sc_xlreport.dll';

/// <summary>
///   JSON 문자열로 리포트 생성
/// </summary>
/// <param name="ATemplatePath">
///   템플릿 .xlsx 경로
/// </param>
/// <param name="AJsonData">
///   JSON 문자열
/// </param>
/// <param name="AOutputPath">
///   출력 .xlsx 경로
/// </param>
/// <returns>
///   0=성공, 음수=에러코드
/// </returns>
function SCXR_Generate(ATemplatePath, AJsonData, AOutputPath: PWideChar): Integer; stdcall; external SCXLReportDll delayed;

/// <summary>
///   JSON 파일로 리포트 생성
/// </summary>
/// <param name="ATemplatePath">
///   템플릿 .xlsx 경로
/// </param>
/// <param name="AJsonFilePath">
///   JSON 파일 경로
/// </param>
/// <param name="AOutputPath">
///   출력 .xlsx 경로
/// </param>
/// <returns>
///   0=성공, 음수=에러코드
/// </returns>
function SCXR_GenerateFromFile(ATemplatePath, AJsonFilePath, AOutputPath: PWideChar): Integer; stdcall; external SCXLReportDll delayed;

/// <summary>
///   마지막 에러 메시지
/// </summary>
function SCXR_LastError: PWideChar; stdcall; external SCXLReportDll delayed;

/// <summary>
///   템플릿 스캔 — 필드명/밴드명 JSON 반환
/// </summary>
/// <param name="ATemplatePath">
///   템플릿 .xlsx 경로
/// </param>
/// <returns>
///   JSON 문자열: {"fields":[...],"bands":{"name":[...],...}}
/// </returns>
function SCXR_ScanTemplate(ATemplatePath: PWideChar): PWideChar; stdcall; external SCXLReportDll delayed;

/// <summary>
///   엔진 버전 문자열
/// </summary>
function SCXR_Version: PWideChar; stdcall; external SCXLReportDll delayed;

implementation

uses
  System.DllLoader;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(System.DllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
