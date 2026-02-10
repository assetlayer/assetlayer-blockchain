# AssetLayer L1 Blockchain

A custom EVM-compatible Layer 1 blockchain built on the Avalanche framework.

| Parameter | Value |
|---|---|
| **Network Name** | AssetLayer Testnet |
| **Chain ID** | `42069` |
| **Native Token** | ASL (AssetLayer) |
| **Token Decimals** | 18 |
| **Total Supply** | 20,000,000,000 ASL |
| **Consensus** | Avalanche Snowman |
| **EVM Compatible** | Yes (Subnet-EVM) |
| **Block Time** | ~2 seconds |

## Quick Start

### Add AssetLayer to MetaMask

| Field | Value |
|---|---|
| Network Name | AssetLayer Testnet |
| RPC URL | `http://<VALIDATOR_IP>:9650/ext/bc/AssetLayer/rpc` |
| Chain ID | `42069` |
| Currency Symbol | ASL |
| Explorer | `http://<EXPLORER_IP>` |

### Get Test Tokens

Visit the [Faucet](http://<FAUCET_IP>:3000) to receive 100 ASL test tokens.

## Project Structure

```
assetlayer-blockchain/
├── chain/                     # Blockchain configuration
│   ├── genesis.json           # Genesis block with 20B ASL allocation
│   ├── chain_config.json      # Subnet-EVM runtime config
│   └── node_config.json       # AvalancheGo node settings
├── explorer/                  # Blockscout explorer
│   ├── docker-compose.yml     # Full Blockscout stack
│   ├── .env                   # Explorer environment config
│   └── nginx.conf             # Reverse proxy config
├── faucet/                    # Testnet faucet
│   ├── server.js              # Express API server
│   ├── public/index.html      # Faucet web UI
│   ├── package.json           # Dependencies
│   ├── Dockerfile             # Container image
│   └── .env.example           # Environment template
├── infra/terraform/           # GCP infrastructure
│   ├── main.tf                # VMs, networking, firewall
│   ├── variables.tf           # Configuration variables
│   ├── outputs.tf             # IP address outputs
│   └── terraform.tfvars.example
├── scripts/                   # Deployment scripts
│   ├── setup-validator.sh     # Initial validator provisioning
│   ├── join-network.sh        # External validator onboarding
│   └── setup-explorer.sh      # Blockscout deployment
└── docs/
    └── VALIDATORS.md          # Validator guide
```

## Infrastructure (GCP)

The infrastructure is managed with Terraform and deploys to Google Cloud Platform:

- **3x Validator Nodes** — `e2-standard-4` (4 vCPU, 16GB RAM, 500GB SSD)
- **1x Explorer** — `e2-standard-4` (Blockscout + PostgreSQL)
- **1x Faucet** — `e2-small` (Node.js faucet app)

### Deploy Infrastructure

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your GCP project ID

terraform init
terraform plan
terraform apply
```

## Becoming a Validator

See [VALIDATORS.md](docs/VALIDATORS.md) for the complete guide.

**Quick version:**
```bash
# On a new Ubuntu 22.04 server (8GB+ RAM, 200GB+ disk)
curl -O https://raw.githubusercontent.com/assetlayer/assetlayer-blockchain/main/scripts/join-network.sh
chmod +x join-network.sh
# Edit BOOTSTRAP_IPS and BOOTSTRAP_IDS in the script
sudo ./join-network.sh
```

## Components

### Blockchain (Avalanche Subnet-EVM)
- EVM-compatible smart contract execution
- Custom $ASL native token for gas fees
- Precompiles: ContractDeployerAllowList, FeeManager
- ~2 second block times with Snowman consensus

### Explorer (Blockscout)
- Full transaction and block indexing
- Smart contract verification
- Token tracking and analytics
- Real-time WebSocket updates

### Faucet
- Rate-limited (1 request per address per 24h)
- 100 ASL per drip
- MetaMask network auto-add
- Transaction explorer links

## License

MIT
