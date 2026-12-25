# Deployment guide

## 1. Prepare Proxmox and the controller

Use a Proxmox VE 8 or later lab with an unused template ID, three free VM IDs, ISO storage and a datastore that accepts raw disks and cloud-init volumes. The example uses 32 GiB per guest. Size the backup volume for the retention period and the application volume for a staged restore.

Use separate privilege-separated API tokens for Packer and Ansible. Give the user and token only the permissions required on the lab resources. Check the [Proxmox permission model](https://pve.proxmox.com/pve-docs/pve-admin-guide.html#pveum_permission_management) for your version.

- The builder needs to inspect the node, upload installation media, allocate and configure the build VM and its disks, send console input, query the guest agent, control power and convert the guest to a template.
- The provisioning identity needs visibility of the template and reserved guest IDs, clone permission, target allocation, storage access, bridge use, configuration of CPU, memory, network, cloud-init and options, and power control. Scope access to the lab VM paths, node, bridges and datastores. Avoid a cluster administrator token.
- Install the issuing CA in the controller trust store. With a private CA, set `REQUESTS_CA_BUNDLE` to the absolute path of a CA bundle that includes it. Packer also needs system trust. Keep certificate verification enabled.

The build VM needs DHCP, DNS, a Debian mirror and access to the controller's `http_bind_address` on the Packer HTTP port range, normally TCP 8000 through 9000. The controller needs SSH access to the DHCP lease. The three clones use a different, private bridge. Route the controller's management network to it and provide DNS, time and outbound package access. Forward only the configured WireGuard UDP port to vpn01. Reserve the VPN subnet for that gateway and prevent source spoofing on other bridge ports.

## 2. Configure inputs

Use the two local copies described in the [README](../README.md). In `proxmox.pkrvars.hcl` set the HTTPS API URL, node, template ID and name, build bridge, storage pools and controller address. The example pins the [Debian 12.15 installer digest](https://cdimage.debian.org/cdimage/archive/12.15.0/amd64/iso-cd/SHA512SUMS). When changing media, [verify the signed digest list](https://www.debian.org/CD/verify) and change both the URL and SHA-512. Use fresh or independently verified ISO storage.

In `hosts.yml` match the template identity and node. Set the private bridge, IPs, prefix, router, DNS, authorized management CIDRs and guest resources. The management CIDRs must contain the actual SSH source after any routing or NAT. Choose a new administrator name such as `labadmin` with an Ed25519 key. Debian already defines a group called `operator`, which prevents cloud-init from creating a user of the same name. Keep the SSH agent available if the private key is passphrase protected.

Generate a separate unattended SFTP key on the controller. Keep an encrypted offline copy of this key and the Restic password. Use a fresh path for each lab.

```bash
install -d -m 700 ~/lab-secrets
ssh-keygen -t ed25519 -N '' -C restic -f ~/lab-secrets/restic
```

Set the paths for the SFTP keys and administrator-provided TLS chain and private key. The certificate must cover `app_domain`. Install the issuing CA on the VPN clients. Generate the client key pair on each client and add only its public key and assigned tunnel IP to `vpn_peers`.

```bash
umask 077
wg genkey | tee client.key | wg pubkey > client.pub
```

Use one unique IP per key within the tunnel subnet. The application and management routes must not overlap it. Configure `vpn_probe` as an SSH destination for a separate Linux client with Bash, iproute2 and curl. The controller must be able to log in non-interactively with a trusted host key. Keep this probe outside the three managed inventory groups.

## 3. Build and clone

Supply secrets through a password manager or a non-echoing Bash prompt. Run commands with tracing disabled. Use the actual token identity in place of the example.

```bash
export PROXMOX_USERNAME='builder@pve!build'
read -rsp 'Packer token secret ' PROXMOX_TOKEN
export PROXMOX_TOKEN
make template
unset PROXMOX_USERNAME PROXMOX_TOKEN

read -rsp 'Provisioning token secret ' PROXMOX_TOKEN_SECRET
export PROXMOX_TOKEN_SECRET
make provision
unset PROXMOX_TOKEN_SECRET
```

The build wrapper creates a temporary Ed25519 key pair and removes it on exit. Use a new ID when rebuilding a template. Inspect failed builds in Proxmox before retrying.

Before SSH enrollment, obtain each host fingerprint through a trusted Proxmox channel. For example, on the Proxmox node use the guest agent with the corresponding ID.

```bash
qm guest exec "$VM_ID" -- ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

From the controller, connect with `ssh -o HostKeyAlgorithms=ssh-ed25519 -i "$ADMIN_KEY" "$ADMIN_USER@$GUEST_IP"`. Compare the fingerprint before accepting it. Verify `sudo -n true` inside the session. Repeat for all guests. Never enroll an unchecked scan. Keep console or guest-agent access during first configuration.

## 4. Configure services

Use a randomly generated, single-line repository password of at least 20 characters. Retain the same password for subsequent runs.

```bash
read -rsp 'Restic password ' RESTIC_PASSWORD
export RESTIC_PASSWORD
make site
unset RESTIC_PASSWORD
```

Run the complete site play so app01 receives the backup host key over verified administrative SSH. To configure a separate destination, provision an existing Restic SFTP repository first. Put these non-secret overrides in a controller-side file outside Git and supply `ARGS="-e @/absolute/path/storage.yml"` to site and verification commands. Provide the server's verified Ed25519 public key in OpenSSH public key format without a hostname.

```yaml
external_backup: true
external_backup_host: archive.example.net
external_backup_port: 22
external_backup_host_key: ~/lab-secrets/archive.pub
backup_user: restic
backup_path: /repository
```

Authorize the SFTP key on that server. In external mode the backup VM remains in the inventory for baseline configuration. Local SFTP setup and repository initialization are skipped.

## 5. Connect a WireGuard client

Read the gateway public key on vpn01 with `sudo wg show wg0 public-key`. Create a mode 0600 client configuration on the probe using the corresponding local private key, real endpoint and assigned address. This example follows the sample inventory.

```ini
[Interface]
PrivateKey = CLIENT_PRIVATE_KEY
Address = 10.77.0.2/32
MTU = 1380

[Peer]
PublicKey = GATEWAY_PUBLIC_KEY
Endpoint = vpn.example.net:51820
AllowedIPs = 198.51.100.11/32
PersistentKeepalive = 25
```

Save as `/etc/wireguard/wg0.conf` and start it with `sudo systemctl enable --now wg-quick@wg0`. Resolve the application name to the private application IP in client DNS. The integration probe uses curl's explicit resolution and still checks the certificate. Keep the management controller outside the tunnel for the negative access test. Run `make verify` from the controller.

## Isolated HTTP lab

For an isolated disposable network without a certificate, pass `ARGS='-e {"app_tls":false}'` consistently to `make site` and `make verify`. The reverse proxy and forwarding filter use port 80. The gateway-to-application hop is plaintext. Reapply the default TLS configuration before connecting a shared network.
