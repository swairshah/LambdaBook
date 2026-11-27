#!/bin/bash
# Build LambdaBook and package it into build/LambdaBook.app
#
#   scripts/bundle.sh          build release .app bundle
#   scripts/bundle.sh --run    build and launch build/LambdaBook.app
set -euo pipefail
cd "$(dirname "$0")/.."

MODE="${1:-}"
APP="build/LambdaBook.app"

swift build -c release --product LambdaBookApp
BIN="$(swift build -c release --show-bin-path)"

if [ ! -x "$BIN/LambdaBookApp" ]; then
  echo "error: release binary not found at $BIN/LambdaBookApp"
  exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/LambdaBookApp" "$APP/Contents/MacOS/LambdaBook"
cp resources/Info.plist "$APP/Contents/Info.plist"
if [ -f resources/AppIcon.icns ]; then
  cp resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
cp -R Content "$APP/Contents/Resources/Content"
if [ -d resources/fonts ]; then
  cp -R resources/fonts "$APP/Contents/Resources/Fonts"
fi

# Copy SwiftPM resource bundles (including SwiftMath_SwiftMath.bundle for LaTeX fonts)
for bundle in "$BIN"/*.bundle; do
  if [ -d "$bundle" ]; then
    cp -R "$bundle" "$APP/Contents/Resources/"
  fi
done

echo -n "APPL????" > "$APP/Contents/PkgInfo"

codesign --force --sign - --identifier dev.swair.lambdabook "$APP" >/dev/null 2>&1 || true
echo "Bundled: $APP"

if [ "$MODE" = "--run" ]; then
  pkill -x LambdaBook >/dev/null 2>&1 || true
  sleep 0.3
  open "$APP"
fi
