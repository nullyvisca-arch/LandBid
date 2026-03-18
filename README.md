
LandBid is a transparent, blockchain-based digital land auction system designed for government land allocation. Built on the Stacks blockchain using Clarity smart contracts, it ensures transparency, fairness, and immutability in the land bidding process.

## Features

### Core Functionality
- **Land Registration**: Government authorities can register land parcels for auction
- **Transparent Bidding**: Public bidding process with real-time bid tracking
- **Automated Winner Selection**: Highest bidder automatically wins when auction ends
- **Secure Fund Management**: Bidder deposits are held securely in the contract
- **Refund System**: Automatic refund for unsuccessful bidders
- **Land Transfer**: Seamless ownership transfer to winning bidders

### Key Benefits
- **Transparency**: All bids and transactions are publicly verifiable on-chain
- **Fair Process**: No favoritism or corruption - highest bid wins
- **Efficiency**: Automated processes reduce administrative overhead
- **Security**: Blockchain security ensures tamper-proof records
- **Accessibility**: Anyone can participate in auctions from anywhere

## Smart Contract Architecture

### Data Structures
- **Land Registry**: Stores land parcel information, location, and auction status
- **Bid Tracking**: Records all bids with timestamps and bidder information
- **Auction Management**: Tracks auction periods, winners, and completion status
- **Owner Registry**: Maintains current ownership records

### Key Functions
- `register-land`: Government function to add new land parcels
- `place-bid`: Allow users to bid on active auctions
- `end-auction`: Finalize auction and determine winner
- `claim-land`: Transfer ownership to auction winner
- `refund-unsuccessful-bids`: Return funds to non-winning bidders

## Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) - Stacks development environment
- [Node.js](https://nodejs.org/) - For running tests
- [Git](https://git-scm.com/) - Version control

### Installation

1. Clone the repository:
```bash
git clone https://github.com/yourusername/LandBid.git
cd LandBid
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

### Development

To create additional contracts:
```bash
clarinet contract new contract-name
```

To deploy to testnet:
```bash
clarinet deployments apply --testnet
```

## Contract Usage

### For Government Authorities

1. **Register New Land Parcel**:
```clarity
(contract-call? .land-auction register-land 
  u1001 "Downtown Plot A" "123 Main St" u1000000 u144)
```

2. **Start Auction**:
```clarity
(contract-call? .land-auction start-auction u1001)
```

### For Bidders

1. **Place Bid**:
```clarity
(contract-call? .land-auction place-bid u1001 u1200000)
```

2. **Check Auction Status**:
```clarity
(contract-call? .land-auction get-auction-info u1001)
```

3. **Claim Won Land**:
```clarity
(contract-call? .land-auction claim-land u1001)
```

## Testing

The project includes comprehensive tests covering:
- Land registration and validation
- Bidding process and constraints
- Auction lifecycle management
- Fund management and refunds
- Edge cases and error conditions

Run tests with:
```bash
clarinet test
```

## Security Considerations

- **Access Control**: Only authorized government accounts can register land
- **Bid Validation**: Ensures bids meet minimum requirements and auction is active
- **Fund Safety**: Bidder funds are held securely until auction completion
- **Immutable Records**: All transactions are permanently recorded on blockchain
- **Anti-Fraud**: Smart contract logic prevents manipulation

## Project Structure

```
LandBid/
├── contracts/
│   └── land-auction.clar       # Main auction contract
├── tests/
│   └── land-auction_test.ts    # Contract tests
├── settings/
│   ├── Devnet.toml            # Development network config
│   ├── Testnet.toml           # Testnet config
│   └── Mainnet.toml           # Mainnet config
├── docs/                      # Documentation
├── Clarinet.toml             # Project configuration
├── package.json              # Node.js dependencies
└── README.md                 # This file
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

For questions or support, please open an issue in the GitHub repository or contact the development team.

---

**Built with ❤️ for transparent governance and fair land allocation**