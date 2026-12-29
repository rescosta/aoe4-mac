# Mullion build

`bin/mullion.tar.xz` holds seven DLLs and `winemetal.so`, built from [Mullion](https://github.com/dttdrv/mullion) commit
`b8240ebe` plus the patch in this folder, proposed as [dttdrv/mullion#809](https://github.com/dttdrv/mullion/pull/809).
MetalSharp 17.0 has an older Mullion (`aaa41972`), to which the patch does not apply. `nvngx.dll` and the 32-bit files stay
MetalSharp's.

- **Exact source:** commit [`35c7efbd`](https://github.com/rescosta/mullion/tree/35c7efbd3fb071ceb9fb58ebc77e6e2a7a93b30d).
- **Licence:** LGPL 2.1 or later (`../LICENSES/Wine-LGPL-2.1.txt` has the text). Notices of DXMT and LLVM are in `../LICENSES/`.
- **Build:** `meson setup build --cross-file build-arm64ec.txt --buildtype release -Dwine_install_path=<Wine>
  -Dnative_llvm_path=<LLVM 23.1.7>`, then `ninja -C build`, with llvm-mingw 20261104.
- **Install or undo:** `scripts/fix-mullion.sh`, `scripts/fix-mullion.sh --undo`.
