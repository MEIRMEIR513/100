#!/usr/bin/env bash
set -Eeuo pipefail
set +x

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/azure-chrome-desktop"
STATE_FILE="$STATE_DIR/deployment.env"
mkdir -p "$STATE_DIR" "$HOME/.ssh"
chmod 700 "$STATE_DIR" "$HOME/.ssh"

for cmd in az curl ssh-keygen openssl; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Missing required command: $cmd"; exit 1; }
done
az account show >/dev/null 2>&1 || { echo "Run 'az login' first."; exit 1; }

if [[ -f "$STATE_FILE" ]]; then
  # State file is created locally by this script and has mode 600.
  # shellcheck disable=SC1090
  source "$STATE_FILE"
  echo "Using saved deployment configuration: $RESOURCE_GROUP / $VM_NAME"
else
  RESOURCE_GROUP="${RESOURCE_GROUP:-rg-chrome-desktop-$(openssl rand -hex 3)}"
  VM_NAME="${VM_NAME:-chrome-desktop}"
  LOCATION="${LOCATION:-eastus}"
  VM_SIZE="${VM_SIZE:-Standard_B2ms}"
  ADMIN_USER="${ADMIN_USER:-azureuser}"
  SSH_KEY_PATH="${SSH_KEY_PATH:-$HOME/.ssh/azure-chrome-desktop}"
  NSG_NAME="${VM_NAME}-nsg"
  SSH_RULE_NAME="allow-ssh-cloudshell"
  APP_USER="browser"
  APP_PASSWORD="$(openssl rand -hex 24)"
fi

write_state() {
  umask 077
  {
    printf 'RESOURCE_GROUP=%q\\n' "$RESOURCE_GROUP"
    printf 'VM_NAME=%q\\n' "$VM_NAME"
    printf 'LOCATION=%q\\n' "$LOCATION"
    printf 'VM_SIZE=%q\\n' "$VM_SIZE"
    printf 'ADMIN_USER=%q\\n' "$ADMIN_USER"
    printf 'SSH_KEY_PATH=%q\\n' "$SSH_KEY_PATH"
    printf 'NSG_NAME=%q\\n' "$NSG_NAME"
    printf 'SSH_RULE_NAME=%q\\n' "$SSH_RULE_NAME"
    printf 'APP_USER=%q\\n' "$APP_USER"
    printf 'APP_PASSWORD=%q\\n' "$APP_PASSWORD"
    printf 'VM_IP=%q\\n' "${VM_IP:-}"
  } > "$STATE_FILE"
  chmod 600 "$STATE_FILE"
}

# Save recovery details before creating billable resources.
write_state

CLOUD_SHELL_IP="$(curl -4 -fsS https://api.ipify.org)"
[[ "$CLOUD_SHELL_IP" =~ ^[0-9.]+$ ]] || { echo "Could not determine Cloud Shell public IPv4 address."; exit 1; }

echo
echo "Azure Chrome Desktop deployment"
echo "  Subscription: $(az account show --query name -o tsv)"
echo "  Region:       $LOCATION"
echo "  Resource grp: $RESOURCE_GROUP"
echo "  VM:           $VM_NAME ($VM_SIZE)"
echo "  SSH allowed:  $CLOUD_SHELL_IP/32"
echo
echo "This creates billable Azure resources. The VM remains billable until you run ./destroy.sh."
read -r -p "Continue? [y/N] " answer
[[ "$answer" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 0; }

if [[ ! -f "$SSH_KEY_PATH" ]]; then
  ssh-keygen -t ed25519 -N "" -C "azure-chrome-desktop" -f "$SSH_KEY_PATH" >/dev/null
  chmod 600 "$SSH_KEY_PATH"
fi

if [[ "$(az group exists --name "$RESOURCE_GROUP" --output tsv)" == "true" ]]; then
  EXISTING_PURPOSE="$(az group show --name "$RESOURCE_GROUP" --query "tags.purpose" --output tsv 2>/dev/null || true)"
  if [[ "$EXISTING_PURPOSE" != "azure-chrome-desktop" ]]; then
    echo "ERROR: Resource group $RESOURCE_GROUP already exists and is not tagged for this project."
    echo "Choose another RESOURCE_GROUP; no resources in that group were changed."
    exit 1
  fi
else
  az group create --name "$RESOURCE_GROUP" --location "$LOCATION" --tags purpose=azure-chrome-desktop --output none
fi
az network nsg create --resource-group "$RESOURCE_GROUP" --name "$NSG_NAME" --location "$LOCATION" --output none

if az network nsg rule show --resource-group "$RESOURCE_GROUP" --nsg-name "$NSG_NAME" --name "$SSH_RULE_NAME" >/dev/null 2>&1; then
  az network nsg rule update --resource-group "$RESOURCE_GROUP" --nsg-name "$NSG_NAME" --name "$SSH_RULE_NAME" --source-address-prefixes "$CLOUD_SHELL_IP/32" --output none
else
  az network nsg rule create \
    --resource-group "$RESOURCE_GROUP" --nsg-name "$NSG_NAME" --name "$SSH_RULE_NAME" \
    --priority 100 --direction Inbound --access Allow --protocol Tcp \
    --source-address-prefixes "$CLOUD_SHELL_IP/32" --destination-port-ranges 22 --output none
fi

if ! az vm show --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" >/dev/null 2>&1; then
  echo "== Creating Ubuntu VM =="
  az vm create \
    --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" --location "$LOCATION" \
    --image Ubuntu2404 --size "$VM_SIZE" --admin-username "$ADMIN_USER" \
    --ssh-key-values "$SSH_KEY_PATH.pub" --nsg "$NSG_NAME" \
    --public-ip-sku Standard --storage-sku StandardSSD_LRS --os-disk-size-gb 64 \
    --tags purpose=azure-chrome-desktop --output none
else
  echo "== VM already exists; keeping it =="
fi

VM_IP="$(az vm list-ip-addresses --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" --query "[0].virtualMachine.network.publicIpAddresses[0].ipAddress" --output tsv)"
[[ -n "$VM_IP" && "$VM_IP" != "None" ]] || { echo "Could not retrieve VM public IP."; exit 1; }

# Refresh the saved VM address before installing the desktop.
write_state

echo "== Installing Docker and Chrome Desktop on the VM =="
INSTALL_SCRIPT="$(cat "$SCRIPT_DIR/install-vm.sh")"
if ! az vm run-command invoke \
  --resource-group "$RESOURCE_GROUP" --name "$VM_NAME" --command-id RunShellScript \
  --scripts "$INSTALL_SCRIPT" \
  --parameters "$APP_USER" "$APP_PASSWORD" --output json; then
  echo
  echo "VM was created, but the desktop installer failed."
  echo "The recovery state is saved at: $STATE_FILE"
  echo "Inspect Azure VM Run Command output, then retry ./deploy.sh or run ./destroy.sh."
  exit 1
fi

echo
echo "Desktop is installed."
echo "VM IP: $VM_IP"
echo "Credentials saved locally in: $STATE_FILE"
echo "Browser username: $APP_USER"
echo "Browser password: $APP_PASSWORD"
echo
echo "Next: run ./connect.sh, then Cloud Shell > Web Preview > Open port 3000."
