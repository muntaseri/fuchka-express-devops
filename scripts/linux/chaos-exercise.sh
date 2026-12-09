#!/usr/bin/env bash
set -euo pipefail

action=${1:?usage: chaos-exercise.sh backend|cpu|disk}
compose_dir=/home/ubuntu/fuchka-express
fill_file=/var/tmp/fuchka-chaos.fill
cleanup() {
  case "$action" in
    backend)
      docker compose --env-file "$compose_dir/.env" -f "$compose_dir/docker-compose.yml" up -d backend
      ;;
    disk)
      rm -f -- "$fill_file"
      ;;
  esac
}

case "$action" in
  backend)
    trap cleanup EXIT
    printf 'CHAOS_START_UTC=%s action=backend-stop\\n' "$(date -u +%FT%TZ)"
    docker compose --env-file "$compose_dir/.env" -f "$compose_dir/docker-compose.yml" stop backend
    sleep 60
    ;;
  cpu)
    command -v stress-ng >/dev/null || { echo 'stress-ng is required on shop for the CPU exercise.' >&2; exit 2; }
    printf 'CHAOS_START_UTC=%s action=cpu-stress duration=180s workers=1 max-load=90%%\\n' "$(date -u +%FT%TZ)"
    stress-ng --cpu 1 --cpu-load 90 --timeout 180s --metrics-brief
    ;;
  disk)
    available_kb=$(df -Pk /var/tmp | awk 'NR == 2 { print $4 }')
    if [[ ! "$available_kb" =~ ^[0-9]+$ ]] || (( available_kb < 2097152 )); then
      echo 'Disk exercise refused: at least 2 GiB must be free on /var/tmp.' >&2
      exit 2
    fi
    trap cleanup EXIT
    printf 'CHAOS_START_UTC=%s action=bounded-disk-file size=128MiB\\n' "$(date -u +%FT%TZ)"
    fallocate -l 128M "$fill_file"
    sleep 60
    ;;
  *)
    echo "Unsupported action: $action" >&2
    exit 2
    ;;
esac

printf 'CHAOS_END_UTC=%s action=%s\\n' "$(date -u +%FT%TZ)" "$action"
