from pathlib import Path
import sys, plistlib
bundle=Path(sys.argv[1])/'Contents'
binary=(bundle/'MacOS/Ada').read_bytes()
store=plistlib.loads((bundle/'Info.plist').read_bytes())['CFBundleIdentifier'].endswith('.store')
assert (bundle/'Resources/Sozlesme.txt').read_bytes()==Path('Sozlesme.txt').read_bytes()
assert (bundle/'Resources/Player.js').exists()!=store
for symbol in [b'IOHIDDeviceSetInputValueMatching',b'IOHIDDeviceCopyMatchingElements',b'CGRequestListenEventAccess',b'AXUIElementCreateApplication',b'CGEventTapCreate',b'CGEventPost',b'/usr/bin/osascript',b'/usr/bin/shortcuts',b'SkyLight.framework',b'/usr/sbin/screencapture']:
    assert (symbol in binary)!=store,symbol
assert b'SecItemCopyMatching' in binary
assert b'SecItemAdd' in binary
assert b'URLSession.shared' not in b''.join(p.read_bytes() for p in Path('Native').rglob('*.swift'))
assert 'default-src \'none\'' in (bundle/'Resources/Ada.html').read_text()
print('Variant and privacy checks passed',sys.argv[1])
for marker in [b"api.github.com/repos/", b"release-assets.githubusercontent.com", b"XUA3caO5gddp8weymYTo+Ai2+4rXqR6LZ4ObXgBiEYQ="]:
    assert (marker in binary) != store, marker
for code in ['tr','en','zh-Hans','ja','es','fr','de','ko']:
    path=bundle/'Resources'/(code+'.lproj')
    for name in ['Ada.html','Wheel.html','Localizable.strings','InfoPlist.strings']:
        assert (path/name).read_bytes()==(Path('Localized')/path.name/name).read_bytes(), (code,name)
