// SPDX-License-Identifier: GPL-2.0-only
#include "session.h"

static int parse(const char *text,unsigned *id) {
    char *end;
    unsigned long n=strtoul(text,&end,10);
    if (!*text || *end || n>=UINT16_MAX) return -1;
    *id=n;
    return 0;
}

int main(int argc,char **argv) {
    OsAccount a={0};
    const char *name=argc>1 ? argv[1] : getenv("USER");
    if (!name) name="root";
    if (argc>4 || strlen(name)>=sizeof a.name) {
        puts("usage: passwd [user [uid [gid]]]");
        return 2;
    }
    strcpy(a.name,name);
    if (argc>2) {
        if (getuid() || parse(argv[2],&a.uid)) return 2;
        a.gid=a.uid;
        if (argc==4 && parse(argv[3],&a.gid)) return 2;
    }
    if (getuid() && input("Current password: ",a.password,sizeof a.password,1)) return 1;
    char confirm[128];
    if (input("New password: ",a.replacement,sizeof a.replacement,1) ||
        input("Repeat password: ",confirm,sizeof confirm,1) ||
        !*a.replacement || strcmp(confirm,a.replacement)) {
        puts("Password unchanged");
        return 1;
    }
    if (request(argc>2 ? ACCOUNT_CREATE : ACCOUNT_CHANGE,&a)) {
        perror("passwd");
        return 1;
    }
    puts("Password updated");
    return 0;
}
