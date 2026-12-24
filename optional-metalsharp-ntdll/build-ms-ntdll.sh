#!/bin/bash
# Build only dlls/ntdll/ntdll.so (aarch64 unix side) of MetalSharp-Wine 5.0's Wine (commit fd0fa90) with the
# same compiler, flags and deployment target as MetalSharp (scripts/env.sh, build-wine.sh). Out of tree in
# ~/wine-patch/fexport/wine-obj. usage: build-ms-ntdll.sh <outname>
set -u
F="$HOME/wine-patch/fexport"; SRC="$F/wine"; OBJ="$F/wine-obj"; OUT="$F/out"; NAME="${1:-ntdll}"
export PATH="$HOME/wine-patch/tools/bin:/opt/homebrew/bin:$PATH:$(ls -d $HOME/wine-patch/build/toolchain/llvm-mingw-*/bin | head -1)"
export MACOSX_DEPLOYMENT_TARGET=15.0 CC="/usr/bin/clang -arch arm64" CXX="/usr/bin/clang++ -arch arm64"
export CFLAGS="-O2 -mmacosx-version-min=15.0 -Werror=unguarded-availability-new" OBJCFLAGS="-O2 -mmacosx-version-min=15.0"
export CONFIG_SITE="$HOME/wine-patch/metalsharp/msscripts/config.site"
mkdir -p "$OBJ" "$OUT"; cd "$OBJ" || exit 1
if [ ! -f Makefile ]; then
  "$SRC/configure" --enable-archs=arm64ec,aarch64 --with-mingw=llvm-mingw --disable-tests \
    --without-x --without-wayland --without-freetype --without-gnutls --without-gstreamer --without-ffmpeg \
    --without-cups --without-sdl --without-vulkan --without-opencl --without-usb --without-pcap --without-krb5 \
    --without-capi --without-gphoto --without-sane --without-v4l2 --without-netapi --without-unwind \
    > "$F/wine-configure.log" 2>&1 || { echo "CONFIGURE FAILED"; tail -15 "$F/wine-configure.log"; exit 1; }
fi
make -j10 dlls/ntdll/ntdll.so > "$F/wine-make.log" 2>&1 || { echo "BUILD FAILED"; grep -E "error" "$F/wine-make.log" | head -20; exit 1; }
cp dlls/ntdll/ntdll.so "$OUT/$NAME.so"; ls -la "$OUT/$NAME.so"; file "$OUT/$NAME.so"
