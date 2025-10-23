# PayoutDAO Smart Contract

## Overview
PayoutDAO is a dividend allocation protocol with an investor voting mechanism built on the Stacks blockchain using Clarity smart contracts.

## Key Features

### 1. **Investor Management**
- Contract owner can add investors and allocate shares
- Tracks total shares across all investors
- Each investor's share determines their voting power and dividend allocation

### 2. **Dividend Pool**
- Anyone can deposit STX tokens into the dividend pool
- Pool balance is tracked and used for dividend distributions
- Funds are held securely in the contract

### 3. **Proposal System**
- Investors can create proposals to distribute dividends
- Each proposal includes:
  - Distribution amount
  - Description
  - Voting period (approximately 1 week)
  - Vote tracking (yes/no votes weighted by shares)

### 4. **Voting Mechanism**
- Share-weighted voting (1 share = 1 vote)
- 51% quorum requirement
- One vote per investor per proposal
- Voting only allowed during active voting period
- Simple majority required to pass (yes votes > no votes)

### 5. **Dividend Distribution**
- Proportional allocation based on share ownership
- Pull-based distribution (investors claim their dividends)
- Protection against double-claiming
- Automatic pool balance updates

## Public Functions

### Owner Functions
- `add-investor(investor: principal, shares: uint)` - Add investor with shares

### General Functions
- `deposit-to-pool(amount: uint)` - Deposit STX to dividend pool
- `create-proposal(amount: uint, description: string-ascii)` - Create distribution proposal
- `vote(proposal-id: uint, vote-yes: bool)` - Vote on a proposal
- `execute-proposal(proposal-id: uint)` - Execute a passed proposal
- `claim-dividend(proposal-id: uint)` - Claim dividend from executed proposal

## Read-Only Functions
- `get-investor-shares(investor: principal)` - Get investor's share count
- `get-total-shares()` - Get total shares in DAO
- `get-dividend-pool()` - Get current dividend pool balance
- `get-proposal(proposal-id: uint)` - Get proposal details
- `get-vote(proposal-id: uint, voter: principal)` - Get vote details
- `is-proposal-passed(proposal-id: uint)` - Check if proposal passed
- `has-claimed(proposal-id: uint, investor: principal)` - Check claim status
- `calculate-dividend(proposal-id: uint, investor: principal)` - Calculate potential dividend
- `get-proposal-count()` - Get total number of proposals

## Workflow Example

1. **Setup**: Owner adds investors with their respective shares
   ```clarity
   (contract-call? .PayoutDAO add-investor 'ST1INVESTOR1... u100)
   (contract-call? .PayoutDAO add-investor 'ST2INVESTOR2... u200)
   ```

2. **Funding**: Deposit STX to dividend pool
   ```clarity
   (contract-call? .PayoutDAO deposit-to-pool u1000000)
   ```

3. **Proposal**: Investor creates dividend distribution proposal
   ```clarity
   (contract-call? .PayoutDAO create-proposal u500000 "Q1 2024 Dividends")
   ```

4. **Voting**: Investors vote on the proposal
   ```clarity
   (contract-call? .PayoutDAO vote u0 true)  ;; Vote yes
   ```

5. **Execution**: After voting period ends and proposal passes, execute it
   ```clarity
   (contract-call? .PayoutDAO execute-proposal u0)
   ```

6. **Distribution**: Investors claim their dividends
   ```clarity
   (contract-call? .PayoutDAO claim-dividend u0)
   ```

## Security Features
- Owner-only investor management
- Proposal amount validation against pool balance
- Voting period enforcement
- Double-vote prevention
- Double-claim prevention
- Quorum requirements
- Share ownership validation

## Constants
- **Voting Period**: 1008 blocks (~1 week at 10 min/block)
- **Quorum**: 51% of total shares must vote
- **Clarity Version**: 3

## Error Codes
- `u100`: Owner only
- `u101`: Not an investor
- `u102`: Invalid amount
- `u103`: Proposal not found
- `u104`: Proposal expired
- `u105`: Proposal not passed
- `u106`: Already voted
- `u107`: Insufficient balance
- `u108`: Proposal already executed
- `u109`: No shares
- `u110`: Already claimed

## Contract Status
✅ Compiled successfully with Clarity v3
✅ All core features implemented
✅ Ready for testing and deployment
