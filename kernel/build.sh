#!/bin/bash
# Build qca_cld3_peach_v2.ko and wonder.ko from source.
# Usage: kernel/build.sh TOP OUT   (TOP: work directory, tens of GB; Linux x86_64)
# With BAZEL_CACHE=DIR, later builds reuse every step whose inputs did not change.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
TOP=$(mkdir -p "$1" && cd "$1" && pwd)
OUT=$(mkdir -p "$2" && cd "$2" && pwd)
SUPER=$TOP/superproject

# A patched copy of MiAirDrop's kernel directory; the submodule stays untouched.
rm -rf "$TOP/miairdrop"
cp -R "$HERE/../third_party/MiAirDrop/kernel" "$TOP/miairdrop"
apply() { # dir patches...
    local dir=$1; shift
    for p in "$@"; do patch -d "$dir" -p1 --no-backup-if-mismatch <"$p"; done
}
apply "$TOP/miairdrop/wonder" "$HERE"/patches/wonder/*.patch
# soc-repo links arch/arm64/boot/dts/vendor to a devicetree that setup.sh does not fetch.
cat >>"$TOP/miairdrop/sources.conf" <<'EOF'
COMPONENTS="$COMPONENTS
qcom/opensource/devicetree|https://github.com/MiCode/kernel_devicetree.git|667482462e15458b602a2688a94efd47a5010141|-
"
EOF
. "$TOP/miairdrop/sources.conf"

# Parts of the superproject that the two modules do not need; setup.sh fetches common itself.
SKIP='^(common|kernel/tests|test/.*|bootable/.*|common-modules/.*|system/core|tools/mkbootimg'
SKIP+='|external/(arm-trusted-firmware|avb|bazelbuild-rules_rust|boringssl|compiler-rt|dtc|elfutils)'
SKIP+='|external/(googletest|libufdt|open-dice|rust/.*)|prebuilts/(tradefed|asuite|fuchsia_sdk|jdk/jdk11)'
# These hold several versions and hosts; sparse() checks out only what this kernel uses.
SKIP+='|prebuilts/(clang/host/linux-x86|rust|ndk-r26|build-tools))$'
sparse() { # path patterns...
    local dir=$SUPER/$1 sha url
    sha=$(git -C "$SUPER" rev-parse "HEAD:$1")
    url=$(git -C "$SUPER" config "submodule.$(git -C "$SUPER" config -f .gitmodules --get-regexp '\.path$' |
        awk -v p="$1" '$2 == p {print $1}' | sed 's/^submodule\.//; s/\.path$//').url")
    shift
    [ -d "$dir/.git" ] || git init -q "$dir"
    git -C "$dir" remote add origin "$url" 2>/dev/null || true
    git -C "$dir" sparse-checkout set --no-cone "$@"
    git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "$sha"
    git -C "$dir" checkout -q FETCH_HEAD
}
[ -d "$SUPER/.git" ] || git init -q "$SUPER"
git -C "$SUPER" remote add origin "$SUPERPROJECT_URL" 2>/dev/null || true
git -C "$SUPER" fetch -q --depth 1 origin "$SUPERPROJECT_COMMIT"
git -C "$SUPER" checkout -q FETCH_HEAD
git -C "$SUPER" submodule init
LLVM=/toolchains/llvm/prebuilt/linux-x86_64
sparse prebuilts/clang/host/linux-x86 /kleaf/ /clang-r536225/ & pids=$!
sparse prebuilts/rust /linux-x86/1.82.0/ & pids+=" $!"
sparse prebuilts/ndk-r26 "$LLVM/sysroot/" "$LLVM/bin/llvm-strip" "$LLVM/bin/llvm-objcopy" \
    "$LLVM/lib/x86_64-unknown-linux-gnu/" & pids+=" $!"
sparse prebuilts/build-tools '/*' '!/*/' /linux_musl-x86/bin/ /linux_musl-x86/lib64/ \
    /linux-x86/bin/ /linux-x86/lib64/ /common/bison/ /path/linux-x86/ & pids+=" $!"
git -C "$SUPER" config -f .gitmodules --get-regexp '\.path$' | cut -d' ' -f2 | grep -vE "$SKIP" |
    xargs git -C "$SUPER" submodule update --init --depth 1 --jobs 6 --
for job in $pids; do wait "$job"; done
du -sh "$SUPER"

"$TOP/miairdrop/setup.sh" "$TOP" "$SUPER"
apply "$TOP/tree/vendor/qcom/opensource/wlan" "$HERE"/patches/wlan/*.patch
if [ -n "${BAZEL_CACHE:-}" ]; then
    echo "build --disk_cache=$BAZEL_CACHE --noremote_cache_async" >>"$TOP/tree/device.bazelrc"
fi
# Bazel's build time is an input of the kernel step; a changing one would defeat the cache.
export SOURCE_DATE_EPOCH=0
df -h "$TOP"
"$TOP/miairdrop/build.sh" "$TOP" "$OUT"
