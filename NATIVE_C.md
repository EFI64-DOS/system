# Writing native C programs for EFI64-DOS

Original SDK code uses the [MIT License](LICENSE.MIT). Keep the copyright and permission notice with distributed copies or substantial portions of that code, including statically linked runtime code. See [SDK licensing](SDK-LICENSE.md) for third-party components.

To try C directly at the EFI64-DOS prompt on a writable disk, run `tcc demo.c -o demo.exe` followed by `demo.exe test`. The [TinyCC port](https://github.com/EFI64-DOS/tinycc) produces EDOS v1 executables with statically linked musl with math, and EFI64-DOS startup and syscalls. The compiler embeds the headers and archives. Run `tcc -c unit.c -o unit.o`, `tcc -ar libunit.a unit.o`, then `tcc main.c libunit.a -o app.exe` to link a library. Place each archive after the code that needs it. The SDK CMake workflow also emits EDOS v1 by default.

Use `int main(void)` for interactive programs and `int main(int argc, char **argv)` for commands that accept arguments. Native programs can [poll keyboard events](#poll-key-presses-and-releases), print text, allocate memory, [download over HTTPS](#download-over-https), [measure time](#measure-elapsed-time), [work with FAT and EFS files](#read-and-write-fat-and-efs-files) and [draw on the framebuffer](#draw-on-the-framebuffer).

**Rebuild the kernel and native executables together for API version 4.** A version mismatch returns −99 at startup. See the [build instructions](README.md#build) if you have an older SDK.

## Build an out-of-tree application

[Install the SDK](README.md#install-the-userland-sdk) once on the Apple Silicon build host. A separate C project needs CMake, a build tool, Homebrew LLVM and the installed musl SDK. It does not need a kernel checkout, JDK or firmware headers.

Put `main.c` and the following `CMakeLists.txt` in your application repository.

```cmake
cmake_minimum_required(VERSION 3.24)
project(Greet LANGUAGES C)
find_package(efi64dos CONFIG REQUIRED)
add_executable(GREET.EXE main.c)
target_link_libraries(GREET.EXE PRIVATE EFI64DOS::runtime)
```

```sh
SDK=/usr/local/efi64dos-sdk
cmake -S . -B build -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$SDK/lib/cmake/efi64dos/efi64dos-toolchain.cmake"
cmake --build build -j4
```

Use the absolute staging prefix for `SDK` to build without an administrator install. Start with a fresh build directory when changing toolchains. The installed toolchain locates the adjacent package automatically. The output `build/GREET.EXE` is a native x86-64 EDOS executable for the EFI64-DOS loader. Copy it to a guest FAT or EFS volume while the VM is stopped.

For curses, link `EFI64DOS::ncurses` in place of `EFI64DOS::runtime`. It brings in the runtime automatically. Both targets supply musl and the native ABI flags. The SDK compiles its installed `syscalls.c` once per executable so `target_compile_definitions(GREET.EXE PRIVATE EFI64DOS_HEAP_SIZE=16777216)` caps the heap at 16 MiB. Use that setting for both game ports. Keep the platform adapter and upstream source selection in each application's repository.

## Run your first program

After [configuring the project](README.md#build), open `test/src/hello.c`. To try a different program, temporarily replace its contents with this example. Keep the original if you want the shipped keyboard demo.

```c
#include <stdio.h>

int main(void) {
    puts("Hello from EFI64-DOS!");
    return 0;
}
```

From the workspace directory, rebuild the disk and boot it in QEMU.

```sh
cmake --build cmake-build-debug --target bootdisk -j4
qemu-system-x86_64 -m 512 -vga std \
  -drive format=raw,snapshot=on,file=cmake-build-debug/efi64dos.img
```

Select **EFI64-DOS prompt** and type `hello.exe`. With the example above you should see

```text
/ $ hello.exe
Hello from EFI64-DOS!
```

The original sample echoes keys until you press `z`. Building just `HELLO.EXE` updates the executable in the build directory. Rebuild `bootdisk` to put changes into the image.

## Read command-line arguments

This example prints one greeting per argument. You can try it in the same `HELLO.EXE` target with `hello.exe Ada Lin`.

```c
#include <stdio.h>

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s NAME [NAME ...]\n", argv[0]);
        return 2;
    }
    for (int i = 1; i < argc; ++i)
        printf("Hello, %s!\n", argv[i]);
    return 0;
}
```

Bash passes the executable name in `argv[0]` and sets `argv[argc]` to `NULL`. For this command, `argc` is 3. Quotes group arguments and the shell supports expansion, pipes and redirection. Native commands use `execvp` with a semicolon-separated PATH and optional `.EXE` suffix. Run DOS programs with `dos program.com`.

## Read the keyboard

`getchar()` waits for a key. The runtime maps carriage return to newline. It does not echo input or edit a line for you. Flush prompts without a newline and use an explicit quit key because the keyboard has no normal end-of-file gesture.

```c
#include <stdio.h>

int main(void) {
    printf("Choose a key (q quits): ");
    fflush(stdout);
    int key;
    while ((key = getchar()) != EOF && key != 'q')
        printf("Key code %d\n", key);
    return 0;
}
```

Use `int` for the return value of `getchar()` so you can distinguish errors from character values. For a line of text, `fgets(buf, sizeof buf, stdin)` bounds the read when `buf` is a character array. Implement your own input loop if you need visible typing or Backspace handling.

## Poll key presses and releases

Use `kbd_poll_event` from `musl-libc/port/efi64dos.h` when the program needs to keep drawing or updating while nobody is typing. It works in an ordinary `main` linked with `EFI64DOS::runtime`. You do not need to configure terminal flags.

| Return value | Meaning |
| --- | --- |
| `1` | One event was copied into the supplied `KbdEvent`. |
| `0` | No event is pending. The output is unchanged. Held keys stay down. |
| `-1` | The output pointer was null. The runtime sets `errno` to `EINVAL`. |

Each event has two byte fields. `key` identifies the key and `pressed` is 1 on press or 0 on release. Drain the queue each frame and retain key state across frames. This example moves a square while you hold an arrow key. Press Escape to return to the shell.

```c
#include <stdint.h>
#include <unistd.h>
#include "efi64dos.h"

int main(void) {
    uint8_t down[256] = {0};
    int x = 32, y = 32;
    int xmax = (int)fb_width() - 12, ymax = (int)fb_height() - 12;
    if (xmax < 32 || ymax < 32) return 1;
    fb_clear(0);
    for (;;) {
        KbdEvent event;
        while (kbd_poll_event(&event) == 1) {
            if (event.key == KBD_ESCAPE && event.pressed) {
                fb_clear(0);
                return 0;
            }
            down[event.key] = event.pressed;
        }
        fb_fill_rect(x, y, 12, 12, 0);
        int nx = x + down[KBD_RIGHT] - down[KBD_LEFT];
        int ny = y + down[KBD_DOWN] - down[KBD_UP];
        if (nx >= 0 && nx <= xmax) x = nx;
        if (ny >= 0 && ny <= ymax) y = ny;
        fb_fill_rect(x, y, 12, 12, 0x32d6bd);
        usleep(8000);
    }
}
```

- Letter keys use lowercase US ASCII, including while Shift or Caps Lock is active. The same key ID appears on both edges. For example, Shift+F produces separate Shift and `'f'` transitions.
- The header defines `KBD_UP`, `KBD_ENTER`, `KBD_ESCAPE`, left and right modifiers, navigation keys, F1–F12 and keypad keys. Pause has no hardware break code, so the driver emits a press and release together.
- Hardware repeat codes do not generate extra press events. A quick tap can produce both edges in one frame. Handle one-shot actions inside the polling loop.
- Each native program has a queue for up to 255 transitions. If it overflows, the next poll reconciles delivered state with the keys still held. Intermediate taps can be lost.
- Events come from the PS/2-compatible keyboard path, including firmware that emulates it. Serial input only supplies text bytes. `getchar()` and `read(0, ...)` still block and use a separate character queue. Mixing the two APIs can expose the same keystroke twice. On exit the loader discards pending text from programs that polled events.

### DoomGeneric adapter

DG_GetKey (`doom/src/doomgeneric_efi64dos.c`) returns 1 for a mapped transition and 0 when the queue is empty. It maps the arrows to movement, Ctrl or F to fire, Space to use, Shift to run, Alt to strafe, and comma and period to left and right strafe. If two keys hold the same action, releasing only one keeps that action active.

CMake fetches DoomGeneric during initial configuration. To build the port, run `cmake --build cmake-build-debug --target DOOM.EXE -j4`. The target uses a 16 MiB application heap. The default boot disk does not include this executable or game data.

## ANSI console output

The framebuffer console interprets ANSI escape sequences written to stdout or stderr. Sequences may span multiple writes. Flush buffered output before waiting for input.

```c
printf("\x1b[2J\x1b[H\x1b[1;36mReady\x1b[0m");
fflush(stdout);
```

Each command below starts with `ESC [` (in C, `"\x1b["`). Coordinates start at 1. Clearing the screen leaves the cursor in place, so use `2J` followed by `H` to clear and home.

| Command | Effect |
| --- | --- |
| `row;columnH` or `row;columnf` | Position the cursor. Omitted coordinates default to 1. |
| `nA`, `nB`, `nC`, `nD` | Move up, down, right or left by n cells. |
| `nG`, `nd`, `s`, `u` | Set column, set row, save position or restore position. |
| `nJ`, `nK` | Erase display or line. Use 0 for cursor to end, 1 for start through cursor, or 2 for the whole area. |
| `?25h`, `?25l` | Show or hide the underline cursor. |
| `0m`, `1m`, `22m`, `7m`, `27m` | Reset attributes, enable or disable bright text, enable or disable reverse video. |
| `30m`–`37m`, `40m`–`47m` | Set foreground or background. Bright variants use 90–97 and 100–107. Use 39 or 49 for defaults. |

The framebuffer and GUI terminals support 256 indexed colors and 24-bit RGB.
Use `38;5;Nm` or `48;5;Nm` for indexed foreground or background, and
`38;2;R;G;Bm` or `48;2;R;G;Bm` for RGB. Components range from 0 to 255.
Use `0m` to restore defaults.

Native launches and login sessions advertise `TERM=edos-256color` and
`COLORTERM=truecolor`. Check `isatty(STDOUT_FILENO)` before emitting color
automatically. Both `ls` and `grep` default to color on a terminal, respect
a nonempty `NO_COLOR` or `TERM=dumb`, and accept `--color=never` and
`--color=always`. Pipes and redirected files get plain output by default.

The console defers wrapping at the right margin until the next printable character so drawing the bottom-right corner does not scroll the screen.

## Build a curses application

CMake fetches ncurses at configuration time. Include `<curses.h>` and link the curses target as in the curses example (`test/src/curses.c`).

```cmake
add_executable(CURSES.EXE test/src/curses.c)
target_link_libraries(CURSES.EXE PRIVATE EFI64DOS::ncurses)
```

The `ncurses` target exports the header directory and uses the same musl clock definitions as native applications. The embedded ANSI profile supports 256 colors and 256 color pairs, keypad navigation and cursor visibility without a terminfo database. Recompile existing applications with the new header and library. Mouse input and palette changes are unavailable.

## Measure elapsed time

Include `<time.h>` in a program linked with `EFI64DOS::runtime`. Use `CLOCK_MONOTONIC` for durations, frame timing and timeouts. It starts at kernel clock initialization, is shared by all native programs and never decreases. Two reads can return the same time.

```c
#include <stdint.h>
#include <stdio.h>
#include <time.h>

static uint64_t milliseconds(const struct timespec *ts) {
    return (uint64_t)ts->tv_sec * 1000 + ts->tv_nsec / 1000000L;
}

int main(void) {
    struct timespec start, end;
    const struct timespec delay = { .tv_sec = 0, .tv_nsec = 16000000L };
    if (clock_gettime(CLOCK_MONOTONIC, &start) ||
        nanosleep(&delay, NULL) ||
        clock_gettime(CLOCK_MONOTONIC, &end)) {
        perror("clock");
        return 1;
    }
    printf("Elapsed %llu ms\n",
           (unsigned long long)(milliseconds(&end) - milliseconds(&start)));
    return 0;
}
```

- `clock_gettime` returns 0 on success and −1 on error. Unsupported clock IDs set `errno` to `EINVAL`. A null time output sets `EFAULT`. The nanosecond field ranges from 0 through 999,999,999.
- `clock_getres(CLOCK_MONOTONIC, &res)` reports the nominal tick resolution. Actual accuracy depends on the timestamp counter. The kernel uses CPU or hypervisor frequency information, then tries PIT channel 2. If neither works, it prints a warning and assumes 1 GHz. Durations can be inaccurate on that fallback.
- `nanosleep` takes relative seconds and nanoseconds. `usleep` from `<unistd.h>` takes microseconds. Both yield to other runnable threads while waiting and may return later than requested.
- `CLOCK_REALTIME` and `gettimeofday` use the hardware clock interpreted as UTC plus the offset in `/etc/preferences.conf`. If the RTC is unavailable, the fallback is 2026-01-01 UTC plus uptime. A successful [ntp command](README.md#network-time) steps the shared wall clock to the sampled UTC time. This also affects musl `time(NULL)`. Use `CLOCK_MONOTONIC` for intervals across a clock adjustment.

## Read and write FAT and EFS files

Use `<stdio.h>` and normal musl streams. Relative names use the shell's current directory. For an explicit drive, use `"C:/DATA/NOTES.TXT"` or `"C:\\DATA\\NOTES.TXT"`. The parent directory must exist. Use 8.3 names for new FAT files. EFS supports names of up to 55 bytes. On a writable system disk, `fopen("C:/NOTES.TXT", "wb")` creates a file on EFS. The CD system volume is read-only. Kernel file sizes are limited to 32 bits, and open files must fit in available memory.

This example **creates or replaces** `NOTE.DAT` in the current directory. It writes four bytes including a zero, seeks back to the beginning, then reads them into a separate buffer.

```c
#include <stdio.h>

int main(void) {
    const unsigned char data[] = { 10, 0, 20, 30 };
    unsigned char copy[sizeof data];
    FILE *fp = fopen("NOTE.DAT", "w+b");
    if (!fp) {
        perror("NOTE.DAT");
        return 1;
    }

    int ok = fwrite(data, 1, sizeof data, fp) == sizeof data &&
             fseek(fp, 0, SEEK_SET) == 0 &&
             fread(copy, 1, sizeof copy, fp) == sizeof copy;
    if (fclose(fp) != 0) {
        perror("Closing NOTE.DAT");
        return 2;
    }
    if (!ok) return 3;
    printf("First byte %u, last byte %u\n", (unsigned)copy[0], (unsigned)copy[3]);
    return 0;
}
```

| Mode | Behavior |
| --- | --- |
| `r`, `rb` | Read an existing file. |
| `w`, `wb` | Create a file or truncate its contents. |
| `a`, `ab` | Create if missing and append each write at the end. |
| `r+`, `w+`, `a+` | Read and write with the corresponding creation and truncation behavior. Seek before reading from an append stream. |

- `fread` and `fwrite` return counts of complete items. With an item size of 1 the counts are bytes. Use `feof` and `ferror` to distinguish a short read at end of file from an error.
- Use `SEEK_SET`, `SEEK_CUR` or `SEEK_END` with `fseek`. A positioning call between reads and writes on an update stream also handles the change of direction. Negative resulting positions fail. This target uses 32-bit signed `long` offsets.
- `fflush(fp)` sends musl's buffered bytes to the kernel's file cache. **Check the return value of `fclose(fp)`** because write-back can fail. To commit while keeping a writable stream open, call `fflush(fp)` followed by `fsync(fileno(fp))` from `<unistd.h>` and check both results.
- The kernel caches FAT and EFS file contents per handle in kernel memory. Close a writer before reopening the same file. Avoid simultaneous writers. There are 29 shared file slots above the three console descriptors.
- Files must be on a volume mounted by the kernel. Booting via BIOS USB services does not by itself make that USB drive available to applications. Read-only CD volumes reject writes.
- The QEMU command above uses `snapshot=on`. Writes are visible within the VM until it shuts down. For persistent data, use a separate writable copy of the image without snapshot mode. Rebuilding `bootdisk` can replace the generated image.

## Download over HTTPS

Include `<edos_tls.h>` and link `EFI64DOS::runtime` as usual. Both host and
guest TinyCC include these functions. Install the matching kernel and one
of the two TLS services. Use `-cpu max -nic user,model=e1000` in QEMU.
The first transfer may wait for DHCP, DNS and an NTP sample.

```c
#include <edos_tls.h>
#include <stdio.h>

int main(void) {
    static unsigned char body[65536];
    int status;
    ssize_t n = edos_https_get("https://example.com/", body, sizeof body, &status);
    if (n < 0) {
        if (status >= 300) fprintf(stderr, "HTTP %d\n", status);
        else perror("HTTPS");
        return 1;
    }
    return fwrite(body, 1, n, stdout) != (size_t)n;
}
```

The GET helper accepts DNS names and optional ports, follows at most five
HTTPS redirects and decodes HTTP/1.1 chunk framing. It accepts status 200
and 204. The optional status output is zero until an HTTP response arrives.
Read only the returned byte count. The buffer can contain binary data and
has no trailing NUL. Ignore its contents after an error.

For a custom request use
`edos_tls_exchange(host, port, request, request_size, response, capacity)`.
This blocking call sends one byte sequence through the selected service and
returns the complete decrypted reply, including any protocol headers.
Use a protocol in which the server closes the connection after replying.
For HTTP send a Host header and Connection: close. The service requires a
TLS close notification. Persistent sessions and IP literals are unsupported.

Both interfaces return -1 and set errno on failure. The request limit is
2,047 bytes. Response capacity is at most 8 MiB including HTTP headers and
framing. Use a static buffer or anonymous mmap for large replies. The
default application malloc arena is 1 MiB. EMSGSIZE indicates a size limit,
EBUSY indicates another transfer or Setup, and EACCES can indicate a rejected
handshake or an untrusted service executable. One transfer runs at a time.
The SDK sends each request to a fresh Ring 3 OpenSSL helper through
a private Unix-domain stream socket. Applications do not link OpenSSL.
The service requires both libraries in `/usr/lib64` and aborts on
certificate verification errors.

## Draw on the framebuffer

Include `musl-libc/port/efi64dos.h` and link `EFI64DOS::runtime`. Coordinates are physical pixels measured from the top left. X increases to the right and Y increases downward. Colors use `0x00RRGGBB`. Drawing clips to the visible display and accounts for hardware row padding and RGB/BGR ordering.

| Function | Effect |
| --- | --- |
| `fb_width()`, `fb_height()` | Return the visible size in pixels. Both return zero if the runtime has no supported framebuffer. |
| `fb_clear(rgb)` | Paint the entire display. The text cursor stays in place. |
| `fb_pixel(x, y, rgb)` | Draw one pixel. Off-screen coordinates are ignored. |
| `fb_fill_rect(x, y, width, height, rgb)` | Fill a rectangle starting at its top-left corner. |
| `fb_blit(x, y, width, height, pixels)` | Copy a packed array of `uint32_t` colors, row by row. Supply at least `width * height` pixels, even when partly clipped. |

```c
#include <stdio.h>
#include "efi64dos.h"

int main(void) {
    if (!fb_width() || !fb_height()) return 1;
    int x = (int)fb_width() / 2;
    int y = (int)fb_height() / 2;
    const uint32_t tile[] = { 0xff0000, 0x00ff00, 0x0000ff, 0xffffff };

    fb_clear(0x102030);
    fb_fill_rect(x - 60, y - 40, 120, 80, 0x21b890);
    fb_pixel(x, y, 0xffffff);
    fb_blit(x + 10, y, 2, 2, tile);
    getchar();
    fb_clear(0);
    return 0;
}
```

Drawing is immediate. The shell and your program share the display, so console output can overwrite pixels. There is no automatic screen restoration on exit.

### Try the sketchpad

The boot disk includes SKETCH.EXE (`test/src/sketch.c`). Type `sketch.exe` and press a key to start. Move with **I** (up), **J** (left), **K** (down) and **L** (right). Paint with **1–7**, erase with **0**, save with **S** and quit with **Q**. Quitting discards unsaved changes. The program reads `SKETCH.DAT` from the current directory at startup. Use a directory without an unrelated file of that name.

## Terminal signals

Rebuild native programs with the matching runtime. Ctrl-C, Ctrl-\\ and
Ctrl-Z deliver `SIGINT`, `SIGQUIT` and `SIGTSTP` in Ring 3. Use `signal`
or a zero-initialized `struct sigaction` with `sa_handler`. Nonzero
sa_mask and sa_flags fields are unsupported. Use sigprocmask for the thread mask. A caught signal can interrupt
a read, pipe operation or sleep with `errno == EINTR`. Handlers also run
during CPU loops. Prefer a flag of type `volatile sig_atomic_t` and do
cleanup in normal code.

```c
#include <signal.h>
#include <stdio.h>

static volatile sig_atomic_t stop;
static void interrupt(int sig) { stop = 1; }

int main(void) {
    if (signal(SIGINT, interrupt) == SIG_ERR) return 1;
    while (!stop) { }
    puts("Interrupted");
    return 0;
}
```

`SIG_IGN` ignores the corresponding shortcut. Default SIGINT and SIGQUIT
end the foreground command. Default SIGTSTP suspends the foreground job.
Resume it from Bash with `fg` or `bg`. Ctrl-D sends EOF to cooked
console reads. For direct key handling, include `<efi64dos.h>` and use
`edos_tty_raw(1)`, then restore with `edos_tty_raw(0)`. ncurses `raw()`
and polling `kbd_poll_event` enable raw input. The shell has its own
line editor. Ctrl-Alt-F1 through Ctrl-Alt-F12 switch terminals.

Use `getpgrp`, `getpgid` and `setpgid` for process groups and `tcgetpgrp`
and `tcsetpgrp` for terminal ownership. `kill` targets a PID or a process
group within the same terminal. Background console reads normally cause
SIGTTIN. SIGSTOP and SIGKILL cannot be caught. Rebuild applications with
the updated runtime for these interfaces.

## Device files

Use `open`, `read`, `write`, `close` or musl streams with these paths.
They are character devices. Only `/dev/fb0` supports seeking. The kernel
reserves `/dev` and `/mnt` as virtual directories on C:.

| Path | Behavior |
| --- | --- |
| `/dev/fb0` | Read, write, seek or map the calling virtual terminal's 32-bit framebuffer. |
| `/dev/dri/card0` | Query the software display driver and current display mode with `ioctl`. |
| `/dev/null` | Reads return EOF. Writes are discarded. |
| `/dev/zero` | Reads fill the buffer with zeroes. Writes are discarded. |
| `/dev/random`, `/dev/urandom` | Both read RDRAND output in chunks of up to 4096 bytes. Writes are discarded. |
| `/dev/tty` | Opens the calling process's terminal even with redirected standard input. |
| `/dev/tty1` through `/dev/tty12` | Write to a specific terminal without switching keyboard focus. Reading another session's input fails with `EIO`. |

### Loadable character drivers

Only load trusted code. A `.kd` runs with kernel privileges and has no fault
isolation or signature verification. Both real and effective UID must be zero
to insert or remove a driver. The sample in
[kernel/tests/kdtest.c](https://github.com/EFI64-DOS/kernel/blob/main/tests/kdtest.c)
implements a two-page memory device.

Build from a guest shell with the updated TinyCC, then load and unload it.

```sh
tcc -kd kdtest.c -o /tmp/kdtest.kd
insmod /tmp/kdtest.kd
ls /dev
rmmod kdtest
```

The SDK also provides `edos-tcc -kd` and a CMake helper for freestanding C.

```cmake
cmake_minimum_required(VERSION 3.22)
project(example C)
find_package(efi64dos CONFIG REQUIRED)
efi64dos_add_driver(kdtest kdtest.c)
```

The linker selects the `edos_driver` entry point and emits a relocatable
EDOS image with the driver flag. There is no user startup, libc or dynamic
import resolution. The kernel identifies modules by case-insensitive
filename without the final `.kd`. Names may have up to 55 ASCII letters,
digits, dots, hyphens or underscores and cannot start with a dot.

```c
#include <driver.h>
#include <errno.h>

static ssize_t empty_read(void *priv, void *buf, size_t n, off_t at) {
    return 0;
}
static const edos_dev_ops_t ops = { .read = empty_read };

int edos_driver(const edos_driver_api_t *api, int action) {
    if (api->abi != EDOS_DRIVER_ABI) return -EINVAL;
    if (action == EDOS_DRIVER_LOAD)
        return api->register_device(api->owner, "empty", &ops, NULL);
    return api->unregister_device(api->owner, "empty");
}
```

- Register a single name or `/dev/name` during load. The kernel copies the
  operations table. The driver owns the shared `priv` pointer. Nodes are
  character devices with mode 0666. Built-in names and the prefixes
  `tty` and `fb` are reserved.
- Return zero for success from initialization, open and close. Return a byte
  count from read and write, a readiness mask from poll, or a nonnegative
  result from ioctl. Errors are negative errno values. The kernel maintains
  a shared 64-bit offset per open description. Seeking supports `SEEK_SET`
  and `SEEK_CUR`. Callbacks run synchronously and must not block.
- Use `_IO` for requests without data. Use `_IOR`, `_IOW` or `_IOWR` for flat
  argument records. Match the complete request number before accessing
  the buffer. Never follow embedded user pointers or retain an I/O buffer.
- Allocate shared storage with `api->alloc_pages(api->owner, bytes)` during
  load. Return a page-aligned address within that storage from mmap, or
  NULL on failure. Only shared, non-executable mappings are supported.
  Reserve entire pages for public data, including the final partial page.
- Unloading returns `EBUSY` until all open descriptions, duplicates and
  mappings have been released across processes. Close runs once at final
  release. Unload is a final notification. The kernel removes leftover
  nodes and frees the module's pages on unload or failed initialization.
- Limits are 16 drivers, 64 dynamic nodes total, a 4 MiB image per driver
  and 16 allocations totaling at most 16 MiB per driver.

### Display devices

The current driver exposes one display, numbered zero. The nodes are
created at boot when a supported linear framebuffer is available.
Opening either from a text-only window terminal fails with `ENODEV`.

Include `<sys/ioctl.h>` and `<linux/fb.h>`. On either descriptor, use
`FBIOGET_VSCREENINFO` for resolution and channel bit offsets and
`FBIOGET_FSCREENINFO` for byte pitch and buffer length. Use
`fix.line_length` for the distance between rows, including padding.
Physical addresses are withheld.

Open `/dev/fb0` with `O_RDWR` and use
`mmap(NULL, fix.smem_len, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0)`.
The mapped pixels are shared with the SDK drawing functions. Closing
the descriptor leaves the mapping valid until `munmap` or process exit.
Offsets must be page aligned. Private and executable mappings are rejected.

Include `<drm/drm.h>` for `DRM_IOCTL_VERSION` and `DRM_IOCTL_GET_CAP`
on `/dev/dri/card0`. The driver reports zero for `DRM_CAP_DUMB_BUFFER`.
Applications requiring DRM modesetting, GPU rendering or buffer allocation
need a framebuffer fallback. Unsupported requests return `ENOTTY`.

### Terminal devices

Windowed consoles use private tty numbers 13 through 20. A program can
open its own terminal by name or through `/dev/tty`. Rebuild against the
updated SDK for `isatty()` and `ttyname()` to recognize these devices.
Use standard file descriptors and ANSI sequences for text applications.
Window terminals have no linear framebuffer. The GUI uses `SYS_WINDOW_TTY`
to attach a forked child, read changed text cells, forward input and close
the session. Only the presenting parent controls its window terminals.

Random reads return `ENODEV` without RDRAND and `EIO` if the hardware
fails repeated attempts before producing any bytes. Handle short reads.
There is no separate entropy pool or blocking policy. Use `-cpu max` in
QEMU to exercise these devices.

`isatty(fd)`, `ttyname(fd)` and `ttyname_r(fd, buf, size)` identify
terminal descriptors including duplicates. Allow 11 bytes for the
longest terminal path including its terminator. Rebuild with the new
runtime to use these functions with the device nodes.

Mounted volumes after C: are available by drive letter under `/mnt`.
For example, `fopen("/mnt/D/FILE.TXT","rb")` opens the same file as
`fopen("D:/FILE.TXT","rb")`. Both forms inherit the volume's existing
permissions and filename rules. C: has no alias under `/mnt`.

## Process files

The kernel mounts a read-only process view at `/proc` on C: for native
programs. Each open captures a snapshot. Read with `fopen` and `fread`,
seek within that snapshot, then close and reopen to refresh it. A PID
can disappear between listing the directory and opening a file.

| File | Contents |
| --- | --- |
| `/proc/uptime` | Monotonic uptime and estimated idle seconds |
| `/proc/loadavg` | 1, 5 and 15 minute averages of runnable native processes, runnable/total counts and highest listed PID |
| `/proc/stat` | Sampled user, nice (zero), system and idle ticks, plus runnable count and background network poll count |
| `/proc/meminfo` | Heap capacity and reusable space in KiB, plus cumulative disk cache hits and misses |
| `/proc/kmsg` | Timestamped 64 KiB kernel log snapshot. Use `dmesg` to print or `dmesg -c` as root to print and clear |
| `/proc/PID/status` | Name, state, PID, parent, process group, terminal, real and effective UIDs and GIDs, mapped KiB and user ticks |
| `/proc/PID/comm` | Executable basename without .exe, up to 63 bytes |
| `/proc/PID/cmdline` | NUL-separated arguments, up to 512 bytes including the final NUL |
| `/proc/PID/stat` | Linux-style fields 1 through 24, including user ticks (14), start ticks (22), mapped bytes (23) and mapped pages (24) |

Replace PID with a decimal process ID or `self` for the opener. States
are R (runnable), S (waiting), T (stopped) and Z (awaiting collection).
The timer samples at 250 Hz. Mapped memory covers the native image,
stack, heap, startup arguments and syscall gates. It excludes the shared
framebuffer and kernel allocations. Shared CoW pages count in each process. The view covers all terminals. Avoid passing secrets on command lines.

## Accounts and EFS permissions

Fresh Setup installations start at a login prompt. The first user belongs to
`admin`. Use `sudo command` with your own password, or `sudo -i` for a root
shell. Direct root login starts locked. Use `sudo passwd root` to assign a
separate root password if needed. Use `su NAME` to start a login session or
`su NAME -c 'command'` to run one shell command as that user.

Setup writes root-owned /etc/passwd, /etc/group and /etc/hostname (0644),
/etc/shadow and /etc/gshadow (0600), and /etc/sudoers (0440). The kernel
requires the caller to appear explicitly in the admin member list and
`%admin ALL=(ALL:ALL) ALL` in sudoers. The limited policy parser also accepts
`Defaults pwfeedback` and `Defaults !pwfeedback`. Fresh installations enable
asterisks at the sudo prompt. Existing installations without this setting
retain hidden input. The setting has no effect on login or su.
The `hostname` command, Bash, `gethostname()` and `uname -n` read the local
hostname. Root can persist a change with `hostname NAME` or `sethostname()`.

The first boot of an unconfigured development volume opens a root shell. On a writable
EFS installation, create the root password before creating other accounts.
Use a CPU with RDRAND, such as QEMU `-cpu max`, for password salt generation.
Enter passwords at the prompts. They are never command arguments.

```sh
passwd root 0
passwd alice 1000 100
```

New terminals and subsequent boots now start `LOGIN.EXE`. Existing sessions
keep their credentials. Switch to tty2 with Ctrl-Alt-F2 to try the new login.
Use `passwd alice` to change a password and `su alice` to start another
shell. `su` defaults to root. A non-root caller supplies the target password.
Exit the nested shell to return. Rebuild or update old media with the matching
utilities before provisioning an account.

The kernel reads `/etc/passwd` (0644) and `/etc/shadow` (0600) on C:.
The private file holds salted PBKDF2-HMAC-SHA256 verifiers and aging fields.
Existing private seven-field databases are converted on a successful
password login or update. Legacy verifiers are upgraded individually on
password authentication. New accounts receive `/home/NAME` and `/bin/sh.exe`.

Root can also create a locked account with `useradd -u 1001 bob` and set
its password with `passwd bob`. Use `passwd -l bob`, `passwd -u bob`,
`passwd -S bob`, `chage -M 90 bob` and `chage -E 22000 bob` to lock,
unlock, inspect, set maximum password age and set expiry in Unix days.
The EDOS PAM subset is available via `EFI64DOS::pam` and
`<security/pam_appl.h>`. See the [shadow port](https://github.com/EFI64-DOS/shadow)
for the session API and implementation limits.

Include `<unistd.h>` and `<sys/stat.h>`. Real and effective IDs are available
through `getuid`, `getgid`, `geteuid` and `getegid`. Fork and exec preserve
credentials. IDs range from 0 to 65534. File owners can call `chmod` and
root can call `chown`. Creation masks out group and other writes. Directory
traversal requires search permission. Root bypasses rwx checks while
immutable inodes remain protected. Non-root access to FAT is read-only.
The kernel restricts clock changes, reboot, network configuration,
installer disk operations and cross-user signals to root.

This system is experimental. Use disposable credentials. Boot scripts,
the boot medium and programs with access to the same terminal remain
trusted.

## Processes and pipes

Include `<unistd.h>`, `<sys/wait.h>` and `<fcntl.h>`. Build programs against the
updated SDK or TinyCC. The following example captures the output of HELLO.EXE.
Press **Z** to let HELLO.EXE exit and flush its buffered output.

```c
#include <stdio.h>
#include <unistd.h>
#include <sys/wait.h>

int main(void) {
    int ends[2], status;
    if (pipe(ends) < 0) return 1;
    fflush(NULL);
    pid_t child = fork();
    if (child < 0) {
        close(ends[0]);
        close(ends[1]);
        return 1;
    }
    if (!child) {
        close(ends[0]);
        if (dup2(ends[1], STDOUT_FILENO) < 0) _exit(126);
        if (ends[1] != STDOUT_FILENO) close(ends[1]);
        char *args[] = {"HELLO.EXE", "from-child", NULL};
        execvp(args[0], args);
        _exit(127);
    }
    close(ends[1]);
    char buffer[256];
    ssize_t n;
    while ((n = read(ends[0], buffer, sizeof buffer)) > 0)
        fwrite(buffer, 1, n, stdout);
    close(ends[0]);
    if (waitpid(child, &status, 0) < 0 || n < 0 || !WIFEXITED(status)) return 1;
    return WEXITSTATUS(status);
}
```

- `fork()` shares the image, stack, arguments, environment and allocated heap
  in separate address spaces. A write to a shared writable page makes a
  private 4 KiB copy. Each process retains independent descriptor slots. Flush buffered output first. The child gets zero
  and the parent gets the child PID. The Bash shell has its own PID. PID 1 adopts
  orphans. Use `getpid()` and `getppid()` for current IDs.
- `execve(path, argv, envp)` replaces the image and retains the PID.
  A failed load returns −1 with the original image and descriptors intact.
  Pass null-terminated vectors with up to 512 entries each. Strings and
  pointer tables share a 64 KiB startup area. `execvp` inherits `environ`,
  searches colon-separated POSIX or semicolon-separated DOS `PATH` entries and tries an omitted
  `.EXE` suffix. Without PATH it checks the current directory and `C:\`.
- `waitpid` accepts a positive child PID, −1 for any child, zero for the
  caller's group or a negated process group ID. `WNOHANG` returns zero
  when nothing is ready. `WUNTRACED` reports stops via `WIFSTOPPED` and
  `WSTOPSIG`. A stopped child can resume and still needs to be reaped.
  Use `WIFEXITED` and `WEXITSTATUS` on the returned status. Normal exit
  reports the low eight bits. `_exit` skips flushing inherited stdio.
- Each process has 32 descriptor slots. `dup`, `dup2` and `fork` share file
  offsets and status flags. Use `F_GETFL` and `F_SETFL` for `O_NONBLOCK`
  and `O_APPEND`. `F_GETFD` and `F_SETFD` control per-slot `FD_CLOEXEC`.
  Duplicating to a different slot clears that flag on the destination.
- Pipes buffer 4096 bytes. Writes up to that size are atomic. Drain output
  before waiting and close all unused ends. Reads return zero once buffered
  data is consumed and all writers close. Nonblocking operations that would
  block return −1 with `EAGAIN`. A write without readers fails with `EPIPE`.
  The OS does not deliver SIGPIPE on a broken pipe.

## Memory, readiness and native threads

Use a matching kernel and SDK. The installed `edos_syscall.h` contains
the operation numbers and fixed-width argument records. Programs can use
the following C interfaces through `EFI64DOS::runtime`.

| Header | Operations |
| --- | --- |
| `sys/mman.h` | `mmap`, `munmap`, `mprotect`, `msync` |
| `poll.h`, `sys/select.h` | `poll`, `select`, `FD_SET` and related macros |
| `sched.h` | `clone`, `gettid`, `set_tid_address` |
| `linux/futex.h` | `futex` with wait, wake, bitsets, requeue, compare-requeue and wake-op |
| `asm/prctl.h` | `arch_prctl` with `ARCH_SET_FS`, `ARCH_GET_FS`, `ARCH_SET_GS` and `ARCH_GET_GS` |
| `signal.h`, `efi64dos.h` | `sigprocmask` and the runtime's `sigreturn` |

### Mapping memory

```c
#include <sys/mman.h>

int example(void) {
    char *page = mmap(NULL, 4096, PROT_READ | PROT_WRITE,
                      MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (page == MAP_FAILED) return 1;
    page[0] = 42;
    int failed = mprotect(page, 4096, PROT_READ) || page[0] != 42;
    return munmap(page, 4096) || failed;
}
```

Addresses for fixed mappings, protection changes, unmapping and file
offsets must be 4096-byte aligned. Lengths round up. Use `MAP_FIXED_NOREPLACE`
to avoid replacing live pages. The mapping arena excludes the first and
last GiB of the user slot. Pages are allocated eagerly. `MAP_STACK` and
`MAP_NORESERVE` are hints. Writable executable mappings are rejected.
`PROT_NONE` retains data. A destructive change overlapping a sibling's
active kernel buffer can fail with `EBUSY`.

Private mappings are copy-on-write across fork. Shared mappings retain
their frames across fork. File mappings retain the open description after
close. Shared aliases of the same description see the same bytes.
Use `msync(addr, len, MS_SYNC)` to check writeback errors before unmapping.
The synchronous backend completes async requests inline. The file backend
uses a signed 32-bit mapping offset limit. Pages beyond EOF are zero-filled
and writeback stops at EOF. Separate opens have independent caches.
Dynamic truncation, cache invalidation across opens and Linux SIGBUS
semantics beyond EOF remain unsupported.

### POSIX threads

Use `<pthread.h>` and link `EFI64DOS::runtime`. There is no separate
libpthread. Each new thread normally gets a 1 MiB stack with a 4 KiB guard.
Use `pthread_attr_setstacksize` to choose a smaller stack. Join threads
to reclaim their stacks immediately. Detached stacks are reclaimed on
a subsequent create or detach once the kernel clears the TID.

```c
#include <pthread.h>
#include <stdio.h>

static _Thread_local int value = 1;
static void *worker(void *out) {
    *(int *)out = ++value;
    return NULL;
}
int main(void) {
    pthread_t thread;
    int result;
    if (pthread_create(&thread, NULL, worker, &result)) return 1;
    if (pthread_join(thread, NULL)) return 1;
    printf("main=%d worker=%d\n", value, result);
    return 0;
}
```

Use the SDK Clang flags for compiler TLS. User code must leave FS under
runtime control. Private robust mutexes support owner recovery on normal
pthread exit. Deferred cancellation works at explicit checks, joins and
condition waits. Asynchronous cancellation, priority inheritance and
priority ceilings are unsupported. CPU clocks are sampled at 250 Hz.
### Logical CPUs and instruction sets

On homogeneous x86-64 systems with xAPIC, up to 32 logical CPUs can run
user code concurrently across processes and pthreads. CPU 0 also runs all
kernel services. Other CPUs pause during system calls and fault handling,
so compute-heavy work benefits most. Affinity masks must include CPU 0.
Systems without supported secondary CPUs use time slicing on CPU 0.

Use `sched_getaffinity(0, sizeof set, &set)` and `CPU_COUNT(&set)` to size a
worker pool. `sysconf(_SC_NPROCESSORS_ONLN)` reports online CPUs and
`_SC_NPROCESSORS_CONF` includes detected CPUs beyond the scheduler limit.
Read `/proc/cpuinfo` for logical and APIC IDs and boot CPU feature flags.
Where RDTSCP is available, TSC_AUX holds the logical CPU index. The kernel
preserves YMM state when AVX is enabled. Check CPUID and XGETBV before
using AVX or AVX2 in portable binaries. AVX-512 state is unsupported.

### Waiting and thread startup

`poll` uses milliseconds, including zero for a probe and negative values
for an indefinite wait. `select` uses a relative timeval, updates it to
the remaining time and reports the count of ready bits. Both yield while
waiting. They support the existing 32 descriptors, including pipes,
terminal input and regular files. There is no socket readiness backend.

Pass a function, aligned top of a writable stack, flags and argument to
`clone`. Optional arguments are parent TID pointer, TLS base and child
TID pointer in order. Supply placeholders through the last argument
required by the flags. For a thread, combine `CLONE_VM | CLONE_SIGHAND |
CLONE_THREAD`. Use `CLONE_FILES` and `CLONE_FS` for shared descriptors and
working directories. Signal dispositions live in the shared runtime.
`CLONE_SETTLS` sets FS. Pass a pointer cast to `uintptr_t` for the second
argument to `arch_prctl`. Returning from the callback exits that thread.
The C runtime's `_exit` terminates the thread group. Wait for
`CLONE_CHILD_CLEARTID` before reclaiming the stack. Use aligned 32-bit
futex words and recheck the word after a wake or `EAGAIN`. WAIT takes a
relative timeout and WAIT_BITSET takes an absolute deadline. Priority
inheritance and robust lists are unavailable.

The asynchronous signal trampoline calls `sigreturn` automatically. The
kernel restores the saved registers, floating-point state, flags, stack
and signal mask. Up to four nested interrupt contexts are retained.
Ordinary calls outside a handler fail with `EINVAL`.

### Libc port boundary

The static musl port uses EDOS startup, Microsoft x64 calls, 32-bit long,
64-bit pointers and 16-bit wchar_t. It implements the functionality needed
by the bundled programs. The upstream headers also declare functions outside
this profile. Use pthread_create for kernel-scheduled threads. The SDK
uses Clang emulated TLS, backed by a per-thread FS pointer, and provides
thread-local errno and pthread keys. Avoid mixing raw clone with pthreads. JamVM uses its own fibers.
The native ABI uses RAX for the operation and result, R10/RDX/R8 for
arguments and SYS_ERROR for errors. See `musl-libc/runtime/native.c` and
`test/src/native.c` for the request layouts and a working thread example.

## Runtime capabilities

| Area | Current behavior |
| --- | --- |
| Console | `puts`, `putchar`, `printf` and `fprintf(stderr, ...)` share the display by default. Console output skips embedded NULs. |
| Descriptors | By default 0 is keyboard input and 1 and 2 are text output. All three can be redirected. A nonempty keyboard `read` returns one byte at a time. Seeking on the console fails with `ESPIPE`. |
| Computation | Use ordinary C arithmetic, arrays, structs, string operations and memory buffers. The build links the musl runtime including math. Individual library functions can still depend on missing platform services. |
| Heap | `malloc`, `calloc`, `realloc` and `free` share a default 1 MiB arena with musl, including its stream buffers. Check for `NULL` and leave room for allocator overhead. |
| Files | musl streams use the kernel file table. `stat`, `fstat` and `mkdir` are available. FAT ignores the permission mode passed to `mkdir`. `unlink`, `rmdir` and `rename` operate on mounted volumes. `link` reports `ENOSYS`. |
| Time | [Clock functions](#measure-elapsed-time) support elapsed time and delays. Preferences and `ntp` can adjust UTC. `times` still reports `ENOSYS`. |
| Processes | [Fork, exec, wait and pipes](#processes-and-pipes) are available. [Terminal signals](#terminal-signals) are supported. Use `kill` to signal a process or group. |
| Other devices | See [native threads](#memory-readiness-and-native-threads) for the low-level thread API. |
| Nonlocal jumps | Avoid `setjmp` and `longjmp`. The installed x86-64 assembly uses a different calling convention from native EFI64-DOS programs. |

## Add an executable to the OS repository

Save a program in `test/src/greet.c`. Add these lines to `test/CMakeLists.txt`.

```cmake
add_executable(GREET.EXE src/greet.c)
target_link_libraries(GREET.EXE PRIVATE EFI64DOS::runtime)
```

Run `cmake --build cmake-build-debug --target GREET.EXE -j4`. Copy `cmake-build-debug/GREET.EXE` to a FAT or EFS volume visible to the guest while the VM is stopped. From that directory, run `greet.exe Ada Lin`. The default boot images package the bundled native applications on EFS. Adding a CMake target alone does not put it on that image.

To impose a 4 MiB heap limit for this executable, set the definition on its CMake target and rebuild. Each program compiles its own copy of the syscall implementation.

```cmake
target_compile_definitions(GREET.EXE PRIVATE EFI64DOS_HEAP_SIZE=4194304)
```

The stack defaults to 256 KiB. Applications with large nested frames can request 64 KiB through 8 MiB. For example, Quake requests 1 MiB.

```cmake
target_link_options(GREET.EXE PRIVATE --stack 1048576)
```

## Startup and exit

Clang compiles C to x64 COFF objects. The SDK's `bin/edos-tcc` statically links the runtime and writes an EDOS v1 image with `EDOS_FLAG_OS_API` and `EDOS_FLAG_SPLIT`. The kernel dispatches by magic and the [EDOS loader](https://github.com/EFI64-DOS/kernel/blob/main/common/fs/edos.c) relocates the payload, zeroes BSS and calls `_start` on a private stack using the Microsoft x64 calling convention. The startup code in `musl-libc/runtime` initializes the OS interface (`musl-libc/port/os_api.h`) and calls your `main`. The CMake target supplies the entry point and compiler flags. No `AppMain`, Windows SDK or DOS interrupt calls are required.

Return 0 for success and a positive value for an error. Use `echo $?` to inspect the previous command’s exit status. Returning from `main` and calling `exit(status)` run registered `atexit` handlers and flush streams. Calling `_exit(status)` skips those steps. Both paths release the process heap and descriptors. The parent can collect the exit status.

EDOS and compatible PE32+ programs execute at CPL 3 with a private page table, stack, heap and argument copy. musl issues SYSCALL. An invalid user memory access terminates the process with SIGSEGV. Ring 3 processes are time-sliced. They share the filesystem and the console and framebuffer of their own terminal. Use trusted programs in a disposable VM.

Rebuild the kernel, TinyCC, SDK and apps together. The loader rejects older EDOS files without the page-aligned code boundary (status −2). The runtime supports one contiguous musl heap that grows on demand within a 64 GiB virtual range, subject to physical memory and any explicit EFI64DOS_HEAP_SIZE override. See the [kernel notes](https://github.com/EFI64-DOS/kernel#native-process-isolation) for the calling convention and current limits.

### Guest SDK paths

Fresh EFS installations link `/include`, `/lib` and `/lib64` to their counterparts under `/usr`. The relative targets stay inside the volume when mounted with FUSE. Use `lstat` and `readlink` to inspect the links.

Guest TinyCC includes the standard C headers and runtime internally. It also searches `/usr/local/include` and `/usr/include` for additional headers. Setup installs the OS headers including `edos_tls.h` and `curses.h` in `/usr/include` and the 64-bit archives in `/usr/lib64`. After explicit `-L` paths, TinyCC searches `/usr/local/lib64`, `/usr/local/lib`, `/usr/lib64` and `/usr/lib`. For example, run `tcc hello.c -lncurses -o /tmp/hello.exe` to link a curses program.

Setup installs `pkgconf` and `pkg-config` in `/usr/bin`. Both commands read
`/usr/lib/pkgconfig` (also accessible as `/USR/LIB/PKGCONFIG` in EFI64-DOS).
The build generates `ncurses.pc`, `efi64dos.pc` and `libpkgconf.pc` using the
versions in their source trees. The archives live in `/usr/lib64`.

```sh
pkgconf --list-all
pkg-config --modversion ncurses
pkg-config --cflags --libs libpkgconf
tcc hello.c $(pkg-config --cflags --libs ncurses) -o /tmp/hello.exe
```

The default system search paths are omitted from flag output. Use
`--keep-system-cflags` and `--keep-system-libs` to include them. Set
`PKG_CONFIG_PATH` to search extra directories before the defaults.

### Executable names and interpreters

Bash tries the exact name first. To run a program in the current directory
use `./name`. Native executables start with `EDOS`. The loader also accepts
PE32+ binaries. An MZ program without a PE signature runs in the DOS emulator
from a root shell. The emulator accepts up to 14 arguments after the program
name. It retains the same privilege restriction as the DOS shell command.

For scripts the kernel accepts a first line up to 511 bytes after the
`#!` marker, LF or CRLF, and one optional argument. It passes the script
path and the original arguments after that argument. Use a full interpreter
path such as `#!/bin/awk -f`. An omitted .exe suffix is tried if necessary.
Recursive interpretation stops after four levels. Use `chmod +x script`
to enable execution on EFS. Normal file permissions still apply.

### System identification

Include `<sys/utsname.h>` and call `uname(&info)` with a `struct utsname`.
On success it returns 0 and supplies sysname, nodename, release, version
and machine. The current implementation reports fixed platform information,
including EFI64-DOS and x86_64. Run `uname -a` to print the fields.

### Using GCC on the host

After installing the SDK, put its bin directory on PATH. Supply an AMD64
MinGW-w64 cross compiler on PATH or set EFI64DOS_GCC to its absolute path
for the edos-gcc driver. For CMake select
`lib/cmake/efi64dos/efi64dos-gcc.cmake` from the SDK in a fresh build
directory and optionally set `-DEFI64DOS_GCC=/path/to/x86_64-w64-mingw32-gcc`.

```sh
edos-gcc -shared twice.c -o libtwice.dynll
edos-gcc main.c -L. -ltwice -o demo
```

GCC produces C objects and the EDOS linker writes the final executable.
TinyCC is still available on both the host and EFI64-DOS.

### Using GCC inside EFI64-DOS

Run `setup` and select **GCC 17 C and C++ compilers** to download GCC alongside TinyCC.
For a developer image, build the optional `gcc-bootdisk` target with `EFI64DOS_BUILD_GCC=ON`
and a space-free `EFI64DOS_GCC_WORK` directory. See the GNU repository's
README for the host prerequisites. Boot `efi64dos-gcc.img` to use
`/bin/GCC.EXE`, `/bin/CC1.EXE` and `/bin/TCC.EXE` together.

```sh
gcc DEMO.C -o hello.exe
./hello.exe
gcc -O2 -c DEMO.C -o hello.o
gcc hello.o -o optimized.exe
./optimized.exe
```

Select **GNU binutils** in Setup to install GNU as and ld independently of GCC.
With both packages installed, use the same backend for compilation and linking.
The object tools operate on AMD64 COFF before the final EDOS link.

```sh
gcc -fuse-ld=bfd -c DEMO.C -o /tmp/demo.o
objdump -d /tmp/demo.o
gcc -fuse-ld=bfd /tmp/demo.o -o /bin/hello.exe
hello.exe
```

Use `g++ hello.cpp -o hello.exe` for freestanding C++ in the guest.
The package includes cc, cpp, c++ and both compiler frontends. It does
not include libstdc++, exceptions or RTTI. TinyCC assembles and links by default.
Use one source per compilation and link multiple objects in a separate
invocation. This port supports a subset of GCC options and GAS assembly.

### Native shared libraries

The SDK and guest TinyCC support EDOS shared libraries on x86-64. A native
`.dynll` uses the EDOS header and Microsoft x64 calling convention. Linux ELF
libraries and Windows DLLs require different loaders.

For example, put `int twice(int x) { return 2*x; }` in `twice.c`. Build
it on a writable EFI64-DOS system with `tcc -shared twice.c -o /usr/lib64/libtwice.dynll`.
An executable can declare `extern int twice(int);` and link with
`tcc main.c -ltwice -o /tmp/demo.exe`. The kernel resolves the import
before entering the executable. To load it on demand, compile the following
program without `-ltwice`.

```c
#include <dlfcn.h>
#include <stdio.h>

int main(void) {
    void *lib = dlopen("libtwice.dynll", RTLD_NOW | RTLD_LOCAL);
    if (!lib) { puts(dlerror()); return 1; }
    int (*twice)(int) = dlsym(lib, "twice");
    if (!twice) { puts(dlerror()); dlclose(lib); return 1; }
    printf("%d\n", twice(21));
    return dlclose(lib) != 0;
}
```

Out-of-tree CMake projects can use ordinary shared targets after
`find_package(efi64dos CONFIG REQUIRED)`.

```cmake
add_library(twice SHARED twice.c)
target_link_libraries(twice PRIVATE EFI64DOS::runtime)
add_executable(DEMO.EXE main.c)
target_link_libraries(DEMO.EXE PRIVATE twice EFI64DOS::runtime)
```

Install the generated `libtwice.dynll` in `/usr/lib64` and the executable in
`/usr/bin`. The kernel resolves bare names and declared dependencies under
`C:/usr/lib64`. Pass a full path to `dlopen` for other locations. Each
library exports its public definitions. Mark private helpers `static`.
Use `-rdynamic` to include exports from the main image for `dlopen(NULL,...)`.
The executable includes the musl startup and syscall adapter. Shared code
must link its own dependencies explicitly and cannot rely on symbols from
the main executable to satisfy import relocations.

Each address space supports 24 libraries in a 160 MiB virtual region.
Binding is eager even with `RTLD_LAZY`. Circular dependencies, automatic
constructors, thread-local storage and `RTLD_NEXT` are unsupported.
`RTLD_GLOBAL` makes symbols visible to `dlsym(RTLD_DEFAULT,...)`.
`RTLD_NOLOAD` only acquires an already loaded module. `RTLD_NODELETE`
keeps a module resident. Each successful open requires a matching close.
Startup dependencies remain resident for the lifetime of the executable.
Stop using all library pointers before the last close. Identical relocated
code can share read-only executable frames. Mutable data is private to each
process and follows normal fork copy-on-write rules.


### Shared runtime for bundled commands

The combined build links the bundled Coreutils commands, `chmod` and the
native tools in `system/utils/tools` against `/usr/lib64/libcommands1.dynll`.
Setup installs the library before the commands. Update the kernel, library
and commands together. The shell, init, login and Setup retain static
runtimes so they can start independently.

To migrate another internal tool, link it with `edos_command_runtime`.
Each executable keeps its entry point. The shared library supplies musl
functions, syscall wrappers and signal handling. Add any missing musl
functions to `command_api` in `musl-libc/runtime/CMakeLists.txt` and rebuild
the image. Keep existing exports compatible or use a new library name
and update the installation list. The SDK default remains
`EFI64DOS::runtime` for standalone programs.

The kernel shares matching relocated library images and export tables
while they are in use. For libraries with at most 64 KiB of writable
pages, those pages start out shared and become private on first write.
Each command grows its own heap in 4 KiB pages up to 1 MiB.

`LibShared` in `/proc/meminfo` counts duplicate physical library pages
avoided across live mappings. It excludes the first mapping of each
frame and the loader's reference. To see sharing, run several external
`sleep 60 &` commands and read `cat /proc/meminfo`. Use the change in
`MemFree` to assess the overall cost including loader allocations.
