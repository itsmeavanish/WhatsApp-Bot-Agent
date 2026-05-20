#!/bin/sh
# Backup Avotangi Postgres DB. Run from project root.
# Usage: ./backup.sh [output_dir]

set -e
OUT_DIR="${1:-backups}"
mkdir -p "$OUT_DIR"
FILE="$OUT_DIR/avotangi_bot_$(date +%Y%m%d_%H%M%S).sql"
docker exec avotangi-postgres pg_dump -U n8n -d avotangi_bot --no-owner --no-acl > "$FILE"
echo "Backup written to $FILE"
