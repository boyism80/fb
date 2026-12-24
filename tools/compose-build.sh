#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE_FILE="$ROOT/infra/compose/docker-compose.yml"
ENV_FILE="$ROOT/infra/compose/.env"

if [[ -f "$ENV_FILE" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$ENV_FILE"
    set +a
fi

BUILD_TYPE="${BUILD_TYPE:-Release}"

bash "$ROOT/tools/update-assets.sh"

echo "Building fb/data:local..."
docker buildx build --load -t fb/data:local -f "$ROOT/server/fb/data/Dockerfile" "$ROOT"

echo "Building fb/build:local (this may take a long time on first run)..."
docker buildx build --load \
    --build-arg BUILD_TYPE="$BUILD_TYPE" \
    -t fb/build:local \
    -f "$ROOT/server/fb/Dockerfile" \
    "$ROOT"

for service in gateway login game; do
    echo "Building fb/$service-symbols:local..."
    docker buildx build --load \
        --target symbols \
        --build-arg BUILD_TYPE="$BUILD_TYPE" \
        --build-arg BUILD_IMAGE=fb/build:local \
        --build-arg DATA_IMAGE=fb/data:local \
        -t "fb/$service-symbols:local" \
        -f "$ROOT/server/$service/Dockerfile" \
        "$ROOT"
done

echo "Building fb/crash-watch:local..."
docker buildx build --load \
    --build-arg GATEWAY_SYMBOLS=fb/gateway-symbols:local \
    --build-arg LOGIN_SYMBOLS=fb/login-symbols:local \
    --build-arg GAME_SYMBOLS=fb/game-symbols:local \
    -t fb/crash-watch:local -f "$ROOT/infra/crash-watch/Dockerfile" "$ROOT/infra/crash-watch"

echo "Building application images via compose..."
docker compose -f "$COMPOSE_FILE" --profile app build

echo "Done. Images tagged fb/*:local are ready."
