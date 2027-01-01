# SPDX-License-Identifier: MIT
native_options(curses CURSES)
native_options(explorer EXPLORER)
native_options(fusehello FUSEHELLO)
native_options(fusell FUSELL)
native_options(fuseumount FUSEUMOUNT)
native_options(gui GUI)
native_options(hello HELLO)
native_options(make MAKE)
native_options(mconf MCONF)
native_options(nasm NASM)
native_options(notes NOTES)
native_options(ntfs-3g NTFS_3G)
native_options(passwd PASSWD)
native_options(prefs PREFS)
native_options(sketch SKETCH)
native_options(su SU)
native_options(sudo SUDO)
native_options(taskmgr TASKMGR)
file(GLOB_RECURSE libc_src /src/gen/musl-libc/edos/src/*.c)
list(FILTER libc_src EXCLUDE REGEX "/(qsort|fma|asctime_r|malloc)[.]c$")
file(GLOB_RECURSE menu_src /src/os/system/tools/kconfig/mconf/*.c)
file(GLOB vterm_src /src/os/libvterm/upstream/src/*.c)
file(GLOB ntfs_src /src/os/ntfs-3g/upstream/libntfs-3g/*.c)

list(FILTER ntfs_src EXCLUDE REGEX "/(unix|win32)_io[.]c$")

compile_units(units_curses tcc
    FLAGS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/gen/ncurses/generated/target -U_WIN32 -U_WIN64 ${native_CURSES}
    DEPENDS port_headers ${ncurses_outputs}
    SOURCES
        os/test/src/curses.c)

compile_units(units_curses_sys gcc
    FLAGS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/gen/ncurses/generated/target -U_WIN32 -U_WIN64
    DEPENDS port_headers ${ncurses_outputs}
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_ncurses tcc
    FLAGS -DBUILDING_NCURSES -DHAVE_CONFIG_H -DNCURSES_STATIC -DNDEBUG -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Dcfgetospeed=edos_nc_speed -Dtcflush=edos_nc_flush -Dtcgetattr=edos_nc_get -Dtcsetattr=edos_nc_set -I/src/gen/ncurses/generated/target -I/src/os/drivers/include -I/src/gen/ncurses/generated/ncurses -I/src/os/ncurses/upstream/ncurses -I/src/gen/ncurses/generated/include -I/src/os/ncurses/upstream/include -U_WIN32 -U_WIN64
    DEPENDS port_headers ${ncurses_outputs}
    SOURCES
        gen/ncurses/generated/lib_color.c gen/ncurses/generated/ncurses/codes.c
        gen/ncurses/generated/ncurses/comp_captab.c gen/ncurses/generated/ncurses/comp_userdefs.c
        gen/ncurses/generated/ncurses/expanded.c gen/ncurses/generated/ncurses/lib_gen.c
        gen/ncurses/generated/ncurses/lib_keyname.c gen/ncurses/generated/ncurses/names.c
        gen/ncurses/generated/ncurses/unctrl.c os/ncurses/src/console.c
        os/ncurses/upstream/ncurses/base/define_key.c os/ncurses/upstream/ncurses/base/key_defined.c
        os/ncurses/upstream/ncurses/base/keybound.c os/ncurses/upstream/ncurses/base/keyok.c
        os/ncurses/upstream/ncurses/base/legacy_coding.c os/ncurses/upstream/ncurses/base/lib_addch.c
        os/ncurses/upstream/ncurses/base/lib_addstr.c os/ncurses/upstream/ncurses/base/lib_beep.c
        os/ncurses/upstream/ncurses/base/lib_bkgd.c os/ncurses/upstream/ncurses/base/lib_box.c
        os/ncurses/upstream/ncurses/base/lib_chgat.c os/ncurses/upstream/ncurses/base/lib_clear.c
        os/ncurses/upstream/ncurses/base/lib_clearok.c os/ncurses/upstream/ncurses/base/lib_clrbot.c
        os/ncurses/upstream/ncurses/base/lib_clreol.c os/ncurses/upstream/ncurses/base/lib_colorset.c
        os/ncurses/upstream/ncurses/base/lib_delch.c os/ncurses/upstream/ncurses/base/lib_delwin.c
        os/ncurses/upstream/ncurses/base/lib_dft_fgbg.c os/ncurses/upstream/ncurses/base/lib_echo.c
        os/ncurses/upstream/ncurses/base/lib_endwin.c os/ncurses/upstream/ncurses/base/lib_erase.c
        os/ncurses/upstream/ncurses/base/lib_flash.c os/ncurses/upstream/ncurses/base/lib_freeall.c
        os/ncurses/upstream/ncurses/base/lib_getch.c os/ncurses/upstream/ncurses/base/lib_getstr.c
        os/ncurses/upstream/ncurses/base/lib_hline.c os/ncurses/upstream/ncurses/base/lib_immedok.c
        os/ncurses/upstream/ncurses/base/lib_inchstr.c os/ncurses/upstream/ncurses/base/lib_initscr.c
        os/ncurses/upstream/ncurses/base/lib_insch.c os/ncurses/upstream/ncurses/base/lib_insdel.c
        os/ncurses/upstream/ncurses/base/lib_insnstr.c os/ncurses/upstream/ncurses/base/lib_instr.c
        os/ncurses/upstream/ncurses/base/lib_isendwin.c
        os/ncurses/upstream/ncurses/base/lib_leaveok.c os/ncurses/upstream/ncurses/base/lib_mouse.c
        os/ncurses/upstream/ncurses/base/lib_move.c os/ncurses/upstream/ncurses/base/lib_mvwin.c
        os/ncurses/upstream/ncurses/base/lib_newterm.c os/ncurses/upstream/ncurses/base/lib_newwin.c
        os/ncurses/upstream/ncurses/base/lib_nl.c os/ncurses/upstream/ncurses/base/lib_overlay.c
        os/ncurses/upstream/ncurses/base/lib_pad.c os/ncurses/upstream/ncurses/base/lib_printw.c
        os/ncurses/upstream/ncurses/base/lib_redrawln.c
        os/ncurses/upstream/ncurses/base/lib_refresh.c os/ncurses/upstream/ncurses/base/lib_restart.c
        os/ncurses/upstream/ncurses/base/lib_scanw.c os/ncurses/upstream/ncurses/base/lib_scroll.c
        os/ncurses/upstream/ncurses/base/lib_scrollok.c os/ncurses/upstream/ncurses/base/lib_scrreg.c
        os/ncurses/upstream/ncurses/base/lib_set_term.c os/ncurses/upstream/ncurses/base/lib_slk.c
        os/ncurses/upstream/ncurses/base/lib_slkatr_set.c
        os/ncurses/upstream/ncurses/base/lib_slkatrof.c
        os/ncurses/upstream/ncurses/base/lib_slkatron.c
        os/ncurses/upstream/ncurses/base/lib_slkatrset.c
        os/ncurses/upstream/ncurses/base/lib_slkattr.c
        os/ncurses/upstream/ncurses/base/lib_slkclear.c
        os/ncurses/upstream/ncurses/base/lib_slkcolor.c
        os/ncurses/upstream/ncurses/base/lib_slkinit.c os/ncurses/upstream/ncurses/base/lib_slklab.c
        os/ncurses/upstream/ncurses/base/lib_slkrefr.c os/ncurses/upstream/ncurses/base/lib_slkset.c
        os/ncurses/upstream/ncurses/base/lib_slktouch.c os/ncurses/upstream/ncurses/base/lib_touch.c
        os/ncurses/upstream/ncurses/base/lib_ungetch.c os/ncurses/upstream/ncurses/base/lib_vline.c
        os/ncurses/upstream/ncurses/base/lib_wattroff.c
        os/ncurses/upstream/ncurses/base/lib_wattron.c os/ncurses/upstream/ncurses/base/lib_winch.c
        os/ncurses/upstream/ncurses/base/lib_window.c os/ncurses/upstream/ncurses/base/nc_panel.c
        os/ncurses/upstream/ncurses/base/new_pair.c os/ncurses/upstream/ncurses/base/resizeterm.c
        os/ncurses/upstream/ncurses/base/safe_sprintf.c os/ncurses/upstream/ncurses/base/tries.c
        os/ncurses/upstream/ncurses/base/use_window.c os/ncurses/upstream/ncurses/base/version.c
        os/ncurses/upstream/ncurses/base/vsscanf.c os/ncurses/upstream/ncurses/base/wresize.c
        os/ncurses/upstream/ncurses/trace/lib_trace.c os/ncurses/upstream/ncurses/trace/varargs.c
        os/ncurses/upstream/ncurses/trace/visbuf.c os/ncurses/upstream/ncurses/tty/cookie_updates.c
        os/ncurses/upstream/ncurses/tty/hardscroll.c os/ncurses/upstream/ncurses/tty/hashmap.c
        os/ncurses/upstream/ncurses/tty/lib_mvcur.c os/ncurses/upstream/ncurses/tty/lib_tstp.c
        os/ncurses/upstream/ncurses/tty/lib_vidattr.c os/ncurses/upstream/ncurses/tty/tty_update.c
        os/ncurses/upstream/ncurses/base/lib_screen.c os/ncurses/upstream/ncurses/tinfo/lib_print.c
        os/ncurses/upstream/ncurses/tinfo/use_screen.c os/ncurses/upstream/ncurses/tinfo/access.c
        os/ncurses/upstream/ncurses/tinfo/add_tries.c os/ncurses/upstream/ncurses/tinfo/alloc_ttype.c
        os/ncurses/upstream/ncurses/tinfo/comp_error.c os/ncurses/upstream/ncurses/tinfo/comp_hash.c
        os/ncurses/upstream/ncurses/tinfo/cookie_caps.c
        os/ncurses/upstream/ncurses/tinfo/db_iterator.c os/ncurses/upstream/ncurses/tinfo/doalloc.c
        os/ncurses/upstream/ncurses/tinfo/entries.c os/ncurses/upstream/ncurses/tinfo/free_ttype.c
        os/ncurses/upstream/ncurses/tinfo/getenv_num.c
        os/ncurses/upstream/ncurses/tinfo/home_terminfo.c
        os/ncurses/upstream/ncurses/tinfo/init_keytry.c os/ncurses/upstream/ncurses/tinfo/lib_acs.c
        os/ncurses/upstream/ncurses/tinfo/lib_baudrate.c
        os/ncurses/upstream/ncurses/tinfo/lib_cur_term.c os/ncurses/upstream/ncurses/tinfo/lib_data.c
        os/ncurses/upstream/ncurses/tinfo/lib_has_cap.c
        os/ncurses/upstream/ncurses/tinfo/lib_kernel.c
        os/ncurses/upstream/ncurses/tinfo/lib_longname.c
        os/ncurses/upstream/ncurses/tinfo/lib_napms.c os/ncurses/upstream/ncurses/tinfo/lib_options.c
        os/ncurses/upstream/ncurses/tinfo/lib_raw.c os/ncurses/upstream/ncurses/tinfo/lib_setup.c
        os/ncurses/upstream/ncurses/tinfo/lib_termcap.c
        os/ncurses/upstream/ncurses/tinfo/lib_termname.c
        os/ncurses/upstream/ncurses/tinfo/lib_tgoto.c os/ncurses/upstream/ncurses/tinfo/lib_ti.c
        os/ncurses/upstream/ncurses/tinfo/lib_tparm.c os/ncurses/upstream/ncurses/tinfo/lib_tputs.c
        os/ncurses/upstream/ncurses/tinfo/lib_ttyflags.c
        os/ncurses/upstream/ncurses/tinfo/name_match.c os/ncurses/upstream/ncurses/tinfo/obsolete.c
        os/ncurses/upstream/ncurses/tinfo/read_entry.c
        os/ncurses/upstream/ncurses/tinfo/read_termcap.c os/ncurses/upstream/ncurses/tinfo/strings.c
        os/ncurses/upstream/ncurses/tinfo/trim_sgr0.c os/ncurses/upstream/ncurses/tinfo/hashed_db.c)

compile_units(units_musl tcc PORT
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/musl-libc/internal -I/src/gen/musl-libc/edos/internal -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        ${libc_src} os/musl-libc/runtime/cpu.c os/musl-libc/runtime/display.c
        os/musl-libc/runtime/fcntl.c os/musl-libc/runtime/framebuffer.c os/musl-libc/runtime/https.c
        os/musl-libc/runtime/native.c os/musl-libc/runtime/paths.c os/musl-libc/runtime/pty.c
        os/musl-libc/runtime/sigaction.c os/musl-libc/runtime/uname.c os/musl-libc/runtime/xattr.c
        os/musl-libc/upstream/src/termios/cfmakeraw.c os/musl-libc/upstream/src/termios/tcgetattr.c
        os/musl-libc/upstream/src/termios/tcsetattr.c)

compile_units(units_musl_native gcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/musl-libc/internal -I/src/gen/musl-libc/edos/internal -U_WIN32 -U_WIN64 -include port.h
    DEPENDS port_headers
    SOURCES
        gen/musl-libc/edos/src/stdlib/qsort.c gen/musl-libc/edos/src/math/fma.c
        gen/musl-libc/edos/src/time/asctime_r.c gen/musl-libc/edos/src/malloc/oldmalloc/malloc.c
        os/musl-libc/runtime/pthread.c os/musl-libc/runtime/sync.c os/musl-libc/runtime/compat.c)

compile_units(units_startup gcc
    FLAGS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/musl-libc/internal -I/src/gen/musl-libc/edos/internal -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        gen/musl-libc/edos/fenv.S os/musl-libc/runtime/crt0.S)

compile_units(units_explorer tcc
    FLAGS -DCLIENT_KIND=FILES -DCLIENT_PROC=Files -DFILE_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -I/src/os/libvterm/upstream/include -U_WIN32 -U_WIN64 ${native_EXPLORER}
    DEPENDS port_headers ${cursors_outputs}
    SOURCES
        os/gui/src/client.c os/gui/src/desktop.c os/gui/src/display.c os/gui/src/explorer.c
        os/gui/src/icons.c os/gui/src/profile.c os/gui/src/region.c os/gui/src/terminal.c)

compile_units(units_explorer_sys gcc
    FLAGS -DCLIENT_KIND=FILES -DCLIENT_PROC=Files -DFILE_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -I/src/os/libvterm/upstream/include -U_WIN32 -U_WIN64
    DEPENDS port_headers ${cursors_outputs}
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_vterm tcc
    FLAGS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/libvterm/upstream/include -I/src/os/libvterm/upstream/src -U_MSC_VER -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        ${vterm_src})

compile_units(units_fusehello tcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -U_WIN32 -U_WIN64 ${native_FUSEHELLO}
    DEPENDS port_headers
    SOURCES
        os/libfuse/upstream/example/hello.c)

compile_units(units_fuse_sys gcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_fuse tcc
    FLAGS -DFUSE_USE_VERSION=319 -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Derr=edos_err -Derrx=edos_errx -Dpread=edos_pread -Dpwrite=edos_pwrite -Dsem_destroy=edos_sem_destroy -Dsem_init=edos_sem_init -Dsem_post=edos_sem_post -Dsem_wait=edos_sem_wait -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -I/src/gen/libfuse/port -U_MSC_VER -U_WIN32 -U_WIN64 ${native_FUSE}
    DEPENDS port_headers
    SOURCES
        gen/libfuse/port/fuse.c gen/libfuse/port/fuse_daemonize.c gen/libfuse/port/fuse_log.c
        gen/libfuse/port/fuse_loop.c gen/libfuse/port/fuse_opt.c gen/libfuse/port/fuse_service_stub.c
        gen/libfuse/port/fuse_signals.c gen/libfuse/port/helper.c gen/libfuse/port/modules/subdir.c
        gen/libfuse/port/util.c os/libfuse/src/mount.c)

compile_units(units_fuse_native gcc
    FLAGS -DFUSE_USE_VERSION=319 -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Derr=edos_err -Derrx=edos_errx -Dpread=edos_pread -Dpwrite=edos_pwrite -Dsem_destroy=edos_sem_destroy -Dsem_init=edos_sem_init -Dsem_post=edos_sem_post -Dsem_wait=edos_sem_wait -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -I/src/gen/libfuse/port -U_MSC_VER -U_WIN32 -U_WIN64 ${native_FUSE}
    DEPENDS port_headers
    SOURCES
        gen/libfuse/port/fuse_loop_mt.c gen/libfuse/port/fuse_lowlevel.c gen/libfuse/port/buffer.c
        gen/libfuse/port/cuse_lowlevel.c gen/libfuse/port/compat.c os/libfuse/src/posix.c)

compile_units(units_fusell tcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -U_WIN32 -U_WIN64 ${native_FUSELL}
    DEPENDS port_headers
    SOURCES
        os/libfuse/upstream/example/hello_ll.c)

compile_units(units_fuseumount tcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -U_WIN32 -U_WIN64 ${native_FUSEUMOUNT}
    DEPENDS port_headers
    SOURCES
        os/libfuse/src/unmount.c)

compile_units(units_fuseumount_sys gcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_gui tcc
    FLAGS -DEFI64DOS_HEAP_SIZE=131072 -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64 ${native_GUI}
    DEPENDS port_headers ${cursors_outputs}
    SOURCES
        os/gui/src/display.c os/gui/src/server.c)

compile_units(units_gui_sys gcc
    FLAGS -DEFI64DOS_HEAP_SIZE=131072 -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_hello tcc
    FLAGS -D__EDOS__=1 -D__EFI64DOS__=1 -U_WIN32 -U_WIN64 ${native_HELLO}
    DEPENDS port_headers
    SOURCES
        os/test/src/hello.c)

compile_units(units_hello_sys gcc
    FLAGS -D__EDOS__=1 -D__EFI64DOS__=1 -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_make_core gcc
    FLAGS -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gnu/make -I/src/os/gnu/make/upstream/src -U_MSC_VER -I/src/os/gnu/gnulib/upstream/lib -U_WIN32 -U_WIN64 ${native_MAKE}
    DEPENDS port_headers
    SOURCES
        os/gnu/make/upstream/src/ar.c os/gnu/make/upstream/src/arscan.c
        os/gnu/make/upstream/src/commands.c os/gnu/make/upstream/src/default.c
        os/gnu/make/upstream/src/expand.c os/gnu/make/upstream/src/file.c
        os/gnu/make/upstream/src/function.c os/gnu/make/upstream/src/guile.c
        os/gnu/make/upstream/src/hash.c os/gnu/make/upstream/src/implicit.c
        os/gnu/make/upstream/src/job.c os/gnu/make/upstream/src/load.c
        os/gnu/make/upstream/src/loadapi.c os/gnu/make/upstream/src/output.c
        os/gnu/make/upstream/src/read.c os/gnu/make/upstream/src/remake.c
        os/gnu/make/upstream/src/remote-stub.c os/gnu/make/upstream/src/rule.c
        os/gnu/make/upstream/src/shuffle.c os/gnu/make/upstream/src/signame.c
        os/gnu/make/upstream/src/strcache.c os/gnu/make/upstream/src/variable.c
        os/gnu/make/upstream/src/version.c os/gnu/make/upstream/src/vpath.c
        os/gnu/make/upstream/src/warning.c gen/gnu/make/dir.c gen/gnu/make/fnmatch.c
        os/gnu/gnulib/src/posix.c os/gnu/gnulib/src/passwd.c os/gnu/make/port.c gen/gnu/make/misc.c
        gen/gnu/make/posixos.c)

compile_units(units_make_main gcc
    FLAGS -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gnu/make -I/src/os/gnu/make/upstream/src -U_MSC_VER -I/src/os/gnu/gnulib/upstream/lib -U_WIN32 -U_WIN64 -std=gnu11 -Dbsd_signal=signal ${native_MAKE}
    DEPENDS port_headers
    SOURCES
        os/gnu/make/upstream/src/main.c)

compile_units(units_make_glob gcc
    FLAGS -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -D__strchrnul=strchrnul -I/src/os/gnu/make -I/src/os/gnu/make/upstream/src -U_MSC_VER -I/src/os/gnu/gnulib/upstream/lib -U_WIN32 -U_WIN64 ${native_MAKE}
    DEPENDS port_headers
    SOURCES
        os/musl-libc/upstream/src/regex/glob.c)

compile_units(units_make_sys gcc
    FLAGS -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gnu/make -I/src/os/gnu/make/upstream/src -U_MSC_VER -I/src/os/gnu/gnulib/upstream/lib -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_mconf tcc
    FLAGS -DKEY_RESIZE=0632 -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/system/tools/kconfig/mconf -I/src/gen/tools/kconfig/mconf -I/src/gen/ncurses/generated/target -U_MSC_VER -U_WIN32 -U_WIN64 ${native_MCONF}
    DEPENDS port_headers ${parser_outputs} ${ncurses_outputs}
    SOURCES
        ${menu_src} os/gnu/gnulib/src/pipes.c gen/tools/kconfig/mconf/lexer.lex.c
        gen/tools/kconfig/mconf/parser.tab.c)

compile_units(units_mconf_sys gcc
    FLAGS -DKEY_RESIZE=0632 -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/system/tools/kconfig/mconf -I/src/gen/tools/kconfig/mconf -I/src/gen/ncurses/generated/target -U_MSC_VER -U_WIN32 -U_WIN64
    DEPENDS port_headers ${parser_outputs} ${ncurses_outputs}
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_nasm tcc
    FLAGS -DHAVE_CONFIG_H=1 -DHAVE_STDNORETURN_H=1 -DPATHSTYLE=PATH_MSDOS -D_GNU_SOURCE -D__EDOS__=1 -D__EFI64DOS__ -D__EFI64DOS__=1 -I/src/gen/nasm/src -I/src/gen/nasm/src/include -I/src/gen/nasm/src/x86 -I/src/gen/nasm/src/asm -I/src/gen/nasm/src/disasm -I/src/gen/nasm/src/output -I/src/os/zlib/upstream -U_WIN32 -U_WIN64 ${native_NASM}
    DEPENDS port_headers ${nasm_outputs}
    SOURCES
        gen/nasm/src/asm/assemble.c gen/nasm/src/asm/directbl.c gen/nasm/src/asm/directiv.c
        gen/nasm/src/asm/error.c gen/nasm/src/asm/eval.c gen/nasm/src/asm/exprdump.c
        gen/nasm/src/asm/exprlib.c gen/nasm/src/asm/floats.c gen/nasm/src/asm/getbool.c
        gen/nasm/src/asm/labels.c gen/nasm/src/asm/listing.c gen/nasm/src/asm/nasm.c
        gen/nasm/src/asm/parser.c gen/nasm/src/asm/pptok.c gen/nasm/src/asm/pragma.c
        gen/nasm/src/asm/preproc.c gen/nasm/src/asm/quote.c gen/nasm/src/asm/rdstrnum.c
        gen/nasm/src/asm/segalloc.c gen/nasm/src/asm/srcfile.c gen/nasm/src/asm/stdscan.c
        gen/nasm/src/asm/strfunc.c gen/nasm/src/asm/tokhash.c gen/nasm/src/asm/uncompress.c
        gen/nasm/src/asm/warnings.c gen/nasm/src/common/common.c gen/nasm/src/common/errstubs.c
        gen/nasm/src/common/files.c gen/nasm/src/macros/macros.c gen/nasm/src/nasmlib/alloc.c
        gen/nasm/src/nasmlib/asprintf.c gen/nasm/src/nasmlib/badenum.c gen/nasm/src/nasmlib/bsi.c
        gen/nasm/src/nasmlib/crc32b.c gen/nasm/src/nasmlib/crc64.c gen/nasm/src/nasmlib/file.c
        gen/nasm/src/nasmlib/fileio.c gen/nasm/src/nasmlib/hashtbl.c gen/nasm/src/nasmlib/ilog2.c
        gen/nasm/src/nasmlib/md5c.c gen/nasm/src/nasmlib/mmap.c gen/nasm/src/nasmlib/nctype.c
        gen/nasm/src/nasmlib/numstr.c gen/nasm/src/nasmlib/path.c gen/nasm/src/nasmlib/perfhash.c
        gen/nasm/src/nasmlib/raa.c gen/nasm/src/nasmlib/rbtree.c gen/nasm/src/nasmlib/readnum.c
        gen/nasm/src/nasmlib/realpath.c gen/nasm/src/nasmlib/rlimit.c gen/nasm/src/nasmlib/saa.c
        gen/nasm/src/nasmlib/string.c gen/nasm/src/nasmlib/strlist.c gen/nasm/src/nasmlib/ver.c
        gen/nasm/src/nasmlib/zerobuf.c gen/nasm/src/output/codeview.c gen/nasm/src/output/nulldbg.c
        gen/nasm/src/output/nullout.c gen/nasm/src/output/outaout.c gen/nasm/src/output/outas86.c
        gen/nasm/src/output/outbin.c gen/nasm/src/output/outcoff.c gen/nasm/src/output/outdbg.c
        gen/nasm/src/output/outelf.c gen/nasm/src/output/outform.c gen/nasm/src/output/outieee.c
        gen/nasm/src/output/outlib.c gen/nasm/src/output/outmacho.c gen/nasm/src/output/outobj.c
        gen/nasm/src/stdlib/snprintf.c gen/nasm/src/stdlib/strnlen.c gen/nasm/src/stdlib/vsnprintf.c
        gen/nasm/src/x86/iflag.c gen/nasm/src/x86/insnsa.c gen/nasm/src/x86/insnsb.c
        gen/nasm/src/x86/insnsn.c gen/nasm/src/x86/regflags.c gen/nasm/src/x86/regs.c
        gen/nasm/src/x86/regvals.c gen/nasm/src/stdlib/strlcpy.c)

compile_units(units_nasm_sys gcc
    FLAGS -DHAVE_CONFIG_H=1 -DHAVE_STDNORETURN_H=1 -DPATHSTYLE=PATH_MSDOS -D_GNU_SOURCE -D__EDOS__=1 -D__EFI64DOS__ -D__EFI64DOS__=1 -I/src/gen/nasm/src -I/src/gen/nasm/src/include -I/src/gen/nasm/src/x86 -I/src/gen/nasm/src/asm -I/src/gen/nasm/src/disasm -I/src/gen/nasm/src/output -I/src/os/zlib/upstream -U_WIN32 -U_WIN64
    DEPENDS port_headers ${nasm_outputs}
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_z_members tcc
    FLAGS -DHAVE_UNISTD_H -D_MBCS -U_MSC_VER -U_WIN32 -U_WIN64 ${native_ZLIB}
    DEPENDS port_headers ${zlib_outputs}
    SOURCES
        os/zlib/upstream/adler32.c os/zlib/upstream/compress.c os/zlib/upstream/crc32.c
        os/zlib/upstream/deflate.c os/zlib/upstream/gzclose.c os/zlib/upstream/gzlib.c
        os/zlib/upstream/gzread.c os/zlib/upstream/gzwrite.c os/zlib/upstream/infback.c
        os/zlib/upstream/inffast.c os/zlib/upstream/inflate.c os/zlib/upstream/inftrees.c
        os/zlib/upstream/trees.c os/zlib/upstream/uncompr.c os/zlib/upstream/zutil.c)

compile_units(units_notes tcc
    FLAGS -DCLIENT_KIND=NOTES -DCLIENT_PROC=Notes -DNOTE_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64 ${native_NOTES}
    DEPENDS port_headers
    SOURCES
        os/gui/src/client.c os/gui/src/clients.c os/gui/src/display.c os/gui/src/icons.c
        os/gui/src/profile.c os/gui/src/region.c)

compile_units(units_notes_sys gcc
    FLAGS -DCLIENT_KIND=NOTES -DCLIENT_PROC=Notes -DNOTE_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_ntfs gcc
    FLAGS -DFUSE_USE_VERSION=30 -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Dpread=edos_pread -Dpwrite=edos_pwrite -I/src/os/ntfs-3g -I/src/os/ntfs-3g/upstream/src -I/src/os/ntfs-3g/upstream/include -I/src/os/ntfs-3g/upstream/include/ntfs-3g -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -U_MSC_VER -U_WIN32 -U_WIN64 -U__MINGW32__ -U__MINGW64__ ${native_NTFS_3G}
    DEPENDS port_headers
    SOURCES
        ${ntfs_src} os/ntfs-3g/device.c gen/ntfs-3g/io.c gen/ntfs-3g/common.c)

compile_units(units_daemon gcc
    FLAGS -DFUSE_USE_VERSION=30 -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Dpread=edos_pread -Dpwrite=edos_pwrite -Dmain=ntfs_main -I/src/os/ntfs-3g -I/src/os/ntfs-3g/upstream/src -I/src/os/ntfs-3g/upstream/include -I/src/os/ntfs-3g/upstream/include/ntfs-3g -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -U_MSC_VER -U_WIN32 -U_WIN64 -U__MINGW32__ -U__MINGW64__ ${native_NTFS_3G}
    DEPENDS port_headers
    SOURCES
        gen/ntfs-3g/daemon.c)

compile_units(units_ntfs_main gcc
    FLAGS -DFUSE_USE_VERSION=30 -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Dpread=edos_pread -Dpwrite=edos_pwrite -I/src/os/ntfs-3g -I/src/os/ntfs-3g/upstream/src -I/src/os/ntfs-3g/upstream/include -I/src/os/ntfs-3g/upstream/include/ntfs-3g -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -U_MSC_VER -U_WIN32 -U_WIN64 ${native_NTFS_3G}
    DEPENDS port_headers
    SOURCES
        os/ntfs-3g/main.c)

compile_units(units_ntfs_sys gcc
    FLAGS -DFUSE_USE_VERSION=30 -DHAVE_CONFIG_H -D_GNU_SOURCE -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Dpread=edos_pread -Dpwrite=edos_pwrite -I/src/os/ntfs-3g -I/src/os/ntfs-3g/upstream/src -I/src/os/ntfs-3g/upstream/include -I/src/os/ntfs-3g/upstream/include/ntfs-3g -I/src/os/libfuse/upstream/include -I/src/os/libfuse/src -U_MSC_VER -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_passwd tcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/shadow/include -U_WIN32 -U_WIN64 ${native_PASSWD}
    DEPENDS port_headers
    SOURCES
        os/system/utils/passwd.c gen/shadow/port/lib/pam_pass.c)

compile_units(units_account_sys gcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/shadow/include -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_pam tcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/shadow/include -I/src/os/system/utils -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/shadow/src/pam.c)

compile_units(units_prefs tcc
    FLAGS -DCLIENT_KIND=PREFERENCES -DCLIENT_PROC=Preferences -DEFI64DOS_HEAP_SIZE=131072 -DPREF_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64 ${native_PREFS}
    DEPENDS port_headers
    SOURCES
        os/gui/src/client.c os/gui/src/display.c os/gui/src/icons.c os/gui/src/preferences.c
        os/gui/src/profile.c os/gui/src/region.c)

compile_units(units_prefs_sys gcc
    FLAGS -DCLIENT_KIND=PREFERENCES -DCLIENT_PROC=Preferences -DEFI64DOS_HEAP_SIZE=131072 -DPREF_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_sketch tcc
    FLAGS -D__EDOS__=1 -D__EFI64DOS__=1 -U_WIN32 -U_WIN64 ${native_SKETCH}
    DEPENDS port_headers
    SOURCES
        os/test/src/sketch.c)

compile_units(units_su tcc
    FLAGS -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/shadow/include -U_WIN32 -U_WIN64 ${native_SU}
    DEPENDS port_headers
    SOURCES
        os/system/utils/su.c)

compile_units(units_sudo tcc
    FLAGS -DNDEBUG -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/sudo/include -I/src/os/system/utils -I/src/gen/sudo/port -I/src/os/shadow/include -U_WIN32 -U_WIN64 ${native_SUDO}
    DEPENDS port_headers
    SOURCES
        gen/sudo/port/basename.c gen/sudo/port/exec_common.c gen/sudo/port/find_path.c
        gen/sudo/port/goodpath.c gen/sudo/port/rationalize.c gen/sudo/port/strsplit.c
        os/sudo/src/main.c)

compile_units(units_sudo_sys gcc
    FLAGS -DNDEBUG -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/sudo/include -I/src/os/system/utils -I/src/gen/sudo/port -I/src/os/shadow/include -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_taskmgr tcc
    FLAGS -DCLIENT_KIND=MONITOR -DCLIENT_PROC=TaskManager -DEFI64DOS_HEAP_SIZE=131072 -DTASK_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64 ${native_TASKMGR}
    DEPENDS port_headers
    SOURCES
        os/gui/src/client.c os/gui/src/display.c os/gui/src/icons.c os/gui/src/manager.c
        os/gui/src/profile.c os/gui/src/region.c)

compile_units(units_taskmgr_sys gcc
    FLAGS -DCLIENT_KIND=MONITOR -DCLIENT_PROC=TaskManager -DEFI64DOS_HEAP_SIZE=131072 -DTASK_CLIENT -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gui/include -I/src/gen/gui -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_gnulib tcc SINGLE
    FLAGS -DEDOS_ENTRY_ONLY -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -I/src/os/gnu/gnulib/include -I/src/os/gnu/gnulib/upstream/lib -U_MSC_VER -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/gnu/gnulib/src/passwd.c os/gnu/gnulib/upstream/lib/safe-read.c
        os/gnu/gnulib/upstream/lib/safe-write.c os/gnu/gnulib/upstream/lib/full-write.c
        os/gnu/gnulib/upstream/lib/full-read.c os/gnu/gnulib/upstream/lib/basename-lgpl.c
        os/gnu/gnulib/upstream/lib/dirname-lgpl.c os/gnu/gnulib/upstream/lib/stripslash.c
        gen/gnu/gnulib/basename.c gen/gnu/gnulib/modechange.c)

compile_units(units_commands_sys gcc
    FLAGS -DEDOS_RUNTIME_LIBRARY -D_MBCS -D__EDOS__=1 -D__EFI64DOS__=1 -Dcommands_runtime_EXPORTS -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/syscalls.c)

compile_units(units_commands_crt gcc
    FLAGS -DEDOS_RUNTIME_LIBRARY -D__EDOS__=1 -D__EFI64DOS__=1 -Dcommands_runtime_EXPORTS -U_WIN32 -U_WIN64
    DEPENDS port_headers
    SOURCES
        os/musl-libc/runtime/crt0.S)

guest_archive(libncurses.a ${units_ncurses})
guest_archive(libefi64dos_musl.a ${units_musl})
guest_archive(libvterm.a ${units_vterm})
guest_archive(libfuse3.a ${units_fuse})
guest_archive(libz.a ${units_z_members})
guest_archive(libpam.a ${units_pam})
guest_archive(libgnu_port.a ${units_gnulib})
# The library supplies its own entry point. Only link fenv.S from startup.
list(GET units_startup 0 fenv_object)
add_custom_command(OUTPUT libcommands1.dynll
    COMMAND /bin/tcc.exe -shared -nostdlib -u __errno_location -u __fpurge -u _exit -u _fltused -u abort -u atexit -u
        atoi -u chdir -u chmod -u clearerr -u clock_gettime -u close -u environ -u exit -u fclose -u
        fcntl -u ferror -u fflush -u fgets -u fnmatch -u fopen -u fprintf -u fputc -u fputs -u free
        -u fscanf -u fstat -u fwrite -u getchar -u getcwd -u getenv -u geteuid -u getopt -u
        getopt_long -u getpid -u isatty -u isxdigit -u localtime -u lseek -u lstat -u malloc -u
        memcmp -u memchr -u memcpy -u memmove -u memrchr -u memset -u mkdir -u nanosleep -u open -u
        optarg -u optind -u perror -u printf -u putchar -u puts -u qsort -u read -u realloc -u rename
        -u rmdir -u setlocale -u snprintf -u sprintf -u stat -u stderr -u stdout -u stpcpy -u
        strcasecmp -u strchr -u strcmp -u strcpy -u strcspn -u strdup -u strerror -u strftime -u
        strlen -u strncasecmp -u strncmp -u strrchr -u strsep -u strspn -u strstr -u strtod -u strtol
        -u strtoul -u strtoull -u time -u toupper -u ttyname -u uname -u unlink -u vfprintf -u write
        -u ioctl -u isalnum -u iscntrl -u isprint -u localeconv -u mbrtoc32 -u sigaction -u
        sigprocmask -u wcwidth -u gethostname -u sethostname -u sysconf -u sched_getaffinity -u
        strtoumax -u isspace ${units_commands_sys} ${units_commands_crt} ${units_musl_native}
        ${fenv_object} libefi64dos_musl.a -o libcommands1.dynll
    DEPENDS libefi64dos_musl.a ${units_commands_sys} ${units_commands_crt} ${units_musl_native} ${fenv_object} VERBATIM)
add_custom_command(OUTPUT libz.dynll
    COMMAND /bin/tcc.exe -shared -nostdlib ${units_z_members} libcommands1.dynll -o libz.dynll
    DEPENDS libcommands1.dynll ${units_z_members} VERBATIM)
link_package(curses CURSES "-nostdlib" ${units_curses} ${units_curses_sys} ${units_musl_native} ${units_startup} libncurses.a libefi64dos_musl.a)
link_package(explorer EXPLORER "-nostdlib" ${units_explorer} ${units_explorer_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a libvterm.a libefi64dos_musl.a)
link_package(fusehello FUSEHELLO "-nostdlib" ${units_fusehello} ${units_fuse_sys} ${units_fuse_native} ${units_musl_native} ${units_startup} libfuse3.a libefi64dos_musl.a)
link_package(fusell FUSELL "-nostdlib" ${units_fusell} ${units_fuse_sys} ${units_fuse_native} ${units_musl_native} ${units_startup} libfuse3.a libefi64dos_musl.a)
link_package(fuseumount FUSEUMOUNT "-nostdlib" ${units_fuseumount} ${units_fuseumount_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
link_package(gui GUI "-nostdlib" ${units_gui} ${units_gui_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
link_package(hello HELLO "-nostdlib" ${units_hello} ${units_hello_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
link_package(make MAKE "-nostdlib;--stack;4194304" ${units_make_core} ${units_make_main} ${units_make_glob} ${units_make_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
link_package(mconf MCONF "-nostdlib" ${units_mconf} ${units_mconf_sys} ${units_musl_native} ${units_startup} libncurses.a libefi64dos_musl.a)
link_package(nasm NASM "-nostdlib" ${units_nasm} ${units_nasm_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a ${zlib})
link_package(notes NOTES "-nostdlib" ${units_notes} ${units_notes_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
link_package(ntfs-3g NTFS_3G "-nostdlib" ${units_ntfs} ${units_daemon} ${units_ntfs_main} ${units_ntfs_sys} ${units_fuse_native} ${units_musl_native} ${units_startup} libfuse3.a libefi64dos_musl.a)
link_package(passwd PASSWD "-nostdlib" ${units_passwd} ${units_account_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a libpam.a libefi64dos_musl.a)
link_package(prefs PREFS "-nostdlib" ${units_prefs} ${units_prefs_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
link_package(sketch SKETCH "-nostdlib" ${units_sketch} ${units_hello_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
link_package(su SU "-nostdlib" ${units_su} ${units_account_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a libpam.a libefi64dos_musl.a)
link_package(sudo SUDO "-nostdlib" ${units_sudo} ${units_sudo_sys} ${units_musl_native} ${units_startup} libpam.a libefi64dos_musl.a)
link_package(taskmgr TASKMGR "-nostdlib" ${units_taskmgr} ${units_taskmgr_sys} ${units_musl_native} ${units_startup} libefi64dos_musl.a)
if(pkg_NASM)
    package_file(/src/data/0.txt /usr/share/NASM-LICENSE.txt)
endif()
if(pkg_FUSEHELLO OR pkg_FUSELL OR pkg_FUSEUMOUNT)
    package_file(/src/data/1.txt /usr/share/LGPL2.txt)
endif()
if(pkg_FUSEHELLO OR pkg_FUSELL OR pkg_FUSEUMOUNT)
    package_file(/src/data/2.txt /usr/share/GPL2.txt)
endif()
