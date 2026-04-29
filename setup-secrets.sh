#!/bin/bash
set -euo pipefail

CONF_FILE="/etc/lamp-secrets.conf"
GENERATED_FILE="/root/lamp-secrets-generated.txt"
SECRET_NAMES=("mariadb_root_password" "mariadb_app_password")

all_exist=true
for name in "${SECRET_NAMES[@]}"; do
  if ! podman secret inspect "$name" &>/dev/null; then
    all_exist=false
    break
  fi
done

if $all_exist; then
  echo "All LAMP secrets already provisioned."
  exit 0
fi

generate_password() {
  if command -v openssl &>/dev/null; then
    openssl rand -base64 18
  else
    head -c 18 /dev/urandom | base64
  fi
}

if [ -f "$CONF_FILE" ]; then
  # shellcheck source=/dev/null
  source "$CONF_FILE"
  echo "Read secrets from $CONF_FILE"
else
  MARIADB_ROOT_PASSWORD=$(generate_password)
  MARIADB_APP_PASSWORD=$(generate_password)

  install -m 0600 /dev/null "$GENERATED_FILE"
  cat > "$GENERATED_FILE" <<EOF
# Auto-generated LAMP secrets — $(date -Iseconds)
MARIADB_ROOT_PASSWORD=$MARIADB_ROOT_PASSWORD
MARIADB_APP_PASSWORD=$MARIADB_APP_PASSWORD
EOF
  echo "Generated new passwords. Saved to $GENERATED_FILE"
fi

printf '%s' "$MARIADB_ROOT_PASSWORD" | podman secret create --replace mariadb_root_password -
printf '%s' "$MARIADB_APP_PASSWORD"  | podman secret create --replace mariadb_app_password -

echo "LAMP secrets provisioned successfully."
