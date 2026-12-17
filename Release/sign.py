"""Sign a local installer. Never commit the private key."""
from pathlib import Path
import hashlib, base64, os, sys, plistlib, stat, zipfile, re
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives import serialization as ser

keyfile=Path(os.environ.get("ADA_SIGN_KEY",Path.home()/".local/share/ada-signing/release.pem")).resolve()
root=Path(__file__).resolve().parents[1]
if root in keyfile.parents:
    sys.exit("Keep the signing key outside the repository.")
if sys.argv[1:]==["--initialize"]:
    keyfile.parent.mkdir(mode=0o700,parents=True,exist_ok=True)
    k=Ed25519PrivateKey.generate()
    with os.fdopen(os.open(keyfile,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600),"wb") as f:
        f.write(k.private_bytes(ser.Encoding.PEM,ser.PrivateFormat.PKCS8,ser.NoEncryption()))
    print(base64.b64encode(k.public_key().public_bytes(ser.Encoding.Raw,ser.PublicFormat.Raw)).decode())
    sys.exit()
if len(sys.argv)!=2 or stat.S_IMODE(keyfile.stat().st_mode)&0o077:
    sys.exit("Expected an installer path and a private key with mode 0600.")
k=ser.load_pem_private_key(keyfile.read_bytes(),password=None)
pub=base64.b64encode(k.public_key().public_bytes(ser.Encoding.Raw,ser.PublicFormat.Raw)).decode()
if f'publicKey="{pub}"' not in (root/'Native/Updates/ReleasePolicy.swift').read_text():
    sys.exit("Key mismatch")
archive=Path(sys.argv[1])
with zipfile.ZipFile(archive) as z:
    meta=plistlib.loads(z.read("Ada Kurulumu.app/Contents/Info.plist"))
v,b=meta["CFBundleShortVersionString"],meta["CFBundleVersion"]
if not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+',v) or not b.isdecimal():
    sys.exit("Invalid version")
for file in ["Info.plist","Installer/Info.plist"]:
    info=plistlib.loads((root/file).read_bytes())
    if (info["CFBundleShortVersionString"],info["CFBundleVersion"])!=(v,b):
        sys.exit("Build mismatch")
line=f"ADA1 {b} {v} {hashlib.sha256(archive.read_bytes()).hexdigest()}"
print(line,base64.b64encode(k.sign(line.encode())).decode())
