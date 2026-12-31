#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Export a direct kernel's source closure and guest Makefile generator inputs."""
from pathlib import Path
from shutil import copy2
import json,shlex,subprocess,sys
here=Path(__file__).resolve().parent
root=here.parents[1]
build=Path(sys.argv[1]).resolve()
dest=Path(sys.argv[2]).resolve()/'src'
settings=json.loads((build/'source-config.json').read_text())['values']
# Any direct build with an intact compiler dependency database can supply
# additional native applications. Only kernel and network defaults carry over.
cache={line.split(':',1)[0]:line.split('=',1)[1] for line in (build/'CMakeCache.txt').read_text().splitlines()
       if not line.startswith(('#','//')) and '=' in line}
sdk=Path(cache['NEWLIB_DIR'])
def ninja(*args):
    return subprocess.check_output([cache['CMAKE_MAKE_PROGRAM'],'-t',*args],cwd=build,text=True)
def relative(path):
    p=(build/path).resolve()
    for base,target in [(build,'gen'),(sdk,'sdk'),(root,'os'),(Path('/usr/local/include'),'platform')]:
        if p.is_relative_to(base): return Path(target)/p.relative_to(base)
    raise ValueError(f'unknown kernel input {p}')
def stage(f,to=None):
    p=dest/(relative(f) if to is None else to)
    p.parent.mkdir(parents=True,exist_ok=True)
    copy2(build/f,p)
    return '/src/'+p.relative_to(dest).as_posix()
commands=[shlex.split(s) for s in ninja('commands','KERNEL.EXE').splitlines()]
link=commands[-1]
objects=[a for a in link if a.endswith('.obj')]
deps={}
for group in ninja('deps').split('\n\n'):
    lines=group.splitlines()
    if lines: deps[lines[0].split(':')[0]]=[s.strip() for s in lines[1:]]
rules=[]
rsp=[]
for index,obj in enumerate(objects):
    out=f'k{index}.obj'
    rsp.append(out)
    if obj.endswith('start_ap.obj'):
        file=stage(root/'kernel/arch/x86_64/kernel/start_ap.asm')
        opts=['/bin/nasm.exe','-f','win64',file]
        files=[file]
    else:
        args=next(cmd for cmd in commands if '-o' in cmd and cmd[cmd.index('-o')+1]==obj)
        file=stage(args[args.index('-c')+1])
        files=[file]
        for path in deps[obj]:
            if '/lib/clang/' not in path and path!=args[args.index('-c')+1]:
                files.append(stage(path))
        opts=['/bin/gcc.exe','-fuse-ld=bfd','-nostdinc','-O1']
        for flag in args[1:args.index('-MD')]:
            if flag.startswith('-DEDOS_TMP_MIB='):
                opts.append('-DEDOS_TMP_MIB=${cfg_TMPFS_MIB}')
                opts.append('${network}')
            elif flag.startswith('-DEDOS_LOG_KIB='): opts.append('-DEDOS_LOG_KIB=${cfg_LOG_KIB}')
            elif flag.startswith('-DPBUF_POOL_SIZE='): opts.append('-DPBUF_POOL_SIZE=${cfg_LWIP_POOL}')
            elif flag=='-DEDOS_MANUAL_NETWORK': continue
            elif flag.startswith('-I'): opts.append('-I/src/'+relative(flag[2:]).as_posix())
            elif flag.startswith(('-D','-U','-std=','-O')): opts.append(flag)
        opts+=['-I/src/compiler','-I/usr/include/gcc','-I/usr/include','-c',file]
    quote=lambda v:'"'+v.replace('\\','\\\\').replace('"','\\"')+'"'
    rules.append('add_custom_command(OUTPUT '+out+' COMMAND '+' '.join(opt if opt=='${network}' else quote(opt) for opt in opts)+
                 ' -o '+out+' DEPENDS '+' '.join(map(quote,files))+' VERBATIM)')
for lib in ['libc.a','libm.a']:
    rsp.append(stage(sdk/'lib'/lib))
for f in (sdk/'include').rglob('*'):
    if f.is_file(): stage(f)
headers=build/'musl-libc/edos/include'
if not (headers/'stdio.h').is_file(): sys.exit("Missing guest libc headers")
for f in headers.rglob('*'):
    if not f.is_file(): continue
    rel=f.relative_to(headers)
    if str(rel) in ('curses.h','edos.h','dlfcn.h','edos_tls.h','edos_syscall.h','efi64dos.h','os_api.h','account.h'): continue
    out=dest.parent/'usr/include'/rel
    out.parent.mkdir(parents=True,exist_ok=True)
    copy2(f,out)
for target in ('BOOTX64.EFI','LOGIN.EXE'):
    for cmd in ninja('commands',target).splitlines():
        args=shlex.split(cmd)
        if '-c' not in args or '-o' not in args: continue
        key=args[args.index('-o')+1]
        if key not in deps: continue
        for path in deps[key]:
            if '/lib/clang/' not in path and str(build) not in path:
                stage(path)
for f in ['runit.c','runsvdir.c']:
    stage(build/'runit/port/src'/f)
for f in ['src/platform.c','include/platform.h','include/haswaitp.h','upstream/src/wait.h',
          'upstream/src/error.h','upstream/src/wait_nohang.c','upstream/src/wait_pid.c',
          'etc/runit/1','etc/runit/2','etc/runit/3','etc/service/tty1/run']:
    stage(root/'runit'/f)
stage(root/'shared/include/init_journal.h')
stage(root/'shadow/src/pam.c')
stage(here/'syscall.h','init/syscall.h')
for h in (here/'compiler').glob('*.h'): stage(h,'compiler/'+h.name)
stage(here/'repack.c','repack.c')
for name in ('Makefile','Kconfig','settings.cmake','Kconfig.packages','Kconfig.libs','packages.cmake','options.cmake','CMakeLists.txt'):
    stage(here/name,name)
for component in ('kernel','net','lwip'):
    stage(root/component/'Kconfig')
for f in ('gnu/tar/src/main.c','gnu/tar/src/archive.h','gnu/tar/src/blocks.c',
          'gnu/paxutils/paxbuf.cmake','gnu/paxutils/src/main.c','gnu/paxutils/src/archive.c',
          'gnu/paxutils/src/stream.c','gnu/paxutils/src/port.h','gnu/automake/gzip.c',
          'system/utils/dmesg.c','system/utils/tools/common.h','system/utils/tools/find.c',
          'system/utils/tools/clear.c'):
    stage(root/f)
for f in ('paxbuf.c','paxbuf.h','tar.h'):
    stage(root/'gnu/paxutils/upstream/paxlib'/f)
stage(root/'musl-libc/runtime/crt0.S','command-entry.S')
stage(root/'tinycc/src/setjmp.S','command-jump.S')
from commands import export_commands
export_commands(root,build,dest,stage,ninja,deps,quote)
for f in ('tools/files.c','tools/monitor.c','tools/space.c','module_command.h','insmod.c','rmmod.c'):
    stage(root/'system/utils'/f)
from extras import export_extras
export_extras(root,build,dest,stage,ninja,deps,relative,quote)
# Use the menu defaults for the initial package set, including feature flags.
import os
sys.path.insert(0,str(here.parent/'tools/kconfig'))
import kconfiglib
os.environ['srctree']=str(dest)
menu=kconfiglib.Kconfig('Kconfig')
for key in ('TMPFS_MIB','LOG_KIB','LWIP_POOL','DHCP_ON_BOOT'):
    value=settings[key]
    menu.syms[key].set_value(('y' if value else 'n') if isinstance(value,bool) else str(value))
menu.write_config(str(dest/'.config'))
(dest/'kernel.cmake').write_text('\n'.join(rules)+'\nset(objects '+' '.join(rsp[:-2])+')\n')
(dest/'objects.rsp').write_text('\n'.join(rsp)+'\n')
print('Exported',len(objects),'kernel translation units to',dest)

# Bash is a mix of generated builtins, upstream C, and EDOS sources. Use GCC
# for assembly, checked arithmetic, alloca and code relying on dead-code
# elimination. TinyCC can compile and link the other units in one invocation.
bashdir=build/'gnu/bash/port'
tcc=[]
gcc=[]
inputs=[]
definitions=None
for line in ninja('commands','sh.exe').splitlines():
    args=shlex.split(line)
    if '-c' not in args or '-o' not in args: continue
    obj=args[args.index('-o')+1]
    if 'gnu_bash.dir/' not in obj: continue
    f=Path(args[args.index('-c')+1])
    if f==root/'musl-libc/runtime/syscalls.c': continue
    if definitions is None:
        definitions=[v for v in args if v.startswith('-D') and not v.startswith(('-D__','-DEXTGLOB_DEFAULT=','-DGLOBASCII_DEFAULT='))]
    for path in deps[obj]:
        if '/lib/clang/' in path or '/musl-libc/' in path: continue
        inputs.append(stage(path))
    name=stage(f)
    if (f.suffix=='.S' or 'stdckdint.h' in f.read_text(errors='ignore') or
        f.name in ('commands.c','redir.c','glob.c','eval.c','posix.c','port.c','passwd.c')):
        gcc.append(name)
    else:
        tcc.append(f.relative_to(bashdir).as_posix() if f.is_relative_to(bashdir) else name)
if not gcc or not tcc: sys.exit('Missing Bash build inputs')
with (dest/'bash.cmake').open('w') as out:
    for key,values in [('bash_defines',definitions),('gcc_sources',gcc),
                       ('tcc_sources',tcc),('bash_inputs',sorted(set(inputs)))]:
        print('set('+key,*map(quote,values),')',file=out)
# Keep target defaults configurable even with a previously built bootstrap.
stage(root/'gnu/bash/include/config.h','gen/gnu/bash/port/config.h')

from generate import export_generators
export_generators(root,dest,stage)

# Keep the kernel SDK separate. A previous export can otherwise shadow a
# guest-generated archive when CMake resolves relative DEPENDS paths.
for path in dest.rglob('*'):
    if path.suffix.lower() not in ('.obj', '.o', '.a', '.lib', '.dynll', '.exe'):
        continue
    if path.relative_to(dest).as_posix() not in ('sdk/lib/libc.a', 'sdk/lib/libm.a'):
        sys.exit(f'Unexpected binary in guest source tree: {path}. Use a fresh export directory.')
