#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Archive local source dependencies without Git remotes or host caches."""
from pathlib import Path
import sys
import tarfile

workspace = Path(__file__).resolve().parents[3]
listing, output = map(Path, sys.argv[1:])
tmp = output.with_suffix(".part")


def source_only(info):
    if Path(info.name).name in (".git", "__pycache__", ".DS_Store"):
        return None
    if info.issym():
        link = Path(info.linkname)
        if link.is_absolute() or not (workspace / info.name).parent.joinpath(link).resolve().is_relative_to(workspace):
            raise ValueError(f"Nonportable symlink in {info.name}")
    if info.isfile() or info.isdir() or info.issym() or info.islnk():
        return info


try:
    with tarfile.open(tmp, "w:gz", compresslevel=2) as archive:
        for path in map(Path, listing.read_text().splitlines()):
            if path.name == "shadow-4.18.0.tar.xz":
                name = Path(".local/distfiles") / path.name
            else:
                name = path.relative_to(workspace)
            print(name, flush=True)
            archive.add(path, name.as_posix(), filter=source_only)
    tmp.replace(output)
finally:
    tmp.unlink(missing_ok=True)
