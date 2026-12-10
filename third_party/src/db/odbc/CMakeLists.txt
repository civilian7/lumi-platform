cmake_minimum_required(VERSION 3.20)
project(sc_odbc VERSION 1.0.0 LANGUAGES C CXX)

# sc_odbc.dll: the ODBC driver (any ODBC data source, SQL Server among them) over the Windows ODBC driver manager.
# win64 only. Built by ..\build.ps1.

# the sources are UTF-8 without BOM (Korean comments); MSVC would read them as the ANSI code page (C4819)
if(MSVC)
    add_compile_options(/utf-8)
endif()

set(CMAKE_CXX_STANDARD 17)

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "sc_odbc: x64 only (configure with -A x64)")
endif()

add_library(sc_odbc SHARED
    sc_odbc.cpp
    sc_odbc_meta.cpp
    sc_odbc_util.cpp
    sc_odbc.def
)

target_link_libraries(sc_odbc PRIVATE odbc32 odbccp32)
target_compile_definitions(sc_odbc PRIVATE SC_ODBC_EXPORTS)
