# Agent Notes

## Build

Run these commands from the workspace directory containing `system/`, `kernel/` and `qemu/`. Configure the combined build with `cmake -S system -B cmake-build-debug -G Ninja -DCMAKE_TOOLCHAIN_FILE="$PWD/system/x86_64-efi-toolchain.cmake" -DCMAKE_BUILD_TYPE=Debug`.

- Build the kernel with `cmake --build cmake-build-debug --target KERNEL.EXE -j4`.
- QEMU's project FAT image is `qemu/esp`. Copy the freshly built `cmake-build-debug/KERNEL.EXE` to `qemu/esp/KERNEL.EXE` before testing that image.
- Run QEMU from `qemu/` so the OVMF and FAT paths resolve:
  `qemu-system-x86_64 -bios OVMF.fd -m 4096 -drive format=raw,file=fat:rw:esp`
- For headless tracing, add `-display none`, `-serial file:/private/tmp/<trace>.log`, and `-monitor stdio`; use the monitor's `screendump` command to capture the guest display.

## DOS and Windows 3.11 debugging

- DOS `INT 21h/AH=00` is process termination. It must take the same in-process EXEC termination path as `AH=4Ch`; do not let it fall through to character input.
- Setup's installed `DOSX.EXE` was verified as a complete MZ image (32,170 bytes), and its initial XMS calls returned. Windows 3.11 has not yet reached its UI.
- The current startup trace repeatedly enters DOSX's `$`-terminated copy routine near `CS:IP=0070:058E`. The observed source is `DS=0048` with `SI` advancing through bytes that do not reach `$` in the captured trace.
- Trace the caller and the selector descriptor/base for `DS=0048`; establish what source string the caller intended before changing pointer or segment handling.
- An experimental `$` after the PSP command-tail CR did not affect the loop and was removed. Do not reintroduce that workaround without evidence that the PSP tail is the source.
- Capture the serial trace and guest screen at each meaningful startup transition. A “Please wait while Windows starts” screen or an MZ load alone does not mean startup succeeded; verify the Windows UI appears.

## Change discipline

- Prefer fixes at the source of a bad pointer, descriptor, register value, or DOS service result. Avoid masking the problem with unrelated string terminators or guessed memory values.
- Rebuild after code changes. Do not add or run tests unless the user asks for tests or verification.
