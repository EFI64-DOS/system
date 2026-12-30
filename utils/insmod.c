// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "module_command.h"
int main(int argc,char **argv) {
    return module_command(argc,argv,EDOS_DRIVER_LOAD,"insmod driver.kd");
}
