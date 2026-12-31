# SPDX-License-Identifier: MIT
"""Export generator inputs instead of shipping their host outputs."""
from pathlib import Path
import re


def export_generators(root, dest, stage):
    here = Path(__file__).parent
    for file in (here/'generators').iterdir():
        if file.is_file():
            stage(file, 'generators/'+file.name)
    for name in ('create', 'list', 'suffix'):
        stage(root/f'gnu/tar/upstream/src/{name}.c')

    bash = root/'gnu/bash/upstream'
    port = dest/'gen/gnu/bash/port'
    generated = ['builtins.c','builtext.h','pipesize.h']
    for file in [*bash.glob('*.h'), *(bash/'include').glob('*.h'),
                 *(bash/'builtins').glob('*.def'), bash/'builtins/Makefile.in',
                 bash/'builtins/mkbuiltins.c']:
        name = file.relative_to(bash)
        if not (port/name).exists():
            stage(file, 'gen/gnu/bash/port/'+name.as_posix())
        if file.suffix == '.def':
            generated.extend(re.findall(r'^\$PRODUCES (\w+\.c)',file.read_text(),re.M))
    for name in generated:
        (port/'builtins'/name).unlink(missing_ok=True)
    stage(root/'gnu/bash/include/buildconf.h','gen/gnu/bash/port/buildconf.h')

    z = root/'zlib/upstream'
    for name in ('configure','Makefile.in','zconf.h.in','zlib.h','zlib.pc.in','zlib.map'):
        stage(z/name)
    (dest/'os/zlib/upstream/zconf.h').unlink(missing_ok=True)

    nasm = dest/'gen/nasm/src'
    if nasm.exists():
        up = root/'nasm/upstream'
        # Clang's depfile refers to files produced by perlreq. Only retain
        # source files that exist in the upstream checkout before generation.
        for file in nasm.rglob('*'):
            if file.is_file() and not (up/file.relative_to(nasm)).is_file():
                file.unlink()
        for file in up.rglob('*'):
            name = file.relative_to(up)
            if '.git' in name.parts or not file.is_file():
                continue
            if name.parts[0] in ('test','travis','doc','misc','contrib','nsis','editors') and file.name!='Makefile.in':
                continue
            stage(file, 'gen/nasm/src/'+name.as_posix())
        stage(here/'generators/Zlib.pm', 'gen/nasm/src/perllib/Compress/Zlib.pm')
        sub = nasm/'autoconf/helpers/config.sub'
        sub.write_text(sub.read_text().replace('gnu* | android*','efi64dos* | gnu* | android*'))

    commands = []
    targets = []
    def rule(job, outputs, inputs, args=''):
        def paths(items):
            return ' '.join('"/src/'+p.relative_to(dest).as_posix()+'"' for p in items)
        if not outputs:
            raise ValueError(f"No outputs found for {job}")
        targets.append(paths(outputs))
        commands.append(f'add_custom_command(OUTPUT {paths(outputs)}\n'
                        f'  COMMAND /bin/sh.exe /src/generators/prepare.sh {job} {args}\n'
                        f'  DEPENDS /src/generators/prepare.sh {paths(inputs)} VERBATIM)')
    g = dest/'generators'
    zd = dest/'os/zlib/upstream'
    rule('zlib',[zd/'zconf.h'],[zd/'configure',zd/'zconf.h.in',zd/'Makefile.in'],'${zconf_options}')
    rule('tar',[dest/'gnu-tar.inc'],[g/'tar.pl',*(dest/'os/gnu/tar/upstream/src').glob('*.c')])
    b = port/'builtins'
    rule('bash',[b/n for n in sorted(set(generated))],
         [g/'bash.pl',b/'mkbuiltins.c',b/'Makefile.in',*sorted(b.glob('*.def'))])
    commands.append('set(builtin_table /src/gen/gnu/bash/port/builtins/builtins.c)')
    nc = dest/'gen/ncurses/generated'
    if nc.exists():
        outputs = sorted(p for p in nc.rglob('*') if p.suffix in ('.c','.h'))
        for p in outputs:
            p.unlink()
        up = root/'ncurses/upstream'
        tree = dest/'os/ncurses/upstream'
        inputs = [g/'ncurses.pl']
        for file in sorted(up.rglob('*')):
            rel = file.relative_to(up)
            if '.git' in rel.parts or not file.is_file() or file.suffix in ('.a','.o','.exe'):
                continue
            if rel.parts[0] in ('doc','Ada95','test','c++','man') and file.name != 'Makefile.in':
                if rel.parts[0] != 'man' or file.suffix not in ('.sh','.in'):
                    continue
            stage(file)
            if file.suffix in ('.sh','.awk','.in') or file.name in ('configure','config.sub','Caps','curses.priv.h','lib_color.c'):
                inputs.append(tree/rel)
        sub = tree/'config.sub'
        sub.write_text(sub.read_text().replace('| gnu* ', '| efi64dos* | gnu* '))
        rule('ncurses',outputs,inputs)
    gui = dest/'gen/gui'
    if (gui/'gui_cursors.h').exists():
        (gui/'gui_cursors.h').unlink()
        for name in ('pointer_b','hand_small_point','hand_small_open','hand_small_closed','resize_a_diagonal_mirror'):
            stage(root/f'gui/cursor-pack/PNG/Outline/Default/{name}.png',f'gen/gui/{name}.png')
        for name in ('inflate','inftrees','inffast','zutil','crc32','adler32'):
            stage(z/(name+'.c'))
        for header in z.glob('*.h'):
            if header.name != 'zconf.h':
                stage(header)
        rule('cursors',[gui/'gui_cursors.h'],[g/'cursors.c',zd/'zconf.h',
             *sorted(zd.glob('*.[ch]')),*sorted(gui.glob('*.png'))])
    if nasm.exists():
        rules = (dest/'extra.cmake').read_text()
        files = sorted(set(re.findall(r'"/src/(gen/nasm/src/[^"]+\.[ch])"',rules)))
        outputs = [dest/name for name in files if not (dest/name).exists()]
        rule('nasm',outputs,[g/'nasm.pl',g/'compress.c',zd/'zconf.h',nasm/'Makefile.in',
                             nasm/'configure.ac',nasm/'version',
                             *sorted(p for p in nasm.rglob('*') if p.suffix in
                                     ('.pl','.ph','.mac','.dat','.m4','.pm'))])
    commands.append('add_custom_target(generated DEPENDS '+' '.join(targets)+')')
    (dest/'generate.cmake').write_text('\n'.join(commands)+'\n')
