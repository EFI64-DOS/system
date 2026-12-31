# SPDX-License-Identifier: MIT
SHELL := /bin/sh.exe
.DEFAULT_GOAL := image
JOBS ?= 2
.PHONY: help menuconfig image packages kernel shell base configure
help:
	@echo "make menuconfig   Edit /src/.config"
	@echo "make              Build /work/efi64dos.img (JOBS=2 by default)"
	@echo "make packages     Build selected applications only"
	@echo "make configure    Generate Ninja rules in /work"
	@echo "make kernel, make shell, make base   Build individual targets"

menuconfig:
	/bin/mconf.exe Kconfig

configure:
	/usr/bin/cmake -S /src -B /work -G Ninja -DCMAKE_MAKE_PROGRAM=/usr/bin/ninja

image packages kernel shell base: configure
	/usr/bin/ninja -C /work -j$(JOBS) $@
