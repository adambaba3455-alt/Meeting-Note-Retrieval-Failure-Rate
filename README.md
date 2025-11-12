# Meeting Note Retrieval Failure Rate

A Clarity smart contract system that quantifies and tracks the entropy of meeting notes across various storage mediums and measures action item recall effectiveness.

## Overview

This project provides a decentralized solution for measuring how often meeting notes become irretrievable and tracking the distribution patterns of notes across devices and physical media. It helps teams and individuals understand their note-taking effectiveness through quantifiable metrics.

## Core Concepts

### Meeting Note Retrieval Failure Rate
The primary metric that measures how often you can't find information you definitely wrote down. This system tracks:
- Failed retrieval attempts
- Successful retrievals
- Time-to-retrieval metrics
- Storage medium reliability

### Notebook Scattering Entropy
Models the distribution of notes across various storage locations including:
- Digital devices (laptops, tablets, phones)
- Cloud services
- Physical notebooks
- Collaboration platforms

Higher entropy indicates more scattered note storage, potentially leading to higher retrieval failure rates.

### Action Item Amnesia Coefficient
Quantifies the phenomenon of forgetting assigned tasks with metrics for:
- Action items created vs. completed
- Time between assignment and recall
- Context loss measurements
- Follow-up effectiveness

## Smart Contracts

### notebook-scattering-entropy
Manages the tracking and calculation of note distribution across storage mediums.

**Key Features:**
- Register storage locations
- Track note creation events
- Calculate entropy scores
- Generate distribution reports

### action-item-amnesia-coefficient
Tracks action items and measures recall effectiveness.

**Key Features:**
- Create and assign action items
- Track completion status
- Measure time-to-recall
- Calculate amnesia coefficients

## Technical Specifications

- **Language:** Clarity
- **Platform:** Stacks Blockchain
- **Development Tool:** Clarinet
- **Testing Framework:** Vitest

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Git

### Setup
```bash
# Clone the repository
git clone <repository-url>
cd Meeting-Note-Retrieval-Failure-Rate

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Usage

### Registering Storage Locations
Track where your notes are stored to calculate scattering entropy:
```clarity
(contract-call? .notebook-scattering-entropy register-storage-location "laptop" "digital")
```

### Creating Action Items
Log action items from meetings:
```clarity
(contract-call? .action-item-amnesia-coefficient create-action-item "Review Q4 budget" u7)
```

### Checking Metrics
Query your retrieval failure rate and entropy scores:
```clarity
(contract-call? .notebook-scattering-entropy get-entropy-score tx-sender)
```

## Contract Architecture

The system uses two independent contracts that operate without cross-contract calls:

1. **notebook-scattering-entropy.clar** - Handles note distribution tracking
2. **action-item-amnesia-coefficient.clar** - Manages action item lifecycle

Each contract maintains its own data structures and provides read-only functions for querying metrics.

## Data Structures

### Storage Location
- Location ID
- Location name
- Storage type (digital/physical)
- Note count
- Last accessed timestamp

### Action Item
- Item ID
- Description
- Priority level
- Creation timestamp
- Completion status
- Assigned user

## Development

### Running Tests
```bash
clarinet test
```

### Checking Contract Syntax
```bash
clarinet check
```

### Local Development Network
```bash
clarinet integrate
```

## Metrics & Analytics

The system provides various analytical functions:

- **Retrieval Success Rate**: Percentage of notes successfully found
- **Entropy Score**: Distribution coefficient across storage locations
- **Amnesia Index**: Rate of forgotten action items
- **Time-to-Retrieval**: Average time to locate specific notes
- **Completion Rate**: Percentage of action items completed on time

## Security Considerations

- All user data is isolated by principal
- No cross-contract vulnerabilities
- Input validation on all public functions
- Protected against integer overflow/underflow
- Rate limiting on write operations

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Support

For issues, questions, or contributions, please open an issue on GitHub.

## Roadmap

- [ ] Multi-user collaboration features
- [ ] Integration with popular note-taking apps
- [ ] Advanced analytics dashboard
- [ ] Machine learning predictions for retrieval failure
- [ ] Mobile application interface

## Acknowledgments

Built with Clarity on the Stacks blockchain for transparent and immutable note-taking metrics.
