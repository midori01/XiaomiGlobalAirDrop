#!/bin/bash
# Build qca_cld3_peach_v2.ko and wonder.ko from source.
# Usage: kernel/build.sh TOP OUT   (TOP: work directory, tens of GB; Linux x86_64)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
TOP=$(mkdir -p "$1" && cd "$1" && pwd)
OUT=$(mkdir -p "$2" && cd "$2" && pwd)
SUPER=$TOP/superproject

# A patched copy of MiAirDrop's kernel directory; the submodule stays untouched.
rm -rf "$TOP/kernel"
cp -R "$HERE/../third_party/MiAirDrop/kernel" "$TOP/kernel"
apply() { # dir patches...
    local dir=$1; shift
    for p in "$@"; do patch -d "$dir" -p1 --no-backup-if-mismatch <"$p"; done
}
apply "$TOP/kernel/wonder" "$HERE"/patches/wonder/*.patch
. "$TOP/kernel/sources.conf"

# Test suites and Fuchsia are not used; setup.sh fetches common and build itself.
SKIP='^(common|build/kernel|kernel/tests|test/.*|prebuilts/(tradefed|asuite|fuchsia_sdk))$'
if [ ! -e "$SUPER/MODULE.bazel" ]; then
    git init -q "$SUPER"
    git -C "$SUPER" remote add origin "$SUPERPROJECT_URL"
    git -C "$SUPER" fetch -q --depth 1 origin "$SUPERPROJECT_COMMIT"
    git -C "$SUPER" checkout -q FETCH_HEAD
fi
git -C "$SUPER" config -f .gitmodules --get-regexp '\.path$' | cut -d' ' -f2 | grep -vE "$SKIP" |
    xargs git -C "$SUPER" submodule update --init --depth 1 --jobs 6 --
du -sh "$SUPER"

"$TOP/kernel/setup.sh" "$TOP" "$SUPER"
apply "$TOP/tree/vendor/qcom/opensource/wlan" "$HERE"/patches/wlan/*.patch
df -h "$TOP"
"$TOP/kernel/build.sh" "$TOP" "$OUT"
