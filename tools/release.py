"""Build installer-only media from committed sources and local pinned Git objects."""
from pathlib import Path
import re
import subprocess
import sys
import tarfile

workspace = Path(__file__).resolve().parents[2]
components = "ca-certificates Nuklear shadow jamvm boot busybox curses efs emu2 gui installer kernel legacy lwip musl-libc net newlib openssl runit qemu shared system tinycc zlib".split()
# Include the upstream directories used by the build, excluding unrelated ports.
inputs = {
    "Nuklear": "nuklear.h LICENSE",
    "runit": "src COPYING",
    "musl-libc": "arch include src tools/mkalltypes.sed COPYRIGHT",
    "shadow": "lib src COPYING",
    "jamvm": "src COPYING",
    "busybox": "coreutils/tty.c coreutils/du.c procps/free.c procps/kill.c procps/uptime.c shell/hush.c shell/match.c shell/match.h coreutils/cp.c coreutils/mv.c coreutils/libcoreutils/cp_mv_stat.c coreutils/libcoreutils/coreutils.h coreutils/rm.c coreutils/mkdir.c coreutils/rmdir.c coreutils/touch.c console-tools/clear.c coreutils/echo.c coreutils/true.c coreutils/false.c libbb/bb_cat.c libbb/bb_strtonum.c libbb/process_escape_sequence.c LICENSE",
    "curses": "common pdcurses *.h README.md",
    "emu2": "src LICENSE README.md",
    "openssl": "",
    "installer": "include library LICENSE",
    "lwip": "src COPYING",
    "newlib": "newlib/libc/stdio newlib/libc/locale/setlocale.h newlib/libc/stdlib/local.h COPYING.NEWLIB",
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
        org = "ebe-forks" if name == "ca-certificates" else "EFI64-DOS"
        versions.append(f"{org}/{name} {revision}")
        export(repo, dest, revision)
        if name not in inputs:
            continue
        config = (dest / "CMakeLists.txt").read_text()
        _, project, pin, _, *patches = re.search(r"prepare_source\(([^)]+)\)", config)[1].split()
        versions.append(f"{project} {pin}")
        paths = inputs[name].split()
        upstream = repo / "upstream"
        if name == "openssl" and not upstream.exists():
            upstream = workspace / "upstream"
        if name in ("tinycc", "zlib"):
            files = git(upstream, "ls-tree", "--name-only", pin).decode().splitlines()
            paths += [f for f in files if f.endswith((".h", ".c", ".def"))]
        export(upstream, dest / "upstream", pin, paths)
        if name == "jamvm":
            project, pin = re.search(r"prepare_source\(classpath (\S+) (\S+)", config).groups()
            versions.append(f"{project} {pin}")
            export(repo / "classpath-upstream", dest / "classpath-upstream", pin)
        for patch in patches:
            subprocess.run(["patch", "-s", "-p1", "-i", dest / patch],
                           cwd=dest / "upstream", check=True)
    (src / "SOURCES.txt").write_text("\n".join(versions) + "\n")


def main():
    out = Path(sys.argv[1]).resolve()
    src, build = out / "src", out / "build"
    stage(src)
    system = src / "system"
    # Ship the precise public trust data used by both filters. The host's
    # post-install bundle may also contain locally trusted private CAs.
    roots = src / "installer" / "cacert.pem"
    public = Path("/opt/homebrew/opt/ca-certificates/share/ca-certificates/cacert.pem")
    options = []
    for arg in sys.argv[2:]:
        if arg.startswith(("-DTLS_ROOTS=", "-DTLS_ROOTS:FILEPATH=")):
            public = Path(arg.split("=", 1)[1])
        else:
            options.append(arg)
    pem = public.read_bytes()
    if not re.fullmatch(rb"(?:\s*-----BEGIN CERTIFICATE-----[a-zA-Z0-9+/=\s]+-----END CERTIFICATE-----\s*)+", pem):
        raise SystemExit("Release TLS_ROOTS must contain only public PEM certificates")
    roots.write_bytes(pem)

    subprocess.run(["cmake", "-S", system, "-B", build, "-G", "Ninja",
                    f"-DCMAKE_TOOLCHAIN_FILE={system}/x86_64-efi-toolchain.cmake",
                    f"-DTLS_ROOTS={roots}", "-DBUILD_BUNDLED_APPS=OFF", "-DGUI_CHICAGO95=OFF", *options], check=True)
    with tarfile.open(out / "SOURCE.TGZ", "w:gz") as archive:
        archive.add(src, arcname="EFI64-DOS")
    subprocess.run(["cmake", "--build", build, "--target", "installer-iso", "-j4"], check=True)
    sys.path.insert(0, str(src / "qemu"))
    from make_boot_disk import RESERVED
    from make_boot_iso import BIOS, BLOCK, build_iso
    name = "EFI64DOS-Installer.iso"
    raw = (build / name).read_bytes()
    volume = raw[(BIOS + (RESERVED + 3) // 4) * BLOCK:]
    if build_iso(volume, RESERVED, {}) != raw:
        raise SystemExit("Unexpected installer layout")
    docs = [system / "THIRD_PARTY.md", system / "LICENSE", system / "LICENSE.GPL-2.0",
            system / "LICENSE.GPL-3.0", system / "SDK-LICENSE.md", system / "LICENSE.MIT",
            *sorted((system / "licenses").glob("*.txt"))]
    docs.extend([src / "ca-certificates/debian/copyright",
                 src / "jamvm/upstream/COPYING", src / "jamvm/classpath-upstream/LICENSE",
                 src / "jamvm/classpath-upstream/COPYING", src / "Nuklear/upstream/LICENSE",
                 src / "shadow/upstream/COPYING", src / "runit/upstream/COPYING",
                 src / "musl-libc/upstream/COPYRIGHT", src / "openssl/upstream/LICENSE.txt",
                 src / "openssl/LICENSE.service", src / "installer/upstream/LICENSE"])
    notices = b"\n\n".join(p.name.encode() + b"\n" + p.read_bytes() for p in docs)
    files = {"NOTICES.TXT": notices, "SOURCE.TGZ": (out / "SOURCE.TGZ").read_bytes()}
    (out / name).write_bytes(build_iso(volume, RESERVED, files))


if __name__ == "__main__":
    main()
