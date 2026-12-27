# Third-party notices and source provenance

The project license covers original EFI64-DOS contributions. It does not replace license notices on upstream files or grant rights to commercial software. Each component repository carries its own patches and build instructions. Paths below are relative to the workspace directory. The full dependency working trees are obtained during configuration.

| Component | Source and license | Use |
| --- | --- | --- |
| emu2 | [dmsc/emu2 at 9d8698d](https://github.com/dmsc/emu2/tree/9d8698d06e67359bc8b230c2d19d5b1503e60819) · [GPL version 2](LICENSE) | Daniel Serpell and other emu2 contributors. The upstream CPU header credits David Hedley’s pcemu. The EFI64-DOS port changes the emulator, DOS services, devices and host integration. The changes are distributed in `emu2/emu2.patch`. |
| Avian | [ReadyTalk/avian at 0871979](https://github.com/ReadyTalk/avian/tree/0871979b298add320ca63f65060acb7532c8a0dd) · [ISC](licenses/Avian-ISC.txt) | Copyright (c) 2008–2015, Avian Contributors. See the [additional notices](licenses/Avian-additional.txt) for the class library and debug utilities. The original notices apply. `avian/avian.patch` adapts the VM for the kernel, including ABI, interpreter and JNI integration. The build compiles the Avian class library locally. |
| zlib 1.4 | [madler/zlib at 99623ef](https://github.com/madler/zlib/tree/99623ef7097352da7993ba614161fd6a311e046e) · [zlib license](licenses/zlib.txt) | Copyright (C) 1995–2026 Jean-loup Gailly and Mark Adler. The kernel compiles an unmodified subset without gzip file I/O. The host type generator also uses the host zlib. |
| Newlib 4.3.0 | [GitHub mirror at 9e09d6e](https://github.com/mirror/newlib-cygwin/tree/9e09d6ed83cce4777a5950412647ccc603040409/newlib) · [Newlib notices](licenses/Newlib-4.3.0.txt) · [additional notices](licenses/Newlib-stdio.txt) | The kernel and native application targets compile Newlib's vfprintf from source. The application also uses its C versions of memcpy and memset. This product includes software developed by the University of California, Berkeley. The separate EFI64-DOS startup, syscall and framebuffer files added by `newlib/newlib.patch` are GPL-2.0-only. The patch contains no upstream source files. |
| DoomGeneric | [ozkl/doomgeneric at e257a09](https://github.com/ozkl/doomgeneric/tree/e257a09527062bfb986b6e5e0780839b6cbd5b71) · GPL version 2 | `DOOM.EXE` uses `doom/doomgeneric.patch` to select Newlib string functions. Game data is separate. |
| QuakeGeneric | [erysdren/quakegeneric at 1305210](https://github.com/erysdren/quakegeneric/tree/13052102577c629650cf07a46151a4b6e1b19c3c) · GPL version 2 | `QUAKE.EXE` uses the EFI64-DOS adapter. Game data is separate. |
| PDCursesMod | [Bill-Gray/PDCursesMod at 6a51cb8](https://github.com/Bill-Gray/PDCursesMod/tree/6a51cb8eb44263412709b038b0b60dc91c7d87eb) · public domain core | `CURSES.EXE` uses the core and common clipboard implementation. See upstream directory notices for individual files. |
| Console glyphs | [SIL Open Font License 1.1](licenses/OFL-Terminus.txt) | The separately licensed data in `kernel/include/console_glyphs.h` is an ASCII bitmap subset derived from Terminus Font. The data credits Dimitar Toshkov Zhekov (2020). The bundled OFL notice includes earlier copyright and reserved name notices. The original font name identifies its source. |

## External inputs

The build uses the local JDK's JNI headers and tools, GNU-EFI headers, and Newlib libc and libm. Those installations are outside this source package. The [Newlib notices](licenses/Newlib-4.3.0.txt) match COPYING.NEWLIB at the pinned revision. The GitHub checkout does not build or replace the locally installed archives. Newlib contains files under multiple licenses. Check the license notices of the exact library build you use. JDK distributions also differ in their terms. Do not copy locally installed proprietary headers into a source release.

QEMU, OVMF, operating system installers, Windows and DOS installations, OEM keys, application software, disk images, logs and screenshots from local development are outside this distribution. References to third-party products identify compatibility only.

## Before a binary release

- Include the Berkeley acknowledgement above in the documentation and other accompanying materials. Keep the additional Newlib file notices with the distribution.
- Keep the license, copyright and warranty notices for the project and its dependencies. Carry modification notices and dates forward on modified GPL files.
- Prepare the complete corresponding source for the exact GPL-covered binaries, including applicable dependency sources, local modifications, build scripts and installation scripts. A link to a moving upstream repository is insufficient. For a download release, offer the matching source alongside the binaries as described in [GPLv2 section 3](https://spdx.org/licenses/GPL-2.0-only.html).
- Review the linked Newlib objects, GNU-EFI headers, JDK terms, font notices and any firmware or guest contents separately. Include the relevant notices with redistributed copies, including the Avian notice for the VM and class library and the OFL text with the glyphs. Do not publish development disks as release images.
