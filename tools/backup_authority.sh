#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
# Deliberately fixed project; never touches scale, staging or development.
dest="${ASTRAL_AUTHORITY_BACKUP_DIR:-$HOME/astral-authority-backups}"
mkdir -p "$dest"
stamp="$(date -u +%Y%m%dT%H%M%SZ)-$$"
authority() { docker compose --env-file .env.authority -p astral-authority -f compose.authority.yaml "$@"; }
tmp="$(mktemp "$dest/.authority.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
authority exec -T postgres pg_dump -U astral -d astral_authority -Fc > "$tmp"
test -s "$tmp"
authority exec -T postgres pg_restore --list < "$tmp" >/dev/null
ln "$tmp" "$dest/astral-authority-$stamp.pg.dump"
(cd "$dest"; sha256sum "astral-authority-$stamp.pg.dump" > "astral-authority-$stamp.sha256")
# Retention runs only after successful backup, never deletes unmatched files.
find "$dest" -maxdepth 1 -type f -name 'astral-authority-????????T??????Z-*.pg.dump' -mtime +14 -delete
find "$dest" -maxdepth 1 -type f -name 'astral-authority-????????T??????Z-*.sha256' -mtime +14 -delete
printf 'Authority PostgreSQL backup complete: %s\n' "$stamp"
