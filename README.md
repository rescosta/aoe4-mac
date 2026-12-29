# Age of Empires IV on Apple Silicon Macs

Scripts and patches that run the Steam version of Age of Empires IV on an Apple Silicon Mac. This fork is
measured on an M2 Pro (see the results below). You need your own copy of the game. Unofficial: not affiliated with Microsoft, Relic, Valve, Bridgeplay or MetalSharp.

Everything is installed under `~/wine-patch`. Read "Security notes" before running anything.

**[Leia em português](README.pt-BR.md)**

## About this fork

Fork of [Coderunner07/aoe4-mac](https://github.com/Coderunner07/aoe4-mac), which created this setup and has its own measurements, on a MacBook Air M5. Changes:

- **MetalSharp-Wine 17.0** instead of 5.0, with the FEX patches ported to its FEX (`fex/patches`). An existing 5.0 setup
  is left alone; its settings and saves are copied.
- **Retina**, and clicks that land in the right place on MacBooks with a camera housing (`display/below-notch.c`).
- **Wine and Mullion fixes** on top of MetalSharp 17.0 (`wine/`, `mullion/`): less work for the processor and one repeated
  copy of the picture less per frame.
- `tests/smctest.c` checks self-modifying code, exceptions and hardware breakpoints.
- `scripts/build-local.sh` builds the FEX DLL and `msbridge.exe` from source, and `setup.sh` prefers those builds.
- `installer/` builds a DMG with a small app that checks the Mac, installs everything and can undo it.
- `setup.sh` downloads the two Steam client DLLs from Valve's update server and checks their SHA-256. `SteamSetup.exe`
  does not install them.
- No `python3` needed any more.
- `setup.sh` gives the prefix its own Documents folder instead of a link to the Mac's `~/Documents`.
- `map-aoe4.sh` only edits the `CompatToolMapping` block. It used to delete any entry with the game's app id elsewhere
  in `config.vdf`.

**Playable today.** On an M2 Pro (32 GB, macOS 27.2.1), 3024x1890, High:

| | 70% scale | 60% scale |
|---|---|---|
| First campaign mission, average / worst FPS | 41 to 43 / 34 to 35 | 53 to 61 / 42 to 44 (two matches, 1.5 and 3 minutes) |
| Online, 67 minutes, voice chat on | 35.6 / 26.4 | not measured |

Only the match of 1.5 minutes used v0.3.1 itself. The others used builds from the day before or the same day, with the same
graphics fix. The graphics chip is the limit on this Mac,
so the resolution scale is the option to change first. We have tested MetalSharp 17 only on this Mac: reports from others are
welcome.

How it got here, skirmish against the AI:

| | Bridgeplay + Rosetta | MetalSharp 5.0 + patched FEX | MetalSharp 17, stock | MetalSharp 17 + patched FEX |
|---|---|---|---|---|
| Trap cost, 1 / 4 threads | 21.3 / 53.4 µs | 0.61 / 3.2 µs | 2.2 / 20.5 µs | 0.77 / 2.6 µs |
| FPS, 3024x1890, High, 70% scale | not measured | about 26 | not measured | about 36 |

With Rosetta it was 14.5 FPS at 1280x800 and low graphics. The 26 and 36 FPS are short samples from the start of different
matches. One full 18-minute match with the game's limit at 30 averaged 30.0 FPS, worst 23.4.

### Retina and the camera housing

`setup.sh` turns on Wine's `RetinaMode` the first time, so the game sees the display's real pixels (`AOE4_RETINA=n
./setup.sh` to leave it off). Pick the highest resolution in the game: 3024x1890 on a 14" MacBook Pro. macOS moves a
full-screen window below the camera housing, 33 points shorter than the display Wine reported, so clicks were offset.
`below-notch` runs the game with the display in the mode that ends below the housing. The mode belongs to that process
only, so macOS restores the display when it ends, even if it is killed. `AOE4_BELOW_NOTCH=0` in `extra.env` turns it off.

The game has its own frame-rate limit (30, 60…) in the graphics options.

**Turn off dynamic training in the game's options.** On the M2 Pro it caused a short stall about every half second, which
grew from 50 to 90 ms over a 35-minute match. With it off, minutes 4 to 8 went from 57–106 slow frames a minute to 3–15
(one match each way).

## Known issues

**The game closed once during an online match with its voice chat on.** The cause is corrected and one long match with voice
chat on ran to the end, but the launcher still turns voice chat off to be safe.

- **Seen once:** 24 minutes into an online match, before the fix, inside the game's voice chat (`PartyWin.dll`).
- **Likely cause:** a Wine bug. After a pause fills the microphone buffer, the game is told to read past its end.
- **Voice chat off:** the launcher turns it off once for each player. On a new install this happens from the second start,
  because the game creates its options file the first time it runs.
  If you turn it on again, it stays on. `AOE4_KEEP_VOICE_CHAT=1` in `extra.env` skips this.
- **Fix:** `setup.sh` corrects our copy of MetalSharp's audio driver
  (`scripts/fix-audio.sh`; `--undo` restores the original). The source change is `audio/capture-overrun.patch`, under
  Wine's LGPL 2.1.
- **Tested:** one online match of 67 minutes with voice chat on and the microphone open, with no crash. It used the driver of
  [MetalSharp-Wine#380](https://github.com/metalsharp/MetalSharp-Wine/pull/380), which makes the same correction.

## Requirements

- An Apple Silicon Mac with macOS 27. Only a MacBook Air M5 (with MetalSharp 5.0) and an M2 Pro have been tested.
- [Steam for Mac](https://store.steampowered.com/about/), Bridgeplay, and your own copy of Age of Empires IV on Steam.

## Install with the DMG

1. Drag **AoE4 Mac** from `AoE4-Mac.dmg` to Applications and open it. It is not notarized, so macOS blocks it the first
   time: use **System Settings → Privacy & Security → Open Anyway**.
2. The app shows what is missing (Steam, a configured Bridgeplay, the game opened once, 12 GB free). Click **Install**.
   It downloads about 1.7 GB, and Steam quits and reopens at the end.
3. Press Play in Steam. **Undo** in the app goes back to Bridgeplay's default.

`./installer/build-dmg.sh` builds the DMG (needs Xcode).

## Install from the Terminal

```bash
git clone https://github.com/rescosta/aoe4-mac.git
cd aoe4-mac
```

1. Install Steam for Mac and Bridgeplay, install AoE IV in Steam, and let Bridgeplay run it once.
2. `./setup.sh`: downloads and verifies MetalSharp 17.0 (sha256 `58cf423a…e6a9`), makes `app-live`, installs the
   patched FEX, creates the prefix, puts the Steam bridge files in place and installs the Steam tool. Safe to re-run.
3. `steam-tool/map-aoe4.sh`: quits Steam, backs up `config.vdf` to `~/wine-patch/config-backups/`, maps only AoE IV, starts Steam.
   (`map-aoe4.sh undo` goes back to Bridgeplay's default.)
4. Optional: `scripts/net-fix.sh`. It turns off certificate *revocation* checks for WinINet/WinHTTP inside this prefix
   only (see "Security notes"). Without it the game's online session may drop. `net-fix.sh undo` reverts it.
5. Press Play in Steam. The first launch runs Steam's install scripts through Bridgeplay's WineCX tool, which is
   expected.

## What this is

Age of Empires IV (Steam app 1466860) runs from **Steam for Mac** through **Bridgeplay**, but instead of Bridgeplay's
x86 Wine under Rosetta it uses a separate Steam compatibility tool, `bridgeplay-proton-metalsharp-fex`, that runs:

- **MetalSharp-Wine 17.0**: native ARM64 Wine with FEX for x86 code and Mullion (DXMT fork) for Direct3D 12 on
  Metal. Third-party, Developer ID signed and notarized: https://github.com/metalsharp/MetalSharp-Wine
- **A patched FEX** (`fex/bin/libarm64ecfex-aoe4.dll`): MetalSharp's FEX plus the AoE IV fixes from
  https://github.com/tarikbc/ageofempires-android (commit in `fex/ageofempires-android-commit.txt`).
- **MetalSharp's native Steam bridge** (`lsteamclient` → Mac `steamclient.dylib`), started by `msbridge.exe`, so the
  game talks to Steam for Mac directly. No Windows Steam login is needed.

Only AoE IV is mapped to this tool. Every other game keeps its Bridgeplay runner.

### Why

AoE IV's anti-tamper layer (Relic's "Aegis") raises thousands of deliberate illegal-instruction exceptions per
second (15,000 to 45,000, according to the original author) and runs some code one instruction at a time from a self-rewritten buffer. Under Rosetta each trap costs about
21 µs on the M2 Pro (Rosetta's own signal path, not fixable from Wine), so the main thread was CPU-starved. With patched FEX
a trap costs 0.77 µs, and the self-modifying code is cached instead of recompiled. The game itself is never modified.

## Layout on disk

| Path | What |
|---|---|
| `~/wine-patch/ms17/app/MetalSharp-Wine.app` | MetalSharp 17.0 as downloaded (untouched) |
| `~/wine-patch/ms17/app-live/MetalSharp-Wine.app` | copy-on-write clone with the patched FEX in `Contents/lib/wine/aarch64-windows/libarm64ecfex.dll`, which Steam runs |
| `~/wine-patch/ms17/pfx` | Wine prefix: game settings in `drive_c/users/<you>/Documents/My Games/Age of Empires IV`, `drive_c/WineForge/{msbridge.exe,NativeSteam/steamclient*.dll}`, the patched FEX also in `windows/system32` |
| `~/wine-patch/ms17/below-notch` | keeps the display below the camera housing while the game runs |
| `~/wine-patch/metalsharp/use-ms5` | optional empty file: the tool uses an earlier MetalSharp 5.0 setup while it exists (own saves) |
| `~/wine-patch/ms17/extra.env` | extra variables read by the tool at each launch (`FEX_EXP_SKIP_CALLRET_RESET=1`, `FEX_EXP_FASTRAISE=0`) |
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

## The FEX patches (`fex/patches`, against the FEX of MetalSharp 17, `469b4376`)

| Patch | Content |
|---|---|
| 0001 | ageofempires-android patches 0004, 0006, 0007, 0010, 0012, 0013, 0014, 0015, 0016, 0017 |
| 0002 | fast-raise switch evaluated lazily: the DLL's C++ static constructors do not run under MetalSharp |
| 0003 | ageofempires-android 0009 (off unless `FEX_EXP_SKIP_CALLRET_RESET=1`) and runtime 0020 (volatile code pages) |
| 0004 | local macOS build fixes (`Scripts/NeedDisabledSVE.py` without `/proc`, quoted CMake `STRIP` argument) |
| 0005 | ordinary code in the same memory as rewritten code is compiled whole again (it was very slow) |
| 0006 | DLLs opened as plain data are no longer read as if they were loaded |
| 0007 | fixes from a code review: code that rewrites itself, reused translations, registers read by other threads, freed memory |
| 0008 | A swap (`xchg`) that crosses 16 bytes no longer goes through an exception: about 8 ns instead of 4.5 to 4.9 µs (`tests/split_xchg.c`). Unravel Two does it more than 30,000 times a second while it loads: 40 s from the start of the game to the menu, 155 to 163 s before |

Patches 0006 and 0007 fix defects of this fork, not of MetalSharp. AoE IV never showed them. We found them by starting
another game, It Takes Two, which closed after 6 seconds, and by reviewing the code. `tests/map_data.c` and
`tests/review_checks.c` reproduce most of them. It Takes Two now starts, but we have not played it with this FEX, and only
AoE IV is mapped to this tool.

What differs from the 5.0 version of these patches:
- The fast-trap half of 0017 is gone: this FEX already has it from upstream ([FEX #6039](https://github.com/FEX-Emu/FEX/pull/6039)).
  The fast raise and the fast `NtContinue` are still needed.
- FEX now inlines tiny leaf functions. Their bytes are not covered by the content checks of 0012-0014 and 0020, so code
  that can be rewritten is never inlined.
- The caches of 0012-0014 and 0020 are skipped while the program has hardware breakpoints set, and blocks with inline
  self-modifying-code checks are not shared between addresses.

What the important ones do (details in the Android repo's `docs/how-it-works/`):
- **0017:** guest exceptions without a host trap.
- **0006:** raw x64 `syscall` keeps rdx/r10 like hardware. Without it the protection corrupts a socket handle about 55 s
  after start (`errno=10038`, "Disconnected").
- **0007:** export thunks pass the protection's hook check.
- **0012–0014 and 0020:** cache the protection's self-modifying code instead of recompiling it (stutter).
- **0010:** fast `NtContinue`.

Build it:
`scripts/build-local.sh` fetches the exact FEX commit and llvm-mingw, applies the patches and builds into
`~/wine-patch/ms17/out`, which `setup.sh` prefers over the prebuilt files. Needs `brew install cmake ninja nasm`.
Install a build with `scripts/swap-fex.sh <dll>`, which refuses while the game runs.

**Gotcha:** MetalSharp ignores the registry value `HKLM\Software\Microsoft\Wow64\amd64` for picking the emulator and
always loads its built-in `libarm64ecfex.dll`. So always replace the file (in `app-live` and in the prefix's
`system32`), never only the registry value.

## Security notes

- **Prebuilt binaries.** `fex/bin/libarm64ecfex-aoe4.dll`, `wine/bin/*`, `mullion/bin/mullion.tar.xz`,
  `steam-bridge/msbridge.exe`, `display/bin/below-notch` and `tests/exbench.exe` are unsigned local builds. `SHA256SUMS` detects damage, but it does not prove what they were built from. If you would
  rather not trust them, `scripts/build-local.sh` builds FEX, `msbridge.exe` and `below-notch` here. The Wine files
  have no build script in this project: apply `wine/*.patch` to MetalSharp's `source/wine` branch and build Wine from it. For
  Mullion see `mullion/README.md`.
- **`net-fix.sh` weakens a check.** Programs in this Wine prefix will no longer notice a revoked certificate. Encryption
  and normal certificate validation stay on, and macOS is not affected. Do not use this prefix for anything else.
- **Wine is not a sandbox.** Windows programs in the prefix can read and write your files as you.
- **`app-live` is modified.** Its FEX DLL, Mullion, `ntdll.so`, `wineserver` and audio driver are replaced, so that copy no longer matches MetalSharp's signed release. The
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
| Clicks or picture offset | fullscreen resolution mismatch: pick the highest resolution in the list, or use windowed mode |
| Steam still shows "running" after quitting | `wineserver -k` (the tool does it; check `metalsharp-run.log`) |
| Game hangs about 2 min at start, "Hang detected", no `Playfab Login` | Mac Steam session stuck after many forced kills: restart Steam |
| After a MetalSharp, Bridgeplay or Steam update it stops working | re-run `setup.sh`; check the tool folder still exists and the mapping is still in `config.vdf` |

Logs: `…/compatdata/1466860/metalsharp-run.log` (tool), `pfx/drive_c/users/<you>/Documents/My Games/Age of Empires IV/warnings.log`
(game; `Max/Avg … (fps=worst, avg)` after each match is the game's own frame-rate record).

## Measuring

- `tests/exbench.exe [iterations] [threads]`: cost of a vectored-handler-handled illegal instruction (`exbench.c`).
  Run it with the app-live `wine` and `WINEPREFIX=~/wine-patch/ms17/pfx`.
- `tests/smctest.c`: correctness of rewritten code, exceptions, reported page protection and hardware breakpoints.
- `tests/smc_rewrite.c`: correctness and cost of code that keeps being rewritten.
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

## Wine fixes (`wine/`)

`setup.sh` puts our builds of Wine's `ntdll.so` and `wineserver` in `app-live` (`scripts/fix-wine.sh`; `--undo` restores the
originals).

**`wineserver`, new in v0.3.1.** A program with an idle timer kept itself and `wineserver` busy for nothing, about half a core
each. Wine fixed it on December 14 (commit `7a89cb87c7`, by Piotr Caban), after the version MetalSharp 17.0 is based on. AoE IV
has the problem all the time, even in the menu. First two minutes of the first campaign mission, medians:

| | Before | After |
|---|---|---|
| `wineserver` | 42 to 43% of a core | 2% |
| Game, all threads | 287 to 292% | 229% |

The "after" session used a small change of ours in `ntdll.dll` that avoids the same overflow. With v0.3.1 as
released, a session of a minute and a half: `wineserver` at 3%. FPS did not change, because the graphics chip is the limit on this Mac.

**`ntdll.so`.**
Returning to emulated code no longer needs a signal, which is slow on macOS, and the x86 flags PF, AF and DF are kept
when a thread is suspended. Both files are
MetalSharp 17.0's Wine (branch `source/wine`, commit `dd674e6`) plus `wine/*.patch`.

- With this repository's FEX, 4 threads: 2.4 to 1.6 µs per exception. One thread does not change (0.54 and 0.53 µs).
- With the smaller FEX change proposed to MetalSharp, a pause of about 4 s after the mission starts appeared in 3 of 3
  matches with the original Wine and in none of 2 with this fix. It does not raise the FPS.
- With everything in v0.3.0, started from Steam through Bridgeplay on the M2 Pro (3024x1890, High, 70% scale, limit 60):
  3.5 minutes of the first campaign mission averaged 43 FPS, worst 35.5, with no long pause. One online match of about
  40 minutes, with voice chat off, ran to the end: 33.6 FPS on average, about 39 at the start and 28 near the end.

## Mullion (`mullion/`)

`setup.sh` puts a newer Mullion in `app-live` (`scripts/fix-mullion.sh`; `--undo` restores the original). AoE IV asks twice per
frame for the same smoothed copy of the picture, and our change skips the second. It gives about 1 FPS. The first start
prepares the shaders again, so expect short stalls in the first minutes.

## Proposed to MetalSharp and Mullion

Age of Empires IV is the test case: it raises thousands of exceptions per second and keeps rewriting its own code. We
loaded its first campaign mission more than 20 times to find which fixes it needs, and played five sessions with them.

- Wine: [#371](https://github.com/metalsharp/MetalSharp-Wine/pull/371) and
  [#390](https://github.com/metalsharp/MetalSharp-Wine/pull/390)
- Mullion: [dttdrv/mullion#809](https://github.com/dttdrv/mullion/pull/809)
- FEX: [#373](https://github.com/metalsharp/MetalSharp-Wine/pull/373),
  [#374](https://github.com/metalsharp/MetalSharp-Wine/pull/374) and the plan in
  [#372](https://github.com/metalsharp/MetalSharp-Wine/issues/372)

This repository keeps its own copies until a MetalSharp release has them.

## Uninstall

```bash
steam-tool/map-aoe4.sh undo
rm -r "$HOME/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex"
```
Then optionally move `~/wine-patch/ms17` to the Trash (it holds the game's settings and local saves). AoE IV goes back to Bridgeplay's default runner.

## Thanks

Almost everything here rests on other people's work:

- **Coderunner07**, who created [aoe4-mac](https://github.com/Coderunner07/aoe4-mac) and showed the game could run this way
- **Tarik Caramanico**, author of the FEX fixes in [ageofempires-android](https://github.com/tarikbc/ageofempires-android)
- The [MetalSharp](https://github.com/metalsharp/MetalSharp-Wine) team, for Wine on Apple Silicon
- **dttdrv** and the [Mullion](https://github.com/dttdrv/mullion) contributors, for Direct3D 12 on Metal
- **Ryan Houdek** and the [FEX](https://github.com/FEX-Emu/FEX) team, for the x86 translator
- [Bridgeplay](https://github.com/raymondchins/Bridgeplay) and [NotProton](https://github.com/NotProtonNot/NotProton), which connect Steam for Mac to Windows games
- The [Wine](https://www.winehq.org) project, the base of it all

## Credits and licences

The scripts, `msbridge` and the tests are under the [MIT licence](LICENSE). The rest keeps its own licence:

- FEX patches are based on [FEX](https://github.com/FEX-Emu/FEX) (MIT), MetalSharp's fork of it, and
  [ageofempires-android](https://github.com/tarikbc/ageofempires-android) by Tarik Caramanico (MIT).
- The Wine patches are changes to Wine, under LGPL 2.1 or later. The timer fix is by Piotr Caban.
- [Mullion](https://github.com/dttdrv/mullion) is under LGPL 2.1 or later and includes DXMT and LLVM code.
- [MetalSharp-Wine](https://github.com/metalsharp/MetalSharp-Wine) is downloaded by `setup.sh`, not included here.

Their licence texts are in `LICENSES/`.
