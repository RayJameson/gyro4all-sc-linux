#!/bin/sh
# AI-generated, see README "AI usage".
# Builds SDL3 for Windows (64-bit and 32-bit) with sdl-wine-mi.patch and installs both DLLs for gyro4all-sc.
# Usage: build.sh [SDL version, default 3.4.16]
set -eu
VER=${1:-3.4.16}
MINGW_TAG=20261202
MINGW=llvm-mingw-$MINGW_TAG-ucrt-ubuntu-22.04-x86_64
HERE=$(cd "$(dirname "$0")" && pwd)
DEST=${XDG_DATA_HOME:-$HOME/.local/share}/gyro4all-sdl
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/gyro4all-sdl
mkdir -p "$CACHE" "$DEST"
cd "$CACHE"

[ -d "$MINGW" ] || curl -fsSL "https://github.com/mstorsjo/llvm-mingw/releases/download/$MINGW_TAG/$MINGW.tar.xz" | tar xJ
rm -rf "SDL3-$VER"
curl -fsSL "https://github.com/libsdl-org/SDL/releases/download/release-$VER/SDL3-$VER.tar.gz" | tar xz
patch -d "SDL3-$VER" -p1 < "$HERE/sdl-wine-mi.patch"
PATH="$CACHE/$MINGW/bin:$PATH"

for arch in x64:x86_64 x86:i686; do
    name=${arch%%:*} triple=${arch#*:}-w64-mingw32
    rm -rf "build-$name"
    echo "building SDL $VER ($name)..."
    cmake -S "SDL3-$VER" -B "build-$name" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows \
        -DCMAKE_C_COMPILER="$triple-clang" -DCMAKE_CXX_COMPILER="$triple-clang++" -DCMAKE_RC_COMPILER="$triple-windres" \
        -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF >/dev/null
    ninja -C "build-$name" >/dev/null
    cp "build-$name/SDL3.dll" "$DEST/SDL3-wine-$name.dll"
done

echo "$VER" > "$DEST/VERSION"
echo "installed SDL $VER: $DEST/SDL3-wine-x64.dll, $DEST/SDL3-wine-x86.dll"
