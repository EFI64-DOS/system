// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "common.h"
static int compare(const void *a,const void *b) {return strcmp(a,b);}
static int detail,hidden,rc;
static void show(const char *path,const char *name) {
    if(detail) {
        struct stat st;
        if(lstat(path,&st)) {perror(path);rc=1;return;}
        printf("%c%03o %5u %5u %10lld ",S_ISDIR(st.st_mode)?'d':'-',st.st_mode&0777,
               st.st_uid,st.st_gid,(long long)st.st_size);
    }
    puts(name);
}
int main(int argc,char **argv) {
    if(!strcmp(TOOL,"clear")) {fputs("\033[2J\033[H",stdout);return 0;}
    int c;
    while((c=getopt(argc,argv,"alA1"))!=-1) {
        if(c=='l')detail=1;
        else if(c=='a'||c=='A')hidden=1;
        else if(c!='1')usage();
    }
    int multiple=argc-optind>1;
    do {
        const char *path=optind<argc?argv[optind]:".";
        struct stat st;
        if(stat(path,&st)) {perror(path);rc=1;continue;}
        if(!S_ISDIR(st.st_mode)) {show(path,path);continue;}
        if(multiple)printf("%s:\n",path);
        int n;
        char *list=names(path,&n);
        if(!list) {perror(path);rc=1;continue;}
        qsort(list,n,256,compare);
        for(int i=0;i<n;i++) {
            char *base=list+256*i;
            if(!hidden && *base=='.')continue;
            char *full=join(path,base);
            show(full,base);
            free(full);
        }
        free(list);
    } while(++optind<argc);
    return rc;
}
