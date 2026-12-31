# Building a writable EFI64-DOS disk

Run the commands from the parent of `system/`. Install the [host
prerequisites](README.md#build) first. Use Python 3.9 or newer. The classic
ncurses menu uses Linux v6.12 [mconf and lxdialog](tools/kconfig/mconf/README.md).
The first invocation builds the host tool with a C compiler, Bison, Flex
and ncurses development headers. No Linux checkout or pip install is needed.
The bundled Kconfiglib 14.1.0 ([ISC](tools/kconfig/LICENSE.txt)) resolves
settings for the image builder.

## Pick an image

```sh
make -C system defconfig PROFILE=desktop
make -C system menuconfig
make -C system image JOBS=4
```

Use arrows and Enter to navigate, Space to toggle, / to search, ? for help,
then press Esc twice to leave each menu and choose Yes when prompted to
save. Tab moves between Select, Exit, Help, Save and Load. Relative file
names are resolved under `system/`. Use a terminal at least 80×19.
The settings live in `system/.config`. Use `make -C system pymenuconfig`
for the previous Python curses interface. The classic menu is
also available as the CMake target `menuconfig`. Use the Makefile above to
apply the settings to the direct image. Ordinary CMake builds without
`EFI64DOS_CONFIG` keep the installer workflow.

| PROFILE | Starting selection | EFS |
| --- | --- | --- |
| minimal | Bash, core commands, login and runit, shared command aliases | 16 MiB |
| offline | Minimal with automatic DHCP disabled | 16 MiB |
| default | Console utilities, TLS, guest SDK and TinyCC | 64 MiB |
| desktop | Default plus Explorer, GUI clients, examples and games | 64 MiB |

## Package selection

Open **Packages** to select individual commands, accounts, filesystems,
desktop programs, examples, runtimes and development tools. Space toggles
a selection. Enter opens a submenu where available. Use Help to inspect
constraints. For example, NTFS-3G selects FUSE, Git selects TLS, and GCC
selects the SDK, Make and binutils. `make -C system packages` builds the
selected package inputs. `make -C system image` also builds the boot disk.

**Core libraries** sets the linkage of the command runtime, zlib and archive
engine. Dynamic is the default. Standalone programs, firmware and the kernel
keep their own ABI requirements. Prebuilt toolchains keep their original
linkage. Static linking can require a larger EFS partition.

The host passes space-separated `--enable-`, `--disable-`, `--with-` and
`--without-` arguments to the upstream scripts for target CPython, shadow,
binutils, GCC, the ncurses generator and procps' ncurses dependency. Use
a fresh GCC work directory when changing its configuration. Target and
prefix arguments are fixed by the port. Options that change an ABI or
require unavailable libraries may fail during the upstream build.

The shared [guest menu reference](selfhost/README.md) describes the
native command recipes and Bash settings. The guest compiles native packages and their
libraries from exported sources. Use the per-package options for supported
target switches. Other platform probes remain fixed at export time.

For optional NTFS support, select **Packages → Filesystems → NTFS-3G**. The direct image
includes the native daemon. See `ntfs-3g/README.md` in the workspace for
device identification, mounting and unmounting.

All presets require local sources by default. Options from optional sibling
repositories appear when their Kconfig files are present. Required libraries
and boot dependencies are identified in the menu. Reset with `defconfig` to
change presets, since explicit settings in a saved config override defaults.
`olddefconfig` fills in new defaults. `savedefconfig` writes the overrides
to `system/defconfig`. To keep several builds, pass e.g.
`O=build/small KCONFIG_CONFIG=build/small.config` on every invocation.
Paths are relative to system/. Increase the EFS size for large packages
and leave space for user files and filesystem metadata. The compact boot
volume and partition offset add 4 MiB. Hard-linked aliases share writes.

## Boot

Use a fresh filename for the working copy. Rebuilding replaces the generated
disk and can discard any files you saved directly on it.

```sh
cp -n system/build/source/efi64dos.img my-edos.img
qemu-system-x86_64 -cpu max -smp 4 -m 3072 -device virtio-rng-pci \
  -netdev user,id=n0 -device e1000,netdev=n0,romfile= \
  -drive file=my-edos.img,format=raw,if=none,id=systemdisk -boot c \
  -device ahci,id=sata -device ide-hd,drive=systemdisk,bus=sata.0,bootindex=1
```

Set the root password twice and log in as root. Run `gui` on a desktop
image. Keep the unenrolled disk private. The first person to boot it can
set the password. Direct builds omit Setup and the installation manifest.

## Transfer sources to an offline machine

The port repositories and their upstream source trees are separate inputs.
A recursive checkout alone can lack ignored upstream directories. On a
prepared machine with the desired profile, build the image once and run
`make -C system distfiles`. This packs the selected local upstream trees
into `system/build/source/distfiles.tar.gz` without Git metadata. To prepare
missing dependencies on a connected host, temporarily disable “Require local
source trees and cached archives” and build. Enable it again before saving
the config for transfer. Some ports require manual source preparation.

Copy the matching sibling port sources, the saved .config and the archive
to the offline host. In a fresh workspace with no existing upstream trees:

```sh
tar -xzf /path/to/distfiles.tar.gz
cp /path/to/saved.config system/.config
make -C system image
```

The archive is a local convenience, not a release artifact. It can contain
local edits to upstream sources. Host compilers, installed SDK prerequisites,
Rust toolchains, Rust Git objects and Cargo caches, guest tool stages and
external overlays must be supplied separately. For the optional shadow
tools, supply `.local/distfiles/shadow-4.18.0.tar.xz` in the workspace.
For procps, Python or shadow tools, the Linux loader build uses LLVM
compiler-rt sources. Git and native Rust use a prepared local stage via
`CMAKE_ARGS='-DDEVELOPER_TOOLS_ROOT=/absolute/path/to/stage'`.

To add local guest files, lay them out under a directory such as
`/tmp/guest/usr/bin/` and pass
`CMAKE_ARGS='-DEFI64DOS_ROOTFS=/tmp/guest'` to make. Avoid collisions with
selected files. CMake caches these paths, so pass an empty value to clear
one. Dependencies are resolved on the build host. The guest does not need
Setup or network access to finish creating the system.

## Experimental guest builds

Build `cmake/build.sh` and `ninja/build.sh` before selecting the corresponding
guest tools. `CONFIG_GUEST_MCONF` installs Linux mconf with native ncurses.
For a ready-to-build `/src` tree, prepare the [development disk](selfhost/README.md).
Inside EFI64-DOS run `cd /src`, `make menuconfig`, then `make`. The guest
menu configures the minimal UEFI image independently of the host profile.
