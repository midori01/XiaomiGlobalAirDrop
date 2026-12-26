#!/bin/bash
# Fetch the proprietary Wi-Fi firmware from a MiAirDrop release and check it.
# Usage: firmware/fetch.sh OUT
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$(mkdir -p "$1" && cd "$1" && pwd)
VERSION=2026.12.13.1
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
curl -fsSL --retry 5 -o "$TMP/release.zip" \
    "https://github.com/wxxsfxyzm/MiAirDrop/releases/download/$VERSION/MiAirDrop-$VERSION.zip"
unzip -q "$TMP/release.zip" 'firmware/peach/*' -d "$TMP"
cd "$TMP/firmware" && sha256sum -c "$HERE/SHA256SUMS"
mkdir -p "$OUT/peach"
while read -r _ f; do cp "$f" "$OUT/$f"; done <"$HERE/SHA256SUMS"
