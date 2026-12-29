// xchg on memory at every alignment: result, neighbours, flags, register aliasing, page crossing, faults, threads, time.
// x86_64-w64-mingw32-gcc -O1 -o split_xchg.exe split_xchg.c
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static int bad;
#define CHECK(c, ...) do { if (!(c)) { if (bad++ < 20) { printf("FAIL " __VA_ARGS__); puts(""); } } } while (0)

static uint64_t rnd(void) { static uint64_t s = 88172645463325252ULL; s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s; }

static uint64_t swap(int size, void *p, uint64_t v, int *flags_ok) {
  uint64_t f0, f1;
  // the flags set by the cmp must survive the xchg
#define X(T) __asm__ volatile("cmpq %5, %4\n pushfq\n popq %1\n cmpq %5, %4\n xchg %0, %3\n pushfq\n popq %2" \
  : "+r"(T), "=&r"(f0), "=&r"(f1), "+m"(*(T##_t *)p) : "r"(v), "r"(rnd()) : "cc")
  typedef uint64_t q_t; typedef uint32_t d_t; typedef uint16_t w_t; typedef uint8_t b_t;
  q_t q = v; d_t d = v; w_t w = v; b_t b = v; uint64_t r;
  if (size == 8) { X(q); r = q; } else if (size == 4) { X(d); r = d; } else if (size == 2) { X(w); r = w; } else { X(b); r = b; }
  *flags_ok = (f0 & 0x8d5) == (f1 & 0x8d5);
  return r;
}

static void one(uint8_t *mem, int off, int size) {
  uint8_t ref[8192]; int fl; uint64_t v = rnd(), old = 0;
  for (int i = off - 32; i < off + 40; i++) mem[i] = (uint8_t)rnd();
  memcpy(ref, mem, 8192);
  memcpy(&old, mem + off, size);
  memcpy(ref + off, &v, size);
  uint64_t got = swap(size, mem + off, v, &fl);
  CHECK(got == old, "size %d off %d: got %llx want %llx", size, off, got, old);
  CHECK(!memcmp(ref, mem, 8192), "size %d off %d: memory", size, off);
  CHECK(fl, "size %d off %d: flags", size, off);
}

// address and value in the same register, and the upper half of a 64-bit register cleared by a 32-bit xchg
static void alias(uint8_t *mem, int off) {
  uint64_t a = (uint64_t)(mem + off), r = a, old = rnd(), now;
  memcpy(mem + off, &old, 8);
  __asm__ volatile("xchgq %0, (%0)" : "+r"(r) : : "memory");
  memcpy(&now, mem + off, 8);
  CHECK(r == old && now == a, "alias64 off %d", off);
  r = a; memcpy(mem + off, &old, 8);
  __asm__ volatile("xchgl %k0, (%0)" : "+r"(r) : : "memory");
  uint32_t n32; memcpy(&n32, mem + off, 4);
  CHECK(r == (uint32_t)old && n32 == (uint32_t)a, "alias32 off %d", off);
  r = a; memcpy(mem + off, &old, 8);
  __asm__ volatile("xchgw %w0, (%0)" : "+r"(r) : : "memory");
  uint16_t n16; memcpy(&n16, mem + off, 2);
  CHECK(r == ((a & ~0xffffULL) | (uint16_t)old) && n16 == (uint16_t)a, "alias16 off %d", off);
}

static volatile LONG faults; static uint8_t *guarded; static uint64_t seen;
static LONG CALLBACK handler(EXCEPTION_POINTERS *e) {
  if (e->ExceptionRecord->ExceptionCode != EXCEPTION_ACCESS_VIOLATION) return EXCEPTION_CONTINUE_SEARCH;
  DWORD o; faults++; seen = e->ContextRecord->Rbx;
  VirtualProtect(guarded, 8192, PAGE_READWRITE, &o);
  return EXCEPTION_CONTINUE_EXECUTION;
}
static void fault(int off, int first, int second) {
  DWORD o; uint64_t v = rnd(), r = v, old = rnd(), now;
  memcpy(guarded + off, &old, 8); faults = 0;
  VirtualProtect(guarded, 4096, first, &o); VirtualProtect(guarded + 4096, 4096, second, &o);
  // The value is set in another block: FEX drops a move into a register that the xchg overwrites, at any alignment, and a
  // handler then sees the older value.
  __asm__ volatile("jmp 1f\n 1: xchgq %0, (%1)" : "+b"(r) : "S"(guarded + off) : "memory");
  memcpy(&now, guarded + off, 8);
  CHECK(faults == 1 && seen == v && r == old && now == v, "fault off %d prot %x/%x: faults %ld reg %d old %d new %d", off, first, second, faults, seen == v, r == old, now == v);
}

// threads trade tokens; each byte lane is swapped atomically, so per half no value is lost or invented
#define N 300000
static uint8_t *shared; static uint64_t sum[4]; static int soff, ssize;
static DWORD WINAPI trade(void *arg) {
  int id = (int)(intptr_t)arg; uint64_t s = 0;
  int lo = 8 - (soff & 7); if (ssize == 4) lo = 4 - (soff & 3);
  uint64_t lm = (1ULL << (8 * lo)) - 1;
  for (int i = 0; i < N; i++) {
    uint64_t v = (uint64_t)(i * 4 + id) * 0x9E3779B97F4A7C15ULL, r = v;
    if (ssize == 4) { v = (uint32_t)v; uint32_t d = v; __asm__ volatile("xchgl %0, (%1)" : "+r"(d) : "r"(shared + soff) : "memory"); r = d; }
    else __asm__ volatile("xchgq %0, (%1)" : "+r"(r) : "r"(shared + soff) : "memory");
    // put in minus taken out, kept apart for the two halves
    s += ((v & lm) - (r & lm)) + 0x100000000000003ULL * ((v >> (8 * lo)) - (r >> (8 * lo)));
    if (!(i & 7)) __asm__ volatile("lock incb (%0)\n lock incb (%1)" : : "r"(shared + soff - 1), "r"(shared + soff + ssize) : "memory");
  }
  sum[id] = s; return 0;
}
static void threads(int off, int size) {
  HANDLE h[4]; soff = off; ssize = size; memset(shared + off - 8, 0, 32);
  for (int i = 0; i < 4; i++) h[i] = CreateThread(0, 0, trade, (void *)(intptr_t)i, 0, 0);
  WaitForMultipleObjects(4, h, TRUE, INFINITE);
  int lo = size == 4 ? 4 - (off & 3) : 8 - (off & 7); uint64_t lm = (1ULL << (8 * lo)) - 1, end = 0;
  memcpy(&end, shared + off, size);
  uint64_t t = sum[0] + sum[1] + sum[2] + sum[3], want = (end & lm) + 0x100000000000003ULL * (end >> (8 * lo));
  uint8_t n = (uint8_t)(4 * ((N + 7) / 8));
  CHECK(t == want, "threads size %d off %d: values lost", size, off);
  CHECK(shared[off - 1] == n && shared[off + size] == n, "threads size %d off %d: neighbours lost", size, off);
}

static double cost(uint8_t *p, int n) {
  LARGE_INTEGER a, b, f; uint64_t v = 1; QueryPerformanceFrequency(&f); QueryPerformanceCounter(&a);
  for (int i = 0; i < n; i++) __asm__ volatile("xchgq %0, (%1)" : "+r"(v) : "r"(p) : "memory");
  QueryPerformanceCounter(&b); return (b.QuadPart - a.QuadPart) * 1e9 / f.QuadPart / n;
}

int main(void) {
  uint8_t *m = VirtualAlloc(0, 8192, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
  guarded = VirtualAlloc(0, 8192, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE); shared = m;
  for (int k = 0; k < 40; k++) for (int size = 1; size <= 8; size *= 2) for (int o = 0; o < 80; o++) one(m, 1024 + o, size);
  for (int k = 0; k < 20; k++) for (int size = 2; size <= 8; size *= 2) for (int o = 4096 - 9; o < 4100; o++) one(m, o, size);
  for (int o = 0; o < 64; o++) alias(m, 2048 + o);
  printf("values: %d errors\n", bad); fflush(stdout);
  AddVectoredExceptionHandler(1, handler);
  int prots[] = {PAGE_READONLY, PAGE_NOACCESS};
  for (int i = 0; i < 2; i++) { fault(1024, prots[i], PAGE_READWRITE); fault(1024 + 11, prots[i], PAGE_READWRITE); }
  printf("faults: %d errors\n", bad); fflush(stdout);
  int before = bad;
  for (int i = 0; i < 2; i++) { fault(4093, prots[i], PAGE_READWRITE); fault(4093, PAGE_READWRITE, prots[i]); }
  printf("faults across pages: %d errors\n", bad - before); fflush(stdout);
  for (int o = 9; o < 16; o++) threads(3072 + o, 8);
  for (int o = 13; o < 16; o++) threads(3072 + o, 4);
  printf("threads: %d errors\n", bad); fflush(stdout);
  LARGE_INTEGER w0, w1, wf; uint16_t w = 1; QueryPerformanceFrequency(&wf); QueryPerformanceCounter(&w0);
  for (int i = 0; i < 50000; i++) __asm__ volatile("xchgw %0, (%1)" : "+r"(w) : "r"(m + 79) : "memory");
  QueryPerformanceCounter(&w1); printf("ns: split 16-bit %.1f\n", (w1.QuadPart - w0.QuadPart) * 1e9 / wf.QuadPart / 50000);
  double al = cost(m + 64, 20000000), in = cost(m + 65, 20000000), sp = cost(m + 64 + 11, 50000);
  printf("ns: aligned %.1f, inside 16 bytes %.1f, split %.1f, across pages %.1f\n", al, in, sp, cost(m + 4093, 20000));
  return bad != 0;
}
