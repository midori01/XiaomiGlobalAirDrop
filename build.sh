#!/bin/bash
# Build everything except the kernel modules and lay out the module in OUT.
# Usage: ./build.sh OUT
# Needs Linux x86_64, JDK 17+, CMake 4, ninja, $ANDROID_HOME (platform and build-tools 37)
# and $ANDROID_NDK_HOME.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
[ ! -e "$1" ] || { echo "$1 already exists" >&2; exit 1; }
OUT=$(mkdir -p "$1" && cd "$1" && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
BIN=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin
SDK_JAR=$(ls -d "$ANDROID_HOME"/platforms/android-*/android.jar | sort -V | tail -1)
D8=$(ls -d "$ANDROID_HOME"/build-tools/*/d8 | sort -V | tail -1)

cp -R "$HERE/module/." "$OUT/"
mkdir "$OUT/licenses"
cp "$HERE/LICENSE" "$OUT/licenses/GPL-3.0"
cp "$HERE/kernel/COPYING" "$OUT/licenses/GPL-2.0"
cp "$HERE/third_party/LSPlant/LICENSE" "$OUT/licenses/LSPlant"
cp "$HERE/third_party/LSPlant/lsplant/src/main/jni/external/dex_builder/LICENSE" "$OUT/licenses/DexBuilder"
cp "$HERE/third_party/android-inline-hook/LICENSE" "$OUT/licenses/ShadowHook"
cp "$HERE/third_party/android-inline-hook/shadowhook/src/main/cpp/third_party/xdl/LICENSE" "$OUT/licenses/xDL"
cp "$HERE/third_party/android-inline-hook/shadowhook/src/main/cpp/third_party/lss/LICENSE" "$OUT/licenses/linux-syscall-support"
cp "$HERE/third_party/LSPlant/lsplant/src/main/jni/external/dex_builder/external/parallel_hashmap/LICENSE" \
    "$OUT/licenses/parallel-hashmap"
# Notices that only exist in source files.
for f in tree queue; do
    sed -n '1,/\*\//p' "$HERE/third_party/android-inline-hook/shadowhook/src/main/cpp/third_party/bsd/$f.h" >"$OUT/licenses/BSD-$f"
done
cp "$HERE/licenses/ISC-qcacld" "$OUT/licenses/"
cp "$ANDROID_NDK_HOME/NOTICE" "$OUT/licenses/Android-NDK"
sed -n '/^+ \* Copyright (c) 2026 The Mosey Xiaomi/,/^+ \*\//s/^+ \*[ \/]\{0,1\}//p' \
    "$HERE/third_party/MiAirDrop/kernel/patches/wlan.patch" | sed -n 1,13p >"$OUT/licenses/ISC-wlan"
cp "$HERE/README.md" "$OUT/licenses/README.md"

echo "== fwsel"
mkdir -p "$OUT/preinit/bin"
"$BIN/aarch64-linux-android35-clang" -static -Os -Wall -Wextra -Werror -s \
    -o "$OUT/preinit/bin/fwsel" "$HERE/preinit/fwsel.c"

echo "== moseylib"
JAR=$OUT/system/system_ext/framework/com.google.android.moseylib.jar
mkdir -p "$WORK"/moseylib/{stubs,classes} "$(dirname "$JAR")"
javac -nowarn -source 17 -target 17 -cp "$SDK_JAR" -d "$WORK/moseylib/stubs" \
    "$HERE"/moseylib/stubs/android/os/*.java
find "$HERE/moseylib/src" -name '*.java' | xargs javac -nowarn -source 17 -target 17 \
    -cp "$WORK/moseylib/stubs:$SDK_JAR" -d "$WORK/moseylib/classes"
find "$WORK/moseylib/classes" -name '*.class' | xargs "$D8" --release --min-api 36 \
    --lib "$SDK_JAR" --classpath "$WORK/moseylib/stubs" --output "$JAR"

echo "== dual Wi-Fi switch"
mkdir "$WORK/dualwifi"
javac -nowarn -source 17 -target 17 -cp "$SDK_JAR" -d "$WORK/dualwifi" "$HERE/dualwifi/DualWifi.java"
find "$WORK/dualwifi" -name '*.class' | xargs "$D8" --release --min-api 36 --lib "$SDK_JAR" --output "$OUT/dualwifi.jar"

echo "== Zygisk hook"
cp -R "$HERE/third_party/LSPlant" "$WORK/lsplant"
cp -R "$HERE/third_party/android-inline-hook" "$WORK/shadowhook"
patch -d "$WORK/lsplant" -p1 <"$HERE/zygisk/patches/lsplant-android17.patch"
patch -d "$WORK/shadowhook" -p1 <"$HERE/zygisk/patches/shadowhook-android17.patch"
ndk_cmake() { # source build targets... -- options...
    local src=$1 build=$2 targets=()
    shift 2
    while [ "$1" != -- ]; do targets+=("$1"); shift; done
    shift
    cmake -G Ninja -S "$src" -B "$build" -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
        -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-29 -DANDROID_STL=c++_static \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 "$@"
    ninja -C "$build" "${targets[@]}"
}
ndk_cmake "$WORK/shadowhook/shadowhook/src/main/cpp" "$WORK/b-shadowhook" shadowhook -- -DBUILD_SHARED_LIBS=OFF
ndk_cmake "$WORK/lsplant/lsplant/src/main/jni" "$WORK/b-lsplant" lsplant_static dex_builder_static -- -DLSPLANT_BUILD_SHARED=OFF

mkdir -p "$WORK"/hook/{classes,dex} "$OUT/zygisk"
find "$HERE/zygisk/java/src" -name '*.java' | xargs javac -nowarn -source 17 -target 17 \
    -cp "$SDK_JAR" -d "$WORK/hook/classes"
find "$WORK/hook/classes" -name '*.class' | xargs "$D8" --release --min-api 29 --lib "$SDK_JAR" --output "$WORK/hook/dex"
{
    echo '#pragma once'
    echo '#include <cstddef>'
    echo 'static const unsigned char kPayloadDex[] = {'
    xxd -i <"$WORK/hook/dex/classes.dex"
    echo '};'
    echo 'static const size_t kPayloadDexLen = sizeof(kPayloadDex);'
} >"$WORK/hook/payload_dex.h"
"$BIN/aarch64-linux-android29-clang++" -std=c++20 -O2 -fPIC -shared -static-libstdc++ -Wall -Wextra -s \
    -Wl,-soname,libxgairdrop.so -Wl,--hash-style=both -Wl,-z,noexecstack -Wl,-z,relro -Wl,-z,now \
    -Wl,-z,max-page-size=16384 \
    -I"$WORK/hook" -I"$HERE/zygisk/src" \
    -I"$WORK/shadowhook/shadowhook/src/main/cpp/include" -I"$WORK/lsplant/lsplant/src/main/jni/include" \
    "$HERE/zygisk/src/module.cpp" \
    $(find "$WORK/b-lsplant" -name 'liblsplant*.a') $(find "$WORK/b-lsplant" -name 'libdex_builder_static.a') \
    $(find "$WORK/b-shadowhook" -name 'libshadowhook.a') \
    -llog -ldl -lm -lz -o "$OUT/zygisk/arm64-v8a.so"

echo "built $OUT"
