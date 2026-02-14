 Catalyst Yield Protocol

## Overview

Catalyst Yield Protocol is a decentralized finance (DeFi) protocol built on the Stacks blockchain that enables participants to stake STX tokens and earn algorithmically generated yields. The protocol implements a sophisticated epoch-based reward system with maturation bonuses to incentivize long-term participation.

## Key Features

###  Core Functionality

- **Stake Initiation**: Participants can stake STX with a minimum threshold to begin earning yields
- **Stake Amplification**: Existing participants can increase their staked position without resetting maturation timers
- **Yield Harvesting**: Claim accumulated rewards at any time without unstaking
- **Position Termination**: Withdraw both principal and pending yields in a single transaction

###  Advanced Mechanisms

- **Epoch-Based Rewards**: Time is divided into epochs (~144 blocks/day) for structured yield calculation
- **Maturation Multiplier**: Stakes mature after 30 epochs, earning a 1.5x yield multiplier
- **Dynamic Reserves**: Protocol maintains a catalyst reserve pool for sustainable reward distribution
- **Real-Time Projections**: Query estimated future yields based on current positions

## Smart Contract Architecture

### Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MINIMUM-STAKE-THRESHOLD` | 1,000,000 μSTX | Minimum stake requirement (1 STX) |
| `AMPLIFICATION-FACTOR` | 10,000 | Base yield rate (100% APY in basis points) |
| `EPOCH-DURATION` | 144 blocks | Approximately 1 day |
| `MATURATION-MULTIPLIER` | 150 | 1.5x bonus after maturation (in basis points) |

### Public Functions

#### `(initiate-stake (stake-quantity uint))`
Begins a new staking position. Requires minimum stake threshold and no existing position.

#### `(amplify-stake (additional-quantity uint))`
Increases existing stake without resetting maturation progress.

#### `(harvest-yield)`
Claims accumulated rewards while maintaining the staked position.

#### `(terminate-stake)`
Withdraws entire position including principal and pending yields.

#### `(replenish-catalyst-reserve (replenishment-amount uint))`
Owner-only function to add funds to the reward pool.

#### `(advance-epoch)`
Owner-only function to progress to the next reward epoch.

#### `(toggle-protocol-state)`
Owner-only emergency function to pause/unpause the protocol.

### Read-Only Functions

- `get-participant-position`: Retrieve full position details for any participant
- `calculate-pending-yield`: Calculate current claimable rewards
- `get-protocol-metrics`: View global protocol statistics
- `calculate-maturation-status`: Check maturation progress and bonus eligibility
- `estimate-yield-projection`: Project future earnings over specified epochs

## Yield Calculation

### Base Yield Formula
```
base_yield = (staked_amount × AMPLIFICATION_FACTOR × epochs_elapsed) / 1,000,000
```

### Matured Yield Formula
```
matured_yield = (base_yield × MATURATION_MULTIPLIER) / 100
```

After 30 epochs, participants receive a 50% bonus on all subsequent yields.

## Usage Example
```clarity
;; Stake 10 STX
(contract-call? .catalyst-yield initiate-stake u10000000)

;; Check position after 5 epochs
(contract-call? .catalyst-yield get-participant-position tx-sender)

;; Harvest accumulated rewards
(contract-call? .catalyst-yield harvest-yield)

;; Add more stake
(contract-call? .catalyst-yield amplify-stake u5000000)

;; Check maturation status
(contract-call? .catalyst-yield calculate-maturation-status tx-sender)

;; Withdraw everything
(contract-call? .catalyst-yield terminate-stake)
```

## Error Codes

| Code | Name | Description |
|------|------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Unauthorized action or protocol paused |
| u101 | ERR-INSUFFICIENT-BALANCE | Insufficient funds or no yield to claim |
| u102 | ERR-ALREADY-STAKED | User already has an active stake |
| u103 | ERR-NO-STAKE-FOUND | No active stake exists for user |
| u104 | ERR-MINIMUM-STAKE-REQUIRED | Stake below minimum threshold |
| u105 | ERR-INVALID-PARAMETERS | Invalid input parameters |
| u106 | ERR-POOL-EXHAUSTED | Insufficient catalyst reserve |

## Deployment

1. Deploy the contract to Stacks blockchain
2. Replenish the catalyst reserve with initial funds
3. Announce the contract address to participants
4. Begin advancing epochs on a daily schedule