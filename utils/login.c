// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "session.h"
int main(int argc,char **argv) {
    OsAccount a={0};
    if (argc>2) return 2;
    if (argc==2) {
        if (strlen(argv[1])>=sizeof a.name) return 2;
        strcpy(a.name,argv[1]);
    } else if (input("login: ",a.name,sizeof a.name,0)) return 1;
    return session(&a,ACCOUNT_LOGIN);
}
