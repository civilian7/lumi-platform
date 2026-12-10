/**
 * lumioracle.h - Oracle OCI wrapper DLL public API
 *
 * Conventions (matching lumimysql.dll / lumisqlite.dll):
 *   - Calling convention: __stdcall
 *   - Strings: const wchar_t* (UTF-16LE)
 *   - Handles: opaque void* (HOracleDB, HOracleStmt)
 *   - Metadata: JSON wchar_t* buffer + length
 *   - Result codes: SCORA_OK(0), SCORA_ERROR(1), SCORA_ROW(100), SCORA_DONE(101)
 *
 * OCI specifics:
 *   - OCIEnvNlsCreate with OCI_UTF16ID for native UTF-16 mode
 *   - All string parameters as wchar_t* (no UTF-8 conversion needed)
 *   - LOB support via OCILobLocator + OCILobRead2
 *   - DBMS_OUTPUT capture via ENABLE + GET_LINES
 */
#ifndef SC_ORACLE_H
#define SC_ORACLE_H

#ifdef __cplusplus
extern "C" {
#endif

#ifdef SC_ORACLE_EXPORTS
  #define SC_API __declspec(dllexport)
#else
  #define SC_API __declspec(dllimport)
#endif

#include <stdint.h>

/* ---- Opaque handles ---- */
typedef void* HOracleDB;
typedef void* HOracleStmt;

/* ---- Result codes ---- */
#define SCORA_OK         0
#define SCORA_ERROR      1
#define SCORA_BUSY       5
#define SCORA_NOMEM      7
#define SCORA_MISUSE    21
#define SCORA_ROW      100
#define SCORA_DONE     101

/* ---- Column types ---- */
#define SCORA_INTEGER    1
#define SCORA_FLOAT      2
#define SCORA_TEXT        3
#define SCORA_BLOB       4
#define SCORA_NULL       5
#define SCORA_DATE       6
#define SCORA_DATETIME   7
#define SCORA_CLOB       8
#define SCORA_NCLOB      9

/* ---- Flags for SCORA_Open ---- */
#define SCORA_FLAG_SYSDBA  0x0001

/* ---- Lifecycle ---- */

SC_API int __stdcall SCORA_Open(const wchar_t* AURI, HOracleDB* AOutDB);
SC_API int __stdcall SCORA_Close(HOracleDB ADB);

SC_API const wchar_t* __stdcall SCORA_GetErrorMessage(HOracleDB ADB);
SC_API int __stdcall SCORA_GetErrorCode(HOracleDB ADB);
SC_API int __stdcall SCORA_Ping(HOracleDB ADB);
SC_API const wchar_t* __stdcall SCORA_ServerVersion(HOracleDB ADB);

/* ---- Query Execution ---- */

SC_API int __stdcall SCORA_Execute(HOracleDB ADB, const wchar_t* ASQL);
SC_API int64_t __stdcall SCORA_AffectedRows(HOracleDB ADB);

/* ---- Prepared Statement ---- */

SC_API int __stdcall SCORA_Prepare(HOracleDB ADB, const wchar_t* ASQL,
    HOracleStmt* AOutStmt);
SC_API int __stdcall SCORA_Step(HOracleStmt AStmt);
SC_API int __stdcall SCORA_Finalize(HOracleStmt AStmt);
SC_API int __stdcall SCORA_Reset(HOracleStmt AStmt);

/* ---- Column Info ---- */

SC_API int __stdcall SCORA_ColumnCount(HOracleStmt AStmt);
SC_API const wchar_t* __stdcall SCORA_ColumnName(HOracleStmt AStmt, int ACol);
SC_API int __stdcall SCORA_ColumnType(HOracleStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCORA_ColumnDeclType(HOracleStmt AStmt, int ACol);
SC_API int64_t __stdcall SCORA_ColumnInt64(HOracleStmt AStmt, int ACol);
SC_API double __stdcall SCORA_ColumnDouble(HOracleStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCORA_ColumnText(HOracleStmt AStmt, int ACol);
SC_API const void* __stdcall SCORA_ColumnBlob(HOracleStmt AStmt, int ACol);
SC_API int __stdcall SCORA_ColumnBytes(HOracleStmt AStmt, int ACol);
SC_API int __stdcall SCORA_ColumnIsNull(HOracleStmt AStmt, int ACol);

/* ---- Parameter Binding ---- */

SC_API int __stdcall SCORA_BindParamCount(HOracleStmt AStmt);
SC_API int __stdcall SCORA_BindInt64(HOracleStmt AStmt, int AIdx, int64_t AValue);
SC_API int __stdcall SCORA_BindDouble(HOracleStmt AStmt, int AIdx, double AValue);
SC_API int __stdcall SCORA_BindText(HOracleStmt AStmt, int AIdx, const wchar_t* AValue);
SC_API int __stdcall SCORA_BindBlob(HOracleStmt AStmt, int AIdx,
    const void* AData, int ASize);
SC_API int __stdcall SCORA_BindNull(HOracleStmt AStmt, int AIdx);

/* ---- OUT Parameter Binding (RETURNING / PL-SQL OUT) ---- */

SC_API int __stdcall SCORA_BindOutInt64(HOracleStmt AStmt, int AIdx);
SC_API int __stdcall SCORA_BindOutDouble(HOracleStmt AStmt, int AIdx);
SC_API int __stdcall SCORA_BindOutText(HOracleStmt AStmt, int AIdx, int ABufChars);
SC_API int __stdcall SCORA_GetOutIsNull(HOracleStmt AStmt, int AIdx);
SC_API int64_t __stdcall SCORA_GetOutInt64(HOracleStmt AStmt, int AIdx);
SC_API double __stdcall SCORA_GetOutDouble(HOracleStmt AStmt, int AIdx);
SC_API const wchar_t* __stdcall SCORA_GetOutText(HOracleStmt AStmt, int AIdx);

/* ---- Transaction ---- */

SC_API int __stdcall SCORA_Begin(HOracleDB ADB);
SC_API int __stdcall SCORA_Commit(HOracleDB ADB);
SC_API int __stdcall SCORA_Rollback(HOracleDB ADB);
SC_API int __stdcall SCORA_IsAutoCommit(HOracleDB ADB);

/* ---- Interrupt ---- */

SC_API int __stdcall SCORA_Cancel(HOracleDB ADB);

/* ---- LOB / PL-SQL / DBMS_OUTPUT ---- */

SC_API int __stdcall SCORA_ReadLob(HOracleStmt AStmt, int ACol,
    void* ABuf, int ABufSize, int* AOutLen);
SC_API int __stdcall SCORA_ExecuteBlock(HOracleDB ADB, const wchar_t* ASQL);
SC_API int __stdcall SCORA_ReadDbmsOutput(HOracleDB ADB,
    wchar_t* ABuf, int ABufLen);

/* ---- Metadata (JSON) ---- */

SC_API int __stdcall SCORA_GetTables(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetViews(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetColumns(HOracleDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetIndexes(HOracleDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetForeignKeys(HOracleDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetTriggers(HOracleDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetSequences(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetProcedures(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetFunctions(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetPackages(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetMaterializedViews(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetDBLinks(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetDBInfo(HOracleDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetTableSQL(HOracleDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCORA_GetTableInfo(HOracleDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);

#ifdef __cplusplus
}
#endif

#endif /* SC_ORACLE_H */
