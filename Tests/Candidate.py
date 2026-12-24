"""Run from source root. Arguments: RC directory, local archived 4.x packages, Transition binary."""
import hashlib, io, sys, tempfile, plistlib, subprocess, re, base64
from pathlib import Path
from zipfile import ZipFile
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey
from cryptography.exceptions import InvalidSignature

rc,old,runner=map(Path,sys.argv[1:])
key=re.search('publicKey="(.*?)"',Path('Native/Updates/ReleasePolicy.swift').read_text())[1]
pub=Ed25519PublicKey.from_public_bytes(base64.b64decode(key))
sha=lambda x: hashlib.sha256(x).hexdigest()
pins=Path('Installer/Trusted.swift').read_text()
with tempfile.TemporaryDirectory() as tmp:
    for i in range(7):
        new=i==6
        v='6.0.0' if new else '5.0.0' if i==5 else '4.0.'+str(i)
        b='60' if new else '50' if i==5 else str(i+37)
        file=rc/'Ada-Kur.zip' if new else old/'ADA-1.0-RC/Ada-Kur.zip' if i==5 else old/('Ada-'+v+'-Kur.zip')
        raw=file.read_bytes()
        if new or i<=2:
            notes=rc/'ADA1.txt' if new else old/('Ada-'+v+'-release.txt')
            line,=[x for x in notes.read_text().splitlines() if x.startswith('ADA1 ')]
            msg,sig=line.rsplit(' ',1)
            assert msg==f'ADA1 {b} {v} {sha(raw)}'
            pub.verify(base64.b64decode(sig,validate=True),msg.encode())
            try: pub.verify(base64.b64decode(sig),msg.encode()+b' ')
            except InvalidSignature: pass
            else: raise AssertionError('altered manifest accepted')
            assert sha(raw[:-1])!=msg.split()[-1]
            print('Ed25519, digest, modified record and truncated ZIP rejection PASS',msg)
        outer=ZipFile(io.BytesIO(raw))
        assert outer.testzip() is None
        payload=outer.read('Ada Kurulumu.app/Contents/Resources/Payload.zip')
        inner=ZipFile(io.BytesIO(payload))
        assert inner.testzip() is None
        for z,folder,ident in [(outer,'Ada Kurulumu.app','local.ada.setup'),(inner,'Ada.app','local.ada.island')]:
            info=plistlib.loads(z.read(folder+'/Contents/Info.plist'))
            assert (info['CFBundleIdentifier'],info['CFBundleShortVersionString'],info['CFBundleVersion'])==(ident,v,b)
        executable=inner.read('Ada.app/Contents/MacOS/Ada')
        if new:
            assert payload==(rc/'Payload.zip').read_bytes()
            setup=outer.read('Ada Kurulumu.app/Contents/MacOS/AdaSetup')
            assert sha(payload).encode() in setup and sha(executable).encode() in setup
            assert all(h.encode() in setup for h in re.findall('[0-9a-f]{64}',pins))
            assert key.encode() in executable
            assert len({s.split('/')[3] for s in inner.namelist() if s.endswith('/Localizable.strings')})==8
        else:
            assert f'"{v}/{b}":"{sha(executable)}"' in pins and key.encode() in executable
            print(v,'old application key and pinned executable PASS',sha(executable))
        for item in inner.infolist():
            parts=item.filename.split('/')
            assert parts[0]=='Ada.app' and '..' not in parts and '\\' not in item.filename
            if not item.is_dir():
                path=Path(tmp,v,*parts)
                path.parent.mkdir(parents=True,exist_ok=True)
                path.write_bytes(inner.read(item))
    sys.stdout.flush()
    subprocess.run([str(runner),str(rc),tmp],check=True)
