#!/usr/bin/env bash
set -Eeuo pipefail

STATE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop/deployment.env"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "Deployment state not found. Run ./deploy.sh first."
  exit 1
fi
# shellcheck disable=SC1090
source "$STATE_FILE"
printf 'Desktop URL: use Cloud Shell Web Preview for port 3000 after ./connect.sh\n'
printf 'Username: %s\nPassword: %s\n' "$APP_USER" "$APP_PASSWORD"
