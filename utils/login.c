// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "session.h"
#include "init_control.h"
#include <sys/utsname.h>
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
    } else {
        char prompt[96]="login: ";
        struct utsname os;
        if (efi64dos_syscall(SYS_INIT,INIT_BOOTED,0,0)==1 && !uname(&os)) {
            char tty[32];
            const char *dev=ttyname_r(0,tty,sizeof tty)?"console":tty;
            if (!strncmp(dev,"/dev/",5)) dev+=5;
            // Installed images carry a more specific release than uname.
            char release[96];
            const char *version=os.release;
            FILE *f=fopen("/etc/efi64dos-release","r");
            if (f) {
                if (fgets(release,sizeof release,f)) {
                    size_t n=strcspn(release,"\r\n");
                    if (n && n<sizeof release-1 && strspn(release,
                            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_+") == n) {
                        release[n]=0;
                        version=release;
                    }
                }
                fclose(f);
            }
            printf("\n%s release %s\nKernel %s on an %s (%s)\n\n",
                   os.sysname,version,os.version,os.machine,dev);
            snprintf(prompt,sizeof prompt,"%s login: ",os.nodename);
        }
        if (input(prompt,a.name,sizeof a.name,0)) return 1;
    }
    return session(&a,ACCOUNT_LOGIN);
}
