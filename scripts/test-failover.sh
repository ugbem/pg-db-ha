#!/usr/bin/env bash
set -euo pipefail
INV="${1:-inventory/production.yml}"

cat <<'WARN'
This stops Patroni on the current primary. Use only in staging or an approved production test window.
WARN

read -r -p "Type FAILOVER to continue: " CONFIRM
[[ "$CONFIRM" == "FAILOVER" ]] || exit 1

PRIMARY="$(
ansible-inventory -i "$INV" --list |
jq -r '.postgres_nodes.hosts[]' |
while read -r h; do
  ip="$(ansible-inventory -i "$INV" --host "$h" | jq -r '.node_ip')"
  if curl -fsS --max-time 2 "http://$ip:8008/primary" >/dev/null 2>&1; then
    echo "$h"
    break
  fi
done
)"

if [[ -z "$PRIMARY" ]]; then
  echo "No primary found"
  exit 1
fi

echo "Stopping Patroni on primary: $PRIMARY"
ansible -i "$INV" "$PRIMARY" -b -m systemd -a "name=patroni state=stopped"

sleep 15
./scripts/patroni-status.sh "$INV"
