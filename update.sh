#!/usr/bin/env bash
set -euo pipefail

ASURA_DIR="${HOME}/.local/share/asura"
CLI_TARGET="${ASURA_DIR}/cli/main.py"
BIN_LINK="${HOME}/.local/bin/asura"

BRANCH=""
ARGS=("$@")
for ((i = 0; i < ${#ARGS[@]}; i++)); do
    case "${ARGS[i]}" in
        --branch)
            if (( i + 1 < ${#ARGS[@]} )); then
                BRANCH="${ARGS[i+1]}"
            fi
            ;;
        --branch=*)
            BRANCH="${ARGS[i]#--branch=}"
            ;;
    esac
done

if [[ -z "${BRANCH}" && -n "${ASURA_BRANCH:-}" ]]; then
    BRANCH="${ASURA_BRANCH}"
fi
if [[ -z "${BRANCH}" && -f "${ASURA_DIR}/.asura_branch" ]]; then
    BRANCH="$(head -n 1 "${ASURA_DIR}/.asura_branch" | tr -d '[:space:]')"
fi
if [[ -z "${BRANCH}" ]]; then
    BRANCH="main"
fi

if [[ ! "${BRANCH}" =~ ^[A-Za-z0-9._/-]+$ ]] || [[ "${BRANCH}" == *".."* ]] || [[ "${BRANCH}" == -* ]] || [[ "${BRANCH}" == /* ]] || [[ "${BRANCH}" == */ ]]; then
    echo "Error: Invalid branch name '${BRANCH}'." >&2
    exit 1
fi

RAW_BASE="https://raw.githubusercontent.com/rlucas25/ASURA-linux/${BRANCH}/Asura-shell/cli"

for cmd in curl python3; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: '$cmd' is required to update ASURA Shell." >&2
        exit 1
    fi
done

mkdir -p "${ASURA_DIR}/cli" "${HOME}/.local/bin"

echo "Downloading latest ASURA updater (branch: ${BRANCH})..."
curl -fsSL "${RAW_BASE}/main.py" -o "${CLI_TARGET}"
curl -fsSL "${RAW_BASE}/migrations.py" -o "${ASURA_DIR}/cli/migrations.py"
chmod +x "${CLI_TARGET}" "${ASURA_DIR}/cli/migrations.py"

ln -sf "${CLI_TARGET}" "${BIN_LINK}"

ASURA_BRANCH="${BRANCH}" exec python3 "${CLI_TARGET}" update "$@"
