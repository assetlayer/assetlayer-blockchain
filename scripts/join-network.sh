#!/usr/bin/env bash
# =============================================================================
# AssetLayer L1 — Join Network as Validator
# Run this script on a new machine to join the AssetLayer testnet as a validator.
# =============================================================================
set -euo pipefail

echo "=============================================="
echo "  AssetLayer L1 — Join Network"
echo "=============================================="
echo ""

# --- Configuration (Update these with actual bootstrap node IPs) ---
BOOTSTRAP_IPS=""      # Will be populated after initial deployment
BOOTSTRAP_IDS=""      # Will be populated after initial deployment
NETWORK_ID="42069"
CHAIN_NAME="AssetLayer"

# --- Check if bootstrap info is set ---
if [ -z "${BOOTSTRAP_IPS}" ] || [ -z "${BOOTSTRAP_IDS}" ]; then
  echo "ERROR: Bootstrap IPs and IDs must be configured."
  echo ""
  echo "Get these values from the AssetLayer team or from the validators:"
  echo "  curl -s -X POST --data '{\"jsonrpc\":\"2.0\",\"method\":\"info.getNodeID\",\"params\":{},\"id\":1}' \\"
  echo "    -H 'content-type:application/json' http://<VALIDATOR_IP>:9650/ext/info"
  echo ""
  echo "Then update BOOTSTRAP_IPS and BOOTSTRAP_IDS in this script."
  exit 1
fi

# --- System Requirements Check ---
echo "[1/6] Checking system requirements..."
TOTAL_MEM=$(free -g | awk '/^Mem:/{print $2}')
TOTAL_DISK=$(df -BG / | awk 'NR==2 {print $4}' | tr -d 'G')

if [ "${TOTAL_MEM}" -lt 8 ]; then
  echo "WARNING: Recommended minimum 8 GB RAM. You have ${TOTAL_MEM} GB."
fi

if [ "${TOTAL_DISK}" -lt 200 ]; then
  echo "WARNING: Recommended minimum 200 GB free disk. You have ${TOTAL_DISK} GB."
fi

echo "  RAM: ${TOTAL_MEM} GB | Disk: ${TOTAL_DISK} GB available"

# --- Install Dependencies ---
echo "[2/6] Installing dependencies..."
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -qq
sudo apt-get install -y -qq curl wget jq tar unzip ufw

# --- Install AvalancheGo ---
AVALANCHEGO_VERSION="v1.11.13"
SUBNET_EVM_VERSION="v0.6.12"
DATA_DIR="/opt/avalanchego"
PLUGIN_DIR="${DATA_DIR}/plugins"
CONFIG_DIR="/etc/avalanchego"
STAKING_DIR="${DATA_DIR}/staking"
USER_NAME="avalanche"

echo "[3/6] Installing AvalancheGo ${AVALANCHEGO_VERSION}..."
id -u ${USER_NAME} &>/dev/null || sudo useradd -r -m -s /bin/bash ${USER_NAME}
sudo mkdir -p ${DATA_DIR} ${PLUGIN_DIR} ${CONFIG_DIR} ${STAKING_DIR}
sudo mkdir -p ${DATA_DIR}/db ${DATA_DIR}/logs

ARCH=$(uname -m)
case ${ARCH} in
  x86_64)  ARCH="amd64" ;;
  aarch64) ARCH="arm64" ;;
esac

cd /tmp
wget -q "https://github.com/ava-labs/avalanchego/releases/download/${AVALANCHEGO_VERSION}/avalanchego-linux-${ARCH}-${AVALANCHEGO_VERSION}.tar.gz" -O avalanchego.tar.gz
tar -xzf avalanchego.tar.gz
sudo cp avalanchego-${AVALANCHEGO_VERSION}/avalanchego /usr/local/bin/
sudo chmod +x /usr/local/bin/avalanchego
rm -rf avalanchego.tar.gz avalanchego-${AVALANCHEGO_VERSION}

# --- Install subnet-evm ---
echo "[4/6] Installing subnet-evm ${SUBNET_EVM_VERSION}..."
cd /tmp
wget -q "https://github.com/ava-labs/subnet-evm/releases/download/${SUBNET_EVM_VERSION}/subnet-evm_${SUBNET_EVM_VERSION#v}_linux_${ARCH}.tar.gz" -O subnet-evm.tar.gz
tar -xzf subnet-evm.tar.gz
sudo cp subnet-evm ${PLUGIN_DIR}/ 2>/dev/null || true
rm -rf subnet-evm.tar.gz

# --- Generate Staking Keys ---
echo "[5/6] Generating staking keys..."
if [ ! -f "${STAKING_DIR}/staker.key" ]; then
  sudo openssl req -x509 -newkey rsa:4096 -keyout "${STAKING_DIR}/staker.key" \
    -out "${STAKING_DIR}/staker.crt" -days 36500 -nodes -batch \
    -subj "/C=US/ST=NA/L=NA/O=AssetLayer/CN=validator" 2>/dev/null
fi

# --- Configure Node ---
echo "[6/6] Configuring node..."
sudo cat > ${CONFIG_DIR}/node.json << EOF
{
  "http-host": "0.0.0.0",
  "http-port": 9650,
  "staking-port": 9651,
  "public-ip-resolution-service": "opendns",
  "bootstrap-ips": "${BOOTSTRAP_IPS}",
  "bootstrap-ids": "${BOOTSTRAP_IDS}",
  "api-admin-enabled": false,
  "api-info-enabled": true,
  "api-health-enabled": true,
  "index-enabled": true,
  "log-level": "info",
  "db-type": "leveldb",
  "staking-enabled": true,
  "staking-tls-cert-file": "${STAKING_DIR}/staker.crt",
  "staking-tls-key-file": "${STAKING_DIR}/staker.key",
  "staking-signer-key-file": "${STAKING_DIR}/signer.key",
  "data-dir": "${DATA_DIR}",
  "plugin-dir": "${PLUGIN_DIR}",
  "health-check-frequency": "2s"
}
EOF

# --- Firewall ---
sudo ufw allow 22/tcp
sudo ufw allow 9650/tcp
sudo ufw allow 9651/tcp
sudo ufw allow 9651/udp
sudo ufw --force enable

# --- Systemd Service ---
sudo cat > /etc/systemd/system/avalanchego.service << 'SYSTEMD'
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

sudo chown -R ${USER_NAME}:${USER_NAME} ${DATA_DIR} ${CONFIG_DIR}
sudo systemctl daemon-reload
sudo systemctl enable avalanchego
sudo systemctl start avalanchego

echo ""
echo "=============================================="
echo "  AssetLayer Validator Joined!"
echo "=============================================="
echo ""
echo "  Your Node ID:"
sleep 3
curl -s -X POST --data '{"jsonrpc":"2.0","method":"info.getNodeID","params":{},"id":1}' \
  -H 'content-type:application/json' http://127.0.0.1:9650/ext/info | jq -r '.result.nodeID'
echo ""
echo "  NEXT STEPS:"
echo "  1. Share your Node ID with the AssetLayer team"
echo "  2. Wait for your node to be added as a validator"
echo "  3. Monitor:  systemctl status avalanchego"
echo "  4. Logs:     tail -f /opt/avalanchego/logs/avalanchego.log"
echo "=============================================="
