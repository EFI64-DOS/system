// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include <driver.h>
#include <os_api.h>
#include <errno.h>
#include <stdio.h>

static int module_command(int argc,char **argv,int action,const char *usage) {
    if (argc!=2) { fprintf(stderr,"usage: %s\n",usage); return 2; }
    if (efi64dos_syscall(SYS_DRIVER,action,(uintptr_t)argv[1],0)<0) {
        errno=efi64dos_syscall(SYS_ERROR,0,0,0);
        perror(argv[1]);
        return 1;
    }
    return 0;
}
