#!/bin/bash
# Build a separate copy of the core so QA never replaces an open app.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/qa
blood --version
blood check
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release
BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --asan
blood build vigil --emit staticlib --emit-header build/qa/core.h -o build/qa/core.a
xcrun clang -arch arm64 -Wall -Werror -Ibuild/qa scripts/abi.c build/qa/core.a -o build/qa/abi
build/qa/abi
xcrun clang -arch arm64 -Wall -Werror -mmacosx-version-min=15.0 -fobjc-arc -Ibuild/qa -fsyntax-only native/App.m native/icon.m scripts/measure.m
plutil -lint native/Info.plist
app="dist/Blood of Jesus.app"
if [[ -d "$app" ]]; then
    codesign --verify --strict --deep "$app"
    lipo -verify_arch arm64 "$app/Contents/MacOS/Vigil"
    test -s "$app/Contents/Resources/Drop.icns"
fi
