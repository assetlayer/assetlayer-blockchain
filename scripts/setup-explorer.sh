#!/usr/bin/env bash
# =============================================================================
# AssetLayer L1 — Blockscout Explorer Setup
# Deploys Blockscout + PostgreSQL + Frontend via docker-compose
# =============================================================================
set -euo pipefail

echo "=============================================="
echo "  AssetLayer — Explorer Setup (Blockscout)"
echo "=============================================="

INSTALL_DIR="/opt/blockscout"
VALIDATOR_RPC="${1:-http://10.0.0.2:9650/ext/bc/AssetLayer/rpc}"

# --- 1. Install Docker ---
echo "[1/4] Installing Docker..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq ca-certificates curl gnupg

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg 2>/dev/null || true
chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

apt-get update -qq
apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# --- 2. Create directory structure ---
echo "[2/4] Creating Blockscout directory..."
mkdir -p ${INSTALL_DIR}
cd ${INSTALL_DIR}

# --- 3. Write docker-compose and env files ---
echo "[3/4] Writing configuration..."

# Write docker-compose.yml inline (see explorer/ directory for maintained copy)
cp /opt/assetlayer-blockchain/explorer/docker-compose.yml ${INSTALL_DIR}/docker-compose.yml 2>/dev/null || true
cp /opt/assetlayer-blockchain/explorer/.env ${INSTALL_DIR}/.env 2>/dev/null || true

# Update RPC URL if provided
if [ -n "${VALIDATOR_RPC}" ]; then
  sed -i "s|ETHEREUM_JSONRPC_HTTP_URL=.*|ETHEREUM_JSONRPC_HTTP_URL=${VALIDATOR_RPC}|" ${INSTALL_DIR}/.env
  sed -i "s|ETHEREUM_JSONRPC_TRACE_URL=.*|ETHEREUM_JSONRPC_TRACE_URL=${VALIDATOR_RPC}|" ${INSTALL_DIR}/.env
  sed -i "s|ETHEREUM_JSONRPC_WS_URL=.*|ETHEREUM_JSONRPC_WS_URL=ws://${VALIDATOR_RPC#http*://}|" ${INSTALL_DIR}/.env
fi

# --- 4. Start services ---
echo "[4/4] Starting Blockscout..."
cd ${INSTALL_DIR}
docker compose pull
docker compose up -d

echo ""
echo "=============================================="
echo "  Blockscout Explorer Running!"
echo "=============================================="
echo ""
echo "  URL: http://$(curl -s ifconfig.me):80"
echo "  Status: docker compose -f ${INSTALL_DIR}/docker-compose.yml ps"
echo "  Logs:   docker compose -f ${INSTALL_DIR}/docker-compose.yml logs -f"
echo "=============================================="
