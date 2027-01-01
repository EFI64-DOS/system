# SPDX-License-Identifier: MIT
include(compile.cmake)
file(STRINGS os/gnu/coreutils/commands.txt core_commands)
list(APPEND core_commands chmod)
set(core_flags -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1
    -I/src/os/gnu/coreutils/include -I/src/os/gnu/coreutils/upstream/src
    -I/src/os/gnu/gnulib/include -I/src/os/gnu/gnulib/upstream/lib)
foreach(app IN LISTS core_commands)
    string(TOUPPER "${app}" key)
    if(NOT pkg_${key} OR app MATCHES "^(ls|nproc|chmod)$")
        continue()
    endif()
    if(app MATCHES "^(dir|vdir)$")
        set(alias_flags -D__EDOS__=1 -D__EFI64DOS__=1)
        if(app STREQUAL "vdir")
            list(APPEND alias_flags -DEDOS_VDIR=1)
        endif()
        compile_units(objects_${app} gcc FLAGS ${alias_flags} DEPENDS port_headers SOURCES
            os/gnu/coreutils/src/ls_alias.c)
        continue()
    endif()
    set(src "${app}")
    if(app STREQUAL "arch")
        set(src uname)
    elseif(app STREQUAL "false")
        set(src true)
    endif()
    set(files gen/gnu/coreutils/${src}.c)
    if(EXISTS /src/gen/gnu/coreutils/mode-${app}.c)
        list(APPEND files gen/gnu/coreutils/mode-${app}.c)
    endif()
    set(std -std=gnu11)
    if(app STREQUAL "head")
        set(std -std=gnu23)
    endif()
    compile_units(objects_${app} gcc FLAGS ${core_flags} ${std} DEPENDS port_headers SOURCES ${files})
endforeach()
set(ls_flags -DEDOS_DIR_DOT_ENTRIES=1 -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gnu/coreutils/ls/. -I/src/gen/gnu/coreutils/ls -I/src/os/gnu/coreutils/upstream/src -I/src/os/gnu/gnulib/include -I/src/os/gnu/gnulib/upstream/lib -std=gnu23)
if(pkg_LS)
    compile_units(objects_ls gcc FLAGS ${ls_flags} DEPENDS port_headers SOURCES
        gen/gnu/coreutils/ls/ls.c os/gnu/coreutils/upstream/src/ls-ls.c os/gnu/coreutils/ls/port.c
        os/gnu/gnulib/src/posix.c os/gnu/gnulib/upstream/lib/filemode.c
        os/gnu/gnulib/upstream/lib/filevercmp.c os/gnu/gnulib/upstream/lib/mpsort.c
        os/gnu/gnulib/upstream/lib/human.c os/gnu/gnulib/upstream/lib/hash.c
        os/gnu/gnulib/upstream/lib/next-prime.c os/gnu/gnulib/upstream/lib/obstack.c
        os/gnu/gnulib/upstream/lib/exitfail.c os/gnu/gnulib/upstream/lib/quotearg.c
        os/gnu/gnulib/upstream/lib/argmatch.c os/gnu/gnulib/upstream/lib/xstrtoumax.c
        os/gnu/gnulib/upstream/lib/mbswidth.c os/gnu/gnulib/upstream/lib/nstrftime.c)
endif()
set(nproc_flags -DHAVE_SCHED_GETAFFINITY_LIKE_GLIBC=1 "-D_GL_INLINE=static inline" -D_GL_INLINE_HEADER_BEGIN= -D_GL_INLINE_HEADER_END= -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gnu/coreutils/include -I/src/os/gnu/coreutils/upstream/src -I/src/os/gnu/gnulib/include -I/src/os/gnu/gnulib/upstream/lib -std=gnu23)
if(pkg_NPROC)
    compile_units(objects_nproc gcc FLAGS ${nproc_flags} DEPENDS port_headers SOURCES
        gen/gnu/coreutils/nproc.c os/gnu/gnulib/upstream/lib/nproc.c)
endif()
set(chmod_flags -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gnu/gnulib/include -I/src/os/gnu/gnulib/upstream/lib -std=gnu11)
if(pkg_CHMOD)
    compile_units(objects_chmod gcc FLAGS ${chmod_flags} DEPENDS port_headers SOURCES
        os/gnu/coreutils/src/chmod.c os/gnu/gnulib/src/posix.c)
endif()
