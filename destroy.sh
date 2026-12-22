#!/usr/bin/env bash
set -Eeuo pipefail

STATE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop/deployment.env"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "Deployment state not found: nothing to delete."
  exit 0
fi
# shellcheck disable=SC1090
source "$STATE_FILE"

PURPOSE="$(az group show --name "$RESOURCE_GROUP" --query "tags.purpose" --output tsv 2>/dev/null || true)"
if [[ "$PURPOSE" != "azure-chrome-desktop" ]]; then
  echo "Refusing to delete resource group '$RESOURCE_GROUP'."
  echo "Its purpose tag is missing or does not identify this project."
  echo "No Azure resources were deleted."
  exit 1
fi

echo "This deletes the dedicated resource group and ALL resources inside it:"
echo "  $RESOURCE_GROUP"
read -r -p "Type DELETE to continue: " answer
[[ "$answer" == "DELETE" ]] || { echo "Cancelled."; exit 0; }

az group delete --name "$RESOURCE_GROUP" --yes --no-wait
rm -f "$STATE_FILE"
echo "Deletion started. Azure may take a few minutes to remove all resources."
echo "SSH key retained at: $SSH_KEY_PATH"
