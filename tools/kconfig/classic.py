# SPDX-License-Identifier: MIT
"""Launch the classic Linux ncurses menu on the workspace configuration."""
import os
from pathlib import Path
import re
import subprocess
import tempfile


def run(system, cfg):
    source = Path(__file__).resolve().parent / 'mconf'
    cache = system / 'build' / 'menuconfig'
    cache.mkdir(parents=True, exist_ok=True)
    binary = cache / 'mconf'
    # Keep generated Linux headers and parser files out of the source tree.
    with tempfile.TemporaryDirectory(dir=cache) as tmp:
        work = Path(tmp)
        if not binary.exists() or any(p.stat().st_mtime_ns > binary.stat().st_mtime_ns
                                      for p in source.rglob('*') if p.is_file()):
            build = subprocess.run(['sh', source / 'build.sh', work])
            if build.returncode:
                raise SystemExit('Could not build mconf. See KCONFIG.md or use make pymenuconfig.')
            os.replace(work / 'mconf', binary)

        # The workspace uses Kconfiglib's osource for optional sibling repos.
        # Linux accepts source only. Leave absent entries as blank lines so
        # diagnostics still point to the corresponding line in system/Kconfig.
        def optional(match):
            name = match.group(1)
            return f'source "{name}"' if (system.parent / name).is_file() else ''

        root = (system / 'Kconfig').read_text()
        root = re.sub(r'^osource "([^"]+)"$', optional, root, flags=re.MULTILINE)
        (work / 'Kconfig').write_text(root)
        # Resolve interactive Load/Save paths relative to system/, even
        # when CMake invokes the menu from an out-of-tree build.
        env = dict(os.environ, srctree=str(system.parent),
                   KCONFIG_CONFIG=os.path.relpath(cfg, system),
                   KCONFIG_AUTOCONFIG=str(work / 'auto.conf'),
                   KCONFIG_AUTOHEADER=str(work / 'autoconf.h'),
                   KCONFIG_RUSTCCFG=str(work / 'rustc_cfg'))
        return subprocess.run([binary, work / 'Kconfig'], cwd=system, env=env).returncode
