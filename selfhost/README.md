# Build a minimal EFI64-DOS disk inside EFI64-DOS

The development disk contains the build tools and a source workspace in
`/src`. GNU Make runs guest CMake and Ninja to build the
x86-64 kernel, UEFI loader, runit, runsvdir, login with PAM, Bash and an
image writer. The writer creates a **new disk (20 MiB by default)** with a FAT16 ESP and
a journaled EFS partition. It reads the build outputs and runit scripts.
No template disk, installed account data or source machine credentials are
copied into the result.

This is a bootstrap build. It still uses prebuilt toolchains, SDK libraries
and Newlib archives. The host exports a source list, target port adaptations and
the Flex/Bison parser for Kconfig. The guest builds from those sources offline.
The output boots with UEFI only. It contains Bash and its builtins, login
and init. The guest compiles core command sources and the archive engine.
The selfhost profile also exports C, assembly, headers, generator
inputs and build rules for 18 additional programs. Their compilation and
linking happen in the guest, including musl, startup code, PAM, ncurses,
libvterm, libfuse and zlib. The kernel's separate Newlib archives under
`/src/sdk/lib` are only inputs to the kernel link.

## Prepare the development disk on the host

From the workspace root, follow `gnu/README.md` to build `gcc-bootdisk`
and install the guest GCC component into `build/guest-gcc`. Prepare
`build/llvm` with the llvm-guest instructions in `llvm/README.md`.
Put LLVM tools and Ninja on PATH. Place Kitware CMake in `cmake/upstream`
and install Zig, Bison and Flex. See `cmake/README.md` for the cross build.

```sh
cmake/build.sh
ninja/build.sh
python3 rust/guest/native/build.py --linker-only --stage build/guest-linker
make -C system defconfig PROFILE=selfhost KCONFIG_CONFIG=build/bootstrap.config
make -C system image KCONFIG_CONFIG=build/bootstrap.config O=build/bootstrap
system/selfhost/prepare.sh system/build/bootstrap build/guest-gcc
```

Use `PROFILE=minimal` for a smaller bootstrap. The selfhost profile includes
GNU Make, NASM, mconf, nano, the desktop, FUSE, NTFS and examples. Enable
other native programs with `make -C system menuconfig KCONFIG_CONFIG=build/bootstrap.config`
before preparing the disk. Each EDOS executable linked with TinyCC in that
bootstrap needs a source recipe for each compilation unit and library.
Tools distributed only as binary overlays, Linux ELF programs, external
toolchains and installer-only files have no guest link recipe. Keep larger
bootstraps within the free space of the development image or increase
`CONFIG_EFS_MIB` in `dev.config`.

Keep the host build directory intact for its Ninja dependency database.
The script creates a separate overlay under `build/` and writes
`system/build/selfdev/efi64dos.img`. Use a disposable writable copy when
experimenting. This disk is separate from the installer ISO.

## Compile inside the development guest

Boot the development copy, enroll the root account, and log in. Use a
persistent disk if you want to recover the output after QEMU exits.

```sh
cd /src
make menuconfig
make
```

The classic ncurses menu reads `/src/Kconfig` and saves `/src/.config`.
Use Enter for menus and numeric settings, Space to toggle and Tab to
select Exit. Confirm the save before running Make. The guest menu only
lists settings that can be changed with the exported source tree.

* **Kernel and networking** controls tmpfs size, kernel log capacity,
  the lwIP packet pool and automatic network setup.
* **UEFI disk image** sets the EFS size (16–64 MiB, plus 4 MiB for boot)
  for the generated disk.
* **Core libraries** selects static or dynamic linking for the command
  runtime, zlib and the archive engine. The dynamic build shares libraries
  in `/usr/lib64`. Static builds embed the compression code.
  The kernel, bootloader, shell and standalone programs retain their own
  link requirements.
* **Packages** selects applications for the new image. Press Space to
  select a package, then Enter to open its feature menu. The **Core commands**
  submenu includes the GNU coreutils list, chmod, cp, mv, rm, df, du, killall,
  insmod and rmmod. **Additional native applications** in the selfhost
  profile includes curses, explorer, fusehello, fusell, fuseumount, gui,
  hello, make, mconf, nasm, notes, ntfs-3g, passwd, prefs, sketch, su,
  sudo and taskmgr. Selecting a program adds its library build rules to
  the dependency graph. NASM, archive tools and gzip select zlib.
  Deselect those packages first if you want to remove zlib.

| Package | Selected by default | Configurable features |
| --- | --- | --- |
| tar, pax, cpio | Yes, independently | `create`, `extract` |
| GNU nano | No | `help`, `multibuffer` (help requires multiple buffers) |
| gzip | No | `decompress` |
| find | No | `exec` |
| dmesg | No | `clear` |
| clear | No | `home` (move cursor home) |

Bash accepts the upstream `--enable-extended-glob-default` and
`--enable-glob-asciiranges-default` switches and their `--disable-` forms.
These set target config.h defaults for a shell rebuild.

Use **Additional configure options** in a command submenu. These native
recipes accept space-separated `--enable-FEATURE`, `--disable-FEATURE`
and `--bindir=/bin` (default) or `--bindir=/usr/bin`. Gzip also accepts
`--with-level=1` through `--with-level=9`. For example, enter
`--bindir=/usr/bin --disable-exec` for find. Options override checkboxes
from left to right. See Help on the field for the accepted options.
These recipes compile directly without an Autoconf script. Unsupported
options stop configuration and no shell expressions are evaluated.

For the 18 additional programs the guest accepts `--prefix` and
`--exec-prefix` set to `/` or `/usr`. An explicit `--bindir` takes priority.
The following upstream switches are translated to target compile settings.

| Program | Guest options |
| --- | --- |
| GNU Make | `--enable-case-insensitive-file-system`, `--enable-load` and their disable forms |
| NTFS-3G | `--enable-debug`, `--enable-posix-acls`, `--enable-xattr-mappings` and their disable forms |
| sudo | `--with-passwd-tries=N` for 1 through 9 attempts |
| NASM | `--with-zlib` (required by the compressed macro tables) |

Under **Core libraries**, zlib accepts `--const` and the matching
`--static` or `--shared` selection. libfuse accepts `-Dsync-init=auto`,
`-Dsync-init=always`, `-Dsync-init=never` and `-Denable-custom-io=true`
or `-Denable-custom-io=false`. These affect all consumers.

Run `make generated` in `/src` to prepare all exported generators offline.
Normal builds request only the outputs needed by the selected targets.
The guest runs upstream configure for zlib, ncurses and NASM. NASM also
runs aclocal, autoheader, autoconf and the upstream Perl table rules.
The guest builds Bash's mkbuiltins from C and reads its .def files,
extracts GNU tar data and converts the desktop cursor PNGs to C.
These jobs use the development disk's Perl, Autotools and native compilers.
Under emulation the first run can take several minutes per package.
Look in `/src/gen/nasm/src/config.log` or
`/src/os/ncurses/upstream/config.log` for failed configure probes.

Bash and the other adapted ports still use checked-in target settings.
The guest does not bootstrap its own toolchain or recreate the host Ninja
dependency database. Changing unlisted platform probes or adding source
files to the profile requires another export. After changing a supported
option in `make menuconfig`, Ninja rebuilds affected translation units on
the next `make packages`. For example, set Hello to `--prefix=/usr` and
check `/work/packages.inc` for `/usr/bin/hello.exe`.

Run `make packages` to build only the selected commands, then `make` to
include them in the image. Deselecting a package removes it from the next
image even if its old binary remains under `/work`.

Make configures `/work` and runs Ninja with two jobs. Use `make JOBS=1`
on a memory-constrained guest. The first build can take many minutes
under CPU emulation. Rerun `make` to resume. `make kernel`, `make base`
and `make shell` select individual targets. The complete image is
`/work/efi64dos.img`. Use a fresh development copy if `/work` contains
an older Unix Makefiles build. The two generators use different caches.

GCC and NASM generate kernel objects and LLD links
PE32+ images. GCC handles Bash files requiring compiler builtins or
assembly. TinyCC compiles the other Bash sources and links the EDOS shell.
Re-export after changing the host source list or host profile. Guest selections
are saved in `/src/.config` and do not need another host build.

## Extract and boot the result on the host

After shutting down the VM, set `DISK` to your development copy. The
selfdev profile starts EFS at sector 8192. Use a new destination for
`efsctl get`. This example uses Homebrew QEMU firmware.

```sh
DISK=system/build/selfdev/efi64dos.img
dd if="$DISK" of=build/development.efs bs=512 skip=8192
system/build/selfdev/legacy/efsctl get build/development.efs /work/efi64dos.img build/minimal.img
FW="$(brew --prefix qemu)/share/qemu"
cp "$FW/edk2-i386-vars.fd" build/minimal-vars.fd
qemu-system-x86_64 -cpu max -m 2048 -device virtio-rng-pci \
  -drive if=pflash,format=raw,readonly=on,file="$FW/edk2-x86_64-code.fd" \
  -drive if=pflash,format=raw,file=build/minimal-vars.fd \
  -drive if=ide,format=raw,file=build/minimal.img
```

Set the new root password at first boot and log in as `root`. Try
`pwd`, `echo "$BASH_VERSION"` and `help`. Use `runit reboot` for an
orderly reboot.
