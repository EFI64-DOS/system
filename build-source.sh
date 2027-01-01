#!/bin/sh
# SPDX-License-Identifier: MIT
# Configure and build a source image from a flat EFI64-DOS workspace.
set -eu

system_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
workspace_dir=$(dirname "$system_dir")
umbrella_dir="$workspace_dir/efi64-dos"

command -v git >/dev/null 2>&1 || { echo 'Git is required to fetch source repositories.' >&2; exit 1; }
command -v cmake >/dev/null 2>&1 || { echo 'CMake is required to build EFI64-DOS.' >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo 'Python 3 is required for menuconfig.' >&2; exit 1; }

if [ ! -f "$umbrella_dir/.gitmodules" ]; then
    if [ -e "$umbrella_dir" ]; then
        echo "Missing $umbrella_dir/.gitmodules. Repair the umbrella checkout before building." >&2
        exit 1
    fi
    git clone --depth 1 https://github.com/EFI64-DOS/efi64-dos.git "$umbrella_dir"
fi

# Read the organization's submodule inventory. Keep a flat workspace so the
# existing CMake paths and Kconfig source directives resolve unchanged.
git -C "$umbrella_dir" config --file .gitmodules --get-regexp '^submodule\..*\.path$' |
while IFS=' ' read -r key relative_path; do
    case "$relative_path" in
        ''|/*|*../*|../*|*/*) echo "Invalid repository path $relative_path" >&2; exit 1 ;;
        system) continue ;;
    esac
    destination="$workspace_dir/$relative_path"
    if [ -e "$destination" ]; then
        if [ ! -d "$destination" ] || [ -z "$(ls -A "$destination")" ]; then
            echo "Incomplete source directory $destination. Repair it before building." >&2
            exit 1
        fi
        continue
    fi
    url=$(git -C "$umbrella_dir" config --file .gitmodules --get "${key%.path}.url")
    echo "Fetching $relative_path"
    git clone --recurse-submodules "$url" "$destination"
done

make -C "$system_dir" menuconfig "$@"
make -C "$system_dir" image "$@"
