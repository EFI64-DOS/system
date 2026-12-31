// SPDX-License-Identifier: MIT
// NASM's macros.pl needs Compress::Zlib::compress, unavailable in static Perl.
#include <stdio.h>
#include <stdlib.h>
#include <zlib.h>
int main(int argc, char **argv) {
    unsigned char input[16384], output[16384];
    z_stream stream = {0};
    if (argc != 2 || deflateInit(&stream, atoi(argv[1])) != Z_OK) return 1;
    int rc = Z_OK;
    while (rc == Z_OK) {
        stream.next_in = input;
        stream.avail_in = fread(input, 1, sizeof input, stdin);
        if (ferror(stdin)) return 1;
        do {
            stream.next_out = output;
            stream.avail_out = sizeof output;
            rc = deflate(&stream, feof(stdin) ? Z_FINISH : Z_NO_FLUSH);
            size_t n = sizeof output - stream.avail_out;
            if (fwrite(output, 1, n, stdout) != n) return 1;
        } while (rc == Z_OK && !stream.avail_out);
    }
    return rc != Z_STREAM_END || deflateEnd(&stream) != Z_OK || fflush(stdout);
}
