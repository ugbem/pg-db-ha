#!/usr/bin/env bash
set -euo pipefail

INV="${1:-inventory/production.yml}"
PG_VERSION="${PG_VERSION:-18}"
RESET_STAMP="$(date +%Y%m%d%H%M%S)"

echo "Inventory: $INV"
echo "PostgreSQL version: $PG_VERSION"
echo "Reset stamp: $RESET_STAMP"
echo
echo "This will stop HA services and move PostgreSQL, Patroni, etcd, PgBouncer, HAProxy, and Keepalived directories."
echo "It is destructive if used against production."
echo
read -r -p "Type RESET-DIRECTORIES to continue: " CONFIRM

if [ "$CONFIRM" != "RESET-DIRECTORIES" ]; then
  echo "Aborted."
  exit 1
fi

ansible -i "$INV" lb_nodes -b -m systemd -a "name=keepalived state=stopped" || true
ansible -i "$INV" lb_nodes -b -m systemd -a "name=pgbouncer state=stopped" || true
ansible -i "$INV" lb_nodes -b -m systemd -a "name=haproxy state=stopped" || true

ansible -i "$INV" postgres_nodes -b -m systemd -a "name=patroni state=stopped" || true
ansible -i "$INV" postgres_nodes -b -m systemd -a "name=postgresql state=stopped" || true

ansible -i "$INV" etcd_nodes -b -m systemd -a "name=etcd state=stopped" || true

ansible -i "$INV" postgres_nodes -b -m shell -a \
"if [ -d /var/lib/postgresql/${PG_VERSION}/main ]; then mv /var/lib/postgresql/${PG_VERSION}/main /var/lib/postgresql/${PG_VERSION}/main.reset.${RESET_STAMP}; fi"

ansible -i "$INV" postgres_nodes -b -m shell -a \
"if [ -d /etc/postgresql/${PG_VERSION}/main ]; then mv /etc/postgresql/${PG_VERSION}/main /etc/postgresql/${PG_VERSION}/main.reset.${RESET_STAMP}; fi"

ansible -i "$INV" postgres_nodes -b -m shell -a \
"if [ -d /etc/patroni ]; then mv /etc/patroni /etc/patroni.reset.${RESET_STAMP}; fi"

ansible -i "$INV" postgres_nodes -b -m shell -a \
"if [ -d /var/log/patroni ]; then mv /var/log/patroni /var/log/patroni.reset.${RESET_STAMP}; fi"

ansible -i "$INV" etcd_nodes -b -m shell -a \
"if [ -d /var/lib/etcd ]; then mv /var/lib/etcd /var/lib/etcd.reset.${RESET_STAMP}; fi"

ansible -i "$INV" etcd_nodes -b -m shell -a \
"if [ -f /etc/default/etcd ]; then mv /etc/default/etcd /etc/default/etcd.reset.${RESET_STAMP}; fi"

ansible -i "$INV" lb_nodes -b -m shell -a \
"if [ -d /etc/pgbouncer ]; then mv /etc/pgbouncer /etc/pgbouncer.reset.${RESET_STAMP}; fi"

ansible -i "$INV" lb_nodes -b -m shell -a \
"if [ -d /var/run/pgbouncer ]; then rm -rf /var/run/pgbouncer; fi"

ansible -i "$INV" lb_nodes -b -m shell -a \
"if [ -f /etc/haproxy/haproxy.cfg ]; then mv /etc/haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg.reset.${RESET_STAMP}; fi"

ansible -i "$INV" lb_nodes -b -m shell -a \
"if [ -d /etc/keepalived ]; then mv /etc/keepalived /etc/keepalived.reset.${RESET_STAMP}; fi"

ansible -i "$INV" postgres_nodes -b -m shell -a \
"if [ -f /etc/default/prometheus-postgres-exporter ]; then mv /etc/default/prometheus-postgres-exporter /etc/default/prometheus-postgres-exporter.reset.${RESET_STAMP}; fi"

ansible -i "$INV" postgres_nodes:etcd_nodes:lb_nodes -b -m shell -a "systemctl reset-failed || true"

echo
echo "Reset complete."
echo "Moved directories use suffix: reset.${RESET_STAMP}"
echo
echo "To redeploy:"
echo "  ansible-playbook -i $INV playbooks/site.yml --ask-vault-pass"
