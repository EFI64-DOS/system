# SPDX-License-Identifier: MIT
"""Discover additional native link recipes from the bootstrap image's Ninja graph."""
import re
import shlex
from pathlib import Path
from source_rules import SourceRules


def export_extras(root, build, dest, stage, ninja, deps, relative, quote):
    commands = ninja('commands', 'bootdisk').splitlines()
    commands.extend(ninja('commands', 'libgnu_port.a', 'commands_runtime', 'user_zlib').splitlines())
    graph = SourceRules(commands, deps, build, dest, stage, relative, quote)
    image = shlex.split(next(cmd for cmd in reversed(commands) if 'make_boot_disk.py' in cmd))
    apps = {Path(image[i+1]).name.lower(): Path(image[i+1])
            for i, arg in enumerate(image) if arg == '--app'}
    native = {n.lower() for n in re.findall(r'^menuconfig PKG_([A-Z]+)$',
                                            (dest/'Kconfig.packages').read_text(), re.M)}
    native.update(['login', 'runit', 'runsvdir', 'sh'])
    nano = root/'gnu/nano'
    have_nano = (nano/'upstream/src/nano.c').is_file()
    if have_nano:
        native.add('nano')
        for folder in ('upstream/src','include'):
            for header in (nano/folder).glob('*.h'):
                stage(header)
        for unit in 'chars cut files global help move nano prompt search text utils winio'.split():
            stage(nano/'upstream/src'/(unit+'.c'))
        stage(nano/'src/port.c')
    links = {}
    for cmd in commands:
        if 'edos-tcc" ' not in cmd and '/edos-tcc ' not in cmd:
            continue
        args = shlex.split(cmd)
        if '-o' not in args:
            continue
        end = args.index('-o')
        name = Path(args[end+1]).name.lower()
        if name not in apps or not name.endswith('.exe') or name[:-4] in native:
            continue
        start = next((i for i, x in enumerate(args) if x.endswith('/edos-tcc')), None)
        if start is not None:
            links[name[:-4]] = args[start+1:end]

    menu = ['menu "Additional native applications (compile from source)"']
    menu.extend(['config NANO_SOURCES', '    bool', '    default '+('y' if have_nano else 'n')])
    configure = []
    hints = {
        'MAKE': '--enable-case-insensitive-file-system or --enable-load and their --disable- forms',
        'NTFS_3G': '--enable-debug, --enable-posix-acls, --enable-xattr-mappings and their --disable- forms',
        'SUDO': '--with-passwd-tries=N (1 to 9)',
        'NASM': '--with-zlib (required for the compressed standard macros)',
    }
    rules = []
    staged = {}
    def export(path):
        if path not in staged:
            # Keep asset paths short for the image writer.
            staged[path] = stage(path, f'data/{len(staged)}{path.suffix}')
        return staged[path]

    for name, args in sorted(links.items()):
        if not re.fullmatch('[a-z0-9_+-]+', name):
            raise ValueError(f'Unexpected target name {name}')
        key = re.sub('[^A-Z0-9]', '_', name.upper())
        inputs, flags = graph.program(args, key), ['-nostdlib']
        it = iter(args)
        for arg in it:
            if arg == '--stack':
                size = next(it)
                if not size.isdecimal():
                    raise ValueError(f'Invalid stack size for {name}')
                flags.extend([arg, size])
            elif arg in ('-static', '-rdynamic'):
                flags.append(arg)
            elif arg == '-nostdlib' or arg.endswith(('.obj', '.a', '.o', '/libz.dynll')):
                continue
            else:
                break
        else:
            if not inputs:
                continue
            menu.extend([f'menuconfig PKG_{key}', f'    bool "{name}"'])
            if 'libz.a' in inputs:
                inputs = ['${zlib}' if x == 'libz.a' else x for x in inputs]
                menu.append('    select GUEST_ZLIB')
            if name == 'gui' and 'explorer' in links:
                menu.append('    select PKG_EXPLORER')
            if name in ('notes','prefs','taskmgr','st') and 'gui' in links:
                menu.append('    select PKG_GUI')
            if name == 'mconf' and 'make' in links:
                menu.append('    select PKG_MAKE')
            if name == 'ntfs-3g' and 'fuseumount' in links:
                menu.append('    select PKG_FUSEUMOUNT')
            menu.extend([f'if PKG_{key}',f'config PKG_{key}_OPTIONS',
                         '    string "Additional configure options"', '    help',
                         '      Build from the exported target sources. Use',
                         '      --prefix=/usr or --bindir=/bin or --bindir=/usr/bin.',
                         '      '+hints.get(key, 'No additional upstream feature switches.'), 'endif'])
            configure.append(f'native_options({name} {key})')
            rules.append(f'link_package({name} {key} "{";".join(flags)}" {" ".join(inputs)})')
            continue
        raise ValueError(f'Unrecognized link input for {name}: {arg}')
    # Include runtime data and redistribution notices with the programs.
    for entry, owner, destination in (
        ('nasm-license.txt','pkg_NASM','/usr/share/NASM-LICENSE.txt'),
        ('chicago95.icn','pkg_GUI','/usr/share/Chicago95.icn'),
        ('classpath.jar','pkg_JAVA','/classpath.jar'),
        ('lgpl2.txt','pkg_FUSEHELLO OR pkg_FUSELL OR pkg_FUSEUMOUNT','/usr/share/LGPL2.txt'),
        ('gpl2.txt','pkg_FUSEHELLO OR pkg_FUSELL OR pkg_FUSEUMOUNT','/usr/share/GPL2.txt'),
    ):
        if entry in apps:
            rules.extend([f'if({owner})', f'    package_file({export(apps[entry])} {destination})', 'endif()'])

    graph.library('libgnu_port.a')
    graph.shared_libraries(commands)
    (dest/'Kconfig.extra').write_text('\n'.join(menu+['endmenu','']))
    (dest/'extra.cmake').write_text('\n'.join(configure+graph.rules+rules)+'\n')
