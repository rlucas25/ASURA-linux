#!/usr/bin/env bash
set -euo pipefail

ASURA_DIR="${HOME}/.local/share/asura"
CLI_TARGET="${ASURA_DIR}/cli/main.py"
BIN_LINK="${HOME}/.local/bin/asura"
RAW_BASE="https://raw.githubusercontent.com/rlucas25/ASURA-linux/main/Asura-shell/cli"

for cmd in curl python3; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: '$cmd' is required to update ASURA Shell." >&2
        exit 1
    fi
done

mkdir -p "${ASURA_DIR}/cli" "${HOME}/.local/bin"

echo "Downloading latest ASURA updater..."
curl -fsSL "${RAW_BASE}/main.py" -o "${CLI_TARGET}"
curl -fsSL "${RAW_BASE}/migrations.py" -o "${ASURA_DIR}/cli/migrations.py"
chmod +x "${CLI_TARGET}" "${ASURA_DIR}/cli/migrations.py"

ln -sf "${CLI_TARGET}" "${BIN_LINK}"

exec python3 "${CLI_TARGET}" update "$@"
