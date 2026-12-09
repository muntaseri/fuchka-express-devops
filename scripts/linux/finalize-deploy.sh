#!/usr/bin/env bash
set -euo pipefail

namespace=${1:?usage: finalize-deploy.sh DOCKERHUB_NAMESPACE}
deploy_dir=/home/ubuntu/fuchka-express
tag_file="$deploy_dir/.last-good-tag"
pending_file="$deploy_dir/.pending-good-tag"

[[ "$namespace" =~ ^[[:alnum:]][[:alnum:]._-]*$ ]] || {
  echo "Invalid Docker Hub namespace: $namespace" >&2
  exit 2
}
cd "$deploy_dir"
test -s .env
test -s docker-compose.yml
test -s "$pending_file"
candidate_tag=$(<"$pending_file")
[[ "$candidate_tag" =~ ^[[:alnum:]][[:alnum:]._-]{0,63}$ ]] || {
  echo "Pending image tag is invalid; refusing to finalize." >&2
  exit 2
}

compose() {
  APP_IMAGE_TAG="$1" DOCKERHUB_NAMESPACE="${namespace%/}" \
    docker compose --env-file .env -f docker-compose.yml "${@:2}"
}

for _ in {1..12}; do
  if curl --fail --silent --show-error --max-time 4 http://127.0.0.1:8080/health; then
    printf '%s\n' "$candidate_tag" > "$tag_file.tmp"
    chmod 600 "$tag_file.tmp"
    mv "$tag_file.tmp" "$tag_file"
    rm -f -- "$pending_file"
    echo "Pipeline health check passed; image tag $candidate_tag is now last-good."
    exit 0
  fi
  sleep 5
done

previous_tag=''
if [[ -s "$tag_file" ]]; then
  previous_tag=$(<"$tag_file")
  [[ "$previous_tag" =~ ^[[:alnum:]][[:alnum:]._-]{0,63}$ ]] || {
    echo "Saved last-good tag is invalid; refusing rollback." >&2
    exit 2
  }
fi

if [[ -z "$previous_tag" ]]; then
  echo 'Pipeline health check failed and no previous healthy tag exists.' >&2
  rm -f -- "$pending_file"
  exit 1
fi

echo "Pipeline health check failed; rolling back to $previous_tag."
if ! compose "$previous_tag" pull || ! compose "$previous_tag" up -d; then
  echo 'Rollback deployment failed; inspect Docker Compose on shop immediately.' >&2
  exit 1
fi
for _ in {1..12}; do
  if curl --fail --silent --show-error --max-time 4 http://127.0.0.1:8080/health; then
    rm -f -- "$pending_file"
    echo "Rollback health check passed on $previous_tag."
    exit 1
  fi
  sleep 5
done

echo 'Rollback was applied, but its health check also failed.' >&2
exit 1
