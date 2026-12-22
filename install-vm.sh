#!/usr/bin/env bash
set -Eeuo pipefail

APP_USER="${browser_user:-browser}"
APP_PASSWORD="${browser_password:-}"
if [[ -z "$APP_PASSWORD" ]]; then
  echo "Missing protected browser_password parameter." >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io curl ca-certificates
systemctl enable --now docker

install -d -m 0755 -o 1000 -g 1000 /srv/chrome-desktop/config

docker pull lscr.io/linuxserver/chrome:latest
docker rm -f azure-chrome-desktop >/dev/null 2>&1 || true

docker run -d \
  --name azure-chrome-desktop \
  --restart unless-stopped \
  --shm-size=1gb \
  -p 127.0.0.1:3000:3000 \
  -p 127.0.0.1:3001:3001 \
  -e PUID=1000 \
  -e PGID=1000 \
  -e TZ=Asia/Jerusalem \
  -e LC_ALL=he_IL.UTF-8 \
  -e CUSTOM_USER="$APP_USER" \
  -e PASSWORD="$APP_PASSWORD" \
  -v /srv/chrome-desktop/config:/config \
  lscr.io/linuxserver/chrome:latest

echo "Waiting for Chrome Desktop HTTP endpoint..."
ready=0
for _ in $(seq 1 90); do
  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 3 -u "$APP_USER:$APP_PASSWORD" http://127.0.0.1:3000/ 2>/dev/null || true)"
  if [[ "$code" == "200" || "$code" == "302" ]]; then
    ready=1
    break
  fi
  sleep 2
done

if [[ "$ready" -ne 1 ]]; then
  echo "Chrome Desktop did not become ready. Container logs:" >&2
  docker logs --tail 100 azure-chrome-desktop >&2 || true
  exit 1
fi

echo "Chrome Desktop is ready on 127.0.0.1:3000 (HTTP) and 127.0.0.1:3001 (HTTPS)."
