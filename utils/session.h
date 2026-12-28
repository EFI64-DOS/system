// SPDX-License-Identifier: GPL-2.0-only
#pragma once
#include "account.h"
#include "os_api.h"
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

// SYS_READ supplies raw characters without the shell line editor's echo.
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
                if (!secret) write(1,"\b \b",3);
            }
        } else if (c>=' ') {
            if (n+1>=limit) break;
            buf[n++]=c;
            if (!secret) write(1,&c,1);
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

static inline int session(OsAccount *a,unsigned op) {
    if ((op==ACCOUNT_LOGIN || getuid()) &&
        input("Password: ",a->password,sizeof a->password,1)) return 1;
    if (request(op,a)) { puts("Authentication failed"); return 1; }
    if (setgid(a->gid) || setuid(a->uid) || efi64dos_syscall(SYS_CHDIR,(uintptr_t)a->home,0,0)) {
        perror("session");
        return 1;
    }
    char user[48],home[144],shell[144];
    snprintf(user,sizeof user,"USER=%s",a->name);
    snprintf(home,sizeof home,"HOME=%s",a->home);
    snprintf(shell,sizeof shell,"SHELL=%s",a->shell);
    char *env[]={user,home,shell,"PATH=C:/bin;C:/usr/bin",NULL};
    char *args[]={a->shell,NULL};
    execve(a->shell,args,env);
    perror("shell");
    return 1;
}
