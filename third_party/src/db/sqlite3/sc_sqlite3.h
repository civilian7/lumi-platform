/**
 * sc_sqlite3.dll — SQLite3 engine wrapper for DataChat
 *
 * Opaque handle + stdcall + PWideChar pattern (same as sc_editor.dll)
 * SQLite3 amalgamation is statically linked — no separate sqlite3.dll needed.
 */

#ifndef SC_SQLITE3_H
#define SC_SQLITE3_H

#include <stdint.h>

#ifdef SC_SQLITE3_EXPORTS
#define SC_API __declspec(dllexport)
#else
#define SC_API __declspec(dllimport)
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* ── Opaque handles ── */
typedef void* HSQLiteDB;
typedef void* HSQLiteStmt;
typedef void* HSQLiteResult;

/* ── Result codes (compatible with SQLite) ── */
#define SCSQL_OK          0
#define SCSQL_ERROR       1
#define SCSQL_BUSY        5
#define SCSQL_LOCKED      6
#define SCSQL_NOMEM       7
#define SCSQL_READONLY    8
#define SCSQL_INTERRUPT   9
#define SCSQL_IOERR      10
#define SCSQL_CORRUPT    11
#define SCSQL_NOTFOUND   12
#define SCSQL_CANTOPEN   14
#define SCSQL_CONSTRAINT 19
#define SCSQL_MISUSE     21
#define SCSQL_RANGE      25
#define SCSQL_ROW       100
#define SCSQL_DONE      101

/* ── Open flags ── */
#define SCSQL_OPEN_READONLY     0x01
#define SCSQL_OPEN_READWRITE    0x02
#define SCSQL_OPEN_CREATE       0x04
#define SCSQL_OPEN_WAL          0x08

/* 메타데이터 조회 전용 두 번째 연결을 함께 연다. 기본은 연결 한 벌이며,
   쿼리 브라우저(DataChat)처럼 UI 와 백그라운드 조회가 동시에 도는 앱만 지정한다.
   지정하지 않으면 메타 조회가 primary 연결로 폴백한다.

   주의: 이름: 두 번째 연결이 하는 일이 "메타" 다. 실제로 질의를 처리하는 쪽은 primary 이므로
     예전 이름(meta)은 주객이 뒤바뀌어 읽혔다. */
#define SCSQL_OPEN_META         0x10
/* 구 이름 — 바깥 코드가 깨지지 않도록 남긴다. 새 코드는 SCSQL_OPEN_META 를 쓴다. */
#define SCSQL_OPEN_WORKER       SCSQL_OPEN_META

/* ── Column types ── */
#define SCSQL_INTEGER    1
#define SCSQL_FLOAT      2
#define SCSQL_TEXT       3
#define SCSQL_BLOB       4
#define SCSQL_NULL       5

/* ── BLOB subtypes ── */
#define SCSQL_BLOB_BINARY   0
#define SCSQL_BLOB_PNG      1
#define SCSQL_BLOB_JPEG     2
#define SCSQL_BLOB_GIF      3
#define SCSQL_BLOB_BMP      4
#define SCSQL_BLOB_WEBP     5
#define SCSQL_BLOB_PDF      6
#define SCSQL_BLOB_ZIP      7
#define SCSQL_BLOB_SQLITE   8
#define SCSQL_BLOB_XML      9
#define SCSQL_BLOB_JSON    10
#define SCSQL_BLOB_TEXT    11

/* ── BLOB mode flags ── */
#define SCSQL_BLOB_META_ONLY    0x00
#define SCSQL_BLOB_TEXT_PREVIEW 0x01
#define SCSQL_BLOB_FULL_LOAD   0x02
#define SCSQL_BLOB_SKIP        0x04

/* ── Export flags ── */
#define SCSQL_EXPORT_HEADER  0x01
#define SCSQL_EXPORT_BOM     0x02

/* ── Opaque backup handle ── */
typedef void* HSQLiteBackup;

/* ── WAL checkpoint modes ── */
#define SCSQL_CHECKPOINT_PASSIVE  0
#define SCSQL_CHECKPOINT_FULL     1
#define SCSQL_CHECKPOINT_RESTART  2
#define SCSQL_CHECKPOINT_TRUNCATE 3

/* ── Opaque handles for functions/BLOB ── */
typedef void* HSQLiteContext;
typedef void* HSQLiteValue;
typedef void* HSQLiteBlob;

/* ── Update hook operations ── */
#define SCSQL_INSERT   18
#define SCSQL_DELETE    9
#define SCSQL_UPDATE   23

/* ── Callback types ── */
typedef int  (__stdcall* TSQLiteProgressCallback)(void* AUserData);
typedef int  (__stdcall* TSQLiteBusyCallback)(void* AUserData, int ARetryCount);
typedef int  (__stdcall* TSQLiteScriptCallback)(void* AUserData, int AStmtIndex, HSQLiteStmt AStmt, int AChanges);
typedef int  (__stdcall* TSQLiteScriptErrorCallback)(void* AUserData, int AStmtIndex, int AErrorCode, const wchar_t* AErrorMsg);
typedef int  (__stdcall* TSQLiteExportCallback)(void* AUserData, int ACurrentRow, int ATotalRows);
typedef int  (__stdcall* TSQLiteImportCallback)(void* AUserData, int ACurrentRow, int ATotalRows);

/* User-defined function callbacks */
typedef void (__stdcall* TSQLiteScalarFunc)(HSQLiteContext ACtx, int AArgCount,
                                            HSQLiteValue* AArgs, void* AUserData);
typedef void (__stdcall* TSQLiteAggStepFunc)(HSQLiteContext ACtx, int AArgCount,
                                             HSQLiteValue* AArgs, void* AUserData);
typedef void (__stdcall* TSQLiteAggFinalFunc)(HSQLiteContext ACtx, void* AUserData);

/* Hook callbacks */
typedef void (__stdcall* TSQLiteUpdateCallback)(void* AUserData, int AOperation,
                                                const wchar_t* ADatabase,
                                                const wchar_t* ATable, int64_t ARowId);
typedef int  (__stdcall* TSQLiteCommitCallback)(void* AUserData);
typedef void (__stdcall* TSQLiteRollbackCallback)(void* AUserData);

/* Collation callback */
typedef int  (__stdcall* TSQLiteCollationFunc)(void* AUserData,
                                               int ALenA, const void* AA,
                                               int ALenB, const void* AB);

/* Virtual table bridge callbacks — Delphi 측 데이터셋(TSCMemoryDataSet 등)을
 * sqlite3 가상 테이블로 노출할 때 행 데이터를 공급받기 위한 콜백.
 * ARow 는 0-based 표시행. */
typedef long long (__stdcall* TSCVTabRowCountFn)(void* ACtx);
/* ACol 셀 값을 채운다. 반환값 = 값의 타입: 0=NULL, 1=Int64(*AInt 사용),
 * 2=Double(*ADbl 사용), 3=Text(*AText 사용 — 반환된 포인터는 다음 콜백
 * 호출 전까지만 유효, 호출자가 즉시 복사해야 함). */
typedef int  (__stdcall* TSCVTabGetCellFn)(void* ACtx, long long ARow, int ACol,
                                           long long* AInt, double* ADbl,
                                           const wchar_t** AText);

/* ══════════════════════════════════════════════════════════════════
   API — Lifecycle
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_Open(const wchar_t* AFilePath, int AFlags, HSQLiteDB* AOutDB);
SC_API int  __stdcall SCSQL_Close(HSQLiteDB ADB);
SC_API const wchar_t* __stdcall SCSQL_GetErrorMessage(HSQLiteDB ADB);
SC_API int  __stdcall SCSQL_GetErrorCode(HSQLiteDB ADB);
SC_API int  __stdcall SCSQL_Version(void);
SC_API const wchar_t* __stdcall SCSQL_VersionString(void);
/* SQLite engine version (e.g. "3.53.1") — distinct from the wrapper DLL
   version above. Used by the host's dialect version policy. */
SC_API const wchar_t* __stdcall SCSQL_SQLiteVersionString(void);

/* ══════════════════════════════════════════════════════════════════
   API — Query Execution
   ══════════════════════════════════════════════════════════════════ */

/* Simple execute (DML/DDL, no result set) */
SC_API int  __stdcall SCSQL_Execute(HSQLiteDB ADB, const wchar_t* ASQL);
SC_API int  __stdcall SCSQL_Changes(HSQLiteDB ADB);
/* Rows changed by all INSERT/UPDATE/DELETE since open, triggers included.
   Compare before/after a statement to tell whether it changed anything. */
SC_API int64_t __stdcall SCSQL_TotalChanges(HSQLiteDB ADB);
SC_API int64_t __stdcall SCSQL_LastInsertRowId(HSQLiteDB ADB);

/* Prepared statement */
SC_API int  __stdcall SCSQL_Prepare(HSQLiteDB ADB, const wchar_t* ASQL,
                                     HSQLiteStmt* AOutStmt, const wchar_t** AOutTail);
/* Prepared statement on primary connection (same as Execute) */
SC_API int  __stdcall SCSQL_PreparePrimary(HSQLiteDB ADB, const wchar_t* ASQL,
                                     HSQLiteStmt* AOutStmt, const wchar_t** AOutTail);
SC_API int  __stdcall SCSQL_Step(HSQLiteStmt AStmt);
SC_API int  __stdcall SCSQL_Finalize(HSQLiteStmt AStmt);
SC_API int  __stdcall SCSQL_Reset(HSQLiteStmt AStmt);

/* Column info (after Step) */
SC_API int  __stdcall SCSQL_ColumnCount(HSQLiteStmt AStmt);
SC_API const wchar_t* __stdcall SCSQL_ColumnName(HSQLiteStmt AStmt, int ACol);
SC_API int  __stdcall SCSQL_ColumnType(HSQLiteStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCSQL_ColumnDeclType(HSQLiteStmt AStmt, int ACol);

/* Column values */
SC_API int64_t        __stdcall SCSQL_ColumnInt64(HSQLiteStmt AStmt, int ACol);
SC_API double         __stdcall SCSQL_ColumnDouble(HSQLiteStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCSQL_ColumnText(HSQLiteStmt AStmt, int ACol);
SC_API const void*    __stdcall SCSQL_ColumnBlob(HSQLiteStmt AStmt, int ACol);
SC_API int            __stdcall SCSQL_ColumnBytes(HSQLiteStmt AStmt, int ACol);

/* Column origin (SQLITE_ENABLE_COLUMN_METADATA) */
SC_API const wchar_t* __stdcall SCSQL_ColumnOriginName(HSQLiteStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCSQL_ColumnTableName(HSQLiteStmt AStmt, int ACol);
SC_API const wchar_t* __stdcall SCSQL_ColumnDatabaseName(HSQLiteStmt AStmt, int ACol);

/* ══════════════════════════════════════════════════════════════════
   API — Parameter Binding
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_BindParamCount(HSQLiteStmt AStmt);
SC_API const wchar_t* __stdcall SCSQL_BindParamName(HSQLiteStmt AStmt, int AIndex);
SC_API int  __stdcall SCSQL_BindInt64(HSQLiteStmt AStmt, int AIndex, int64_t AValue);
SC_API int  __stdcall SCSQL_BindDouble(HSQLiteStmt AStmt, int AIndex, double AValue);
SC_API int  __stdcall SCSQL_BindText(HSQLiteStmt AStmt, int AIndex, const wchar_t* AValue);
SC_API int  __stdcall SCSQL_BindBlob(HSQLiteStmt AStmt, int AIndex, const void* AData, int ASize);
SC_API int  __stdcall SCSQL_BindNull(HSQLiteStmt AStmt, int AIndex);
SC_API int  __stdcall SCSQL_ClearBindings(HSQLiteStmt AStmt);

/* ══════════════════════════════════════════════════════════════════
   API — Transaction
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_Begin(HSQLiteDB ADB);
SC_API int  __stdcall SCSQL_Commit(HSQLiteDB ADB);
SC_API int  __stdcall SCSQL_Rollback(HSQLiteDB ADB);
SC_API int  __stdcall SCSQL_IsAutoCommit(HSQLiteDB ADB);

/* ══════════════════════════════════════════════════════════════════
   API — PRAGMA
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_GetPragma(HSQLiteDB ADB, const wchar_t* AName,
                                       wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_SetPragma(HSQLiteDB ADB, const wchar_t* AName,
                                       const wchar_t* AValue);
SC_API int  __stdcall SCSQL_SetBusyTimeout(HSQLiteDB ADB, int AMs);
SC_API int  __stdcall SCSQL_SetForeignKeys(HSQLiteDB ADB, int AEnabled);
SC_API int  __stdcall SCSQL_GetJournalMode(HSQLiteDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_SetJournalMode(HSQLiteDB ADB, const wchar_t* AMode);

/* ══════════════════════════════════════════════════════════════════
   API — Metadata (schema queries, JSON output)
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_GetTables(HSQLiteDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_GetColumns(HSQLiteDB ADB, const wchar_t* ATable,
                                        wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_GetIndexes(HSQLiteDB ADB, const wchar_t* ATable,
                                        wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_GetForeignKeys(HSQLiteDB ADB, const wchar_t* ATable,
                                            wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_GetTriggers(HSQLiteDB ADB, const wchar_t* ATable,
                                         wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_GetDBInfo(HSQLiteDB ADB, wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_GetTableSQL(HSQLiteDB ADB, const wchar_t* ATable,
                                         wchar_t* ABuf, int ABufLen);
SC_API int  __stdcall SCSQL_GetTableInfo(HSQLiteDB ADB, const wchar_t* ATable,
                                          wchar_t* ABuf, int ABufLen);

/* ══════════════════════════════════════════════════════════════════
   API — Extension & Maintenance
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_LoadExtension(HSQLiteDB ADB, const wchar_t* APath,
                                           const wchar_t* AEntryPoint);
SC_API int  __stdcall SCSQL_AttachDatabase(HSQLiteDB ADB, const wchar_t* AFilePath,
                                            const wchar_t* AAlias);
SC_API int  __stdcall SCSQL_DetachDatabase(HSQLiteDB ADB, const wchar_t* AAlias);
SC_API int  __stdcall SCSQL_Vacuum(HSQLiteDB ADB);
SC_API int  __stdcall SCSQL_Analyze(HSQLiteDB ADB);
SC_API int  __stdcall SCSQL_IntegrityCheck(HSQLiteDB ADB, wchar_t* ABuf, int ABufLen);

/* ══════════════════════════════════════════════════════════════════
   API — Callback
   ══════════════════════════════════════════════════════════════════ */

SC_API void __stdcall SCSQL_SetProgressCallback(HSQLiteDB ADB, int ANOps,
                                                 TSQLiteProgressCallback ACb,
                                                 void* AUserData);
SC_API void __stdcall SCSQL_SetBusyCallback(HSQLiteDB ADB, TSQLiteBusyCallback ACb,
                                             void* AUserData);
SC_API void __stdcall SCSQL_Interrupt(HSQLiteDB ADB);

/* ══════════════════════════════════════════════════════════════════
   API — Script Execution (multi-statement)
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_ExecuteScript(HSQLiteDB ADB, const wchar_t* ASQL,
                                           TSQLiteScriptCallback AOnResult,
                                           TSQLiteScriptErrorCallback AOnError,
                                           void* AUserData);

/* ══════════════════════════════════════════════════════════════════
   API — Encryption (SQLite3 Multiple Ciphers)
   ══════════════════════════════════════════════════════════════════ */

/* Set encryption key for database. Must be called right after SCSQL_Open.
 * AKey: passphrase (UTF-16). Empty/NULL to remove encryption.
 * Returns SCSQL_OK on success. */
SC_API int  __stdcall SCSQL_Key(HSQLiteDB ADB, const wchar_t* AKey);

/* Change encryption key (re-encrypt entire database).
 * ANewKey: new passphrase. NULL/empty to decrypt (remove encryption).
 * Returns SCSQL_OK on success. */
SC_API int  __stdcall SCSQL_ReKey(HSQLiteDB ADB, const wchar_t* ANewKey);

/* Check if a database file is encrypted (without opening).
 * Returns 1 if encrypted, 0 if not, negative on error. */
SC_API int  __stdcall SCSQL_IsEncrypted(const wchar_t* AFilePath);

/* Configure cipher for the database.
 *   ACipher: cipher name (e.g. "chacha20", "aes256cbc", "aes128cbc",
 *            "sqlcipher", "rc4", "ascon128", "aegis256")
 *   AParamName: parameter name (e.g. "legacy", "kdf_iter")
 *   AValue: parameter value
 * Returns previous value or -1 on error. */
SC_API int  __stdcall SCSQL_ConfigCipher(HSQLiteDB ADB,
                                          const wchar_t* ACipher,
                                          const wchar_t* AParamName,
                                          int AValue);

/* Get number of available cipher schemes */
SC_API int  __stdcall SCSQL_CipherCount(void);

/* Get cipher name by index (0-based) */
SC_API void __stdcall SCSQL_CipherName(int AIndex, wchar_t* ABuf, int ABufLen);

/* ══════════════════════════════════════════════════════════════════
   API — Online Backup
   ══════════════════════════════════════════════════════════════════ */

/* Initialize backup from source DB to a file.
 * ADestPath: destination file path (will be created/overwritten).
 * Returns opaque backup handle, or NULL on error. */
SC_API HSQLiteBackup __stdcall SCSQL_BackupInit(HSQLiteDB ADB, const wchar_t* ADestPath);

/* Copy up to ANPages pages. -1 = copy all remaining.
 * Returns SCSQL_OK (more pages), SCSQL_DONE (complete), or error. */
SC_API int __stdcall SCSQL_BackupStep(HSQLiteBackup ABackup, int ANPages);

/* Finish and release backup resources. Returns final status. */
SC_API int __stdcall SCSQL_BackupFinish(HSQLiteBackup ABackup);

/* Number of pages remaining to be backed up. */
SC_API int __stdcall SCSQL_BackupRemaining(HSQLiteBackup ABackup);

/* Total number of pages in source database. */
SC_API int __stdcall SCSQL_BackupPageCount(HSQLiteBackup ABackup);

/* Convenience: one-shot backup to file. Blocks until complete.
 * Returns SCSQL_OK on success. */
SC_API int __stdcall SCSQL_BackupToFile(HSQLiteDB ADB, const wchar_t* ADestPath);

/* Convenience: restore from file. Blocks until complete.
 * Returns SCSQL_OK on success. */
SC_API int __stdcall SCSQL_RestoreFromFile(HSQLiteDB ADB, const wchar_t* ASrcPath);

/* ══════════════════════════════════════════════════════════════════
   API — WAL Checkpoint
   ══════════════════════════════════════════════════════════════════ */

/* Run WAL checkpoint. AMode: SCSQL_CHECKPOINT_* constant.
 * AOutLog: total WAL frames, AOutCkpt: checkpointed frames (can be NULL). */
SC_API int __stdcall SCSQL_WalCheckpoint(HSQLiteDB ADB, int AMode,
                                          int* AOutLog, int* AOutCkpt);

/* ══════════════════════════════════════════════════════════════════
   API — Table Column Metadata
   ══════════════════════════════════════════════════════════════════ */

/* Get column metadata as JSON: {"type":"TEXT","collation":"BINARY",
 * "notnull":0,"pk":1,"autoinc":0}
 * Returns SCSQL_OK on success. */
SC_API int __stdcall SCSQL_TableColumnMetadata(HSQLiteDB ADB,
                                                const wchar_t* ATable,
                                                const wchar_t* AColumn,
                                                wchar_t* ABuf, int ABufLen);

/* ══════════════════════════════════════════════════════════════════
   API — BLOB I/O
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_BlobOpen(HSQLiteDB ADB, const wchar_t* ATable,
                                      const wchar_t* AColumn, int64_t ARowId,
                                      int AWritable, HSQLiteBlob* AOutBlob);
SC_API int  __stdcall SCSQL_BlobRead(HSQLiteBlob ABlob, void* ABuf, int ASize, int AOffset);
SC_API int  __stdcall SCSQL_BlobWrite(HSQLiteBlob ABlob, const void* AData, int ASize, int AOffset);
SC_API int  __stdcall SCSQL_BlobClose(HSQLiteBlob ABlob);
SC_API int  __stdcall SCSQL_BlobBytes(HSQLiteBlob ABlob);
SC_API int  __stdcall SCSQL_BlobReopen(HSQLiteBlob ABlob, int64_t ARowId);

/* ══════════════════════════════════════════════════════════════════
   API — User-Defined Functions
   ══════════════════════════════════════════════════════════════════ */

/* Register a scalar function. ANArgs=-1 for variadic. */
SC_API int  __stdcall SCSQL_CreateScalarFunction(HSQLiteDB ADB, const wchar_t* AName,
                                                  int ANArgs, TSQLiteScalarFunc AFunc,
                                                  void* AUserData);

/* Register an aggregate function. */
SC_API int  __stdcall SCSQL_CreateAggregateFunction(HSQLiteDB ADB, const wchar_t* AName,
                                                     int ANArgs,
                                                     TSQLiteAggStepFunc AStep,
                                                     TSQLiteAggFinalFunc AFinal,
                                                     void* AUserData);

/* Delete a user-defined function by name. */
SC_API int  __stdcall SCSQL_DeleteFunction(HSQLiteDB ADB, const wchar_t* AName, int ANArgs);

/* ── Value getters (for use inside function callbacks) ── */

SC_API int            __stdcall SCSQL_ValueType(HSQLiteValue AVal);
SC_API int64_t        __stdcall SCSQL_ValueInt64(HSQLiteValue AVal);
SC_API double         __stdcall SCSQL_ValueDouble(HSQLiteValue AVal);
SC_API const wchar_t* __stdcall SCSQL_ValueText(HSQLiteValue AVal);
SC_API const void*    __stdcall SCSQL_ValueBlob(HSQLiteValue AVal);
SC_API int            __stdcall SCSQL_ValueBytes(HSQLiteValue AVal);

/* ── Result setters (for use inside function callbacks) ── */

SC_API void __stdcall SCSQL_ResultNull(HSQLiteContext ACtx);
SC_API void __stdcall SCSQL_ResultInt64(HSQLiteContext ACtx, int64_t AValue);
SC_API void __stdcall SCSQL_ResultDouble(HSQLiteContext ACtx, double AValue);
SC_API void __stdcall SCSQL_ResultText(HSQLiteContext ACtx, const wchar_t* AValue);
SC_API void __stdcall SCSQL_ResultBlob(HSQLiteContext ACtx, const void* AData, int ASize);
SC_API void __stdcall SCSQL_ResultError(HSQLiteContext ACtx, const wchar_t* AMsg);

/* ── Aggregate context ── */
SC_API void* __stdcall SCSQL_AggregateContext(HSQLiteContext ACtx, int ASize);

/* ══════════════════════════════════════════════════════════════════
   API — User-Defined Collation
   ══════════════════════════════════════════════════════════════════ */

SC_API int  __stdcall SCSQL_CreateCollation(HSQLiteDB ADB, const wchar_t* AName,
                                             TSQLiteCollationFunc AFunc, void* AUserData);

/* ══════════════════════════════════════════════════════════════════
   API — Hooks (Update, Commit, Rollback)
   ══════════════════════════════════════════════════════════════════ */

SC_API void __stdcall SCSQL_SetUpdateHook(HSQLiteDB ADB, TSQLiteUpdateCallback ACb,
                                           void* AUserData);
SC_API void __stdcall SCSQL_SetCommitHook(HSQLiteDB ADB, TSQLiteCommitCallback ACb,
                                           void* AUserData);
SC_API void __stdcall SCSQL_SetRollbackHook(HSQLiteDB ADB, TSQLiteRollbackCallback ACb,
                                             void* AUserData);

/* ══════════════════════════════════════════════════════════════════
   API — Serialize / Deserialize
   ══════════════════════════════════════════════════════════════════ */

/* Serialize database to memory. Caller must free with SCSQL_Free.
 * AOutSize receives the byte count. Returns pointer or NULL. */
SC_API void* __stdcall SCSQL_Serialize(HSQLiteDB ADB, int64_t* AOutSize);

/* Deserialize (replace database content from memory buffer).
 * ASize: byte count. Returns SCSQL_OK on success. */
SC_API int   __stdcall SCSQL_Deserialize(HSQLiteDB ADB, const void* AData, int64_t ASize);

/* Free memory returned by SCSQL_Serialize. */
SC_API void  __stdcall SCSQL_Free(void* APtr);

/* ══════════════════════════════════════════════════════════════════
   API — Comment / Metadata (_sc_metadata table)
   ══════════════════════════════════════════════════════════════════ */

/* Ensure _sc_metadata table exists. Creates if not present.
 * Returns SCSQL_OK on success, SCSQL_ERROR if DB is read-only. */
SC_API int __stdcall SCSQL_CommentEnsure(HSQLiteDB ADB);

/* Check if _sc_metadata table exists. Returns 1=yes, 0=no. */
SC_API int __stdcall SCSQL_CommentExists(HSQLiteDB ADB);

/* Set a comment. AType: "database","table","column","index".
 * AName: object name (table/index name). ASubName: column name (or "").
 * AComment: comment text (NULL or "" to delete). */
SC_API int __stdcall SCSQL_CommentSet(HSQLiteDB ADB,
                                       const wchar_t* AType,
                                       const wchar_t* AName,
                                       const wchar_t* ASubName,
                                       const wchar_t* AComment);

/* Get a comment. Returns length written to ABuf (0 if not found). */
SC_API int __stdcall SCSQL_CommentGet(HSQLiteDB ADB,
                                       const wchar_t* AType,
                                       const wchar_t* AName,
                                       const wchar_t* ASubName,
                                       wchar_t* ABuf, int ABufLen);

/* Get all comments for an object as JSON array.
 * e.g., for AType="table", AName="users": [{"sub":"","key":"comment","value":"..."},...]
 * Returns length written to ABuf. */
SC_API int __stdcall SCSQL_CommentList(HSQLiteDB ADB,
                                        const wchar_t* AType,
                                        const wchar_t* AName,
                                        wchar_t* ABuf, int ABufLen);

/* ── Recover ── */

/* Recover a damaged database to a new file.
 * ASrcPath: path to damaged DB
 * ADestPath: path to output recovered DB
 * APassword: encryption password (NULL if not encrypted)
 * ABuf/ABufLen: receives recovery log message
 * Returns SCSQL_OK on success. */
SC_API int __stdcall SCSQL_Recover(const wchar_t* ASrcPath,
                                    const wchar_t* ADestPath,
                                    const wchar_t* APassword,
                                    wchar_t* ABuf, int ABufLen);

/* ══════════════════════════════════════════════════════════════════
   API — Virtual Table Bridge (콜백 기반 데이터셋 노출)
   ══════════════════════════════════════════════════════════════════ */

/* Delphi 측 데이터셋을 sqlite3 가상 테이블(temp 스키마, 연결 로컬)로 등록한다.
 * ATableName: 가상 테이블 이름(연결 내 고유해야 함).
 * AColumnDecls: CREATE TABLE 컬럼부 그대로("name TYPE, name TYPE, ...").
 * ACtx: ARowCount/AGetCell 콜백에 그대로 전달되는 사용자 데이터.
 * 등록된 테이블은 읽기 전용이며(xUpdate 미구현), primary/meta 두 연결
 * 모두에서 조회 가능하도록 양쪽에 생성된다.
 * Register/Unregister 모두 호출 스레드에서 primary/meta 양쪽에 DDL(CREATE/DROP)을
 * 동기 실행한다.
 * Returns SCSQL_OK on success. */
SC_API int __stdcall SCSQL_RegisterVTab(HSQLiteDB ADB, const wchar_t* ATableName,
                                         const wchar_t* AColumnDecls, void* ACtx,
                                         TSCVTabRowCountFn ARowCount,
                                         TSCVTabGetCellFn AGetCell);

/* SCSQL_RegisterVTab 으로 등록한 가상 테이블을 해제한다(DROP + 상태 해제).
 * 계약: 활성 질의가 해당 가상 테이블을 스캔 중이면 DROP 이 SQLITE_LOCKED 계열로
 * 정당하게 실패할 수 있다. 이 경우 내부 상태는 해제되지 않고 등록 상태로 남으므로,
 * 호출자는 실패 시 해당 연결이 유휴 상태가 된 뒤 재시도해야 한다.
 * Returns SCSQL_OK on success. */
SC_API int __stdcall SCSQL_UnregisterVTab(HSQLiteDB ADB, const wchar_t* ATableName);

#ifdef __cplusplus
}
#endif

#endif /* SC_SQLITE3_H */
