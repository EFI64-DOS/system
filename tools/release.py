"""Build installer-only media from committed sources and local pinned Git objects."""
from pathlib import Path
import re
import subprocess
import sys
import tarfile

workspace = Path(__file__).resolve().parents[2]
components = "avian boot busybox curses efs emu2 installer kernel legacy lwip net newlib qemu shared system tinycc zlib".split()
# Include the upstream directories used by the build, excluding unrelated ports.
inputs = {
    "avian": "src classpath include LICENSE.txt",
    "busybox": "coreutils/tty.c coreutils/du.c procps/free.c procps/kill.c procps/uptime.c shell/hush.c shell/match.c shell/match.h coreutils/cp.c coreutils/mv.c coreutils/libcoreutils/cp_mv_stat.c coreutils/libcoreutils/coreutils.h coreutils/rm.c coreutils/mkdir.c coreutils/rmdir.c coreutils/touch.c console-tools/clear.c coreutils/echo.c coreutils/true.c coreutils/false.c libbb/bb_cat.c libbb/bb_strtonum.c libbb/process_escape_sequence.c LICENSE",
    "curses": "common pdcurses *.h README.md",
    "emu2": "src LICENSE README.md",
    "installer": "include library LICENSE",
    "lwip": "src COPYING",
    "newlib": "newlib/libc/posix/regcomp.c newlib/libc/posix/regexec.c newlib/libc/posix/regfree.c newlib/libc/posix/regerror.c newlib/libc/posix/engine.c newlib/libc/posix/utils.h newlib/libc/posix/regex2.h newlib/libc/posix/cclass.h newlib/libc/posix/cname.h newlib/libc/posix/fnmatch.c newlib/libc/posix/collate.h newlib/libc/stdio newlib/libc/ctype/local.h newlib/libc/locale/setlocale.h newlib/libc/string/local.h newlib/libc/stdlib/local.h newlib/libc/string/memcpy.c newlib/libc/string/memset.c COPYING.NEWLIB",
    "tinycc": "include COPYING",
    "zlib": "LICENSE",
}


def git(repo, *args):
    return subprocess.check_output(["git", "-C", repo, *args])


def export(repo, dest, revision, paths=()):
    dest.mkdir(parents=True)
    subprocess.run(["tar", "-xf", "-", "-C", dest], check=True,
                   input=git(repo, "archive", revision, *paths))


def stage(src):
    versions = []
    for name in components:
        repo, dest = workspace / name, src / name
        if git(repo, "status", "--porcelain"):
            raise SystemExit(f"Commit changes in {name} before packaging")
        revision = git(repo, "rev-parse", "HEAD").decode().strip()
        versions.append(f"EFI64-DOS/{name} {revision}")
        export(repo, dest, revision)
        if name not in inputs:
            continue
        config = (dest / "CMakeLists.txt").read_text()
        _, project, pin, _, *patches = re.search(r"prepare_source\(([^)]+)\)", config)[1].split()
        versions.append(f"{project} {pin}")
        paths = inputs[name].split()
        upstream = repo / "upstream"
        if name in ("tinycc", "zlib"):
            files = git(upstream, "ls-tree", "--name-only", pin).decode().splitlines()
            paths += [f for f in files if f.endswith((".h", ".c", ".def"))]
        export(upstream, dest / "upstream", pin, paths)
        for patch in patches:
            subprocess.run(["patch", "-s", "-p1", "-i", dest / patch],
                           cwd=dest / "upstream", check=True)
    (src / "SOURCES.txt").write_text("\n".join(versions) + "\n")


def main():
    out = Path(sys.argv[1]).resolve()
    src, build = out / "src", out / "build"
    stage(src)
    with tarfile.open(out / "SOURCE.TGZ", "w:gz") as archive:
        archive.add(src, arcname="EFI64-DOS")
    system = src / "system"
    subprocess.run(["cmake", "-S", system, "-B", build, "-G", "Ninja",
                    f"-DCMAKE_TOOLCHAIN_FILE={system}/x86_64-efi-toolchain.cmake",
                    "-DBUILD_BUNDLED_APPS=OFF", *sys.argv[2:]], check=True)
    subprocess.run(["cmake", "--build", build, "--target", "installer-iso", "-j4"], check=True)
    sys.path.insert(0, str(src / "qemu"))
    from make_boot_disk import RESERVED
    from make_boot_iso import BIOS, BLOCK, build_iso
    name = "EFI64DOS-Installer.iso"
    raw = (build / name).read_bytes()
    volume = raw[(BIOS + (RESERVED + 3) // 4) * BLOCK:]
    if build_iso(volume, RESERVED, {}) != raw:
        raise SystemExit("Unexpected installer layout")
    docs = [system / "THIRD_PARTY.md", system / "LICENSE", *sorted((system / "licenses").glob("*.txt"))]
    notices = b"\n\n".join(p.name.encode() + b"\n" + p.read_bytes() for p in docs)
    files = {"NOTICES.TXT": notices, "SOURCE.TGZ": (out / "SOURCE.TGZ").read_bytes()}
    (out / name).write_bytes(build_iso(volume, RESERVED, files))


if __name__ == "__main__":
    main()
