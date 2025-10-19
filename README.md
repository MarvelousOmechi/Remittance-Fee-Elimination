🌍 Blockchain-powered remittances with minimal fees and instant settlement

## 🎯 Problem

Migrant remittances currently lose **5-10%** in transfer fees, impacting millions of families worldwide who depend on these funds.

## ✨ Solution

A blockchain-based remittance system that eliminates excessive fees through:
- 🔗 Direct wallet-to-wallet transfers
- 💰 Minimal transaction fees (0.25% base rate)
- ⚡ Instant settlement
- 🏦 Stablecoin integration
- 🛡️ Secure and transparent transactions

## 🚀 Features

- 👤 **User Registration**: Register with country code
- 💳 **Deposit/Withdraw**: Manage your STX balance
- 💸 **Send Remittances**: Low-fee cross-border transfers
- 🌎 **Country-Specific Rates**: Dynamic fee rates by region
- 📊 **Transfer Tracking**: Complete transaction history
- 🔒 **Daily Limits**: Security through spending limits
- 👨‍💼 **Admin Controls**: Contract management and verification

## 📋 Usage

### 1. Register as User
```clarity
(contract-call? .remittance-fee-elimination register-user "USA")
```

### 2. Deposit STX
```clarity
(contract-call? .remittance-fee-elimination deposit u10000000)
```

### 3. Send Remittance
```clarity
(contract-call? .remittance-fee-elimination send-remittance 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u5000000 "PHI")
```

### 4. Check Balance
```clarity
(contract-call? .remittance-fee-elimination get-user-profile tx-sender)
```

### 5. Withdraw Funds
```clarity
(contract-call? .remittance-fee-elimination withdraw u2000000)
```

## 🔧 Admin Functions

### Set Country Rates
```clarity
(contract-call? .remittance-fee-elimination set-country-rate "USA" u80 true)
```

### Update Fee Rate
```clarity
(contract-call? .remittance-fee-elimination update-fee-rate u30)
```

### Verify User
```clarity
(contract-call? .remittance-fee-elimination verify-user 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 📊 Read-Only Functions

- `get-user-profile`: Get user account details
- `get-transfer`: Retrieve transfer by ID
- `get-country-rate`: Check country-specific rates
- `get-fee-estimate`: Calculate fees before sending
- `get-contract-stats`: View global contract statistics
- `get-daily-limit`: Check user's daily usage
- `get-user-daily-remaining`: See remaining daily limits

## 💡 Key Benefits

- 🔻 **Reduced Fees**: Up to 95% reduction in transfer costs
- 🌐 **Global Reach**: Support for multiple countries
- 🔒 **Security**: Built-in daily limits and verification
- 📈 **Transparency**: All transfers recorded on blockchain
- ⚡ **Speed**: Instant settlement vs traditional 3-7 days

## 🛠️ Development

### Prerequisites
- Clarinet CLI installed
- Stacks development environment

### Testing
```bash
clarinet check
npm test
```

### Deployment
```bash
clarinet deployments generate --devnet
clarinet deployments apply --devnet
```

## 📝 Contract Details

- **Base Fee Rate**: 0.25% (25 basis points)
- **Min Transfer**: 0.01 STX
- **Max Transfer**: 1,000 STX
- **Daily Limit**: 500 STX per user
- **Max Daily Transfers**: 50 per user

## 🔗 Network Support

Currently supports Stacks blockchain with plans to expand to additional networks.

---
*Built with ❤️ for global financial inclusion*

## 🏆 Loyalty Points System

- 🎯 **Earn Points**: Accumulate 1 point per 1000 STX transferred
- 💰 **Redeem Discounts**: Use points to reduce transfer fees (1 STX per 100 points)
- 📊 **Check Balance**: View points in user profile via `get-user-profile`

### Redeem Points in Transfer
```clarity
(contract-call? .remittance-fee-elimination send-remittance 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u5000000 "PHI" u200)
```
*Last parameter is points to redeem (200 points = 2 STX discount)*

## 👥 Referral Program

- 🤝 **Invite Friends**: Set a referrer during registration to earn bonus points
- 🎁 **Referral Rewards**: Referrers receive 10 bonus points for each transfer made by their referred users
- 🔗 **Chain Referrals**: Build a network of users and accumulate rewards passively
- 📈 **Boost Engagement**: Encourages user growth and increases platform adoption

### Register with Referrer
```clarity
(contract-call? .remittance-fee-elimination register-user "USA" (some 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7))
```
*Optional referrer parameter - use `none` if no referrer*

### Check Referrer in Profile
```clarity
(contract-call? .remittance-fee-elimination get-user-profile tx-sender)
```
*Includes referrer field in user profile data*

---
