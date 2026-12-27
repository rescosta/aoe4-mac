/* x64 code that keeps rewriting itself: every call must run the bytes just written.
 * usage: smc_rewrite [iterations] */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef int (*fn)(void);
__attribute__((section(".smc,\"xw\"#"), aligned(4096))) static unsigned char image_page[8192] = {0xc3};
static unsigned char *priv;
static LONG bad;
static double us(LARGE_INTEGER a, LARGE_INTEGER b, int n) { LARGE_INTEGER f; QueryPerformanceFrequency(&f); return (b.QuadPart - a.QuadPart) * 1e6 / f.QuadPart / n; }
static void put32(unsigned char *p, int v) { memcpy(p, &v, 4); }
/* mov eax, v ; ret */
static void w_ret(unsigned char *p, int v) { p[0] = 0xb8; put32(p + 1, v); p[5] = 0xc3; }
/* mov eax, v ; jmp out  (out holds a ret) */
static void w_jmp(unsigned char *p, int v, unsigned char *out) { p[0] = 0xb8; put32(p + 1, v); p[5] = 0xe9; put32(p + 6, (int)(out - (p + 10))); }
/* mov ecx, n ; xor eax, eax ; L: add eax, v ; dec ecx ; jnz L ; ret */
static void w_loop(unsigned char *p, int n, int v) { static const unsigned char t[] = {0xb9,0,0,0,0,0x31,0xc0,0x05,0,0,0,0,0xff,0xc9,0x75,0xf7,0xc3}; memcpy(p, t, sizeof t); put32(p + 1, n); put32(p + 8, v); }
static void check(int got, int want) { if (got != want) InterlockedIncrement(&bad); }
static int iters = 20000;
static unsigned char *out_ret;
static double run(int kind, unsigned char *base, int slots, int stride, int variants)
{
    LARGE_INTEGER a, b; int i; QueryPerformanceCounter(&a);
    for (i = 0; i < iters; i++) {
        unsigned char *p = base + (i * 7 % slots) * stride; int v = variants ? i % variants : i * 2654435 + 1;
        if (kind == 0) { w_ret(p, v); check(((fn)p)(), v); }
        else if (kind == 1) { w_jmp(p, v, out_ret); check(((fn)p)(), v); }
        else { w_loop(p, 5, v); check(((fn)p)(), 5 * v); }
    }
    QueryPerformanceCounter(&b); return us(a, b, iters);
}
/* a function of n "add eax, 1" that never changes, next to a byte that does */
static double neighbour(unsigned char *page, int n)
{
    LARGE_INTEGER a, b; int i; unsigned char *p = page + 64;
    p[0] = 0x31; p[1] = 0xc0; for (i = 0; i < n; i++) { p[2 + i * 3] = 0x83; p[3 + i * 3] = 0xc0; p[4 + i * 3] = 1; } p[2 + n * 3] = 0xc3;
    QueryPerformanceCounter(&a);
    for (i = 0; i < iters; i++) { *(volatile unsigned char *)page = i; check(((fn)p)(), n); }
    QueryPerformanceCounter(&b); return us(a, b, iters);
}
static DWORD WINAPI worker(void *arg) { int id = (int)(INT_PTR)arg, i; unsigned char *p = priv + 0x8000 + id * 64;
    for (i = 0; i < iters; i++) { w_ret(p, i ^ id); check(((fn)p)(), i ^ id); } return 0; }
int main(int argc, char **argv)
{
    DWORD old; HANDLE t[4]; int i; LARGE_INTEGER a, b;
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc > 1) iters = atoi(argv[1]);
    priv = VirtualAlloc(NULL, 0x10000, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE);
    out_ret = VirtualAlloc(NULL, 0x1000, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE); out_ret[0] = 0xc3;
    VirtualProtect(image_page, sizeof image_page, PAGE_EXECUTE_READWRITE, &old);
    printf("private, new bytes each time   %7.2f us  bad=%ld\n", run(0, priv, 64, 32, 0), bad);
    printf("private, one inst + jmp, 16    %7.2f us  bad=%ld\n", run(1, priv, 64, 32, 16), bad);
    printf("private, loop, 16 variants     %7.2f us  bad=%ld\n", run(2, priv, 64, 32, 16), bad);
    printf("image page, new bytes          %7.2f us  bad=%ld\n", run(0, image_page, 16, 32, 0), bad);
    printf("image page, loop, 16 variants  %7.2f us  bad=%ld\n", run(2, image_page, 16, 32, 16), bad);
    printf("unchanged, 20 inst, neighbour  %7.2f us  bad=%ld\n", neighbour(image_page + 4096, 20), bad);
    printf("unchanged, 400 inst, neighbour %7.2f us  bad=%ld\n", neighbour(VirtualAlloc(NULL, 0x1000, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE), 400), bad);
    QueryPerformanceCounter(&a); for (i = 0; i < 4; i++) t[i] = CreateThread(NULL, 0, worker, (void *)(INT_PTR)i, 0, NULL);
    WaitForMultipleObjects(4, t, TRUE, INFINITE); QueryPerformanceCounter(&b);
    printf("4 threads, same page           %7.2f us  bad=%ld\n", us(a, b, iters), bad);
    printf("%s\n", bad ? "FAIL" : "PASS"); return bad != 0;
}
