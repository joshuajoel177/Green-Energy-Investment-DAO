# 🌱 Green Energy Investment DAO

A decentralized autonomous organization that funds renewable energy projects and distributes returns based on real-world performance.

## ✨ Features

- 🏛️ **DAO Membership**: Stake STX to become a member
- 📝 **Project Proposals**: Submit solar/wind energy projects for funding
- 🗳️ **Voting System**: Members vote on project funding based on their stake
- 💰 **Treasury Management**: Automatic fund allocation to approved projects
- 📊 **Performance Tracking**: Real-world returns distribution to members
- 🔄 **Profit Sharing**: Proportional returns based on member stakes

## 🚀 Usage

### Join the DAO
```clarity
(contract-call? .green-energy-investment-dao join-dao u1000000)
```

### Propose a Project
```clarity
(contract-call? .green-energy-investment-dao propose-project 
  "Solar Farm Alpha" 
  "100MW solar installation in renewable energy zone" 
  u50000000 
  u60000000)
```

### Vote on Projects
```clarity
(contract-call? .green-energy-investment-dao vote-on-project u1 true)
```

### Fund Approved Projects
```clarity
(contract-call? .green-energy-investment-dao fund-approved-project u1)
```

### Report Returns (Contract Owner Only)
```clarity
(contract-call? .green-energy-investment-dao report-returns u1 u55000000)
```

### Withdraw Your Returns
```clarity
(contract-call? .green-energy-investment-dao withdraw-returns)
```

## 📋 Read-Only Functions

### Get Project Details
```clarity
(contract-call? .green-energy-investment-dao get-project u1)
```

### Check Member Stake
```clarity
(contract-call? .green-energy-investment-dao get-member-stake 'SP1...)
```

### View Treasury Balance
```clarity
(contract-call? .green-energy-investment-dao get-treasury-balance)
```

### Get DAO Statistics
```clarity
(contract-call? .green-energy-investment-dao get-total-members)
(contract-call? .green-energy-investment-dao get-total-projects)
```

## 🏗️ Project Lifecycle

1. **Proposal** 📝: Members submit renewable energy projects
2. **Voting** 🗳️: 1008-block voting period (≈1 week)
3. **Funding** 💰: Approved projects receive treasury funds
4. **Execution** ⚡: Real-world project implementation
5. **Returns** 📈: Performance-based profit distribution

## 📊 Voting Mechanism

- Voting power proportional to stake amount
- Projects need more votes FOR than AGAINST
- Voting period: 1008 blocks (approximately 1 week)
- One vote per member per project

## 💡 Key Concepts

- **Stake**: STX tokens locked in the DAO for voting rights
- **Treasury**: Collective fund for project financing
- **Returns**: Actual profits from energy projects
- **Proportional Distribution**: Returns shared based on stake percentage

## 🔧 Development

Built with Clarinet for Stacks blockchain. Deploy using:

```bash
clarinet deploy
```

## 🛡️ Security

- Only contract owner can report returns
- Members can only vote once per project
- Funds locked until project completion
- Automatic return distribution mechanism

---

*Powering the future of renewable energy through decentralized investment* 🌍⚡
