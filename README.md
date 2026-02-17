# SlashGov

Network consensus governance enabling community oversight of validator participation and penalties on the Stacks blockchain.

SlashGov is a decentralized governance contract written in Clarity that allows STX holders to stake tokens, monitor validator behavior, submit slash proposals, vote on penalties, and enforce them on-chain. It provides a transparent, trustless mechanism for communities to hold validators accountable without relying on any central authority.

---

## Table of Contents

- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Project Structure](#project-structure)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)

---

## Features

- **Validator Registration**: Any principal can register as a validator by staking a minimum of 1 STX (1,000,000 micro-STX). A hard cap of 100 validators enforces manageable network size.
- **Stake Management**: Validators can increase their stake at any time. Community members (stakers) deposit STX to obtain proportional voting power in governance decisions.
- **Unbonding Period**: Stakers must wait approximately 2 days (288 blocks) after initiating an unstake before withdrawing funds, preventing flash-loan style vote manipulation.
- **Slash Proposals**: Any active staker can submit a slash proposal against a misbehaving validator, including a plain-language description of the alleged infraction (up to 256 UTF-8 characters).
- **Stake-Weighted Voting**: Votes are weighted by the voter's staked balance at the time of voting, aligning influence with economic commitment.
- **Quorum and Passing Thresholds**: A proposal passes only when at least 30% of all staked tokens participate in the vote and at least 60% of those votes are in favor. Both conditions must be met.
- **Automatic Proposal Finalization**: After the voting period (approximately 1 day / 144 blocks), any participant can call `finalize-proposal` to resolve the proposal as PASSED or REJECTED based on the vote tally.
- **Penalty Execution**: A passed slash proposal can be executed to deduct 10% of the offending validator's stake. Slashed funds flow into an on-chain treasury.
- **Treasury Distribution**: The contract owner can distribute accumulated treasury funds to designated recipients such as whistleblowers or community reward pools.
- **Transparent Governance Stats**: Read-only functions expose real-time metrics including total staked, validator count, proposal count, and treasury balance.
- **Double-Vote Prevention**: The `votes` map records each voter's position per proposal, making duplicate votes impossible at the protocol level.

---

## Technical Specifications

| Parameter             | Value                        | Notes                                         |
|-----------------------|------------------------------|-----------------------------------------------|
| Blockchain            | Stacks                       | Secured by Bitcoin                            |
| Language              | Clarity 3                    | Decidable, interpreted smart contract language|
| Epoch                 | Latest                       | Configured in Clarinet.toml                   |
| Minimum Stake         | 1,000,000 micro-STX (1 STX)  | Applies to both validators and stakers        |
| Maximum Validators    | 100                          | Hard cap enforced in `register-validator`     |
| Proposal Duration     | 144 blocks (~1 day)          | Based on ~10-minute Stacks block times        |
| Unbonding Period      | 288 blocks (~2 days)         | Applied to staker withdrawals                 |
| Quorum Threshold      | 30%                          | Of total staked supply                        |
| Passing Threshold     | 60%                          | Of total votes cast                           |
| Slash Percentage      | 10%                          | Of the validator's current stake              |
| Contract Owner        | Deployer (`tx-sender`)       | Set immutably at deploy time                  |

### Proposal Status Codes

| Code | Label    | Meaning                                              |
|------|----------|------------------------------------------------------|
| 1    | ACTIVE   | Voting is open; proposal is within its duration     |
| 2    | PASSED   | Quorum met and 60%+ votes were in favor             |
| 3    | REJECTED | Quorum not met or fewer than 60% votes in favor     |
| 4    | EXECUTED | Slash penalty has been applied to the validator     |

### Error Codes

| Code | Constant                    | Trigger Condition                                          |
|------|-----------------------------|-------------------------------------------------------------|
| 100  | ERR-NOT-AUTHORIZED          | Caller is not the contract owner                            |
| 101  | ERR-ALREADY-REGISTERED      | Validator is already registered                             |
| 102  | ERR-VALIDATOR-NOT-FOUND     | No validator record found for the given principal           |
| 103  | ERR-INSUFFICIENT-STAKE      | Stake amount is below the minimum or is zero                |
| 104  | ERR-PROPOSAL-NOT-FOUND      | No proposal exists with the given ID                        |
| 105  | ERR-PROPOSAL-NOT-ACTIVE     | Proposal is not in ACTIVE status                            |
| 106  | ERR-PROPOSAL-EXPIRED        | Voting window has closed                                    |
| 107  | ERR-PROPOSAL-STILL-ACTIVE   | Proposal cannot be finalized before it expires              |
| 108  | ERR-ALREADY-VOTED           | Caller has already cast a vote on this proposal             |
| 109  | ERR-QUORUM-NOT-MET          | Total participation was below the 30% threshold             |
| 110  | ERR-PROPOSAL-NOT-PASSED     | Proposal must be in PASSED status to execute               |
| 112  | ERR-UNBONDING-ACTIVE        | An unbonding request is already in progress                 |
| 113  | ERR-UNBONDING-NOT-COMPLETE  | Unbonding period has not yet elapsed                        |
| 114  | ERR-NO-UNBONDING-REQUEST    | No active unbonding request found for the staker            |
| 116  | ERR-INVALID-INPUT           | Input value is zero or empty where a positive value is needed|
| 117  | ERR-MAX-VALIDATORS-REACHED  | The 100-validator cap is already at capacity                |
| 118  | ERR-VALIDATOR-INACTIVE      | Validator has been deregistered or fully slashed            |
| 119  | ERR-NOT-STAKER              | Caller has no staker record (has not staked any tokens)     |

---

## Project Structure

```
SlashGov/
├── README.md
├── .gitignore
└── SlashGov_contract/
    ├── Clarinet.toml           # Clarinet project configuration
    ├── package.json            # Node.js test dependencies
    ├── tsconfig.json           # TypeScript configuration
    ├── vitest.config.js        # Vitest test runner configuration
    ├── contracts/
    │   └── SlashGov.clar       # Main governance contract
    ├── settings/               # Clarinet network settings
    └── tests/
        └── SlashGov.test.ts    # Contract test suite
```

---

## Installation

### Prerequisites

- [Clarinet](https://docs.hiro.so/stacks/clarinet) v2.x or later
- [Node.js](https://nodejs.org/) v18 or later
- [npm](https://www.npmjs.com/) v9 or later

### Steps

1. Clone the repository:

   ```bash
   git clone <repository-url>
   cd SlashGov
   ```

2. Install Node.js dependencies for the test suite:

   ```bash
   cd SlashGov_contract
   npm install
   ```

3. Verify Clarinet can parse the contract:

   ```bash
   clarinet check
   ```

4. Run the test suite:

   ```bash
   npm test
   ```

5. (Optional) Run tests with coverage and cost reporting:

   ```bash
   npm run test:report
   ```

6. (Optional) Watch mode for continuous testing during development:

   ```bash
   npm run test:watch
   ```

---

## Usage Examples

The examples below use the Clarinet REPL. Start it with:

```bash
clarinet console
```

### Register as a Validator

A principal must stake at least 1 STX to register.

```clarity
;; Stake 5 STX (5,000,000 micro-STX) to register as a validator
(contract-call? .SlashGov register-validator u5000000)
```

### Increase Validator Stake

```clarity
;; Add 2 more STX to an existing validator position
(contract-call? .SlashGov increase-validator-stake u2000000)
```

### Stake Tokens as a Community Voter

```clarity
;; Stake 2 STX to participate in governance voting
(contract-call? .SlashGov stake-tokens u2000000)
```

### Submit a Slash Proposal

Only active stakers can submit proposals. The target must be an active validator.

```clarity
;; Propose a slash against a validator for downtime
(contract-call? .SlashGov propose-slash
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u"Validator was offline for 48 consecutive hours during block 100000-101152"
)
```

### Vote on a Proposal

```clarity
;; Vote in favor of slash proposal #1
(contract-call? .SlashGov vote u1 true)

;; Vote against slash proposal #1
(contract-call? .SlashGov vote u1 false)
```

### Finalize a Proposal

Call this after the voting window has closed (at least 144 blocks after creation).

```clarity
(contract-call? .SlashGov finalize-proposal u1)
;; Returns (ok u2) for PASSED or (ok u3) for REJECTED
```

### Execute a Passed Slash

```clarity
;; Deduct 10% of the validator's stake and move it to treasury
(contract-call? .SlashGov execute-slash u1)
;; Returns (ok <slash-amount-in-micro-stx>)
```

### Initiate and Complete Unstaking

```clarity
;; Step 1: Signal intent to unstake (starts 288-block unbonding timer)
(contract-call? .SlashGov initiate-unstake)

;; Step 2: After 288+ blocks have passed, withdraw the staked STX
(contract-call? .SlashGov withdraw-stake)
```

### Deregister as a Validator

```clarity
;; Voluntarily exit the validator set and reclaim stake
(contract-call? .SlashGov deregister-validator)
```

### Query Governance State

```clarity
;; Get global statistics
(contract-call? .SlashGov get-governance-stats)
;; Returns: { proposal-count: uint, validator-count: uint, total-staked: uint, treasury: uint }

;; Get a specific validator's details
(contract-call? .SlashGov get-validator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get a specific staker's details
(contract-call? .SlashGov get-staker 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)

;; Inspect a proposal
(contract-call? .SlashGov get-proposal u1)

;; Check a voter's record on a proposal
(contract-call? .SlashGov get-vote u1 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)

;; Preview quorum and passing status without finalizing
(contract-call? .SlashGov check-proposal-outcome u1)
```

---

## Contract Functions

### Public Functions

#### `register-validator (stake-amount uint)`

Registers the caller as a validator by transferring `stake-amount` micro-STX to the contract. Fails if the caller is already registered, the amount is below `MIN-STAKE-AMOUNT`, or the validator cap is reached.

**Parameters**
- `stake-amount`: Amount in micro-STX to stake. Must be >= 1,000,000.

**Returns**: `(ok true)` on success.

---

#### `increase-validator-stake (additional-stake uint)`

Adds to an existing validator's stake. The validator must be active.

**Parameters**
- `additional-stake`: Additional micro-STX to lock. Must be > 0.

**Returns**: `(ok true)` on success.

---

#### `deregister-validator`

Marks the caller as inactive, resets their on-chain stake to zero, and returns the full staked balance to the caller. No unbonding period applies to validators.

**Returns**: `(ok true)` on success.

---

#### `stake-tokens (amount uint)`

Deposits micro-STX from the caller into the contract, creating or adding to a staker record. Voting weight is proportional to the staked balance.

**Parameters**
- `amount`: Micro-STX to stake. Must be >= 1,000,000.

**Returns**: `(ok true)` on success.

---

#### `initiate-unstake`

Begins the unbonding countdown for the caller's staked tokens. The caller must be a registered staker without an existing unbonding request in progress.

**Returns**: `(ok true)` on success.

---

#### `withdraw-stake`

Transfers the caller's staked tokens back to them. Requires that the unbonding period (288 blocks) has fully elapsed since `initiate-unstake` was called.

**Returns**: `(ok true)` on success.

---

#### `propose-slash (validator principal) (description (string-utf8 256))`

Creates a new slash proposal targeting `validator`. The caller must be an active staker (not in unbonding) and the target must be an active validator. A non-empty description is required.

**Parameters**
- `validator`: Principal address of the validator to penalize.
- `description`: UTF-8 justification string, max 256 characters.

**Returns**: `(ok proposal-id)` where `proposal-id` is the newly assigned uint identifier.

---

#### `vote (proposal-id uint) (vote-for bool)`

Records the caller's vote on an active, non-expired proposal. Vote weight equals the caller's current stake. Unbonding stakers cannot vote.

**Parameters**
- `proposal-id`: ID of the proposal to vote on.
- `vote-for`: `true` to support the slash, `false` to oppose it.

**Returns**: `(ok true)` on success.

---

#### `finalize-proposal (proposal-id uint)`

Resolves an expired ACTIVE proposal. Checks whether quorum (30% participation) and the passing threshold (60% for-votes) have both been satisfied. Updates status to PASSED or REJECTED accordingly. Can be called by anyone.

**Parameters**
- `proposal-id`: ID of the proposal to finalize.

**Returns**: `(ok u2)` for PASSED, `(ok u3)` for REJECTED.

---

#### `execute-slash (proposal-id uint)`

Applies the penalty defined in a PASSED proposal. Deducts 10% of the target validator's stake and credits it to the treasury. Marks the proposal as EXECUTED. If the slash reduces the validator's stake to zero, the validator is automatically set to inactive.

**Parameters**
- `proposal-id`: ID of a PASSED proposal.

**Returns**: `(ok slash-amount)` where `slash-amount` is the number of micro-STX moved to the treasury.

---

#### `distribute-treasury (recipient principal) (amount uint)`

Transfers micro-STX from the treasury to `recipient`. Only the contract owner may call this function. Intended for rewarding whistleblowers or funding community initiatives.

**Parameters**
- `recipient`: Destination principal for the funds.
- `amount`: Micro-STX to transfer. Must be > 0 and <= current treasury balance.

**Returns**: `(ok true)` on success.

---

### Read-Only Functions

#### `get-validator (validator principal)`

Returns the validator's full record or `none` if not registered.

**Response fields**: `stake`, `registered-at`, `is-active`, `slash-count`, `total-slashed`.

---

#### `get-staker (staker principal)`

Returns the staker's full record or `none` if not registered.

**Response fields**: `stake`, `staked-at`, `unbonding-at`.

---

#### `get-proposal (proposal-id uint)`

Returns the full proposal record or `none` if not found.

**Response fields**: `proposer`, `validator`, `description`, `created-at`, `expires-at`, `votes-for`, `votes-against`, `status`.

---

#### `get-vote (proposal-id uint) (voter principal)`

Returns the voter's record for a specific proposal or `none` if they have not voted.

**Response fields**: `vote` (bool), `weight` (uint).

---

#### `check-proposal-outcome (proposal-id uint)`

Previews the current quorum and vote-passing status of a proposal without modifying state.

**Returns**: `(ok { quorum-met: bool, vote-passed: bool, votes-for: uint, votes-against: uint, status: uint })`.

---

#### `get-governance-stats`

Returns a snapshot of global contract state.

**Returns**: `{ proposal-count: uint, validator-count: uint, total-staked: uint, treasury: uint }`.

---

## Deployment Guide

### Deploy to Stacks Testnet

1. Ensure Clarinet is configured with a funded testnet account. Edit `settings/Testnet.toml` with your deployer address and private key, or use the Hiro Wallet CLI.

2. Check the contract for errors:

   ```bash
   clarinet check
   ```

3. Deploy using the Clarinet CLI:

   ```bash
   clarinet deployments apply --testnet
   ```

4. Alternatively, deploy using the Stacks CLI or a deployment script with `@stacks/transactions`:

   ```typescript
   import { makeContractDeploy, broadcastTransaction, AnchorMode } from "@stacks/transactions";
   import { readFileSync } from "fs";

   const codeBody = readFileSync("contracts/SlashGov.clar").toString();

   const tx = await makeContractDeploy({
     contractName: "SlashGov",
     codeBody,
     senderKey: process.env.DEPLOYER_PRIVATE_KEY!,
     network: "testnet",
     anchorMode: AnchorMode.Any,
   });

   const result = await broadcastTransaction({ transaction: tx, network: "testnet" });
   console.log(result.txid);
   ```

5. After deployment, the deployer address becomes the immutable `CONTRACT-OWNER`. There is no owner transfer mechanism, so use a secure, long-term key.

### Deploy to Stacks Mainnet

1. Switch the network parameter above to `"mainnet"` and use a mainnet-funded key.
2. Confirm the contract address displayed by Clarinet before broadcasting.
3. Verify the deployed contract on the [Hiro Explorer](https://explorer.hiro.so).

### Post-Deployment Checklist

- Confirm `get-governance-stats` returns zero values (clean initial state).
- Register at least one validator to initialize the validator count.
- Announce the contract address to community participants so they can stake and govern.
- Document the contract owner address publicly to allow accountability for treasury distributions.

---

## Security Notes

### Contract Owner Privilege

The `CONTRACT-OWNER` constant is set to `tx-sender` at deploy time and cannot be changed after deployment. The owner's sole privileged action is calling `distribute-treasury`. Choose the deployer key carefully; consider a multi-sig wallet or a well-secured hardware wallet.

### No Owner Transfer

There is no `set-owner` or ownership transfer function. If the deployer key is lost, treasury funds become permanently locked within the contract and cannot be distributed. Back up the deployment key securely.

### Validator Unbonding vs. Staker Unbonding

Validators who call `deregister-validator` receive their full stake back immediately with no unbonding delay. Only community stakers are subject to the 288-block unbonding period. This asymmetry is intentional: validators exit voluntarily and are not subject to slash proposals after deregistration, whereas stakers need a cooldown to prevent vote manipulation.

### Slash Execution Window

There is no expiry on executing a passed proposal. A PASSED proposal can be executed at any time in the future. If a validator deregisters before `execute-slash` is called, their stake will be zero, and the slash will execute against zero funds (resulting in `slash-amt = 0` and no net effect). Monitor passed proposals and execute them promptly.

### Treasury Custody

All slashed funds accumulate in the contract's internal `treasury` data variable. The STX remains locked in the contract principal and is accessible only via `distribute-treasury` called by the contract owner. There is no automatic distribution mechanism.

### Stake-Weighted Voting and Plutocracy Risk

Vote weight is proportional to staked balance. Large token holders have proportionally more influence over slash outcomes. Communities should consider this when evaluating the fairness of governance decisions and setting minimum stake requirements for proposals.

### Front-Running Proposals

Because all transactions on Stacks are public before confirmation, a validator targeted by a slash proposal can observe the pending transaction and attempt to `deregister-validator` before the proposal is included in a block. Front-running does not invalidate the proposal (the validator record still exists), but the slash will execute against whatever stake remains at execution time.

### Read-Only Functions and Off-Chain Verification

`check-proposal-outcome` and `get-governance-stats` expose all data needed to verify governance outcomes off-chain before submitting finalization transactions. Consumers should use these functions to confirm proposal status before calling `finalize-proposal` or `execute-slash`.

### Clarity Decidability

SlashGov is written in Clarity, a decidable language with no unbounded loops or dynamic dispatch. Every execution path terminates and its behavior can be fully analyzed statically, reducing the risk of unexpected gas exhaustion or reentrancy.

---

## License

ISC
