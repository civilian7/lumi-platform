/**
 * lumipgsql.h - PostgreSQL wrapper DLL public API
 *
 * Conventions (matching lumimysql.dll / lumisqlite.dll):
 *   - Calling convention: __stdcall
 *   - Strings: const wchar_t* (UTF-16LE)
 *   - Handles: opaque void* (HPgDB, HPgStmt)
 *   - Metadata: JSON wchar_t* buffer + length
 *   - Result codes: SCPG_OK(0), SCPG_ERROR(1), SCPG_ROW(100), SCPG_DONE(101)
 */
#ifndef SC_PGSQL_H
#define SC_PGSQL_H

#ifdef __cplusplus
extern "C" {
#endif

#ifdef SC_PGSQL_EXPORTS
  #define SC_API __declspec(dllexport)
#else
  #define SC_API __declspec(dllimport)
#endif

#include <stdint.h>

/* ---- Opaque handles ---- */
typedef void* HPgDB;
typedef void* HPgStmt;

/* ---- Result codes ---- */
#define SCPG_OK         0
#define SCPG_ERROR      1
#define SCPG_BUSY       5
#define SCPG_NOMEM      7
#define SCPG_MISUSE    21
#define SCPG_ROW      100
#define SCPG_DONE     101

/* ---- Column types ---- */
#define SCPG_INTEGER    1
#define SCPG_FLOAT      2
#define SCPG_TEXT        3
#define SCPG_BLOB       4
#define SCPG_NULL       5
#define SCPG_DATE       6
#define SCPG_DATETIME   7

/* ---- Flags for SCPG_Open ---- */
#define SCPG_FLAG_SSL   0x0001

/* ---- Lifecycle ---- */

SC_API int __stdcall SCPG_Open(const wchar_t* AURI, HPgDB* AOutDB);

SC_API int __stdcall SCPG_Close(HPgDB ADB);

SC_API const wchar_t* __stdcall SCPG_GetErrorMessage(HPgDB ADB);
SC_API int __stdcall SCPG_GetErrorCode(HPgDB ADB);
SC_API int __stdcall SCPG_Ping(HPgDB ADB);
SC_API const wchar_t* __stdcall SCPG_ServerVersion(HPgDB ADB);

/* ---- Query Execution ---- */

SC_API int __stdcall SCPG_Execute(HPgDB ADB, const wchar_t* ASQL);
SC_API int64_t __stdcall SCPG_AffectedRows(HPgDB ADB);
SC_API int64_t __stdcall SCPG_LastInsertId(HPgDB ADB);

/* ---- Prepared Statement ---- */

SC_API int __stdcall SCPG_Prepare(HPgDB ADB, const wchar_t* ASQL,
    HPgStmt* AOutStmt);
SC_API int __stdcall SCPG_Step(HPgStmt AStmt);
SC_API int __stdcall SCPG_Finalize(HPgStmt AStmt);
SC_API int __stdcall SCPG_Reset(HPgStmt AStmt);

/* ---- Column Info ---- */

SC_API int __stdcall SCPG_ColumnCount(HPgStmt AStmt);
SC_API const wchar_t* __stdcall SCPG_ColumnName(HPgStmt AStmt, int ACol);
SC_API int __stdcall SCPG_ColumnType(HPgStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCPG_ColumnDeclType(HPgStmt AStmt, int ACol);
SC_API int64_t __stdcall SCPG_ColumnInt64(HPgStmt AStmt, int ACol);
SC_API double __stdcall SCPG_ColumnDouble(HPgStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCPG_ColumnText(HPgStmt AStmt, int ACol);
SC_API const void* __stdcall SCPG_ColumnBlob(HPgStmt AStmt, int ACol);
SC_API int __stdcall SCPG_ColumnBytes(HPgStmt AStmt, int ACol);
SC_API int __stdcall SCPG_ColumnIsNull(HPgStmt AStmt, int ACol);

/* ---- Parameter Binding ---- */

SC_API int __stdcall SCPG_BindParamCount(HPgStmt AStmt);
SC_API int __stdcall SCPG_BindInt64(HPgStmt AStmt, int AIdx, int64_t AValue);
SC_API int __stdcall SCPG_BindDouble(HPgStmt AStmt, int AIdx, double AValue);
SC_API int __stdcall SCPG_BindText(HPgStmt AStmt, int AIdx, const wchar_t* AValue);
SC_API int __stdcall SCPG_BindBlob(HPgStmt AStmt, int AIdx,
    const void* AData, int ASize);
SC_API int __stdcall SCPG_BindNull(HPgStmt AStmt, int AIdx);

/* ---- Transaction ---- */

SC_API int __stdcall SCPG_Begin(HPgDB ADB);
SC_API int __stdcall SCPG_Commit(HPgDB ADB);
SC_API int __stdcall SCPG_Rollback(HPgDB ADB);
SC_API int __stdcall SCPG_IsAutoCommit(HPgDB ADB);

/* ---- Interrupt ---- */

SC_API int __stdcall SCPG_Cancel(HPgDB ADB);

/* ---- Server-side notices (NOTICE / WARNING / RAISE NOTICE 등)
 *
 * libpq 가 NoticeReceiver 콜백으로 비동기 전달. DLL 은 ring buffer 에 누적,
 * 호출자(Delphi 측)가 Drain 폴링으로 가져감. UI 가 메시지 패널에 표시.
 * 메인/워커 connection 모두 수집. */

#define SCPG_NOTICE_BUF_SIZE 64  /* 보관 메시지 최대 갯수 (오래된 것부터 폐기) */

/* 한 번에 모든 누적 NOTICE 를 가져오고 버퍼를 비움.
 * 출력은 lines 단위 — 각 라인 사이 '\n' 구분자.
 * 형식: "<severity>\t<sqlstate>\t<message>" */
SC_API int __stdcall SCPG_DrainNotices(HPgDB ADB, wchar_t* ABuf, int ABufLen);

/* 누적된 NOTICE 갯수만 조회 (Drain 없이) */
SC_API int __stdcall SCPG_GetNoticeCount(HPgDB ADB);

/* ---- Bulk COPY FROM STDIN ----
 *
 * 사용 시퀀스:
 *   1) SCPG_CopyBegin(db, "COPY tablename (col1,col2) FROM STDIN WITH (FORMAT csv)")
 *   2) 데이터 chunk 마다 SCPG_CopyData(db, buf, len)
 *   3) SCPG_CopyEnd(db, errMsgOpt)
 *
 * Multi-VALUES INSERT 보다 10~50배 빠름 — 대용량 import 핵심. */
SC_API int __stdcall SCPG_CopyBegin(HPgDB ADB, const wchar_t* ASQL);
SC_API int __stdcall SCPG_CopyData(HPgDB ADB, const char* AData, int ALen);
SC_API int __stdcall SCPG_CopyEnd(HPgDB ADB, const wchar_t* AErrorMsg);

/* ---- Metadata (JSON) ---- */

SC_API int __stdcall SCPG_GetTables(HPgDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCPG_GetColumns(HPgDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCPG_GetIndexes(HPgDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCPG_GetForeignKeys(HPgDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCPG_GetTriggers(HPgDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCPG_GetDBInfo(HPgDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCPG_GetTableSQL(HPgDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);
SC_API int __stdcall SCPG_GetTableInfo(HPgDB ADB, const wchar_t* ATable,
    wchar_t* ABuf, int ABufLen);

#ifdef __cplusplus
}
#endif

#endif /* SC_PGSQL_H */
