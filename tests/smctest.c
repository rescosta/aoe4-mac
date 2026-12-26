// Correctness test for self-modifying code, small leaf calls, exceptions and hardware breakpoints. Prints OK/FAIL per case.
// build: x86_64-w64-mingw32-gcc -O2 -o smctest.exe smctest.c   run: wine smctest.exe
#include <windows.h>
#include <stdio.h>
#include <string.h>
typedef int (*fn)(void);
static int bad;
static void check(const char *n, long long err){ printf("%-34s %s (%lld wrong)\n", n, err?"FAIL":"OK", err); if(err) bad=1; fflush(stdout);}
static void put_mov_ret(unsigned char*p,int v){ p[0]=0xB8; memcpy(p+1,&v,4); p[5]=0xC3; }
static volatile LONG ill, step; 
static LONG CALLBACK veh(EXCEPTION_POINTERS*e){
  if(e->ExceptionRecord->ExceptionCode==EXCEPTION_ILLEGAL_INSTRUCTION){ InterlockedIncrement(&ill); e->ContextRecord->Rip+=2; e->ContextRecord->Rax=0x55; return -1; }
  if(e->ExceptionRecord->ExceptionCode==EXCEPTION_SINGLE_STEP){ InterlockedIncrement(&step); e->ContextRecord->EFlags|=0x10000; return -1; }
  return 0; }
static DWORD WINAPI selfmod(void*a){ // each thread rewrites its own page
  unsigned char*p=VirtualAlloc(0,4096,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE); long long err=0;
  for(int i=0;i<60000;i++){ int v=i%7; put_mov_ret(p,v); if(((fn)p)()!=v) err++; }
  return (DWORD)err; }
static DWORD WINAPI illegal(void*a){ // ud2 (skipped by the handler) then ret, flags and registers must survive
  unsigned char*p=(unsigned char*)a; long long err=0; for(int i=0;i<40000;i++) if(((fn)p)()!=0x55) err++; return (DWORD)err; }
static long long run(LPTHREAD_START_ROUTINE f, void*a,int n){ HANDLE h[8]; long long s=0; for(int i=0;i<n;i++)h[i]=CreateThread(0,0,f,a,0,0);
  WaitForMultipleObjects(n,h,TRUE,INFINITE); for(int i=0;i<n;i++){DWORD c;GetExitCodeThread(h[i],&c); s+=c;} return s; }
__declspec(noinline) static int target(int x){ return x*3+1; }
int main(void){
  AddVectoredExceptionHandler(1,veh); DWORD old; long long err;
  check("rewrite, 1 thread",run(selfmod,0,1)); check("rewrite, 4 threads",run(selfmod,0,4));
  { // caller calls a tiny leaf; only the leaf changes
    unsigned char*p=VirtualAlloc(0,8192,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE); err=0;
    p[0]=0xE8; int rel=64-5; memcpy(p+1,&rel,4); p[5]=0x83;p[6]=0xC0;p[7]=1; p[8]=0xC3;
    for(int i=0;i<60000;i++){ int v=(i%5)*10; put_mov_ret(p+64,v); if(((fn)p)()!=v+1) err++; } check("leaf rewritten, RWX",err);
    err=0; for(int i=0;i<3000;i++){ int v=(i%5)*10; VirtualProtect(p,4096,PAGE_READWRITE,&old); put_mov_ret(p+64,v); VirtualProtect(p,4096,PAGE_EXECUTE_READ,&old);
      FlushInstructionCache(GetCurrentProcess(),p,4096); if(((fn)p)()!=v+1) err++; } check("leaf rewritten, protect RX/RW",err); }
  { // guest must see the protection it set, although the emulator traps writes
    unsigned char*p=VirtualAlloc(0,4096,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE); err=0; MEMORY_BASIC_INFORMATION m;
    for(int i=0;i<2000;i++){ put_mov_ret(p,i&3); ((fn)p)(); VirtualQuery(p,&m,sizeof m); if(m.Protect!=PAGE_EXECUTE_READWRITE) err++; } check("own protection reported",err); }
  { unsigned char*p=VirtualAlloc(0,4096,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE); p[0]=0x0F;p[1]=0x0B;p[2]=0xC3;
    ill=0; err=run(illegal,p,1); check("ud2 handled, 1 thread",err+(ill!=40000)); ill=0; err=run(illegal,p,4); check("ud2 handled, 4 threads",err+(ill!=160000)); }
  { // free and reallocate at the same address with other code
    err=0; void*want=0; for(int i=0;i<3000;i++){ unsigned char*p=VirtualAlloc(want,4096,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE); if(!p)p=VirtualAlloc(0,4096,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE);
      put_mov_ret(p,i); if(((fn)p)()!=i) err++; want=p; VirtualFree(p,0,MEM_RELEASE);} check("free and reallocate",err); }
  { // hardware breakpoint on rewritten code: set, hit, clear, not hit
    unsigned char*p=VirtualAlloc(0,4096,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE); err=0; CONTEXT c; 
    for(int i=0;i<200;i++){ put_mov_ret(p,i); ((fn)p)(); memset(&c,0,sizeof c); c.ContextFlags=CONTEXT_DEBUG_REGISTERS; c.Dr0=(DWORD64)p; c.Dr7=1; SetThreadContext(GetCurrentThread(),&c);
      step=0; if(((fn)p)()!=i) err++; if(step!=1) err++; c.Dr0=0;c.Dr7=0; c.ContextFlags=CONTEXT_DEBUG_REGISTERS; SetThreadContext(GetCurrentThread(),&c); step=0; if(((fn)p)()!=i||step) err++; }
    check("hardware breakpoint on/off",err); }
  printf("RESULT %s\n",bad?"FAIL":"PASS"); return bad; }
