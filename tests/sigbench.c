// sigbench: cost of SIGILL delivery under Rosetta with a minimal handler (lower bound for Wine's path).
#define _XOPEN_SOURCE 700
#define _DARWIN_C_SOURCE
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/ucontext.h>
#include <mach/mach_time.h>
static void h(int s, siginfo_t *si, void *uc) { ((ucontext_t *)uc)->uc_mcontext->__ss.__rip += 1; }
int main(int argc, char **argv)
{
    int n = argc > 1 ? atoi(argv[1]) : 20000;
    unsigned char *c = mmap(0, 4096, PROT_READ|PROT_WRITE|PROT_EXEC, MAP_ANON|MAP_PRIVATE, -1, 0);
    c[0] = 0x16; c[1] = 0xc3;
    struct sigaction sa = {0}; sa.sa_sigaction = h; sa.sa_flags = SA_SIGINFO; sigaction(SIGILL, &sa, 0);
    void (*f)(void) = (void *)c;
    for (int i = 0; i < 100; i++) f();
    uint64_t a = mach_absolute_time();
    for (int i = 0; i < n; i++) f();
    uint64_t b = mach_absolute_time();
    mach_timebase_info_data_t tb; mach_timebase_info(&tb);
    printf("bare SIGILL round trip: %.2f us\n", (double)(b - a) * tb.numer / tb.denom / 1000.0 / n);
    return 0;
}
