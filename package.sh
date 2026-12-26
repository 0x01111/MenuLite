#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./test.sh
./build.sh
codesign --verify --deep --strict build/MenuLite.app
plutil -lint build/MenuLite.app/Contents/Info.plist
cd build
stage=$(mktemp -d ./stage.XXXXXX)
trap 'rm -rf "$stage"' EXIT
name="MenuLite-1.0.0-Universal"
ditto MenuLite.app "$stage/MenuLite.app"
ln -s /Applications "$stage/Applications"
hdiutil create -srcfolder "$stage" -format UDZO -volname MenuLite -ov "$name.dmg"
hdiutil verify "$name.dmg"
ditto -c -k --keepParent MenuLite.app "$name.zip"
unzip -tq "$name.zip"
LC_ALL=C shasum -a 256 "$name.dmg" "$name.zip" > "$name.sha256"
if [[ "${SIGN_RELEASE:-0}" == 1 ]]; then
    (cd .. && swift scripts/sign.swift "build/$name.zip")
fi
if [[ "${SIGN_RELEASE:-0}" == 1 ]]; then
    cd ..
    swiftc -import-objc-header Sources/Metrics.h Sources/{Analysis,Updater,Details,Sampler}.swift build/test.o Tests/UpdateCheck.swift -o build/check-update
    build/check-update
fi
