#!/bin/bash
# Builds ScreenTranslator.app from the Swift package.
# Requires: Xcode Command Line Tools (xcode-select --install) on macOS 13+.
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Building (release)..."
swift build -c release

APP="build/ScreenTranslator.app"
BIN=".build/release/ScreenTranslator"

echo "==> Assembling app bundle at ${APP}..."
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "${BIN}" "${APP}/Contents/MacOS/ScreenTranslator"
cp Resources/Info.plist "${APP}/Contents/Info.plist"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "${APP}/Contents/Resources/"
printf 'APPL????' > "${APP}/Contents/PkgInfo"

# Strip extended attributes (resource forks / Finder info). iCloud Drive adds
# these to files under ~/Documents, and codesign refuses to sign a bundle that
# carries them ("resource fork, Finder information, or similar detritus not
# allowed"). Clearing them keeps the build working inside an iCloud folder.
xattr -cr "${APP}"

# Prefer a stable signing identity (Apple Development certificate from Xcode):
# with it, macOS keeps the Screen Recording permission across rebuilds.
# Falls back to ad-hoc signing (permission resets on every rebuild).
IDENTITY=$( (security find-identity -v -p codesigning 2>/dev/null | grep -m1 "Apple Development" | awk '{print $2}') || true )
if [ -n "${IDENTITY}" ]; then
  echo "==> Code signing with Apple Development certificate..."
  codesign --force --sign "${IDENTITY}" "${APP}"
else
  echo "==> Ad-hoc code signing (no certificate found)..."
  codesign --force --sign - "${APP}"
fi

echo ""
echo "Done. Launch with:  open ${APP}"
echo "Tip: move it to /Applications if you like:  cp -R ${APP} /Applications/"
