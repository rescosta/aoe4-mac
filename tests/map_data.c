// Map every DLL of system32 as plain data (no SEC_IMAGE), as crash handlers and symbol readers do. Must not crash.
#include <windows.h>
#include <stdio.h>
int main(void) {
  WIN32_FIND_DATAA f; int n = 0; char p[MAX_PATH];
  HANDLE d = FindFirstFileA("C:\\windows\\system32\\*.dll", &f);
  if (d == INVALID_HANDLE_VALUE) return 2;
  do {
    snprintf(p, sizeof p, "C:\\windows\\system32\\%s", f.cFileName);
    HANDLE h = CreateFileA(p, GENERIC_READ, FILE_SHARE_READ, 0, OPEN_EXISTING, 0, 0);
    if (h == INVALID_HANDLE_VALUE) continue;
    HANDLE m = CreateFileMappingA(h, 0, PAGE_READONLY, 0, 0, 0);
    if (m) { void *v = MapViewOfFile(m, FILE_MAP_READ, 0, 0, 0); if (v) { n++; UnmapViewOfFile(v); } CloseHandle(m); }
    CloseHandle(h);
  } while (FindNextFileA(d, &f));
  printf("PASS mapped %d files as data\n", n);
  return 0;
}
