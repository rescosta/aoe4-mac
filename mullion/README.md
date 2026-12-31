# Mullion build

`bin/mullion.tar.xz` holds seven DLLs and `winemetal.so`, built from [Mullion](https://github.com/dttdrv/mullion) commit
`fd851b35` plus the patch in `patches/`. `nvngx.dll` and the 32-bit files stay MetalSharp's.

| Patch | What it does |
|---|---|
| 0001 | the code that reads and writes sparse typed buffers is inlined in shaders with few of these accesses, which makes them faster |

That commit already has our [#809](https://github.com/dttdrv/mullion/pull/809), which skips a resolve that repeats the one
before, and [#830](https://github.com/dttdrv/mullion/pull/830), an option for ONE, ZERO blends to keep fast math, on for Age of Empires IV only.

- **Exact source:** `git checkout fd851b35`, then `git am patches/*.patch`.
- **Build:** `meson setup build --cross-file build-arm64ec.txt --buildtype release -Dwine_install_path=<Wine>
  -Dnative_llvm_path=<LLVM 23.1.7>`, then `ninja -C build`, with llvm-mingw 20261104.
- **Licence:** LGPL 2.1 or later (`../LICENSES/`), with the notices of DXMT and LLVM.
- **Install or undo:** `scripts/fix-mullion.sh`, `scripts/fix-mullion.sh --undo`.
