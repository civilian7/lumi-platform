/**
 * lumiodbc.h - ODBC wrapper DLL public API
 *
 * Conventions (matching lumimysql.dll / lumipgsql.dll):
 *   - Calling convention: __stdcall
 *   - Strings: const wchar_t* (UTF-16LE)
 *   - Handles: opaque void* (HOdbcDB, HOdbcStmt)
 *   - Metadata: JSON wchar_t* buffer + length
 *   - Result codes: SCODBC_OK(0), SCODBC_ERROR(1), SCODBC_ROW(100), SCODBC_DONE(101)
 */
#ifndef SC_ODBC_H
#define SC_ODBC_H

#ifdef __cplusplus
extern "C" {
#endif

#ifdef SC_ODBC_EXPORTS
  #define SC_API __declspec(dllexport)
#else
  #define SC_API __declspec(dllimport)
#endif

#include <stdint.h>

/* ---- Opaque handles ---- */
typedef void* HOdbcDB;
typedef void* HOdbcStmt;

/* ---- Result codes ---- */
#define SCODBC_OK         0
#define SCODBC_ERROR      1
#define SCODBC_BUSY       5
#define SCODBC_NOMEM      7
#define SCODBC_MISUSE    21
#define SCODBC_ROW      100
#define SCODBC_DONE     101

/* ---- Column types ---- */
#define SCODBC_INTEGER    1
#define SCODBC_FLOAT      2
#define SCODBC_TEXT       3
#define SCODBC_BLOB       4
#define SCODBC_NULL       5
#define SCODBC_DATE       6
#define SCODBC_DATETIME   7

/* ---- Lifecycle ---- */

SC_API int __stdcall SCODBC_Open(const wchar_t* AURI, HOdbcDB* AOutDB);

SC_API int __stdcall SCODBC_Close(HOdbcDB ADB);

SC_API const wchar_t* __stdcall SCODBC_GetErrorMessage(HOdbcDB ADB);
SC_API int __stdcall SCODBC_GetErrorCode(HOdbcDB ADB);
/* 마지막 에러의 SQLSTATE (5자 ASCII, 예: "23000"). 진단 없으면 빈 문자열. */
SC_API const wchar_t* __stdcall SCODBC_GetSqlState(HOdbcDB ADB);
SC_API int __stdcall SCODBC_Ping(HOdbcDB ADB);
SC_API const wchar_t* __stdcall SCODBC_ServerVersion(HOdbcDB ADB);

/* ---- Query Execution ---- */

SC_API int __stdcall SCODBC_Execute(HOdbcDB ADB, const wchar_t* ASQL);
SC_API int64_t __stdcall SCODBC_AffectedRows(HOdbcDB ADB);
SC_API int64_t __stdcall SCODBC_LastInsertId(HOdbcDB ADB);

/* ---- Prepared Statement ---- */

SC_API int __stdcall SCODBC_Prepare(HOdbcDB ADB, const wchar_t* ASQL,
    HOdbcStmt* AOutStmt);
SC_API int __stdcall SCODBC_Step(HOdbcStmt AStmt);
SC_API int __stdcall SCODBC_Finalize(HOdbcStmt AStmt);
SC_API int __stdcall SCODBC_Reset(HOdbcStmt AStmt);

/* ---- Column Info ---- */

SC_API int __stdcall SCODBC_ColumnCount(HOdbcStmt AStmt);
SC_API const wchar_t* __stdcall SCODBC_ColumnName(HOdbcStmt AStmt, int ACol);
SC_API int __stdcall SCODBC_ColumnType(HOdbcStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCODBC_ColumnDeclType(HOdbcStmt AStmt, int ACol);
SC_API int64_t __stdcall SCODBC_ColumnInt64(HOdbcStmt AStmt, int ACol);
SC_API double __stdcall SCODBC_ColumnDouble(HOdbcStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCODBC_ColumnText(HOdbcStmt AStmt, int ACol);
SC_API const void* __stdcall SCODBC_ColumnBlob(HOdbcStmt AStmt, int ACol);
SC_API int __stdcall SCODBC_ColumnBytes(HOdbcStmt AStmt, int ACol);
SC_API int __stdcall SCODBC_ColumnIsNull(HOdbcStmt AStmt, int ACol);

/* ---- Parameter Binding ---- */

SC_API int __stdcall SCODBC_BindParamCount(HOdbcStmt AStmt);
SC_API int __stdcall SCODBC_BindInt64(HOdbcStmt AStmt, int AIdx, int64_t AValue);
SC_API int __stdcall SCODBC_BindDouble(HOdbcStmt AStmt, int AIdx, double AValue);
SC_API int __stdcall SCODBC_BindText(HOdbcStmt AStmt, int AIdx, const wchar_t* AValue);
SC_API int __stdcall SCODBC_BindBlob(HOdbcStmt AStmt, int AIdx,
    const void* AData, int ASize);
SC_API int __stdcall SCODBC_BindNull(HOdbcStmt AStmt, int AIdx);

/* ---- Transaction ---- */

SC_API int __stdcall SCODBC_Begin(HOdbcDB ADB);
SC_API int __stdcall SCODBC_Commit(HOdbcDB ADB);
SC_API int __stdcall SCODBC_Rollback(HOdbcDB ADB);
SC_API int __stdcall SCODBC_IsAutoCommit(HOdbcDB ADB);

/* ---- Cancel ---- */

SC_API int __stdcall SCODBC_Cancel(HOdbcDB ADB);

/* ---- Server-side info messages (PRINT / RAISERROR severity ≤ 10) ----
 *
 * Statement 실행 후 SQLGetDiagRec 로 SQLSTATE class '01' (warning) 항목들을 추출하여
 * 내부 ring buffer (64) 에 누적. 호출자가 SCODBC_DrainInfoMessages 로 수거.
 *
 * 한 라인 형식: "<sqlstate>\t<native_code>\t<message>".
 * 모든 라인은 '\n' 으로 join. ABuf 가 nil 또는 부족하면 필요 길이 반환 (재호출). */

#define SCODBC_INFO_BUF_SIZE 64

SC_API int __stdcall SCODBC_GetInfoMessageCount(HOdbcDB ADB);
SC_API int __stdcall SCODBC_DrainInfoMessages(HOdbcDB ADB, wchar_t* ABuf, int ABufLen);

/* ---- Metadata (JSON) ---- */

SC_API int __stdcall SCODBC_GetTables(HOdbcDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCODBC_GetColumns(HOdbcDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCODBC_GetIndexes(HOdbcDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCODBC_GetForeignKeys(HOdbcDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCODBC_GetTriggers(HOdbcDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCODBC_GetDBInfo(HOdbcDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCODBC_GetTableSQL(HOdbcDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCODBC_GetTableInfo(HOdbcDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);

#ifdef __cplusplus
}
#endif

#endif /* SC_ODBC_H */
