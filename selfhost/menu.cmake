# SPDX-License-Identifier: MIT
set(kc /src/os/system/tools/kconfig/mconf)
set(kout /src/gen/tools/kconfig/mconf)
set(parser_outputs ${kout}/lexer.lex.c ${kout}/parser.tab.c ${kout}/parser.tab.h)
add_custom_command(OUTPUT ${parser_outputs}
    COMMAND /bin/sh.exe /src/generators/prepare.sh parser
    DEPENDS /src/generators/prepare.sh ${kc}/lexer.l ${kc}/parser.y /usr/bin/bison.exe /usr/bin/flex.exe
    VERBATIM)
add_custom_target(parser DEPENDS ${parser_outputs})

# Bootstrap menuconfig before the user chooses which packages to build.
file(GLOB_RECURSE menu_src ${kc}/*.c)
file(GLOB_RECURSE menu_headers ${kc}/*.h)
add_custom_command(OUTPUT menuconfig.exe
    COMMAND /bin/tcc.exe -D__EFI64DOS__=1 -DKEY_RESIZE=0632 -D_GNU_SOURCE -U_MSC_VER -U_WIN32 -U_WIN64
        -I${kc} -I${kout} ${menu_src} /src/os/gnu/gnulib/src/pipes.c
        ${kout}/parser.tab.c ${kout}/lexer.lex.c /usr/lib64/libncurses.a -o menuconfig.exe
    DEPENDS ${menu_src} ${menu_headers} ${parser_outputs} /src/os/gnu/gnulib/src/pipes.c
            /usr/lib64/libncurses.a VERBATIM)
add_custom_target(mconf DEPENDS menuconfig.exe)
