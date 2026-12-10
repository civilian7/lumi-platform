cmake_minimum_required(VERSION 3.20)
project(sc_oracle VERSION 1.0.0 LANGUAGES C CXX)

# sc_oracle.dll: the Oracle driver over OCI. win64 only. Built by ..\build.ps1.

# the sources are UTF-8 without BOM (Korean comments); MSVC would read them as the ANSI code page
if(MSVC)
    add_compile_options(/utf-8)
endif()

set(CMAKE_CXX_STANDARD 17)

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "sc_oracle: x64 only (configure with -A x64)")
endif()

# Oracle Instant Client SDK 23.26 (headers + oci.lib), in this tree (third_party/instantclient-sdk/x64; where it came
#   from and its terms: the README.md and SDK_LICENSE there). Only the SDK is needed to build - oci.dll is delay-loaded
#   and comes from the Instant Client installed on the machine that runs it. ORACLE_OCI_DIR can point at another copy
#   (the folder that holds sdk/).
if(DEFINED ENV{ORACLE_OCI_DIR})
    file(TO_CMAKE_PATH "$ENV{ORACLE_OCI_DIR}" OCI_DIR)
else()
    set(OCI_DIR "${CMAKE_CURRENT_LIST_DIR}/third_party/instantclient-sdk/x64")
endif()
if(NOT EXISTS "${OCI_DIR}/sdk/include/oci.h" OR NOT EXISTS "${OCI_DIR}/sdk/lib/msvc/oci.lib")
    message(FATAL_ERROR "sc_oracle: Oracle Instant Client SDK not found in '${OCI_DIR}' "
        "(see third_party/instantclient-sdk/README.md)")
endif()

add_library(sc_oracle SHARED
    sc_oracle.cpp
    sc_oracle_meta.cpp
    sc_oracle_lob.cpp
    sc_oracle_util.cpp
    sc_oracle.def
)

target_include_directories(sc_oracle PRIVATE "${OCI_DIR}/sdk/include")
target_link_libraries(sc_oracle PRIVATE "${OCI_DIR}/sdk/lib/msvc/oci.lib")
target_compile_definitions(sc_oracle PRIVATE SC_ORACLE_EXPORTS)

# oci.dll delay-loaded: sc_oracle.dll loads without an Instant Client; OCI binds at the first OCI call
if(MSVC)
    target_link_libraries(sc_oracle PRIVATE delayimp)
    target_link_options(sc_oracle PRIVATE "/DELAYLOAD:oci.dll")
endif()
