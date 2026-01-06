
A transparent, reputation-based credit scoring platform built on the Stacks blockchain using Clarity smart contracts. This system enables users to build verifiable financial reputations through on-chain activity tracking, payment history recording, and community-backed endorsements.

## Overview

The Blockchain Credit Scoring contract provides a decentralized alternative to traditional credit bureaus by recording financial behavior and calculating credit scores entirely on-chain. Users earn credit points through timely payments, successful loan completions, and peer endorsements while maintaining full transparency and data ownership.

## Core Features

### Credit Profile Management
- User registration with initial credit score allocation
- Profile updates and activity tracking
- Historical score snapshots and change tracking
- Account status management (active, frozen, suspended)

### Payment History Recording
- On-time payment tracking with reward multipliers
- Late payment penalties with severity levels
- Payment dispute resolution mechanism
- Automated score adjustments based on payment behavior

### Loan Performance Tracking
- Loan registration and completion recording
- Default tracking with credit impact calculation
- Repayment ratio calculations
- Loan type categorization (micro, personal, business)

### Endorsement System
- Peer-to-peer credit endorsements
- Endorsement weight based on endorser's score
- Anti-gaming mechanisms and cooldown periods
- Revocation support with penalty assessment

### Score Calculation Engine
- Multi-factor scoring algorithm
- Weighted component analysis
- Time-decay for historical events
- Real-time score updates

### Administrative Controls
- Score adjustment authority for edge cases
- User account freezing capabilities
- System parameter updates
- Emergency pause functionality

## Technical Architecture

### Data Structures

**User Credit Profile**
- Principal identifier
- Current credit score (0-850 range)
- Total payments made
- On-time payment count
- Late payment count
- Total loans taken
- Defaulted loans count
- Endorsement count
- Account creation timestamp
- Last activity timestamp
- Account status

**Payment Records**
- Payment identifier
- Payer principal
- Payment amount
- Due date
- Actual payment date
- Payment status
- Impact on credit score

**Loan Records**
- Loan identifier
- Borrower principal
- Loan amount
- Loan type
- Disbursement date
- Completion date
- Default status
- Final impact on score

**Endorsements**
- Endorser principal
- Endorsed user principal
- Endorsement weight
- Timestamp
- Active status

### Constants

- Minimum credit score: 300
- Maximum credit score: 850
- Initial score for new users: 500
- On-time payment bonus: 5 points
- Late payment penalty: 10 points
- Default penalty: 50 points
- Maximum endorsements per user: 20
- Score adjustment limit: 100 points
- Endorsement cooldown: 144 blocks (~1 day)

## Usage

### For Users

**Register a Credit Profile**
```clarity
(contract-call? .blockchain-credit-scoring register-user)
```

**Record a Payment**
```clarity
(contract-call? .blockchain-credit-scoring record-payment u1000 u1000 true)
```

**Request Endorsement**
```clarity
(contract-call? .blockchain-credit-scoring endorse-user 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

**Check Credit Score**
```clarity
(contract-call? .blockchain-credit-scoring get-credit-score 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### For Lenders

**Register a Loan**
```clarity
(contract-call? .blockchain-credit-scoring register-loan u5000 "personal")
```

**Complete Loan**
```clarity
(contract-call? .blockchain-credit-scoring complete-loan u1 false)
```

### For Administrators

**Adjust Score**
```clarity
(contract-call? .blockchain-credit-scoring admin-adjust-score 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 20 true)
```

**Freeze Account**
```clarity
(contract-call? .blockchain-credit-scoring freeze-account 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Security Considerations

- Only registered users can participate in the credit system
- Endorsements are time-locked to prevent spam
- Score adjustments are capped to prevent manipulation
- Admin functions are restricted to contract owner
- All state changes emit verifiable events
- Frozen accounts cannot perform scoring actions

## Development

### Prerequisites
- Clarinet CLI
- Node.js and npm
- Stacks wallet for testing

### Setup
```bash
clarinet check
clarinet test
clarinet console
```

### Testing
Run the test suite to verify contract functionality:
```bash
clarinet test
```

## License

MIT License - Free to use and modify
