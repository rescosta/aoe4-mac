# Bring to Mac: Windows games from Steam on Apple Silicon

Runs your own Windows games from **Steam for Mac**, for free and without Rosetta. You turn a game on once and then press
Play in Steam, as always. Unofficial: not affiliated with Valve, the owners of the games, Bridgeplay or MetalSharp.

**[Leia em português](README.pt-BR.md)**

Fork of [Coderunner07/aoe4-mac](https://github.com/Coderunner07/aoe4-mac), which showed that Age of Empires IV could run this
way and has its own measurements, on a MacBook Air M5.

## Games

Tested only on an M2 Pro (32 GB, macOS 27.2.1). Reports from other Macs are welcome.

| Game | State | What the recipe takes care of |
|---|---|---|
| Age of Empires IV | played, campaign | skips a memory check that stalls the start; turns the game's voice chat off once |
| Unravel Two | opens, 60 FPS; short test | the EA app |
| It Takes Two | starts; not played yet | shares the saves with Bridgeplay |

### Age of Empires IV, before and after

First campaign mission (Hastings), 3024x1890, High, 60% scale, two and a half to four minutes each:

| | Average FPS | Worst FPS |
|---|---|---|
| MetalSharp 18.0 as released | 47.2 | 40.4 |
| MetalSharp 18.0 with our Mullion (v0.4.0) | **51.9 and 54.3** | **45.3 and 44.8** |

One match of the first, after a warm-up one, and two of the second; the longer one gave 51.9.

Age of Empires IV is our test case because it is a hard one: it raises thousands of exceptions per second, rewrites its own code
and draws in HDR. We have loaded this mission dozens of times over several
sessions to find what slows it down. **Online matches have not been tested with this version yet**; with v0.3.1 one of 67
minutes ran to the end.

## Install

You need an Apple Silicon Mac with macOS 27, [Steam for Mac](https://store.steampowered.com/about/),
[Bridgeplay](https://github.com/raymondchins/Bridgeplay/releases/latest), 12 GB free, and the game installed in Steam and
**opened once through Bridgeplay**. It is fine if the game fails there: that first start installs what the game needs.

**With the DMG**

1. Drag **Bring to Mac** from `Bring-to-Mac.dmg` to Applications and open it. It is not notarized, so macOS blocks it the
   first time: use **System Settings → Privacy & Security → Open Anyway**.
2. The app shows what is missing. Click **Turn on** next to a game. The first time downloads about 1.6 GB, and Steam quits
   and reopens at the end.
3. Press Play in Steam. **Back to Bridgeplay** in the app undoes it.

**From the Terminal**

```bash
git clone https://github.com/rescosta/bring-to-mac.git && cd bring-to-mac
./setup.sh 1466860                  # the game's Steam app id; safe to run again
./steam-tool/map-game.sh 1466860    # quits and reopens Steam; add "undo" to go back to Bridgeplay
```

`./installer/build-dmg.sh` builds the DMG (needs Xcode).

**Coming from v0.4.0 or v0.4.1:** replace the app and click **Update** on one game; the Mullion is shared by all. The first launch may stutter while the
shaders are prepared again.

**Coming from v0.3.1 or earlier:** click **Update** next to each game. Settings, saves and your `.env` files are copied. The earlier setup stays in
`~/wine-patch/ms17`; delete that folder when you no longer need it. The first start prepares the graphics again, so expect
short stalls in the first minutes.

## How it works

Steam for Mac → Bridgeplay → MetalSharp-Wine → the game

| Part | What it does |
|---|---|
| [Bridgeplay](https://github.com/raymondchins/Bridgeplay) | makes Steam for Mac accept Windows games |
| [MetalSharp-Wine 18.0](https://github.com/metalsharp/MetalSharp-Wine) | native ARM64 Wine, with FEX for the game's x86 code. Downloaded from its own release and checked |
| Mullion, our build | Direct3D 10 to 12 on Metal, with one change: see [mullion/README.md](mullion/README.md) |
| `games/<appid>.game` | the recipe: what one game needs before it starts |
| `below-notch` | keeps the display below the camera housing while the game runs, so clicks land in the right place |

The games' files and their protection are not changed.

**What happened to our FEX, Wine and audio fixes?** They are in MetalSharp 18.0 now
([#371](https://github.com/metalsharp/MetalSharp-Wine/pull/371), [#373](https://github.com/metalsharp/MetalSharp-Wine/pull/373),
[#374](https://github.com/metalsharp/MetalSharp-Wine/pull/374), [#390](https://github.com/metalsharp/MetalSharp-Wine/pull/390),
[#396](https://github.com/metalsharp/MetalSharp-Wine/pull/396), [#398](https://github.com/metalsharp/MetalSharp-Wine/pull/398),
[#399](https://github.com/metalsharp/MetalSharp-Wine/pull/399)), so this project no longer carries copies. Two of our
Mullion changes, [#809](https://github.com/dttdrv/mullion/pull/809) and [#830](https://github.com/dttdrv/mullion/pull/830), have been in Mullion itself since 31 December 2026.

### Where things are

| Path | What |
|---|---|
| `~/wine-patch/ms18/app`, `app-live` | MetalSharp 18.0 as downloaded, and the copy with our Mullion that Steam runs |
| `~/wine-patch/ms18/pfx`, `prefixes/<appid>` | the Windows folder of AoE IV and of each other game, **with their settings and local saves** |
| `~/wine-patch/ms18/extra.env`, `games/<appid>.env` | optional: your own variables for AoE IV and for each other game. They run as shell code, so only put there what you understand |
| `~/wine-patch/config-backups` | copies of Steam's `config.vdf` from before each change |
| `~/wine-patch/save-backups` | a copy of It Takes Two's saves, from before they were shared |
| `…/steamapps/compatdata/<appid>/metalsharp-run.log` | the log of each start |

## Tips

- **More FPS in AoE IV:** the graphics chip is the limit on this Mac, so lower the resolution scale first. Turn off **dynamic
  training** in the game's options: it caused a short stall about every half second.
- **FPS counter:** `MTL_HUD_ENABLED=0` in the `.env` file hides it; `MTL_HUD_ELEMENTS=fps` shows only the FPS.
- **Retina** is on. For an install without it: `AOE4_RETINA=n ./setup.sh <appid>` the first time.

| Symptom | What to do |
|---|---|
| Clicks land in the wrong place | pick the highest resolution in the list, or use a window |
| AoE IV loses its online session | read "Security notes", then `scripts/net-fix.sh` |
| AoE IV closes during an online match | keep the game's voice chat off. It crashed once, before a fix that is now in MetalSharp |
| Black screen in AoE IV after the accessibility page | set `"hdr"` to `variantBool = false` in `configuration_system.lua`, with the game closed |
| "OS Error 260" in Steam, or it stops working after an update | click **Update** in the app, or run the two commands again |

## Security notes

- **Prebuilt binaries.** `mullion/bin/mullion.tar.xz`, `steam-bridge/msbridge.exe` and `display/bin/below-notch` are local builds,
  not signed by a known developer. `SHA256SUMS` detects damage, not what they were built from. The source is here or linked from
  `mullion/README.md`.
- **`net-fix.sh` weakens a check:** programs in AoE IV's Windows folder no longer notice a revoked certificate. Optional, and
  `net-fix.sh undo` reverts it.
- **Wine is not a sandbox.** Windows programs can read and write your files as you.
- **Never share `config.vdf` or its backups.** They can contain Steam login tokens.
- **Online play is at your own risk.** Nobody has approved this setup. This project does not bypass any game's protection or
  anti-cheat, and will not.

## Uninstall

Click **Back to Bridgeplay** for each game (or `steam-tool/map-game.sh <appid> undo`). Then move
`~/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex` and `~/wine-patch/ms18` to the Trash.
**The second one holds local saves.**

`legacy-rosetta-route/` keeps the original author's patches for the older route. Nothing here uses them.

## Thanks

- **Coderunner07**, who created [aoe4-mac](https://github.com/Coderunner07/aoe4-mac)
- **Tarik Caramanico**, author of the FEX fixes in [ageofempires-android](https://github.com/tarikbc/ageofempires-android) that
  this started from
- The [MetalSharp](https://github.com/metalsharp/MetalSharp-Wine) team, for Wine on Apple Silicon
- **dttdrv** and the [Mullion](https://github.com/dttdrv/mullion) contributors, for Direct3D on Metal
- **Ryan Houdek** and the [FEX](https://github.com/FEX-Emu/FEX) team, for the x86 translator
- [Bridgeplay](https://github.com/raymondchins/Bridgeplay) and [NotProton](https://github.com/NotProtonNot/NotProton), which connect
  Steam for Mac to Windows games
- The [Wine](https://www.winehq.org) project, the base of it all

The scripts, `msbridge` and `below-notch` are under the [MIT licence](LICENSE). [Mullion](https://github.com/dttdrv/mullion) is under
LGPL 2.1 or later and includes DXMT and LLVM code; the texts are in `LICENSES/`. MetalSharp-Wine and Valve's two DLLs are downloaded
from their owners, not included.
