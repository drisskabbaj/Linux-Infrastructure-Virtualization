#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y cloud-init cloud-guest-utils qemu-guest-agent openssh-server sudo python3
systemctl enable ssh qemu-guest-agent
cat > /etc/cloud/cloud.cfg.d/90-proxmox.cfg <<'EOF'
datasource_list: [ NoCloud, None ]
ssh_deletekeys: true
ssh_pwauth: false
disable_root: true
EOF

# Let cloud-init write the clone's interface configuration before networking starts.
printf 'auto lo\niface lo inet loopback\nsource /etc/network/interfaces.d/*\n' > /etc/network/interfaces
rm -f /etc/network/interfaces.d/* /var/lib/dhcp/*.leases
apt-get clean
cloud-init clean --logs
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id
ln -s /etc/machine-id /var/lib/dbus/machine-id
rm -f /etc/ssh/ssh_host_* /root/.ssh/authorized_keys /root/.bash_history
rm -rf /var/log/installer
truncate -s 0 /var/log/auth.log /var/log/wtmp /var/log/lastlog
