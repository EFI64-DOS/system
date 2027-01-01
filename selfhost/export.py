#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Stage source trees, port adaptations and SDK headers. Guest CMake owns the graph."""
import json
import os
from pathlib import Path
from shutil import copy2
import sys

here = Path(__file__).resolve().parent
root = here.parents[1]
build = Path(sys.argv[1]).resolve()
dest = Path(sys.argv[2]).resolve()/'src'
dest.mkdir(parents=True, exist_ok=False)
settings = json.loads((build/'source-config.json').read_text())['values']
sdk = Path(next(line.split('=',1)[1] for line in (build/'CMakeCache.txt').read_text().splitlines()
                if line.startswith('NEWLIB_DIR:')))
full = all(settings.get(k) for k in ('NASM','GUI','FUSE','NTFS_3G'))

def stage(path, name=None):
    target = dest/(name or ('os/'+path.relative_to(root).as_posix()))
    target.parent.mkdir(parents=True, exist_ok=True)
    copy2(path, target)

def tree(base, target, recurse=True, extensions=('.c','.h','.inc','.S','.asm','.def','.cat')):
    for f in (base.rglob('*') if recurse else base.glob('*')):
        rel = f.relative_to(base)
        if f.is_file() and f.suffix in extensions and not any(p in rel.parts for p in ('.git','CMakeFiles')):
            stage(f, target+'/'+str(rel))

for folder in ('kernel/arch/x86_64 kernel/common drivers/sys drivers/include shared/include boot/include boot/src '
               'emu2/include emu2/src emu2/upstream/src efs/include efs/src net/src net/include lwip/include lwip/src '
               'lwip/upstream/src/include lwip/upstream/src/core installer/include ncurses/src shadow/include shadow/src '
               'newlib/include system/utils gnu/bash/src gnu/gnulib/src gnu/gnulib/include gnu/coreutils/include '
               'gnu/coreutils/ls gnu/coreutils/src gnu/paxutils/src gnu/tar/src runit/src runit/include '
               'musl-libc/runtime musl-libc/internal musl-libc/upstream/src/termios zlib/upstream system/tools/kconfig/mconf').split():
    tree(root/folder, 'os/'+folder)
for folder in 'libc/ctype libc/errno libc/locale libc/reent libc/search libc/signal libc/stdio libc/stdlib libc/string libc/time libm/common'.split():
    sub = root/'newlib/upstream/newlib'/folder
    tree(sub,'os/'+str(sub.relative_to(root)),False)
for folder in 'gnu/coreutils/upstream/src gnu/gnulib/upstream/lib gnu/paxutils/upstream/paxlib'.split():
    tree(root/folder,'os/'+folder,False)
for sub in ('gnu/bash/port','gnu/gnulib','gnu/coreutils','shadow/port/lib','musl-libc/edos/src','musl-libc/edos/internal'):
    tree(build/sub,'gen/'+sub)
for f in ('gnu/coreutils/commands.txt','gnu/bash/sources.cmake','gnu/paxutils/paxbuf.cmake','gnu/automake/gzip.c',
          'lwip/upstream/src/netif/ethernet.c','net/Kconfig','kernel/Kconfig','lwip/Kconfig',
          'runit/upstream/src/wait.h','runit/upstream/src/error.h','runit/upstream/src/wait_nohang.c',
          'runit/upstream/src/wait_pid.c','runit/etc/runit/1','runit/etc/runit/2','runit/etc/runit/3',
          'runit/etc/service/tty1/run','system/tools/kconfig/mconf/lexer.l','system/tools/kconfig/mconf/parser.y'):
    stage(root/f)
for f in ('runit.c','runsvdir.c'):
    stage(build/'runit/port/src'/f,'gen/runit/port/src/'+f)
for component in ('nano/include','nano/src','nano/upstream/src'):
    tree(root/'gnu'/component,'os/gnu/'+component)
stage(build/'musl-libc/edos/fenv.S','gen/musl-libc/edos/fenv.S')
if settings.get('FUSE'):
    tree(root/'libfuse/upstream/include','os/libfuse/upstream/include')
if full:
    for folder in ('gnu/make/upstream/src gui/include gui/src libfuse/src libfuse/upstream/include '
                   'libfuse/upstream/example libvterm/upstream/src libvterm/upstream/include '
                   'ntfs-3g/upstream/include ntfs-3g/upstream/libntfs-3g ntfs-3g/upstream/src '
                   'sudo/include sudo/src test/src musl-libc/upstream/src/regex musl-libc/upstream/src/termios').split():
        tree(root/folder,'os/'+folder)
    for folder in ('gnu/make','ntfs-3g'):
        tree(root/folder,'os/'+folder,False)
    for sub in ('gnu/make','libfuse/port','ntfs-3g','sudo/port'):
        tree(build/sub,'gen/'+sub)
    stage(build/'nasm/NASM-LICENSE.txt','data/0.txt')
    for i,f in enumerate(('LGPL2.txt','GPL2.txt'),1):
        stage(root/'libfuse/upstream'/f,f'data/{i}.txt')
    (dest/'gen/nasm/src').mkdir(parents=True)
    (dest/'gen/ncurses/generated').mkdir(parents=True)
for f in ('console_glyphs.h','gui_cursors.h'):
    if (build/'gui'/f).exists():
        stage(build/'gui'/f,'gen/gui/'+f)
tree(sdk/'include','sdk/include')
tree(Path('/usr/local/include/efi'),'platform/efi')
headers=build/'musl-libc/edos/include'
if not (headers/'stdio.h').is_file(): sys.exit('Missing guest libc headers')
for f in headers.rglob('*.h'):
    rel=f.relative_to(headers)
    if str(rel) not in ('curses.h','edos.h','dlfcn.h','edos_tls.h','edos_syscall.h','efi64dos.h','os_api.h','account.h'):
        stage(f,'../usr/include/'+str(rel))
tree(here/'compiler','compiler')
stage(here/'syscall.h','init/syscall.h')
stage(root/'musl-libc/runtime/crt0.S','command-entry.S')
stage(root/'tinycc/src/setjmp.S','command-jump.S')
for f in [*here.glob('*.cmake'),*here.glob('Kconfig*'),here/'CMakeLists.txt',here/'Makefile',here/'float-rounds.c',here/'repack.c']:
    stage(f,f.name)
if not full:
    (dest/'Kconfig.extra').write_text('config NANO_SOURCES\n    bool\n    default n\n')
(dest/'platform.cmake').write_text(
    f"set(guest_fuse {int(bool(settings.get('FUSE')))})\n"
    f"set(guest_ntfs {int(bool(settings.get('NTFS_3G')))})\n")
from generate import export_generators
export_generators(root,dest,stage)
sys.path.insert(0,str(here.parent/'tools/kconfig'))
import kconfiglib
os.environ['srctree']=str(dest)
menu=kconfiglib.Kconfig('Kconfig')
for key in ('TMPFS_MIB','LOG_KIB','LWIP_POOL','DHCP_ON_BOOT'):
    value=settings[key]
    menu.syms[key].set_value(('y' if value else 'n') if isinstance(value,bool) else str(value))
menu.write_config(str(dest/'.config'))
for f in dest.rglob('*'):
    if f.suffix.lower() in ('.obj','.o','.a','.lib','.dynll','.exe'):
        sys.exit(f'Unexpected binary in source tree: {f}')
print('Staged guest sources in',dest)
