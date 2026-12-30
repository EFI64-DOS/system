// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "common.h"
enum { RECUR=1, FORCE=2, INTERACTIVE=4, VERBOSE=8, NO_OVERWRITE=16, UPDATE=32, PRESERVE=64 };
static int copy_file(const char *,const char *,int);
static int remove_file(const char *,int);
static int copy_data(int in,int out) {
    char buf[8192];
    ssize_t n;
    while ((n=read(in,buf,sizeof buf))>0) {
        for(ssize_t done=0;done<n;) {
            ssize_t w=write(out,buf+done,n-done);
            if(w<=0)return -1;
            done+=w;
        }
    }
    return n;
}
int confirm(void) {
    int c=getchar(),ch=c;
    while (ch!=EOF && ch!='\n') ch=getchar();
    return c=='Y' || c=='y';
}

static int failure(const char *path) {
    perror(path);
    return -1;
}

static int resolve(const char *path,char out[256]) {
    if (*path && !efi64dos_syscall(SYS_RESOLVE,(uintptr_t)path,(uintptr_t)out,0)) return 0;
    errno=EINVAL;
    return failure(path);
}

static int children(const char *src,const char *dst,int flags) {
    int count,rc=0;
    char *list=names(src,&count);
    if (!list) return failure(src);
    for (int i=0;i<count;i++) {
        char *name=list+256*i;
        if (DOT_OR_DOTDOT(name)) continue;
        char *from=join(src,name);
        if (dst) {
            char *to=join(dst,name);
            if (copy_file(from,to,flags)) rc=-1;
            free(to);
        } else if (remove_file(from,flags)) rc=-1;
        free(from);
    }
    free(list);
    return rc;
}

int remove_file(const char *path,int flags) {
    char full[256];
    struct stat st;
    if (resolve(path,full)) return -1;
    if (!full[3]) { errno=EBUSY; return failure(path); }
    if (lstat(full,&st)) return errno==ENOENT && (flags&FORCE) ? 0 : failure(path);
    if (flags&INTERACTIVE) {
        fprintf(stderr,"remove %s? ",path);
        if (!confirm()) return 0;
    }
    if (S_ISDIR(st.st_mode)) {
        if (!(flags&RECUR)) { errno=EISDIR; return failure(path); }
        if (children(full,NULL,flags)) return -1;
        if (rmdir(full)) return failure(path);
    } else if (unlink(full)) return failure(path);
    if (flags&VERBOSE) puts(path);
    return 0;
}

int copy_file(const char *src,const char *dst,int flags) {
    char from[256],to[256];
    struct stat st,target;
    if (resolve(src,from) || resolve(dst,to)) return -1;
    if (lstat(from,&st)) return failure(src);
    if (S_ISLNK(st.st_mode)) { errno=ENOTSUP; return failure(src); }
    size_t n=strlen(from);
    if (!strcasecmp(from,to) || (S_ISDIR(st.st_mode) && !strncasecmp(from,to,n)
        && (n==3 || to[n]=='/'))) { errno=EINVAL; return failure(dst); }
    int exists=!lstat(to,&target);
    if (exists && S_ISLNK(target.st_mode)) { errno=ELOOP; return failure(dst); }
    if (!exists && errno!=ENOENT) return failure(dst);
    if (S_ISDIR(st.st_mode)) {
        if (!(flags&RECUR)) { errno=EISDIR; return failure(src); }
        if (exists && !S_ISDIR(target.st_mode)) {errno=ENOTDIR;return failure(dst);}
        if (!exists && mkdir(to,(st.st_mode&0755)|0700)) return failure(dst);
        return children(from,to,flags);
    }
    if (exists) {
        if (S_ISDIR(target.st_mode)) { errno=EISDIR; return failure(dst); }
        if ((flags&NO_OVERWRITE) ||
            ((flags&UPDATE) && target.st_mtime>=st.st_mtime)) return 0;
        if (flags&INTERACTIVE) {
            fprintf(stderr,"overwrite %s? ",dst);
            if (!confirm()) return 0;
        }
    }
    int in=open(from,O_RDONLY);
    if (in<0) return failure(src);
    int out=open(to,O_WRONLY|O_CREAT|O_TRUNC,st.st_mode&0755);
    int failed=out<0 || copy_data(in,out)<0;
    if (!failed && (flags&PRESERVE)) {
        int err=efi64dos_syscall(SYS_FMTIME,out,st.st_mtime,0);
        if (err) { errno=err>0?err:-err; failed=1; }
        else if (chmod(to,st.st_mode&0777)) failed=1;
    }
    if (out>=0 && close(out)) failed=1;
    close(in);
    if (failed) return failure(dst);
    if (flags&VERBOSE) printf("%s -> %s\n",src,dst);
    return 0;
}

static int move_file(const char *src,const char *dst,int flags) {
    struct stat target;
    if(!lstat(dst,&target)) {
        if(flags&NO_OVERWRITE)return 0;
        if(flags&INTERACTIVE) {
            fprintf(stderr,"overwrite %s? ",dst);
            if(!confirm())return 0;
        }
    }
    if(rename(src,dst)) {
        if(errno!=EXDEV)return failure(src);
        if(copy_file(src,dst,RECUR))return -1;
        if(remove_file(src,RECUR))return -1;
    }
    if(flags&VERBOSE)printf("%s -> %s\n",src,dst);
    return 0;
}

int main(int argc,char **argv) {
    int flags=0,c,rc=0;
    int rm=!strcmp(TOOL,"rm"),mv=!strcmp(TOOL,"mv");
    while((c=getopt(argc,argv,rm?"rRfiv":mv?"nfiv":"rRfinuvp"))!=-1) {
        switch(c) {
        case 'r': case 'R': flags|=RECUR; break;
        case 'p': flags|=PRESERVE; break;
        case 'v': flags|=VERBOSE; break;
        case 'u': flags|=UPDATE; break;
        case 'n': case 'f': case 'i':
            flags&=~(NO_OVERWRITE|FORCE|INTERACTIVE);
            flags|=c=='i'?INTERACTIVE:c=='n'?NO_OVERWRITE:FORCE;
            break;
        default:usage();
        }
    }
    if(rm) {
        if(optind==argc && !(flags&FORCE))usage();
        for(;optind<argc;optind++) {
            const char *src=argv[optind];
            size_t len=strlen(src);
            while(len && src[len-1]=='/')len--;
            size_t start=len;
            while(start && src[start-1]!='/' && src[start-1]!='\\')start--;
            if((len-start==1 && src[start]=='.') ||
               (len-start==2 && !strncmp(src+start,"..",2)))usage();
            if(remove_file(src,flags))rc=1;
        }
        return rc;
    }
    if(argc-optind<2)usage();
    const char *target=argv[argc-1];
    struct stat st;
    int dir=!stat(target,&st) && S_ISDIR(st.st_mode);
    if(!dir && argc-optind>2)usage();
    for(;optind<argc-1;optind++) {
        char *src=argv[optind];
        size_t n=strlen(src);
        while(n>1 && src[n-1]=='/')src[--n]=0;
        char *slash=strrchr(src,'/');
        char *dest=dir?join(target,slash?slash+1:src):NULL;
        if((mv?move_file:copy_file)(src,dir?dest:target,flags))rc=1;
        free(dest);
    }
    return rc;
}
