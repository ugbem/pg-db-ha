#!/usr/bin/env bash
set -euo pipefail

OUT="${1:-inventory/group_vars/vault.yml}"
if [[ -e "$OUT" ]]; then
  echo "Refusing to overwrite existing $OUT"
  exit 1
fi

mkdir -p "$(dirname "$OUT")"
cat > "$OUT" <<'YAML'
---
vault_pg_superuser_password: "REPLACE_WITH_LONG_RANDOM_SECRET"
vault_pg_replication_password: "REPLACE_WITH_LONG_RANDOM_SECRET"
vault_pg_rewind_password: "REPLACE_WITH_LONG_RANDOM_SECRET"

vault_pg_admin_user: "pgadmin"
vault_pg_admin_password: "REPLACE_WITH_ADMIN_PASSWORD"

vault_pg_app_database: "appdb"
vault_pg_app_user: "app_user"
vault_pg_app_password: "REPLACE_WITH_APP_PASSWORD"

vault_pg_devops_user: "devops"
vault_pg_devops_password: "REPLACE_WITH_DEVOPS_PASSWORD"

vault_pgbouncer_auth_password: "REPLACE_WITH_LONG_RANDOM_SECRET"
vault_haproxy_stats_password: "REPLACE_WITH_LONG_RANDOM_SECRET"

# Must be <= 8 chars for keepalived VRRP PASS.
vault_keepalived_auth_pass: "pgHA1234"
YAML

chmod 600 "$OUT"
echo "Wrote $OUT. Edit it, then run: ansible-vault encrypt $OUT"
