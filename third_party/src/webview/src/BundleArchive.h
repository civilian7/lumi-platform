/*
 * BundleArchive.h - a web bundle (tar+zstd, .tzst) served from memory: WebView_SetArchive(Memory).
 *
 *   Opening it unpacks every file into a name -> bytes map (tar has no random access); requests are served from it.
 *   Only tar+zstd: the platform's bundles (mdview.tzst, mdeditor.tzst) are made so, and SC's measurement
 *   (2026-09-11, the 6.5 MB editor bundle) had zstd unpack it in 5 ms against zlib's 16-24 ms. zip (MiniZip, zlib)
 *   was dropped: nothing used it.
 *
 *   The zstd decoder is in this DLL (third_party/zstd/zstddeclib.c, zstd's official decode-only amalgamation).
 */

#ifndef BUNDLEARCHIVE_H
#define BUNDLEARCHIVE_H

#include <windows.h>
#include <string>
#include <vector>
#include <mutex>
#include <unordered_map>

class BundleArchive {
public:
    ~BundleArchive();

    /* from a file */
    bool Open(const std::wstring& path);
    /* from a buffer (copied: the caller's buffer may go right after) */
    bool OpenMemory(const BYTE* data, size_t len);
    void Close();
    bool IsOpen() const { return m_open; }

    /* a file of the bundle (a path relative to its root; "c:/app/x" also finds "app/x") */
    bool ReadFile(const std::wstring& relativePath, std::vector<BYTE>& outData);
    bool Contains(const std::wstring& relativePath);

private:
    bool m_open = false;
    std::unordered_map<std::string, std::vector<BYTE>> m_files;   /* lower-case name -> content */
    std::mutex m_lock;

    bool LoadTarZst(const BYTE* data, size_t len);
    const std::vector<BYTE>* Find(const std::wstring& relativePath);
    static std::string ToKey(const std::wstring& path);
};

#endif
