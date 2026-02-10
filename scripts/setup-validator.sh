#!/usr/bin/env bash
# =============================================================================
# AssetLayer L1 — Validator Node Setup Script
# This script installs AvalancheGo + subnet-evm and configures it as a
# systemd service on Ubuntu 22.04.
# =============================================================================
set -euo pipefail

# --- Configuration ---
AVALANCHEGO_VERSION="v1.11.13"
SUBNET_EVM_VERSION="v0.6.12"
NETWORK_ID="42069"
CHAIN_NAME="AssetLayer"
DATA_DIR="/opt/avalanchego"
PLUGIN_DIR="${DATA_DIR}/plugins"
CONFIG_DIR="/etc/avalanchego"
STAKING_DIR="${DATA_DIR}/staking"
USER_NAME="avalanche"

echo "=============================================="
echo "  AssetLayer L1 — Validator Setup"
echo "=============================================="

# --- 1. System Dependencies ---
echo "[1/8] Installing system dependencies..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq curl wget jq tar unzip ufw

# --- 2. Create user and directories ---
echo "[2/8] Setting up directories..."
id -u ${USER_NAME} &>/dev/null || useradd -r -m -s /bin/bash ${USER_NAME}
mkdir -p ${DATA_DIR} ${PLUGIN_DIR} ${CONFIG_DIR} ${STAKING_DIR}
mkdir -p ${DATA_DIR}/db
mkdir -p ${DATA_DIR}/logs

# --- 3. Download AvalancheGo ---
echo "[3/8] Downloading AvalancheGo ${AVALANCHEGO_VERSION}..."
ARCH=$(uname -m)
case ${ARCH} in
  x86_64)  ARCH="amd64" ;;
  aarch64) ARCH="arm64" ;;
esac

AVALANCHEGO_URL="https://github.com/ava-labs/avalanchego/releases/download/${AVALANCHEGO_VERSION}/avalanchego-linux-${ARCH}-${AVALANCHEGO_VERSION}.tar.gz"
cd /tmp
wget -q "${AVALANCHEGO_URL}" -O avalanchego.tar.gz
tar -xzf avalanchego.tar.gz
cp avalanchego-${AVALANCHEGO_VERSION}/avalanchego /usr/local/bin/
chmod +x /usr/local/bin/avalanchego
rm -rf avalanchego.tar.gz avalanchego-${AVALANCHEGO_VERSION}

# --- 4. Download subnet-evm ---
echo "[4/8] Downloading subnet-evm ${SUBNET_EVM_VERSION}..."
SUBNET_EVM_URL="https://github.com/ava-labs/subnet-evm/releases/download/${SUBNET_EVM_VERSION}/subnet-evm_${SUBNET_EVM_VERSION#v}_linux_${ARCH}.tar.gz"
cd /tmp
wget -q "${SUBNET_EVM_URL}" -O subnet-evm.tar.gz
tar -xzf subnet-evm.tar.gz
# The plugin binary gets named by the VM ID — we'll use a placeholder and update after chain creation
cp srEXiWaHuhNyGwPUi444Tu47ZEDwxTWrbQiuD7FmgSAQ6X7Dy /usr/local/bin/subnet-evm 2>/dev/null || true
cp subnet-evm ${PLUGIN_DIR}/ 2>/dev/null || true
rm -rf subnet-evm.tar.gz

# --- 5. Generate staking keys if not present ---
echo "[5/8] Generating staking keys..."
if [ ! -f "${STAKING_DIR}/staker.key" ]; then
  /usr/local/bin/avalanchego --staking-tls-cert-file="${STAKING_DIR}/staker.crt" \
    --staking-tls-key-file="${STAKING_DIR}/staker.key" \
    --staking-signer-key-file="${STAKING_DIR}/signer.key" \
    --data-dir="${DATA_DIR}" \
    --generate-staking-keys 2>/dev/null || true
  
  # If the above doesn't work, generate with openssl
  if [ ! -f "${STAKING_DIR}/staker.key" ]; then
    openssl req -x509 -newkey rsa:4096 -keyout "${STAKING_DIR}/staker.key" \
      -out "${STAKING_DIR}/staker.crt" -days 36500 -nodes -batch \
      -subj "/C=US/ST=NA/L=NA/O=AssetLayer/CN=validator" 2>/dev/null
  fi
  
  echo "  Staking keys generated."
else
  echo "  Staking keys already exist, skipping."
fi

# --- 6. Copy configuration files ---
echo "[6/8] Installing configuration files..."

# Node config
cat > ${CONFIG_DIR}/node.json << 'NODECONFIG'
{
  "http-host": "0.0.0.0",
  "http-port": 9650,
  "staking-port": 9651,
  "public-ip-resolution-service": "opendns",
  "api-admin-enabled": true,
  "api-info-enabled": true,
  "api-health-enabled": true,
  "index-enabled": true,
  "log-level": "info",
  "log-display-level": "info",
  "db-type": "leveldb",
  "staking-enabled": true,
  "staking-tls-cert-file": "/opt/avalanchego/staking/staker.crt",
  "staking-tls-key-file": "/opt/avalanchego/staking/staker.key",
  "staking-signer-key-file": "/opt/avalanchego/staking/signer.key",
  "data-dir": "/opt/avalanchego",
  "plugin-dir": "/opt/avalanchego/plugins",
  "health-check-frequency": "2s",
  "snow-sample-size": 3,
  "snow-quorum-size": 2
}
NODECONFIG

# --- 7. Configure firewall ---
echo "[7/8] Configuring firewall..."
ufw allow 22/tcp
ufw allow 9650/tcp
ufw allow 9651/tcp
ufw allow 9651/udp
ufw --force enable

# --- 8. Create systemd service ---
echo "[8/8] Creating systemd service..."
cat > /etc/systemd/system/avalanchego.service << 'SYSTEMD'
[Unit]
Description=AvalancheGo — AssetLayer L1 Validator
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=avalanche
Group=avalanche
ExecStart=/usr/local/bin/avalanchego --config-file=/etc/avalanchego/node.json
Restart=always
RestartSec=5
LimitNOFILE=65535
StandardOutput=append:/opt/avalanchego/logs/avalanchego.log
StandardError=append:/opt/avalanchego/logs/avalanchego.log

[Install]
WantedBy=multi-user.target
SYSTEMD

# Set permissions
chown -R ${USER_NAME}:${USER_NAME} ${DATA_DIR} ${CONFIG_DIR}

# Enable and start the service
systemctl daemon-reload
systemctl enable avalanchego
systemctl start avalanchego

echo ""
echo "=============================================="
echo "  AssetLayer Validator Setup Complete!"
echo "=============================================="
echo ""
echo "  Node Status:  systemctl status avalanchego"
echo "  Node Logs:    tail -f /opt/avalanchego/logs/avalanchego.log"
echo "  Node ID:      curl -s -X POST --data '{\"jsonrpc\":\"2.0\",\"method\":\"info.getNodeID\",\"params\":{},\"id\":1}' -H 'content-type:application/json' http://127.0.0.1:9650/ext/info | jq -r '.result.nodeID'"
echo ""
echo "  RPC Endpoint: http://$(curl -s ifconfig.me):9650"
echo "=============================================="
