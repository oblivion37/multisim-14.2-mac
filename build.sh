#!/bin/bash
# Builds "Multisim 14.2.app" and the disk image people download.
#
# Copyright (C) 2026  the Multisim 14.2 for Mac contributors
# GNU General Public License, version 3 or later. See the LICENSE file.
#
# Needs a Mac with Apple silicon, macOS 27 and Apple's Command Line Tools
# (xcode-select --install). Everything it makes goes into the build folder.
#
#   ./build.sh
#
# With an Apple Developer ID, sign and notarize as well, so that macOS opens the
# app without a warning:
#
#   SIGN_AS="Developer ID Application: Name (TEAM)" NOTARY_PROFILE=name ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

NAME="Multisim 14.2"
OUT="$PWD/build"
APP="$OUT/$NAME.app"
DMG="$OUT/Multisim-14.2-for-Mac.dmg"  # no version, so that the download link stays the same
SIGN_AS="${SIGN_AS:--}"

rm -rf "${OUT:?}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/licenses"

echo "==> Compiling"
swiftc -O -swift-version 5 -target arm64-apple-macos15.0 -framework AppKit -framework SwiftUI \
  -o "$APP/Contents/MacOS/$NAME" app/Sources/*.swift
swiftc -O -swift-version 5 -framework AppKit -o "$OUT/art" tools/art.swift

echo "==> Drawing the icon and the background"
"$OUT/art" icon "$OUT/AppIcon.iconset"
iconutil -c icns -o "$APP/Contents/Resources/AppIcon.icns" "$OUT/AppIcon.iconset"
"$OUT/art" background "$OUT/background.png"

echo "==> Putting the app together"
cp app/Info.plist "$APP/Contents/Info.plist"
cp app/Resources/setup.sh app/Resources/standin-font.pl app/Resources/hitech.cs app/Resources/multisim-fixes.cs \
  "$APP/Contents/Resources/"
cp LICENSE NOTICE.md "$APP/Contents/Resources/licenses/"
chmod 755 "$APP/Contents/Resources/setup.sh"
xattr -cr "$APP"
if [[ "$SIGN_AS" == - ]]; then
  codesign --force --sign - "$APP"
else
  codesign --force --options runtime --timestamp --sign "$SIGN_AS" "$APP"
fi
codesign --verify --strict "$APP"

echo "==> Making the disk image"
# Made in /tmp, because Finder's layout file remembers the path it was made at,
# and that would put the name of your home folder in the public file.
WORK="$(mktemp -d /tmp/multisim-dmg.XXXXXX)"
MOUNT="$WORK/volume"
trap 'hdiutil detach -quiet "$MOUNT" 2>/dev/null || true; rm -rf "${WORK:?}"' EXIT
hdiutil create -quiet -size 40m -fs HFS+ -volname "$NAME" -layout NONE "$WORK/working.dmg"
hdiutil attach -quiet -nobrowse -noautoopen -mountpoint "$MOUNT" "$WORK/working.dmg"
ditto "$APP" "$MOUNT/$NAME.app"
ln -s /Applications "$MOUNT/Applications"
mkdir "$MOUNT/.background"
cp "$OUT/background.png" "$MOUNT/.background/background.png"
python3 tools/window_layout.py "$MOUNT" "$MOUNT/.background/background.png"
sync
hdiutil detach -quiet "$MOUNT"
hdiutil convert -quiet "$WORK/working.dmg" -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -rf "${WORK:?}"
trap - EXIT

if [[ "$SIGN_AS" != - ]]; then
  codesign --force --timestamp --sign "$SIGN_AS" "$DMG"
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    echo "==> Notarizing"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
  fi
fi

(cd "$OUT" && shasum -a 256 "$(basename "$DMG")" | tee SHA256SUMS.txt)
echo "==> Done: $DMG"
