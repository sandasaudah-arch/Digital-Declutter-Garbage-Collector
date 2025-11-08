# Digital Declutter Garbage Collector

**Stops your desktop from becoming an archeological dig site.**

## Overview

Digital Declutter Garbage Collector is a smart contract system built on the Stacks blockchain that helps users organize, track, and manage digital file clutter. This decentralized solution provides transparent file management tracking with three specialized contracts for different aspects of digital organization.

## Architecture

The system consists of three independent smart contracts, each handling specific types of digital clutter:

### 1. Screenshot Snowdrift Melter
Aggregates and archives everything named 'Screenshot (123)' - managing the endless accumulation of screenshot files that pile up on your desktop.

**Key Features:**
- Track screenshot files by name pattern
- Archive screenshots with metadata
- Query screenshot inventory
- Bulk management capabilities

### 2. Duplicate File Hash Herder
Finds clones with different names and identical chaos - identifies duplicate files based on content hashing to eliminate redundant storage.

**Key Features:**
- Register files with content hashes
- Detect duplicate content
- Track file relationships
- Resolve duplicate conflicts

### 3. Temp-to-Tidy Transmogrifier
Promotes 'final_final_v7' into something you can admit to - manages temporary file naming conventions and promotes them to proper organized names.

**Key Features:**
- Track temporary file patterns
- Promote temp files to organized names
- Version management
- Naming convention enforcement

## Technology Stack

- **Blockchain:** Stacks
- **Smart Contract Language:** Clarity
- **Development Framework:** Clarinet
- **Testing:** Vitest + Clarinet SDK

## Project Structure

```
Digital-Declutter-Garbage-Collector/
├── contracts/
│   ├── screenshot-snowdrift-melter.clar
│   ├── duplicate-file-hash-herder.clar
│   └── temp-to-tidy-transmogrifier.clar
├── tests/
│   ├── screenshot-snowdrift-melter.test.ts
│   ├── duplicate-file-hash-herder.test.ts
│   └── temp-to-tidy-transmogrifier.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) installed
- Node.js v16 or higher
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/sandasaudah-arch/Digital-Declutter-Garbage-Collector.git

# Navigate to project directory
cd Digital-Declutter-Garbage-Collector

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Start Clarinet console
clarinet console
```

## Contract Interactions

### Screenshot Snowdrift Melter

```clarity
;; Register a screenshot
(contract-call? .screenshot-snowdrift-melter register-screenshot "Screenshot (123).png" u1024)

;; Get screenshot count
(contract-call? .screenshot-snowdrift-melter get-screenshot-count)
```

### Duplicate File Hash Herder

```clarity
;; Register a file
(contract-call? .duplicate-file-hash-herder register-file "document.pdf" 0x1234...)

;; Check for duplicates
(contract-call? .duplicate-file-hash-herder find-duplicates 0x1234...)
```

### Temp-to-Tidy Transmogrifier

```clarity
;; Register temp file
(contract-call? .temp-to-tidy-transmogrifier register-temp-file "final_final_v7.doc")

;; Promote to tidy name
(contract-call? .temp-to-tidy-transmogrifier promote-file u1 "project-proposal.doc")
```

## Testing

Run the comprehensive test suite:

```bash
npm test
```

## Deployment

### Devnet (Local)
```bash
clarinet integrate
```

### Testnet
```bash
clarinet deploy --testnet
```

### Mainnet
```bash
clarinet deploy --mainnet
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Security Considerations

- All contracts are permissionless and trustless
- No admin functions or centralized control
- Data is stored on-chain with full transparency
- Users maintain full control over their file metadata

## License

MIT License - see LICENSE file for details

## Support

For issues, questions, or contributions, please open an issue on GitHub.

## Acknowledgments

Built with Clarity and Clarinet on the Stacks blockchain.
