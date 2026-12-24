#!/usr/bin/env bash
set -euo pipefail
if (( $# != 6 )); then
  echo "Usage: $0 user@probe interface domain address port scheme" >&2
  exit 2
fi
[[ $1 =~ ^[a-zA-Z0-9_.-]+@[a-zA-Z0-9.-]+$ && $1 != -* ]]
[[ $2 =~ ^[a-zA-Z0-9_-]+$ && $3 =~ ^[a-zA-Z0-9.-]+$ ]]
[[ $4 =~ ^[0-9.]+$ && $5 =~ ^[0-9]+$ && $6 =~ ^https?$ ]]
ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=10 "$1" \
  bash -s -- "$2" "$3" "$4" "$5" "$6" <<'PROBE'
set -euo pipefail
ip -4 route get "$3" | grep -Fq "dev $1 "
curl --noproxy '*' --fail --silent --show-error --max-time 10 \
  --resolve "$2:$4:$3" "$5://$2:$4/" | grep -F 'Infrastructure field guide' >/dev/null
echo "Application reachable through $1"
PROBE
