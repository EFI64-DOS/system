#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
cd "$(dirname "$0")/../.."
bootstrap=${1:-system/build/bootstrap}
gcc=${2:-build/guest-gcc}
overlay=$(mktemp -d "$PWD/build/selfroot.XXXXXX")
echo "Guest overlay $overlay"
# Port adaptations and SDK headers come from the configured bootstrap.
# Do not require a populated Ninja database or an already linked kernel.
python3 -B system/selfhost/parser-sources.py
cmake --build "$bootstrap" --target linux-runtime -j "${JOBS:-6}"
sh system/selfhost/parser-tools.sh "$overlay" "$(cd "$bootstrap" && pwd)/linux-ports/linuxmusl/installed"
python3 -B system/selfhost/export.py "$bootstrap" "$overlay"
mkdir -p "$overlay/usr/bin" "$overlay/usr/lib64"
cp build/guest-linker/usr/bin/lld-link.exe "$overlay/usr/bin/"
cp -R "$gcc/bin" "$overlay/"
cp -R "$gcc/usr/include" "$overlay/usr/"
cp "$gcc"/usr/lib64/libgcc.a "$gcc"/usr/lib64/libstdc++.a "$gcc"/usr/lib64/libedoscrt.a "$overlay/usr/lib64/"
cp system/selfhost/dev.config system/build/selfdev.config
make -C system image O=build/selfdev KCONFIG_CONFIG=build/selfdev.config JOBS="${JOBS:-6}" "CMAKE_ARGS=-DEFI64DOS_ROOTFS:PATH=../build/${overlay##*/}"
