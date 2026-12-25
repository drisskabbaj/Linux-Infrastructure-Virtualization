# Lab validation, 21 December 2026

Two runs each used a temporary EC2 m7i-flex.large instance in Stockholm with nested KVM enabled. The hosts ran Proxmox VE 8.4.21 on Debian's 6.1 cloud kernel. Packer 1.14.2 and Ansible Core 2.19.15 ran on each host. The build bridge provided DHCP and the guest bridge used static addresses.

The example inventory was adapted to the lab. Each guest used a 9 GiB virtual disk. The application and backup guests each had 1,408 MiB of RAM and the VPN guest had 1,024 MiB. A separate Linux network namespace on the host acted as a WireGuard client with its own interface, routing table and SSH endpoint. The client trusted a temporary TLS certificate for the application name.

## Findings and results

The initial Debian installer stopped at the root password prompt. The corrected preseed used an invalid password hash marker and the next unattended build completed. The first clones then exposed a name collision with Debian's existing `operator` group. Fresh clones used the revised administrator name. A negative test confirmed that provisioning rejected the conflicting name before cloning.

The second lab exposed a stale DNS setting inherited from the build network. The common role now applies `lan_dns` to the Debian resolver before APT runs. After a gateway restart, a client request timed out shortly before the next handshake. The verification play now retries curl timeouts up to twelve times. Other errors still fail the check immediately.

| Check | Observed result |
| --- | --- |
| Local validation | All five playbooks passed syntax checks. Ansible lint, YAML lint, template rendering, ShellCheck, Compose configuration and Packer checks passed. |
| Template and provisioning | The build created a Debian 12 template. Three full clones started, each with a distinct machine ID and SSH host key. |
| Repeat runs | In the first lab, both `make provision` and `make site` reported zero changes and zero failures on each guest on the second pass. After reboot, cloud-init rewrote the hostnames. The common role now checks the mapping instead of editing the same file. A fresh reboot followed by `make site` produced zero changes on all three guests. |
| Container | Docker 29.10.2 and Compose 5.8.1 started the pinned image. The standalone smoke script verified the page and removed its test container. |
| Access controls | The client reached the application over WireGuard with TLS verification enabled. The management controller could not reach the application port. The client could not connect to SSH or the container port on app01. |
| Recovery | Restic 0.14.0 created an encrypted snapshot on backup01 over SFTP. A full data check and staged restore passed. The manifest verified the HTML page, Compose file, both Nginx configurations and nftables policy. |
| Guest restart | The second lab passed `make verify` before and after all three guests rebooted. Both passes recorded zero failed and zero unreachable hosts. Each restore used a fresh staging directory. The private DNS setting and VPN return route survived reboot. |

## Scope

The tests used the managed SFTP server and a client inside the isolated lab. They covered the active systemd timer and manual execution of its backup service. They did not cover the next scheduled overnight run, a separate external repository, physical host failure, public Internet VPN access, or GitHub-hosted CI. The temporary server used a cloud kernel, so repeat these checks on the target Proxmox hardware before relying on the deployment.
