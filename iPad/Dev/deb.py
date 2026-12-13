from pathlib import Path
import sys,plistlib
import tarfile,io,hashlib,subprocess
app=Path('Payload/Yoru.app')
dest=Path(sys.argv[1])
info=plistlib.loads((app/'Info.plist').read_bytes())
version=info['CFBundleShortVersionString']+'-'+info['CFBundleVersion']
prefix="./var/jb/Applications/Yoru.app"
control=f"""Package: fr.taoeffects.yoru.air2
Name: Yoru
Version: {version}
Architecture: iphoneos-arm64
Maintainer: Tao
Author: Tao
Section: Multimedia
Depends: firmware (>= 15.0)
Description: Yoru pour iPad - lecteur vidéo, bibliothèque et client BitTorrent.
"""
def pack(entries):
 b=io.BytesIO()
 with tarfile.open(fileobj=b,mode='w:gz',format=tarfile.GNU_FORMAT) as tar:
  for name,data,mode in entries:
   t=tarfile.TarInfo(name)
   t.uid=t.gid=0
   t.uname="root"; t.gname="wheel"
   t.mode=mode
   if data is None: t.type=tarfile.DIRTYPE;tar.addfile(t)
   else:t.size=len(data);tar.addfile(t,io.BytesIO(data))
 return b.getvalue()
entries=[(prefix,None,0o755)]
for src in sorted(app.rglob('*')):
 assert not src.is_symlink()
 entries.append((prefix+'/'+str(src.relative_to(app)),None if src.is_dir() else src.read_bytes(),0o755 if src.is_dir() or src.name in ('MobileVLCKit','Yoru') else 0o644))
md5=''.join(hashlib.md5(data).hexdigest()+'  '+name[2:]+'\n' for name,data,_ in entries if data is not None)
ctrl=[('./control',control.encode(),0o644),('./md5sums',md5.encode(),0o644)]
for script,flag in [('postinst','-p'),('prerm','-u')]:
 cmd=f"""#!/bin/sh
if command -v uicache >/dev/null 2>&1; then
  uicache {flag} /var/jb/Applications/Yoru.app || true
fi
exit 0
"""
 ctrl.append(('./'+script,cmd.encode(),0o755))
with dest.open('wb') as f:
 f.write(b'!<arch>\n')
 for name,data in [('debian-binary',b'2.0\n'),('control.tar.gz',pack(ctrl)),('data.tar.gz',pack(entries))]:
  h=f'{name:<16}{0:<12}{0:<6}{0:<6}{"100644":<8}{len(data):<10}`\n'.encode()
  assert len(h)==60
  f.write(h+data+(b'\n' if len(data)%2 else b''))
