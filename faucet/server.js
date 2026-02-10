// =============================================================================
// AssetLayer L1 Testnet Faucet — Server
// =============================================================================
require('dotenv').config();
const express = require('express');
const { ethers } = require('ethers');
const { RateLimiterMemory } = require('rate-limiter-flexible');
const helmet = require('helmet');
const cors = require('cors');
const path = require('path');

const app = express();

// --- Configuration ---
const CONFIG = {
  rpcUrl: process.env.RPC_URL || 'http://localhost:9650/ext/bc/AssetLayer/rpc',
  chainId: parseInt(process.env.CHAIN_ID || '42069'),
  chainName: process.env.CHAIN_NAME || 'AssetLayer Testnet',
  tokenSymbol: process.env.TOKEN_SYMBOL || 'ASL',
  tokenDecimals: parseInt(process.env.TOKEN_DECIMALS || '18'),
  faucetPrivateKey: process.env.FAUCET_PRIVATE_KEY || '',
  dripAmount: process.env.DRIP_AMOUNT || '100',
  rateLimitSeconds: parseInt(process.env.RATE_LIMIT_SECONDS || '86400'),
  port: parseInt(process.env.PORT || '3000'),
  host: process.env.HOST || '0.0.0.0',
  explorerUrl: process.env.EXPLORER_URL || '',
};

// --- Provider & Wallet ---
let provider;
let wallet;
let faucetBalance = '0';

function initWallet() {
  if (!CONFIG.faucetPrivateKey) {
    console.error('ERROR: FAUCET_PRIVATE_KEY not set in .env');
    process.exit(1);
  }
  provider = new ethers.JsonRpcProvider(CONFIG.rpcUrl, {
    chainId: CONFIG.chainId,
    name: CONFIG.chainName,
  });
  wallet = new ethers.Wallet(CONFIG.faucetPrivateKey, provider);
  console.log(`Faucet wallet: ${wallet.address}`);
}

async function updateBalance() {
  try {
    const balance = await provider.getBalance(wallet.address);
    faucetBalance = ethers.formatEther(balance);
  } catch (err) {
    console.error('Failed to fetch balance:', err.message);
  }
}

// --- Rate Limiter ---
const rateLimiter = new RateLimiterMemory({
  points: 1,
  duration: CONFIG.rateLimitSeconds,
});

const ipRateLimiter = new RateLimiterMemory({
  points: 3,
  duration: CONFIG.rateLimitSeconds,
});

// --- Middleware ---
app.use(helmet({
  contentSecurityPolicy: false,
}));
app.use(cors());
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// --- Request Queue ---
const pendingTxs = new Map();

// --- Routes ---

// Get chain/faucet info
app.get('/api/info', async (req, res) => {
  await updateBalance();
  res.json({
    chainName: CONFIG.chainName,
    chainId: CONFIG.chainId,
    tokenSymbol: CONFIG.tokenSymbol,
    tokenDecimals: CONFIG.tokenDecimals,
    dripAmount: CONFIG.dripAmount,
    rateLimitHours: Math.floor(CONFIG.rateLimitSeconds / 3600),
    faucetAddress: wallet ? wallet.address : 'Not initialized',
    faucetBalance: faucetBalance,
    rpcUrl: CONFIG.rpcUrl,
    explorerUrl: CONFIG.explorerUrl,
  });
});

// Request tokens
app.post('/api/faucet', async (req, res) => {
  const { address } = req.body;

  // Validate address
  if (!address || !ethers.isAddress(address)) {
    return res.status(400).json({
      success: false,
      error: 'Invalid Ethereum address',
    });
  }

  const normalizedAddress = address.toLowerCase();
  const clientIp = req.headers['x-forwarded-for'] || req.ip || req.connection.remoteAddress;

  // Check rate limits
  try {
    await rateLimiter.consume(normalizedAddress);
  } catch (rlRes) {
    const retryAfter = Math.ceil(rlRes.msBeforeNext / 1000 / 60);
    return res.status(429).json({
      success: false,
      error: `Rate limited. Try again in ${retryAfter} minutes.`,
    });
  }

  try {
    await ipRateLimiter.consume(clientIp);
  } catch (rlRes) {
    const retryAfter = Math.ceil(rlRes.msBeforeNext / 1000 / 60);
    return res.status(429).json({
      success: false,
      error: `Too many requests from your IP. Try again in ${retryAfter} minutes.`,
    });
  }

  // Check if there's already a pending tx for this address
  if (pendingTxs.has(normalizedAddress)) {
    return res.status(429).json({
      success: false,
      error: 'Transaction already pending for this address.',
    });
  }

  try {
    pendingTxs.set(normalizedAddress, true);
    const amount = ethers.parseEther(CONFIG.dripAmount);

    console.log(`Sending ${CONFIG.dripAmount} ${CONFIG.tokenSymbol} to ${address}...`);

    const tx = await wallet.sendTransaction({
      to: address,
      value: amount,
    });

    console.log(`  TX Hash: ${tx.hash}`);

    // Wait for confirmation
    const receipt = await tx.wait(1);

    pendingTxs.delete(normalizedAddress);
    await updateBalance();

    const explorerTxUrl = CONFIG.explorerUrl
      ? `${CONFIG.explorerUrl}/tx/${tx.hash}`
      : null;

    res.json({
      success: true,
      txHash: tx.hash,
      amount: CONFIG.dripAmount,
      symbol: CONFIG.tokenSymbol,
      explorerUrl: explorerTxUrl,
      blockNumber: receipt.blockNumber,
    });
  } catch (err) {
    pendingTxs.delete(normalizedAddress);
    console.error(`Failed to send to ${address}:`, err.message);
    res.status(500).json({
      success: false,
      error: 'Transaction failed. Please try again later.',
    });
  }
});

// Health check
app.get('/api/health', async (req, res) => {
  try {
    const blockNumber = await provider.getBlockNumber();
    res.json({
      status: 'ok',
      blockNumber,
      faucetAddress: wallet.address,
    });
  } catch (err) {
    res.status(503).json({
      status: 'error',
      error: err.message,
    });
  }
});

// --- Start Server ---
initWallet();
updateBalance();

// Refresh balance every 60s
setInterval(updateBalance, 60000);

app.listen(CONFIG.port, CONFIG.host, () => {
  console.log('');
  console.log('==============================================');
  console.log('  AssetLayer Testnet Faucet');
  console.log('==============================================');
  console.log(`  URL:     http://${CONFIG.host}:${CONFIG.port}`);
  console.log(`  Chain:   ${CONFIG.chainName} (${CONFIG.chainId})`);
  console.log(`  Drip:    ${CONFIG.dripAmount} ${CONFIG.tokenSymbol}`);
  console.log(`  Wallet:  ${wallet.address}`);
  console.log('==============================================');
  console.log('');
});
