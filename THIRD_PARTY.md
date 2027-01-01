# Third-party notices and source provenance

The original EFI64-DOS code uses `GPL-2.0-only OR GPL-3.0-or-later`. The native FireWire driver in `drivers/sys/dev/firewire` offers `MIT OR GPL-2.0-only OR GPL-3.0-or-later`. The original SDK code uses [MIT](LICENSE.MIT). It does not replace license notices on upstream files or grant rights to commercial software. Each component repository carries its own patches and build instructions. Paths below are relative to the workspace directory. The full dependency working trees are obtained during configuration.

| Component | Source and license | Use |
| --- | --- | --- |
| libvterm | [Pinned source](https://github.com/neovim/libvterm/tree/934bc2fbf21800ac3458a499df8820ca5fb45fd3) · MIT | Terminal emulation for Explorer. |
| Kconfig tools | [Kconfiglib license](tools/kconfig/LICENSE.txt) · [Linux menuconfig license](tools/kconfig/mconf/GPL-2.0) | Source build tools. |
| pkgconf 3.0.0 | [Pinned source](https://github.com/pkgconf/pkgconf/tree/5a281f1f1392222513dea30ddcf893b404030b72) · [pkgconf license](https://github.com/pkgconf/pkgconf/blob/5a281f1f1392222513dea30ddcf893b404030b72/COPYING) | Native pkgconf and pkg-config commands and libpkgconf. The port uses musl for option parsing. |
| Kenney Cursor Pack 1.1 | [Kenney](https://kenney.nl/assets/cursor-pack) · CC0 | Outlined pointers embedded in Explorer and graphical Setup from the GUI repository. |
| e2fsprogs 1.47.2 | [Source](https://mirrors.edge.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v1.47.2/e2fsprogs-1.47.2.tar.xz) · [Upstream notice](licenses/e2fsprogs.txt) | Setup links the GPLv2 offline resizer and LGPLv2 libext2fs into the kernel. See individual source notices and the installer/ext build adaptations. |
| runit | [Gerrit Pape](https://github.com/g-pape/runit/tree/0735b3f0ffb1bca58e9aadf5016b6172c47e9c69) · BSD-3-Clause | PID 1 and service supervision. See runit/COPYING. |
| musl | [Pinned mirror](https://github.com/kraj/musl/tree/77eea77896d23fe8fb8455c5057d349267974a4f) · MIT and individual notices | Static userland runtime, math, regex, allocator and init subset. See musl-libc/COPYRIGHT. |
| Optional guest GCC, G++ and GNU binutils | [Sources and build instructions](https://github.com/EFI64-DOS/gnu#gcc-inside-efi64-dos) · GCC and binutils GPL-3.0-or-later. The GCC Runtime Library Exception applies only to covered runtime files under its terms. The EFI64-DOS adapters retain their own licenses. | Downloaded separately. [Binary package, notices and source revisions](https://github.com/EFI64-DOS/gnu/tree/packages/gcc-17). |
| Optional MPV 0.42.0 | [Port and source instructions](https://github.com/EFI64-DOS/mpv) · MPV GPL-2.0-or-later, FFmpeg GPL-3.0-or-later in this build, libass ISC, libplacebo LGPL-2.1-or-later, Fontconfig MIT-style, Noto Sans OFL-1.1. The archive carries dependency notices and a matching source archive is published alongside the binary package. The FFmpeg build does not link OpenSSL. | Downloaded as an epkg archive only on request. No MPV binary is included in the installer ISO. |
| GNU Bash | [Pinned source](https://github.com/tianon/mirror-bash/tree/9c465866b7d849378369ef700cbe2965aa9691e3) · GPL-3.0-or-later | Default shell, installed as sh.exe and bash.exe. See gnu/bash/upstream/COPYING. |
| GNU tar | [Pinned source](https://github.com/praiskup/tar/tree/594786873bc30b7644ffe07b23a1982926efbdfe) · GPL-3.0-or-later | Selected creation, header reading and suffix routines in libpax1.dynll. See gnu/tar/upstream/COPYING. |
| GNU paxutils | [GNU source](https://git.savannah.gnu.org/cgit/paxutils.git/) at 3af8e42 · GPL-3.0-or-later | paxbuf and tar format definitions for libpax1.dynll. See gnu/paxutils/upstream/COPYING. |
| GNU Coreutils | [Pinned source](https://github.com/coreutils/coreutils/tree/36ebb9cb87718e75245968403beadc6e6aeed41d) · GPL-3.0-or-later | Standalone commands listed in gnu/coreutils/commands.txt. See gnu/coreutils/upstream/COPYING. |
| Gnulib | [Pinned source](https://github.com/coreutils/gnulib/tree/e14ea59a90f2170ac3aa2df14e65a27f16835130) · GPL and LGPL per file | Selected modules linked into GNU utilities. See gnu/gnulib/upstream/lib and gnu/gnulib/upstream/doc/COPYING*. |
| GNU Make | [GNU Make](https://www.gnu.org/software/make/), GPL-3.0-or-later | Optional /bin/make.exe download. See gnu/make for the pinned source and build configuration. |
| GNU Awk | [GNU source](https://git.savannah.gnu.org/cgit/gawk.git/) at 815bea6 · GPL-3.0-or-later and support library notices | gawk.exe and awk.exe. See gnu/gawk/upstream/COPYING and support/. |
| GNU sed | [GNU source](https://git.savannah.gnu.org/cgit/sed.git/) at a179e7a · GPL-3.0-or-later | Stream editor with musl regex. |
| GNU grep | [GNU source](https://git.savannah.gnu.org/cgit/grep.git/) at e187ca5 · GPL-3.0-or-later | Buffer scanner with EDOS command and matching code. |
| GNU Wget | [EFI64-DOS port](https://github.com/EFI64-DOS/wget) of [GNU Wget](https://github.com/mirror/wget/tree/8775506f632f14404e4755dbae679dea07abf12a), GPL-3.0-or-later | The HTTPS subset in gnu/wget uses a freestanding entry point and TLS IPC. See gnu/wget/COPYING. |
| GNU nano | [nano port](https://github.com/EFI64-DOS/nano) and GNU nano 9.4, GPL-3.0-or-later | Optional guest download. No nano code or executable ships in installer-only media. Review runtime license compatibility before redistributing guest builds. |
| OpenSSL | [4.2.0-dev snapshot](https://github.com/openssl/openssl/tree/3ec19d5652a6f101f179937a6b1159bf7667f794) · Apache-2.0 | The separate OPENSSL.EXE service imports the native /usr/lib64/libssl.dynll and /usr/lib64/libcrypto.dynll images. The combined service uses the GPLv3-or-later option for original code linked with Apache-2.0 libraries. See openssl/upstream/LICENSE.txt. The service reads the installed PEM bundle over a read-only channel. The release includes the public CA data described below. |
| Mozilla CA certificates | [curl CA extract](https://curl.se/docs/caextract.html), filtered by Homebrew ca-certificates | This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/. SOURCE.TXZ includes the exact public input in installer/cacert.pem, installer/tools/roots.py and the [Debian converter and notices](https://github.com/ebe-forks/ca-certificates/blob/34b8e19e541b8af4076616b2e170c7a70cdaded0/debian/copyright) under ca-certificates/ (GPL-2.0-or-later scripts, MPL-2.0 Mozilla data). |
| lwIP | [lwip-tcpip/lwip at af676ca](https://github.com/lwip-tcpip/lwip/tree/af676ca4fc19cdd4f2950a0ec3c8c2828ee7ef75) · [BSD 3-Clause](licenses/lwIP.txt) | The kernel links the IPv4 core. The EFI64-DOS port supplies Ethernet, timing and configuration hooks in `lwip/`. |
| iPXE Ethernet drivers | [iPXE](https://github.com/ipxe/ipxe/tree/master/src/drivers/net) · GPL version 2 or later | Michael Brown, Andrei Faur and the Linux forcedeth contributors including NVIDIA Corporation. The supplied Intel, Realtek and NVIDIA sources in `drivers/sys/dev` have no recorded upstream revision. EFI64-DOS replaces the iPXE runtime with kernel PCI, DMA and packet handling. See `drivers/LICENSE` and the source notices. |
| emu2 | [dmsc/emu2 at 9d8698d](https://github.com/dmsc/emu2/tree/9d8698d06e67359bc8b230c2d19d5b1503e60819) · [GPL version 2](LICENSE.GPL-2.0) | Daniel Serpell and other emu2 contributors. The upstream CPU header credits David Hedley’s pcemu. The EFI64-DOS port changes the emulator, DOS services, devices and host integration. The changes are distributed in `emu2/emu2.patch`. |
| JamVM | [ingelabs/jamvm at b920671](https://github.com/ingelabs/jamvm/tree/b920671cafbc4030da8c44209e62885b75dd13de) | GPL-2.0-or-later. The port applies `jamvm/edos.patch` and links the interpreter with the EDOS platform layer in `JAVA.EXE`. |
| GNU Classpath | [ingelabs/classpath at baf491d](https://github.com/ingelabs/classpath/tree/baf491dea88a8385811c3796665c0fa494b294b0) | See LICENSE, COPYING and individual notices for GPL terms and the Classpath exception. The build overlays JamVM classes and EDOS AWT and Swing peers. |
| Nuklear | [Immediate-Mode-UI/Nuklear at 915127a](https://github.com/Immediate-Mode-UI/Nuklear/tree/915127a78a8e2695c6afcc3580697b4755a6cc83) | MIT option in LICENSE. The widget adapter links the single-header library into JAVA.EXE. |
| shadow | [shadow-maint/shadow at a2d2e05](https://github.com/shadow-maint/shadow/tree/a2d2e05592a55e2039d06dd81ec61e35d53a2a55) | BSD-3-Clause for the selected files. Keep COPYING and individual notices with the port. |
| zlib 1.4 | [madler/zlib at 99623ef](https://github.com/madler/zlib/tree/99623ef7097352da7993ba614161fd6a311e046e) · [zlib license](licenses/zlib.txt) | Copyright (C) 1995–2026 Jean-loup Gailly and Mark Adler. Userland uses libz.dynll with gzip file I/O. The kernel compiles an unmodified in-memory subset. The host type generator also uses the host zlib. |
| Newlib 4.3.0 | [GitHub mirror at 9e09d6e](https://github.com/mirror/newlib-cygwin/tree/9e09d6ed83cce4777a5950412647ccc603040409/newlib) · [Newlib notices](licenses/Newlib-4.3.0.txt) · [additional notices](licenses/Newlib-stdio.txt) | Only the kernel compiles Newlib's vfprintf from source. This product includes software developed by the University of California, Berkeley. The EDOS startup, syscall and framebuffer files in musl-libc/runtime use MIT. |
| TinyCC | [TinyCC at ec246b3](https://github.com/Tiny-C-Compiler/tinycc-mirror-repository/tree/ec246b34fea6d0ff5851f954194a9cfa392067ce) · [upstream COPYING](licenses/TinyCC-COPYING.txt) | Fabrice Bellard and contributors. The installer uses the GPLv2 option for the dual-licensed dwarf.h. It excludes lib/atomic.S. The EDOS port uses `tinycc/edos.patch` and the local driver and linker. See individual source notices. Both compilers embed the musl headers and static EFI64-DOS application runtime. The guest compiler and generated executables statically link the selected objects. See the musl and runtime notices above. |
| DoomGeneric | [ozkl/doomgeneric at e257a09](https://github.com/ozkl/doomgeneric/tree/e257a09527062bfb986b6e5e0780839b6cbd5b71) · GPL version 2 | `DOOM.EXE` uses `doom/doomgeneric.patch` to select libc string functions. Game data is separate. |
| QuakeGeneric | [erysdren/quakegeneric at 1305210](https://github.com/erysdren/quakegeneric/tree/13052102577c629650cf07a46151a4b6e1b19c3c) · GPL version 2 | `QUAKE.EXE` uses the EFI64-DOS adapter. Game data is separate. |
| ncurses | [ThomasDickey/ncurses-snapshots at f280fc4](https://github.com/ThomasDickey/ncurses-snapshots/tree/f280fc4bdddc41bf0d7b8767d575073706301877) · [permissive license](https://github.com/ThomasDickey/ncurses-snapshots/blob/f280fc4bdddc41bf0d7b8767d575073706301877/COPYING) | Text Setup, nano and CURSES.EXE use the narrow library with an embedded ANSI terminal description. |
| Chicago95 icons | [Pinned artwork](https://github.com/grassmunk/Chicago95/tree/5da19b8b1e2a886ebf6628403023d5fac3acc3ee/Icons/Chicago95) by Grassmunk, AdrianoML, EMH-Mark-I and contributors. The [project README](https://github.com/grassmunk/Chicago95/blob/5da19b8b1e2a886ebf6628403023d5fac3acc3ee/README.md#code-and-license) lists GPL-3.0+/MIT. | The optional `/usr/share/Chicago95.icn` data file contains indexed pixels from 18 PNGs. Individual icon licensing has not been established. Review before redistributing themed media. The release script omits this file by default. |
| Console glyphs | [SIL Open Font License 1.1](licenses/OFL-Terminus.txt) | The separately licensed data in `kernel/common/include/console_glyphs.h` is an ASCII bitmap subset derived from Terminus Font. The data credits Dimitar Toshkov Zhekov (2020). The bundled OFL notice includes earlier copyright and reserved name notices. The original font name identifies its source. |

## External inputs

The build uses the local JDK's compiler, GNU-EFI headers, and Newlib libc and libm. Those installations are outside this source package. The [Newlib notices](licenses/Newlib-4.3.0.txt) match COPYING.NEWLIB at the pinned revision. The GitHub checkout does not build or replace the locally installed archives. Newlib contains files under multiple licenses. Check the license notices of the exact library build you use. JDK distributions also differ in their terms. Do not copy locally installed proprietary headers into a source release.

QEMU, OVMF, operating system installers, Windows and DOS installations, OEM keys, application software, disk images, logs and screenshots from local development are outside this distribution. References to third-party products identify compatibility only.

## Before a binary release

Keep Apache-2.0 OpenSSL separate from GPL-2.0-only programs. See the [Apache compatibility guidance](https://www.apache.org/licenses/GPL-compatibility.html). The installer starts an independent TLS filter with a DNS name and an anonymous Unix-domain stream socket. Offline password and file checks use the public-domain SHA-256 routines from musl src/crypt/crypt_sha256.c in kernel/common/security/offline_hash.c. Inspect the kernel link, EDOS imports and exports, and the OpenSSL link recipe before distributing the ISO. Include the GPLv3 text, upstream licenses, SDK MIT notice, earlier service notices and musl copyright file.

- Include the Berkeley acknowledgement above in the documentation and other accompanying materials. Keep the additional Newlib file notices with the distribution.
- Keep the license, copyright and warranty notices for the project and its dependencies. Carry modification notices and dates forward on modified GPL files.
- Prepare the complete corresponding source for the exact GPL-covered binaries, including applicable dependency sources, local modifications, build scripts and installation scripts. A link to a moving upstream repository is insufficient. For a download release, offer the matching source alongside the binaries as described in [GPLv2 section 3](https://spdx.org/licenses/GPL-2.0-only.html).
- Review the linked Newlib objects, GNU-EFI headers, JDK terms, font notices and any firmware or guest contents separately. Include the relevant notices with redistributed copies, including the JamVM and GNU Classpath notices and the OFL text with the glyphs. Do not publish development disks as release images.

### Optional development tools

Setup retrieves these independent packages only on request. The ISO carries
the trusted catalog, not the tool binaries. Git's HTTPS helper uses
the system TLS service across IPC; its HTTP helper uses native TCP. Neither Git nor the GNU programs link
libssl or libcrypto. The SDK startup code is MIT licensed.

* [Git](https://github.com/EFI64-DOS/git) uses GPL-2.0-only with per-file
  exceptions, including LGPL regex code. Its source repository and installed
  GIT-LICENSE.txt cover the port, Git and its dependencies.
* [Rust and Cargo](https://github.com/EFI64-DOS/rust) use the upstream
  MIT or Apache-2.0 options as applicable. The LLVM libraries use Apache-2.0
  with the LLVM exception. RUST-LICENSE.txt and CARGO-LICENSE.txt include
  component notices and source links, including those for the unmodified
  MPL crates bitmaps, im-rc and sized-chunks.
* The [sudo port](https://github.com/EFI64-DOS/sudo) uses selected upstream
  source files. The installer includes the upstream license and source.

## Optional build tools

Setup downloads Perl, GNU Make and GNU Autotools separately. Perl includes
its Artistic and GPL terms. PerlPowerTools scripts retain their individual
Perl or Artistic 2.0 terms. GNU M4, GNU Make, Automake and the expr port
use GPLv3 or later. Autoconf and Libtool retain their upstream notices
and exceptions for generated files. See /usr/share/doc and the package
repositories for the corresponding source, build instructions and notices.
