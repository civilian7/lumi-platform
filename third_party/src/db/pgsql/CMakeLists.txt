cmake_minimum_required(VERSION 3.20)
project(sc_pgsql VERSION 1.0.0 LANGUAGES C CXX)

# sc_pgsql.dll: the PostgreSQL driver over libpq. win64 only. Built by ..\build.ps1.

# the sources are UTF-8 without BOM (Korean comments); MSVC would read them as the ANSI code page
if(MSVC)
    add_compile_options(/utf-8)
endif()

set(CMAKE_CXX_STANDARD 17)

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "sc_pgsql: x64 only (configure with -A x64)")
endif()

# libpq from vcpkg (classic mode, triplet x64-windows): LIBPQ_ROOT is <vcpkg>/installed/x64-windows.
#   Not a PostgreSQL server install: the client library must not depend on a server being installed.
set(LIBPQ_ROOT "" CACHE PATH "vcpkg's installed/x64-windows with libpq (vcpkg install libpq --triplet x64-windows)")
if(NOT EXISTS "${LIBPQ_ROOT}/include/libpq-fe.h" OR NOT EXISTS "${LIBPQ_ROOT}/lib/libpq.lib")
    message(FATAL_ERROR "sc_pgsql: libpq not found in LIBPQ_ROOT='${LIBPQ_ROOT}'. "
        "Install it with: vcpkg install libpq --triplet x64-windows, and pass -DLIBPQ_ROOT=<vcpkg>/installed/x64-windows")
endif()

add_library(sc_pgsql SHARED
    sc_pgsql.cpp
    sc_pgsql_meta.cpp
    sc_pgsql_util.cpp
    sc_pgsql.def
)

target_include_directories(sc_pgsql PRIVATE "${LIBPQ_ROOT}/include")
target_link_libraries(sc_pgsql PRIVATE "${LIBPQ_ROOT}/lib/libpq.lib")
target_compile_definitions(sc_pgsql PRIVATE SC_PGSQL_EXPORTS)
