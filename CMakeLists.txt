cmake_minimum_required(VERSION 3.20)
project(nloader C)

list(APPEND CMAKE_MODULE_PATH ${CMAKE_SOURCE_DIR}/cmake)

include(Arch)      # NLOADER_ARCH + interface target nloader_arch
include(Nasm)      # add_nasm_object()
include(PeBlob)    # add_pe_blob()

# Allow targets in libs/ to reference top-level headers (nt_structs.h, nt_compat.h).
target_include_directories(nloader_arch INTERFACE ${CMAKE_SOURCE_DIR})

add_subdirectory(libs)

# stubs.asm trampolines for nloader/autochk; arch-dependent source.
if(NLOADER_ARCH STREQUAL "x86_64")
    add_nasm_object(STUBS_OBJ SOURCE ${CMAKE_SOURCE_DIR}/stubs_x64.asm)
else()
    add_nasm_object(STUBS_OBJ SOURCE ${CMAKE_SOURCE_DIR}/stubs.asm)
endif()
# Assemble the shared stubs once when nloader and autochk build in parallel.
add_custom_target(nloader_stubs DEPENDS ${STUBS_OBJ})

# All fake-DLL archives are pulled in with --whole-archive: their nl_export
# records (in their respective exports.c TUs) have no other references and
# would otherwise be GC'd by the linker.
set(FAKE_DLLS
    -Wl,--whole-archive
    ntdll_static
    bcd_static
    -Wl,--no-whole-archive)

# Main loader binary.
add_executable(nloader nloader.c loader.c ${STUBS_OBJ})
add_dependencies(nloader nloader_stubs)
target_link_libraries(nloader PRIVATE nloader_arch ${FAKE_DLLS})

# lznt1: standalone CLI built from the same source as the in-ntdll lznt1.c
# but with -DMAIN to expose its main().
add_executable(lznt1 ${CMAKE_SOURCE_DIR}/libs/ntdll/lznt1.c)
target_compile_definitions(lznt1 PRIVATE MAIN)
target_link_libraries(lznt1 PRIVATE nloader_arch)

# autochk: standalone build that embeds autochk.exe via objcopy + statically
# links the fake-DLL archives. Only built if the .exe is present in the tree.
if(EXISTS ${CMAKE_SOURCE_DIR}/autochk.exe)
    add_pe_blob(AUTOCHK_BLOB SOURCE ${CMAKE_SOURCE_DIR}/autochk.exe)
    add_executable(autochk autochk.c loader.c ${STUBS_OBJ} ${AUTOCHK_BLOB})
    add_dependencies(autochk nloader_stubs)
    target_link_libraries(autochk PRIVATE nloader_arch ${FAKE_DLLS})
endif()

# MinGW-only utility (mirrors common.mak:83).
if(MINGW)
    add_executable(volumeinfo volumeinfo.c)
    target_link_libraries(volumeinfo PRIVATE nloader_arch ntdll_static)
endif()

# disk.img: NTFS image used as the autochk target. Not part of `all`; build
# explicitly with `cmake --build . --target disk_img`.
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    add_custom_target(disk_img
        COMMAND dd if=/dev/zero of=${CMAKE_BINARY_DIR}/disk.img bs=1 count=0 seek=2072738304
        COMMAND env PATH=$ENV{PATH}:/sbin:/usr/sbin
                mkntfs -Ff -p 63 -L Native -H 255 -s 512 -S 63 ${CMAKE_BINARY_DIR}/disk.img
        BYPRODUCTS ${CMAKE_BINARY_DIR}/disk.img
        COMMENT "Creating disk.img via mkntfs"
        VERBATIM)
endif()
