# Blockchain-Based University Staff Verification System

## Overview

A decentralized verification system for academic and administrative staff credentials using blockchain technology. This system ensures immutable, transparent, and secure verification of university staff employment records and professional qualifications.

## System Architecture

The system consists of two main smart contracts:

### 1. Staff Registry Contract
- **Purpose**: Register and verify staff employment records
- **Features**:
  - Staff member registration with employment details
  - Position verification and role management
  - Employment status tracking
  - Department and institution association

### 2. Credential Verification Contract
- **Purpose**: Validate academic and professional qualifications
- **Features**:
  - Academic degree verification
  - Professional certification management
  - Credential issuer validation
  - Expiration date tracking

## Key Benefits

- **Immutable Records**: All staff credentials are stored on blockchain, preventing tampering
- **Instant Verification**: Real-time verification of staff credentials across institutions
- **Decentralized Trust**: No single point of failure or authority
- **Cost Effective**: Reduced administrative overhead for verification processes
- **Privacy Focused**: Only necessary information is stored on-chain

## Technical Specifications

- **Blockchain**: Stacks Blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest

## Contract Functions

### Staff Registry
- `register-staff`: Register new staff member
- `update-employment-status`: Update staff employment status
- `verify-employment`: Verify current employment
- `get-staff-info`: Retrieve staff information

### Credential Verification
- `add-credential`: Add new credential
- `verify-credential`: Verify credential authenticity
- `update-credential-status`: Update credential validity
- `get-credential-details`: Retrieve credential information

## Security Features

- Multi-signature validation for critical operations
- Role-based access control
- Input validation and sanitization
- Error handling and recovery mechanisms

## Installation

1. Clone the repository
2. Install Clarinet: `npm install -g @hirosystems/clarinet-cli`
3. Navigate to project directory: `cd blockchain-based-university-staff-verification`
4. Run tests: `clarinet test`
5. Check contracts: `clarinet check`

## Usage

Deploy the contracts to your chosen Stacks network and interact with them through web applications or direct contract calls.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests and ensure they pass
5. Submit a pull request

## License

MIT License

## Support

For questions or support, please open an issue in the GitHub repository.