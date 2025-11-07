#!/usr/bin/env bash
set -euo pipefail

HOST=${CH_HOST:-localhost}
PORT=${CH_HTTP_PORT:-8123}
TIMEOUT=120
INTERVAL=2

start_time=$(date +%s)
while true; do
  if response=$(curl -s "http://$HOST:$PORT/ping" 2>/dev/null); then
    if [[ "$response" == "Ok." ]]; then
      echo "ClickHouse is up"
      exit 0
    fi
  fi

  current_time=$(date +%s)
  elapsed=$(( current_time - start_time ))
  if (( elapsed >= TIMEOUT )); then
    echo "Timeout waiting for ClickHouse after ${TIMEOUT}s" >&2
    exit 1
  fi

  echo "Waiting for ClickHouse..."
  sleep $INTERVAL
done
