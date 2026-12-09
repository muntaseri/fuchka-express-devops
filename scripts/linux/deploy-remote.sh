#!/usr/bin/env bash
set -euo pipefail

candidate_tag=${1:?usage: deploy-remote.sh IMAGE_TAG DOCKERHUB_NAMESPACE}
namespace=${2:?usage: deploy-remote.sh IMAGE_TAG DOCKERHUB_NAMESPACE}
deploy_dir=/home/ubuntu/fuchka-express
tag_file="$deploy_dir/.last-good-tag"

[[ "$candidate_tag" =~ ^[[:alnum:]][[:alnum:]._-]{0,63}$ ]] || {
  echo "Invalid image tag: $candidate_tag" >&2
  exit 2
}
[[ "$namespace" =~ ^[[:alnum:]][[:alnum:]._-]*$ ]] || {
  echo "Invalid Docker Hub namespace: $namespace" >&2
  exit 2
}

cd "$deploy_dir"
test -s .env
test -s docker-compose.yml
chmod 600 .env
export APP_IMAGE_TAG="$candidate_tag"
export DOCKERHUB_NAMESPACE="${namespace%/}"
previous_tag=''
if [[ -s "$tag_file" ]]; then
  previous_tag=$(<"$tag_file")
  [[ "$previous_tag" =~ ^[[:alnum:]][[:alnum:]._-]{0,63}$ ]] || {
    echo "Saved last-good tag is invalid; refusing deployment." >&2
    exit 2
  }
fi

compose() {
  docker compose --env-file .env -f docker-compose.yml "$@"
}

rollback() {
  local reason=$1
  echo "Deployment failed: $reason"
  if [[ -z "$previous_tag" ]]; then
    echo "No previous healthy image tag is recorded; automatic rollback is unavailable on first deploy." >&2
    return 1
  fi

  echo "Rolling back to image tag $previous_tag."
  export APP_IMAGE_TAG="$previous_tag"
  if ! compose pull || ! compose up -d; then
    echo "Rollback deployment failed; inspect Docker Compose on shop immediately." >&2
    return 1
  fi
  for _ in {1..12}; do
    if curl --fail --silent --max-time 4 http://127.0.0.1:8080/health >/dev/null; then
      echo "Rollback successful; shop is healthy on $previous_tag."
      return 0
    fi
    sleep 5
  done
  echo "Rollback was applied, but its health check also failed." >&2
  return 1
}

if ! compose pull; then
  rollback "docker compose pull failed" || true
  exit 1
fi
if ! compose up -d; then
  rollback "docker compose up failed" || true
  exit 1
fi

healthy=false
for _ in {1..12}; do
  if curl --fail --silent --max-time 4 http://127.0.0.1:8080/health >/dev/null; then
    healthy=true
    break
  fi
  sleep 5
done

if [[ "$healthy" != true ]]; then
  rollback "health endpoint did not become healthy" || true
  exit 1
fi

printf '%s\n' "$candidate_tag" > "$deploy_dir/.pending-good-tag.tmp"
chmod 600 "$deploy_dir/.pending-good-tag.tmp"
mv "$deploy_dir/.pending-good-tag.tmp" "$deploy_dir/.pending-good-tag"
echo "Deployment health check passed for $candidate_tag; awaiting pipeline verification."
