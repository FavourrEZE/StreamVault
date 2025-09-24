# StreamVault 💧

**Decentralized Payment Streaming Protocol for Stacks**

StreamVault enables continuous, programmable value transfer through blockchain-secured payment streams. Perfect for salaries, subscriptions, token vesting, and any use case requiring automated, time-based payments.

## 🌟 Features

- **Continuous Payments**: Stream payments block-by-block for precise timing
- **Flexible Duration**: Create streams for any duration from minutes to years
- **Instant Settlement**: Recipients can claim earned payments at any time
- **Secure Escrow**: Funds are locked in smart contract until earned
- **Low Fees**: Only 1.5% service fee on claimed payments
- **Early Termination**: Either party can terminate streams with fair settlement

## 🚀 Getting Started

### Prerequisites

- Stacks wallet (Hiro Wallet, Xverse, etc.)
- STX tokens for transactions and streaming
- Basic understanding of Stacks blockchain

### Core Functions

#### For Senders (Stream Creators)

1. **Deposit Funds**
   ```clarity
   (deposit-funds amount)
   ```
   Add STX to your StreamVault balance for creating streams.

2. **Create Stream**
   ```clarity
   (create-stream recipient rate-per-block duration-blocks)
   ```
   - `recipient`: Principal address receiving the stream
   - `rate-per-block`: STX amount per block (in micro-STX)
   - `duration-blocks`: How many blocks the stream should last

3. **Terminate Stream**
   ```clarity
   (terminate-stream stream-id)
   ```
   End a stream early and return unused funds.

#### For Recipients

1. **Claim Payments**
   ```clarity
   (claim-stream-payment stream-id)
   ```
   Withdraw earned payments from an active stream.

#### For Everyone

1. **Check Stream Details**
   ```clarity
   (get-stream-details stream-id)
   ```

2. **Calculate Available Claim**
   ```clarity
   (calculate-available-claim stream-id)
   ```

## 🔧 Configuration

### Service Fee
- Default: 1.5% of claimed payments
- Maximum: 10% (owner adjustable)
- Applied only when recipients claim payments

### Minimum Stream Value
- Default: 500 micro-STX
- Prevents spam and ensures economically viable streams

## 🛡️ Security Features

- **Permission Controls**: Only authorized parties can claim or terminate streams
- **Balance Validation**: Ensures sufficient funds before stream creation
- **Overflow Protection**: Safe math operations prevent numeric overflows
- **State Validation**: Comprehensive checks on stream status and parameters

## 📈 Stream Lifecycle

1. **Creation**: Sender deposits funds and creates stream with specified parameters
2. **Active Streaming**: Value accumulates block-by-block for the recipient
3. **Claiming**: Recipient can claim earned amounts at any time
4. **Completion**: Stream automatically ends at specified block height
5. **Termination**: Either party can end stream early with fair settlement

## 🔍 Monitoring Streams

### Read-Only Functions

- `get-stream-details(stream-id)`: Complete stream information
- `get-user-balance(user)`: Check deposit balance
- `calculate-available-claim(stream-id)`: See claimable amount
- `get-service-fee-rate()`: Current service fee percentage
- `get-minimum-stream-value()`: Minimum stream deposit required

## 💡 Use Cases

- **Payroll**: Continuous salary payments for employees
- **Subscriptions**: Automated recurring service payments
- **Token Vesting**: Gradual token release schedules
- **Rent/Loans**: Regular payment obligations
- **Bounties**: Progressive payment for milestone-based work
- **Investment**: Dollar-cost averaging into positions

## 🤝 Contributing

StreamVault is open for community contributions! Areas of focus:

- Frontend integration examples
- Additional security audits  
- Gas optimization improvements
- Extended functionality features
