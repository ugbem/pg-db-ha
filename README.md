# pg-db-ha

Ansible project for PostgreSQL HA:

- PostgreSQL 18 via PGDG APT repository
- Patroni for HA and failover
- etcd quorum
- HAProxy using Patroni `/primary` and `/replica` checks
- PgBouncer for app connection pooling
- Keepalived VIP across LB nodes
- node_exporter on all nodes
- postgres_exporter on DB nodes
- safe-by-default protection around existing `pg main`

## Minimum topology

```text
3 PostgreSQL/Patroni nodes
3 etcd members, usually same as DB nodes or separate
2 LB nodes running PgBouncer + HAProxy + Keepalived
1 Keepalived VIP used by applications
