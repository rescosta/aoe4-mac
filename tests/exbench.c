// exbench: cost of an illegal-instruction exception handled by a vectored handler (like AoE4's protection layer).
// build: x86_64-w64-mingw32-gcc -O2 -o exbench.exe exbench.c   run: wine exbench.exe [iterations] [threads]
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>

static volatile LONG handled;
static LONG CALLBACK veh( EXCEPTION_POINTERS *ep )
{
    if (ep->ExceptionRecord->ExceptionCode == EXCEPTION_ILLEGAL_INSTRUCTION)
    {
        ep->ContextRecord->Rip += 1;
        InterlockedIncrement( &handled );
        return EXCEPTION_CONTINUE_EXECUTION;
    }
    return EXCEPTION_CONTINUE_SEARCH;
}

static void (*trap_fn)(void);
static int iters;

static DWORD WINAPI worker( void *arg )
{
    for (int i = 0; i < iters; i++) trap_fn();
    return 0;
}

int main( int argc, char **argv )
{
    LARGE_INTEGER f, a, b;
    int threads = argc > 2 ? atoi( argv[2] ) : 1;
    HANDLE h[64];
    unsigned char *code = VirtualAlloc( NULL, 4096, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE );
    code[0] = 0x16; /* push ss: invalid in 64-bit mode */
    code[1] = 0xc3; /* ret */
    trap_fn = (void *)code;
    iters = argc > 1 ? atoi( argv[1] ) : 20000;
    AddVectoredExceptionHandler( 1, veh );
    worker( (void *)100 ); /* warm up */
    handled = 0;
    QueryPerformanceFrequency( &f );
    QueryPerformanceCounter( &a );
    for (int t = 0; t < threads; t++) h[t] = CreateThread( NULL, 0, worker, NULL, 0, NULL );
    WaitForMultipleObjects( threads, h, TRUE, INFINITE );
    QueryPerformanceCounter( &b );
    double us = (double)(b.QuadPart - a.QuadPart) * 1e6 / f.QuadPart;
    printf( "threads=%d exceptions=%ld total=%.0f ms  per-exception wall=%.2f us  (%.0f/s)\n",
            threads, handled, us / 1000, us / handled * threads, handled / (us / 1e6) );
    return 0;
}
