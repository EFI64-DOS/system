# SPDX-License-Identifier: MIT
# Run here or use make -C system from the workspace.
.DEFAULT_GOAL := image
O ?= build/source
KCONFIG_CONFIG ?= .config
CONFIG_PATH = $(if $(filter /%,$(firstword $(KCONFIG_CONFIG))),,$(CURDIR)/)$(KCONFIG_CONFIG)
JOBS ?= 4
PROFILE ?= default
PYTHON ?= python3
export PATH := /opt/homebrew/opt/llvm/bin:/Applications/CLion.app/Contents/bin/ninja/mac/aarch64:$(PATH)
KCONF = $(PYTHON) -B tools/kconfig/configure.py --config "$(KCONFIG_CONFIG)" --defaults "configs/$(PROFILE)_defconfig"

.PHONY: packages distfiles image menuconfig pymenuconfig defconfig olddefconfig savedefconfig configure
distfiles: configure
	cmake --build "$(O)" --target distfiles
packages: configure
	cmake --build "$(O)" --target packages -j "$(JOBS)"
image: configure
	cmake --build "$(O)" --target bootdisk -j "$(JOBS)"
configure: olddefconfig
	cmake -S . -B "$(O)" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$(CURDIR)/x86_64-efi-toolchain.cmake" \
	    -DCMAKE_BUILD_TYPE=Debug -DEFI64DOS_CONFIG:FILEPATH="$(CONFIG_PATH)" $(CMAKE_ARGS)
menuconfig pymenuconfig defconfig olddefconfig savedefconfig:
	$(KCONF) $@
