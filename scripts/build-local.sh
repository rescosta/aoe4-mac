#!/bin/bash
# Build the patched FEX DLL and msbridge.exe from source, so setup.sh does not need the prebuilt binaries.
# Needs: brew install cmake ninja nasm. Downloads about 2 GB. Result: ~/wine-patch/ms17/out
set -euo pipefail
K="$(cd "$(dirname "$0")/.." && pwd)"
FEX_COMMIT=469b43766c024d5c56eda8a632f0ec3b263e2697
LLVM=llvm-mingw-20261104-ucrt-macos-universal
LLVM_SHA=66cbd5178c4a71b0d473e68ede172f8eb7d15d023e67f39201d0a69e21f6bf3c
F="$HOME/wine-patch/ms17/fexport"; OUT="$HOME/wine-patch/ms17/out"; T="$HOME/wine-patch/build/toolchain"
mkdir -p "$F" "$OUT" "$T"
for c in cmake ninja nasm; do command -v "$c" >/dev/null || { echo "missing $c: brew install cmake ninja nasm"; exit 1; }; done

if [ ! -d "$T/$LLVM" ]; then
  curl -L --fail -o "$T/$LLVM.tar.xz" "https://github.com/mstorsjo/llvm-mingw/releases/download/20261104/$LLVM.tar.xz"
  echo "$LLVM_SHA  $T/$LLVM.tar.xz" | shasum -a 256 -c -
  tar -xf "$T/$LLVM.tar.xz" -C "$T"; rm "$T/$LLVM.tar.xz"
fi

# Fetch the exact commit: it is not within a shallow clone of the branch any more.
if [ ! -d "$F/fex/.git" ]; then
  git init -q "$F/fex"
  git -C "$F/fex" remote add origin https://github.com/metalsharp/MetalSharp-Wine.git
fi
PATCHES="$(cat "$K"/fex/patches/*.patch | shasum -a 256 | cut -c1-64)"
if [ "$(cat "$F/fex/.git/aoe4-patches" 2>/dev/null)" != "$PATCHES" ]; then
  git -C "$F/fex" fetch -q --depth 1 origin "$FEX_COMMIT"
  git -C "$F/fex" checkout -q "$FEX_COMMIT"
  git -C "$F/fex" submodule update --init --recursive --depth 1 --jobs 8 -q
  git -C "$F/fex" -c user.name=local -c user.email=local@localhost am "$K"/fex/patches/*.patch
  echo "$PATCHES" > "$F/fex/.git/aoe4-patches"
fi
rm -f "$OUT/fex-patches.sha256"
"$K/fex/build-fex.sh" libarm64ecfex-aoe4
echo "$PATCHES" > "$OUT/fex-patches.sha256"   # setup.sh uses this build only while the patches are the same
"$T/$LLVM/bin/aarch64-w64-mingw32-gcc" -O2 -municode -o "$OUT/msbridge.exe" "$K/steam-bridge/msbridge.c" -ladvapi32 -luser32
xcrun clang -O2 -arch arm64 -mmacosx-version-min=15.0 -framework ApplicationServices -o "$OUT/below-notch" "$K/display/below-notch.c"
ls -la "$OUT"
echo "Now run ./setup.sh: it uses these files."
