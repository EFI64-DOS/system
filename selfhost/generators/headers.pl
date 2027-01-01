# SPDX-License-Identifier: MIT
# TinyCC has no -include. Make private translation units on demand, keeping
# the adapted musl sources untouched. One process handles the whole library.
use strict;
use warnings;
mkdir 'units' unless -d 'units';
while (<>) {
    chomp;
    my ($id, $source) = split /\t/, $_, 2;
    die "Invalid source path" unless $id =~ /^[0-9a-f]+$/ && $source =~ m{^/src/[-a-zA-Z0-9_./]+$};
    open my $out, '>', "units/$id.c" or die $!;
    print $out qq{#include "port.h"\n#include "$source"\n} or die $!;
    close $out or die $!;
}
