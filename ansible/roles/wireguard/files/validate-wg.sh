#!/usr/bin/env bash
set -euo pipefail
umask 077
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cp "$1" "$work/wg0.conf"
wg-quick strip "$work/wg0.conf" > "$work/native"
# Parse keys and routes on an ephemeral interface with no physical links.
unshare --net bash -es -- "$work/native" <<'CHECK'
ip link add check0 type wireguard
wg setconf check0 "$1"
CHECK
