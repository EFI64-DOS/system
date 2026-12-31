#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
src=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"
cd "$1"
export HOSTCC=${HOSTCC:-cc} HOSTPKG_CONFIG=${HOSTPKG_CONFIG:-pkg-config}
sh "$src/mconf-cfg.sh" cflags libs
"${BISON:-bison}" -t -d -o parser.tab.c "$src/parser.y"
"${FLEX:-flex}" -o lexer.lex.c "$src/lexer.l"
$HOSTCC -O2 -I. -I"$src" $(cat cflags) "$src"/*.c "$src"/lxdialog/*.c \
    parser.tab.c lexer.lex.c $(cat libs) -o mconf
