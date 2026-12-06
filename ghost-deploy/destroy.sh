#!/usr/bin/env bash
# One-command teardown: destroys everything deploy.sh created (same inputs).
# Asks for confirmation on a terminal; pass --yes to skip.
set -euo pipefail

# shellcheck source=common.sh
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

check_inputs
export_tf_vars

if [ "${1:-}" != "--yes" ]; then
  [ -t 0 ] || { echo "No terminal: pass --yes to destroy without a prompt." >&2; exit 1; }
  read -r -p "Destroy the Ghost server, tunnel, Access apps and DNS records? Type 'destroy': " answer
  [ "$answer" = "destroy" ] || { echo "Aborted." >&2; exit 1; }
fi

tf init -input=false -no-color >/dev/null
tf destroy -auto-approve -input=false -no-color
echo "Destroyed."
