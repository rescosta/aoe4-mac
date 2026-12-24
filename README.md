# Age of Empires IV on Apple Silicon Macs

[![check](https://github.com/Coderunner07/aoe4-mac/actions/workflows/check.yml/badge.svg)](https://github.com/Coderunner07/aoe4-mac/actions/workflows/check.yml)

Scripts and patches that run the Steam version of Age of Empires IV on an Apple Silicon Mac at about 60 FPS on lowest
graphics. Set up in November 2026 and measured on one machine only: a MacBook Air M5 (16 GB, macOS 27). You need your
own copy of the game. Unofficial: not affiliated with Microsoft, Relic, Valve, Bridgeplay or MetalSharp.

Everything is installed under `~/wine-patch`. Read "Security notes" before running anything.

## Requirements

- An Apple Silicon Mac. Only a MacBook Air M5 with 16 GB and macOS 27 has been tested.
- [Steam for Mac](https://store.steampowered.com/about/), Bridgeplay, and your own copy of Age of Empires IV on Steam.
- `python3` (comes with Apple's Command Line Tools: `xcode-select --install`).

## Install

```bash
git clone https://github.com/Coderunner07/aoe4-mac.git
cd aoe4-mac
```

1. Install Steam for Mac and Bridgeplay, install AoE IV in Steam, and let Bridgeplay run it once.
2. `./setup.sh`: downloads and verifies MetalSharp 5.0 (sha256 `a6298e15…5889`), makes `app-live`, installs the
   patched FEX, creates the prefix, puts the Steam bridge files in place and installs the Steam tool. Safe to re-run.
3. `steam-tool/map-aoe4.sh`: quits Steam, backs up `config.vdf` to `~/wine-patch/metalsharp/config-backups/`, maps only AoE IV, starts Steam.
   (`map-aoe4.sh undo` goes back to Bridgeplay's default.)
4. Optional: `scripts/net-fix.sh`. It turns off certificate *revocation* checks for WinINet/WinHTTP inside this prefix
   only (see "Security notes"). Without it the game's online session may drop. `net-fix.sh undo` reverts it.
5. Press Play in Steam. The first launch runs Steam's install scripts through Bridgeplay's WineCX tool, which is
   expected.

## What this is

Age of Empires IV (Steam app 1466860) runs from **Steam for Mac** through **Bridgeplay**, but instead of Bridgeplay's
x86 Wine under Rosetta it uses a separate Steam compatibility tool, `bridgeplay-proton-metalsharp-fex`, that runs:

- **MetalSharp-Wine 5.0**: native ARM64 Wine 11.20 with FEX for x86 code and Mullion (DXMT fork) for Direct3D 12 on
  Metal. Third-party, Developer ID signed and notarized: https://github.com/metalsharp/MetalSharp-Wine
- **A patched FEX** (`fex/bin/libarm64ecfex-aoe4.dll`): MetalSharp's FEX plus the AoE IV fixes from
  https://github.com/tarikbc/ageofempires-android (commit in `fex/ageofempires-android-commit.txt`).
- **MetalSharp's native Steam bridge** (`lsteamclient` → Mac `steamclient.dylib`), started by `msbridge.exe`, so the
  game talks to Steam for Mac directly. No Windows Steam login is needed.

Only AoE IV is mapped to this tool. Every other game keeps its Bridgeplay runner.

### Why

AoE IV's anti-tamper layer (Relic's "Aegis") raises about 15,000–45,000 deliberate illegal-instruction exceptions per
second and runs some code one instruction at a time from a self-rewritten buffer. Under Rosetta each trap costs about
14–16 µs (Rosetta's own signal path, not fixable from Wine), so the main thread was CPU-starved. With patched FEX a trap
costs 0.53 µs, and the self-modifying code is cached instead of recompiled. The game itself is never modified.

| Measure | Bridgeplay WineCX + Rosetta (best) | MetalSharp + patched FEX |
|---|---|---|
| Trap cost (tests/exbench, 1 thread / 4 threads) | 14–16 µs / 26–35 µs | 0.53 µs / 1.7 µs |
| In-game FPS | 12–14 avg at 960x600, lowest | ~58 avg at 1710x1074 (HUD 59–66); 47.9 avg / 39.7 worst over 49 min at higher graphics |
| Launch to main menu | ~58 s at best | ~35–50 s |
| Match load | 78–120 s | ~45 s |

The ~58 FPS figure is at lowest graphics with v-sync on, on a 60 Hz panel.

## Layout on disk

| Path | What |
|---|---|
| `~/wine-patch/metalsharp/app/MetalSharp-Wine.app` | MetalSharp 5.0 as downloaded (untouched) |
| `~/wine-patch/metalsharp/app-live/MetalSharp-Wine.app` | copy-on-write clone with the patched FEX in `Contents/lib/wine/aarch64-windows/libarm64ecfex.dll`, which Steam runs |
| `~/wine-patch/metalsharp/pfx` | Wine prefix: game settings in `drive_c/users/<you>/Documents/My Games/Age of Empires IV`, `drive_c/WineForge/{msbridge.exe,NativeSteam/steamclient*.dll}`, the patched FEX also in `windows/system32` |
| `~/wine-patch/metalsharp/extra.env` | extra variables read by the tool at each launch (`FEX_EXP_SKIP_CALLRET_RESET=1`) |
| `~/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex/` | the Steam tool (`run`, `*.vdf`) |
| `~/Library/Application Support/Steam/config/config.vdf` | `CompatToolMapping` entry `"1466860"` → the tool |
| `~/Library/Application Support/Steam/steamapps/compatdata/1466860/metalsharp-run.log` | the tool's launch log |
| game files | the normal Steam library (`steamapps/common/Age of Empires IV`): the only copy |

## How the Steam tool works (`steam-tool/run`)

- Steam calls `run <verb> <exe> [args]` with `STEAM_COMPAT_*` variables. Bridgeplay's hook in Steam only hands launches
  to tools whose **name starts with `bridgeplay-proton`**. Any other name fails with "OS Error 260".
- `verb=run` (install-script helpers such as `legacycompat/iscriptevaluator.exe`) is passed to
  `bridgeplay-proton-winecx-11.17/run`, because those helpers need Bridgeplay's x86-Wine Steam bridge files.
- `verb=waitforexitandrun` (the game) runs `wine C:\WineForge\msbridge.exe Z:\…\RelicCardinal.exe` with
  `WINEFORGE_STEAM_BRIDGE=1`, `WINEDLLOVERRIDES=wbemprox=d` (skips the WMI "Free RAM Check" stall),
  `MTL_HUD_ENABLED=1`, and `MULLION_CONFIG=dxgi.forceSDR=True` (HDR output renders black).
- `msbridge.exe` (`steam-bridge/msbridge.c`, a native ARM64 Windows program) writes
  `HKCU\Software\Valve\Steam\ActiveProcess` (pid, `SteamClientDll64` = `C:\WineForge\NativeSteam\steamclient64.dll`),
  shows a hidden "Steam" window, starts the game and returns its exit code. MetalSharp's ntdll then redirects that
  steamclient64.dll's exports to `lsteamclient`, which loads the Mac `steamclient.dylib` from
  `STEAM_COMPAT_CLIENT_INSTALL_PATH`.
- After the game exits, `wineserver -k`, because MetalSharp's wineserver never exits by itself and Steam would show the
  game as still running.

## The FEX patches (`fex/patches`, against MetalSharp's FEX `6f23d9e`)

| Patch | Content |
|---|---|
| 0001 | local macOS build fixes (`Scripts/NeedDisabledSVE.py` without `/proc`, quoted CMake `STRIP` argument) |
| 0002 | ageofempires-android patches 0004, 0006, 0007, 0010, 0012, 0013, 0014, 0015, 0016, 0017 |
| 0003 | fast-trap/fast-raise switches evaluated lazily: the DLL's C++ static constructors do not run under MetalSharp, which had silently left 0017 off |
| 0004 | ageofempires-android 0009 (off unless `FEX_EXP_SKIP_CALLRET_RESET=1`) and runtime 0020 (volatile code pages) |
| 0005 | removes temporary debug log lines |

What the important ones do (details in the Android repo's `docs/how-it-works/`):
- **0017:** guest exceptions without a host trap (4.8 → 0.53 µs per trap).
- **0006:** raw x64 `syscall` keeps rdx/r10 like hardware. Without it the protection corrupts a socket handle about 55 s
  after start (`errno=10038`, "Disconnected").
- **0007:** export thunks pass the protection's hook check.
- **0012–0014 and 0020:** cache the protection's self-modifying code instead of recompiling it (stutter).
- **0010:** fast `NtContinue`.

Build it:
```bash
git clone --depth 60 --branch source/fex --recurse-submodules --shallow-submodules https://github.com/metalsharp/MetalSharp-Wine.git fex
cd fex && git checkout 6f23d9e && git am /path/to/aoe4-mac/fex/patches/*.patch
# needs: brew install cmake ninja nasm; llvm-mingw (arm64ec target) on PATH, see fex/build-fex.sh
```
`fex/build-fex.sh` expects the tree in `~/wine-patch/fexport/fex` and llvm-mingw in `~/wine-patch/build/toolchain`.
Install a build with `scripts/swap-fex.sh <dll>`, which refuses while the game runs.

**Gotcha:** MetalSharp ignores the registry value `HKLM\Software\Microsoft\Wow64\amd64` for picking the emulator and
always loads its built-in `libarm64ecfex.dll`. So always replace the file (in `app-live` and in the prefix's
`system32`), never only the registry value.

## Security notes

- **Prebuilt binaries.** `fex/bin/libarm64ecfex-aoe4.dll`, `steam-bridge/msbridge.exe` and `tests/exbench.exe` are
  unsigned local builds. `SHA256SUMS` detects damage, but it does not prove what they were built from. If you would
  rather not trust them, build them yourself from the patches and sources here.
- **`net-fix.sh` weakens a check.** Programs in this Wine prefix will no longer notice a revoked certificate. Encryption
  and normal certificate validation stay on, and macOS is not affected. Do not use this prefix for anything else.
- **Wine is not a sandbox.** Windows programs in the prefix can read and write your files as you.
- **`app-live` is modified.** Replacing its FEX DLL means that copy no longer matches MetalSharp's signed release. The
  untouched, verified copy stays in `app`.
- **`extra.env` is run as shell code** at each launch. Only put your own settings in it.
- **Never share `config.vdf` or its backups.** They can contain Steam login tokens.
- **Online play is at your own risk.** The game's files are not changed, but nobody has approved this setup.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| "OS Error 260" in Steam | the tool folder or its name in `compatibilitytool.vdf` does not start with `bridgeplay-proton` |
| "Disconnected" / `C00T01R-2X-01` at start, no `SteamAuth received ticket` in warnings.log | Steam's ticket service is stuck after a forced quit: restart Steam |
| Disconnects about 1 minute in, `errno=10038` / `SSL_ERROR_SYSCALL` in warnings.log | stock FEX in use (patch 0006 missing) or `net-fix.sh` not applied |
| Black screen after the accessibility page (HDR calibration) | `MULLION_CONFIG=dxgi.forceSDR=True` missing; also set `"hdr"` to `variantBool = false` in `configuration_system.lua` with the game closed |
| Picture offset or zoomed | fullscreen resolution mismatch: use windowed, or let the game pick the native mode |
| Steam still shows "running" after quitting | `wineserver -k` (the tool does it; check `metalsharp-run.log`) |
| Game hangs about 2 min at start, "Hang detected", no `Playfab Login` | Mac Steam session stuck after many forced kills: restart Steam |
| After a MetalSharp, Bridgeplay or Steam update it stops working | re-run `setup.sh`; check the tool folder still exists and the mapping is still in `config.vdf` |

Logs: `…/compatdata/1466860/metalsharp-run.log` (tool), `pfx/drive_c/users/<you>/Documents/My Games/Age of Empires IV/warnings.log`
(game; `Max/Avg … (fps=worst, avg)` after each match is the game's own frame-rate record).

## Measuring

- `tests/exbench.exe [iterations] [threads]`: cost of a vectored-handler-handled illegal instruction (`exbench.c`).
  Run it with the app-live `wine` and `WINEPREFIX=~/wine-patch/metalsharp/pfx`.
- `tests/sigbench.c`: bare SIGILL round trip under Rosetta, the floor for the old route.
- `scripts/live-profile.sh <label>`: 20 s look at a running match (threads, memory, `sample`).
- Game's own numbers: the `PerformanceRecorder::EndRecording` / `Max/Avg` lines in warnings.log after a match ends
  normally.

## Do not

- Patch or bypass the game's protection (Aegis) or anti-cheat. Everything here changes the emulator and Wine only.
- Use MetalSharp's bundled Goldberg Steam emulator (it bypasses Steam ownership checks).
- Run the separate Windows Steam (in the prefix) at the same time as a Steam for Mac launch. Both register as "the"
  Steam in the prefix.
- Replace a FEX DLL while the game runs (in-place overwrite of a loaded library can crash it); use `swap-fex.sh`.

## Legacy: Rosetta route patches (`legacy-rosetta-route/patches`)

Source patches for the x86 WineCX 11.17 runner (github.com/dappermint/winecx, branch wine1117), from before the ARM64
route. The setup above does not use them.
- `0001` + `0002`: thread-creation memory-lock stall (match load about 207 s to about 120 s).
- `0004`: lock-free SIGILL instruction read (handler lock contention 13 % → 1 % of the main thread).

## Optional: MetalSharp ntdll patch (`optional-metalsharp-ntdll/`)

Returns from syscalls into emulated code without a self-SIGUSR2 (4.84 → 3.44 µs per trap with stock FEX). It is not
needed with the patched FEX (traps no longer reach that path) and is **not installed**. `build-ms-ntdll.sh` builds
`ntdll.so` from MetalSharp's Wine `fd0fa90` with MetalSharp's `scripts/config.site`.

## Uninstall

```bash
steam-tool/map-aoe4.sh undo
rm -r "$HOME/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex"
```
Then optionally move `~/wine-patch/metalsharp` to the Trash. AoE IV goes back to Bridgeplay's default runner.

## Credits and licences

The scripts, `msbridge` and the tests are under the [MIT licence](LICENSE). The rest keeps its own licence:

- FEX patches are based on [FEX](https://github.com/FEX-Emu/FEX) (MIT), MetalSharp's fork of it, and
  [ageofempires-android](https://github.com/tarikbc/ageofempires-android) by Tarik Caramanico (MIT).
- The Wine `ntdll` patches are changes to Wine, under LGPL 2.1 or later.
- [MetalSharp-Wine](https://github.com/metalsharp/MetalSharp-Wine) is downloaded by `setup.sh`, not included here.

Their licence texts are in `LICENSES/`.
