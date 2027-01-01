#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
export PATH=/bin:/usr/bin SHELL=/bin/sh.exe CONFIG_SHELL=/bin/sh.exe
export CC=tcc CFLAGS=-I. BUILD_CC=tcc CPP=/bin/cpp.exe
export GREP=/bin/grep.exe EGREP='/bin/grep.exe -E' FGREP='/bin/grep.exe -F' SED=/bin/sed.exe AWK=/bin/gawk.exe
export ac_cv_path_GREP=/bin/grep.exe ac_cv_path_EGREP='/bin/grep.exe -E'
export AR=/bin/ar.exe RANLIB=/bin/ranlib.exe
gen=/src/generators
job=$1
shift
case "$job" in
    parser)
        out=/src/gen/tools/kconfig/mconf
        grammar=/src/os/system/tools/kconfig/mconf
        mkdir -p "$out"
        cd "$out"
        export M4=/usr/bin/m4.exe
        /usr/bin/bison.exe -t --defines=parser.tab.h -o parser.tab.c "$grammar/parser.y"
        /usr/bin/flex.exe -o lexer.lex.c "$grammar/lexer.l"
        test -s parser.tab.c && test -s parser.tab.h && test -s lexer.lex.c
        ;;
    zlib)
        cd /src/os/zlib/upstream
        SFLAGS=-I. sh configure --static "$@"
        test -s zconf.h
        ;;
    bash)
        cd /src/gen/gnu/bash/port/builtins
        tcc -DCROSS_COMPILING -I.. -I../include -I../lib mkbuiltins.c -o mkbuiltins.exe
        perl "$gen/bash.pl"
        ;;
    tar)
        cd /src/os/gnu/tar/upstream/src
        perl "$gen/tar.pl" >/src/gnu-tar.inc
        ;;
    cursors)
        cd /src/gen/gui
        z=/src/os/zlib/upstream
        tcc -I"$z" -DHAVE_UNISTD_H -U_WIN32 -U_WIN64 "$gen/cursors.c" \
            "$z/inflate.c" "$z/inftrees.c" "$z/inffast.c" "$z/zutil.c" \
            "$z/crc32.c" "$z/adler32.c" -o cursors.exe
        ./cursors.exe >gui_cursors.h.tmp
        mv gui_cursors.h.tmp gui_cursors.h
        ;;
    ncurses)
        cd /src/os/ncurses/upstream
        sh configure --build=x86_64-unknown-efi64dos --without-ada --without-cxx --without-cxx-binding --without-tests --without-progs --without-debug --disable-widec --disable-database --with-fallbacks=ansi --without-manpages --disable-ext-mouse --disable-home-terminfo --without-pthread --disable-sigwinch
        touch ncurses/fallback.c
        make -C include sources
        make -C ncurses sources
        out=/src/gen/ncurses/generated
        mkdir -p "$out/target" "$out/include" "$out/ncurses"
        perl "$gen/ncurses.pl" "$out"
        ;;
    nasm)
        cd /src/gen/nasm/src
        mkdir -p nsis doc
        aclocal --output=autoconf/aclocal.m4 -I autoconf/m4
        autoheader -B autoconf
        autoconf -B autoconf
        sh configure --build=x86_64-unknown-efi64dos --with-zlib
        tcc -I/src/os/zlib/upstream "$gen/compress.c" -lz -o compress.exe
        perl "$gen/nasm.pl"
        make -f tables.mk -j2 perlreq
        ;;
    *) exit 2 ;;
esac
