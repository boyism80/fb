#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ -d assets/.git ]]; then
    git -C assets pull --ff-only
else
    git clone https://github.com/boyism80/fb-assets assets
fi

cp -R assets/overlay/. .
