#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

if swift build -c release >/dev/null 2>&1; then
    BIN=".build/release/AoiClip"
else
    mkdir -p .build
    FRAMEWORKS=(-framework AppKit -framework SwiftUI -framework Carbon)
    SOURCES=(Sources/AoiClip/*.swift)
    swiftc -O -target x86_64-apple-macosx12.0 "${FRAMEWORKS[@]}" "${SOURCES[@]}" -o .build/AoiClip-x86_64
    swiftc -O -target arm64-apple-macosx12.0 "${FRAMEWORKS[@]}" "${SOURCES[@]}" -o .build/AoiClip-arm64
    lipo -create -output .build/AoiClip .build/AoiClip-x86_64 .build/AoiClip-arm64
    BIN=".build/AoiClip"
fi

rm -rf AoiClip.app
mkdir -p AoiClip.app/Contents/MacOS AoiClip.app/Contents/Resources
cp "$BIN" AoiClip.app/Contents/MacOS/AoiClip
cp Info.plist AoiClip.app/Contents/Info.plist
cp AppIcon.icns AoiClip.app/Contents/Resources/AppIcon.icns
cp MenuBarIcon.png AoiClip.app/Contents/Resources/MenuBarIcon.png

# ad-hoc 签名：无需开发者账号，避免「完全未签名」引发的异常；
# 如需彻底消除 Gatekeeper 提示，仍需 Developer ID 签名与公证。
codesign --force --deep --sign - AoiClip.app

echo "Built AoiClip.app"
