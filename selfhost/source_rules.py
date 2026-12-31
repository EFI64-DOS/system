# SPDX-License-Identifier: MIT
"""Translate the native source graph to EDOS compiler and archive rules."""
from collections import defaultdict
from pathlib import Path
import shlex


class SourceRules:
    def __init__(self, commands, deps, build, dest, stage, relative, quote):
        self.build, self.dest, self.stage = build, dest, stage
        self.relative, self.quote, self.deps = relative, quote, deps
        self.compiles, self.archives, self.outputs = {}, {}, {}
        self.rules = []
        self.wrappers = 0
        for line in commands:
            if ' -c ' in line and ' -MD ' in line:
                args = shlex.split(line)
                self.compiles[args[args.index('-o')+1]] = args
            elif 'llvm-lib -out:' in line:
                args = shlex.split(line)
                index = next(i for i, arg in enumerate(args) if arg.startswith('-out:'))
                members = args[index+1:]
                if '&&' in members:
                    members = members[:members.index('&&')]
                self.archives[args[index][5:]] = members
            elif ' -o zlib/libz.dynll ' in line:
                self.archives.setdefault('libz.a', [x for x in shlex.split(line) if x.endswith('.obj')])
        (dest/'units').mkdir(exist_ok=True)

    def path(self, path):
        return '/src/'+self.relative(path).as_posix()

    def emit(self, output, command, inputs):
        def fmt(values):
            return ' '.join(x if x.startswith('${native_') else self.quote(x) for x in values)
        self.rules.append(f'add_custom_command(OUTPUT {output} COMMAND {fmt(command)} '
                          f'DEPENDS {fmt(sorted(set(inputs)))} VERBATIM)')

    def source(self, path):
        if Path(path).suffix.lower() in ('.a', '.lib', '.o', '.obj', '.dynll', '.exe'):
            raise ValueError(f'Binary input to guest source build: {path}')
        return self.stage(path)

    def compile(self, objects, owner=None):
        groups = defaultdict(list)
        order = []
        for obj in objects:
            if obj not in self.compiles or obj not in self.deps:
                raise ValueError(f'Missing compile recipe or header dependencies for {obj}. '
                                 'Rebuild the bootstrap before exporting.')
            args = self.compiles[obj]
            source = Path(args[args.index('-c')+1])
            if not source.is_absolute():
                source = self.build/source
            # Keep disk layout, atomics and compiler-specific arithmetic in GCC.
            gcc = (source.suffix == '.S' or 'NTFS-3G.EXE.dir/' in obj or 'gnu_make.dir/' in obj
                   or source.name in ('syscalls.c','malloc.c','compat.c','pthread.c','sync.c',
                                      'fma.c','qsort.c','asctime_r.c')
                   or ('fuse3.dir/' in obj and source.name in
                       ('posix.c','buffer.c','cuse_lowlevel.c','fuse_loop_mt.c','fuse_lowlevel.c')))
            flags = []
            for i, arg in enumerate(args[:args.index('-MD')]):
                if arg.startswith(('-D','-U')):
                    flags.append(arg)
                elif arg.startswith('-I') and 'musl-libc/edos/include' not in arg:
                    flags.append('-I'+self.path(arg[2:]))
                elif arg == '-idirafter':
                    flags.append('-I'+self.path(args[i+1]))
            # Make's bundled getopt.h uses a pre-C23 unspecified prototype.
            # The guest implements BSD signal semantics under signal().
            if owner == 'MAKE' and source.name == 'main.c':
                flags.extend(['-std=gnu11', '-Dbsd_signal=signal'])
            if owner and source.name != 'syscalls.c':
                flags.append('${native_' + owner + '}')
            src = self.source(source)
            files = [src]
            for header in self.deps[obj]:
                if '/lib/clang/' in header or '/musl-libc/edos/include/' in header:
                    continue
                files.append(self.source(header))
            if '-include' in args:
                header = args[args.index('-include')+1]
                if gcc:
                    flags.extend(['-include',header])
                else:
                    self.wrappers += 1
                    wrapper = self.dest/'units'/f'u{self.wrappers}.c'
                    wrapper.write_text(f'#include "{header}"\n#include "{src}"\n')
                    src = self.path_in_export(wrapper)
                    files.append(src)
            # Keep replaceable libc symbols and optional terminal functions in
            # their own archive members. Batch the rest to reduce process starts.
            single = gcc or 'gnu_port.dir/' in obj or 'ncurses/tinfo/' in obj or any(x in obj for x in (
                'mb_cur_max','fnmatch.c','strlcpy.c','lib_screen.c','getpw','passwd.c',
                'access.c','strcoll.c','read_entry.c','write_entry.c','getenv_num.c','comp_error.c'))
            key = (gcc, tuple(flags), str(source) if single else obj.split('.dir/')[0])
            groups[key].append((obj,src,files))
            order.append(obj)
        for (gcc, flags, _), entries in groups.items():
            entries.sort()
            for i in range(0,len(entries),12):
                part = entries[i:i+12]
                key = tuple((src, flags) for obj,src,files in part)
                if key not in self.outputs:
                    out = f'u{len(self.outputs)}.'+('obj' if gcc else 'o')
                    cc = ['/bin/gcc.exe','-fuse-ld=bfd','-Os'] if gcc else ['/bin/tcc.exe']
                    self.emit(out, [*cc,*flags,'-c',*(x[1] for x in part),'-o',out],
                              [dep for _,_,files in part for dep in files])
                    self.outputs[key] = out
                for obj,_,_ in part:
                    self.outputs[obj] = self.outputs[key]
        return list(dict.fromkeys(self.outputs[o] for o in order))

    def path_in_export(self, file):
        return '/src/'+file.relative_to(self.dest).as_posix()

    def library(self, name):
        if name not in self.outputs:
            if name not in self.archives:
                raise ValueError(f'No guest source recipe for archive {name}')
            owner = {'libz.a': 'ZLIB', 'libfuse3.a': 'FUSE'}.get(name)
            objects = self.compile(self.archives[name], owner)
            # TinyCC archives carry ELF members. GCC emits COFF, which the
            # EDOS linker consumes directly alongside the archive.
            elf = [o for o in objects if o.endswith('.o')]
            direct = [o for o in objects if o.endswith('.obj')]
            if elf:
                self.emit(name, ['/bin/tcc.exe','-ar',name,*elf],elf)
            self.outputs[name] = (direct,[name] if elf else [])
        return self.outputs[name]

    def shared_libraries(self, commands):
        # Use the host project's exported API list, including additional
        # symbols requested by commands in the bootstrap profile.
        link = next(s for s in commands if ' -o command-runtime/libcommands1.dynll ' in s)
        args = shlex.split(link)
        exports = [v for i, v in enumerate(args) if v == '-u' or (i and args[i-1] == '-u')]
        objs = self.compile([x for x in args if x.endswith('.obj')])
        direct, libs = self.library('libefi64dos_musl.a')
        # The shared variant of crt0 already supplies the exit/signal entry
        # points. Pulling in the executable variant would also require main.
        entry = next(self.outputs[o] for o in self.archives['libefi64dos_musl.a']
                     if o.endswith('/crt0.S.obj'))
        objs.extend(x for x in direct if x != entry)
        objs.extend(libs)
        self.emit('libcommands1.dynll', ['/bin/tcc.exe', '-shared', '-nostdlib',
                  *exports, *objs, '-o', 'libcommands1.dynll'], objs)
        if 'libz.a' not in self.archives:
            self.archives['libz.a'] = self.archives['zlib/libz.a']
        self.library('libz.a')
        members = list(dict.fromkeys(self.outputs[o] for o in self.archives['libz.a']))
        members.append('libcommands1.dynll')
        self.emit('libz.dynll', ['/bin/tcc.exe', '-shared', '-nostdlib', *members,
                  '-o', 'libz.dynll'], members)

    def program(self, args, owner):
        objs = [x for x in args if x.endswith(('.obj','.o'))]
        inputs = self.compile(objs, owner)
        libs = []
        for x in args:
            if x.endswith(('/libz.dynll', '/libz.a')):
                if 'libz.a' not in self.archives:
                    self.archives['libz.a'] = self.archives[x]
                x = 'libz.a'
            if x.endswith('.a'):
                direct, archives = self.library(x)
                inputs.extend(o for o in direct if o not in inputs)
                libs.extend(archives)
        return inputs+libs
