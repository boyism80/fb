#!/usr/bin/env bash
set -euo pipefail

BRANCH=${1:-develop}

cd "$(dirname "$0")/.."
source tools/git-token.sh

git fetch origin
if ! git rev-parse --verify --quiet "refs/remotes/origin/$BRANCH" > /dev/null; then
    echo "origin has no branch $BRANCH"
    exit 1
fi

git reset --hard
git clean -fxd
git checkout -B "$BRANCH" "origin/$BRANCH"
git submodule foreach 'git reset --hard; git clean -fxd'
git submodule foreach git fetch
git submodule update --init --recursive --remote --force

if [ -f tools/update-assets.sh ]; then
    bash tools/update-assets.sh
fi

cd infra/pulumi
npm install
