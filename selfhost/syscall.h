// SPDX-License-Identifier: MIT
// The development SDK provides its own startup, errno and syscall entry.
#pragma once
#include <os_api.h>
#define edos_call efi64dos_syscall
#define init_call0(n) edos_call(n,0,0,0)
#define init_call1(n,a) edos_call(n,(uintptr_t)(a),0,0)
#define init_call2(n,a,b) edos_call(n,(uintptr_t)(a),(uintptr_t)(b),0)
#define init_call3(n,a,b,c) edos_call(n,(uintptr_t)(a),(uintptr_t)(b),(uintptr_t)(c))
#define init_select(_0,_1,_2,_3,fn,...) fn
#undef syscall
#define syscall(...) init_select(__VA_ARGS__,init_call3,init_call2,init_call1,init_call0)(__VA_ARGS__)
