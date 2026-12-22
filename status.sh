#!/usr/bin/env bash
set -Eeuo pipefail

STATE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop/deployment.env"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "Deployment state not found. Run ./deploy.sh first."
  exit 1
fi
# shellcheck disable=SC1090
source "$STATE_FILE"

az vm get-instance-view --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" \
  --query "instanceView.statuses[].displayStatus" --output tsv
printf 'VM IP: %s\n' "$VM_IP"
printf 'VM size: %s\n' "$VM_SIZE"
printf 'Resource group: %s\n' "$RESOURCE_GROUP"
