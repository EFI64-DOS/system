#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Resolve the workspace Kconfig and emit a typed, data-only CMake input."""
import argparse
import os
from pathlib import Path
import sys
import kconfiglib as kc

system = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('action', choices=['menuconfig','pymenuconfig','defconfig','olddefconfig','savedefconfig','resolve'])
parser.add_argument('--config', type=Path, default=system/'.config')
parser.add_argument('--defaults', type=Path, default=system/'configs/default_defconfig')
parser.add_argument('--output', type=Path)
args = parser.parse_args()
cfg = args.config.resolve()
os.environ.update(srctree=str(system.parent), KCONFIG_CONFIG=str(cfg))
k = kc.Kconfig('system/Kconfig')
if args.action == 'defconfig' or not cfg.exists():
    if args.action == 'resolve':
        sys.exit(f'Missing configuration {cfg}. Run make -C system defconfig first.')
    print(k.load_config(str(args.defaults.resolve())))
else:
    print(k.load_config(str(cfg)))
if args.action in ('menuconfig','pymenuconfig'):
    cfg.parent.mkdir(parents=True, exist_ok=True)
    if not cfg.exists() and args.defaults.name != 'default_defconfig':
        k.write_config(str(cfg))
    if args.action == "menuconfig":
        import classic
        sys.exit(classic.run(system, cfg))
    import menuconfig
    menuconfig.menuconfig(k)
elif args.action == 'savedefconfig':
    print(k.write_min_config(str(args.output or 'defconfig')))
elif args.action == 'resolve':
    # The caller reads this as JSON. No user strings become CMake code.
    import json
    values = {}
    for sym in k.unique_defined_syms:
        if sym.type == kc.BOOL:
            values[sym.name] = sym.str_value == 'y'
        elif sym.type == kc.STRING:
            values[sym.name] = sym.str_value
        elif sym.type == kc.INT:
            values[sym.name] = int(sym.str_value)
    data = json.dumps(dict(values=values, inputs=k.kconfig_filenames), indent=2)
    if not args.output.exists() or args.output.read_text()!=data:
        args.output.write_text(data)
else:
    cfg.parent.mkdir(parents=True, exist_ok=True)
    print(k.write_config(str(cfg)))
