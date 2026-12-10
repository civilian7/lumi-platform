# lumicompress.dll's libraries

Release tarballs, unpacked here as they were except for what the build does not use (tests, documentation,
programs). SC's sc_compress fetched the same versions from git at configure time; these are the published
archives, checked against their SHA-256 when they were taken (2026-12-10).

| folder | version | tarball | SHA-256 | kept |
|---|---|---|---|---|
| zstd | 1.5.6 | github.com/facebook/zstd/releases/download/v1.5.6/zstd-1.5.6.tar.gz | 8c29e06cf42aacc1eafc4077ae2ec6c6fcb96a626157e0593d5e82a34fd403c1 | lib, LICENSE, COPYING |
| lz4 | 1.10.0 | github.com/lz4/lz4/releases/download/v1.10.0/lz4-1.10.0.tar.gz | 537512904744b35e232912055ccf8ec66d768639ff3abe5788d90d792ec5f48b | lib, LICENSE |
| brotli | 1.1.0 | github.com/google/brotli/archive/refs/tags/v1.1.0.tar.gz | e720a6ca29428b803f4ad165371771f5398faba397edf6778837a18599ea13ff | c (not c/tools, c/fuzz), LICENSE |
| xz | 5.6.3 | github.com/tukaani-project/xz/releases/download/v5.6.3/xz-5.6.3.tar.gz | b1d45295d3f71f25a4c9101bd7c8d16cb56348bbef3bbc738da0351e17c73317 | CMakeLists.txt, cmake, src, lib, COPYING* |
| zlib-ng | 2.2.2 | github.com/zlib-ng/zlib-ng/archive/refs/tags/2.2.2.tar.gz | fcb41dd59a3f17002aeb1bb21f04696c9b721404890bb945c5ab39d2cb69654c | all but test, doc |
| libarchive | 3.7.7 | github.com/libarchive/libarchive/releases/download/v3.7.7/libarchive-3.7.7.tar.gz | 4cc540a3e9a1eebdefa1045d2e4184831100667e6d7d5b315bb1cbc951f8ddff | all but the tests (each */test keeps its CMakeLists.txt, which the build adds), doc, examples, test_utils, contrib/android, the autotools files |

zstd, lz4 and brotli are built from their sources by ..\CMakeLists.txt; xz, zlib-ng and libarchive by their own
CMake. xz 5.6.3 is after the 5.6.0/5.6.1 backdoor (CVE-2024-3094), and its build here is CMake's, which that never
reached.
