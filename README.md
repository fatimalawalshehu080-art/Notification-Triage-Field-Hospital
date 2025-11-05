# Notification Triage Field Hospital

A smart contract system designed to prioritize and manage notifications with the precision of battlefield medicine. This project implements intelligent alert grading and badge pressure management on the Stacks blockchain.

## Overview

The Notification Triage Field Hospital provides a decentralized solution for managing notification overload in modern applications. Like a field hospital that prioritizes patients by severity, this system grades alerts and manages notification badges to ensure critical information reaches users first.

## Architecture

The system consists of two primary smart contracts:

### 1. Ping Severity Oracle
Grades incoming alerts on a severity scale from 'meh' to 'CEO breathing down neck'. This contract:
- Receives and categorizes notification events
- Assigns severity levels based on configurable criteria
- Maintains a priority queue of notifications
- Provides query functions for alert status and history

### 2. Badge Count Bloodletting
Applies strategic "leeches" to reduce red dot pressure on notification badges. This contract:
- Manages badge count thresholds
- Implements smart clearing strategies
- Tracks user engagement with notifications
- Optimizes badge visibility to prevent notification fatigue

## Key Features

- **Decentralized Priority Management**: All notification priorities are stored on-chain and transparently verifiable
- **Severity Classification**: Multi-level alert classification system
- **Badge Optimization**: Intelligent badge count management to reduce cognitive load
- **Audit Trail**: Complete history of notification events and state changes
- **Extensible Design**: Easy to integrate with existing notification systems

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet test suite with Vitest

## Smart Contract Details

### Ping Severity Oracle
- Manages notification severity levels
- Provides priority scoring algorithms
- Maintains notification metadata
- Exposes read-only functions for querying alert status

### Badge Count Bloodletting
- Implements badge count limits
- Provides clearing mechanisms
- Tracks notification engagement
- Optimizes user attention allocation

## Use Cases

1. **Enterprise Applications**: Prioritize critical system alerts in production monitoring
2. **Communication Platforms**: Reduce notification fatigue in messaging apps
3. **Project Management**: Surface urgent tasks while managing noise
4. **DevOps Monitoring**: Triage alerts from multiple monitoring systems

## Getting Started

### Prerequisites
- Clarinet installed
- Stacks wallet for deployment
- Node.js for testing

### Installation

```bash
git clone <repository-url>
cd Notification-Triage-Field-Hospital
clarinet integrate
```

### Running Tests

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Contract Interaction

### Reading Severity Levels
Query the current severity of a notification by its ID through the ping-severity-oracle contract.

### Managing Badge Counts
Interact with badge-count-bloodletting to set thresholds and clear notifications.

## Development

### Adding New Severity Levels
Modify the severity classification logic in ping-severity-oracle to add custom levels.

### Customizing Badge Logic
Adjust badge clearing strategies in badge-count-bloodletting to match your application's needs.

## Security Considerations

- All contracts include principal-based authorization
- State changes are logged for audit purposes
- Critical operations require appropriate permissions
- Read-only functions provide safe data access

## Contributing

Contributions are welcome! Please ensure all tests pass before submitting pull requests.

## License

MIT License - see LICENSE file for details

## Roadmap

- [ ] Multi-chain deployment support
- [ ] Advanced ML-based severity prediction
- [ ] User preference learning
- [ ] Third-party integration APIs
- [ ] Dashboard for notification analytics

## Contact

For questions and support, please open an issue on GitHub.

---

Built with Clarity on Stacks blockchain
