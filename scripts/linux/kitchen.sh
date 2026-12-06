#!/usr/bin/env bash
set -euo pipefail

retention_days=${RETENTION_DAYS:-7}
log_dir=${FUCHKA_LOG_DIR:-"$HOME/fuchka-express/logs"}
tmp_prefix=${TMP_PREFIX:-fuchka-}

[[ "$retention_days" =~ ^[1-9][0-9]*$ ]] || {
  echo "RETENTION_DAYS must be a positive integer." >&2
  exit 2
}
[[ "$tmp_prefix" =~ ^[[:alnum:]_-]+$ ]] || {
  echo "TMP_PREFIX may contain only letters, numbers, underscores, and hyphens." >&2
  exit 2
}

mkdir -p "$log_dir"
deleted=$(find /tmp -maxdepth 1 -type f -name "${tmp_prefix}*" -mtime "+$retention_days" -print -delete | wc -l | tr -d ' ')

rotated=0
if [[ -f "$log_dir/app.log" && -s "$log_dir/app.log" ]]; then
  archive="$log_dir/app-$(date -u +%Y%m%dT%H%M%SZ)-$$.log"
  mv -- "$log_dir/app.log" "$archive"
  gzip "$archive"
  : > "$log_dir/app.log"
  rotated=1
fi

find "$log_dir" -maxdepth 1 -type f -name 'app-*.log.gz' -mtime "+$retention_days" -delete
printf 'Linux kitchen complete: removed %s old /tmp file(s); rotated app log: %s; log directory: %s\n' \
  "$deleted" "$rotated" "$log_dir"
