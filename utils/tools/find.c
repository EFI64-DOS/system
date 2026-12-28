// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#define _GNU_SOURCE
#include "common.h"
#include <regex.h>

typedef struct {
    const char *pattern;
    int type,depth;
} Filter;

static int walk(const char *path,const char *name,const Filter *filter,int depth) {
    struct stat st;
    if (lstat(path,&st)) { perror(path); return 1; }
    int dir=S_ISDIR(st.st_mode);
    if ((!filter->type || filter->type==(dir?'d':'f')) &&
        (!filter->pattern || !fnmatch(filter->pattern,name,0))) puts(path);
    if (!dir || depth>=filter->depth) return 0;
    int count,rc=0;
    char *list=names(path,&count);
    if (!list) { perror(path); return 1; }
    for (int i=0;i<count;i++) {
        char *base=list+256*i;
        if (DOT_OR_DOTDOT(base)) continue;
        char *child=join(path,base);
        rc |= walk(child,base,filter,depth+1);
        free(child);
    }
    free(list);
    return rc;
}

int main(int argc,char **argv) {
    int end=1;
    while (end<argc && argv[end][0]!='-') end++;
    Filter filter={.depth=INT_MAX};
    for (int i=end;i<argc;i++) {
        const char *key=argv[i];
        if (!strcmp(key,"-print")) continue;
        if (++i==argc) usage();
        if (!strcmp(key,"-name")) filter.pattern=argv[i];
        else if (!strcmp(key,"-type") && (!strcmp(argv[i],"f") || !strcmp(argv[i],"d")))
            filter.type=*argv[i];
        else if (!strcmp(key,"-maxdepth")) {
            char *tail;
            long n=strtol(argv[i],&tail,10);
            if (tail==argv[i] || *tail || n<0 || n>INT_MAX) usage();
            filter.depth=n;
        } else usage();
    }
    if (end==1) return walk(".",".",&filter,0);
    int rc=0;
    for (int i=1;i<end;i++) {
        if (!*argv[i]) usage();
        const char *base=strrchr(argv[i],'/');
        rc |= walk(argv[i],base?base+1:argv[i],&filter,0);
    }
    return rc;
}

