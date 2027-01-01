# SPDX-License-Identifier: MIT
# Freestanding Newlib profile. Keep individual archive members so the linker
# can prefer kernel implementations of memory, string and system calls.
set(nl /src/os/newlib/upstream/newlib)
set(clock_features -D_POSIX_MONOTONIC_CLOCK=200809L -D_POSIX_TIMERS=200809L)
set(kernel_cc /bin/gcc.exe -fuse-ld=bfd -nostdinc -std=gnu11 -O1 -U_WIN32 -U_WIN64
    -D_MBCS -D__wchar_t=__newlib_wchar_t)
set(compiler_headers -I/src/compiler -I/usr/include/gcc -I/usr/include)
function(newlib_units archive directory)
    set(members ${${archive}_members})
    foreach(name IN LISTS ARGN)
        set(src ${nl}/${archive}/${directory}/${name}.c)
        set(obj ${archive}-${name}.obj)
        set(options)
        set(deps)
        if(name MATCHES "^(malloc|calloc|realloc|free)r$")
            set(options -UWIN32 -UWIN64 "-D_POINTER_INT=long long")
        elseif(name STREQUAL "strtoull")
            set(options -DULONG_LONG_MAX=ULLONG_MAX)
        elseif(name STREQUAL "iswspace_l")
            set(deps ${nl}/libc/ctype/categories.cat)
        endif()
        add_custom_command(OUTPUT ${obj}
            COMMAND ${kernel_cc} -fno-builtin -D_LIBC -D__STD_C=1 -D_gettimeofday=gettimeofday -D_COMPILING_NEWLIB ${clock_features}
                -I/src/sdk/include -I${nl}/libc/stdlib -I${nl}/libm/common
                ${compiler_headers} ${options} -c ${src} -o ${obj}
            DEPENDS ${src} ${deps} newlib-headers VERBATIM)
        list(APPEND members ${obj})
    endforeach()
    set(${archive}_members ${members} PARENT_SCOPE)
endfunction()
file(GLOB_RECURSE nl_headers ${nl}/*.h /src/sdk/include/*.h)
list(APPEND nl_headers ${nl}/libc/stdlib/_mallocr.c ${nl}/libc/stdio/vfprintf.c ${nl}/libc/stdio/vfscanf.c)
add_custom_command(OUTPUT newlib-headers COMMAND /bin/touch.exe newlib-headers DEPENDS ${nl_headers})
newlib_units(libm common s_fpclassify sf_fpclassify s_signbit sf_nan s_nan)
newlib_units(libc errno errno)
newlib_units(libc locale locale localeconv)
newlib_units(libc signal signal)
newlib_units(libc search qsort)
newlib_units(libc ctype ctype_ tolower toupper iswspace iswspace_l)
newlib_units(libc reent impure sbrkr openr signalr gettimeofdayr readr lseekr writer closer fstatr isattyr reent)
newlib_units(libc time gmtime_r lcltime_r mktime time gettzinfo tzlock tzset tzvars tzcalc_limits month_lengths tzset_r)
newlib_units(libc string memchr strcasecmp strcat strchr strcmp strcpy strcspn strdup strerror strlen
    strncasecmp strncmp strncpy strndup strnlen strpbrk strrchr strspn strstr strtok strtok_r strdup_r u_strerr strndup_r)
newlib_units(libc stdlib dtoa freer atexit atoi getenv setenv strtol strtoul strtoull mallocr mprec mlock
    __atexit getenv_r div setenv_r reallocr wcrtomb callocr wctomb_r mbtowc_r __call_atexit strtod
    mbrtowc envlock gdtoa-gethex gdtoa-hexnan)
newlib_units(libc stdio sprint_r ssprint_r ssputs_r sfputs_r findfp vfiprintf wsetup fflush fclose fdopen fgetc fileno fopen fprintf fputc fputs
    fread fscanf fseek ftell ftello fwrite getc printf putc putchar setvbuf snprintf sprintf sscanf vsnprintf
    stdio fwalk fvwrite fputwc makebuf flags rget refill vfscanf fseeko wbuf svfprintf svfscanf sccl ungetc
    svfiprintf svfiscanf siscanf)
add_custom_command(OUTPUT float-rounds.obj COMMAND ${kernel_cc} -c /src/float-rounds.c -o float-rounds.obj
    DEPENDS /src/float-rounds.c VERBATIM)
list(APPEND libm_members float-rounds.obj)
foreach(archive libc libm)
    add_custom_command(OUTPUT kernel-${archive}.a
        COMMAND /bin/ar.exe rcs kernel-${archive}.tmp ${${archive}_members}
        COMMAND /bin/mv.exe kernel-${archive}.tmp kernel-${archive}.a
        DEPENDS ${${archive}_members} VERBATIM)
endforeach()
add_custom_target(newlib DEPENDS kernel-libc.a kernel-libm.a)
