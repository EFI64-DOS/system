# Classic menuconfig

The C sources, lexer, parser, lxdialog and mconf-cfg.sh are from
[Linux v6.12 scripts/kconfig](https://github.com/torvalds/linux/tree/v6.12/scripts/kconfig).
The shared host headers come from [scripts/include](https://github.com/torvalds/linux/tree/v6.12/scripts/include)
at the same revision, adc218676eef25575469234709c2d87185ca223a.
See individual SPDX notices and [GPL-2.0](GPL-2.0).

EFI64-DOS adds build.sh and the launcher in ../classic.py. The launcher
expands optional workspace sources and caches the executable under
system/build/menuconfig. The guest build uses the same parser and lxdialog
sources with the EFI64-DOS ncurses port and GNU port pipe functions.
The EDOS build links the jump-key function directly because the COFF
importer does not resolve weak fallback aliases. Guest text consoles
use fixed dimensions and do not generate resize events. See
[guest builds](../../../selfhost/README.md).
