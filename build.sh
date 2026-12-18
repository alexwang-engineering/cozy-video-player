#!/bin/bash
# Builds "Tonight.app" into build/ with the Command Line Tools (no Xcode needed),
# then runs the self-test. Add --install to copy the app into ~/Applications.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Tonight.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Built for the macOS that Info.plist promises (LSMinimumSystemVersion), not just the one doing the building.
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.0" Sources/*.swift \
  -framework Cocoa -framework AVKit -framework AVFoundation \
  -o "$APP/Contents/MacOS/Tonight"

cp Info.plist "$APP/Contents/Info.plist"
iconutil -c icns AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP" >/dev/null 2>&1 || echo "Note: the app was not signed; macOS may ask before opening it."

"$APP/Contents/MacOS/Tonight" --self-test

if [[ "${1:-}" == "--install" ]]; then
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/Tonight.app"
  cp -R "$APP" "$HOME/Applications/"
  echo "Installed in ~/Applications."
fi
echo "Built $APP"
