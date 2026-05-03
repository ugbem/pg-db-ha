#!/usr/bin/env bash
set -euo pipefail

INV="${1:-inventory/production.yml}"
shift || true

if [[ ! -f "$INV" ]]; then
  echo "Inventory not found: $INV"
  echo "Copy inventory/production.yml.example to inventory/production.yml and edit IPs first."
  exit 1
fi

read_default() {
  local prompt="$1"
  local default="$2"
  local value
  read -r -p "$prompt [$default]: " value
  echo "${value:-$default}"
}

read_secret() {
  local prompt="$1"
  local value value2
  while true; do
    read -r -s -p "$prompt: " value
    echo
    read -r -s -p "$prompt again: " value2
    echo
    if [[ "$value" == "$value2" && ${#value} -ge 8 ]]; then
      printf '%s' "$value"
      return 0
    fi
    echo "Secret mismatch or shorter than 8 chars. Try again."
  done
}

gen_secret() {
  openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c 32
}

gen_keepalived_pass() {
  openssl rand -base64 16 | tr -dc 'A-Za-z0-9' | head -c 8
}

PG_ADMIN_USER="$(read_default 'PostgreSQL admin role name' 'pgadmin')"
PG_ADMIN_PASSWORD="$(read_secret 'PostgreSQL admin password')"
PG_APP_DATABASE="$(read_default 'Application database name' 'appdb')"
PG_APP_USER="$(read_default 'Application DB role name' 'app_user')"
PG_APP_PASSWORD="$(read_secret 'Application DB password')"
PG_DEVOPS_USER="$(read_default 'DevOps/monitoring DB role name' 'devops')"
PG_DEVOPS_PASSWORD="$(read_secret 'DevOps/monitoring DB password')"

export PG_SUPERUSER_PASSWORD="$(gen_secret)"
export PG_REPLICATION_PASSWORD="$(gen_secret)"
export PG_REWIND_PASSWORD="$(gen_secret)"
export PGBOUNCER_AUTH_PASSWORD="$(gen_secret)"
export HAPROXY_STATS_PASSWORD="$(gen_secret)"
export KEEPALIVED_AUTH_PASS="$(gen_keepalived_pass)"
export PG_ADMIN_USER PG_ADMIN_PASSWORD PG_APP_DATABASE PG_APP_USER PG_APP_PASSWORD PG_DEVOPS_USER PG_DEVOPS_PASSWORD

TMP_VARS="$(mktemp)"
trap 'rm -f "$TMP_VARS"' EXIT
chmod 600 "$TMP_VARS"

python3 - <<'PY' > "$TMP_VARS"
import json, os
data = {
    "vault_pg_superuser_password": os.environ["PG_SUPERUSER_PASSWORD"],
    "vault_pg_replication_password": os.environ["PG_REPLICATION_PASSWORD"],
    "vault_pg_rewind_password": os.environ["PG_REWIND_PASSWORD"],
    "vault_pg_admin_user": os.environ["PG_ADMIN_USER"],
    "vault_pg_admin_password": os.environ["PG_ADMIN_PASSWORD"],
    "vault_pg_app_database": os.environ["PG_APP_DATABASE"],
    "vault_pg_app_user": os.environ["PG_APP_USER"],
    "vault_pg_app_password": os.environ["PG_APP_PASSWORD"],
    "vault_pg_devops_user": os.environ["PG_DEVOPS_USER"],
    "vault_pg_devops_password": os.environ["PG_DEVOPS_PASSWORD"],
    "vault_pgbouncer_auth_password": os.environ["PGBOUNCER_AUTH_PASSWORD"],
    "vault_haproxy_stats_password": os.environ["HAPROXY_STATS_PASSWORD"],
    "vault_keepalived_auth_pass": os.environ["KEEPALIVED_AUTH_PASS"],
}
print(json.dumps(data, indent=2))
PY

echo
echo "Running Ansible. For repeatable production runs, store these vault_* values in ansible-vault."
ansible-playbook -i "$INV" playbooks/site.yml -e "@$TMP_VARS" "$@"
