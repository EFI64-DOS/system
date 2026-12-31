# SPDX-License-Identifier: MIT
# Apply the same ABI and console adaptations as ncurses/target.py.
use strict;
use warnings;
my $dest=shift or die "Destination required";
sub read_file {
    my $name=shift;
    open my $fh,'<',$name or die "$name: $!";
    local $/;
    return scalar <$fh>;
}
sub save {
    my ($name,$data)=@_;
    die "Empty generated file $name" unless length $data;
    open my $fh,'>',"$dest/$name" or die "$name: $!";
    print $fh $data or die $!;
    close $fh or die $!;
}
for my $file (qw(hashsize.h ncurses_def.h termcap.h term.h ncurses_dll.h unctrl.h)) {
    save("include/$file",read_file("include/$file"));
}
for my $file (qw(codes.c comp_captab.c comp_userdefs.c expanded.c init_keytry.h lib_keyname.c names.c unctrl.c)) {
    save("ncurses/$file",read_file("ncurses/$file"));
}
my $cfg=read_file('include/ncurses_cfg.h');
for my $flag (qw(HAVE_SYS_IOCTL_H HAVE_SGTTY_H HAVE_SYS_PARAM_H HAVE_SYS_POLL_H
    HAVE_GETTTYNAM HAVE_PATH_TTYS HAVE_SIGVEC HAVE_SIGACTION HAVE_ISSETUGID
    HAVE_SYSCONF HAVE_TCGETPGRP HAVE_TSEARCH HAVE_FPATHCONF HAVE_SIZECHANGE
    HAVE_LOCALECONV HAVE_LANGINFO_CODESET HAVE_POSIX_OPENPT USE_XTERM_PTY
    HAVE_SETBUFFER HAVE_PUTENV HAVE_GETOPT_H HAVE_GETOPT_HEADER
    HAVE_GETOPT HAVE_FORK HAVE_VFORK HAVE_WORKING_FORK HAVE_WORKING_VFORK
    HAVE_REGEX_H_FUNCS HAVE_SYS_TIMES_H HAVE_TIMES HAVE_LINK HAVE_SYMLINK
    HAVE_ALLOCA_H HAVE_SYS_SELECT_H HAVE_SELECT HAVE_SYS_TIME_SELECT
    HAVE_NANOSLEEP HAVE_POLL_H HAVE_POLL USE_SIGWINCH HAVE_SYS_TIME_H TIME_WITH_SYS_TIME)) {
    $cfg =~ s/^#define $flag .*$//mg;
}
save('target/ncurses_cfg.h',$cfg);
my $header=read_file('include/curses.h');
for my $name (qw(ncurses_dll.h unctrl.h)) {
    my $h=read_file("include/$name");
    $h =~ s/#include <curses.h>//g;
    $header =~ s/#include <\Q$name\E>/$h/g;
}
$header =~ s/#include <stdnoreturn.h>//g;
save("target/$_.h",$header) for qw(curses ncurses);
my $private=read_file('ncurses/curses.priv.h');
$private =~ s/#  define NC_READ\(fd, buf, count\)\s+read\(fd, buf, \(size_t\)\(count\)\)/extern int edos_nc_read(int, void *, size_t);\n#  define NC_READ(fd, buf, count) edos_nc_read(fd, buf, count)/ or die "NC_READ changed";
save('target/curses.priv.h',$private);
my $gen=read_file('ncurses/lib_gen.c');
$gen =~ s/NCURSES_EXPORT\(int\) getch \(void\)/#ifdef EDOS_KERNEL\n#define getch edos_nc_getch\n#endif\n$&/ or die "getch changed";
save('ncurses/lib_gen.c',$gen);
my $color=read_file('ncurses/base/lib_color.c');
my $palette=<<'C';
    for (int i = 0; i < COLORS; ++i) {
        unsigned rgb = EdosConsoleRGB(i);
        color_t *c = &SP_PARM->_color_table[i];
        c->red = ((rgb >> 16) * 1000 + 127) / 255;
        c->green = (((rgb >> 8) & 255) * 1000 + 127) / 255;
        c->blue = ((rgb & 255) * 1000 + 127) / 255;
    }
C
$color =~ s/init_color_table\(NCURSES_SP_ARG\);/$&\n$palette/ or die "palette changed";
save('lib_color.c',"#include <efi64dos/console_palette.h>\n$color");
