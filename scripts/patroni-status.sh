#!/usr/bin/env bash
set -euo pipefail
INV="${1:-inventory/production.yml}"
ansible-playbook -i "$INV" playbooks/status.yml
