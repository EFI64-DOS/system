# SPDX-License-Identifier: MIT
"""Export configured command sources and the matching Gnulib support sources."""
import shlex


def export_commands(root, build, dest, stage, ninja, deps, quote):
    core = (root/'gnu/coreutils/commands.txt').read_text().split() + ['chmod']
    lines = ['set(core_commands ' + ' '.join(core) + ')']
    commands = [shlex.split(line) for line in ninja('commands', *('gnu_'+n for n in core)).splitlines()]
    for name in core:
        objects = []
        for args in commands:
            if '-c' not in args or '-o' not in args:
                continue
            obj = args[args.index('-o')+1]
            if f'gnu_{name}.dir/' not in obj:
                continue
            src = args[args.index('-c')+1]
            if '/musl-libc/' in src or src.endswith('/setjmp.S'):
                continue
            if obj not in deps:
                raise SystemExit(f'Build gnu_{name} in the bootstrap tree before export')
            headers = [stage(h) for h in deps[obj] if '/lib/clang/' not in h and '/musl-libc/' not in h]
            out = f'{name}-{len(objects)}.obj'
            objects.append(out)
            flags = [arg for arg in args if arg.startswith('-D') and arg != '-DEDOS_ENTRY_ONLY']
            flags += [arg.replace(str(build), '/src/gen').replace(str(root), '/src/os')
                      for arg in args if arg.startswith('-I') and '/musl-libc/' not in arg]
            # Match the C23 modes selected by the upstream command recipes.
            flags += ['-std=gnu23' if name in ('ls', 'nproc', 'head') else '-std=gnu11']
            lines.append(f'if(pkg_{name.upper()})')
            lines.append(f'add_custom_command(OUTPUT {out} COMMAND /bin/gcc.exe -fuse-ld=bfd -Os '
                         + ' '.join(map(quote, flags)) + ' -c ' + quote(stage(src))
                         + ' -o ' + out + ' DEPENDS ' + ' '.join(map(quote, headers)) + ' VERBATIM)')
            lines.append('endif()')
        if not objects:
            raise SystemExit(f'No compilation rules for {name}')
        lines.append(f'set(objects_{name} ' + ' '.join(objects) + ')')
    (dest/'commands.cmake').write_text('\n'.join(lines)+'\n')
