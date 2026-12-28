# SPDX-License-Identifier: MIT
# Clang targeting Windows uses the GNU driver here. Without explicit
# depfiles Ninja can reuse objects built against older kernel structures.
foreach(lang C CXX ASM)
    if(CMAKE_${lang}_COMPILER_ID MATCHES "Clang")
        set(CMAKE_DEPFILE_FLAGS_${lang} "-MD -MT <DEP_TARGET> -MF <DEP_FILE>")
    endif()
endforeach()

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 14)

# Invoke Homebrew lld-link directly, passing each target's <LINK_FLAGS>
set(CMAKE_C_LINK_EXECUTABLE
        "/opt/homebrew/opt/lld/bin/lld-link -nodefaultlib <LINK_FLAGS> -out:<TARGET> <OBJECTS> <LINK_LIBRARIES>"
)
set(CMAKE_CXX_LINK_EXECUTABLE
        "/opt/homebrew/opt/lld/bin/lld-link -nodefaultlib <LINK_FLAGS> -out:<TARGET> <OBJECTS> <LINK_LIBRARIES>"
)

set(CMAKE_ASM_FLAGS "--target=x86_64-unknown-windows")

set(COMMON_CFLAGS
        --target=x86_64-unknown-windows
        -ffreestanding
        -fno-stack-protector
        -mno-stack-arg-probe
        -fshort-wchar
        -mno-red-zone
)
# macOS ar/ranlib do not produce the COFF symbol index required by lld-link.
find_program(EFI64DOS_LIBRARIAN llvm-lib HINTS /opt/homebrew/opt/llvm/bin REQUIRED)
set(CMAKE_C_CREATE_STATIC_LIBRARY
    "${EFI64DOS_LIBRARIAN} -out:<TARGET> <OBJECTS>")

set(NEWLIB_DIR "/usr/local/efi64dos-newlib/x86_64-elf" CACHE PATH "EFI64-DOS Newlib target root")
set(NEWLIB_CLOCK_FEATURES _POSIX_TIMERS=200809L _POSIX_MONOTONIC_CLOCK=200809L)
# Preserve the command-line and QEMU paths when building through the container.
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}")
