# Revenue Split Distribution Contract

A decentralized protocol for automated, transparent revenue distribution among multiple parties on the Stacks blockchain. This smart contract enables creation of customizable payment splits with percentage-based allocations, supports multiple concurrent distributions, and provides complete audit trails of all transactions.

## Overview

The Revenue Split Distribution Contract is designed for DAOs, partnerships, royalty payments, and collaborative revenue sharing scenarios where multiple parties need to receive proportional payments automatically and transparently.

## Features

- **Flexible Split Creation**: Create revenue splits with up to 20 beneficiaries per split
- **Percentage-Based Allocations**: Distribute funds using basis points (10,000 = 100%)
- **Multi-Split Support**: Manage multiple independent revenue splits simultaneously
- **Automated Distribution**: Execute distributions to all beneficiaries in a single transaction
- **Comprehensive Tracking**: Track cumulative amounts received by each beneficiary
- **Access Control**: Split owners can manage their splits independently
- **Emergency Controls**: Protocol administrator can pause operations and execute emergency withdrawals
- **Audit Trail**: Complete transaction history for all distributions

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u1001)`: Caller lacks required permissions
- `ERR-INVALID-RECIPIENT (u1002)`: Recipient address is invalid or prohibited
- `ERR-INVALID-PERCENTAGE (u1003)`: Percentage value is out of valid range
- `ERR-INSUFFICIENT-BALANCE (u1004)`: Contract balance too low for distribution
- `ERR-ALREADY-EXISTS (u1005)`: Split already exists
- `ERR-NOT-FOUND (u1006)`: Split or allocation not found
- `ERR-INVALID-AMOUNT (u1007)`: Amount is zero or invalid
- `ERR-PERCENTAGE-OVERFLOW (u1008)`: Total percentages exceed 100%
- `ERR-EMPTY-RECIPIENTS-LIST (u1009)`: No recipients provided
- `ERR-PAYMENT-FAILED (u1010)`: Transfer operation failed
- `ERR-INVALID-TOKEN-CONTRACT (u1011)`: Token contract is invalid
- `ERR-INVALID-NAME (u1012)`: Split name is invalid
- `ERR-INVALID-RECIPIENTS (u1013)`: Recipients list contains invalid entries

### Configuration
- `basis-points-total`: 10,000 (represents 100%)
- `minimum-distribution-amount`: 1,000,000 microSTX
- `fallback-split-name`: "Untitled Split"
- `prohibited-burn-address`: SP000000000000000000002Q6VF78

## Data Structures

### Revenue Split Configuration
```clarity
{
  split-owner: principal,
  split-name: (string-ascii 50),
  cumulative-percentage: uint,
  is-active: bool,
  creation-block-height: uint
}
```

### Beneficiary Allocation
```clarity
{
  allocation-percentage: uint,
  cumulative-amount-received: uint,
  is-allocation-active: bool
}
```

### Beneficiary Entry Input
```clarity
{
  recipient: principal,
  percentage: uint
}
```

## Public Functions

### create-revenue-split
Creates a new revenue split with specified beneficiaries and allocations.

**Parameters:**
- `split-name`: ASCII string up to 50 characters
- `beneficiaries-data`: List of up to 20 beneficiary entries with recipient addresses and percentages

**Returns:** Split identifier (uint)

**Requirements:**
- Protocol must not be paused
- Split name must be valid (1-50 characters)
- At least one beneficiary required
- Total percentages must not exceed 10,000 basis points
- All recipients must be unique and valid
- No duplicate addresses allowed

### distribute-revenue
Distributes the contract's STX balance to all beneficiaries of a split according to their allocations.

**Parameters:**
- `split-identifier`: ID of the split to distribute from
- `beneficiaries-list`: List of beneficiary addresses to receive payments

**Returns:** Success boolean

**Requirements:**
- Caller must be split owner or contract administrator
- Split must be active
- Contract balance must meet minimum distribution amount
- Protocol must not be paused
- Beneficiaries list must be valid

### deposit-to-split
Deposits STX into the contract for future distribution.

**Parameters:**
- `split-identifier`: ID of the target split
- `deposit-amount`: Amount of STX to deposit (in microSTX)

**Returns:** Success boolean

**Requirements:**
- Split must exist and be active
- Amount must be greater than zero
- Protocol must not be paused

### update-beneficiary-percentage
Modifies the allocation percentage for a specific beneficiary.

**Parameters:**
- `split-identifier`: ID of the split
- `beneficiary-principal`: Address of the beneficiary to update
- `new-percentage`: New allocation percentage in basis points

**Returns:** Success boolean

**Requirements:**
- Caller must be the split owner
- Split must be active
- Beneficiary must exist in the split
- New percentage must be valid (1-10,000)
- Protocol must not be paused

### disable-revenue-split
Deactivates a revenue split to prevent further distributions.

**Parameters:**
- `split-identifier`: ID of the split to disable

**Returns:** Success boolean

**Requirements:**
- Caller must be the split owner
- Split must currently be active
- Protocol must not be paused

### activate-protocol-pause
Emergency pause for all protocol operations (administrator only).

**Returns:** Success boolean

### deactivate-protocol-pause
Resumes protocol operations after pause (administrator only).

**Returns:** Success boolean

### execute-emergency-withdrawal
Allows administrator to withdraw funds during protocol pause.

**Parameters:**
- `withdrawal-amount`: Amount to withdraw in microSTX

**Returns:** Success boolean

**Requirements:**
- Caller must be contract administrator
- Protocol must be paused
- Amount must be greater than zero

## Read-Only Functions

### get-split-configuration
Retrieves the configuration for a specific split.

**Parameters:**
- `split-identifier`: ID of the split

**Returns:** Split configuration or none

### get-beneficiary-allocation
Gets allocation details for a specific beneficiary in a split.

**Parameters:**
- `split-identifier`: ID of the split
- `beneficiary-address`: Address of the beneficiary

**Returns:** Allocation details or none

### get-principal-splits
Returns all split identifiers associated with a principal.

**Parameters:**
- `principal-address`: Address to query

**Returns:** List of split identifiers

### get-next-split-identifier
Returns the identifier that will be assigned to the next created split.

**Returns:** Next split ID (uint)

### get-protocol-pause-status
Checks if the protocol is currently paused.

**Returns:** Boolean pause status

### compute-proportional-amount
Calculates the proportional amount based on total and percentage.

**Parameters:**
- `total-to-distribute`: Total amount available
- `percentage-share`: Allocation percentage in basis points

**Returns:** Calculated proportional amount

### validate-beneficiary-data
Validates a complete beneficiary data structure.

**Parameters:**
- `beneficiaries-list`: List of beneficiary entries to validate

**Returns:** Boolean validation result

## Usage Examples

### Creating a Revenue Split

```clarity
(contract-call? .revenue-split create-revenue-split 
  "Project Revenue Split"
  (list
    { recipient: 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7, percentage: u5000 }
    { recipient: 'SP2Q1SZSETS27AZ9FE0BH6C6B7MVC25E4N6C2VE7D, percentage: u3000 }
    { recipient: 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE, percentage: u2000 }
  )
)
```

### Depositing Funds

```clarity
(contract-call? .revenue-split deposit-to-split u1 u10000000)
```

### Distributing Revenue

```clarity
(contract-call? .revenue-split distribute-revenue 
  u1
  (list 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    'SP2Q1SZSETS27AZ9FE0BH6C6B7MVC25E4N6C2VE7D
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
  )
)
```

### Updating Allocation

```clarity
(contract-call? .revenue-split update-beneficiary-percentage 
  u1 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u6000
)
```

## Security Considerations

- Split owners have full control over their splits but cannot modify others
- Contract administrator has emergency pause and withdrawal capabilities
- Burn address and contract address are blocked from receiving distributions
- All percentage calculations use basis points to avoid precision loss
- Duplicate beneficiaries are prevented automatically
- Maximum of 20 beneficiaries per split to prevent gas issues

## Limitations

- Maximum 20 beneficiaries per split
- Maximum 100 splits tracked per principal
- Split names limited to 50 ASCII characters
- Minimum distribution amount: 1,000,000 microSTX
- Percentages must total 10,000 basis points or less
- Only STX distributions supported (no SIP-010 tokens in current version)

## Contract Administration

The contract administrator (deployer) has special privileges:
- Pause and unpause the entire protocol
- Execute emergency withdrawals during pause
- All other operations require split ownership