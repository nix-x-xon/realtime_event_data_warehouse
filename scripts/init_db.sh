#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

"$ROOT_DIR/scripts/wait_for_ch.sh"

sql_list=$(find "$ROOT_DIR/sql" -maxdepth 1 -type f -name '*.sql' | sort)

if [[ -z "$sql_list" ]]; then
  echo "No SQL files found under $ROOT_DIR/sql" >&2
  exit 1
fi

while IFS= read -r sql_file; do
  [[ -z "$sql_file" ]] && continue
  echo "Executing $(basename "$sql_file")"
  docker compose exec -T ch clickhouse-client -n < "$sql_file"
done <<< "$sql_list"
