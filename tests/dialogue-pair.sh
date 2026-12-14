#!/bin/bash
# Run after build.sh on a Mac with ffmpeg. No online provider or clipboard needed.
set -euo pipefail
cd "$(dirname "$0")/.."
app=${1:-"$PWD/build/Yoru.app"}
test -x "$app/Contents/MacOS/Yoru"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
printf '1\n00:00:00,000 --> 00:00:20,000\nBonjour\n' > "$temp/fr.srt"
printf '1\n00:00:00,000 --> 00:00:20,000\nこんにちは\n' > "$temp/ja.srt"
ffmpeg -v error -f lavfi -i color=size=320x180:rate=12:duration=20 \
  -i "$temp/fr.srt" -i "$temp/ja.srt" -map 0:v -map 1:s -map 2:s \
  -c:v libx264 -c:s srt -metadata:s:s:0 language=fra -metadata:s:s:1 language=jpn "$temp/Test.mkv"
"$app/Contents/MacOS/Yoru" --self-test "$temp/Test.mkv" -ApplePersistenceIgnoreState YES -usageMode complete --test-dialogue-pair
