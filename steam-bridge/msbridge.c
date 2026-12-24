/*
 * msbridge.exe - Proton-style Steam launcher for MetalSharp-Wine (ARM64 Wine + FEX) under Bridgeplay.
 *
 * Mac Steam starts a game through a compatibility tool. Windows games find the Steam client through
 * HKCU\Software\Valve\Steam\ActiveProcess; with WINEFORGE_STEAM_BRIDGE=1 MetalSharp's ntdll forwards the exports
 * of the steamclient64.dll named there to lsteamclient.dll, which loads the native macOS steamclient.dylib from
 * STEAM_COMPAT_CLIENT_INSTALL_PATH. This program does what Proton's steam.exe does before a game starts: it
 * registers itself as the running Steam process, points the client DLL paths at C:\WineForge\NativeSteam\
 * (MetalSharp's private client folder), shows the hidden "Steam" window some games look for, then runs the game's
 * command line and returns its exit code.
 *
 * usage: msbridge.exe <game.exe> [args...]
 * build: aarch64-w64-mingw32-gcc -O2 -municode -o msbridge.exe msbridge.c -ladvapi32 -luser32
 */
#include <windows.h>
#include <stdio.h>
#include <wchar.h>

static const WCHAR steam_dirW[] = L"C:\\WineForge\\NativeSteam\\";

static void set_steam_registry(void)
{
    DWORD pid = GetCurrentProcessId();
    WCHAR path64[MAX_PATH], path32[MAX_PATH];
    const WCHAR universe[] = L"Public";

    swprintf(path64, MAX_PATH, L"%lssteamclient64.dll", steam_dirW);
    swprintf(path32, MAX_PATH, L"%lssteamclient.dll", steam_dirW);
    RegSetKeyValueW(HKEY_CURRENT_USER, L"Software\\Valve\\Steam\\ActiveProcess", L"pid", REG_DWORD, &pid, sizeof(pid));
    RegSetKeyValueW(HKEY_CURRENT_USER, L"Software\\Valve\\Steam\\ActiveProcess", L"SteamClientDll64", REG_SZ,
                    path64, (DWORD)((wcslen(path64) + 1) * sizeof(WCHAR)));
    RegSetKeyValueW(HKEY_CURRENT_USER, L"Software\\Valve\\Steam\\ActiveProcess", L"SteamClientDll", REG_SZ,
                    path32, (DWORD)((wcslen(path32) + 1) * sizeof(WCHAR)));
    RegSetKeyValueW(HKEY_CURRENT_USER, L"Software\\Valve\\Steam\\ActiveProcess", L"Universe", REG_SZ,
                    universe, sizeof(universe));
    RegSetKeyValueW(HKEY_CURRENT_USER, L"Software\\Valve\\Steam", L"SteamPath", REG_SZ,
                    steam_dirW, sizeof(steam_dirW));
}

static DWORD WINAPI steam_window_thread(void *arg)
{
    WNDCLASSEXW wc = { sizeof(wc) };
    MSG msg;
    wc.lpfnWndProc = DefWindowProcW;
    wc.lpszClassName = L"vguiPopupWindow";
    RegisterClassExW(&wc);
    CreateWindowW(L"vguiPopupWindow", L"Steam", WS_POPUP, 40, 40, 400, 300, NULL, NULL, NULL, NULL);
    while (GetMessageW(&msg, NULL, 0, 0)) { TranslateMessage(&msg); DispatchMessageW(&msg); }
    return 0;
}

/* The command line after our own program name, exactly as given. */
static WCHAR *rest_of_command_line(void)
{
    WCHAR *p = GetCommandLineW();
    BOOL quoted = FALSE;
    while (*p && (quoted || (*p != ' ' && *p != '\t'))) { if (*p == '"') quoted = !quoted; p++; }
    while (*p == ' ' || *p == '\t') p++;
    return p;
}

int wmain(int argc, WCHAR **argv)
{
    STARTUPINFOW si = { sizeof(si) };
    PROCESS_INFORMATION pi;
    DWORD code = 1;
    WCHAR *cmdline;

    if (argc < 2) { fwprintf(stderr, L"usage: msbridge.exe <game.exe> [args...]\n"); return 2; }
    set_steam_registry();
    CreateThread(NULL, 0, steam_window_thread, NULL, 0, NULL);
    cmdline = _wcsdup(rest_of_command_line());
    if (!CreateProcessW(NULL, cmdline, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi))
    {
        fwprintf(stderr, L"msbridge: CreateProcess failed (%lu): %ls\n", GetLastError(), cmdline);
        return 1;
    }
    WaitForSingleObject(pi.hProcess, INFINITE);
    GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hProcess);
    CloseHandle(pi.hThread);
    return (int)code;
}
