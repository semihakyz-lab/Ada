#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="Ada Kurulumu.app"
codesign --verify --strict Ada.app
work=$(mktemp -d)
out="$work/$app/Contents"
mkdir -p "$out"/{Resources,MacOS}
cp Installer/Info.plist "$out/"
cp Ada.icns Sozlesme.txt "$out/Resources/"
python3 Release/pack.py Ada.app "$out/Resources/Payload.zip"
digest=$(shasum -a 256 "$out/Resources/Payload.zip" | cut -d' ' -f1)
echo "let payloadDigest=\"$digest\"" > "$work/Digest.swift"
echo "let executableDigest=\"$(shasum -a 256 Ada.app/Contents/MacOS/Ada | cut -d' ' -f1)\"" >> "$work/Digest.swift"
for arch in x86_64 arm64; do
  xcrun swiftc -swift-version 5 -O -target "$arch-apple-macosx12.0" -sdk "$(xcrun --sdk macosx --show-sdk-path)" Native/Updates/ArchiveGuard.swift Installer/*.swift "$work/Digest.swift" -o "$work/$arch"
done
xcrun lipo -create "$work/arm64" "$work/x86_64" -output "$out/MacOS/AdaSetup"
sign=(--options runtime --sign "${ADA_IDENTITY:--}")
if [[ -n "${ADA_IDENTITY:-}" ]]; then sign+=(--timestamp); fi
codesign "${sign[@]}" "$work/$app"
codesign --verify --strict "$work/$app"
if [[ -n "${ADA_NOTARY_PROFILE:-}" ]]; then
  [[ -n "${ADA_IDENTITY:-}" ]]
  ditto -c -k --keepParent "$work/$app" "$work/submit.zip"
  xcrun notarytool submit "$work/submit.zip" --keychain-profile "$ADA_NOTARY_PROFILE" --wait --output-format plist > "$work/result.plist"
  [[ $(/usr/libexec/PlistBuddy -c 'Print :status' "$work/result.plist") == Accepted ]]
  xcrun stapler staple "$work/$app"
  xcrun stapler validate "$work/$app"
fi
python3 Release/pack.py "$work/$app" Ada-Kur.zip
