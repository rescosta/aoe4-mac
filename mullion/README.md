# Mullion build

`bin/mullion.tar.xz` holds seven DLLs and `winemetal.so`, built from [Mullion](https://github.com/dttdrv/mullion) commit
`cbb34419` plus the patches in `patches/`. `nvngx.dll` and the 32-bit files stay MetalSharp's.

| Patch | What it does |
|---|---|
| 0001 | reads of typed buffers no longer repeat the check for sparse memory |
| 0002 | a resolve that repeats the one before is skipped ([#809](https://github.com/dttdrv/mullion/pull/809)) |
| 0003 | an option for ONE, ZERO blends to keep fast math ([#830](https://github.com/dttdrv/mullion/pull/830)), on for Age of Empires IV only |

- **Exact source:** `git checkout cbb34419`, then `git am patches/*.patch`.
- **Build:** `meson setup build --cross-file build-arm64ec.txt --buildtype release -Dwine_install_path=<Wine>
  -Dnative_llvm_path=<LLVM 23.1.7>`, then `ninja -C build`, with llvm-mingw 20261104.
- **Licence:** LGPL 2.1 or later (`../LICENSES/`), with the notices of DXMT and LLVM.
- **Install or undo:** `scripts/fix-mullion.sh`, `scripts/fix-mullion.sh --undo`.
