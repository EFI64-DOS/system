# SPDX-License-Identifier: MIT
package Compress::Zlib;
use strict;
sub compress {
    my ($data, $level) = @_;
    my $tmp = "/tmp/macro-$$";
    open my $input, '>', "$tmp.in" or die $!;
    print $input $data or die $!;
    close $input or die $!;
    system("./compress.exe $level < $tmp.in > $tmp.out") == 0 or die "deflate failed";
    open my $output, '<', "$tmp.out" or die $!;
    local $/;
    my $result = <$output>;
    close $output;
    unlink "$tmp.in", "$tmp.out";
    return $result;
}
1;
