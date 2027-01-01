"""Build installer-only media from committed sources and local pinned Git objects."""
from pathlib import Path
import re
import hashlib
import shutil
import subprocess
import sys
import tarfile

workspace = Path(__file__).resolve().parents[2]
components = "ca-certificates Nuklear shadow sudo jamvm boot gnu ncurses drivers efs emu2 epkg gui installer kernel legacy libvterm llvm procps lwip musl-libc net newlib openssl pkgconf runit qemu shared system tinycc zlib".split()
# Include the upstream directories used by the build, excluding unrelated ports.
inputs = {
    "gawk": "support missing_d posix COPYING",
    "grep": "src COPYING",
    "sed": "sed COPYING",
    "bash": "builtins include lib/sh lib/glob lib/tilde COPYING",
    "coreutils": "src COPYING",
    "paxutils": "paxlib COPYING",
    "tar": "src COPYING",
    "make": "src COPYING",
    "gnulib": ("lib/acl.h lib/argmatch.h lib/attribute.h lib/c-ctype.h lib/calendar-ethiopian.h "
               "lib/calendar-persian.h lib/calendar-thai.h lib/calendars.h lib/dev-ino.h "
               "lib/exitfail.h lib/filemode.h lib/filevercmp.h lib/gettext.h lib/hash.h "
               "lib/human.h lib/intprops-internal.h lib/intprops.h lib/localcharset.h "
               "lib/localename.h lib/mbswidth.h lib/minmax.h lib/mpsort.h lib/next-prime.h "
               "lib/quote.h lib/quotearg.h lib/strftime.c lib/strftime.h lib/time-internal.h "
               "lib/xalloc-oversized.h lib/xalloc.h lib/xstrtol.c lib/xstrtol.h "
               "lib/nproc.c lib/nproc.h lib/obstack.in.h lib/filemode.c lib/filevercmp.c lib/mpsort.c lib/human.c lib/hash.c "
               "lib/next-prime.c lib/obstack.c lib/exitfail.c lib/quotearg.c lib/argmatch.c lib/xstrtoumax.c "
               "lib/mbswidth.c lib/nstrftime.c doc/COPYING.LESSERv2 doc/COPYING.LESSERv3 doc/COPYINGv2 doc/COPYINGv3 "
               "lib/basename.c lib/basename-lgpl.c lib/basename-lgpl.h lib/dirname-lgpl.c "
               "lib/dirname.h lib/filename.h lib/full-read.c lib/full-read.h lib/full-write.c "
               "lib/full-write.h lib/idx.h lib/modechange.c lib/modechange.h lib/safe-read.c "
               "lib/safe-read.h lib/safe-write.c lib/safe-write.h lib/stat-macros.h "
               "lib/stripslash.c lib/sys-limits.h"),
    "Nuklear": "nuklear.h LICENSE",
    "runit": "src COPYING",
    "musl-libc": ".",
    "procps": "src library local COPYING COPYING.LIB",
    "llvm": "compiler-rt/LICENSE.TXT compiler-rt/lib/builtins",
    "sudo": "configure.ac plugins/sudoers/find_path.c plugins/sudoers/goodpath.c plugins/sudoers/rationalize.c lib/util/strsplit.c lib/util/basename.c src/exec_common.c LICENSE.md",
    "shadow": "lib src COPYING",
    "jamvm": "src COPYING",
    "ncurses": ".",
    "libvterm": "include src LICENSE",
    "pkgconf": "COPYING AUTHORS meson.build cli libpkgconf",
    "emu2": "src LICENSE README.md",
    # The service is configured no-tests. Keep its build files and sources
    # but omit the large, unused EVP test-vector corpus from SOURCE.TXZ.
    "openssl": ":(exclude)test/recipes/30-test_evp_data",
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


def stage_gnu(repo, dest, versions):
    for name in ("bash", "coreutils", "gnulib", "gawk", "grep", "sed", "paxutils", "tar", "make"):
        config = (dest / name / "CMakeLists.txt").read_text()
        _, project, pin, _ = re.search(r"prepare_source\(([^)]+)\)", config)[1].split()
        versions.append(f"{project} {pin}")
        paths = inputs[name].split()
        upstream = repo / name / "upstream"
        if name in ("bash", "gawk"):
            files = git(upstream, "ls-tree", "--name-only", pin).decode().splitlines()
            paths.extend(f for f in files if f.endswith((".h", ".c")))
        export(upstream, dest / name / "upstream", pin, paths)


def stage(src):
    versions = []
    for name in components:
        repo, dest = workspace / name, src / name
        if git(repo, "status", "--porcelain"):
            raise SystemExit(f"Commit changes in {name} before packaging")
        revision = git(repo, "rev-parse", "HEAD").decode().strip()
        org = "ebe-forks" if name == "ca-certificates" else "EFI64-DOS"
        versions.append(f"{org}/{name} {revision}")
        if name == "epkg":
            # The release needs epkg's complete buildable source, while its
            # historical downloadable package archives stay outside the ISO.
            export(repo, dest, revision, ("CMakeLists.txt", "Kconfig", "README.md",
                                           "LICENSE", "LICENSE.GPL-2.0", "LICENSE.GPL-3.0",
                                           "EPKG-LICENSE.txt", "index.txt", "src", "tests", "tools"))
            continue
        export(repo, dest, revision)
        if name == "gnu":
            stage_gnu(repo, dest, versions)
            continue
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
    # Ship the precise public trust data used by the HTTPS helper. The host's
    # post-install bundle may also contain locally trusted private CAs.
    roots = src / "installer" / "cacert.pem"
    public = Path("/opt/homebrew/opt/ca-certificates/share/ca-certificates/cacert.pem")
    options = []
    shadow = src / "shadow/shadow-4.18.0.tar.xz"
    archive = workspace / "cmake-build-debug/shadow/tools" / shadow.name
    if archive.is_file():
        shutil.copyfile(archive, shadow)
    else:
        subprocess.run(["curl", "-fLsS", "--retry", "3",
                        f"https://github.com/shadow-maint/shadow/releases/download/4.18.0/{shadow.name}",
                        "-o", shadow], check=True)
    digest = hashlib.sha256(shadow.read_bytes()).hexdigest()
    if digest != "add4604d3bc410344433122a819ee4154b79dd8316a56298c60417e637c07608":
        raise SystemExit("Unexpected shadow tools archive")
    with (src / "SOURCES.txt").open("a") as manifest:
        manifest.write(f"{shadow.name} sha256:{digest}\n")
    for arg in sys.argv[2:]:
        if arg.startswith("--e2fs-archive="):
            # The resizer's CMakeLists checks the same pinned SHA-256 for
            # a previously downloaded archive and a fresh network download.
            shutil.copyfile(arg.split("=", 1)[1], src / "installer/ext/e2fs.tar.xz")
        elif arg.startswith(("-DTLS_ROOTS=", "-DTLS_ROOTS:FILEPATH=")):
            public = Path(arg.split("=", 1)[1])
        else:
            options.append(arg)
    pem = public.read_bytes()
    if not re.fullmatch(rb"(?:\s*-----BEGIN CERTIFICATE-----[a-zA-Z0-9+/=\s]+-----END CERTIFICATE-----\s*)+", pem):
        raise SystemExit("Release TLS_ROOTS must contain only public PEM certificates")
    roots.write_bytes(pem)

    subprocess.run(["cmake", "-S", system, "-B", build, "-G", "Ninja",
                    f"-DCMAKE_TOOLCHAIN_FILE={system}/x86_64-efi-toolchain.cmake",
                    f"-DTLS_ROOTS={roots}", "-DBUILD_BUNDLED_APPS=OFF", "-DGUI_CHICAGO95=OFF", *options,
                    "-DEFI64DOS_RELEASE_MEDIA=ON"], check=True)
    # CMake has verified the upstream resizer archive against its pinned hash.
    ext = src / "installer/ext/e2fs.tar.xz"
    shutil.copyfile(build / "installer/ext/e2fs.tar.xz", ext)
    with (src / "SOURCES.txt").open("a") as manifest:
        manifest.write(f"e2fsprogs-1.47.2.tar.xz sha256:{hashlib.sha256(ext.read_bytes()).hexdigest()}\n")
    with tarfile.open(out / "SOURCE.TXZ", "w:xz", preset=9) as archive:
        # Avoid a per-file PAX header for host-specific fractional mtimes.
        def normalize(info):
            # Development screenshots and ncurses' standalone test programs
            # are not inputs to the installer or the guest source build.
            if info.name in ("EFI64-DOS/system/docs/screenshots",
                             "EFI64-DOS/ncurses/upstream/test"):
                return None
            info.mtime = 0
            info.uid = info.gid = 0
            info.uname = info.gname = ""
            return info
        archive.add(src, arcname="EFI64-DOS", filter=normalize)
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
    docs.extend([src / "gui/cursor-pack/License.txt", src / "libvterm/upstream/LICENSE", src / "drivers/LICENSE", src / "drivers/LICENSE.MIT",
                 *(src / "gnu" / name / "upstream/COPYING"
                   for name in ("bash", "coreutils", "gawk", "grep", "sed", "paxutils", "tar", "make")),
                 src / "gnu/wget/COPYING",
                 *sorted((src / "gnu/gnulib/upstream/doc").glob("COPYING*")),
                 src / "ca-certificates/debian/copyright",
                 src / "jamvm/upstream/COPYING", src / "jamvm/classpath-upstream/LICENSE",
                 src / "jamvm/classpath-upstream/COPYING", src / "Nuklear/upstream/LICENSE",
                 src / "pkgconf/upstream/COPYING", src / "sudo/upstream/LICENSE.md", src / "shadow/upstream/COPYING", src / "runit/upstream/COPYING",
                 src / "musl-libc/upstream/COPYRIGHT", src / "openssl/upstream/LICENSE.txt",
                 src / "llvm/upstream/compiler-rt/LICENSE.TXT",
                 build / "procps/bin/PROCPS-LICENSE.txt",
                 src / "openssl/LICENSE.service"])
    notices = b"\n\n".join(p.name.encode() + b"\n" + p.read_bytes() for p in docs)
    files = {"NOTICES.TXT": notices, "SOURCE.TXZ": (out / "SOURCE.TXZ").read_bytes()}
    (out / name).write_bytes(build_iso(volume, RESERVED, files))
    tag = (build / "installer-tag.txt").read_text().strip()
    (out / "installer-tag.txt").write_text(tag + "\n")
    print(f"GitHub tag: {tag}  Asset: {out / name}")


if __name__ == "__main__":
    main()
