# BitBridge Exchange 

A decentralized cross-chain exchange built on the Stacks blockchain, enabling secure token swaps with Bitcoin-level security.

## Overview

BitBridge Exchange is an automated market maker (AMM) DEX that allows users to:
- Swap tokens across different chains
- Provide liquidity and earn fees
- Trade with minimal slippage
- Benefit from Bitcoin's security through Stacks

## Features

### Core Functionality
- **Liquidity Pools**: Create and manage token pair liquidity pools
- **Token Swaps**: Execute efficient token swaps with automatic pricing
- **Liquidity Provision**: Add/remove liquidity and earn trading fees
- **Fee Management**: Configurable fee structure (default 0.3%)
- **Slippage Protection**: Built-in minimum output amounts for trades
- **Admin Controls**: Pause mechanism and token whitelisting

### Security Features
- Owner-only administrative functions
- Contract pause functionality for emergencies
- Slippage protection on all trades
- Token verification system
- Integer overflow protection

## Smart Contract Architecture

### Data Structures

**Liquidity Pools**
```clarity
{ token-x, token-y } → {
  reserve-x: uint,
  reserve-y: uint,
  total-liquidity: uint,
  fee-accumulated-x: uint,
  fee-accumulated-y: uint
}
```

**Liquidity Provider Shares**
```clarity
{ provider, token-x, token-y } → { shares: uint }
```

**Supported Tokens**
```clarity
token-principal → { enabled: bool, symbol: string, decimals: uint }
```

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js v16+ (for testing)
- Stacks wallet (Hiro Wallet recommended)

### Installation

```bash
# Clone the repository
git clone https://github.com/chidinma68/BitBridge-Exchange.git
cd bitbridge-exchange

# Install Clarinet (if not already installed)
# macOS/Linux
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin/

# Verify installation
clarinet --version
```

### Project Setup

```bash
# Initialize Clarinet project
clarinet new bitbridge-exchange
cd bitbridge-exchange

# Add the contract
# Copy the smart contract code to contracts/bitbridge-exchange.clar

# Check syntax
clarinet check

# Run tests
clarinet test
```

### Configuration

Create `Clarinet.toml` configuration:

```toml
[project]
name = "bitbridge-exchange"
authors = ["Your Name <your.email@example.com>"]
description = "Cross-chain DEX on Stacks"
telemetry = false

[contracts.bitbridge-exchange]
path = "contracts/bitbridge-exchange.clar"
clarity_version = 2
epoch = 2.4
```

## Usage Examples

### Creating a Liquidity Pool

```clarity
;; Create a new STX/USDA pool
(contract-call? .bitbridge-exchange create-pool 
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.stx-token
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.usda-token
  u1000000000  ;; 1,000 STX (6 decimals)
  u5000000000  ;; 5,000 USDA (6 decimals)
)
```

### Adding Liquidity

```clarity
;; Add liquidity to existing pool
(contract-call? .bitbridge-exchange add-liquidity
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.stx-token
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.usda-token
  u100000000   ;; 100 STX
  u500000000   ;; 500 USDA
  u1000        ;; Minimum liquidity tokens expected
)
```

### Swapping Tokens

```clarity
;; Swap STX for USDA
(contract-call? .bitbridge-exchange swap-exact-x-for-y
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.stx-token
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.usda-token
  u10000000    ;; 10 STX input
  u48000000    ;; Minimum 48 USDA output (slippage protection)
)
```

### Removing Liquidity

```clarity
;; Remove liquidity from pool
(contract-call? .bitbridge-exchange remove-liquidity
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.stx-token
  'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.usda-token
  u5000        ;; Liquidity shares to burn
  u50000000    ;; Minimum STX expected
  u250000000   ;; Minimum USDA expected
)
```


## API Reference

### Read-Only Functions

- `get-pool-details (token-x principal) (token-y principal)` - Returns pool information
- `get-user-liquidity (user principal) (token-x principal) (token-y principal)` - Returns user's LP shares
- `calculate-swap-output (amount-in uint) (reserve-in uint) (reserve-out uint)` - Calculates swap output
- `get-fee-rate` - Returns current fee rate
- `is-paused` - Returns contract pause status
- `is-token-supported (token principal)` - Checks if token is whitelisted

### Public Functions

#### Admin Functions
- `set-pause-status (paused bool)` - Pause/unpause contract
- `set-fee-rate (new-fee uint)` - Update trading fee
- `add-supported-token (token principal) (symbol string) (decimals uint)` - Whitelist token
- `remove-supported-token (token principal)` - Remove token from whitelist

#### Liquidity Functions
- `create-pool (token-x principal) (token-y principal) (amount-x uint) (amount-y uint)` - Create new pool
- `add-liquidity (...)` - Add liquidity to existing pool
- `remove-liquidity (...)` - Remove liquidity from pool

#### Trading Functions
- `swap-exact-x-for-y (...)` - Swap token X for token Y
- `swap-exact-y-for-x (...)` - Swap token Y for token X

## Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner only action |
| u101 | Not authorized |
| u102 | Invalid amount |
| u103 | Insufficient liquidity |
| u104 | Slippage too high |
| u105 | Pool already exists |
| u106 | Pool not found |
| u107 | Invalid token |
| u108 | Contract paused |

## Security Considerations

1. **Reentrancy**: Contract follows checks-effects-interactions pattern
2. **Integer Overflow**: Clarity's built-in overflow protection
3. **Access Control**: Admin functions restricted to contract owner
4. **Slippage Protection**: All trades require minimum output amounts
5. **Emergency Stop**: Pause functionality for critical situations

## Deployment

### Testnet Deployment

```bash
# Check contract
clarinet check

# Deploy to testnet
clarinet deploy --testnet

# Or use Clarinet console
clarinet console
```

### Mainnet Deployment

```bash
# Generate deployment plan
clarinet deployment generate --mainnet

# Apply deployment
clarinet deployment apply --mainnet
```

## Roadmap

- [ ] Multi-hop swaps (token A → B → C)
- [ ] Price oracle integration
- [ ] Limit orders
- [ ] Concentrated liquidity
- [ ] Flash loan support
- [ ] Governance token
- [ ] Cross-chain bridge integration
- [ ] Mobile app