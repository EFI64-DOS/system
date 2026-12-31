#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
cd "$(dirname "$0")/../.."
bootstrap=${1:-system/build/min}
gcc=${2:-build/guest-gcc}
overlay=$(mktemp -d "$PWD/build/selfroot.XXXXXX")
echo "Guest overlay $overlay"
# A bootstrap profile can omit commands from its own disk. Export the full
# compilation database for the core menu even in that case.
cmake --build "$bootstrap" --target bootdisk gnu_commands commands_runtime user_zlib -j "${JOBS:-6}"
python3 -B system/selfhost/export.py "$bootstrap" "$overlay"
mkdir -p "$overlay/usr/bin" "$overlay/usr/lib64"
cp build/guest-linker/usr/bin/lld-link.exe "$overlay/usr/bin/"
cp -R "$gcc/bin" "$overlay/"
cp -R "$gcc/usr/include" "$overlay/usr/"
cp "$gcc"/usr/lib64/libgcc.a "$gcc"/usr/lib64/libstdc++.a "$gcc"/usr/lib64/libedoscrt.a "$overlay/usr/lib64/"
cp system/selfhost/dev.config system/build/selfdev.config
make -C system image O=build/selfdev KCONFIG_CONFIG=build/selfdev.config JOBS="${JOBS:-6}" "CMAKE_ARGS=-DEFI64DOS_ROOTFS:PATH=../build/${overlay##*/}"
