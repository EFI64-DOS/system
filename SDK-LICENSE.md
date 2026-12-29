# EFI64-DOS SDK

The [MIT License](LICENSE.MIT) covers the original EFI64-DOS SDK code and
documentation. It covers the EDOS application ABI, startup and syscall
code, framebuffer and TLS clients, runtime adapters, PAM client, curses
backend, public driver headers, SDK CMake files and original TinyCC driver
and linker code. It also covers the EFI64-DOS legacy Newlib SDK adapters.

Keep the MIT copyright and permission notice with copies or substantial
portions of this software. Applications can link the original SDK runtime
without adopting the OS license. The installed SDK carries this notice at
`share/doc/efi64dos/LICENSE`. Setup copies it to `/usr/share/SDK-LICENSE.txt`
with the guest compiler.

## Bundled components

The MIT grant applies only to original EFI64-DOS material. Check the
[third-party notices](THIRD_PARTY.md) and the individual source notices
for any code, data or programs you redistribute.

- musl has its own copyright file, installed at `share/doc/efi64dos/musl/COPYRIGHT`.
- The host compiler and linker incorporate TinyCC. Its [LGPL text](licenses/TinyCC-COPYING.txt)
  and individual file terms apply to those upstream components.
- The ncurses license is installed at `share/doc/efi64dos/ncurses/COPYING` and included in the guest SDK notice.
- The console glyph data retains the [SIL Open Font License](licenses/OFL-Terminus.txt).
- The kernel, drivers, command-line programs and TLS service processes
  are licensed separately from their SDK interfaces.
