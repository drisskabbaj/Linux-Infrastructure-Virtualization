# Architecture and trust boundaries

## Build and first boot

Packer uses the [HashiCorp Proxmox ISO builder](https://developer.hashicorp.com/packer/integrations/hashicorp/proxmox/latest/components/builder/iso) to install a BIOS guest with one VirtIO SCSI disk. The installer fetches a rendered preseed file over HTTP. Anyone able to change that response can control the image, so use a separate, trusted build network. Only a disposable public key appears in the response.

The preparation script removes the build key, installer logs, leases, generated SSH host keys and machine ID. The resulting template has a NoCloud drive. The [Proxmox KVM module](https://docs.ansible.com/projects/ansible/latest/collections/community/proxmox/proxmox_kvm_module.html) creates a full clone. A separate NIC update preserves the generated MAC while selecting the private bridge. Cloud-init supplies the administrator, static IP, default route and DNS on first boot.

The provisioning play checks guest IDs, names, node, network and an ownership marker. If a clone fails before receiving its marker, an operator must inspect it. The playbook has no VM removal path. A restricted token and Proxmox permissions provide the security boundary, since anyone with configuration rights can edit a description.

## Traffic policy

| Source | Destination | Permitted operation |
| --- | --- | --- |
| Management CIDRs | All guests | SSH public key login as the configured administrator |
| Upstream router | vpn01 | UDP to the configured WireGuard port |
| Configured peer addresses | app01 through vpn01 | TCP to the reverse proxy port |
| app01 | Local Compose service | HTTP over IPv4 loopback |
| app01 | backup01 | SFTP using a separate source-restricted key |
| Guests | Upstream services | Outbound connections for package updates, DNS, time and repository access |

WireGuard binds each peer key to one tunnel address. Forwarding admits new connections from the tunnel only to the application address and port. The application has a return route through vpn01, so it sees the peer's original IP. Both the application firewall and Nginx check that address. Allow only vpn01 to originate the tunnel subnet on the private bridge. Enforce this in upstream port security or Proxmox firewall policy and exclude untrusted guests from this segment. An IP allowlist alone cannot authenticate a spoofed packet on a shared LAN.

The firewall owns the `inet guest` table. Each reload replaces that table in one transaction. The systemd override prevents a service stop from flushing unrelated tables. Docker keeps its [own packet filtering rules](https://docs.docker.com/engine/network/packet-filtering-firewalls/). The guest forwarding chain permits the demo bridge's outbound flows and replies. Additional Docker networks need a policy review. The Docker daemon uses its local socket.

## Recovery boundary

The SFTP account has a root-owned chroot, one writable directory, no interactive login and no forwarding. Restic encrypts data on app01 before upload. The backup covers the Compose project, active proxy configuration, SSH drop-ins, nftables policy and VPN return route. Private TLS and SSH keys, the repository password, WireGuard gateway identity and hypervisor configuration require separate custody.

The application holds credentials that allow retention and pruning. A compromised application administrator could delete snapshots. Use provider-side immutable copies or independent storage snapshots when deletion resistance matters. The external repository setting replaces the local destination. It does not replicate between them.
