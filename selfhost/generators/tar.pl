# SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
use strict;
use warnings;
my @parts;
for my $spec (
    [qw(create to_octal tar_copy_str tar_name_copy_str write_eot start_private_header
        write_short_name simple_finish_header write_gnu_long_link split_long_name write_ustar_long_name)],
    [qw(list tar_checksum read_header)], [qw(suffix find_compression_suffix)]) {
    my $name = shift @$spec;
    open my $file, '<', "$name.c" or die $!;
    local $/;
    my $text = <$file>;
    $text =~ m{^(.*?\*/)}s or die "Missing notice";
    push @parts, $1;
    if ($name eq 'suffix') {
        $text =~ m{(struct compression_suffix\n.*?)/\* Extract the suffix}s or die "Missing suffix table";
        push @parts, $1;
    }
    for my $func (@$spec) {
        $text =~ /(\n[^\n]*\n\Q$func\E \(.*?\n\})/s or die "Missing $func";
        my $body = $1;
        substr($body,0,1)='';
        $body =~ s/  if \(! numeric_owner_option\).*?(?=  strcpy \(header->buffer)//s
            if $func eq 'write_gnu_long_link';
        push @parts, $body;
    }
}
print join("\n\n",@parts),"\n";
