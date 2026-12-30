// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "session.h"
int main(int argc,char **argv) {
    const char *name=NULL,*command=NULL;
    for (int i=1;i<argc;i++) {
        if (!strcmp(argv[i],"-") || !strcmp(argv[i],"-l")) continue;
        if (!strcmp(argv[i],"-c") && !command && i+1<argc) command=argv[++i];
        else if (!name && argv[i][0]!='-') name=argv[i];
        else {
            fputs("usage: su [-l|-] [user] [-c command]\n",stderr);
            return 2;
        }
    }
    pam_handle_t *h=NULL;
    int rc=pam_start("su",name?name:"root",&conv,&h);
    if (!rc) rc=pam_authenticate(h,0);
    if (!rc) rc=edos_pam_session(h,command);
    if (h) pam_end(h,rc);
    fputs("su: authentication or session failed\n",stderr);
    return 1;
}
