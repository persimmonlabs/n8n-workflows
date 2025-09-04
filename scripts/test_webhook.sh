#!/usr/bin/env bash
set -euo pipefail

URL="${1:-}"
FILE="${2:-}"
if [[ -z "$URL" || -z "$FILE" ]]; then
  echo "Usage: $0 <webhook_url> <json_file>"
  exit 1
fi

curl -sS -X POST "$URL"   -H "Content-Type: application/json"   --data-binary "@${FILE}" | jq .
