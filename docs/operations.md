# Operations and recovery

## Routine checks

Run these commands as an administrator on app01. The wrapper supplies the repository address, pinned SSH host key and password file without placing passwords on the command line.

```bash
sudo systemctl list-timers restic-backup.timer
sudo journalctl -u restic-backup.service --since yesterday
sudo /usr/local/sbin/restic-store snapshots --tag demo
sudo /usr/local/sbin/restic-store check --read-data
sudo docker compose --project-directory /srv/demo ps
sudo nginx -t
sudo nft list table inet guest
```

The timer runs at 02:15 guest time plus up to 15 minutes of jitter and catches up after downtime. The daily job writes a SHA-256 manifest, takes the snapshot, checks repository metadata, then applies retention. Defaults keep seven daily, four weekly and six monthly snapshots. These periods overlap. Review retention in `ansible/inventories/lab/group_vars/app_servers.yml` and available space before changing the schedule. A full data check downloads repository contents and should run during a suitable maintenance window.

For a failed job, inspect its journal, available disk space, the server fingerprint and the SFTP account permissions. Check `sudo /usr/local/sbin/restic-store list locks` before considering stale lock removal. Confirm no other writer or restore is running. Never reinitialize a repository to fix an authentication error.

## Recover a deleted file or previous release

1. Stop deployments and identify the correct snapshot by timestamp, host and tag. Save the current version separately if it is still readable.
2. On the controller, set `SNAPSHOT_ID` to the selected hexadecimal ID. Run `make restore ARGS="-e restore_snapshot=$SNAPSHOT_ID"`. Omit the argument for the latest snapshot. Keep sufficient free space on app01.
3. Record the reported directory. Restic verifies restored bytes and the recovery script checks the saved manifest against application and server files. A failed verification leaves the directory available for diagnosis.
4. On app01, set `STAGE` to that exact directory. Compare files as root. The following example recovers only the default landing page after review.

```bash
sudo diff -u /srv/demo/html/index.html "$STAGE/srv/demo/html/index.html"
sudo install -m 0644 "$STAGE/srv/demo/html/index.html" /srv/demo/html/index.html
curl -fsS http://127.0.0.1:8080/healthz
```

A difference produces exit code 1 from `diff`. Confirm it is expected before installing the file. For a full release, validate the staged Compose configuration with `sudo docker compose -f "$STAGE/srv/demo/compose.yml" config --quiet`. Review service files and certificates individually. Reconcile approved changes with the repository or a later site run will restore the managed version. Check the page over the tunnel, then remove only the reviewed staging directory when it is no longer needed.

## Replace a failed application VM

Preserve the backup repository and stop the old VM from writing. Record its host identity and snapshot ID. Confirm the application address is free. Allocate a new VM ID in the inventory if the failed guest remains in Proxmox. Keep the same inventory hostname for snapshot filtering. Run `make provision ARGS='--limit app_servers'` with the provisioning token. Verify the replacement's host fingerprint through the guest agent before updating trusted SSH records.

Recover the escrowed SFTP key, Restic password and certificate material on the controller. Check that the existing repository's `config` file is present on the expected storage. Stop if the storage mount is missing. Run the full site play with the original password, then recover the selected snapshot. The site play deploys the current tracked content, so restore historical files after that step. A missing physical host requires a separate surviving copy of the repository.

## Maintenance

- Apply security updates regularly and schedule reboots for kernel changes. Check `/var/run/reboot-required` and verify services after reboot.
- To revoke a VPN device, remove its public key and address from the inventory, apply the full site play, then confirm `sudo wg show wg0 allowed-ips` on vpn01. Check the current route on app01 with `ip route`.
- Renew the controller-side TLS files together. Run the site play, inspect `sudo nginx -t` and check the new chain from the client. Keep the prior pair until the new one works.
- Rebuild templates under a fresh ID. Review Debian signatures, the pinned Docker signing key checksum, image version, collection requirements and plugin release notes before updates. Run validation, a disposable deployment and a second site pass to check idempotence.
- Restore drills leave root-only staging directories. Budget space for them and review retention before running verification. Record the actual snapshot ID and recovery outcome after each exercise.
