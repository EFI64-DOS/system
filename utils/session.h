// SPDX-License-Identifier: MIT
#pragma once
#include "account.h"
#include "os_api.h"
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

// SYS_READ supplies raw characters without the shell line editor's echo.
enum { INPUT_MASKED=2 };
static int input(const char *prompt,char *buf,size_t limit,int secret) {
    if (!isatty(0) || edos_tty_raw(1)) return -1;
    if (secret && efi64dos_syscall(SYS_TTY_SECRET,1,0,0)) {
        edos_tty_raw(0);
        return -1;
    }
    fputs(prompt,stdout);
    fflush(stdout);
    size_t n=0;
    int rc=-1;
    for (;;) {
        char c;
        if (read(0,&c,1)!=1 || c==3 || c==4) break;
        if (c=='\n' || c=='\r') { buf[n]=0; rc=0; break; }
        if (c=='\b' || c==127) {
            if (n) {
                --n;
                if (!secret || secret==INPUT_MASKED) write(1,"\b \b",3);
            }
        } else if (c>=' ') {
            if (n+1>=limit) break;
            buf[n++]=c;
            if (!secret) write(1,&c,1);
            else if (secret==INPUT_MASKED) write(1,"*",1);
        }
    }
    if (secret) efi64dos_syscall(SYS_TTY_SECRET,0,0,0);
    edos_tty_raw(0);
    puts("");
    return rc;
}

static int request(unsigned op,OsAccount *a) {
    int rc=efi64dos_syscall(SYS_ACCOUNT,op,(uintptr_t)a,0);
    if (rc<0) errno=efi64dos_syscall(SYS_ERROR,0,0,0);
    return rc;
}

#include "security/pam_appl.h"
static inline int session(OsAccount *a,unsigned op) {
    pam_handle_t *p=NULL;
    int rc=pam_start(op==ACCOUNT_LOGIN?"login":"su",a->name,&conv,&p);
    if (!rc) rc=pam_authenticate(p,0);
    if (!rc) rc=pam_open_session(p,0);
    if (p) pam_end(p,rc);
    puts("Authentication failed");
    return 1;
}
