/*
 * ZipArchive.cpp - Read files from zip archives (file path or in-memory buffer)
 *   - 캐싱: m_zf 를 1회 열어 유지 + 엔트리 인덱스(unz_file_pos)로 O(1) 조회.
 *   - 메모리 모드: 커스텀 zlib_filefunc64 로 버퍼에서 직접 읽음(무-디스크).
 */

#include <windows.h>
#include "ZipArchive.h"
#include "zstd.h"
#include "../third_party/minizip/unzip.h"
#include "../third_party/minizip/iowin32.h"
#include <algorithm>
#include <cstring>

/* ---------- 메모리 zlib_filefunc64 (버퍼 기반 읽기 전용) ---------- */
namespace {

struct MemCursor {
    const BYTE* data;
    ZPOS64_T    size;
    ZPOS64_T    pos;
};

voidpf ZCALLBACK mem_open64(voidpf opaque, const void* /*filename*/, int /*mode*/) {
    ZipMemSource* src = reinterpret_cast<ZipMemSource*>(opaque);
    if (!src || !src->data) return nullptr;
    MemCursor* c = new MemCursor{ src->data, src->size, 0 };
    return c;
}

uLong ZCALLBACK mem_read(voidpf /*opaque*/, voidpf stream, void* buf, uLong size) {
    MemCursor* c = reinterpret_cast<MemCursor*>(stream);
    if (!c) return 0;
    ZPOS64_T remain = (c->pos < c->size) ? (c->size - c->pos) : 0;
    uLong n = (uLong)((size < remain) ? size : remain);
    if (n > 0) {
        memcpy(buf, c->data + c->pos, n);
        c->pos += n;
    }
    return n;
}

uLong ZCALLBACK mem_write(voidpf, voidpf, const void*, uLong) {
    return 0; /* 읽기 전용 */
}

ZPOS64_T ZCALLBACK mem_tell64(voidpf /*opaque*/, voidpf stream) {
    MemCursor* c = reinterpret_cast<MemCursor*>(stream);
    return c ? c->pos : 0;
}

long ZCALLBACK mem_seek64(voidpf /*opaque*/, voidpf stream, ZPOS64_T offset, int origin) {
    MemCursor* c = reinterpret_cast<MemCursor*>(stream);
    if (!c) return -1;
    ZPOS64_T base = 0;
    switch (origin) {
        case ZLIB_FILEFUNC_SEEK_CUR: base = c->pos;  break;
        case ZLIB_FILEFUNC_SEEK_END: base = c->size; break;
        case ZLIB_FILEFUNC_SEEK_SET: base = 0;       break;
        default: return -1;
    }
    c->pos = base + offset;
    return 0;
}

int ZCALLBACK mem_close(voidpf /*opaque*/, voidpf stream) {
    delete reinterpret_cast<MemCursor*>(stream);
    return 0;
}

int ZCALLBACK mem_error(voidpf, voidpf) {
    return 0;
}

void fill_memory_filefunc64(zlib_filefunc64_def* p, ZipMemSource* src) {
    p->zopen64_file = mem_open64;
    p->zread_file   = mem_read;
    p->zwrite_file  = mem_write;
    p->ztell64_file = mem_tell64;
    p->zseek64_file = mem_seek64;
    p->zclose_file  = mem_close;
    p->zerror_file  = mem_error;
    p->opaque       = src;
}

} /* anonymous namespace */

/* ---------- ZipArchive ---------- */

ZipArchive::ZipArchive() {}

ZipArchive::~ZipArchive() {
    Close();
}

std::string ZipArchive::ToLower(std::string s) {
    std::transform(s.begin(), s.end(), s.begin(),
                   [](unsigned char c) { return (char)::tolower(c); });
    return s;
}

/* ── zstd 해제 + tar 읽기 ───────────────────────────────────────────────────
   주의: 번들(tar+zstd)만 읽으면 되므로 libarchive 를 물지 않는다. 처음에는
   sc_compress.dll 을 동적 로드했는데, 그 DLL 이 4.9MB 이고 우리가 쓰는 것은 zstd
   해제뿐이라 <b>필요한 것만 직접 갖는 쪽</b>으로 바꿨다(2026-09-11). DLL 의존이
   하나 줄면 배포에서 빠뜨릴 파일도 하나 준다 — 그 실패는 「편집기만 빈 채로 남는」
   모습이라 가장 찾기 어렵다.
   tar 는 512바이트 헤더가 전부라 직접 읽는다. */
namespace {

/* zstd 프레임 매직(RFC 8878). */
bool LooksLikeZstd(const BYTE* d, size_t n) {
    return n >= 4 && d[0] == 0x28 && d[1] == 0xB5 && d[2] == 0x2F && d[3] == 0xFD;
}

/* zip 인가('PK' 로컬 헤더). zip 이면 minizip 쪽이 임의 접근이라 그쪽을 쓴다. */
bool LooksLikeZip(const BYTE* d, size_t n) {
    return n >= 4 && d[0] == 'P' && d[1] == 'K';
}

/* 프레임 전체를 푼다. 크기가 헤더에 없을 수 있어(스트리밍으로 만든 tar.zst) 스트림 API 로
   받아 가며 늘린다. */
bool ZstdDecompressAll(const BYTE* src, size_t srcLen, std::vector<BYTE>& out) {
    out.clear();

    ZSTD_DStream* ds = ZSTD_createDStream();
    if (!ds) return false;

    if (ZSTD_isError(ZSTD_initDStream(ds))) {
        ZSTD_freeDStream(ds);
        return false;
    }

    const size_t chunk = ZSTD_DStreamOutSize();
    std::vector<BYTE> buf(chunk);

    ZSTD_inBuffer in{ src, srcLen, 0 };
    bool ok = true;

    while (in.pos < in.size) {
        ZSTD_outBuffer o{ buf.data(), buf.size(), 0 };
        size_t rc = ZSTD_decompressStream(ds, &o, &in);
        if (ZSTD_isError(rc)) { ok = false; break; }

        out.insert(out.end(), buf.begin(), buf.begin() + o.pos);

        /* 진전이 없으면 더 돌아도 같다 — 무한 루프를 막는다. */
        if (o.pos == 0 && rc == 0) break;
    }

    ZSTD_freeDStream(ds);
    return ok && !out.empty();
}

/* tar 헤더의 8진 필드를 읽는다(빈 칸·NUL 로 채워져 있다). */
unsigned long long TarOctal(const char* p, size_t n) {
    unsigned long long v = 0;
    for (size_t i = 0; i < n; ++i) {
        char c = p[i];
        if (c == ' ' || c == '\0') continue;
        if (c < '0' || c > '7') break;
        v = v * 8 + (unsigned long long)(c - '0');
    }
    return v;
}

} /* namespace */

bool ZipArchive::LoadTarZst(const BYTE* data, size_t len) {
    m_files.clear();

    std::vector<BYTE> tar;
    if (!ZstdDecompressAll(data, len, tar)) return false;

    size_t pos = 0;
    bool any = false;

    while (pos + 512 <= tar.size()) {
        const char* h = (const char*)(tar.data() + pos);

        /* 이름이 비면 끝 블록(두 개의 0 블록)이다. */
        if (h[0] == '\0') break;

        unsigned long long size = TarOctal(h + 124, 12);

        /* typeflag: '0'/'\0' = 보통 파일. 그 밖(디렉터리·링크·확장 헤더)은 건너뛴다. */
        char type = h[156];

        /* 이름은 prefix(345..499) + name(0..99) 으로 갈려 있을 수 있다(ustar). */
        std::string name;
        if (h[257] == 'u' && h[258] == 's' && h[259] == 't' && h[260] == 'a' && h[261] == 'r'
            && h[345] != '\0') {
            name.assign(h + 345, strnlen(h + 345, 155));
            name += "/";
        }
        name.append(h + 0, strnlen(h + 0, 100));

        pos += 512;
        size_t dataStart = pos;
        pos += (size_t)((size + 511) / 512) * 512;   /* 내용은 512 경계로 채워진다 */

        if (type != '0' && type != '\0') continue;
        if (dataStart + size > tar.size()) break;

        /* bsdtar 는 "./assets/x.js" 처럼 점 접두를 붙인다 — 벗겨야 요청 경로와 맞는다. */
        if (name.compare(0, 2, "./") == 0) name = name.substr(2);
        if (name.empty() || name.back() == '/') continue;

        for (auto& c : name) {
            if (c == '\\') c = '/';
        }

        std::vector<BYTE> body(tar.begin() + dataStart, tar.begin() + dataStart + (size_t)size);
        m_files.emplace(ToLower(name), std::move(body));
        any = true;
    }

    if (!any) {
        m_files.clear();
        return false;
    }

    m_useMap = true;
    return true;
}std::string ZipArchive::ToZipPath(const std::wstring& path) {
    /* Convert to UTF-8 and normalize slashes */
    int len = WideCharToMultiByte(CP_UTF8, 0, path.c_str(), (int)path.size(),
                                  nullptr, 0, nullptr, nullptr);
    std::string result(len, 0);
    WideCharToMultiByte(CP_UTF8, 0, path.c_str(), (int)path.size(),
                        &result[0], len, nullptr, nullptr);

    for (auto& c : result) {
        if (c == '\\') c = '/';
    }
    if (!result.empty() && result[0] == '/')
        result = result.substr(1);

    return result;
}

bool ZipArchive::OpenInternal() {
    zlib_filefunc64_def ffunc;
    if (m_isMemory) {
        m_memSrc.data = m_buffer.empty() ? nullptr : m_buffer.data();
        m_memSrc.size = (ZPOS64_T)m_buffer.size();
        fill_memory_filefunc64(&ffunc, &m_memSrc);
        m_zf = unzOpen2_64(L"", &ffunc);     /* filename 무시(메모리) */
    } else {
        fill_win32_filefunc64W(&ffunc);
        m_zf = unzOpen2_64(m_path.c_str(), &ffunc);
    }
    if (!m_zf) return false;

    BuildIndex();
    return true;
}

void ZipArchive::BuildIndex() {
    m_index.clear();
    if (!m_zf) return;

    int rc = unzGoToFirstFile(m_zf);
    char nameBuf[1024];
    while (rc == UNZ_OK) {
        unz_file_info64 info;
        nameBuf[0] = 0;
        if (unzGetCurrentFileInfo64(m_zf, &info, nameBuf, sizeof(nameBuf) - 1,
                                    nullptr, 0, nullptr, 0) == UNZ_OK) {
            nameBuf[sizeof(nameBuf) - 1] = 0;
            unz_file_pos pos;
            if (unzGetFilePos(m_zf, &pos) == UNZ_OK) {
                std::string key = ToLower(nameBuf);
                /* 슬래시 정규화(백슬래시→슬래시) — ToZipPath 와 동일 키 공간 */
                for (auto& c : key) if (c == '\\') c = '/';
                m_index[key] = pos;
            }
        }
        rc = unzGoToNextFile(m_zf);
    }
}

bool ZipArchive::Open(const std::wstring& path, const std::wstring& password) {
    std::lock_guard<std::mutex> lock(m_lock);
    Close();

    m_isMemory = false;
    m_path = path;

    if (!password.empty()) {
        int len = WideCharToMultiByte(CP_UTF8, 0, password.c_str(), (int)password.size(),
                                      nullptr, 0, nullptr, nullptr);
        m_password.resize(len);
        WideCharToMultiByte(CP_UTF8, 0, password.c_str(), (int)password.size(),
                            &m_password[0], len, nullptr, nullptr);
    } else {
        m_password.clear();
    }

    if (!OpenInternal()) {
        /* zip 이 아니다 — tar+zstd 인지 보고 그렇다면 전수를 메모리에 푼다(헤더 주석). */
        HANDLE hf = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr,
            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
        if (hf == INVALID_HANDLE_VALUE) return false;

        std::vector<BYTE> raw;
        LARGE_INTEGER fs{};
        if (GetFileSizeEx(hf, &fs) && fs.QuadPart > 0) {
            raw.resize((size_t)fs.QuadPart);
            DWORD got = 0;
            /* 주의: ::ReadFile 로 한정한다 — 이 클래스에 같은 이름의 멤버가 있어 가린다. */
            if (!::ReadFile(hf, raw.data(), (DWORD)raw.size(), &got, nullptr)) raw.clear();
            else raw.resize(got);
        }
        CloseHandle(hf);

        if (LooksLikeZstd(raw.data(), raw.size()) && LoadTarZst(raw.data(), raw.size())) {
            m_open = true;
            return true;
        }

        return false;
    }

    m_open = true;
    return true;
}

bool ZipArchive::OpenMemory(const BYTE* data, size_t len, const std::wstring& password) {
    std::lock_guard<std::mutex> lock(m_lock);
    Close();

    if (!data || len == 0) return false;

    m_isMemory = true;
    m_buffer.assign(data, data + len);     /* 내부 복사 — 호출자 버퍼 수명 무관 */

    if (!password.empty()) {
        int plen = WideCharToMultiByte(CP_UTF8, 0, password.c_str(), (int)password.size(),
                                       nullptr, 0, nullptr, nullptr);
        m_password.resize(plen);
        WideCharToMultiByte(CP_UTF8, 0, password.c_str(), (int)password.size(),
                            &m_password[0], plen, nullptr, nullptr);
    } else {
        m_password.clear();
    }

    if (!LooksLikeZip(m_buffer.data(), m_buffer.size())) {
        /* tar+zstd — 전수를 풀어 map 에서 서빙한다. */
        if (LooksLikeZstd(m_buffer.data(), m_buffer.size())
            && LoadTarZst(m_buffer.data(), m_buffer.size())) {
            m_buffer.clear();      /* map 에 다 들어갔다 — 압축본을 더 들고 있을 이유가 없다 */
            m_open = true;
            return true;
        }

        m_buffer.clear();
        m_isMemory = false;
        return false;
    }

    if (!OpenInternal()) {
        m_buffer.clear();
        m_isMemory = false;
        return false;
    }
    m_open = true;
    return true;
}

void ZipArchive::Close() {
    if (m_zf) {
        unzClose(m_zf);
        m_zf = nullptr;
    }
    m_index.clear();
    m_files.clear();
    m_useMap = false;
    m_buffer.clear();
    m_memSrc = { nullptr, 0 };
    m_isMemory = false;
    m_open = false;
    m_path.clear();
    m_password.clear();
}

bool ZipArchive::ReadFile(const std::wstring& relativePath, std::vector<BYTE>& outData) {
    std::lock_guard<std::mutex> lock(m_lock);
    outData.clear();
    if (!m_open) return false;

    if (m_useMap) {
        std::string mkey = ToLower(ToZipPath(relativePath));
        auto mit = m_files.find(mkey);
        /* "c:/app/x" → "app/x" 폴백(아래 zip 쪽과 같은 규칙). */
        if (mit == m_files.end() && mkey.size() > 3 && mkey[1] == ':' && mkey[2] == '/')
            mit = m_files.find(mkey.substr(3));
        if (mit == m_files.end()) return false;

        outData = mit->second;
        return true;
    }

    if (!m_zf) return false;

    std::string key = ToLower(ToZipPath(relativePath));
    auto it = m_index.find(key);
    /* "c:/app/x" → "app/x" 폴백: 일반적으로 만든 상대경로 zip(드라이브 접두 없음) 호환 */
    if (it == m_index.end() && key.size() > 3 && key[1] == ':' && key[2] == '/')
        it = m_index.find(key.substr(3));
    if (it == m_index.end()) return false;

    unz_file_pos pos = it->second;
    if (unzGoToFilePos(m_zf, &pos) != UNZ_OK) return false;

    const char* pwd = m_password.empty() ? nullptr : m_password.c_str();
    if (unzOpenCurrentFilePassword(m_zf, pwd) != UNZ_OK) return false;

    bool found = false;
    unz_file_info64 info;
    if (unzGetCurrentFileInfo64(m_zf, &info, nullptr, 0, nullptr, 0, nullptr, 0) == UNZ_OK) {
        outData.resize((size_t)info.uncompressed_size);
        int bytesRead = unzReadCurrentFile(m_zf, outData.empty() ? nullptr : outData.data(),
                                           (unsigned)outData.size());
        if (bytesRead >= 0) {
            outData.resize(bytesRead);
            found = true;
        } else {
            outData.clear();
        }
    }
    unzCloseCurrentFile(m_zf);
    return found;
}

bool ZipArchive::Contains(const std::wstring& relativePath) {
    std::lock_guard<std::mutex> lock(m_lock);
    if (!m_open) return false;
    std::string key = ToLower(ToZipPath(relativePath));

    if (m_useMap) {
        if (m_files.find(key) != m_files.end()) return true;
        if (key.size() > 3 && key[1] == ':' && key[2] == '/')
            return m_files.find(key.substr(3)) != m_files.end();
        return false;
    }

    if (m_index.find(key) != m_index.end()) return true;
    if (key.size() > 3 && key[1] == ':' && key[2] == '/')
        return m_index.find(key.substr(3)) != m_index.end();
    return false;
}
