# SPDX-License-Identifier: MIT
# Guest-side source discovery. Paths are relative to the development disk.
include(newlib.cmake)
include(platform.cmake)
set(os /src/os)
set(arch ${os}/kernel/arch/x86_64)
set(platform -I${os}/kernel/common/include -I${os}/newlib/include -I${os}/emu2/include
    -I/src/sdk/include -I${arch}/include -I${os}/drivers/include -I${os}/shared/include
    -I/src/platform -I/src/platform/efi)
set(ip -I${os}/lwip/include -I${os}/lwip/upstream/src/include)
set(objects start_ap.obj)
add_custom_command(OUTPUT start_ap.obj
    COMMAND /bin/nasm.exe -f win64 ${arch}/kernel/start_ap.asm -o start_ap.obj
    DEPENDS ${arch}/kernel/start_ap.asm)
file(GLOB_RECURSE kh ${arch}/*.h ${os}/kernel/common/*.h ${os}/drivers/*.h
    ${os}/net/include/*.h ${os}/lwip/*.h ${os}/shared/include/*.h ${os}/emu2/*.h
    ${os}/efs/include/*.h ${os}/boot/include/*.h ${os}/newlib/include/*.h
    /src/platform/*.h /src/sdk/include/*.h ${os}/kernel/*.inc)
add_custom_command(OUTPUT kernel-headers COMMAND /bin/touch.exe kernel-headers DEPENDS ${kh})

function(kernel_units component)
    set(flags -DPBUF_POOL_SIZE=${cfg_LWIP_POOL})
    set(deps kernel-headers)
    if(component STREQUAL "kernel")
        list(APPEND flags -DEDOS_DIRECT_BOOT -DEDOS_NO_TLS ${network}
            -DEDOS_TMP_MIB=${cfg_TMPFS_MIB} -DEDOS_LOG_KIB=${cfg_LOG_KIB}
            -I${os}/efs/include -I${os}/installer/include -I${os}/net/include
            -I/src/gen/gui -I${os}/shadow/include -I${os}/libfuse/upstream/include)
        if(guest_fuse)
            list(APPEND flags -DEDOS_FUSE)
        endif()
        if(guest_ntfs)
            list(APPEND flags -DEDOS_NTFS)
        endif()
        list(APPEND flags ${platform} -I${os}/zlib/upstream ${ip})
        list(APPEND deps ${os}/zlib/upstream/zconf.h ${os}/efs/src/journal.inc)
    elseif(component STREQUAL "drivers")
        set(bus ${os}/drivers/sys)
        list(APPEND flags -I${bus} -I${bus}/cam/scsi -I${bus}/net -I${os}/net/include
            -I${os}/lwip/include ${platform})
    elseif(component STREQUAL "lwip")
        list(APPEND flags ${ip} -I${os}/net/include ${platform} ${clock_features} -O2)
    elseif(component STREQUAL "emu2")
        list(APPEND flags -DTRACE_DOSX=0 ${platform})
    elseif(component STREQUAL "zlib")
        list(APPEND flags -I${os}/zlib/upstream ${platform})
        list(APPEND deps ${os}/zlib/upstream/zconf.h)
    elseif(component STREQUAL "printf")
        list(APPEND flags -D_COMPILING_NEWLIB -D__sbprintf=__sbprintf_float
            ${clock_features} -I/src/sdk/include)
        list(APPEND deps newlib-headers)
    endif()
    foreach(src IN LISTS ARGN)
        file(RELATIVE_PATH id /src ${src})
        string(REPLACE "/" "-" obj "${id}.obj")
        set(options)
        if(src MATCHES "/(clock|ntp|account|user|user_wait|proc|forcedeth)[.]c$")
            list(APPEND options ${clock_features})
        endif()
        if(src MATCHES "/(fs|account|offline_hash|efs|basic_io|cpu|video|voodoo3|dos)[.]c$")
            list(APPEND options -O2)
        elseif(src MATCHES "/(jit|dis)[.]c$")
            list(APPEND options -Os)
        elseif(src MATCHES "/zutil[.]c$")
            list(APPEND options -DZ_SOLO)
        endif()
        add_custom_command(OUTPUT ${obj} COMMAND ${kernel_cc} ${flags} ${options}
            ${compiler_headers} -c ${src} -o ${obj} DEPENDS ${src} ${deps} VERBATIM)
        list(APPEND objects ${obj})
    endforeach()
    set(objects ${objects} PARENT_SCOPE)
endfunction()

file(GLOB_RECURSE core ${arch}/*.c ${arch}/*.S ${os}/kernel/common/*.c)
file(GLOB_RECURSE devices ${os}/drivers/sys/*.c)
list(FILTER devices EXCLUDE REGEX "/firewire/")
file(GLOB emu ${os}/emu2/upstream/src/*.c)
file(GLOB lw ${os}/lwip/upstream/src/core/*.c ${os}/lwip/upstream/src/core/ipv[46]/*.c)
list(FILTER lw EXCLUDE REGEX "/(altcp[^/]*|ipv4/autoip|ipv4/igmp|ipv4/ip4_frag)[.]c$")
set(shadow /src/gen/shadow/port/lib)
kernel_units(printf ${nl}/libc/stdio/vfprintf.c)
kernel_units(emu2 ${os}/emu2/src/jit.c ${emu})
set(zsources)
foreach(unit adler32 compress crc32 deflate infback inffast inflate inftrees trees uncompr zutil)
    list(APPEND zsources ${os}/zlib/upstream/${unit}.c)
endforeach()
kernel_units(zlib ${zsources})
kernel_units(drivers ${devices})
kernel_units(lwip ${os}/lwip/src/port.c ${lw} ${os}/lwip/upstream/src/netif/ethernet.c)
kernel_units(kernel ${core} ${os}/efs/src/efs.c ${os}/net/src/command.c
    ${shadow}/shadow/passwd/sgetpwent.c ${shadow}/shadow/shadow/sgetspent.c
    ${shadow}/chkname.c ${shadow}/isexpired.c)
list(APPEND objects kernel-libc.a kernel-libm.a)
string(REPLACE ";" "\n" inputs "${objects}")
file(CONFIGURE OUTPUT objects.rsp CONTENT "@inputs@\n" @ONLY)
