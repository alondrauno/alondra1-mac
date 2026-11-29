#!/bin/sh
# Builds "Alondra1 Dev.app" (DEV only) from the SwiftPM executable: Info.plist, icon, resources, sandbox
# entitlements and an ad-hoc signature (no Developer ID is used or needed for local and CI DEV builds).
# Usage: scripts/build-app.sh [debug|release]   Output: build/Alondra1 Dev.app and build/Alondra1-Dev-macOS.zip
set -eu
cd "$(dirname "$0")/.."
CONFIG="${1:-release}"
swift build -c "$CONFIG" --product Alondra1Mac
BIN="$(swift build -c "$CONFIG" --show-bin-path)"
APP="build/Alondra1 Dev.app"
# SCREENSHOTS=1: an unsandboxed copy used only by scripts/screenshots.sh to write PNGs into the repository.
ENTITLEMENTS="App/Alondra1.entitlements"
if [ "${SCREENSHOTS:-0}" = 1 ]; then APP="build/Alondra1 Dev Screenshots.app"; ENTITLEMENTS=""; fi
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/Alondra1Mac" "$APP/Contents/MacOS/"
# SwiftPM resource bundles (notes editor, brand images, GRDB privacy manifest)
for b in "$BIN"/*.bundle; do [ -e "$b" ] && cp -R "$b" "$APP/Contents/Resources/"; done
COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
sed -e "s/BUILD_NUMBER/$BUILD/" -e "s/GIT_COMMIT/$COMMIT/" App/Info.plist > "$APP/Contents/Info.plist"
if [ -f App/AppIcon.icns ]; then cp App/AppIcon.icns "$APP/Contents/Resources/"; fi
if [ -n "$ENTITLEMENTS" ]; then
  codesign --force --deep --sign - --entitlements "$ENTITLEMENTS" --options runtime "$APP"
else
  codesign --force --deep --sign - "$APP"
fi
codesign --verify --deep --strict "$APP"
if [ "${SCREENSHOTS:-0}" != 1 ]; then
  (cd build && rm -f Alondra1-Dev-macOS.zip && ditto -c -k --keepParent "Alondra1 Dev.app" Alondra1-Dev-macOS.zip)
fi
echo "Built $APP ($COMMIT)"
