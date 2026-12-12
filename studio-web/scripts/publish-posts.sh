#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STUDIO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_DIR="$(cd "$STUDIO_DIR/.." && pwd)"
ENV_FILE="$REPO_DIR/.env"
POSTS_DIR="$STUDIO_DIR/content/posts"
IMAGES_DIR="$STUDIO_DIR/content/images"
REMOTE_POSTS_DIR="/opt/helpfulbench-content/posts"
REMOTE_IMAGES_DIR="/opt/helpfulbench-content/images"
REVALIDATE_URL="${REVALIDATE_URL:-https://helpfulbench.com/api/revalidate}"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Missing $ENV_FILE" >&2
  exit 1
fi

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

: "${VPS_HOST:?VPS_HOST not set in .env}"
: "${VPS_USER:?VPS_USER not set in .env}"
: "${VPS_SSHKEY:?VPS_SSHKEY not set in .env}"
: "${REVALIDATE_SECRET:?REVALIDATE_SECRET not set in .env}"

SSH_KEY_PATH="$VPS_SSHKEY"
if [[ "$SSH_KEY_PATH" != /* ]]; then
  SSH_KEY_PATH="$REPO_DIR/$SSH_KEY_PATH"
fi

if [[ ! -f "$SSH_KEY_PATH" ]]; then
  echo "SSH key not found: $SSH_KEY_PATH" >&2
  exit 1
fi

if [[ ! -d "$POSTS_DIR" ]]; then
  echo "Posts directory not found: $POSTS_DIR" >&2
  exit 1
fi

echo "==> Syncing Markdown posts to ${VPS_USER}@${VPS_HOST}:${REMOTE_POSTS_DIR} ..."
(cd "$POSTS_DIR" && find . -maxdepth 1 -type f -name '*.md' ! -name '_*' -print0 | COPYFILE_DISABLE=1 tar --null -T - -czf -) | \
  ssh -i "$SSH_KEY_PATH" -o BatchMode=yes "${VPS_USER}@${VPS_HOST}" "
    set -e
    mkdir -p '${REMOTE_POSTS_DIR}.staging' '${REMOTE_POSTS_DIR}'
    rm -rf '${REMOTE_POSTS_DIR}.staging'/*
    tar -xzf - -C '${REMOTE_POSTS_DIR}.staging'
    find '${REMOTE_POSTS_DIR}' -maxdepth 1 -type f -name '*.md' -delete
    find '${REMOTE_POSTS_DIR}.staging' -maxdepth 1 -type f -name '*.md' -exec mv {} '${REMOTE_POSTS_DIR}/' \;
    rm -rf '${REMOTE_POSTS_DIR}.staging'
    chmod 755 '${REMOTE_POSTS_DIR}'
    chmod 644 '${REMOTE_POSTS_DIR}'/*.md 2>/dev/null || true
    ls -1 '${REMOTE_POSTS_DIR}'
  "

if [[ -d "$IMAGES_DIR" ]]; then
  echo "==> Syncing per-post image folders to ${VPS_USER}@${VPS_HOST}:${REMOTE_IMAGES_DIR} ..."
  image_files="$(cd "$IMAGES_DIR" && find . -type f ! -name '.*' ! -name '.gitkeep' -print)"
  if [[ -z "$image_files" ]]; then
    ssh -i "$SSH_KEY_PATH" -o BatchMode=yes "${VPS_USER}@${VPS_HOST}" "
      set -e
      mkdir -p '${REMOTE_IMAGES_DIR}'
      find '${REMOTE_IMAGES_DIR}' -mindepth 1 -delete
      chmod 755 '${REMOTE_IMAGES_DIR}'
    "
    echo "No blog images to sync (cleared remote images directory)."
  else
    (cd "$IMAGES_DIR" && find . -type f ! -name '.*' ! -name '.gitkeep' -print0 | COPYFILE_DISABLE=1 tar --null -T - -czf -) | \
      ssh -i "$SSH_KEY_PATH" -o BatchMode=yes "${VPS_USER}@${VPS_HOST}" "
        set -e
        mkdir -p '${REMOTE_IMAGES_DIR}.staging' '${REMOTE_IMAGES_DIR}'
        rm -rf '${REMOTE_IMAGES_DIR}.staging'/*
        tar -xzf - -C '${REMOTE_IMAGES_DIR}.staging'
        find '${REMOTE_IMAGES_DIR}' -mindepth 1 -delete
        find '${REMOTE_IMAGES_DIR}.staging' -mindepth 1 -maxdepth 1 -exec mv {} '${REMOTE_IMAGES_DIR}/' \;
        rm -rf '${REMOTE_IMAGES_DIR}.staging'
        find '${REMOTE_IMAGES_DIR}' -type d -exec chmod 755 {} +
        find '${REMOTE_IMAGES_DIR}' -type f -exec chmod 644 {} +
        find '${REMOTE_IMAGES_DIR}' -type f | sort
      "
  fi
fi

echo "==> Triggering Next.js ISR revalidation at $REVALIDATE_URL ..."
resp="$(curl -sS -w "\n%{http_code}" -X POST "$REVALIDATE_URL" \
  -H "Authorization: Bearer ${REVALIDATE_SECRET}" \
  -H "Content-Type: application/json" \
  -d '{}')"
http_code="$(echo "$resp" | tail -n1)"
body="$(echo "$resp" | sed '$d')"

echo "$body"
if [[ "$http_code" != "200" ]]; then
  echo "Revalidate failed with HTTP $http_code" >&2
  exit 1
fi
echo "==> Done! Posts & images published."
