// SPDX-License-Identifier: MIT
// The guest compiler's float.h uses this hook. x86-64 arithmetic is SSE2.
int __flt_rounds(void)
{
    static const int modes[] = { 1, 3, 2, 0 };
    unsigned mxcsr;
    __asm__ volatile ("stmxcsr %0" : "=m" (mxcsr));
    return modes[(mxcsr >> 13) & 3];
}
