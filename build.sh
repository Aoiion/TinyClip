#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

ARCH="$(uname -m)"
case "$ARCH" in
    arm64) TARGET="arm64-apple-macosx12.0" ;;
    *) TARGET="x86_64-apple-macosx12.0" ;;
esac

if swift build -c release >/dev/null 2>&1; then
    BIN=".build/release/TinyClip"
else
    mkdir -p .build
    swiftc -parse-as-library -O -target "$TARGET" \
        -framework AppKit -framework SwiftUI -framework Carbon \
        Sources/TinyClip/*.swift -o .build/TinyClip
    BIN=".build/TinyClip"
fi

rm -rf TinyClip.app
mkdir -p TinyClip.app/Contents/MacOS
cp "$BIN" TinyClip.app/Contents/MacOS/TinyClip
cp Info.plist TinyClip.app/Contents/Info.plist

echo "Built TinyClip.app"
