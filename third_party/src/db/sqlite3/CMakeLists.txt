cmake_minimum_required(VERSION 3.20)
project(sc_sqlite3 VERSION 1.0.0 LANGUAGES C CXX)

# sc_sqlite3.dll: SQLite3 Multiple Ciphers (SQLite with encryption) + sqlite-vec + FTS5 tokenizers (icu, mecab-ko),
# behind the sc_sqlite3 C API (sc_sqlite3.h / .def). win64 only. Built by ..\build.ps1.

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# the sources are UTF-8 without BOM (Korean comments); MSVC would read them as the ANSI code page
if(MSVC)
    add_compile_options(/utf-8)
endif()

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "sc_sqlite3: x64 only (configure with -A x64)")
endif()

# ---------- SQLite3 Multiple Ciphers amalgamation (C) ----------
# SQLite3MC 2.5.1 (SQLite 3.53.4): one amalgamation, the cipher sources are inside it.
# sqlite-vec.c (v0.1.9): vector search (vec0 virtual table + vec_* functions), linked statically (SQLITE_CORE);
#   DllMain registers it for every connection with sqlite3_auto_extension(sqlite3_vec_init).
add_library(sqlite3_obj OBJECT sqlite3mc_amalgamation.c dbdata.c sqlite3recover.c sqlite-vec.c fts5_icu.c)
target_include_directories(sqlite3_obj PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
target_compile_definitions(sqlite3_obj PRIVATE
    SQLITE_ENABLE_FTS5=1
    SQLITE_ENABLE_JSON1=1
    SQLITE_ENABLE_RTREE=1
    SQLITE_ENABLE_COLUMN_METADATA=1
    SQLITE_ENABLE_DBSTAT_VTAB=1
    SQLITE_ENABLE_STMTVTAB=1
    SQLITE_ENABLE_MATH_FUNCTIONS=1
    SQLITE_DQS=0
    SQLITE_DEFAULT_WAL_SYNCHRONOUS=1
    SQLITE_DEFAULT_MEMSTATUS=0
    SQLITE_MAX_EXPR_DEPTH=256
    SQLITE_THREADSAFE=2
    SQLITE_OMIT_DEPRECATED=1
    SQLITE_HAS_CODEC=1
    CODEC_TYPE=CODEC_TYPE_CHACHA20
    SQLITE3MC_USE_RAND_S=1
)
# sqlite-vec.c as SQLITE_CORE: sqlite3_vec_init stays a static symbol (no dllexport)
set_source_files_properties(sqlite-vec.c PROPERTIES COMPILE_DEFINITIONS "SQLITE_CORE=1;SQLITE_VEC_STATIC=1")
# the amalgamation's warnings
target_compile_options(sqlite3_obj PRIVATE /W0)

# ---------- the DLL (C++) ----------
# fts5_mecab.cpp: mecab-ko Korean morphological FTS5 tokenizer, linked with mecab/libmecab_static.a (prebuilt from
#   mecab-ko-msvc, see mecab/README.md). The dictionary (mecab-ko-dic, ~330 MB) is not in the DLL; without it the
#   tokenizer falls back.
add_library(sc_sqlite3 SHARED
    sc_sqlite3.cpp
    sc_sqlite3_meta.cpp
    sc_sqlite3_util.cpp
    sc_sqlite3_vtab.cpp
    fts5_mecab.cpp
    sc_sqlite3.h
    sc_sqlite3_internal.h
    sc_sqlite3.def
    $<TARGET_OBJECTS:sqlite3_obj>
)

target_include_directories(sc_sqlite3 PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}
    ${CMAKE_CURRENT_SOURCE_DIR}/mecab
)

target_compile_definitions(sc_sqlite3 PRIVATE
    SC_SQLITE3_EXPORTS
    UNICODE
    _UNICODE
    SQLITE_CORE=1   # engine linked in: sqlite-vec.h uses sqlite3.h, not sqlite3ext.h
)

# icu.lib: the Windows SDK's system ICU (icu.dll, Windows 10 1903+) for the FTS5 icu tokenizer
target_link_libraries(sc_sqlite3 PRIVATE
    shlwapi
    icu
    ${CMAKE_CURRENT_SOURCE_DIR}/mecab/libmecab_static.a
)
