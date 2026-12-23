#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ -d assets/.git ]]; then
    git -C assets pull --ff-only
else
    git clone https://github.com/boyism80/fb-assets assets
fi

rm -rf resources/maps
cp -R assets/overlay/. .
cp resources/meta/Meta.dat resources/meta/SObj.tbl server/game/
cp resources/meta/Meta.dat server/login/
