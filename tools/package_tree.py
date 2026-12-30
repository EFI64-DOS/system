#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Build the single SHA-256 locked f00 member for each developer package."""
from pathlib import Path
import argparse
import struct

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("build", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
root = Path(__file__).resolve().parents[2]


def files(name):
    base = args.build / name / "stage"
    return {"/" + str(f.relative_to(base)): f for f in base.rglob("*") if f.is_file()}


def write(name, entry, members):
    if not 1 <= len(members) <= 2048:
        raise ValueError(name)
    seen = set()
    dest = args.output / name
    dest.mkdir(parents=True, exist_ok=True)
    with (dest / "f00").open("wb") as stream:
        stream.write(b"EDT1" + struct.pack("<I", len(members)))
        # Setup detects a completed installation by the last member.
        for path in sorted(set(members) - {entry}) + [entry]:
            if (path.lower() in seen or not path.startswith(("/usr/bin/", "/usr/share/",
                    "/usr/lib/perl5/", "/usr/local/share/")) or len(path) > 253 or
                    any(len(p) > 55 or p in ("", ".", "..") for p in path[1:].split("/"))):
                raise ValueError(path)
            seen.add(path.lower())
            data = members[path].read_bytes()
            if not data:
                raise ValueError(path)
            stream.write(path.encode("ascii") + b"\0" + struct.pack("<I", len(data)) + data)
        print(name, len(members), stream.tell())


perl = files("perl")
tools = files("autotools")
for path, src in perl.items():
    if tools.pop(path).read_bytes() != src.read_bytes():
        raise ValueError("Perl staging mismatch: " + path)
perl["/usr/share/doc/perl/COPYING.GPL3"] = root / "system/LICENSE.GPL-3.0"
tools["/usr/share/doc/libtool/bootstrap.LICENSE"] = root / "gnu/bootstrap/upstream/LICENSE"
write("perl", "/usr/bin/perl.exe", perl)
write("autotools", "/usr/bin/autoreconf", tools)
