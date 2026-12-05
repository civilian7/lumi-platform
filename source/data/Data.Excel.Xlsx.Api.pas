/// <summary>
///   sc_xlsx.dll Delphi import unit. OpenXLSX 기반 XLSX 엔진.
/// </summary>
/// <remarks>
///   Opaque handle + stdcall + PWideChar. 셀 좌표는 1-based (Excel 관행).
///   Phase 1: 읽기 전용. 향후 쓰기 / 병합셀 / 스타일 추가 예정.
/// </remarks>
unit Data.Excel.Xlsx.Api;

{$WARN SYMBOL_PLATFORM OFF}

interface

type
  /// <summary>
  ///   불투명 워크북 핸들 (소유)
  /// </summary>
  HXlsxBook = type Pointer;
  /// <summary>
  ///   불투명 시트 핸들 (워크북 보조)
  /// </summary>
  HXlsxSheet = type Pointer;

const
  XlsxDll = 'sc_xlsx.dll';

  { 결과 코드 }
  SCXLSX_OK               =  0;
  SCXLSX_ERROR            = -1;
  SCXLSX_FILE_ERROR       = -2;
  SCXLSX_PARSE_ERROR      = -3;
  SCXLSX_INVALID_HANDLE   = -4;
  SCXLSX_OUT_OF_RANGE     = -5;
  SCXLSX_BUFFER_TOO_SMALL = -6;
  SCXLSX_NOT_SUPPORTED    = -7;

  { 셀 종류 }
  SCXLSX_CELL_EMPTY    = 0;
  SCXLSX_CELL_BOOLEAN  = 1;
  SCXLSX_CELL_INTEGER  = 2;
  SCXLSX_CELL_FLOAT    = 3;
  SCXLSX_CELL_STRING   = 4;
  SCXLSX_CELL_DATE     = 5;
  SCXLSX_CELL_FORMULA  = 6;
  SCXLSX_CELL_ERROR    = 7;

{ ================================================================
   Lifecycle
  ================================================================ }

/// <summary>
///   XLSX 파일 열기 (read-only). 성공 시 핸들, 실패 시 nil.
/// </summary>
function SCXLSX_Open(AFilePath: PWideChar): HXlsxBook; stdcall; external XlsxDll delayed;

/// <summary>
///   워크북 닫기 + 시트 핸들 자동 무효화 + 메모리 해제.
/// </summary>
procedure SCXLSX_Close(ABook: HXlsxBook); stdcall; external XlsxDll delayed;

/// <summary>
///   마지막 에러 메시지 조회.
/// </summary>
function SCXLSX_GetLastError(ABook: HXlsxBook; ABuf: PWideChar; ABufLen: Integer): Integer; stdcall; external XlsxDll delayed;

/// <summary>
///   DLL 버전 (major*1000000 + minor*1000 + patch).
/// </summary>
function SCXLSX_Version: Integer; stdcall; external XlsxDll delayed;

{ ================================================================
   Workbook
  ================================================================ }

/// <summary>워크북에 포함된 시트 수 반환. 실패 시 음수 오류 코드.</summary>
function SCXLSX_GetSheetCount(ABook: HXlsxBook): Integer; stdcall; external XlsxDll delayed;
/// <summary>0부터 시작하는 시트 인덱스로 이름을 조회해 버퍼에 복사.</summary>
/// <param name="ABufLen">종료 널 문자를 포함한 버퍼 용량(UTF-16 코드 단위).</param>
/// <returns>성공 시 SCXLSX_OK, 버퍼 부족 시 SCXLSX_BUFFER_TOO_SMALL.</returns>
function SCXLSX_GetSheetName(ABook: HXlsxBook; AIndex: Integer; ABuf: PWideChar; ABufLen: Integer): Integer; stdcall; external XlsxDll delayed;
/// <summary>0부터 시작하는 시트 인덱스로 워크시트 열기. 성공 시 핸들, 실패 시 nil.</summary>
function SCXLSX_OpenSheet(ABook: HXlsxBook; AIndex: Integer): HXlsxSheet; stdcall; external XlsxDll delayed;
/// <summary>이름으로 워크시트 열기. 성공 시 핸들, 실패 시 nil.</summary>
function SCXLSX_OpenSheetByName(ABook: HXlsxBook; AName: PWideChar): HXlsxSheet; stdcall; external XlsxDll delayed;
/// <summary>시트 핸들 해제. 워크북을 닫을 때도 자동 해제.</summary>
procedure SCXLSX_CloseSheet(ASheet: HXlsxSheet); stdcall; external XlsxDll delayed;

{ ================================================================
   Sheet info
  ================================================================ }

/// <summary>시트에서 사용된 마지막 행과 열 번호를 1부터 시작하는 좌표로 조회.</summary>
function SCXLSX_GetSheetDimension(ASheet: HXlsxSheet; out ARowCount, AColCount: Integer): Integer; stdcall; external XlsxDll delayed;
/// <summary>유효한 시트 핸들이면 0, 잘못된 핸들이면 SCXLSX_INVALID_HANDLE 반환.</summary>
/// <remarks>주의: 병합 범위 집계를 지원하지 않아 병합된 셀이 있어도 0 반환.</remarks>
function SCXLSX_GetMergedCellCount(ASheet: HXlsxSheet): Integer; stdcall; external XlsxDll delayed;
/// <summary>병합 범위 좌표 조회 미지원. 출력값을 채우지 않고 SCXLSX_NOT_SUPPORTED 반환.</summary>
function SCXLSX_GetMergedCell(ASheet: HXlsxSheet; AIndex: Integer; out AStartRow, AStartCol, AEndRow, AEndCol: Integer): Integer; stdcall; external XlsxDll delayed;

{ ================================================================
   Cell access — 1-based row/col
  ================================================================ }

/// <summary>셀에 저장된 값의 종류를 SCXLSX_CELL_* 코드로 반환. 날짜 서식이 걸린 숫자 셀은 SCXLSX_CELL_DATE, 수식은 별도 분류하지 않음.</summary>
/// <remarks>주의: 셀 조회 중 예외가 발생하면 빈 셀과 같은 SCXLSX_CELL_EMPTY 반환.</remarks>
function SCXLSX_GetCellType(ASheet: HXlsxSheet; ARow, ACol: Integer): Integer; stdcall; external XlsxDll delayed;
/// <summary>셀 값을 문자열로 변환해 버퍼에 복사. 빈 셀은 빈 문자열, 오류 셀은 #ERROR!로 변환.</summary>
/// <param name="ABufLen">종료 널 문자를 포함한 버퍼 용량(UTF-16 코드 단위).</param>
/// <returns>성공 시 SCXLSX_OK, 버퍼 부족 시 SCXLSX_BUFFER_TOO_SMALL.</returns>
function SCXLSX_GetCellAsString(ASheet: HXlsxSheet; ARow, ACol: Integer; ABuf: PWideChar; ABufLen: Integer): Integer; stdcall; external XlsxDll delayed;
/// <summary>정수는 그대로, 실수는 소수부를 버려 반환. 문자열은 앞부분의 정수를 읽어 반환.</summary>
/// <remarks>주의: 빈 셀, 변환 불가, 읽기 실패도 정수 값 0과 같은 결과.</remarks>
function SCXLSX_GetCellAsInt(ASheet: HXlsxSheet; ARow, ACol: Integer): Int64; stdcall; external XlsxDll delayed;
/// <summary>정수와 실수는 Double로 반환. 문자열은 앞부분의 실수를 읽어 반환.</summary>
/// <remarks>주의: 빈 셀, 변환 불가, 읽기 실패도 실수 값 0.0과 같은 결과.</remarks>
function SCXLSX_GetCellAsFloat(ASheet: HXlsxSheet; ARow, ACol: Integer): Double; stdcall; external XlsxDll delayed;
/// <summary>셀 값을 실수로 읽어 날짜 직렬 번호로 반환. 읽거나 변환할 수 없으면 0.0 반환.</summary>
/// <remarks>주의: 날짜 서식 검사나 날짜 기준에 따른 직렬 번호 보정 없이 실수 변환 결과를 그대로 반환.</remarks>
function SCXLSX_GetCellAsDate(ASheet: HXlsxSheet; ARow, ACol: Integer): Double; stdcall; external XlsxDll delayed;
/// <summary>셀 값이 비어 있으면 1, 값이 있으면 0 반환.</summary>
/// <remarks>주의: 잘못된 시트 핸들이거나 셀 조회 중 예외가 발생해도 1 반환.</remarks>
function SCXLSX_IsCellEmpty(ASheet: HXlsxSheet; ARow, ACol: Integer): Integer; stdcall; external XlsxDll delayed;

{ ================================================================
   Write API — 새 워크북 생성 + 저장
  ================================================================ }

/// <summary>
///   새 워크북 생성 (빈 Sheet1 자동). Save 호출 전에는 메모리만.
/// </summary>
function SCXLSX_Create(AFilePath: PWideChar): HXlsxBook; stdcall; external XlsxDll delayed;
/// <summary>워크북의 변경 내용을 연결된 XLSX 파일에 저장. 성공 시 SCXLSX_OK.</summary>
function SCXLSX_Save(ABook: HXlsxBook): Integer; stdcall; external XlsxDll delayed;
/// <summary>지정한 이름의 빈 워크시트를 워크북에 추가. 성공 시 SCXLSX_OK.</summary>
function SCXLSX_AddSheet(ABook: HXlsxBook; AName: PWideChar): Integer; stdcall; external XlsxDll delayed;
/// <summary>워크북에서 지정한 이름의 시트 삭제. 성공 시 SCXLSX_OK.</summary>
function SCXLSX_DeleteSheet(ABook: HXlsxBook; AName: PWideChar): Integer; stdcall; external XlsxDll delayed;
/// <summary>기존 이름으로 워크시트를 찾아 새 이름으로 변경. 성공 시 SCXLSX_OK.</summary>
function SCXLSX_RenameSheet(ABook: HXlsxBook; AOldName, ANewName: PWideChar): Integer; stdcall; external XlsxDll delayed;
/// <summary>지정한 셀에 문자열 기록. nil은 빈 문자열로 기록.</summary>
function SCXLSX_SetCellString(ASheet: HXlsxSheet; ARow, ACol: Integer; AValue: PWideChar): Integer; stdcall; external XlsxDll delayed;
/// <summary>지정한 셀에 부호 있는 64비트 정수 기록.</summary>
function SCXLSX_SetCellInt(ASheet: HXlsxSheet; ARow, ACol: Integer; AValue: Int64): Integer; stdcall; external XlsxDll delayed;
/// <summary>지정한 셀에 배정밀도 실수 기록.</summary>
function SCXLSX_SetCellFloat(ASheet: HXlsxSheet; ARow, ACol: Integer; AValue: Double): Integer; stdcall; external XlsxDll delayed;
/// <summary>지정한 셀에 논리값 기록. 0은 False, 그 외 값은 True.</summary>
function SCXLSX_SetCellBool(ASheet: HXlsxSheet; ARow, ACol: Integer; AValue: Integer): Integer; stdcall; external XlsxDll delayed;
/// <summary>날짜 직렬 번호를 지정한 셀에 실수 값으로 기록.</summary>
/// <remarks>주의: 날짜 표시 형식을 적용하지 않아 Excel에서 숫자로 표시될 수 있음.</remarks>
function SCXLSX_SetCellDate(ASheet: HXlsxSheet; ARow, ACol: Integer; AValue: Double): Integer; stdcall; external XlsxDll delayed;

implementation

uses
  System.DllLoader;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(System.DllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
