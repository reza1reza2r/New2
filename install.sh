#!/usr/bin/env bash
set -euo pipefail

APP_DIR="/opt/reza-panel"
ENV_FILE="$APP_DIR/.env"
SERVICE_FILE="/etc/systemd/system/reza-panel.service"

if [[ "$EUID" -ne 0 ]]; then
  echo "Run as root: sudo bash install.sh"
  exit 1
fi

apt-get update
apt-get install -y ca-certificates curl tar unzip

# Install Node.js 20 if Node.js 18+ is not already available.
if ! command -v node >/dev/null 2>&1 || ! node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 18 ? 0 : 1)'; then
  curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
  apt-get install -y nodejs
fi

NODE_BIN="$(command -v node)"
mkdir -p "$APP_DIR" "$APP_DIR/data" "$APP_DIR/bin" "$APP_DIR/certs"

# The script is normally run from the extracted project directory.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cp "$SCRIPT_DIR/index.js" "$APP_DIR/index.js"
cp "$SCRIPT_DIR/package.json" "$APP_DIR/package.json"

if [[ ! -f "$ENV_FILE" ]]; then
  cp "$SCRIPT_DIR/.env.example" "$ENV_FILE"
  chmod 600 "$ENV_FILE"
  echo "Created $ENV_FILE. Review it before exposing the panel publicly."
fi

cd "$APP_DIR"
npm install --omit=dev

cat > "$SERVICE_FILE" <<UNIT
[Unit]
Description=Reza Panel VPN Management Server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=$APP_DIR
EnvironmentFile=$ENV_FILE
ExecStart=$NODE_BIN $APP_DIR/index.js
Restart=always
RestartSec=5
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable reza-panel
systemctl restart reza-panel || systemctl start reza-panel

echo
echo "Reza Panel service installed."
echo "Status: systemctl status reza-panel --no-pager"
echo "Logs:   journalctl -u reza-panel -f"
echo "URL:    http://YOUR_SERVER_IP:12063/reza"
echo "Edit:   nano $ENV_FILE"
echo "If you change .env: systemctl restart reza-panel"
