#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=12.0
app=build/MenuLite.app/Contents
mkdir -p "$app/MacOS"
mkdir -p "$app/Resources"
swift scripts/icon.swift
iconutil -c icns build/AppIcon.iconset -o "$app/Resources/AppIcon.icns"
for arch in x86_64 arm64; do
    clang -arch "$arch" -O2 -Wall -Wextra -c Sources/Metrics.c -o "build/Metrics-$arch.o"
    swiftc -j 4 -target "$arch-apple-macosx12.0" -O -import-objc-header Sources/Metrics.h Sources/*.swift "build/Metrics-$arch.o" -o "build/MenuLite-$arch"
done
lipo -create build/MenuLite-x86_64 build/MenuLite-arm64 -output "$app/MacOS/MenuLite"
lipo "$app/MacOS/MenuLite" -verify_arch x86_64 arm64
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string></array>
<key>CFBundleIdentifier</key><string>io.github.0x01111.MenuLite</string>
<key>CFBundleExecutable</key><string>MenuLite</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>4</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>12.0</string>
</dict></plist>
PLIST
plutil -lint "$app/Info.plist"
codesign --force --sign - build/MenuLite.app
codesign --verify --strict build/MenuLite.app
