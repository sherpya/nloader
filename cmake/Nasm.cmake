# Nasm.cmake - assemble .asm sources with NASM into .o files.
#
# Usage:
#   add_nasm_object(VAR SOURCE path/to/foo.asm [EXTRA_FLAGS -Dxxx ...])
# Sets VAR (in caller scope) to the absolute path of the produced object,
# which can be added to add_library/add_executable source lists.

find_program(NASM_EXECUTABLE NAMES nasm REQUIRED)

function(add_nasm_object OUT_VAR)
    cmake_parse_arguments(P "" "SOURCE" "EXTRA_FLAGS" ${ARGN})

    if(NOT P_SOURCE)
        message(FATAL_ERROR "add_nasm_object: SOURCE is required")
    endif()

    get_filename_component(_name ${P_SOURCE} NAME_WE)
    set(_out ${CMAKE_CURRENT_BINARY_DIR}/${_name}.nasm.o)

    set(_debug_flags -g)
    if(NLOADER_NASM_FORMAT MATCHES "^elf")
        list(APPEND _debug_flags -F dwarf)
    endif()

    add_custom_command(
        OUTPUT  ${_out}
        COMMAND ${NASM_EXECUTABLE}
                ${P_EXTRA_FLAGS}
                -I${CMAKE_SOURCE_DIR}/
                ${_debug_flags}
                -f ${NLOADER_NASM_FORMAT}
                -o ${_out} ${P_SOURCE}
        DEPENDS ${P_SOURCE} ${CMAKE_SOURCE_DIR}/asmdefs.inc
        COMMENT "NASM ${P_SOURCE}"
        VERBATIM)

    set(${OUT_VAR} ${_out} PARENT_SCOPE)
endfunction()
