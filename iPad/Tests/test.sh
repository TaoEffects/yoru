#!/bin/bash
set -euo pipefail
out=$(mktemp -d "$1/test.XXXXXX")
swiftc -DTEST -import-objc-header Sources/TorrentBridge.h Sources/{Catalog,Engine,Release,Series,Credits}.swift Tests/Test.swift Tests/libTestMac.a -lc++ -framework SystemConfiguration -framework Security -o "$out/testpad"
cd "$out"
ffmpeg -loglevel error -y -f lavfi -i testsrc2=s=640x360:r=24 -t 4 -c:v libx264 -threads 2 demo.mkv
python3 - <<'PY'
import hashlib
def b(v):
 if isinstance(v,int):return b'i'+str(v).encode()+b'e'
 if isinstance(v,list):return b'l'+b''.join(map(b,v))+b'e'
 if isinstance(v,dict):return b'd'+b''.join(b(k)+b(v[k]) for k in sorted(v))+b'e'
 return str(len(v)).encode()+b':'+v
d=open('demo.mkv','rb').read()
s=d*3
open('demo.torrent','wb').write(b({b'info':{b'name':b'Demo',b'files':[{b'length':len(d),b'path':[('Episode%d.mkv'%i).encode()]} for i in range(3)],b'piece length':16384,b'pieces':b''.join(hashlib.sha1(s[i:i+16384]).digest() for i in range(0,len(s),16384))}}))
PY
./testpad
