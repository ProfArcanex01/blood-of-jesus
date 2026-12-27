#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${OUTPUT_DIR:-dist}/Blood of Jesus.app"
mkdir -p build/Drop.iconset "$app/Contents/"{Resources,MacOS}
blood build vigil --emit staticlib --emit-header build/core.h -o build/libcore.a
flags=(-arch arm64 -mmacosx-version-min=15.0 -O2 -fobjc-arc -Wall -framework AppKit)
xcrun clang "${flags[@]}" native/icon.m -o build/icon
build/icon
iconutil -c icns build/Drop.iconset -o "$app/Contents/Resources/Drop.icns"
cp native/Info.plist "$app/Contents/"
xcrun clang "${flags[@]}" -Ibuild native/App.m build/libcore.a -framework AVFoundation -framework UserNotifications -framework ServiceManagement -o build/Vigil
mv build/Vigil "$app/Contents/MacOS/Vigil"
codesign --force --sign - --options runtime "$app"
codesign --verify --strict --deep "$app"
ditto -c -k --sequesterRsrc --keepParent "$app" "${app%.app}.zip"
