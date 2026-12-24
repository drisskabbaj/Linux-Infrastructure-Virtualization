#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../applications/demo"
export COMPOSE_PROJECT_NAME="demo-check-$$"
trap 'docker compose down --remove-orphans' EXIT
docker compose up -d --wait --wait-timeout 90
curl --noproxy '*' -fsS "http://127.0.0.1:${BACKEND_PORT:-8080}/" | grep -F 'Infrastructure field guide' >/dev/null
