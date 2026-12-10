/*
 * ZipArchive.h - 아카이브에서 파일을 읽는다(디스크 경로 또는 메모리 버퍼).
 *
 * 두 갈래를 쓴다.
 *   ① zip  — minizip(zlib contrib). 중앙 디렉터리로 <b>임의 접근</b>이 되므로 핸들을 1회
 *            열어 두고 엔트리 인덱스(소문자 키 → unz_file_pos)만 만든 뒤, 요청이 올 때
 *            그 항목만 푼다. 평문 ZipCrypto 비밀번호 지원.
 *   ② tar+zstd(.tzst) — 우리 번들 형식. 열 때 <b>전수</b>를 메모리로 풀어 이름→바이트
 *            map 에 담고 거기서 서빙한다(tar 에는 임의 접근이 없다).
 *
 * 주의: <b>zstd 쪽이 빠르다</b>(실측 2026-09-11, mdeditor 번들 6.5MB):
 *     해제  RTL zlib 24ms · zlib-ng 16ms · <b>zstd 5ms</b>
 *     아카이브 전수 메모리 읽기  RTL TZipFile 344ms · <b>libarchive 16ms</b>
 *   그래서 새 번들은 tar+zstd 로 만든다. zip 은 바깥에서 들어오는 것과 옛 번들을 위해 남긴다.
 *
 * 주의: <b>zstd 해제기를 직접 갖는다</b>(third_party/zstd/zstddeclib.c — zstd 공식 해제 전용 아말감).
 *   처음에는 sc_compress.dll 을 동적 로드했는데, 그 DLL 이 4.9MB 이고 우리가 쓰는 것은
 *   zstd 해제뿐이라 바꿨다(사용자 지적 2026-09-11). <b>DLL 의존이 하나 줄면 배포에서
 *   빠뜨릴 파일도 하나 준다</b> — 그 실패는 「편집기만 빈 채로 남는」 모습이라 가장 찾기 어렵다.
 *   대가로 7z·tar.gz 는 못 읽는데, 번들 형식은 우리가 정하므로 필요 없다.
 */

#ifndef ZIPARCHIVE_H
#define ZIPARCHIVE_H

#include <windows.h>
#include <string>
#include <vector>
#include <mutex>
#include <unordered_map>
#include "../third_party/minizip/unzip.h"

/* 인메모리 zip 소스(버퍼 포인터+길이) — 메모리 filefunc 의 opaque 로 전달.
   아카이브 수명 동안 유효해야 하므로 ZipArchive 멤버로 보관. */
struct ZipMemSource {
    const BYTE* data;
    ZPOS64_T    size;
};

class ZipArchive {
public:
    ZipArchive();
    ~ZipArchive();

    /* 디스크 파일에서 열기 */
    bool Open(const std::wstring& path, const std::wstring& password = L"");
    /* 인메모리 버퍼에서 열기 (내부로 복사 — 무-디스크) */
    bool OpenMemory(const BYTE* data, size_t len, const std::wstring& password = L"");
    void Close();
    bool IsOpen() const { return m_open; }

    /* 아카이브에서 파일을 메모리로 읽기 */
    bool ReadFile(const std::wstring& relativePath, std::vector<BYTE>& outData);
    bool Contains(const std::wstring& relativePath);

private:
    std::wstring m_path;          /* 파일 모드 경로 */
    std::string  m_password;      /* UTF-8 */
    bool m_open = false;

    /* 캐싱 상태 */
    unzFile m_zf = nullptr;                                   /* 1회 열어 유지 */
    bool m_isMemory = false;
    std::vector<BYTE> m_buffer;                               /* 인메모리 모드 zip 바이트 소유 */
    ZipMemSource m_memSrc{ nullptr, 0 };                      /* 메모리 filefunc opaque (수명 보장) */
    std::unordered_map<std::string, unz_file_pos> m_index;   /* 소문자 엔트리명 → 위치 */
    std::mutex m_lock;

    /* ── libarchive 갈래(zip 이 아닌 아카이브) ── */
    bool m_useMap = false;                                    /* true 면 m_files 에서 서빙 */
    std::unordered_map<std::string, std::vector<BYTE>> m_files;   /* 소문자 엔트리명 → 내용 */

    bool LoadTarZst(const BYTE* data, size_t len);   /* tar+zstd 를 풀어 m_files 에 담는다 */

    bool OpenInternal();          /* m_isMemory/m_path/m_buffer 기준으로 m_zf 열고 인덱스 빌드 */
    void BuildIndex();
    static std::string ToZipPath(const std::wstring& path);
    static std::string ToLower(std::string s);
};

#endif
