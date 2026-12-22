#!/usr/bin/env bash
set -Eeuo pipefail

STATE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop/deployment.env"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "Deployment state not found: nothing to delete."
  exit 0
fi
# shellcheck disable=SC1090
source "$STATE_FILE"

echo "This deletes the entire Azure resource group and ALL resources inside it:"
echo "  $RESOURCE_GROUP"
read -r -p "Type DELETE to continue: " answer
[[ "$answer" == "DELETE" ]] || { echo "Cancelled."; exit 0; }

az group delete --name "$RESOURCE_GROUP" --yes --no-wait
rm -f "$STATE_FILE"
echo "Deletion started. Azure may take a few minutes to remove all resources."
echo "SSH key retained at: $SSH_KEY_PATH"
