# SPDX-License-Identifier: MIT
"""Acquire official release trees, including their bootstrap scanners."""
import hashlib
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
for project, url, digest in (
    ('gnu/bison', 'https://ftp.gnu.org/gnu/bison/bison-3.8.2.tar.xz',
     '9bba0214ccf7f1079c5d59210045227bcf619519840ebfa80cd3849cff5a5bf2'),
    ('flex', 'https://github.com/westes/flex/releases/download/v2.6.4/flex-2.6.4.tar.gz',
     'e87aae032bf07c26f85ac0ed3250998c37621d95f8bd748b31f15b33c45ee995'),
):
    dest = root/project/'upstream'
    if (dest/'configure').is_file():
        continue
    if dest.exists() and any(dest.iterdir()):
        raise SystemExit(f'{dest} needs the upstream release distribution')
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        archive = Path(tmp)/url.rsplit('/',1)[1]
        subprocess.run(['curl','-fLsS','--retry','3',url,'-o',archive],check=True)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != digest:
            raise SystemExit(f'Unexpected SHA-256 for {archive.name}')
        tree = Path(tmp)/'tree'
        tree.mkdir()
        subprocess.run(['tar','xf',archive,'-C',tree,'--strip-components=1'],check=True)
        tree.rename(dest)
