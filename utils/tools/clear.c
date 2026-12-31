// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include <stdio.h>

int main(void) {
#ifdef DISABLE_CLEAR_HOME
    return fputs("\033[2J",stdout) == EOF;
#else
    return fputs("\033[2J\033[H",stdout) == EOF;
#endif
}
