#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export ANSIBLE_CONFIG="$PWD/ansible/ansible.cfg"
export ANSIBLE_INVENTORY="$work/hosts.yml"
inventory=ansible/inventories/lab
cp "$inventory/hosts.yml.example" "$ANSIBLE_INVENTORY"
cp -R "$inventory/group_vars" "$work/"
yamllint . "$inventory/hosts.yml.example"
ansible-inventory --graph
for playbook in ansible/playbooks/*.yml; do
  ansible-playbook --syntax-check "$playbook"
done
ansible-lint --offline ansible tests
ansible-playbook tests/render.yml -e "render_dir=$work"
shellcheck scripts/*.sh infrastructure/packer/scripts/*.sh ansible/roles/wireguard/files/*.sh "$work"/*.sh
docker compose -f applications/demo/compose.yml config --quiet
(
  cd infrastructure/packer
  cp proxmox.pkrvars.hcl.example "$work/check.pkrvars.hcl"
  ssh-keygen -q -t ed25519 -N '' -C validation -f "$work/build"
  export PKR_VAR_build_key="$work/build"
  export PROXMOX_USERNAME='check@pve!validate' PROXMOX_TOKEN=validation-only
  packer fmt -check -diff .
  packer fmt -check -diff "$work/check.pkrvars.hcl"
  packer validate -var-file="$work/check.pkrvars.hcl" .
)
echo "Local validation complete"
