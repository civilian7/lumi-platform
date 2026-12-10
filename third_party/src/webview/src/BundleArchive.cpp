/*
 * BundleArchive.cpp - a tar+zstd web bundle unpacked into memory (BundleArchive.h).
 */

#include <windows.h>
#include "BundleArchive.h"
#include "zstd.h"
#include <algorithm>
#include <cstring>

namespace {

/* the zstd frame magic (RFC 8878) */
bool LooksLikeZstd(const BYTE* d, size_t n) {
    return n >= 4 && d[0] == 0x28 && d[1] == 0xB5 && d[2] == 0x2F && d[3] == 0xFD;
}

/* the whole frame: its size may not be in the header (a tar.zst made by streaming), so the stream API, growing */
bool ZstdDecompressAll(const BYTE* src, size_t srcLen, std::vector<BYTE>& out) {
    out.clear();

    ZSTD_DStream* ds = ZSTD_createDStream();
    if (!ds) return false;

    if (ZSTD_isError(ZSTD_initDStream(ds))) {
        ZSTD_freeDStream(ds);
        return false;
    }

    std::vector<BYTE> buf(ZSTD_DStreamOutSize());
    ZSTD_inBuffer in{ src, srcLen, 0 };
    bool ok = true;

    while (in.pos < in.size) {
        ZSTD_outBuffer o{ buf.data(), buf.size(), 0 };
        size_t rc = ZSTD_decompressStream(ds, &o, &in);
        if (ZSTD_isError(rc)) { ok = false; break; }

        out.insert(out.end(), buf.begin(), buf.begin() + o.pos);

        /* no progress: going round again would not make any */
        if (o.pos == 0 && rc == 0) break;
    }

    ZSTD_freeDStream(ds);
    return ok && !out.empty();
}

/* an octal field of a tar header (padded with spaces or NULs) */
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

std::string ToLower(std::string s) {
    std::transform(s.begin(), s.end(), s.begin(), [](unsigned char c) { return (char)::tolower(c); });
    return s;
}

} /* namespace */

BundleArchive::~BundleArchive() {
    Close();
}

bool BundleArchive::LoadTarZst(const BYTE* data, size_t len) {
    m_files.clear();
    if (!LooksLikeZstd(data, len)) return false;

    std::vector<BYTE> tar;
    if (!ZstdDecompressAll(data, len, tar)) return false;

    size_t pos = 0;
    while (pos + 512 <= tar.size()) {
        const char* h = (const char*)(tar.data() + pos);

        /* an empty name: the end blocks (two zero blocks) */
        if (h[0] == '\0') break;

        unsigned long long size = TarOctal(h + 124, 12);

        /* typeflag '0' or NUL: a regular file; the others (folders, links, extended headers) are skipped */
        char type = h[156];

        /* the name may be split into prefix (345..499) and name (0..99) (ustar) */
        std::string name;
        if (h[257] == 'u' && h[258] == 's' && h[259] == 't' && h[260] == 'a' && h[261] == 'r' && h[345] != '\0') {
            name.assign(h + 345, strnlen(h + 345, 155));
            name += "/";
        }
        name.append(h + 0, strnlen(h + 0, 100));

        pos += 512;
        size_t dataStart = pos;
        pos += (size_t)((size + 511) / 512) * 512;   /* the content is padded to 512 */

        if (type != '0' && type != '\0') continue;
        if (dataStart + size > tar.size()) break;

        /* bsdtar writes "./assets/x.js": without the dot it matches the requested path */
        if (name.compare(0, 2, "./") == 0) name = name.substr(2);
        if (name.empty() || name.back() == '/') continue;

        for (auto& c : name) {
            if (c == '\\') c = '/';
        }

        m_files.emplace(ToLower(name),
            std::vector<BYTE>(tar.begin() + dataStart, tar.begin() + dataStart + (size_t)size));
    }

    return !m_files.empty();
}

std::string BundleArchive::ToKey(const std::wstring& path) {
    int len = WideCharToMultiByte(CP_UTF8, 0, path.c_str(), (int)path.size(), nullptr, 0, nullptr, nullptr);
    std::string result(len, 0);
    WideCharToMultiByte(CP_UTF8, 0, path.c_str(), (int)path.size(), &result[0], len, nullptr, nullptr);

    for (auto& c : result) {
        if (c == '\\') c = '/';
    }
    if (!result.empty() && result[0] == '/')
        result = result.substr(1);

    return ToLower(result);
}

bool BundleArchive::Open(const std::wstring& path) {
    std::lock_guard<std::mutex> lock(m_lock);
    Close();

    HANDLE hf = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL, nullptr);
    if (hf == INVALID_HANDLE_VALUE) return false;

    std::vector<BYTE> raw;
    LARGE_INTEGER fs{};
    if (GetFileSizeEx(hf, &fs) && fs.QuadPart > 0) {
        raw.resize((size_t)fs.QuadPart);
        DWORD got = 0;
        /* ::ReadFile: the member of the same name hides it */
        if (!::ReadFile(hf, raw.data(), (DWORD)raw.size(), &got, nullptr)) raw.clear();
        else raw.resize(got);
    }
    CloseHandle(hf);

    m_open = LoadTarZst(raw.data(), raw.size());
    return m_open;
}

bool BundleArchive::OpenMemory(const BYTE* data, size_t len) {
    std::lock_guard<std::mutex> lock(m_lock);
    Close();

    if (!data || len == 0) return false;
    m_open = LoadTarZst(data, len);
    return m_open;
}

void BundleArchive::Close() {
    m_files.clear();
    m_open = false;
}

const std::vector<BYTE>* BundleArchive::Find(const std::wstring& relativePath) {
    if (!m_open) return nullptr;
    std::string key = ToKey(relativePath);
    auto it = m_files.find(key);
    /* "c:/app/x" -> "app/x" */
    if (it == m_files.end() && key.size() > 3 && key[1] == ':' && key[2] == '/')
        it = m_files.find(key.substr(3));
    return it == m_files.end() ? nullptr : &it->second;
}

bool BundleArchive::ReadFile(const std::wstring& relativePath, std::vector<BYTE>& outData) {
    std::lock_guard<std::mutex> lock(m_lock);
    outData.clear();
    auto file = Find(relativePath);
    if (!file) return false;
    outData = *file;
    return true;
}

bool BundleArchive::Contains(const std::wstring& relativePath) {
    std::lock_guard<std::mutex> lock(m_lock);
    return Find(relativePath) != nullptr;
}
