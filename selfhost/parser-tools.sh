#!/bin/sh
# SPDX-License-Identifier: MIT
# Cross-build the upstream generators for the guest's Linux x86-64 personality.
set -eu
cd "$(dirname "$0")/../.."
root=$PWD
dest=$1
sysroot=$2
tmp=$(mktemp -d /tmp/edos-parser.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
ln -s "$root" "$tmp/src"
ln -s "$sysroot" "$tmp/sysroot"
ln -s "$dest" "$tmp/stage"
cd "$tmp"
cat >cc <<'CC'
#!/bin/sh
base=$(dirname "$0")/sysroot
case " $* " in
    *" -c "*|*" -E "*|*" -S "*) ;;
    *) set -- "$@" "$base/lib/crt1.o" -L"$base/lib" -lc ;;
esac
exec clang --target=x86_64-linux-musl -fuse-ld=lld -Wno-unused-command-line-argument --sysroot="$base" -nostdlibinc -nostdlib -fPIC -static-pie -idirafter "$base/include" "$@"
CC
chmod +x cc
export CC="$tmp/cc" CFLAGS="-O2 -Dposix_spawn_file_actions_addchdir=posix_spawn_file_actions_addchdir_np" AR=llvm-ar RANLIB=llvm-ranlib
export ac_cv_path_M4=/usr/bin/m4.exe
export ac_cv_func_malloc_0_nonnull=yes ac_cv_func_realloc_0_nonnull=yes
for tool in bison flex; do
    src=src/flex
    if [ "$tool" = bison ];then src=src/gnu/bison;fi
    mkdir "$tool"
    cd "$tool"
    "$tmp/$src/upstream/configure" --host=x86_64-linux-musl --prefix=/usr --disable-nls --disable-shared
    if [ "$tool" = flex ]; then
        # The distribution scanner avoids running a guest stage1flex on the host.
        cp "$tmp/$src/upstream/src/scan.c" src/stage1scan.c
        make -C src -o stage1scan.c -j6 flex
    else
        make -j6
    fi
    mkdir -p "$tmp/stage/usr/bin" "$tmp/stage/usr/share/licenses/$tool"
    cp "src/$tool" "$tmp/stage/usr/bin/$tool.exe"
    cp "$tmp/$src/upstream/COPYING" "$tmp/stage/usr/share/licenses/$tool/"
    if [ "$tool" = bison ];then make install-dist_pkgdataDATA install-dist_skeletonsDATA install-dist_m4sugarDATA install-dist_xsltDATA DESTDIR="$tmp/stage";fi
    cd ..
done
