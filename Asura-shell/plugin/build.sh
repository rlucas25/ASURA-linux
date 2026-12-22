#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${PLUGIN_DIR}/build"
TARGET_QML_DIR="${1:-${PLUGIN_DIR}/../Shell/quickshell/Asura/Liquid}"

for tool in cmake g++; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Warning: '$tool' not found; skipping Asura.Liquid C++ plugin build (QML fallback will be used)." >&2
        exit 0
    fi
done

GENERATOR_ARGS=()
if command -v ninja >/dev/null 2>&1; then
    GENERATOR_ARGS=(-G Ninja)
fi

if ! cmake -S "$PLUGIN_DIR" -B "$BUILD_DIR" "${GENERATOR_ARGS[@]}" -DCMAKE_BUILD_TYPE=Release; then
    echo "Warning: CMake configure failed (missing qt6-qtdeclarative-devel / qt6-declarative?); QML fallback will be used." >&2
    exit 1
fi

cmake --build "$BUILD_DIR" --parallel

mkdir -p "$TARGET_QML_DIR"
cp -f "$BUILD_DIR/qml/Asura/Liquid/qmldir" "$TARGET_QML_DIR/"
for f in "$BUILD_DIR/qml/Asura/Liquid/"*.so "$BUILD_DIR/qml/Asura/Liquid/"*.qmltypes "$BUILD_DIR/"libasura_liquid.so*; do
    if [[ -f "$f" ]]; then
        cp -f "$f" "$TARGET_QML_DIR/"
    fi
done

echo "Installed Asura.Liquid C++ plugin to $TARGET_QML_DIR"
