# SPDX-License-Identifier: MIT
use strict;
use warnings;
# Extract upstream generation rules directly, without host-made tables.
open my $src, '<', 'Makefile.in' or die $!;
open my $out, '>', 'tables.mk' or die $!;
print $out <<'RULES';
srcdir=.
top_srcdir=.
objdir=.
O=o
A=a
MKDIR_P=mkdir -p
RUNPERL=/usr/bin/perl.exe -I./perllib -I.
RULES
while (<$src>) {
    print $out $_ if /^#-- Begin File Lists/ .. /^#-- End Generated File Rules/;
}
close $out or die $!;
