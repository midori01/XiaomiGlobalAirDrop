#!/bin/bash
# Add the kernel modules and firmware to a build.sh output and zip it.
# Usage: ./package.sh MODULE KMODS FIRMWARE ZIP
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
M=$(cd "$1" && pwd)
mkdir -p "$M/kmod" "$M/firmware/peach" "$(dirname "$4")"
cp "$2"/{qca_cld3_peach_v2,wonder}.ko "$M/kmod/"
while read -r _ f; do cp "$3/$f" "$M/firmware/$f"; done <"$HERE/firmware/SHA256SUMS"
(cd "$M/firmware" && sha256sum --quiet -c "$HERE/firmware/SHA256SUMS")
ZIP=$(cd "$(dirname "$4")" && pwd)/$(basename "$4")
cd "$M"
# Only paths the installer never moves.
find firmware kmod preinit -type f | sort | xargs sha256sum >SHA256SUMS
rm -f "$ZIP"
zip -qr9X "$ZIP" .
sha256sum "$ZIP"
