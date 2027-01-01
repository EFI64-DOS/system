# SPDX-License-Identifier: MIT
SHELL := /bin/sh.exe
.DEFAULT_GOAL := image
JOBS ?= 2
.PHONY: help menuconfig image parser mconf newlib generated packages kernel shell base configure
help:
	@echo "make menuconfig   Edit /src/.config"
	@echo "make              Build /work/efi64dos.img (JOBS=2 by default)"
	@echo "make parser       Generate Kconfig parser and scanner"
	@echo "make newlib       Build kernel Newlib archives"
	@echo "make generated    Prepare all exported generated sources and headers"
	@echo "make packages     Build selected applications only"
	@echo "make configure    Generate Ninja rules in /work"
	@echo "make kernel, make shell, make base   Build individual targets"

menuconfig: mconf
	/work/menu/menuconfig.exe Kconfig

configure:
	/usr/bin/cmake -S /src -B /work -G Ninja -DCMAKE_MAKE_PROGRAM=/usr/bin/ninja

# Keep the configuration UI available even if .config is invalid.
parser mconf:
	/usr/bin/cmake -S /src -B /work/menu -DMENU_ONLY=ON -G Ninja -DCMAKE_MAKE_PROGRAM=/usr/bin/ninja
	/usr/bin/ninja -C /work/menu -j$(JOBS) $@

image newlib generated packages kernel shell base: configure
	/usr/bin/ninja -C /work -j$(JOBS) $@
