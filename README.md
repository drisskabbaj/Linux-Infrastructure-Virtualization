# Linux Infrastructure & Virtualization

Build a Debian 12 template on Proxmox VE, provision three private guests, and deploy a web service reachable over WireGuard. Ansible manages the guests, network policy, application and backup schedule.

```mermaid
flowchart LR
  C[Management controller] -->|API over TLS| P[Proxmox VE]
  P -->|Full clones| V[vpn01]
  P --> A[app01]
  P --> B[backup01]
  U[WireGuard peer] -->|UDP| V
  V -->|HTTPS| A
  A -->|Loopback| D[Docker Compose]
  A -->|Encrypted Restic over SFTP| B
  A -. External option .-> E[Independent SFTP storage]
```

| Component | Responsibility |
| --- | --- |
| Packer and cloud-init | Install Debian from a checksum-pinned ISO and supply each clone's address, identity and administrator key |
| Ansible and nftables | Configure SSH, automatic security updates, forwarding and host access policy |
| WireGuard and Nginx | Route authorized peers to the TLS reverse proxy |
| Docker Compose | Run the read-only [field guide](applications/demo/html/index.html) with health checks and resource limits |
| Restic, OpenSSH and systemd | Schedule encrypted snapshots, check integrity and expire old snapshots |
| Bash and GitHub Actions | Run local validation and a container smoke test in CI |

## Prepare the controller

Use the Python and Packer versions in [versions.yml](versions.yml) on a Linux controller with venv, Git, Make, Bash, OpenSSH, ShellCheck and Docker CLI with Compose v2.18 or later. A running Docker engine is only needed for the smoke test. Run commands from the repository root.

```bash
python3 -m venv .venv
source .venv/bin/activate
make deps
make validate
```

To update versions, keep the JSON-style formatting in [versions.yml](versions.yml) and run `make sync-versions` after editing it. Both `make deps` and `make validate` check that the files agree.

Validation uses a temporary copy of the example inventory, renders the Jinja templates locally and checks Ansible syntax, Ansible lint, YAML, Bash, Compose and Packer. It does not provision guests. To exercise the container on a dedicated Docker host, use `make smoke` with the loopback port free.

## Configure a lab

Prepare an isolated installation network with DHCP, a private guest bridge, routed management access, trusted API certificates and restricted Proxmox tokens. Supply an administrator key pair, an application certificate and key, WireGuard client public keys, a dedicated SFTP key pair and an escrowed Restic password. See the [deployment guide](docs/deployment.md) for the network, privileges and secret inputs.

```bash
cp infrastructure/packer/proxmox.pkrvars.hcl.example infrastructure/packer/proxmox.pkrvars.hcl
cp ansible/inventories/lab/hosts.yml.example ansible/inventories/lab/hosts.yml
```

Edit both local files. The example addresses are for documentation. Keep all private material outside the repository. Review the [architecture and trust boundaries](docs/architecture.md) before granting network access.

## Deploy and verify

Run each step separately after meeting its prerequisites.

| Command | Effect |
| --- | --- |
| `make template` | Use the Packer token to build a new template with a disposable SSH key |
| `make provision` | Clone missing VMs, start recognized guests and wait for SSH banners |
| `make site` | After verifying SSH host keys, configure the three guests and initialize the managed backup repository |
| `make verify` | With an independent VPN client configured, check services, network restrictions and application access, run a real backup, read all data packs and restore the snapshot |

The [CI workflow](.github/workflows/ci.yml) runs validation and a container smoke test. The [integration playbooks](tests/integration) require the real lab. Verification applies the configured retention policy and consumes space for a restore.

The [lab validation report](docs/validation.md) records the tested versions, deployment fixes, access checks and restore results before and after guest restarts.

## Backup and recovery

`make backup` runs the same job as the daily timer. `make restore` restores the latest application snapshot to a new directory under `/var/lib/restic/restores` and compares the files with their saved checksums. To select a snapshot, use `make restore ARGS="-e restore_snapshot=$SNAPSHOT_ID"` after setting the ID. The [operations guide](docs/operations.md) covers snapshot selection, recovery and maintenance.

## Limits

- A backup VM on the same physical host survives an application VM failure. **Loss of that host can destroy both copies.** Configure an independent SFTP repository for host-level recovery.
- This design assumes one IPv4 guest per role, one trusted private bridge and a routed management network. It does not create physical networking, public DNS or a certificate authority.
- Provisioning leaves existing VM sizing and cloud-init settings alone. The guest roles manage operating system and application changes.
- A successful local validation run provides no evidence of a working VPN, Proxmox build or recoverable lab snapshot. Confirm those operations before relying on the environment.

[MIT license](LICENSE)
