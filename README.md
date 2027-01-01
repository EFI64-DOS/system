# EFI64-DOS

EFI64-DOS is an experimental x86-64 operating system for BIOS and UEFI machines. It boots from EFS, starts services with runit and gives each user a GNU Bash shell. Run `gui` to open the optional desktop with Explorer, windowed terminals, Preferences and Task Manager.

Native EDOS applications run in user mode with separate address spaces. The system also includes an emulator for DOS programs and an optional JamVM runtime for Java. Hardware support and application compatibility are still evolving. Start with a disposable virtual disk.

## Try the latest installer in QEMU

[Download EFI64DOS-Installer.iso](https://github.com/EFI64-DOS/system/releases/latest/download/EFI64DOS-Installer.iso) · [Release notes](https://github.com/EFI64-DOS/system/releases/latest)

Install QEMU with `qemu-system-x86_64` and `qemu-img`. In a POSIX shell, run this from the directory containing the downloaded ISO. It creates a **new 1 GiB virtual disk** and starts the BIOS installer with four virtual CPUs, 3 GiB of RAM and user-mode networking. The command stops if `efi64dos-vm` already exists.

```sh
test -f EFI64DOS-Installer.iso &&
mkdir efi64dos-vm &&
qemu-img create -f raw efi64dos-vm/disk.img 1G &&
qemu-system-x86_64 -cpu max -smp 4 -m 3072 -device virtio-rng-pci \
  -netdev user,id=n0 -device e1000,netdev=n0,romfile= \
  -drive file=efi64dos-vm/disk.img,format=raw,if=ide \
  -boot d -cdrom EFI64DOS-Installer.iso
```

1. Choose **Install EFI64-DOS** for text Setup or **Graphical Setup (experimental)** for Express or Custom installation.
2. Select the new 1 GiB disk. In text Setup, press **W** to partition the blank disk. **This erases the selected disk.**
3. The base system installs offline. For downloads, use text or Custom Setup. Selecting **Cargo** also selects **Git** and **rustc**. DHCP starts automatically.
4. Enter your name, login, hostname and password. Check the disk and partition plan before confirming both warnings.

### Boot the installed system

After Setup reports success, close QEMU. From the same directory, run this command for subsequent boots. It reuses the disk and leaves the ISO detached.

```sh
qemu-system-x86_64 -cpu max -smp 4 -m 3072 -device virtio-rng-pci \
  -netdev user,id=n0 -device e1000,netdev=n0,romfile= \
  -drive file=efi64dos-vm/disk.img,format=raw,if=ide
```

At the boot menu, press **Enter** on **EFI64-DOS prompt**. Sign in with the account you created. Try `uname -a`, `nproc`, `ls -l /` and `ps`.

If you installed the desktop, run `gui` and press **Ctrl+T** to open a terminal. Choose **Start → Exit to shell** to return to Bash. From the console, run `sudo /usr/bin/SETUP.EXE` to add components or check for updates.

[Build from source](#clone-the-workspace) · [Install the SDK](#install-the-userland-sdk) · [Write a native program](NATIVE_C.md) · [Installation and partitioning](#install-efi64-dos)

## Screenshots

These QEMU captures show development builds and the 0.1.0 installer and Rust toolchain. Select an image to enlarge it.

| Task Manager | Explorer and terminals |
| :---: | :---: |
| [![Task Manager listing open windows](docs/screenshots/desktop-apps.png)](docs/screenshots/desktop-apps.png) | [![Explorer and a terminal running ps](docs/screenshots/explorer-processes.png)](docs/screenshots/explorer-processes.png) |
| **Display and clock preferences** | **Cargo compiling and running Hello, world!** |
| [![Display and clock preferences](docs/screenshots/preferences.png)](docs/screenshots/preferences.png) | [![Cargo compiling and running Hello, world!](docs/screenshots/cargo.png)](docs/screenshots/cargo.png) |
| **SDL3 color demo** | **GLFW orbit demo** |
| [![SDL3 color demo](docs/screenshots/sdl3.png)](docs/screenshots/sdl3.png) | [![GLFW orbit demo](docs/screenshots/glfw.png)](docs/screenshots/glfw.png) |
| **Express and Custom Setup** | **Selecting Git, rustc and Cargo** |
| [![Express and Custom Setup](docs/screenshots/setup-type.png)](docs/screenshots/setup-type.png) | [![Selecting Git, rustc and Cargo](docs/screenshots/components.png)](docs/screenshots/components.png) |

## Clone the workspace

Clone [EFI64-DOS/efi64-dos](https://github.com/EFI64-DOS/efi64-dos) to get the component repositories at their pinned revisions. Git places them alongside `system/` in the layout CMake expects.

```sh
git clone --recurse-submodules https://github.com/EFI64-DOS/efi64-dos.git
cd efi64-dos
```

The local procps port builds upstream process tools for the Linux ELF
personality. Try `ps aux`, `top`, `free -m`, `pmap 1` and `watch uptime`.
Place `procps/` next to `system/` before configuring this build.
New EFS formats include an ordered metadata journal. Existing installations
keep their original format during in-place updates.

Run the [build commands](#build) from `efi64-dos/`. In CLion, open `system/CMakeLists.txt` for the combined build. For a [build without bundled applications](#install-the-userland-sdk), configure with `-DBUILD_BUNDLED_APPS=OFF`. CMake fetches additional third-party sources into each component’s ignored `upstream/` directory.

If you already cloned the umbrella repository without submodules, run `git submodule update --init --recursive` from its root. To update an existing workspace to the latest pinned revisions, run both commands below.

```sh
git pull --ff-only
git submodule update --init --recursive
```

Install Homebrew `ca-certificates` or pass `-DTLS_ROOTS=/path/to/public.pem` at configure time. Use a current public Mozilla bundle without local additions. The build uses the Debian converter from the pinned `ca-certificates/` submodule and accepts only certificates present in the configured public bundle. It adds newer roots absent from the Debian snapshot. Run `cmake --build cmake-build-debug --target tls-roots` to regenerate `ca-certificates.crt`.

## Workspace layout

| Repository | Responsibilities |
| --- | --- |
| [system](https://github.com/EFI64-DOS/system) | Combined CMake build, utility programs, toolchains, SDK packaging and documentation |
| [boot](https://github.com/EFI64-DOS/boot) | UEFI loader and boot menu configuration |
| [legacy](https://github.com/EFI64-DOS/legacy) | BIOS and Multiboot loaders, disk and CD image targets |
| [shared](https://github.com/EFI64-DOS/shared) | Boot handoff and menu parser |
| [efs](https://github.com/EFI64-DOS/efs) | EFS1 kernel driver, boot reader, image tool and read/write FUSE wrapper |
| [kernel](https://github.com/EFI64-DOS/kernel) | Process isolation, scheduling, system calls and virtual filesystems |
| [gui](https://github.com/EFI64-DOS/gui) | Graphical desktop, Explorer, applets and optional Chicago95 icons |
| [gnu](https://github.com/EFI64-DOS/gnu) | Bash, Coreutils, Gnulib, Awk, grep, sed, Wget, nano and the optional GCC toolchain |
| [drivers](https://github.com/EFI64-DOS/drivers) | Storage, Ethernet, PS/2 and USB HID input, framebuffer console, serial and SDK HAL |
| [net](https://github.com/EFI64-DOS/net) | Ethernet API and shell diagnostics |
| [lwip](https://github.com/EFI64-DOS/lwip) | IPv4 stack, DHCP, DNS, TCP and UDP kernel support |
| [installer](https://github.com/EFI64-DOS/installer) | Text and graphical Setup, partition editor, package installation and updates |
| [emu2](https://github.com/EFI64-DOS/emu2) | DOS emulator, JIT and compatibility headers |
| [Nuklear](https://github.com/EFI64-DOS/Nuklear) | Native widgets for AWT and Swing |
| [runit](https://github.com/EFI64-DOS/runit) | PID 1, service supervisor and boot scripts |
| [musl-libc](https://github.com/EFI64-DOS/musl-libc) | Static C runtime for EDOS programs and init |
| [openssl](https://github.com/EFI64-DOS/openssl) | Ring 3 OpenSSL HTTPS service |
| [sudo](https://github.com/EFI64-DOS/sudo) | Native sudo frontend and upstream command resolution and execution |
| [shadow](https://github.com/EFI64-DOS/shadow) | Shadow account parsers, PAM support and account utilities |
| [jamvm](https://github.com/EFI64-DOS/jamvm) | Java interpreter, GNU Classpath build and AWT peers for GUI.EXE |
| [zlib](https://github.com/EFI64-DOS/zlib) | Compression routines linked into the kernel |
| [newlib](https://github.com/EFI64-DOS/newlib) | Kernel build dependency. Deprecated for applications. Use [musl libc](https://github.com/EFI64-DOS/musl-libc). |
| pkgconf | Guest pkg-config command and [library discovery](NATIVE_C.md#guest-sdk-paths) |
| [ncurses](https://github.com/EFI64-DOS/ncurses) | ncurses library and EFI64-DOS terminal backend |
| [doom](https://github.com/EFI64-DOS/doom) | DoomGeneric port and platform adapter |
| [tinycc](https://github.com/EFI64-DOS/tinycc) | EDOS v1 C compiler for macOS and EFI64-DOS, bundled as `TCC.EXE` with `DEMO.C` |
| [quake](https://github.com/EFI64-DOS/quake) | QuakeGeneric port and platform adapter |
| [test](https://github.com/EFI64-DOS/test) | Native example executables, Java example and DOS assembly programs |
| [git](https://github.com/EFI64-DOS/git) | Native Git and HTTPS transport |
| [rust](https://github.com/EFI64-DOS/rust) | Rust SDK, guest rustc, linker and Cargo |
| [llvm](https://github.com/EFI64-DOS/llvm) | LLVM libraries and tools for the guest |
| [nasm](https://github.com/EFI64-DOS/nasm) | Host and guest assembler |
| [SDL](https://github.com/EFI64-DOS/SDL) and [glfw](https://github.com/EFI64-DOS/glfw) | Optional multimedia and windowing libraries |
| [qemu](https://github.com/EFI64-DOS/qemu) | FAT, EFS and ISO image builders |

## Source license

Copyright © 2026 EFI64-DOS contributors. Original EFI64-DOS code is available under [GPL-2.0-only OR GPL-3.0-or-later](LICENSE), at your option. Original [SDK code](SDK-LICENSE.md) uses the [MIT License](LICENSE.MIT). Third-party material retains its own terms. See [THIRD_PARTY.md](THIRD_PARTY.md), including the separate license for the console glyphs.

## Direct boot from source

With the [host prerequisites](#build) and local upstream sources in place,
run these commands from the workspace. The bundled terminal menu lets you
pick applications, kernel resource limits and the writable partition size.

```sh
make -C system defconfig PROFILE=minimal
make -C system menuconfig
make -C system image
```

Boot a copy of `system/build/source/efi64dos.img` and set a root password at
first boot. Setup and GitHub package downloads are skipped. See the
[offline build guide](KCONFIG.md) for the desktop preset, source archive,
QEMU command and optional local files.

## Build

For an interactive source build from a flat workspace, run the script below
from the workspace root. It fetches missing repositories listed by the
EFI64-DOS umbrella checkout, opens the classic `menuconfig` interface, then
configures and builds the image after you exit the menu. The combined CMake
build fetches pinned third-party source checkouts as needed. Existing source
directories and local changes are left in place.

```sh
./system/build-source.sh
```

Pass Make variable assignments such as `JOBS=8` or `O=build/my-image` as
arguments to the script. The script needs Git, Python 3, CMake, Ninja and
the cross toolchain described below. The resulting image is in the selected
build directory.

OpenSSL configuration also requires Perl and make. The current toolchain targets an Apple Silicon macOS host with Xcode command-line tools, CMake 4.4 or newer, Ninja, Git, Homebrew LLVM and LLD under `/opt/homebrew`, NASM, Python 3, and a JDK 8 for compiling GNU Classpath. The optional Chicago95 icon pack needs Pillow. Set `-DJAMVM_JDK=/path/to/Contents/Home` to override the JDK found by `/usr/libexec/java_home -v 1.8`.

Two external prerequisites are specific to this port. Install x86-64 GNU-EFI headers under `/usr/local/include/efi` and the target Newlib headers and static libc/libm under `/usr/local/efi64dos-newlib/x86_64-elf`. The development machine uses Newlib 4.3.0.20230120. Its configuration targets x86_64-elf with --disable-newlib-supplied-syscalls and --disable-multilib. The target compiler is Clang with --target=x86_64-unknown-windows -ffreestanding -fno-stack-protector -mno-red-zone -fshort-wchar -U_WIN32 -U_WIN64 -D__wchar_t=__newlib_wchar_t, using llvm-ar and llvm-ranlib. These prerequisites are not fetched by CMake. Check the paths in `system/cmake/Platform.cmake` and `system/x86_64-efi-toolchain.cmake` if your installation differs.

```sh
cmake -S system -B cmake-build-debug -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$PWD/system/x86_64-efi-toolchain.cmake" -DCMAKE_BUILD_TYPE=Debug
cmake --build cmake-build-debug --target KERNEL.EXE -j4
cmake --build cmake-build-debug --target installer-iso -j4
cmake --build cmake-build-debug --target bootdisk legacy -j4
```

During configuration each dependency's `CMakeLists.txt` passes a pinned revision and any local patch to [the fetch helper](cmake/Dependencies.cmake). It downloads missing trees from GitHub and applies the [`emu2/emu2.patch`](https://github.com/EFI64-DOS/emu2/blob/main/emu2.patch) and [`doom/doomgeneric.patch`](https://github.com/EFI64-DOS/doom/blob/main/doomgeneric.patch) patches. TinyCC and JamVM apply their EDOS patches to build-directory copies. JamVM uses the pinned ingelabs Classpath checkout in `jamvm/classpath-upstream`. Nuklear and shadow use their own `upstream/` checkouts. The shadow patch applies to a build-directory copy. Existing checkouts are left in place. Preserve local edits and move the corresponding `upstream/` aside before changing a pin or patch. Keep changes intended for publication in the owning project's patch.

Build the standalone ports with `cmake --build cmake-build-debug --target CURSES.EXE DOOM.EXE QUAKE.EXE -j4`. Development images include these executables when bundled applications are enabled. The installer offers them as downloads. Supply game data separately.

### Optional SDL3 and GLFW multimedia SDK

Place the downstream `SDL` and `glfw` directories beside `system`, each with its upstream source checkout as described in its README. From the workspace root, enable both libraries in a configured build and build the standalone examples against a staged SDK.

```sh
cmake -S system -B cmake-build-debug -DBUILD_MULTIMEDIA=ON
cmake --build cmake-build-debug --target bootdisk efi_sdl efi_glfw -j4
cmake --install cmake-build-debug --prefix "$PWD/build/media/sdk"
for port in SDL glfw; do
    cmake -S "$port/examples" -B "build/media/$port" \
        -DCMAKE_TOOLCHAIN_FILE="$PWD/build/media/sdk/lib/cmake/efi64dos/efi64dos-toolchain.cmake"
    cmake --build "build/media/$port"
done
```

Copy `SDLTEST.EXE` and `GLFWTEST.EXE` from their build directories into `/bin` on the guest disk. Run them directly on a console or start `GUI` and press Ctrl+T for a terminal. Use a matching kernel and Explorer for graphical sessions. The desktop reads visible strips from the application's live surface, so presentation can tear during updates. Console presentation centers the image and clips oversized frames. The option defaults to off and leaves the examples out of the installer.

### Install the userland SDK

Use a fresh build directory for the SDK. `BUILD_BUNDLED_APPS` defaults to `ON`. Turning it off skips the DoomGeneric, nano and QuakeGeneric downloads, omits the seven guest applications and the demo source from the boot images, and keeps the host EDOS linker and ncurses for the SDK. Keep `tinycc` and `gnu` in both configurations. The shell is mandatory.

```sh
cmake -S system -B build/sdk -G Ninja -DCMAKE_TOOLCHAIN_FILE="$PWD/system/x86_64-efi-toolchain.cmake" \
  -DBUILD_BUNDLED_APPS=OFF
cmake --build build/sdk -j4
cmake --install build/sdk --prefix "$PWD/build/stage"
sudo cmake --install build/sdk --prefix /usr/local/efi64dos-sdk
```

The last command installs system-wide. Skip it to use the staged SDK directly. A new build defaults to `/usr/local/efi64dos-sdk`. Use an explicit `--prefix` for older caches. The SDK contains public headers, COFF static libraries, runtime syscall source, CMake targets, the userland toolchain and the host `bin/edos-tcc` linker. Clang generates x64 COFF objects. The linker emits EDOS v1 applications directly. The kernel and firmware retain their boot formats. The installed SDK is self-contained for application builds. Newlib remains a kernel build dependency. See [Build an out-of-tree application](NATIVE_C.md#build-an-out-of-tree-application).

To build just one application subproject using the staged SDK, run the following commands from the workspace directory. Replace `doom` with `quake`, `tinycc` or `test` as needed.

```sh
cmake -S doom -B build/doom -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$PWD/build/stage/lib/cmake/efi64dos/efi64dos-toolchain.cmake"
cmake --build build/doom -j4
```

Run the following loop to rebuild example, game and compiler projects against the installed SDK.

```sh
for app in test doom quake tinycc; do
  cmake -S "$app" -B "build/system-sdk-apps/$app" \
    -DCMAKE_TOOLCHAIN_FILE=/usr/local/efi64dos-sdk/lib/cmake/efi64dos/efi64dos-toolchain.cmake &&
  cmake --build "build/system-sdk-apps/$app" -j4 || exit 1
done
```

### Experimental systemd subset

With the sibling `systemd` and `gcompat` ports present, configure with `-DBUILD_SYSTEMD=ON` and rebuild
`bootdisk` or `installer-iso`. Both managers are included. On a writable installation,
run `systemctl set-init systemd` as root and reboot. Use `systemctl set-init runit`
to return to the default at the next boot. The port supports simple, exec, notify and
oneshot services in `/etc/systemd/system`. It starts `getty@tty1.service` at boot and
launches the remaining eleven gettys on first use. The port includes
systemd-networkd and systemd-timedated with native EFI64-DOS backends,
IPv4 TCP/UDP socket activation, hierarchical
service slices and ordering against kernel-mounted filesystems. Inspect these
units with `systemctl --type=socket`, `--type=slice`, `--type=mount` or
`--type=target`. Run `systemctl daemon-reload` after
editing a unit and `systemctl enable NAME` to start it on subsequent boots. Existing runit scripts only run under runit.
See the sibling `systemd/README.md` for supported directives and recovery instructions.

### Ethernet

With runit and on installer media, EFI64-DOS starts DHCP on the first
supported Ethernet adapter (`net0`) before starting PID 1. Under systemd,
systemd-networkd starts DHCP using `/etc/systemd/network/20-wired.network`.
Startup continues while the shell and Setup poll for a lease
and complete address conflict detection. Use `dhcp` to wait for the lease and
print the address, subnet mask, gateway and DNS server. With no supported
adapter, the system boots offline.

Run `net` to see link state and counters for Intel, Realtek and NVIDIA nForce adapters.
Use `net off` to release them. Run `net test` only on an isolated two-adapter network.
See [the Ethernet README](https://github.com/EFI64-DOS/net#shell) for the QEMU hub
setup and kernel raw frame API.

### Network time

EFI64-DOS starts with the motherboard clock and any saved manual correction.
When the network acquires an address or reconnects, it automatically requests
time from `pool.ntp.org` or the server saved in **Preferences**. A failed
request leaves the clock running. SNTP replies are unauthenticated.
Use **Sync now** to try a different server and **Apply** to save it.

You can also request a sample manually.

```bat
ntp pool.ntp.org
```

The guest reuses the boot lease or requests one on `net0`, checks for address conflicts, resolves
the hostname through the DHCP-provided DNS server and requests a UTC sample
over UDP port 123. Expect several seconds on the first run. A numeric server
address also works. The command leaves the clock unchanged on failure.

Run `ntp` to see UTC and its source, `dhcp` to acquire or display a lease,
and `dns pool.ntp.org` to check name resolution. Use `net off` to release
the lease and close the NICs. QEMU user networking normally supplies DHCP
and DNS. The gateway itself need not provide NTP.

For a network without DHCP, use `ntp SERVER_IP LOCAL_IP [GATEWAY_IP]`.
This replaces any active DHCP configuration. Supply an assigned local IP
and include the gateway for an off-link server. For example, to query a
local time server on a network using the documentation prefix, run
`ntp 192.0.2.20 192.0.2.50`. The client accepts plain 48-byte SNTP replies
with dates in 2020–2099.

Use a trusted time server and network. Keep TLS certificate and hostname verification enabled.

### Native programs

Bundled Coreutils and native command-line tools use the [shared command runtime](NATIVE_C.md#shared-runtime-for-bundled-commands) in `/usr/lib64/libcommands1.dynll`. The SDK defaults to a static musl EDOS runtime for Microsoft x64. Both TinyCC compilers embed its headers and archive. Rebuild and reinstall the SDK after changing musl or its port. Rebuild all application objects and libraries when migrating from Newlib. Build just the sample with `cmake --build cmake-build-debug --target HELLO.EXE`. With `BUILD_BUNDLED_APPS=ON`, the development disk and CD images include `HELLO.EXE`, `SKETCH.EXE`, `CURSES.EXE`, `DOOM.EXE`, `QUAKE.EXE`, `NANO.EXE`, `TCC.EXE` and `DEMO.C` on EFS. Supply your own game data.

The native API supports [non-blocking key press and release events](NATIVE_C.md#poll-key-presses-and-releases). Programs can also use [monotonic clocks](NATIVE_C.md#measure-elapsed-time), musl file streams on mounted FAT and EFS drives and framebuffer drawing through [`musl-libc/port/efi64dos.h`](https://github.com/EFI64-DOS/musl-libc/blob/main/port/efi64dos.h). Rebuild the kernel, SDK, TinyCC and native applications together for [Ring 3 startup](NATIVE_C.md#startup-and-exit).

For host cross-compilation, follow the [Rust port instructions](https://github.com/EFI64-DOS/rust) to prepare `rust/upstream`. Enable `-DBUILD_RUST=ON` before building and installing the SDK. Add the installed SDK's `bin` directory to PATH and run `cargo efi64dos build --release` in a Cargo project. The port uses a pinned nightly compiler and supports native threads, TLS, process pipes, EFS file operations, IPv4 networking and the Rust test harness. See `rust/README.md` for prerequisites and `share/doc/efi64dos/rust/examples/hello` in the installed SDK for an example.

### Developer disk with NASM and Rust commands

The optional `tools-bootdisk` target builds `efi64dos-tools.img` separately from the installer. Stage the NASM and Rust guest packages under a common prefix following `nasm/README.md` and `rust/README.md`, then set `-DDEVELOPER_TOOLS_ROOT=/path/to/stage` when configuring CMake. NASM runs locally in the guest and produces Win64 COFF for TinyCC or flat binary output. For standalone Rust development, stage `rust/guest/native/build.py` as described in `rust/README.md`. Native rustc and upstream Cargo build projects inside the guest. The Rust bootstrap also stages native Git and its HTTPS remote helper. Cargo fetches public crates.io and Git dependencies over HTTPS and can reuse both caches offline. See the standalone guest compiler section of `rust/README.md` for QEMU networking and current limits.

See [Writing native C programs](NATIVE_C.md) for examples using `int main(void)` and `int main(int argc, char **argv)`, build instructions, supported musl functions and current limitations.

The Java runtime consists of `/bin/JAVA.EXE` and `/classpath.jar` on EFS. Install both files together. For graphical Java programs, run `gui`, open a terminal with Ctrl-T and run `java -cp /home/alice/classes MyApp` with your own class directory and main class. Each GUI terminal supports one AWT Frame or Swing JFrame. The Nuklear backend draws buttons, checkboxes, labels and Swing progress bars. See the [JamVM port notes](https://github.com/EFI64-DOS/jamvm) for limits.

Rebuild `bootdisk` or `bootiso` after changing the kernel, applications, boot files or installer.

## Boot volumes and file commands

The firmware loaders pass the EFS volume identifier to the kernel. On the dual-firmware disk, the boot EFS volume becomes `C:` even when other data disks are attached. It contains `KERNEL.EXE`, `/etc/runit/1`, the applications, optionally `classpath.jar`, and the installation manifest `INSTALL.LST`. The FAT16 ESP contains only `EFI/BOOT/BOOTX64.EFI` and `blcfg.plist`. On a standalone image it is `D:`. Both loaders resolve the kernel path on EFS with exact spelling. Rebuild old images before using this layout. Avoid attaching duplicate clones of one boot image at the same time.

### GNU Bash and Coreutils

Setup installs Bash, GNU Coreutils and the native system utilities together. Both `/bin/sh.exe` and `/bin/bash.exe` run GNU Bash. The default PATH is `/usr/bin:/bin`. Use `./name` for programs in the working directory. The shell searches for the .exe suffix automatically.

GNU Coreutils includes `arch basename cat dirname echo false head ls mkdir nproc printenv pwd rmdir sleep touch true tty uname unlink whoami yes`. Bash builtins take precedence. Use `type cat` to inspect command lookup and `/bin/echo.exe --version` for the external command. The port uses the kernel line editor, byte-oriented text and current modification times for touch. It does not include Readline or arbitrary timestamp setting.

GNU Awk runs as `awk` or `gawk`. The image also includes GNU sed, a GNU grep subset and the GNU Wget HTTPS subset. Native EFI64-DOS commands provide `cp mv rm find clear ps top killall uptime free df du`. The legacy `type.exe` alias runs GNU cat. Bash supplies both `sh` and `bash`. The [GNU tar port](https://github.com/EFI64-DOS/gnu/tree/main/tar) supports GNU and ustar archives and gzip. The image also includes `pax` and `cpio`.

Use `./program` for an extensionless EDOS file or a script starting with a shebang such as `#!/bin/bash` or `#!/bin/awk -f`. The kernel checks execute access, retains the original arguments and permits four interpreter levels. A root Bash session can also start extensionless DOS MZ executables. PE32+ files still go through the native loader.

The kernel requires `C:/bin/sh.exe` on the boot volume. It panics if the shell is missing. Upgrade the kernel, shell, runit binaries and startup scripts together. Setup creates `/bin`, `/usr/bin`, the [SDK directories](NATIVE_C.md#guest-sdk-paths) and an empty `/tmp` mount point on EFS.

The kernel mounts a fresh RAM-only filesystem at `/tmp` (`C:/tmp`) on every boot, including from the read-only CD. Its 16 MiB limit includes EFS metadata. File data uses heap blocks on demand. All terminals share this directory. Run `df -h /tmp` to check available space. Rebooting discards its contents. Any files from an older installation under the mount point remain hidden on disk. Use a persistent directory for files you want to keep.

After startup, Bash runs in Ring 3. Use `help` to see available built-ins, `sh -c "echo hello"` to run a command, and `sh script` to run a file. The shell supports pipes and redirection. Use forward slashes because Bash treats backslashes as escapes. Use `dos program.com` to start a DOS application. Press Ctrl-C to interrupt a foreground command, Ctrl-D for EOF or Ctrl-Z to suspend the foreground job.

Run `wget -O /tmp/page.html https://example.com/` to save a page. Native C programs can use the [SDK TLS and HTTPS calls](NATIVE_C.md#download-over-https) with the installed OpenSSL helper.

Run `wget --spider https://example.com/` to check HTTPS. The bundled client handles one HTTPS URL on port 443. Wget requests up to 7 MiB at a time. Downloads larger than the 8 MiB exchange limit require a server that supports byte ranges and returns a stable strong ETag. Save large archives on a writable disk with enough free space. The default `/tmp` holds only 16 MiB.

The OpenSSL helper reads `/etc/ssl/certs/ca-certificates.crt` on every request. To update trust, replace it as root with the generated PEM output, owned by root with mode `0644`. A missing or untrusted store prevents HTTPS downloads.

### Graphical desktop

Run `gui` to launch [the desktop](https://github.com/EFI64-DOS/gui#readme) from `/bin/GUI.EXE`.
Choose **Start → Preferences** or press **Ctrl+,** to configure display
resolution, local date and time, fixed UTC offset, NTP server, clock format
and desktop color. Root can
save these settings to `/etc/preferences.conf`. The bootloader applies a
new resolution on restart.
The display server starts `EXPLORER.EXE` to manage the desktop and windows.
Each folder window runs another Explorer process. Notes and Task Manager
run as `NOTES.EXE` and `TASKMGR.EXE`. All four executables belong in `/bin`. From a GUI terminal, run
`explorer /bin`, `notes` or `taskmgr` to open a window on the same desktop.
The published installer and clean-checkout source build use built-in icons. For a development build, `-DGUI_CHICAGO95=ON` enables the optional icon pack after fetching its artwork. Review its [terms](THIRD_PARTY.md) before redistribution.

Click Start or press F10 for shortcuts from `/home/<username>/.start`.
Ctrl-N opens another Explorer. Each folder opened from Start gets its own
window. Choose Terminal or press Ctrl-T to run another Bash session.
Use Alt-Tab to switch windows. Explorer, Notes and Task Manager run in
separate processes. Put icons in `Desktop` and save Notes
to `Documents` with F2. Click taskbar buttons to minimize or restore open
windows. Right-click the taskbar or press F12 for Task Manager. Use Insert
to launch programs, including background jobs such as `sleep 60 &`. Task
Manager shows processes across terminals, users, services, CPU, heap and
network activity. Update the kernel, GUI and musl-linked applications together.
Drag title bars to move windows and
the bottom-right grips to resize them. Choose **Start → Exit to shell** to return to Bash.

### Devices and mounted drives

C: remains `/`. Use `ls /mnt` to see other mounted drives. For example,
`/mnt/D/EFI` and `D:/EFI` access the same directory. Lowercase letters
also work. These aliases include read-only CD volumes. A drive can be
the EFI system partition, so check `df` before modifying files.

```sh
tty
free -h
df -h
du -sh /bin
echo hello > /dev/tty2
```

`tty` identifies standard input. `free` shows the kernel's managed heap,
`df` reports volume capacity and `du` totals file allocations. See
[device files](NATIVE_C.md#device-files) for terminal access, null,
zero and the hardware random devices. In QEMU use `-cpu max` for RDRAND.

### Jobs and virtual terminals

Try `sleep 60 &` and `jobs -l`, then `fg %1`. Press Ctrl-Z to return to
Bash. Use `bg %1` to resume in the background and `kill %1` to end the
job. Run `wait` to wait for completion. A pipeline forms a single job.

Switch with Ctrl-Alt-F1 through Ctrl-Alt-F12. Each terminal starts its
own shell on first use, subject to available memory. Jobs continue on
hidden terminals. Return to Ctrl-Alt-F1 for the original shell. See [terminal handlers](NATIVE_C.md#terminal-signals).

Setup installs TinyCC and the shell utilities in `/bin`. Run `ps` or `top` to monitor processes across all terminals. Press Q to quit `top`, or run `top -bn1` for one report. Use `uptime` to see elapsed time and load averages. Read individual records with `cat /proc/self/status` or `cat /proc/2/status`.

**`killall sleep` signals every matching process on every terminal.** Use `kill %1` to stop just one local job.

Try these Bash commands in your home directory.

```sh
ls -l /
ls /mnt
mkdir docs
cp /etc/runit/1 docs/start.txt
cat docs/start.txt
mv docs/start.txt docs/saved.txt
echo hello | cat > /tmp/message
cat /tmp/message
```

Quote paths containing spaces. Use [efsfuse](https://github.com/EFI64-DOS/efs#mount-an-image-with-fuse) with the VM stopped to edit the EFS partition from the host. Back up the image before changing the kernel.

## Run

For a downloaded ISO, follow [Try the latest installer in QEMU](#try-the-latest-installer-in-qemu). For a local `installer-iso` build, substitute `cmake-build-debug/EFI64DOS-Installer.iso` in both places in the first command.

To explore a development build without installing, boot a temporary snapshot of the `bootdisk` image.

```sh
qemu-system-x86_64 -cpu max -smp 4 -m 3072 -vga std -nic user,model=e1000 \
  -drive format=raw,snapshot=on,file=cmake-build-debug/efi64dos.img
```

Choose **EFI64-DOS prompt** to start runit and Bash. With bundled examples enabled, try `hello.exe` or `sketch.exe`. Snapshot changes disappear when QEMU exits. For UEFI, add `-bios /path/to/OVMF.fd` with your own firmware. Edit [boot/blcfg.plist](https://github.com/EFI64-DOS/boot/blob/main/blcfg.plist) and rebuild the image to change the menu or kernel path.

### Boot logging

BIOS and UEFI show timestamped kernel messages until runit hands tty1 to
login or the interactive shell. To suppress that output for one menu entry,
add the following inside its dictionary in `/blcfg.plist` on the ESP.

```xml
<key>Commands</key>
<array><string>quiet</string></array>
```

If the entry already has a `Commands` array, add only `<string>quiet</string>`
inside it. The option uses one of the four slots and takes effect before
the other commands run. Remove it to restore verbose boot. For new media,
edit `boot/blcfg.plist` and rebuild the image.

`quiet` keeps the serial log and `dmesg` available. Boot menus, warnings,
Setup, runit output and login prompts remain visible.

### Installer-only release

Build with `cmake --build cmake-build-debug --target installer-iso -j4`.
The core installs offline. The [package catalog](packages.json)
offers GNU Make, Perl and GNU Autotools as verified downloads and HELLO, SKETCH, CURSES, GNU nano, Doom and Quake as optional guest builds.
MPV is an optional epkg archive. Select **MPV video player** in Custom Setup
or Add Features; Express Setup and the ISO contain no MPV binary. On an
installed system, `sudo epkg update` followed by `sudo epkg install mpv`
installs the same SHA-256-pinned archive. MPV uses the framebuffer and a
bundled OFL font for video and subtitles. Sound and GPU acceleration await
native drivers. Its source and build instructions are in
[EFI64-DOS/mpv](https://github.com/EFI64-DOS/mpv).
Choose **GCC, G++, libgcc, libstdc++ and binutils** to install the native
toolchain in one download. Setup checks both parts of the [compiler package](https://github.com/EFI64-DOS/gnu/tree/packages/gcc-17)
against the catalog SHA-256 digest before writing any files. Allow 120 MiB
of free space on EFS. GNU as and ld are the default. The standalone
**GNU binutils** option remains available for users who only want those tools.
TinyCC remains available offline. On older installations update the OS
first, then rerun Setup to get the matching compiler and runtime.
Select DEMO.C during installation and compile it from your writable home directory.
See [guest usage](NATIVE_C.md#using-gcc-inside-efi64-dos).

Space selects a program. For source builds, Enter fetches selected packages from
GitHub, checks pinned hashes and runs guest TinyCC before the final disk review.
The [QEMU configuration above](#try-the-latest-installer-in-qemu) supplies an emulated Ethernet adapter and RDRAND. Downloads need working DNS, HTTPS and an accurate clock.

### Maintain an installed system

Sign in with the administrator account created during installation. Run `sudo /usr/bin/SETUP.EXE`.
Press **U** to check the latest stable GitHub release. Compare the
installed and available tags before pressing **D** to download the ISO into
memory. Setup verifies its size and SHA-256. Close other programs and back
up your files before typing `update` and pressing **Enter**. Press **R** to
restart after completion. This keeps your accounts, home, service settings
and boot partitions. Interrupted writes can require recovery media.
See [online updates](https://github.com/EFI64-DOS/installer#online-system-updates).

Press **A** for Add Features without checking for a release.
Use **Space** to select missing programs and **Enter** to download
and install them on C:. Existing files are kept. **Q** returns to the shell.

### Customize the package catalog

To change the release menu, edit [packages.json](packages.json). The `media`
list controls local files. Each binary entry pins its commit, digest and ordered destinations. Refresh
it using `python3 system/tools/packages.py --pin GCC.EXE 0 /path/to/package-checkout`
with the GCC branch checked out. Use LD.EXE for the binutils branch. Each source entry names an output, compiler
defines, curses linkage and source archives with pinned commits and ordered
file lists. After reviewing a committed checkout, refresh an archive with
`python3 system/tools/packages.py --pin HELLO.EXE 0 test` from the workspace.
Publish the pinned commit before shipping the ISO. CMake generates the trusted
recipes and the initial INSTALL.LST together. Installed systems use that
release's catalog even if the repository later changes.

### Installing Git and Rust

In text Setup or graphical Custom Setup select Git, rustc or Cargo. The
installer downloads these packages from GitHub only when selected. Cargo
also selects Git and rustc. Deselecting a dependency clears Cargo. For
an existing installation, run SETUP.EXE as an administrator and select
Add Features. Allow at least 300 MiB of free storage for the full toolchain
and additional space for projects. Use 3 GiB RAM for native development.

Setup installs the commands in `/usr/bin`, the Rust sysroot under `/usr/lib/rustlib` and the notices in `/usr/share`. After networking is ready, try

```sh
cargo new demo
cd demo
cargo add itoa --git https://github.com/dtolnay/itoa
cargo run
cargo run --locked --offline
```

For maintainers, build the native Rust stage first, then run
`python3 system/tools/stage_developer.py build/native/stage build/packages`
with the SDK bin directory on PATH. Use a fresh output folder. Review
the notices and source revisions, publish the three generated repositories
as the packages/git, packages/rustc and packages/cargo branches in the Git
and Rust repositories, then commit the generated packages.json pins before
building the release. Each numbered archive member maps to exactly one
catalog destination. The installer verifies the ordered names, sizes and
contents before writing any package files.

### Installer release tags

Set [VERSION](VERSION) before committing a release. Use `MAJOR.MINOR.PATCH`,
for example `0.1.0`, or append `-rc.1` for a release candidate. Increment the
patch number for fixes and the minor number for new features. Use a new
version for each published ISO. The release builder writes the exact GitHub
tag, for example `installer-0.1.0`, to `build/release/installer-tag.txt`.
Use that tag when creating the release. Keep the SHA-based comparison link
in the changelog. Development images append `-dev` to the installed marker.

Older Setup clients that accept only hash tags need one update from the
numbered ISO. Select **Update** to preserve the existing installation.

For publication, first configure the workspace to fetch dependencies.
Run `python3 system/tools/release.py build/release` with a fresh output directory
and clean component commits. Publish only `build/release/EFI64DOS-Installer.iso`.
Its ISO root includes NOTICES.TXT and SOURCE.TXZ with the build inputs and
revision list. The release script defaults to the built-in icons pending review of the [icon terms](THIRD_PARTY.md). Extract the archive and configure with `-DBUILD_BUNDLED_APPS=OFF -DGUI_CHICAGO95=OFF`.
Host tools and installed libraries are still required. GNU nano is GPLv3 or
later and is downloaded only on request. Game data is separate.

### Install EFI64-DOS

**Back up the target first.** Boot the installation medium and select the disk.
When Setup detects EFI64-DOS it displays the installed and media versions.
Press **U** to update system files in place, **A** to add missing components,
or **R** to reinstall and erase both the selected EFS and its paired ESP.
**P** opens the partition editor. Updates keep accounts, home directories,
service settings, downloaded programs and boot partitions. They require free
space for temporary copies. See the [maintenance guide](https://github.com/EFI64-DOS/installer#existing-installations).

Fresh installs and reinstalls write boot code and reformat the selected region. Use the [disposable QEMU disk](#try-the-latest-installer-in-qemu) for a first installation.

1. Choose **Install EFI64-DOS** or **Graphical Setup (experimental)** from the installation medium’s boot menu. Disk installation is available only through that menu. Graphical Setup offers **Express** for the default components or **Custom** for individual selection. Both require a target disk. The installed disk omits both entries and includes the Setup maintenance program even with bundled apps disabled.
2. Use **J/K** to select a physical disk by number, capacity, model and serial. Press **Enter**. The running system disk is protected.
   For Linux dual boot, back up the disk and check the unmounted filesystem with `e2fsck -f` from Linux recovery. Select ext2/3/4 and use **R** to set its new size. Use **C** on an unused slot for EFI64-DOS. **N** keeps GRUB first and adds EFI64-DOS to its menu. **Y** saves the existing loader and adds Linux to the EFI64-DOS menu. See [Setup limitations and recovery notes](https://github.com/EFI64-DOS/installer#installing-alongside-linux).

3. On a blank disk the installer chooses **GPT for UEFI** or **MBR for BIOS/CSM**. Check the format shown in the planner. Whole-disk replacement with **W** is disabled on existing GPT disks. Use **N/P** to page through GPT slots. For a partial install, select a partition you can erase with **J/K** and press **I** to split its space into a 16 MiB ESP and EFS. This needs a spare slot and enough space for the selected components. Allow at least 300 MiB of additional storage for Git, rustc and Cargo. Selecting an existing matching EFI64-DOS EFS partition also allows reformatting it and its paired ESP.
4. To prepare another layout, **D** removes the selected slot from the plan. **C** creates an installation region in an empty slot using the largest aligned gap. Enter its size in MiB, then press **I**. Changes stay in memory until installation. **Q** discards the plan.
5. Express skips file selection. In Custom or text mode, select files with **J/K** and toggle optional entries with **Space**. In Custom you can also drag the scrollbar and click components. OpenSSL and its two shared libraries are required for downloads and updates. Press **Enter** to review. Edit [installer/INSTALL.LST](https://github.com/EFI64-DOS/installer/blob/main/INSTALL.LST) or set `-DINSTALLER_MANIFEST=/path/to/profile` to customize development images. The installer-only ISO uses [packages.json](packages.json).
6. Enter the full name, login name, hostname and password for the first administrator. Review the target, removed entries and final table. GPT installations update both tables and preserve the existing protective MBR or create one on blank media. MBR installations replace the boot code, active flags and sectors 1–48. Press **Enter** to review two warnings. Verify the disk and acknowledge the risk of data loss without warranty. Each dialog defaults to **No**. Click **Yes** or press **Y** then **Enter** in each to proceed. The installer verifies writes and commits the new partition table last. An interrupted install can leave the disk unusable.
7. After completion, power off, detach the installer medium and boot the target in the same firmware mode. The QEMU examples use legacy BIOS. Use OVMF for both boots to install and boot GPT.

See [Boot the installed system](#boot-the-installed-system) for the QEMU command.

The installer supports 512-byte-sector IDE, AHCI, VirtIO-SCSI and USB mass-storage disks within the kernel's addressing limits. It creates GPT on blank UEFI targets and supports primary MBR partitions. It can [edit existing GPT disks](https://github.com/EFI64-DOS/installer#existing-gpt-disks) with matching standard 128-entry tables. It refuses hybrid MBRs, extended partitions and overlapping layouts. It uses the generated system media's 16 MiB ESP and `C:\INSTALL.LST`, whose first line is the kernel path. Extra personal files on EFS are excluded. After writing starts, restart before using the target.

### USB mass storage in QEMU

Boot a disposable USB hard disk snapshot with a USB CD-ROM attached.
Replace `qemu-xhci` with `usb-ehci` to use EHCI. Select the EFI64-DOS
prompt and run `df` to inspect the mounted volumes. Writes to the disk
snapshot disappear when QEMU exits.

```sh
cmake --build cmake-build-debug --target bootdisk installer-iso -j4
qemu-system-x86_64 -m 512 -device qemu-xhci,id=usb \
  -drive if=none,id=os,format=raw,snapshot=on,file=cmake-build-debug/efi64dos.img \
  -device usb-storage,bus=usb.0,port=1,drive=os,bootindex=1 \
  -drive if=none,id=cd,media=cdrom,readonly=on,format=raw,file=cmake-build-debug/EFI64DOS-Installer.iso \
  -device usb-storage,bus=usb.0,port=2,drive=cd,bootindex=2
```

For persistent installation, use a blank writable image as the disk,
remove `snapshot=on` and swap the boot indices. Detach the ISO after
Setup finishes. The [USB drivers](https://github.com/EFI64-DOS/drivers#usb-mass-storage)
support hot-plugging USB hubs, boot-protocol keyboards, relative mice and
Bulk-Only Transport disks. Close files before disconnecting a disk. Leave
the boot disk connected. UAS is unsupported.

With `-monitor stdio` on the xHCI command above, attach a hub and input
devices after boot using these monitor commands.

```text
device_add usb-hub,id=hub,bus=usb.0,port=3,ports=4
device_add usb-kbd,id=kbd,bus=usb.0,port=3.1
device_add usb-mouse,id=mouse,bus=usb.0,port=3.2
info usb
```

Use `device_del mouse`, `device_del kbd` and then `device_del hub` to
remove them. New FAT and EFS volumes appear under `/mnt`. QEMU's
`usb-hub` is full speed. A standalone `usb-ehci` supports high-speed root
devices only. For standalone USB 1.1 use `-device pci-ohci,id=usb,num-ports=4`.

For the [UEFI boot menu](https://github.com/EFI64-DOS/boot#ohci-keyboard-input),
connect a boot-protocol keyboard directly to an OHCI root port before
power-on. If firmware leaves the controller unclaimed, the loader can
read arrow keys, Enter and numeric shortcuts without PS/2. In QEMU, add
`-device usb-kbd,bus=usb.0,port=1` to the standalone OHCI configuration.
The kernel takes over USB input after selection and supports external hubs.

For EHCI with an OHCI companion, use these two devices and attach the
hub to `bus=usb.0` as above.

```sh
-device ich9-usb-ehci1,id=usb \
-device pci-ohci,masterbus=usb.0,firstport=0,num-ports=6
```

For the ICH9 EHCI and UHCI companion layout, see the
[hot-plug test](https://github.com/EFI64-DOS/drivers/blob/main/tests/usb_hotplug.py).

### FireWire storage

The [native OHCI-1394 driver](https://github.com/EFI64-DOS/drivers#experimental-firewire-storage)
is enabled by default. Connect SBP-2 drives before boot. The driver shares
the SCSI disk interface with VirtIO-SCSI. Physical FireWire hardware remains
unverified. Use disposable media for evaluation. Hotplug is unsupported.
For existing build directories, set `-DEFI64DOS_FIREWIRE=ON` if cached off.

### VirtIO-SCSI in QEMU

Attach the disk and CD-ROM to a VirtIO-SCSI PCI controller. This example
boots a disposable snapshot of the development disk and mounts the ISO
as a separate read-only volume. Disk writes disappear when QEMU exits.

```sh
cmake --build cmake-build-debug --target bootdisk installer-iso -j4
qemu-system-x86_64 -m 512 -device virtio-scsi-pci,id=scsi,disable-legacy=on \
  -drive if=none,id=os,format=raw,snapshot=on,file=cmake-build-debug/efi64dos.img \
  -device scsi-hd,bus=scsi.0,drive=os,scsi-id=3,lun=0,bootindex=1 \
  -drive if=none,id=cd,media=cdrom,readonly=on,format=raw,file=cmake-build-debug/EFI64DOS-Installer.iso \
  -device scsi-cd,bus=scsi.0,drive=cd,scsi-id=6,lun=0,bootindex=2
```

Use `virtio-scsi-pci` with `scsi-hd` for a writable disk. The separate
`virtio-blk-pci` device uses a different protocol. For installation, use a
blank writable image, remove `snapshot=on` and give the CD the first boot
index. Check the selected disk in Setup before confirming.

### Boot the development ISO or CD-ROM

Build the El Torito ISO and boot it with a virtual IDE CD-ROM.

```sh
cmake --build cmake-build-debug --target bootiso -j4
qemu-system-x86_64 -m 512 -vga std -boot order=d \
  -cdrom cmake-build-debug/efi64dos.iso
```

For UEFI, add `-bios /path/to/OVMF.fd`. For physical media, burn `efi64dos.iso` as a disc image. Use the existing `efi64dos.img` for USB drives. Both CD boot entries share a FAT16 boot menu and an adjacent EFS kernel region in the El Torito image ([`boot/blcfg.plist`](https://github.com/EFI64-DOS/boot/blob/main/blcfg.plist)). The kernel supports IDE ATAPI, SATA AHCI, VirtIO-SCSI and USB optical drives.

For Ventoy, copy the ISO file to its data partition and choose normal boot. The BIOS and UEFI loaders preserve the El Torito FAT and EFS regions before firmware disk services end. This uses up to 32 MiB of RAM. The kernel mounts the preserved EFS region read-only as `C:`, and Setup reads the bootloader from the same snapshot. The outer ISO9660 filesystem is available separately when the kernel can access a physical or emulated optical drive. Attach only one EFI64-DOS CD at a time. The CD runs the same runit scripts from read-only EFS.

### Startup with runit

The kernel runs the boot menu commands, then starts `/bin/RUNIT.EXE` as PID 1. Use Bash syntax in `/etc/runit/1` for one-time startup commands. Edit the files under `runit/etc` and rebuild the images, or customize them on an installed writable EFS volume.

1. Stage 1 runs one-time startup commands synchronously.
2. Stage 2 starts `/bin/RUNSVDIR.EXE /etc/service`. Each service directory contains a shell script named `run`. Keep its program in the foreground using `exec`. The supervisor restarts exited services. Create a file named `down` alongside `run` to stop a service and remove it to enable it again.
3. Run `runit reboot` as root to stop services and execute `/etc/runit/3` before rebooting.

Setup asks for your full name, login, hostname and password. Sign in as
the first user and run `sudo -i` with that password for a root shell.
Use `hostname` to display the computer name. See [accounts and EFS permissions](NATIVE_C.md#accounts-and-efs-permissions).

All twelve virtual terminals require login, including after logout. A fresh writable developer image prompts for an initial root password on tty1. Installed systems use the accounts created by Setup. Missing account files never open a shell. Keep the startup scripts and service directories writable only by root. See the [port notes](https://github.com/EFI64-DOS/runit) for limits.

## Contributing across repositories

Commit and push changes from the repository that owns the files. For changes spanning multiple repositories, link the related pull requests and describe which revisions to build together. Keep local guest files in `qemu/esp/` and preserve changes to downloaded sources in the owning repository’s patch. See [third-party notices](THIRD_PARTY.md) before distributing binaries.

### Optional native build tools

Choose **GNU Autotools** in Custom Setup or run `setup` and select
**Add Features**. Setup downloads the tools, GNU Make and Perl from
GitHub. Perl and Make can also be selected independently. The
[Autotools guide](https://github.com/EFI64-DOS/gnu/blob/main/AUTOTOOLS.md)
covers the native TinyCC configuration. To build a sample library and
client in a writable directory, run the following command.

```sh
sh /usr/share/doc/libtool/example.sh
```
