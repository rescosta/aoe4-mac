#!/bin/bash
# Build FEX's ARM64EC DLL (libarm64ecfex.dll) for MetalSharp-Wine from ~/wine-patch/ms17/fexport/fex
# (the FEX of MetalSharp 17 + fex/patches) with llvm-mingw. usage: build-fex.sh <outname>
set -u
F="$HOME/wine-patch/ms17/fexport"; SRC="$F/fex"; B="$F/build"; OUT="$HOME/wine-patch/ms17/out"; NAME="${1:-libarm64ecfex}"
export PATH="$(ls -d $HOME/wine-patch/build/toolchain/llvm-mingw-*/bin | head -1):/opt/homebrew/bin:$PATH"
mkdir -p "$B" "$OUT"; cd "$B" || exit 1
if [ ! -f build.ninja ]; then
  # -ffile-prefix-map keeps your home folder's path out of the DLL
  cmake -G Ninja -DCMAKE_C_FLAGS="-ffile-prefix-map=$F=." -DCMAKE_CXX_FLAGS="-ffile-prefix-map=$F=." -DCMAKE_TOOLCHAIN_FILE="$SRC/Data/CMake/toolchain_mingw.cmake" -DMINGW_TRIPLE=arm64ec-w64-mingw32 \
        -DCMAKE_BUILD_TYPE=Release -DENABLE_LTO=False -DBUILD_TESTING=False "$SRC" > "$F/cmake.log" 2>&1 \
    || { echo "CMAKE FAILED"; tail -20 "$F/cmake.log"; exit 1; }
fi
ninja arm64ecfex > "$F/ninja.log" 2>&1 || { echo "BUILD FAILED"; grep -E "error|Error" "$F/ninja.log" | head -20; exit 1; }
cp Bin/libarm64ecfex.dll "$OUT/$NAME.dll"; ls -la "$OUT/$NAME.dll"; file "$OUT/$NAME.dll" | cut -c1-120
