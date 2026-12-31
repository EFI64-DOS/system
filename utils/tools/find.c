// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#define _GNU_SOURCE
#include "common.h"
#include <sys/wait.h>

enum Kind { NAME, TYPE, PERM, LINKS, EXEC, PRINT, OR };
typedef struct {
    enum Kind kind;
    int negate, all, count;
    long value;
    char **args;
} Test;
typedef struct {
    int depth, count, action;
    Test *tests;
} Filter;

static int invoke(const Test *test,const char *path) {
    pid_t pid=fork();
    if (pid<0) die("fork");
    if (!pid) {
        for (int i=0;i<test->count;i++)
            if (!strcmp(test->args[i],"{}")) test->args[i]=(char *)path;
        test->args[test->count]=NULL;
        execvp(test->args[0],test->args);
        perror(test->args[0]);
        _exit(127);
    }
    int status;
    while (waitpid(pid,&status,0)<0) if (errno!=EINTR) die("waitpid");
    return WIFEXITED(status) && !WEXITSTATUS(status);
}

static int matches(const Filter *filter,const struct stat *st,const char *path,const char *name) {
    int ok=1;
    for (int i=0;i<filter->count;i++) {
        Test *t=filter->tests+i;
        if (t->kind==OR) {
            if (ok) return 1;
            ok=1;
            continue;
        }
        if (!ok) continue;
        switch (t->kind) {
        case NAME: ok=!fnmatch(*t->args,name,0); break;
        case TYPE: ok=**t->args=='d'?S_ISDIR(st->st_mode):S_ISREG(st->st_mode); break;
        case LINKS: ok=st->st_nlink==t->value; break;
        case PERM: ok=(st->st_mode & (t->all?t->value:07777))==t->value; break;
        case PRINT: puts(path); break;
        case EXEC: ok=invoke(t,path); break;
        case OR: break;
        }
        if (t->negate) ok=!ok;
    }
    return ok;
}

static int walk(const char *path,const char *name,const Filter *filter,int depth) {
    struct stat st;
    if (lstat(path,&st)) { perror(path); return 1; }
    int dir=S_ISDIR(st.st_mode);
    if (matches(filter,&st,path,name) && !filter->action) puts(path);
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
    while (end<argc && argv[end][0]!='-' && strcmp(argv[end],"!")) end++;
    Filter filter={.depth=INT_MAX,.tests=calloc(argc,sizeof(Test))};
    if (!filter.tests) die("calloc");
    for (int i=end;i<argc;i++) {
        Test *t=filter.tests+filter.count++;
        if (!strcmp(argv[i],"!")) { t->negate=1; if (++i==argc) usage(); }
        const char *key=argv[i];
        if (!strcmp(key,"-print")) { t->kind=PRINT; filter.action=1; continue; }
        if (!strcmp(key,"-o")) {
            if (t->negate || filter.count<2 || i+1==argc || t[-1].kind==OR) usage();
            t->kind=OR;
            continue;
        }
        if (++i==argc) usage();
        t->args=argv+i;
        if (!strcmp(key,"-name")) t->kind=NAME;
        else if (!strcmp(key,"-type") && (!strcmp(argv[i],"f") || !strcmp(argv[i],"d")))
            t->kind=TYPE;
        else if (!strcmp(key,"-exec")) {
#ifdef DISABLE_FIND_EXEC
            fputs("find: -exec disabled at build time\n",stderr);
            return 2;
#endif
            filter.action=1;
            t->kind=EXEC;
            while (i<argc && strcmp(argv[i],";")) { t->count++; i++; }
            if (!t->count || i==argc) usage();
        } else {
            char *tail,*value=argv[i];
            if (!strcmp(key,"-perm")) {
                t->kind=PERM;
                if (*value=='-') { t->all=1; value++; }
            } else if (!strcmp(key,"-links") || !strcmp(key,"-maxdepth")) t->kind=LINKS;
            else usage();
            t->value=strtol(value,&tail,t->kind==PERM?8:10);
            if (tail==value || *tail || t->value<0 || t->value>(t->kind==PERM?07777:INT_MAX)) usage();
            if (!strcmp(key,"-maxdepth")) {
                if (t->negate) usage();
                filter.depth=t->value;
                filter.count--;
            }
        }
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

