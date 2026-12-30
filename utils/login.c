// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "session.h"
#include <sys/stat.h>

// Only a fresh, writable developer disk has this one-time marker. Installed
// systems and recovery media must never bootstrap from missing credentials.
static int enroll(void) {
    struct stat st;
    char tty[16];
    if (getuid() || ttyname_r(0,tty,sizeof tty) || strcmp(tty,"/dev/tty1") ||
        stat("/etc/dev-enroll",&st) || st.st_uid || !S_ISREG(st.st_mode))
        return 0;
    if (!stat("/etc/passwd",&st) || errno!=ENOENT ||
        !stat("/etc/shadow",&st) || errno!=ENOENT) return 0;
    OsAccount root={0};
    strcpy(root.name,"root");
    char confirm[sizeof root.replacement];
    puts("First startup of a developer disk. Set the root password, then log in.");
    if (input("New password: ",root.replacement,sizeof root.replacement,1) ||
        input("Repeat password: ",confirm,sizeof confirm,1) ||
        !root.replacement[0] || strcmp(root.replacement,confirm) ||
        request(ACCOUNT_CREATE,&root)) {
        puts("Root account was not created");
        return 1;
    }
    unlink("/etc/dev-enroll");
    return 0;
}

int main(int argc,char **argv) {
    OsAccount a={0};
    if (argc==1 && enroll()) return 1;
    if (argc>2) return 2;
    if (argc==2) {
        if (strlen(argv[1])>=sizeof a.name) return 2;
        strcpy(a.name,argv[1]);
    } else if (input("login: ",a.name,sizeof a.name,0)) return 1;
    return session(&a,ACCOUNT_LOGIN);
}
