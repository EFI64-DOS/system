// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "os_api.h"
#include <stdio.h>
#include <string.h>
int main(int argc, char **argv) {
    if (argc > 2 || (argc == 2 && strcmp(argv[1], "-c"))) {
        fputs("usage: dmesg [-c]\n", stderr);
        return 2;
    }
#ifdef DISABLE_DMESG_CLEAR
    if (argc==2) { fputs("dmesg: -c disabled at build time\n",stderr); return 2; }
#endif
    FILE *in = fopen("/proc/kmsg","rb");
    if (!in) { perror("kmsg"); return 1; }
    char buf[1024];
    size_t n;
    while ((n=fread(buf,1,sizeof buf,in)))
        if (fwrite(buf,1,n,stdout)!=n) return 1;
    if (ferror(in) || fclose(in) || fflush(stdout)) return 1;
    if (argc==2 && efi64dos_syscall(SYS_KLOG_CLEAR,0,0,0)<0) {
        fputs("dmesg: cannot clear kernel log\n",stderr);
        return 1;
    }
    return 0;
}
