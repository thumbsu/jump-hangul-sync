#!/usr/bin/env bash

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="${HOME}/.hammerspoon"
ASSET_DIR="${TARGET_DIR}/assets"

mkdir -p "${TARGET_DIR}" "${ASSET_DIR}"

cp "${REPO_DIR}/hammerspoon/jump_hangul_sync.lua" "${TARGET_DIR}/jump_hangul_sync.lua"
cp "${REPO_DIR}/assets/rabbit-runner-16.png" "${ASSET_DIR}/rabbit-runner-16.png"
cp "${REPO_DIR}/init.lua.example" "${TARGET_DIR}/jump_hangul_sync.init.lua.example"

if [[ ! -f "${TARGET_DIR}/init.lua" ]]; then
  cp "${REPO_DIR}/init.lua.example" "${TARGET_DIR}/init.lua"
  echo "Created ${TARGET_DIR}/init.lua"
else
  echo "Left existing ${TARGET_DIR}/init.lua untouched"
  echo "Example saved to ${TARGET_DIR}/jump_hangul_sync.init.lua.example"
fi

echo "Installed jump_hangul_sync.lua and rabbit-runner-16.png"
echo "Reload Hammerspoon and grant Accessibility/Input Monitoring if prompted."
