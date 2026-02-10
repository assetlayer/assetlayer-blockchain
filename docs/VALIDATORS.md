# AssetLayer L1 — Validator Guide

This guide explains how to join the AssetLayer testnet as a validator.

## Requirements

| Resource | Minimum | Recommended |
|---|---|---|
| OS | Ubuntu 22.04 LTS | Ubuntu 22.04 LTS |
| CPU | 4 cores | 8 cores |
| RAM | 8 GB | 16 GB |
| Disk | 200 GB SSD | 500 GB NVMe SSD |
| Network | 5 Mbps | 25+ Mbps |

### Ports

| Port | Protocol | Purpose |
|---|---|---|
| 9650 | TCP | HTTP API (RPC) |
| 9651 | TCP/UDP | P2P Staking |
| 22 | TCP | SSH (restrict to your IP) |

## Setup

### Option 1: Automated Setup

```bash
# Download the join script
curl -O https://raw.githubusercontent.com/assetlayer/assetlayer-blockchain/main/scripts/join-network.sh
chmod +x join-network.sh

# Edit the script to set bootstrap node IPs and IDs
nano join-network.sh

# Run as root
sudo ./join-network.sh
```

### Option 2: Manual Setup

#### 1. Install AvalancheGo

```bash
AVALANCHEGO_VERSION="v1.11.13"
ARCH="amd64"  # or arm64

wget "https://github.com/ava-labs/avalanchego/releases/download/${AVALANCHEGO_VERSION}/avalanchego-linux-${ARCH}-${AVALANCHEGO_VERSION}.tar.gz"
tar -xzf avalanchego-linux-${ARCH}-${AVALANCHEGO_VERSION}.tar.gz
sudo cp avalanchego-${AVALANCHEGO_VERSION}/avalanchego /usr/local/bin/
sudo chmod +x /usr/local/bin/avalanchego
```

#### 2. Install Subnet-EVM Plugin

```bash
SUBNET_EVM_VERSION="v0.6.12"

wget "https://github.com/ava-labs/subnet-evm/releases/download/${SUBNET_EVM_VERSION}/subnet-evm_${SUBNET_EVM_VERSION#v}_linux_${ARCH}.tar.gz"
tar -xzf subnet-evm_*.tar.gz
sudo mkdir -p /opt/avalanchego/plugins
sudo cp subnet-evm /opt/avalanchego/plugins/
```

#### 3. Generate Staking Keys

```bash
sudo mkdir -p /opt/avalanchego/staking
sudo openssl req -x509 -newkey rsa:4096 \
  -keyout /opt/avalanchego/staking/staker.key \
  -out /opt/avalanchego/staking/staker.crt \
  -days 36500 -nodes -batch \
  -subj "/C=US/ST=NA/L=NA/O=AssetLayer/CN=validator"
```

#### 4. Configure Node

Create `/etc/avalanchego/node.json`:

```json
{
  "http-host": "0.0.0.0",
  "http-port": 9650,
  "staking-port": 9651,
  "public-ip-resolution-service": "opendns",
  "bootstrap-ips": "<BOOTSTRAP_IP_1>:9651,<BOOTSTRAP_IP_2>:9651,<BOOTSTRAP_IP_3>:9651",
  "bootstrap-ids": "<NODE_ID_1>,<NODE_ID_2>,<NODE_ID_3>",
  "api-info-enabled": true,
  "api-health-enabled": true,
  "index-enabled": true,
  "log-level": "info",
  "db-type": "leveldb",
  "staking-enabled": true,
  "staking-tls-cert-file": "/opt/avalanchego/staking/staker.crt",
  "staking-tls-key-file": "/opt/avalanchego/staking/staker.key",
  "data-dir": "/opt/avalanchego",
  "plugin-dir": "/opt/avalanchego/plugins"
}
```

#### 5. Create Systemd Service

```bash
sudo cat > /etc/systemd/system/avalanchego.service << 'EOF'
[Unit]
Description=AvalancheGo — AssetLayer L1 Validator
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=avalanche
ExecStart=/usr/local/bin/avalanchego --config-file=/etc/avalanchego/node.json
Restart=always
RestartSec=5
LimitNOFILE=65535
StandardOutput=append:/opt/avalanchego/logs/avalanchego.log
StandardError=append:/opt/avalanchego/logs/avalanchego.log

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable avalanchego
sudo systemctl start avalanchego
```

## Verify Your Node

```bash
# Check service status
sudo systemctl status avalanchego

# Get your Node ID (share this with the AssetLayer team)
curl -s -X POST --data '{"jsonrpc":"2.0","method":"info.getNodeID","params":{},"id":1}' \
  -H 'content-type:application/json' http://127.0.0.1:9650/ext/info | jq

# Check if node is bootstrapped
curl -s -X POST --data '{"jsonrpc":"2.0","method":"info.isBootstrapped","params":{"chain":"AssetLayer"},"id":1}' \
  -H 'content-type:application/json' http://127.0.0.1:9650/ext/info | jq

# Check connected peers
curl -s -X POST --data '{"jsonrpc":"2.0","method":"info.peers","params":{},"id":1}' \
  -H 'content-type:application/json' http://127.0.0.1:9650/ext/info | jq '.result.numPeers'
```

## Monitoring

```bash
# Logs
tail -f /opt/avalanchego/logs/avalanchego.log

# Disk usage
du -sh /opt/avalanchego/db/

# Health check
curl -s http://127.0.0.1:9650/ext/health | jq
```

## Troubleshooting

| Issue | Solution |
|---|---|
| Node not syncing | Check firewall: port 9651 must be open (TCP+UDP) |
| No peers | Verify bootstrap IPs/IDs are correct |
| High disk usage | Enable pruning in chain config |
| Connection refused | Ensure `http-host: "0.0.0.0"` in node config |

## Contact

For bootstrap node addresses, validator registration, or support, contact the AssetLayer team.
