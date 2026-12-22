#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

if swift build -c release >/dev/null 2>&1; then
    BIN=".build/release/TinyClip"
else
    mkdir -p .build
    FRAMEWORKS=(-framework AppKit -framework SwiftUI -framework Carbon)
    SOURCES=(Sources/TinyClip/*.swift)
    swiftc -O -target x86_64-apple-macosx12.0 "${FRAMEWORKS[@]}" "${SOURCES[@]}" -o .build/TinyClip-x86_64
    swiftc -O -target arm64-apple-macosx12.0 "${FRAMEWORKS[@]}" "${SOURCES[@]}" -o .build/TinyClip-arm64
    lipo -create -output .build/TinyClip .build/TinyClip-x86_64 .build/TinyClip-arm64
    BIN=".build/TinyClip"
fi

rm -rf TinyClip.app
mkdir -p TinyClip.app/Contents/MacOS TinyClip.app/Contents/Resources
cp "$BIN" TinyClip.app/Contents/MacOS/TinyClip
cp Info.plist TinyClip.app/Contents/Info.plist
cp AppIcon.icns TinyClip.app/Contents/Resources/AppIcon.icns
cp MenuBarIcon.png TinyClip.app/Contents/Resources/MenuBarIcon.png

echo "Built TinyClip.app"
