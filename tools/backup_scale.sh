#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
# Explicit scale project only; never operates on development/staging volumes.
dest="${ASTRAL_SCALE_BACKUP_DIR:-$HOME/astral-scale-backups}"
mkdir -p "$dest"
stamp="$(date -u +%Y%m%dT%H%M%SZ)-$$"
compose() { docker compose --env-file .env.scale -p astral-scale -f compose.scale.yaml "$@"; }
pg_tmp="$(mktemp "$dest/.pg.XXXXXX")"
sqlite_tmp="$(mktemp "$dest/.sqlite.XXXXXX")"
remote="/tmp/astral-scale-$stamp.sqlite"
trap 'rm -f "$pg_tmp" "$sqlite_tmp"; compose exec -T astral rm -f "$remote" >/dev/null 2>&1 || true' EXIT
compose exec -T postgres pg_dump -U astral -d astral_shadow -Fc > "$pg_tmp"
compose exec -T postgres pg_restore --list < "$pg_tmp" >/dev/null
compose exec -T astral node server/backup.mjs backup "$remote" >/dev/null
compose exec -T astral node server/backup.mjs verify "$remote" >/dev/null
compose exec -T astral cat "$remote" > "$sqlite_tmp"
test -s "$pg_tmp" && test -s "$sqlite_tmp"
ln "$pg_tmp" "$dest/astral-scale-$stamp.pg.dump"
ln "$sqlite_tmp" "$dest/astral-scale-$stamp.sqlite"
(cd "$dest"; sha256sum "astral-scale-$stamp.pg.dump" "astral-scale-$stamp.sqlite" > "astral-scale-$stamp.sha256")
# Retention only after successful new backup, only files matching this script.
find "$dest" -maxdepth 1 -type f -name 'astral-scale-????????T??????Z-*.pg.dump' -mtime +14 -delete
find "$dest" -maxdepth 1 -type f -name 'astral-scale-????????T??????Z-*.sqlite' -mtime +14 -delete
find "$dest" -maxdepth 1 -type f -name 'astral-scale-????????T??????Z-*.sha256' -mtime +14 -delete
printf 'Backup complete: %s\n' "$stamp"
