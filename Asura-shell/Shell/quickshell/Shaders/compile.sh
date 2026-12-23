#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QSB=""

for candidate in /usr/lib64/qt6/bin/qsb /usr/lib/qt6/bin/qsb "$(command -v qsb 2>/dev/null || true)"; do
    if [[ -n "$candidate" && -x "$candidate" ]]; then
        QSB="$candidate"
        break
    fi
done

if [[ -z "$QSB" ]]; then
    echo "Error: Qt6 qsb tool not found." >&2
    exit 1
fi

for frag in liquid_blob.frag liquid_battery.frag liquid_emerge_v3.frag bar_liquid_relocate_v2.frag dock_liquid_relocate_v4.frag liquid_update_curtain.frag theme_liquid_wipe.frag; do
    "$QSB" \
        --glsl "100es,120,150" \
        --hlsl 50 \
        --msl 12 \
        -o "$DIR/${frag}.qsb" \
        "$DIR/${frag}"
    echo "Compiled $DIR/${frag}.qsb"
done
