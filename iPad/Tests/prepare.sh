#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
D=${TORRENT_DEPS:-"$PWD/../torrent-deps"}
[[ "$(uname -m)" == arm64 ]] || { echo "Tests sur Mac Apple Silicon uniquement."; exit 1; }
if [[ ! -f "$D/lt-arm64/libtorrent-rasterbar.a" ]]; then
  TORRENT_DEPS="$D" zsh ../prepare-torrent.sh
fi
mkdir -p Build
flags=$(awk '/^  DEFINES = .*TORRENT_BUILDING_LIBRARY/{sub(/^  DEFINES = /,"");sub(/-DTORRENT_BUILDING_LIBRARY/,"");print;exit}' "$D/lt-arm64/build.ninja")
test -n "$flags"
xcrun --sdk macosx clang++ -target arm64-apple-macos13 -O2 -std=c++20 -fobjc-arc \
  -I"$D/boost_1_88_0" -I"$D/libtorrent-2.0.11/include" -I"$D/ssl-arm64/include" \
  $flags -c Native/TorrentBridge.mm -o Build/mac.o
xcrun libtool -static -o Tests/libTestMac.a Build/mac.o "$D/lt-arm64/libtorrent-rasterbar.a" "$D/ssl-arm64/lib/"{libssl,libcrypto}.a
