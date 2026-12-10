/**
 * lumimysql.h - MySQL/MariaDB wrapper DLL public API
 *
 * Conventions (matching lumisqlite.dll):
 *   - Calling convention: __stdcall
 *   - Strings: const wchar_t* (UTF-16LE)
 *   - Handles: opaque void* (HMySQLDB, HMySQLStmt)
 *   - Metadata: JSON wchar_t* buffer + length
 *   - Result codes: SCMY_OK(0), SCMY_ERROR(1), SCMY_ROW(100), SCMY_DONE(101)
 */
#ifndef SC_MYSQL_H
#define SC_MYSQL_H

#ifdef __cplusplus
extern "C" {
#endif

#ifdef SC_MYSQL_EXPORTS
  #define SC_API __declspec(dllexport)
#else
  #define SC_API __declspec(dllimport)
#endif

#include <stdint.h>

/* ---- Opaque handles ---- */
typedef void* HMySQLDB;
typedef void* HMySQLStmt;

/* ---- Result codes ---- */
#define SCMY_OK         0
#define SCMY_ERROR      1
#define SCMY_BUSY       5
#define SCMY_NOMEM      7
#define SCMY_MISUSE    21
#define SCMY_ROW      100
#define SCMY_DONE     101

/* ---- Column types ---- */
#define SCMY_INTEGER    1
#define SCMY_FLOAT      2
#define SCMY_TEXT        3
#define SCMY_BLOB       4
#define SCMY_NULL       5
#define SCMY_DATE       6
#define SCMY_DATETIME   7

/* ---- Flags for SCMY_Open ---- */
#define SCMY_FLAG_SSL   0x0001

/* ---- Lifecycle ---- */

SC_API int __stdcall SCMY_Open(const wchar_t* AURI, HMySQLDB* AOutDB);

SC_API int __stdcall SCMY_Close(HMySQLDB ADB);

SC_API const wchar_t* __stdcall SCMY_GetErrorMessage(HMySQLDB ADB);
SC_API int __stdcall SCMY_GetErrorCode(HMySQLDB ADB);
SC_API int __stdcall SCMY_Ping(HMySQLDB ADB);
SC_API const wchar_t* __stdcall SCMY_ServerVersion(HMySQLDB ADB);

/* ---- Query Execution ---- */

SC_API int __stdcall SCMY_Execute(HMySQLDB ADB, const wchar_t* ASQL);
SC_API int64_t __stdcall SCMY_AffectedRows(HMySQLDB ADB);
SC_API int64_t __stdcall SCMY_LastInsertId(HMySQLDB ADB);

/* ---- Prepared Statement ---- */

SC_API int __stdcall SCMY_Prepare(HMySQLDB ADB, const wchar_t* ASQL,
    HMySQLStmt* AOutStmt);
SC_API int __stdcall SCMY_Step(HMySQLStmt AStmt);
SC_API int __stdcall SCMY_Finalize(HMySQLStmt AStmt);
SC_API int __stdcall SCMY_Reset(HMySQLStmt AStmt);

/* ---- Column Info ---- */

SC_API int __stdcall SCMY_ColumnCount(HMySQLStmt AStmt);
SC_API const wchar_t* __stdcall SCMY_ColumnName(HMySQLStmt AStmt, int ACol);
SC_API int __stdcall SCMY_ColumnType(HMySQLStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCMY_ColumnDeclType(HMySQLStmt AStmt, int ACol);
SC_API int64_t __stdcall SCMY_ColumnInt64(HMySQLStmt AStmt, int ACol);
SC_API double __stdcall SCMY_ColumnDouble(HMySQLStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCMY_ColumnText(HMySQLStmt AStmt, int ACol);
SC_API const void* __stdcall SCMY_ColumnBlob(HMySQLStmt AStmt, int ACol);
SC_API int __stdcall SCMY_ColumnBytes(HMySQLStmt AStmt, int ACol);
SC_API int __stdcall SCMY_ColumnIsNull(HMySQLStmt AStmt, int ACol);

/* ---- Parameter Binding ---- */

SC_API int __stdcall SCMY_BindParamCount(HMySQLStmt AStmt);
SC_API int __stdcall SCMY_BindInt64(HMySQLStmt AStmt, int AIdx, int64_t AValue);
SC_API int __stdcall SCMY_BindDouble(HMySQLStmt AStmt, int AIdx, double AValue);
SC_API int __stdcall SCMY_BindText(HMySQLStmt AStmt, int AIdx, const wchar_t* AValue);
SC_API int __stdcall SCMY_BindBlob(HMySQLStmt AStmt, int AIdx,
    const void* AData, int ASize);
SC_API int __stdcall SCMY_BindNull(HMySQLStmt AStmt, int AIdx);

/* ---- Transaction ---- */

SC_API int __stdcall SCMY_Begin(HMySQLDB ADB);
SC_API int __stdcall SCMY_Commit(HMySQLDB ADB);
SC_API int __stdcall SCMY_Rollback(HMySQLDB ADB);
SC_API int __stdcall SCMY_IsAutoCommit(HMySQLDB ADB);

/* ---- Interrupt ---- */

SC_API int __stdcall SCMY_Kill(HMySQLDB ADB);

/* ---- Metadata (JSON) ---- */

SC_API int __stdcall SCMY_GetTables(HMySQLDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCMY_GetColumns(HMySQLDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCMY_GetIndexes(HMySQLDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCMY_GetForeignKeys(HMySQLDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCMY_GetTriggers(HMySQLDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCMY_GetDBInfo(HMySQLDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCMY_GetTableSQL(HMySQLDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCMY_GetTableInfo(HMySQLDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);

#ifdef __cplusplus
}
#endif

#endif /* SC_MYSQL_H */
