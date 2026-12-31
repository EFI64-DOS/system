# SPDX-License-Identifier: MIT
# Run Bash's builtin generator and apply the EFI64-DOS port adaptations.
use strict;
use warnings;
sub read_file {
    open my $f, '<', shift or die $!;
    local $/;
    return scalar <$f>;
}
sub write_file {
    my ($name,$text) = @_;
    open my $f, '>', $name or die "$name: $!";
    print $f $text or die $!;
    close $f or die $!;
}
my ($sources) = read_file('Makefile.in') =~ /DEFSRC = (.*?)\n\n/s;
my @defs = $sources =~ /(\w+\.def)/g;
die "No Bash definitions" unless @defs;
system('./mkbuiltins.exe','-externfile','builtext.h','-includefile','builtext.h',
       '-structfile','builtins.c','-D','.',@defs) == 0 or die "mkbuiltins failed";
write_file('pipesize.h',"#define PIPESIZE 4096\n");
my $printf = read_file('printf.c');
$printf =~ s/mb_cur_max = MB_CUR_MAX;/#ifdef HANDLE_MULTIBYTE\n  $&\n#endif/g or die "unknown printf.c";
$printf =~ s/tescape \(s, &c,/tescape (s, (char *)\&c,/g or die "unknown tescape";
write_file('printf.c',$printf);
my $table = read_file('builtins.c');
my $extra = <<'C';
extern int edos_command(WORD_LIST *);
static char *edos_doc[] = { "Run an EFI64-DOS system command.", (char *)0 };
struct builtin static_shell_builtins[] = {
C
for my $name (qw(net ntp dns dhcp ver cls dir copy del ren dos video cpu bootc)) {
    $extra .= qq{  { "$name", edos_command, BUILTIN_ENABLED | STATIC_BUILTIN, edos_doc, "$name [arguments]", (char *)0 },\n};
}
$table =~ s/struct builtin static_shell_builtins\[\] = \{/$extra/ or die "unknown builtin table";
write_file('builtins.c',$table);
