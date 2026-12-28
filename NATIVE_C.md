# Writing native C programs for EFI64-DOS

To try C directly at the EFI64-DOS prompt on a writable disk, run `tcc demo.c -o demo.exe` followed by `demo.exe test`. The [TinyCC port](https://github.com/EFI64-DOS/tinycc) produces EDOS v1 executables with statically linked Newlib, libm, and EFI64-DOS startup and syscalls. The compiler embeds the headers and archives. Run `tcc -c unit.c -o unit.o`, `tcc -ar libunit.a unit.o`, then `tcc main.c libunit.a -o app.exe` to link a library. Place each archive after the code that needs it. The SDK CMake workflow also emits EDOS v1 by default.

Use `int main(void)` for interactive programs and `int main(int argc, char **argv)` for commands that accept arguments. Native programs can [poll keyboard events](#poll-key-presses-and-releases), print text, allocate memory, [measure time](#measure-elapsed-time), [work with FAT and EFS files](#read-and-write-fat-and-efs-files) and [draw on the framebuffer](#draw-on-the-framebuffer).

**Rebuild the kernel and native executables together for API version 4.** A version mismatch returns −99 at startup. See the [build instructions](README.md#build) if you have a previous Newlib checkout.

## Build an out-of-tree application

[Install the SDK](README.md#install-the-userland-sdk) once on the Apple Silicon build host. A separate C project needs CMake, a build tool, Homebrew LLVM, and the matching Newlib installation at `/usr/local/efi64dos-newlib/x86_64-elf`. It does not need a kernel checkout, JDK or firmware headers.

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

For curses, link `EFI64DOS::pdcurses` in place of `EFI64DOS::runtime`. It brings in the runtime automatically. Both targets supply Newlib and the native ABI flags. The SDK compiles its installed `syscalls.c` once per executable so `target_compile_definitions(GREET.EXE PRIVATE EFI64DOS_HEAP_SIZE=16777216)` selects a 16 MiB heap. Use that setting for both game ports. Keep the platform adapter and upstream source selection in each application's repository.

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

BusyBox hush passes the executable name in `argv[0]` and sets `argv[argc]` to `NULL`. For this command, `argc` is 3. Quotes group arguments and the shell supports expansion, pipes and redirection. Native commands use `execvp` with a semicolon-separated PATH and optional `.EXE` suffix. Run DOS programs with `dos program.com`.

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

Use `kbd_poll_event` from `newlib/include/efi64dos.h` when the program needs to keep drawing or updating while nobody is typing. It works in an ordinary `main` linked with `efi64dos_newlib`. You do not need to configure terminal flags.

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
printf("\x1b2J\x1b[H\x1b[1;36mReady\x1b[0m");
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

The console supports 16 colors. It defers wrapping at the right margin until the next printable character so drawing the bottom-right corner does not scroll the screen.

## Build a curses application

CMake fetches PDCursesMod at configuration time. Include `<curses.h>` and link the curses target as in [the curses example (`test/src/curses.c`).

```cmake
add_executable(CURSES.EXE test/src/curses.c)
target_link_libraries(CURSES.EXE PRIVATE EFI64DOS::pdcurses)
```

The `pdcurses` target exports the header directory and uses the same Newlib clock definitions as native applications. Its ANSI backend uses a fixed 16-color palette and an in-process clipboard. Mouse input and palette changes are unavailable.

## Measure elapsed time

Include `<time.h>` in a program linked with `efi64dos_newlib`. Use `CLOCK_MONOTONIC` for durations, frame timing and timeouts. It starts at kernel clock initialization, is shared by all native programs and never decreases. Two reads can return the same time.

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
- `CLOCK_REALTIME` and `gettimeofday` start at 2026-01-01 00:00:00 UTC plus uptime. A successful [ntp command](README.md#network-time) steps the shared wall clock to the sampled UTC time. This also affects Newlib `time(NULL)`. Use `CLOCK_MONOTONIC` for intervals across a clock adjustment.

## Read and write FAT and EFS files

Use `<stdio.h>` and normal Newlib streams. Relative names use the shell's current directory. For an explicit drive, use `"C:/DATA/NOTES.TXT"` or `"C:\\DATA\\NOTES.TXT"`. The parent directory must exist. Use 8.3 names for new FAT files. EFS supports names of up to 55 bytes. On a writable system disk, `fopen("C:/NOTES.TXT", "wb")` creates a file on EFS. The CD system volume is read-only. Kernel file sizes are limited to 32 bits, and open files must fit in available memory.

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
- `fflush(fp)` sends Newlib's buffered bytes to the kernel's file cache. **Check the return value of `fclose(fp)`** because write-back can fail. To commit while keeping a writable stream open, call `fflush(fp)` followed by `fsync(fileno(fp))` from `<unistd.h>` and check both results.
- The kernel caches FAT and EFS file contents per handle in kernel memory. Close a writer before reopening the same file. Avoid simultaneous writers. There are 29 shared file slots above the three console descriptors.
- Files must be on a volume mounted by the kernel. Booting via BIOS USB services does not by itself make that USB drive available to applications. Read-only CD volumes reject writes.
- The QEMU command above uses `snapshot=on`. Writes are visible within the VM until it shuts down. For persistent data, use a separate writable copy of the image without snapshot mode. Rebuilding `bootdisk` can replace the generated image.

## Draw on the framebuffer

Include `newlib/include/efi64dos.h` and link `efi64dos_newlib`. Coordinates are physical pixels measured from the top left. X increases to the right and Y increases downward. Colors use `0x00RRGGBB`. Drawing clips to the visible display and accounts for hardware row padding and RGB/BGR ordering.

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
signal masks and flags are unsupported. A caught signal can interrupt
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
Resume it from hush with `fg` or `bg`. Ctrl-D sends EOF to cooked
console reads. For direct key handling, include `<efi64dos.h>` and use
`edos_tty_raw(1)`, then restore with `edos_tty_raw(0)`. PDCurses `raw()`
and polling `kbd_poll_event` enable raw input. The shell has its own
line editor. Ctrl-Alt-F1 through Ctrl-Alt-F12 switch terminals.

Use `getpgrp`, `getpgid` and `setpgid` for process groups and `tcgetpgrp`
and `tcsetpgrp` for terminal ownership. `kill` targets a PID or a process
group within the same terminal. Background console reads normally cause
SIGTTIN. SIGSTOP and SIGKILL cannot be caught. Rebuild applications with
the updated runtime for these interfaces.

## Device files

Use `open`, `read`, `write`, `close` or Newlib streams with these paths.
They are character devices. Seeking fails with `ESPIPE`. The kernel
reserves `/dev` and `/mnt` as virtual directories on C:.

| Path | Behavior |
| --- | --- |
| `/dev/null` | Reads return EOF. Writes are discarded. |
| `/dev/zero` | Reads fill the buffer with zeroes. Writes are discarded. |
| `/dev/random`, `/dev/urandom` | Both read RDRAND output in chunks of up to 4096 bytes. Writes are discarded. |
| `/dev/tty` | Opens the calling process's terminal even with redirected standard input. |
| `/dev/tty1` through `/dev/tty12` | Write to a specific terminal without switching keyboard focus. Reading another session's input fails with `EIO`. |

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

The first boot of an unconfigured volume opens a root shell. On a writable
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
Exit the nested shell to return. Rebuild or update old media with all four
utilities before provisioning an account.

The account service reads the root-owned `C:/etc/passwd` file (0600).
Each line uses `username:salt:sha256:uid:gid:home:shell`. The digest is
lowercase hexadecimal SHA-256 over the ASCII salt followed by the password
bytes. New accounts use `/` and `/bin/sh.exe`. Home and shell paths must
be absolute Unix paths. The service keeps hashes out of unprivileged
processes and authorizes one group and user transition after authentication.
The utilities use non-echoing terminal input, call `setgid` before `setuid`,
and pass a fresh environment to `execve`.

Include `<unistd.h>` and `<sys/stat.h>`. Real and effective IDs are available
through `getuid`, `getgid`, `geteuid` and `getegid`. Fork and exec preserve
credentials. IDs range from 0 to 65534. File owners can call `chmod` and
root can call `chown`. Creation masks out group and other writes. Directory
traversal requires search permission. Root bypasses rwx checks while
immutable inodes remain protected. Non-root access to FAT is read-only.
The kernel restricts clock changes, reboot, network configuration,
installer disk operations and cross-user signals to root.

This is an experimental single-CPU system. The password format uses a
single salted SHA-256 digest. Use disposable credentials. Boot scripts,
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
  and the parent gets the child PID. The BusyBox shell has its own PID. PID 1 adopts
  orphans. Use `getpid()` and `getppid()` for current IDs.
- `execve(path, argv, envp)` replaces the image and retains the PID.
  A failed load returns −1 with the original image and descriptors intact.
  Pass null-terminated vectors with up to 512 entries each. Strings and
  pointer tables share a 64 KiB startup area. `execvp` inherits `environ`,
  searches semicolon-separated DOS `PATH` entries and tries an omitted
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
  The OS does not deliver SIGPIPE or support process groups.

## Runtime capabilities

| Area | Current behavior |
| --- | --- |
| Console | `puts`, `putchar`, `printf` and `fprintf(stderr, ...)` share the display by default. Console output skips embedded NULs. |
| Descriptors | By default 0 is keyboard input and 1 and 2 are text output. All three can be redirected. A nonempty keyboard `read` returns one byte at a time. Seeking on the console fails with `ESPIPE`. |
| Computation | Use ordinary C arithmetic, arrays, structs, string operations and memory buffers. The build links Newlib `libc` and `libm`. Individual library functions can still depend on missing platform services. |
| Heap | `malloc`, `calloc`, `realloc` and `free` share a default 1 MiB arena with Newlib, including its stream buffers. Check for `NULL` and leave room for allocator overhead. |
| Files | Newlib streams use the kernel file table. `stat`, `fstat` and `mkdir` are available. FAT ignores the permission mode passed to `mkdir`. `unlink`, `rmdir` and `rename` operate on mounted volumes. `link` reports `ENOSYS`. |
| Time | [Clock functions](#measure-elapsed-time) support elapsed time and delays. UTC is synthetic until a successful `ntp` query. `times` still reports `ENOSYS`. |
| Processes | [Fork, exec, wait and pipes](#processes-and-pipes) are available. [Terminal signals](#terminal-signals) are supported. Use `kill` to signal a process or group. |
| Other devices | The runtime offers no public mouse, USB, networking or threading API. |
| Nonlocal jumps | Avoid `setjmp` and `longjmp`. The installed x86-64 assembly uses a different calling convention from native EFI64-DOS programs. |

## Add an executable to the OS repository

Save a program in `test/src/greet.c`. Add these lines to `test/CMakeLists.txt`.

```cmake
add_executable(GREET.EXE src/greet.c)
target_link_libraries(GREET.EXE PRIVATE EFI64DOS::runtime)
```

Run `cmake --build cmake-build-debug --target GREET.EXE -j4`. Copy `cmake-build-debug/GREET.EXE` to a FAT or EFS volume visible to the guest while the VM is stopped. From that directory, run `greet.exe Ada Lin`. The default boot images package the bundled native applications on EFS. Adding a CMake target alone does not put it on that image.

To request a 4 MiB heap for this executable, set the definition on its CMake target and rebuild. Each program compiles its own copy of the syscall implementation.

```cmake
target_compile_definitions(GREET.EXE PRIVATE EFI64DOS_HEAP_SIZE=4194304)
```

The stack defaults to 256 KiB. Applications with large nested frames can request 64 KiB through 8 MiB. For example, Quake requests 1 MiB.

```cmake
target_link_options(GREET.EXE PRIVATE --stack 1048576)
```

## Startup and exit

Clang compiles C to x64 COFF objects. The SDK's `bin/edos-tcc` statically links the runtime and writes an EDOS v1 image with `EDOS_FLAG_OS_API` and `EDOS_FLAG_SPLIT`. The kernel dispatches by magic and the [EDOS loader](https://github.com/EFI64-DOS/kernel/blob/main/src/edos.c) relocates the payload, zeroes BSS and calls `_start` on a private stack using the Microsoft x64 calling convention. The `newlib/newlib.patch` initializes the OS interface (`newlib/include/os_api.h`) and calls your `main`. The CMake target supplies the entry point and compiler flags. No `AppMain`, Windows SDK or DOS interrupt calls are required.

Return 0 for success and a positive value for an error. Use `echo $?` to inspect the previous command’s exit status. Returning from `main` and calling `exit(status)` run registered `atexit` handlers and flush streams. Calling `_exit(status)` skips those steps. Both paths release the process heap and descriptors. The parent can collect the exit status.

EDOS and compatible PE32+ programs execute at CPL 3 with a private page table, stack, heap and argument copy. Newlib issues SYSCALL. An invalid user memory access terminates the process with SIGSEGV. Ring 3 processes are time-sliced. They share the filesystem and the console and framebuffer of their own terminal. Use trusted programs in a disposable VM.

Rebuild the kernel, TinyCC, SDK and apps together. The loader rejects older EDOS files without the page-aligned code boundary (status −2). The runtime supports one contiguous Newlib heap of up to 32 MiB including alignment overhead. See the [kernel notes](https://github.com/EFI64-DOS/kernel#native-process-isolation) for the calling convention and current limits.
