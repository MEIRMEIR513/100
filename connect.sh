#!/usr/bin/env bash
set -Eeuo pipefail

STATE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop/deployment.env"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "Deployment state not found. Run ./deploy.sh first."
  exit 1
fi
# shellcheck disable=SC1090
source "$STATE_FILE"

CURRENT_IP="$(curl -4 -fsS https://api.ipify.org)"
[[ "$CURRENT_IP" =~ ^[0-9.]+$ ]] || { echo "Could not determine current Cloud Shell IPv4."; exit 1; }

echo "Updating SSH access to current Cloud Shell IP: $CURRENT_IP/32"
az network nsg rule update \
  --resource-group "$RESOURCE_GROUP" --nsg-name "$NSG_NAME" --name "$SSH_RULE_NAME" \
  --source-address-prefixes "$CURRENT_IP/32" --output none

echo
echo "SSH tunnel is opening. Keep this terminal running."
echo "Then select Cloud Shell > Web Preview > Open port 3000."
echo "The tunnel listens on the Cloud Shell interfaces for the authenticated Web Preview gateway; the VM service itself remains bound to loopback."
echo "Stop the tunnel with Ctrl+C. The Azure VM will keep running."
echo

exec ssh \
  -i "$SSH_KEY_PATH" -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=accept-new \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=30 -o ServerAliveCountMax=3 \
  -L 0.0.0.0:3000:127.0.0.1:3000 \
  -N "$ADMIN_USER@$VM_IP"
