// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "session.h"
int main(int argc,char **argv) {
    OsAccount a={0};
    const char *name=argc==2 ? argv[1] : "root";
    if (argc>2 || strlen(name)>=sizeof a.name) return 2;
    strcpy(a.name,name);
    return session(&a,ACCOUNT_SU);
}
