#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
mkdir -p Vendor Build/deps Build/sslbuild
cd Build/deps
D=$PWD
download() {
  local url="$1" archive="$2"
  if [[ ! -f "$archive" ]]; then
    curl -fL --retry 3 "$url" -o "$archive.part"
    mv "$archive.part" "$archive"
  fi
}
download https://archives.boost.io/release/1.88.0/source/boost_1_88_0.tar.bz2 boost.tar.bz2
download https://codeload.github.com/arvidn/libtorrent/tar.gz/refs/tags/v2.0.11 libtorrent.tar.gz
download https://codeload.github.com/arvidn/try_signal/tar.gz/105cce59972f925a33aa6b1c3109e4cd3caf583d try_signal.tar.gz
download https://codeload.github.com/openssl/openssl/tar.gz/refs/tags/openssl-3.5.4 ssl.tar.gz
download https://download.videolan.org/pub/cocoapods/prod/MobileVLCKit-3.7.5-a213fd11-6de05adc.tar.xz vlc.tar.xz
shasum -a 256 -c "$root/Dev/checksums"
if [[ ! -d boost_1_88_0/boost ]]; then
  tar -xjf boost.tar.bz2
fi
if [[ ! -d libtorrent-2.0.11 ]]; then
  tar -xzf libtorrent.tar.gz
fi
if [[ ! -f libtorrent-2.0.11/deps/try_signal/try_signal.cpp ]]; then
  mkdir -p libtorrent-2.0.11/deps/try_signal
  tar -xzf try_signal.tar.gz -C libtorrent-2.0.11/deps/try_signal --strip-components 1
fi
if [[ ! -d openssl-openssl-3.5.4 ]]; then
  tar -xzf ssl.tar.gz
fi

F=MobileVLCKit-binary/MobileVLCKit.xcframework/ios-arm64_armv7_armv7s/MobileVLCKit.framework
if [[ ! -f "$F/MobileVLCKit" ]];then tar -xJf vlc.tar.xz "$F";fi
V="$root/Vendor/MobileVLCKit.framework"
mkdir -p "$V"
cp -R "$F"/{Info.plist,Headers,Modules} "$V/"
xcrun lipo "$F/MobileVLCKit" -thin arm64 -output "$V/MobileVLCKit"
cd "$root/Build"
P=$PWD
if [[ ! -f ssl/lib/libssl.a ]]; then
cd sslbuild
"$D/openssl-openssl-3.5.4/Configure" ios64-xcrun -miphoneos-version-min=15.0 "--prefix=$P/ssl" --openssldir=/etc/ssl no-shared no-tests no-apps
make -j7 build_libs
make install_dev
cd ..
fi
cmake -S "$D/libtorrent-2.0.11" -B lt -G "Unix Makefiles" -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DCMAKE_POLICY_DEFAULT_CMP0167=OLD -DBoost_NO_BOOST_CMAKE=ON -DBoost_INCLUDE_DIR="$D/boost_1_88_0" -DOPENSSL_SSL_LIBRARY="$P/ssl/lib/libssl.a" -DOPENSSL_CRYPTO_LIBRARY="$P/ssl/lib/libcrypto.a" -DOPENSSL_INCLUDE_DIR="$P/ssl/include" -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG"
cmake --build lt -j7
flags=$(sed -n 's/^CXX_DEFINES = //p' lt/CMakeFiles/torrent-rasterbar.dir/flags.make | sed 's/-DTORRENT_BUILDING_LIBRARY//')
buildBridge(){
xcrun --sdk "$1" clang++ -target "$2" -O2 -std=c++20 -fobjc-arc -I"$D/boost_1_88_0" -I"$D/libtorrent-2.0.11/include" -I"$3/include" $flags -c "$root/Native/TorrentBridge.mm" -o "$4.o"
}
buildBridge iphoneos arm64-apple-ios15.0 ssl bridge
xcrun libtool -static -o "$root/Vendor/libYoru.a" bridge.o lt/libtorrent-rasterbar.a ssl/lib/{libssl,libcrypto}.a
cd "$root"
xcodegen generate
