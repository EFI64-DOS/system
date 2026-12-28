// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "session.h"
#include "port_pam.h"

static int parse(const char *text,unsigned *id) {
    char *end;
    unsigned long n=strtoul(text,&end,10);
    if (!*text || *end || n>=UINT16_MAX) return -1;
    *id=n;
    return 0;
}

int main(int argc,char **argv) {
    OsAccount a={0};
    if (argc==3 && argv[1][0]=='-') {
        int op=!strcmp(argv[1],"-l")?ACCOUNT_LOCK:!strcmp(argv[1],"-u")?ACCOUNT_UNLOCK:
               !strcmp(argv[1],"-S")?ACCOUNT_STATUS:-1;
        if (op<0 || strlen(argv[2])>=sizeof a.name) return 2;
        strcpy(a.name,argv[2]);
        if (request(op,&a)) { perror("passwd"); return 1; }
        if (op==ACCOUNT_STATUS) printf("%s %s max=%d\n",a.name,a.uid?"L":"P",(int)a.gid);
        return 0;
    }
    const char *name=argc>1 ? argv[1] : getenv("USER");
    if (!name) name="root";
    if (argc>4 || strlen(name)>=sizeof a.name) {
        puts("usage: passwd [user [uid [gid]]]");
        return 2;
    }
    strcpy(a.name,name);
    if (argc<=2) { do_pam_passwd(a.name,false,false); return 0; }
    if (getuid() || parse(argv[2],&a.uid)) return 2;
    a.gid=a.uid;
    if (argc==4 && parse(argv[3],&a.gid)) return 2;
    char confirm[128];
    if (input("New password: ",a.replacement,sizeof a.replacement,1) ||
        input("Repeat password: ",confirm,sizeof confirm,1) ||
        !*a.replacement || strcmp(confirm,a.replacement)) {
        puts("Password unchanged");
        return 1;
    }
    strzero(confirm);
    if (request(ACCOUNT_CREATE,&a)) {
        fprintf(stderr,"passwd: %s\n",pam_strerror(NULL,errno));
        return 1;
    }
    puts("Password updated");
    return 0;
}
