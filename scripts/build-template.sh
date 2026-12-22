#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../infrastructure/packer"
: "${PROXMOX_USERNAME:?Supply the Packer token identity}"
: "${PROXMOX_TOKEN:?Supply the Packer token secret}"
umask 077
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export PKR_VAR_build_key="$work/build"
ssh-keygen -q -t ed25519 -N '' -C packer -f "$PKR_VAR_build_key"
packer validate -var-file=proxmox.pkrvars.hcl .
packer build -var-file=proxmox.pkrvars.hcl .
