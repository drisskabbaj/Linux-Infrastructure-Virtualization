#!/usr/bin/env bash
set -euo pipefail

cd "${1:?Supply the restored snapshot directory}"
root=${2:?Supply the absolute application path}
manifest=var/lib/restic/SHA256SUMS
test -s "$manifest"
sha256sum --strict --check "$manifest"
for path in "${root#/}/html/index.html" "${root#/}/compose.yml" "${root#/}/nginx.conf" etc/nginx/nginx.conf etc/nftables.conf; do
  test -s "$path"
  grep -Fqx "  $path" < <(cut -c65- "$manifest")
done
echo "Verified restored application and host configuration"
