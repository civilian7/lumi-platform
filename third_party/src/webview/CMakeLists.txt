# lumiwebview.dll: Edge WebView2 for Vcl.Edge (TWebView), from SC's sc_webview (dll\webview). x64 only.
# The WebView2 loader is linked in (WebView2LoaderStatic), so the DLL needs only the machine's WebView2 runtime.
# Archives (zip, zstd) open through MiniZip on zlib 1.3.1 and zstd 1.5.6's decoder - all in third_party, nothing is
# fetched. ..\build.ps1 builds it.
cmake_minimum_required(VERSION 3.20)
project(lumiwebview VERSION 2.1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")

set(TP "${CMAKE_CURRENT_SOURCE_DIR}/third_party")

add_library(lumiwebview_zlib STATIC
    ${TP}/zlib/adler32.c ${TP}/zlib/crc32.c ${TP}/zlib/inffast.c ${TP}/zlib/inflate.c ${TP}/zlib/inftrees.c
    ${TP}/zlib/zutil.c ${TP}/zlib/uncompr.c ${TP}/zlib/compress.c ${TP}/zlib/deflate.c ${TP}/zlib/trees.c)
target_include_directories(lumiwebview_zlib PUBLIC ${TP}/zlib)
target_compile_definitions(lumiwebview_zlib PRIVATE _CRT_SECURE_NO_WARNINGS)

add_library(lumiwebview SHARED
    src/WebViewLib.cpp
    src/WebViewContext.cpp
    src/ZipArchive.cpp
    ${TP}/zstd/zstddeclib.c
    ${TP}/minizip/unzip.c
    ${TP}/minizip/ioapi.c
    ${TP}/minizip/iowin32.c
    src/WebViewLib.def)

# the sources are UTF-8 without a BOM
target_compile_options(lumiwebview PRIVATE /utf-8)
target_include_directories(lumiwebview PRIVATE src "${TP}/WebView2/include" "${TP}/minizip" "${TP}/zstd")
target_link_libraries(lumiwebview PRIVATE "${TP}/WebView2/x64/WebView2LoaderStatic.lib" lumiwebview_zlib shlwapi ole32)
target_compile_definitions(lumiwebview PRIVATE WEBVIEWLIB_EXPORTS UNICODE _UNICODE)
