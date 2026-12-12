#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
root="${MPV_DEPS:-$PWD/mpv-deps}"
version=v0.42.3
repository=178meorg/libmpv-macos-build
mkdir -p "$root"

for arch in arm64 x86_64; do
  bundle="libmpv-$version-macos-$arch"
  archive="$root/$bundle.tar.gz"
  if [[ "$arch" == arm64 ]]; then
    checksum=714241dbd09f6fc867abcdd3f756c8e89d9164b6296c525c6f15ba87b5ab65eb
  else
    checksum=72d70bc0bfd63d51f228ab13e08bc3d6383df35df37e81168d9df4474fae2376
  fi
  if [[ ! -f "$archive" ]]; then
    curl --fail --location --retry 3 "https://github.com/$repository/releases/download/$version/$bundle.tar.gz" -o "$archive.part"
    mv "$archive.part" "$archive"
  fi
  print -r -- "$checksum  $archive" | shasum -a 256 -c
  if [[ ! -f "$root/$bundle/lib/libmpv.2.dylib" ]]; then
    tar -xzf "$archive" -C "$root"
  fi
done
