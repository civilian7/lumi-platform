/*
 * ScArchive.h - 다파일 아카이브 DLL (sc_archive.dll), 엔진=libarchive.
 *   포맷: 7z(LZMA2)/zip(deflate)/tar. 읽기: 파일/메모리. 쓰기: 파일.
 *   암호화 미지원(libarchive 한계). 핸들 기반 — 서로 다른 핸들 동시 사용 안전.
 *   반환 규약: 성공 0/양수, 실패 음수(<0). 핸들 실패 시 nullptr.
 */

#ifndef SC_ARCHIVE_H
#define SC_ARCHIVE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef void* HScArc;

/* 포맷 */
#define SC_FMT_7Z   1
#define SC_FMT_ZIP  2
#define SC_FMT_TAR  3

/* 필터(tar 압축용) */
#define SC_FLT_NONE 0
#define SC_FLT_GZIP 1
#define SC_FLT_ZSTD 2
#define SC_FLT_XZ   3

/* libarchive 버전 번호. */
__declspec(dllexport) int __stdcall ScArc_Version(void);

/* ── 쓰기(파일) ── */
/* 아카이브 생성. format=SC_FMT_*, filter=SC_FLT_*(tar 전용, 그 외 무시), level=압축레벨(0=기본). */
__declspec(dllexport) HScArc __stdcall ScArc_CreateFile(const wchar_t* path,
    int format, int filter, int level);
/* 엔트리를 메모리 버퍼에서 추가. */
__declspec(dllexport) int __stdcall ScArc_AddBuffer(HScArc h, const wchar_t* name,
    const void* data, long long size);
/* 엔트리를 디스크 파일에서 추가(엔트리명=name). */
__declspec(dllexport) int __stdcall ScArc_AddFile(HScArc h, const wchar_t* name,
    const wchar_t* srcPath);
/* 쓰기 마무리(헤더 flush). 이후 Close. */
__declspec(dllexport) int __stdcall ScArc_Finish(HScArc h);

/* ── 읽기(파일/메모리) ── */
__declspec(dllexport) HScArc __stdcall ScArc_OpenFile(const wchar_t* path);
__declspec(dllexport) HScArc __stdcall ScArc_OpenMem(const void* data, long long size);
/* 다음 엔트리로 이동. 반환 1=엔트리 있음(name/size 채움), 0=끝, <0 오류. */
__declspec(dllexport) int __stdcall ScArc_Next(HScArc h, wchar_t* nameBuf, int nameBufLen,
    long long* outSize);
/* 현재 엔트리 데이터를 buf 로 읽음. 반환 읽은 바이트수(>=0), <0 오류. */
__declspec(dllexport) long long __stdcall ScArc_ReadData(HScArc h, void* buf, long long bufCap);

/* 핸들 해제(읽기/쓰기 공통). */
__declspec(dllexport) void __stdcall ScArc_Close(HScArc h);

#ifdef __cplusplus
}
#endif

#endif /* SC_ARCHIVE_H */
