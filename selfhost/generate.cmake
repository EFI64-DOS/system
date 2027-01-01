# SPDX-License-Identifier: MIT
# Resolve prerequisites from the current guest tree on each configure pass.
set(gen /src/generators)
set(z /src/os/zlib/upstream)
function(generator job)
    add_custom_command(OUTPUT ${${job}_outputs}
        COMMAND /bin/sh.exe ${gen}/prepare.sh ${job} ${${job}_options}
        DEPENDS ${gen}/prepare.sh ${ARGN} VERBATIM)
    set(generated ${generated} ${${job}_outputs} PARENT_SCOPE)
endfunction()

include(menu.cmake)
set(generated ${parser_outputs})

set(zlib_options ${zconf_options})
set(zlib_outputs ${z}/zconf.h)
generator(zlib ${z}/configure ${z}/zconf.h.in ${z}/Makefile.in)
set(tar_outputs /src/gnu-tar.inc)
set(tar_src /src/os/gnu/tar/upstream/src)
generator(tar ${gen}/tar.pl ${tar_src}/create.c ${tar_src}/list.c ${tar_src}/suffix.c)

set(b /src/gen/gnu/bash/port/builtins)
set(builtin_table ${b}/builtins.c)
set(bash_outputs ${builtin_table} ${b}/builtext.h ${b}/pipesize.h)
file(GLOB definitions ${b}/*.def)
foreach(def IN LISTS definitions)
    file(STRINGS ${def} produces REGEX "^[$]PRODUCES [a-zA-Z0-9_]+[.]c")
    foreach(line IN LISTS produces)
        string(REGEX REPLACE "^[$]PRODUCES ([a-zA-Z0-9_]+[.]c).*" "\\1" name "${line}")
        list(APPEND bash_outputs ${b}/${name})
    endforeach()
endforeach()
list(REMOVE_DUPLICATES bash_outputs)
generator(bash ${gen}/bash.pl ${b}/mkbuiltins.c ${b}/Makefile.in ${definitions})

set(nc /src/os/ncurses/upstream)
if(EXISTS ${nc}/configure)
    set(ncurses_outputs lib_color.c target/ncurses_cfg.h target/curses.priv.h target/ncurses.h target/curses.h
        include/hashsize.h include/ncurses_def.h include/termcap.h include/term.h include/ncurses_dll.h include/unctrl.h
        ncurses/codes.c ncurses/comp_captab.c ncurses/comp_userdefs.c ncurses/expanded.c ncurses/init_keytry.h
        ncurses/lib_gen.c ncurses/lib_keyname.c ncurses/names.c ncurses/unctrl.c)
    list(TRANSFORM ncurses_outputs PREPEND /src/gen/ncurses/generated/)
    file(GLOB_RECURSE scripts ${nc}/*.sh ${nc}/*.awk ${nc}/*.in)
    generator(ncurses ${scripts} ${gen}/ncurses.pl ${nc}/configure ${nc}/config.sub ${nc}/include/Caps
        ${nc}/ncurses/curses.priv.h ${nc}/ncurses/base/lib_color.c)
endif()
if(EXISTS /src/gen/gui/pointer_b.png)
    file(GLOB images /src/gen/gui/*.png)
    set(cursors_outputs /src/gen/gui/gui_cursors.h)
    generator(cursors ${images} ${gen}/cursors.c ${zlib_outputs} ${z}/inflate.c ${z}/inftrees.c
        ${z}/inffast.c ${z}/zutil.c ${z}/crc32.c ${z}/adler32.c)
endif()
set(nasm /src/gen/nasm/src)
if(EXISTS ${nasm}/Makefile.in)
    set(nasm_outputs asm/directbl.c asm/directiv.h asm/pptok.c asm/pptok.h asm/tokens.h asm/tokhash.c
        asm/warnings_c.h config/config.h include/warnings.h macros/macros.c version.h x86/iflag.c
        x86/iflaggen.h x86/insnsa.c x86/insnsb.c x86/insnsi.h x86/insnsn.c x86/regflags.c
        x86/regs.c x86/regs.h x86/regvals.c)
    list(TRANSFORM nasm_outputs PREPEND "${nasm}/")
    file(GLOB_RECURSE scripts ${nasm}/*.pl ${nasm}/*.ph ${nasm}/*.mac ${nasm}/*.dat ${nasm}/*.m4 ${nasm}/*.pm)
    list(REMOVE_ITEM scripts ${nasm}/autoconf/aclocal.m4)
    generator(nasm ${scripts} ${gen}/nasm.pl ${gen}/compress.c ${zlib_outputs} ${nasm}/Makefile.in
        ${nasm}/configure.ac ${nasm}/version)
endif()
add_custom_target(generated DEPENDS ${generated})

