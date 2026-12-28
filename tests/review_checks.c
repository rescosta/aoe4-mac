/* Four checks from the code review. build: x86_64-w64-mingw32-gcc -O2 -o review_checks.exe review_checks.c
 * usage: review_checks.exe context|selfmod|twopages|race|unpack|again [image|private] */
#include <windows.h>
#include <intrin.h>
#include <stdio.h>
#include <string.h>

__attribute__((section(".rwx"))) static unsigned char image_code[0x4000] = { 0xc3 };
static unsigned char *page(int image, int n) {
  static unsigned char *priv; if (!priv) priv = VirtualAlloc(0, 0x10000, MEM_COMMIT|MEM_RESERVE, PAGE_EXECUTE_READWRITE);
  unsigned char *b = image ? (unsigned char *)(((ULONG_PTR)image_code + 0xfff) & ~0xfffull) : priv;
  return b + n * 0x1000;
}
static LONG CALLBACK veh(EXCEPTION_POINTERS *e) {
  if (e->ExceptionRecord->ExceptionCode == EXCEPTION_ILLEGAL_INSTRUCTION) { e->ContextRecord->Rip += 2; return EXCEPTION_CONTINUE_EXECUTION; }
  if (e->ExceptionRecord->ExceptionCode == EXCEPTION_ACCESS_VIOLATION) { printf("FAIL crash at %p\n", e->ExceptionRecord->ExceptionAddress); fflush(stdout); TerminateProcess(GetCurrentProcess(), 9); }
  return EXCEPTION_CONTINUE_SEARCH;
}
/* 1: after a continued exception, another thread must see the real registers */
volatile LONG in_spin; static volatile LONG stop;
void spin(void); extern char spin_begin[], spin_end[];
__asm__(".globl spin\nspin: push %rbx\n mov $0x1234567812345678,%rbx\n mov $300000,%ecx\n ud2\n movl $1,in_spin(%rip)\n"
  ".globl spin_begin\nspin_begin: dec %ecx\n jnz spin_begin\n movl $0,in_spin(%rip)\n.globl spin_end\nspin_end: pop %rbx\n ret\n");
static DWORD WINAPI spinner(void *a) { while (!stop) spin(); return 0; }
static int context(void) {
  HANDLE t = CreateThread(0, 0, spinner, 0, 0, 0); int n = 0, bad = 0; DWORD end = GetTickCount() + 4000;
  while (GetTickCount() < end) {
    CONTEXT c; c.ContextFlags = CONTEXT_FULL; SuspendThread(t);
    if (GetThreadContext(t, &c) && in_spin) { n++;
      if (c.Rip < (ULONG_PTR)spin_begin || c.Rip > (ULONG_PTR)spin_end || c.Rbx != 0x1234567812345678ull) if (bad++ < 2) printf("rip %llx rbx %llx, code %p-%p\n", c.Rip, c.Rbx, spin_begin, spin_end); }
    ResumeThread(t); for (volatile int i = 0; i < 2000; i++); }
  stop = 1; WaitForSingleObject(t, 1000); printf("%s context: %d of %d wrong\n", bad || !n ? "FAIL" : "PASS", bad, n); return bad != 0;
}
/* 2: a loop that rewrites the next instruction of its own body; the sum must be right */
static const unsigned char loop_code[] = { 0x53,0x31,0xdb, 0x89,0x0d,1,0,0,0, 0xb8,0,0,0,0, 0x01,0xc3, 0xff,0xc9, 0x75,0xef, 0x89,0xd8,0x5b,0xc3 };
static int selfmod(int image) {
  unsigned char *p = page(image, 0); int bad = 0, first = -1; memcpy(p, loop_code, sizeof loop_code);
  for (int r = 0; r < 200; r++) { int s = ((int (*)(int))p)(100); if (s != 5050) { if (!bad++) { first = r; printf("round %d: %d, expected 5050\n", r, s); } } }
  printf("%s selfmod %s: %d of 200 wrong\n", bad ? "FAIL" : "PASS", image ? "image" : "private", bad); return bad != 0;
}
/* 3: page A becomes special first, then page B rewrites itself */
static int twopages(int image) {
  unsigned char *a = page(image, 0), *b = page(image, 1), *w = page(image, 0) + 0x800; int bad = 0;
  static const unsigned char f[] = { 0xb8,0,0,0,0,0xc3 }; memcpy(a, f, 6); memcpy(w, f, 6); memcpy(b, loop_code, sizeof loop_code);
  for (int i = 0; i < 3000; i++) { *(volatile int *)(a + 1) = i; if (((int (*)(void))a)() != i) bad++; }
  int bad_a = bad;
  for (int r = 0; r < 200; r++) { if (((int (*)(int))b)(100) != 5050) bad++; ((int (*)(void))w)(); }
  printf("%s twopages %s: page A %d wrong, page B %d of 200 wrong\n", bad ? "FAIL" : "PASS", image ? "image" : "private", bad_a, bad - bad_a); return bad != 0;
}
/* 4: one thread switches a function between two versions while another calls it */
static volatile LONG pre, post, calls; static unsigned char *fn;
static DWORD WINAPI writer(void *a) {
  unsigned s = 12345;
  for (LONG n = 1; !stop; n++) { pre = n; MemoryBarrier(); *(volatile int *)(fn + 4) = n & 1; MemoryBarrier(); post = n;
    LONG c = calls; while (calls - c < 3 && !stop) YieldProcessor(); s = s * 1103515245 + 12345; for (volatile unsigned i = 0; i < (s >> 16) % 3000; i++); }
  return 0;
}
static int race(int image) {
  fn = page(image, 0); static const unsigned char f[] = { 0x90,0x90,0x90,0xb8,0,0,0,0,0xc3 }; memcpy(fn, f, 9);
  HANDLE t = CreateThread(0, 0, writer, 0, 0, 0); DWORD end = GetTickCount() + 6000; int bad = 0, n = 0;
  while (GetTickCount() < end) for (int k = 0; k < 200; k++) { int x[4]; LONG a = post; MemoryBarrier(); __cpuid(x, 0); int r = ((int (*)(void))fn)(); MemoryBarrier(); LONG b = pre; calls++; if (a == b && a) { n++; if (r != (a & 1)) bad++; } }
  stop = 1; WaitForSingleObject(t, 1000); printf("%s race %s: %d stale of %d calls, %ld rewrites\n", bad || !n ? "FAIL" : "PASS", image ? "image" : "private", bad, n, post); return bad != 0;
}
/* 5: the page is special already, then a loop decodes the code right after itself and falls into it */
static int unpack(int image) {
  unsigned char *a = page(image, 0), *u = a + 0x400; int bad = 0, bad_loop = 0;
  static const unsigned char f[] = { 0xb8,0,0,0,0,0xc3 }; memcpy(a, f, 6);
  for (int i = 0; i < 3000; i++) { *(volatile int *)(a + 1) = i; if (((int (*)(void))a)() != i) bad++; }
  /* lea rdx,[rip+7]; mov ecx,5; L: xor byte [rdx+rcx],0x5a; dec ecx; jns L; <mov eax,imm; ret> xored */
  static const unsigned char stub[] = { 0x48,0x8d,0x15,13,0,0,0, 0xb9,5,0,0,0, 0x80,0x34,0x0a,0x5a, 0xff,0xc9, 0x79,0xf8 };
  for (int r = 1; r <= 300; r++) {
    unsigned char body[6] = { 0xb8,0,0,0,0,0xc3 }; memcpy(body + 1, &r, 4); memcpy(u, stub, sizeof stub);
    for (int i = 0; i < 6; i++) u[sizeof stub + i] = body[i] ^ 0x5a;
    if (((int (*)(void))u)() != r) bad++; }
  memcpy(a + 0x800, loop_code, sizeof loop_code);
  for (int r = 0; r < 100; r++) if (((int (*)(int))(a + 0x800))(100) != 5050) bad_loop++;
  printf("%s unpack %s: %d wrong, own loop %d of 100 wrong\n", bad || bad_loop ? "FAIL" : "PASS", image ? "image" : "private", bad, bad_loop); return bad || bad_loop;
}
/* 6: memory freed and allocated again behaves, and runs, like new memory */
static int again(void) {
  static const unsigned char f[] = { 0xb8,0,0,0,0,0xc3 }; int bad = 0, same = 0; LARGE_INTEGER q, t0, t1; QueryPerformanceFrequency(&q); double us[2] = { 0, 0 };
  unsigned char *old = 0;
  for (int n = 0; n < 12; n++) {
    unsigned char *p = VirtualAlloc(old, 0x100000, MEM_COMMIT|MEM_RESERVE, PAGE_EXECUTE_READWRITE); if (!p) p = VirtualAlloc(0, 0x100000, MEM_COMMIT|MEM_RESERVE, PAGE_EXECUTE_READWRITE);
    same += p == old; old = p; memcpy(p + 0x1000, loop_code, sizeof loop_code); memcpy(p, f, 6);
    static const unsigned char call[] = { 0x31,0xc0, 0xff,0xc0, 0xff,0xc9, 0x75,0xfa, 0xc3 }; memcpy(p + 0x2000, call, sizeof call);
    QueryPerformanceCounter(&t0); for (int k = 0; k < 20000; k++) if (((int (*)(int))(p + 0x2000))(20) != 20) bad++; QueryPerformanceCounter(&t1);
    us[n > 0] += (t1.QuadPart - t0.QuadPart) * 1e6 / q.QuadPart / 20000;
    for (int i = 0; i < 500; i++) { *(volatile int *)(p + 1) = i; if (((int (*)(void))p)() != i) bad++; }
    if (((int (*)(int))(p + 0x1000))(100) != 5050) bad++;
    VirtualFree(p, 0, MEM_RELEASE); }
  printf("%s again: %d wrong, same address %d of 11, call %.3f us new, %.3f us reused\n", bad ? "FAIL" : "PASS", bad, same, us[0], us[1] / 11); return bad != 0;
}
int main(int c, char **v) {
  AddVectoredExceptionHandler(1, veh); int image = c > 2 && !strcmp(v[2], "image"); setvbuf(stdout, 0, _IONBF, 0);
  if (c < 2) return 2;
  if (!strcmp(v[1], "context")) return context();
  if (!strcmp(v[1], "selfmod")) return selfmod(image);
  if (!strcmp(v[1], "twopages")) return twopages(image);
  if (!strcmp(v[1], "unpack")) return unpack(image);
  if (!strcmp(v[1], "again")) return again();
  return race(image);
}
