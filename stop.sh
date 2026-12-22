#!/usr/bin/env bash
set -Eeuo pipefail

STATE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop/deployment.env"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "Deployment state not found. Run ./deploy.sh first."
  exit 1
fi
# shellcheck disable=SC1090
source "$STATE_FILE"

echo "Deallocating VM (this stops compute billing; disks and public IP may still incur charges)..."
az vm deallocate --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" --output none
echo "VM deallocated. The Chrome profile remains on the VM disk."
