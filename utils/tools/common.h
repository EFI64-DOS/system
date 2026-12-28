// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#pragma once
#include <os_api.h>
#include <errno.h>
#include <ctype.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <time.h>
#include <signal.h>
#include <fnmatch.h>
#define DOT_OR_DOTDOT(s) (!strcmp(s,".") || !strcmp(s,".."))
static _Noreturn void usage(void) {fprintf(stderr,"%s: invalid arguments\n",TOOL);exit(2);}
static _Noreturn void die(const char *s) {perror(s);exit(1);}
static void *allocate(size_t n) {void *p=malloc(n);if(!p)die("malloc");return p;}
static char *names(const char *path,int *count) {
    for (unsigned cap=32;cap<=1024;cap*=2) {
        char *list=allocate(cap*256);
        *count=efi64dos_syscall(SYS_LIST_NAMES,(uintptr_t)path,(uintptr_t)list,cap);
        if (*count>=0 && *count<cap) return list;
        free(list);
        if (*count<0) {errno=efi64dos_syscall(SYS_ERROR,0,0,0);return NULL;}
    }
    errno=EOVERFLOW;
    return NULL;
}
static char *join(const char *path,const char *name) {
    size_t n=strlen(path);
    char *p=allocate(n+strlen(name)+2);
    sprintf(p,"%s%s%s",path,n && path[n-1]=='/'?"":"/",name);
    return p;
}
