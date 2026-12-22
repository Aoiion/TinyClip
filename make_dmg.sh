#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

OUT="${1:-TinyClip.dmg}"
DMGBUILD_DIR="${DMGBUILD_DIR:-}"

if [ -n "$DMGBUILD_DIR" ]; then
    export PYTHONPATH="$DMGBUILD_DIR${PYTHONPATH:+:$PYTHONPATH}"
fi

if python3 -c "import dmgbuild" >/dev/null 2>&1; then
    python3 -m dmgbuild -s dmg-settings.py TinyClip "$OUT"
    echo "Built guided dmg: $OUT"
else
    echo "dmgbuild 不可用，回退到基础 dmg 打包" >&2
    hdiutil create -volname TinyClip -srcfolder TinyClip.app -ov -format UDZO "$OUT"
fi

hdiutil verify "$OUT" >/dev/null
