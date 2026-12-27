# EFI64-DOS

EFI64-DOS is an experimental x86-64 operating system with UEFI and BIOS loaders, a DOS shell, an internal x86 emulator and an embedded Java runtime.

## Clone the workspace

The [EFI64-DOS organization](https://github.com/EFI64-DOS) maintains each component in a separate repository. [EFI64-DOS/system](https://github.com/EFI64-DOS/system) contains the combined build and documentation. CMake looks for the other repositories alongside `system/` by directory name.

Run these commands from the directory where you want to create the workspace. If you already cloned some components, the loop skips those directories.

```sh
mkdir -p efi64dos-workspace
cd efi64dos-workspace
for repo in system boot legacy shared kernel emu2 avian zlib newlib curses qemu test doom quake; do
  if [ ! -d "$repo" ]; then
    git clone "https://github.com/EFI64-DOS/$repo.git" "$repo" || break
  fi
done
```

Run the remaining commands from `efi64dos-workspace/`. In CLion, open `system/CMakeLists.txt` for the combined build. The workspace directory itself does not need a Git repository.

For a [build without bundled applications](#install-the-userland-sdk), omit `test`, `doom` and `quake` from the loop and configure with `-DBUILD_BUNDLED_APPS=OFF`. CMake fetches third-party sources into each component’s ignored `upstream/` directory. The organization repositories are independent checkouts, so `git clone --recursive` on `system` alone will not populate the workspace.

## Workspace layout

| Repository | Responsibilities |
| --- | --- |
| [system](https://github.com/EFI64-DOS/system) | Combined CMake build, toolchains, SDK packaging and documentation |
| [boot](https://github.com/EFI64-DOS/boot) | UEFI loader, boot menu configuration and default startup script |
| [legacy](https://github.com/EFI64-DOS/legacy) | BIOS and Multiboot loaders, disk and CD image targets |
| [shared](https://github.com/EFI64-DOS/shared) | Boot handoff, menu parser and serial I/O |
| [kernel](https://github.com/EFI64-DOS/kernel) | Native kernel, console, filesystems, shell and directory bridge |
| [emu2](https://github.com/EFI64-DOS/emu2) | DOS emulator, JIT and compatibility headers |
| [avian](https://github.com/EFI64-DOS/avian) | Java VM, host type generator, class library and kernel integration |
| [zlib](https://github.com/EFI64-DOS/zlib) | Compression routines linked into the kernel |
| [newlib](https://github.com/EFI64-DOS/newlib) | Native C runtime and SDK headers |
| [curses](https://github.com/EFI64-DOS/curses) | PDCursesMod library and EFI64-DOS terminal backend |
| [doom](https://github.com/EFI64-DOS/doom) | DoomGeneric port and platform adapter |
| [quake](https://github.com/EFI64-DOS/quake) | QuakeGeneric port and platform adapter |
| [test](https://github.com/EFI64-DOS/test) | Native example executables, Java example and DOS assembly programs |
| [qemu](https://github.com/EFI64-DOS/qemu) | FAT and ISO image builders |

## Source license

Copyright © 2026 EFI64-DOS contributors. Original EFI64-DOS code is licensed under the [GNU General Public License, version 2 only](LICENSE) (SPDX `GPL-2.0-only`), without warranty. Third-party material retains its own terms. See [THIRD_PARTY.md](THIRD_PARTY.md), including the separate license for the console glyphs.

## Build

The current toolchain targets an Apple Silicon macOS host with Xcode command-line tools, CMake 4.4 or newer, Ninja, Git, Homebrew LLVM and LLD under `/opt/homebrew`, NASM, Python 3, and a JDK with macOS JNI headers and Java 8 source and target support. A compatible OpenJDK is recommended. Set `JAVA_HOME` or configure with `-DBOOT_JDK=/path/to/Contents/Home` to override the macOS default JDK.

Two external prerequisites are specific to this port. Install x86-64 GNU-EFI headers under `/usr/local/include/efi` and the target Newlib headers and static libc/libm under `/usr/local/efi64dos-newlib/x86_64-elf`. The development machine uses Newlib 4.3.0.20230120. Its configuration targets x86_64-elf with --disable-newlib-supplied-syscalls and --disable-multilib. The target compiler is Clang with --target=x86_64-unknown-windows -ffreestanding -fno-stack-protector -mno-red-zone -fshort-wchar -U_WIN32 -U_WIN64 -D__wchar_t=__newlib_wchar_t, using llvm-ar and llvm-ranlib. These prerequisites are not fetched by CMake. Check the paths in `system/cmake/Platform.cmake` and `system/x86_64-efi-toolchain.cmake` if your installation differs.

```sh
cmake -S system -B cmake-build-debug -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$PWD/system/x86_64-efi-toolchain.cmake" -DCMAKE_BUILD_TYPE=Debug
cmake --build cmake-build-debug --target KERNEL.EXE -j4
cmake --build cmake-build-debug --target bootdisk legacy -j4
```

During configuration each dependency's `CMakeLists.txt` passes a pinned revision and any local patch to [the fetch helper](cmake/Dependencies.cmake). It downloads missing trees from GitHub and applies the [`emu2/emu2.patch`](https://github.com/EFI64-DOS/emu2/blob/main/emu2.patch), [`avian/avian.patch`](https://github.com/EFI64-DOS/avian/blob/main/avian.patch), [`doom/doomgeneric.patch`](https://github.com/EFI64-DOS/doom/blob/main/doomgeneric.patch) and [`newlib/newlib.patch`](https://github.com/EFI64-DOS/newlib/blob/main/newlib.patch) patches. Existing checkouts are left in place. Preserve local edits and move the corresponding `upstream/` aside before changing a pin or patch. Keep changes intended for publication in the owning project's patch.

Build the standalone ports with `cmake --build cmake-build-debug --target CURSES.EXE DOOM.EXE QUAKE.EXE -j4`. The build does not fetch game data or add these executables to the boot disk.

### Install the userland SDK

Use a fresh build directory for the SDK. `BUILD_BUNDLED_APPS` defaults to `ON`. Turning it off skips the DoomGeneric and QuakeGeneric downloads, disables all five native application targets and omits the samples from the boot disk. PDCursesMod remains a library dependency.

```sh
cmake -S system -B build/sdk -G Ninja -DCMAKE_TOOLCHAIN_FILE="$PWD/system/x86_64-efi-toolchain.cmake" \
  -DBUILD_BUNDLED_APPS=OFF
cmake --build build/sdk -j4
cmake --install build/sdk --prefix "$PWD/build/stage"
sudo cmake --install build/sdk --prefix /usr/local/efi64dos-sdk
```

The last command installs system-wide. Skip it to use the staged SDK directly. A new build defaults to `/usr/local/efi64dos-sdk`. Use an explicit `--prefix` for older caches. The SDK contains public headers, COFF static libraries, runtime syscall source, CMake targets and the userland toolchain. Keep the target Newlib installation available. See [Build an out-of-tree application](NATIVE_C.md#build-an-out-of-tree-application).

To build just one application subproject using the staged SDK, run the following commands from the workspace directory. Replace `doom` with `quake` or `test` as needed.

```sh
cmake -S doom -B build/doom -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$PWD/build/stage/lib/cmake/efi64dos/efi64dos-toolchain.cmake"
cmake --build build/doom -j4
```

### Native programs

The Newlib checkout supplies the EFI64-DOS application runtime and selected C implementations for the Microsoft x64 ABI. CMake still links the installed target archives. Build just the sample with `cmake --build cmake-build-debug --target HELLO.EXE`. The `bootdisk` target includes both `HELLO.EXE` and [SKETCH.EXE](https://github.com/EFI64-DOS/test/blob/main/src/sketch.c) at the root of the menu disk.

Native API version 4 adds [non-blocking key press and release events](NATIVE_C.md#poll-key-presses-and-releases). Programs can also use [monotonic clocks](NATIVE_C.md#measure-elapsed-time), Newlib file streams on mounted FAT drives and framebuffer drawing through [`newlib/include/efi64dos.h`](https://github.com/EFI64-DOS/newlib/blob/main/include/efi64dos.h). Rebuild the kernel and native applications together. If an older local `newlib/upstream` lacks `kbd_poll_event` in `newlib/libc/sys/efi64dos/syscalls.c`, preserve your changes and move that checkout aside before configuring again. CMake will fetch the pinned source and apply the updated patch.

See [Writing native C programs](NATIVE_C.md) for examples using `int main(void)` and `int main(int argc, char **argv)`, build instructions, supported Newlib functions and current limitations.

The build generates `cmake-build-debug/classpath.jar` from Avian sources. For Java commands, place it at the root of the guest's C: drive before preparing a new installation. Preserve any existing Windows sector store and its underlying FAT layout. The kernel build also stages the kernel in `qemu/esp/EFI/BOOT`.

## Run

Boot the generated menu disk alone with SeaBIOS in QEMU.

```sh
qemu-system-x86_64 -m 512 -vga std \
  -drive format=raw,snapshot=on,file=cmake-build-debug/efi64dos.img
```

For UEFI, add `-bios /path/to/OVMF.fd` using your own firmware. Select the DOS prompt and run `hello.exe`. Type a few letters, press `z` to exit, then run `ver` to confirm the shell resumed. Run `sketch.exe` to draw with the keyboard. Press `S` to save and `Q` to quit. Snapshot mode discards changes when QEMU exits. Edit [`boot/blcfg.plist`](https://github.com/EFI64-DOS/boot/blob/main/blcfg.plist) and rebuild `bootdisk` to change the kernel path or menu entries. Each entry may run up to four shell commands. Only use trusted kernels and startup commands.

The Windows menu option requires a separately installed, licensed copy of Windows on a FAT drive. To use an existing QEMU ESP directory, append `-drive format=raw,file=fat:rw:qemu/esp` to the command above. This drive is writable and takes C: in place of the menu disk. Back it up and run only one VM against it at a time. No operating system media, product keys or firmware are included.

### Boot from ISO or CD-ROM

Build the El Torito ISO and boot it with a virtual IDE CD-ROM.

```sh
cmake --build cmake-build-debug --target bootiso -j4
qemu-system-x86_64 -m 512 -vga std -boot order=d \
  -cdrom cmake-build-debug/efi64dos.iso
```

For UEFI, add `-bios /path/to/OVMF.fd`. For physical media, burn `efi64dos.iso` as a disc image. Use the existing `efi64dos.img` for USB drives. Both CD boot entries use the same FAT16 boot volume and boot menu ([`boot/blcfg.plist`](https://github.com/EFI64-DOS/boot/blob/main/blcfg.plist)). The shell sees the read-only outer ISO9660 filesystem. The kernel supports IDE ATAPI and SATA AHCI optical drives.

On CD boot the shell selects the first disc marked with the `EFI64DOS` system identifier. Attach only one such disc. It becomes `C:` on a CD-only system or the next drive after all FAT volumes. With one hard disk, for example, startup runs from `D:\AUTOEXEC.BAT`. Change to `C:` to write files. If the boot disc cannot be mounted, the shell skips automatic commands.

### AUTOEXEC.BAT

The shell runs the root startup file once before the selected menu entry's commands. Disk boots use the mounted FAT `C:\AUTOEXEC.BAT`. Inserting a CD during a disk boot does not start its script. Only use trusted startup media.

Edit [`boot/AUTOEXEC.BAT`](https://github.com/EFI64-DOS/boot/blob/main/AUTOEXEC.BAT) and rebuild `bootdisk` or `bootiso`. To use another file, configure with `-DAUTOEXEC_FILE=/absolute/path/to/AUTOEXEC.BAT`. Set `-DAUTOEXEC_FILE=` to omit it. For the separate QEMU directory-backed FAT drive, place the file directly in `qemu/esp/`.

```bat
@ECHO OFF
REM Run these commands on startup
CLS
VER
ECHO Starting the keyboard demo
HELLO.EXE
```

Use ordinary shell commands, one per line. `@` suppresses command echo for one line, `ECHO ON` and `ECHO OFF` control subsequent lines, and `REM` or `::` introduce comments. A failed drive or directory change stops the remaining script. Use plain text with CRLF or LF endings, up to 32 KiB total and 127 bytes per command. The shell skips oversized commands. DOS batch variables, branching and nested batch files are unsupported. The sample executables are included only with `BUILD_BUNDLED_APPS=ON`.

## Contributing across repositories

Commit and push changes from the repository that owns the files. For changes spanning multiple repositories, link the related pull requests and describe which revisions to build together. Keep local guest files in `qemu/esp/` and preserve changes to downloaded sources in the owning repository’s patch. See [third-party notices](THIRD_PARTY.md) before distributing binaries.
