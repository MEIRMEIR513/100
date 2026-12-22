#!/usr/bin/env bash
set -Eeuo pipefail

STATE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop/deployment.env"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "Deployment state not found. Run ./deploy.sh first."
  exit 1
fi
# shellcheck disable=SC1090
source "$STATE_FILE"

echo "Starting Azure VM..."
az vm start --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" --output none

VM_IP="$(az vm list-ip-addresses --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" --query "[0].virtualMachine.network.publicIpAddresses[0].ipAddress" --output tsv)"
[[ -n "$VM_IP" && "$VM_IP" != "None" ]] || { echo "Could not retrieve VM public IP."; exit 1; }

umask 077
tmp="$(mktemp)"
while IFS= read -r line; do
  case "$line" in
    VM_IP=*) printf 'VM_IP=%q\n' "$VM_IP" ;;
    *) printf '%s\n' "$line" ;;
  esac
done < "$STATE_FILE" > "$tmp"
mv "$tmp" "$STATE_FILE"
chmod 600 "$STATE_FILE"

echo "VM is running: $VM_IP"
echo "Next: ./connect.sh"
