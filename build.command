#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
targetName=${1:-Direct}
if [[ "${ADA_DISTRIBUTION:-0}" == 1 ]]; then
  [[ "${ADA_IDENTITY:-}" == "Developer ID Application:"* && -n "${ADA_TEAM_ID:-}" ]] || { echo "Dağıtım için Developer ID ve takım kimliği gerekiyor."; exit 1; }
fi
flags=()
case "$targetName" in
  Direct) app=Ada.app ;;
  Store) app=Ada-Store.app; flags=(-DAPP_STORE) ;;
  *) echo "Direct veya Store seç"; exit 2 ;;
esac
python3 prepare.py
dest="$app/Contents"
mkdir -p "$dest"/{Resources,MacOS}
cp -R Ambience "$dest/Resources/"
cp Info.plist "$dest/"
cp -R Localized/*.lproj "$dest/Resources/"
cp Wheel.html Ada.html Ada.icns Sozlesme.txt Lucide-LICENSE.txt "$dest/Resources/"
if [ "$targetName" = Direct ]; then
  cp Player.js "$dest/Resources/"
else
  /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier local.ada.island.store' "$dest/Info.plist"
  /usr/libexec/PlistBuddy -c 'Delete :NSAppleEventsUsageDescription' "$dest/Info.plist"
fi
objdir=$(mktemp -d)
sdk=$(xcrun --sdk macosx --show-sdk-path)
for arch in arm64 x86_64; do
  target="$arch-apple-macosx12.0"
  xcrun clang -target "$target" -isysroot "$sdk" -Os -fobjc-arc -fblocks ${flags[@]+"${flags[@]}"} -c main.m -o "$objdir/$arch.o"
  xcrun swiftc -swift-version 5 -sdk "$sdk" -target "$target" -O -module-name AdaNative ${flags[@]+"${flags[@]}"} Native/*/*.swift "$objdir/$arch.o" \
    -framework ScreenCaptureKit -framework AVFAudio -framework CoreMedia -framework Security -framework CryptoKit -framework SwiftUI -framework ServiceManagement -framework CoreServices -framework IOKit -framework ApplicationServices -framework CoreAudio -framework AVFoundation \
    -framework EventKit -framework Metal -framework QuartzCore -framework Vision -framework AudioToolbox -framework Cocoa \
    -framework WebKit -framework CoreBluetooth -framework IOBluetooth -framework Carbon -framework ImageIO -framework CoreGraphics -o "$objdir/$arch"
done
xcrun lipo -create "$objdir/arm64" "$objdir/x86_64" -output "$dest/MacOS/Ada"
sign=(--force --options runtime --entitlements "$targetName.entitlements" --sign "${ADA_IDENTITY:--}")
if [ -n "${ADA_IDENTITY:-}" ]; then sign+=(--timestamp); fi
codesign "${sign[@]}" "$app"
codesign --verify --strict "$app"
if [[ "${ADA_DISTRIBUTION:-0}" == 1 ]]; then
  codesign -dv --verbose=4 "$app" 2>&1 | grep -Fx "TeamIdentifier=$ADA_TEAM_ID"
fi
if [ -n "${ADA_NOTARY_PROFILE:-}" ]; then
  [ "$targetName" = Direct ] && [ -n "${ADA_IDENTITY:-}" ] || exit 2
  ditto -c -k --keepParent "$app" "$objdir/submit.zip"
  xcrun notarytool submit "$objdir/submit.zip" --keychain-profile "$ADA_NOTARY_PROFILE" --wait --output-format plist > "$objdir/result.plist"
  [ "$(/usr/libexec/PlistBuddy -c 'Print :status' "$objdir/result.plist")" = Accepted ] || exit 1
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
fi
echo "$app hazır."
