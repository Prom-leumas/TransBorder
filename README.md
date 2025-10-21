# TransBorder

A decentralized cross-border B2B invoicing protocol built on the Stacks blockchain, providing comprehensive support for international trade operations including customs documentation verification and trade finance management.

## Overview

TransBorder enables businesses to manage international B2B invoices with built-in support for:
- Multi-party verification workflows (seller, buyer, customs authority, finance provider)
- Customs documentation and clearance tracking
- Trade finance integration for invoice financing
- Payment tracking and settlement
- Dispute resolution mechanisms

## Features

### Core Invoicing
- **Invoice Creation**: Sellers can create detailed invoices with amount, currency, due date, and description
- **Multi-Status Workflow**: Invoices progress through defined states from draft to completion
- **Payment Tracking**: Multiple payment records per invoice with transaction references
- **Invoice Management**: Submit, approve, complete, dispute, or cancel invoices

### Customs Documentation
- **Document Storage**: Store customs documents with HS codes, origin/destination countries, and customs values
- **Verification System**: Authorized customs authorities can verify and approve documentation
- **Duty Tracking**: Record duty amounts and customs clearance status
- **Document Hashing**: Secure document verification using cryptographic hashes

### Trade Finance
- **Financing Requests**: Sellers can request financing against approved invoices
- **Finance Provider Integration**: Designated finance providers can approve and disburse funds
- **Interest Rate Tracking**: Record financing terms and repayment schedules
- **Repayment Management**: Track financing repayment status

### Multi-Party Approvals
- **Buyer Approval**: Buyers must approve invoices before payment
- **Customs Verification**: Customs authorities verify international trade documentation
- **Finance Provider Review**: Finance providers assess financing requests
- **Approval Tracking**: Timestamp and notes for all approvals

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Invoice Status Lifecycle

```
0 - Draft          → Invoice created but not submitted
1 - Submitted      → Invoice submitted for processing
2 - Customs Verified → Customs documentation verified
3 - Approved       → Buyer and customs approved
4 - Financed       → Trade finance disbursed
5 - Paid           → Payment received
6 - Completed      → Invoice fully settled
7 - Disputed       → Dispute raised
8 - Cancelled      → Invoice cancelled
```

### Data Structures

#### Invoice
- Seller and buyer principals
- Amount and currency (3-character ASCII code)
- Status, creation date, and due date
- Description (up to 256 UTF-8 characters)
- Financing amount
- Customs clearance and payment completion flags

#### Customs Document
- HS code (10-character classification)
- Origin and destination countries (3-character codes)
- Customs value and duty amount
- Document hash (32-byte buffer)
- Verification details (verifier and timestamp)

#### Finance Record
- Finance provider principal
- Financed amount and interest rate
- Financing and repayment due timestamps
- Repayment status

#### Approval
- Approver principal
- Approval timestamp
- Notes (up to 256 UTF-8 characters)

#### Payment
- Payer principal
- Payment amount
- Payment timestamp
- Transaction reference (64-character ASCII)

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- Node.js and npm (for testing and deployment scripts)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd TransBorder
```

2. Navigate to the contract directory:
```bash
cd TransBorder_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating an Invoice

```clarity
(contract-call? .TransBorder create-invoice
  'ST1BUYER_ADDRESS
  u100000
  "USD"
  u1000
  u"Export of manufactured goods - Order #12345"
)
;; Returns: (ok u1) - invoice ID
```

### Adding Customs Documentation

```clarity
(contract-call? .TransBorder add-customs-document
  u1
  "8471300000"
  "USA"
  "GBR"
  u100000
  u5000
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
)
;; Returns: (ok true)
```

### Customs Authority Verification

```clarity
(contract-call? .TransBorder verify-customs
  u1
  u"Customs documentation verified and approved"
)
;; Returns: (ok true)
```

### Buyer Approval

```clarity
(contract-call? .TransBorder approve-invoice
  u1
  u"Invoice approved for payment"
)
;; Returns: (ok true)
```

### Requesting Trade Finance

```clarity
(contract-call? .TransBorder request-finance
  u1
  u80000
  u500
)
;; Returns: (ok true)
```

### Recording Payment

```clarity
(contract-call? .TransBorder record-payment
  u1
  u100000
  "TXN-REF-2024-001"
)
;; Returns: (ok u1) - payment ID
```

### Completing Invoice

```clarity
(contract-call? .TransBorder complete-invoice u1)
;; Returns: (ok true)
```

### Querying Invoice Status

```clarity
(contract-call? .TransBorder get-invoice u1)
;; Returns invoice details including status and payment information
```

## Contract Functions Documentation

### Public Functions

#### Invoice Management

**create-invoice**
```clarity
(create-invoice (buyer principal) (amount uint) (currency (string-ascii 3))
                (due-date uint) (description (string-utf8 256)))
```
Creates a new invoice in draft status. Returns the invoice ID.
- Seller: Transaction sender
- Amount must be greater than 0
- Due date must be in the future

**submit-invoice**
```clarity
(submit-invoice (invoice-id uint))
```
Submits a draft invoice for processing. Only callable by the seller.

**approve-invoice**
```clarity
(approve-invoice (invoice-id uint) (notes (string-utf8 256)))
```
Buyer approves the invoice. Requires customs verification to be completed.

**complete-invoice**
```clarity
(complete-invoice (invoice-id uint))
```
Marks a paid invoice as completed. Callable by seller or buyer.

**dispute-invoice**
```clarity
(dispute-invoice (invoice-id uint) (reason (string-utf8 256)))
```
Raises a dispute on an invoice. Callable by seller or buyer.

**cancel-invoice**
```clarity
(cancel-invoice (invoice-id uint))
```
Cancels an invoice. Only callable by seller before approval.

#### Customs Documentation

**add-customs-document**
```clarity
(add-customs-document (invoice-id uint) (hs-code (string-ascii 10))
                       (origin-country (string-ascii 3))
                       (destination-country (string-ascii 3))
                       (customs-value uint) (duty-amount uint)
                       (document-hash (buff 32)))
```
Attaches customs documentation to an invoice. Only callable by seller.

**verify-customs**
```clarity
(verify-customs (invoice-id uint) (notes (string-utf8 256)))
```
Verifies customs documentation. Only callable by designated customs authority.

#### Trade Finance

**request-finance**
```clarity
(request-finance (invoice-id uint) (financing-amount uint) (interest-rate uint))
```
Requests trade financing. Only callable by seller after invoice approval.
- Financing amount cannot exceed invoice amount
- Requires customs clearance

**approve-financing**
```clarity
(approve-financing (invoice-id uint) (repayment-due uint))
```
Approves and records financing. Only callable by designated finance provider.

#### Payment

**record-payment**
```clarity
(record-payment (invoice-id uint) (amount uint) (transaction-reference (string-ascii 64)))
```
Records a payment against an invoice. Only callable by buyer.
- Returns payment ID
- Supports multiple payments per invoice

#### Administrative

**set-customs-authority**
```clarity
(set-customs-authority (new-authority principal))
```
Designates the customs authority. Only callable by contract owner.

**set-finance-provider**
```clarity
(set-finance-provider (new-provider principal))
```
Designates the finance provider. Only callable by contract owner.

### Read-Only Functions

**get-invoice**
```clarity
(get-invoice (invoice-id uint))
```
Retrieves complete invoice details.

**get-customs-document**
```clarity
(get-customs-document (invoice-id uint))
```
Retrieves customs documentation for an invoice.

**get-finance-record**
```clarity
(get-finance-record (invoice-id uint))
```
Retrieves financing information for an invoice.

**get-approval**
```clarity
(get-approval (invoice-id uint) (approver principal))
```
Retrieves approval status and notes from a specific approver.

**get-payment**
```clarity
(get-payment (invoice-id uint) (payment-id uint))
```
Retrieves details of a specific payment.

**get-payment-count**
```clarity
(get-payment-count (invoice-id uint))
```
Returns the total number of payments for an invoice.

**get-invoice-nonce**
```clarity
(get-invoice-nonce)
```
Returns the current invoice counter (total invoices created).

**get-customs-authority**
```clarity
(get-customs-authority)
```
Returns the designated customs authority principal.

**get-finance-provider**
```clarity
(get-finance-provider)
```
Returns the designated finance provider principal.

**is-customs-cleared**
```clarity
(is-customs-cleared (invoice-id uint))
```
Checks if an invoice has customs clearance.

**is-paid**
```clarity
(is-paid (invoice-id uint))
```
Checks if an invoice payment is completed.

## Deployment Guide

### Using Clarinet

#### 1. Configure Network Settings

Edit the appropriate configuration file in the `settings/` directory:
- `Devnet.toml` - Local development
- `Testnet.toml` - Stacks testnet
- `Mainnet.toml` - Stacks mainnet

#### 2. Deploy to Devnet (Local Testing)

```bash
clarinet integrate
```

This starts a local Stacks node and deploys the contract.

#### 3. Deploy to Testnet

```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

#### 4. Deploy to Mainnet

```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Configuration

After deployment, the contract owner should:

1. Set the customs authority:
```clarity
(contract-call? .TransBorder set-customs-authority 'ST1CUSTOMS_ADDRESS)
```

2. Set the finance provider:
```clarity
(contract-call? .TransBorder set-finance-provider 'ST1FINANCE_ADDRESS)
```

### Verification

Verify the deployment by checking the contract source on a Stacks explorer:
- Testnet: https://explorer.hiro.so/?chain=testnet
- Mainnet: https://explorer.hiro.so/

## Security Notes

### Access Control

The contract implements role-based access control:
- **Contract Owner**: Can set customs authority and finance provider
- **Sellers**: Can create invoices, add customs documents, request financing
- **Buyers**: Can approve invoices and record payments
- **Customs Authority**: Can verify customs documentation
- **Finance Provider**: Can approve financing requests

### Best Practices

1. **Principal Verification**: All critical functions verify the caller's principal before execution
2. **Status Validation**: Invoice status transitions are strictly enforced
3. **Amount Validation**: All financial amounts are validated to be greater than zero
4. **Document Hashing**: Use cryptographic hashes (SHA-256) for document verification
5. **Authorization Checks**: Multi-party approval system prevents unauthorized actions

### Known Limitations

1. **No Token Integration**: The contract does not handle actual token transfers. Payment recording is for tracking purposes only. Integration with STX or SIP-010 tokens should be implemented separately.

2. **Single Customs Authority**: Only one customs authority can be designated at a time. For multi-jurisdiction support, consider deploying separate instances or extending the contract.

3. **No Escrow**: The contract does not provide built-in escrow functionality. Consider implementing additional smart contracts for fund custody.

4. **Immutable Records**: Once created, invoice details cannot be modified. Cancellation is the only option for incorrect invoices.

5. **No Automated Finance Disbursement**: Finance approval is recorded but does not trigger automatic token transfers.

### Audit Recommendations

Before production deployment:
- Conduct a professional security audit
- Perform comprehensive integration testing
- Test all role-based access controls
- Validate state transition logic
- Test dispute resolution workflows
- Verify customs document verification process

### Error Codes

```
u100 - err-owner-only: Action restricted to contract owner
u101 - err-not-found: Invoice or record not found
u102 - err-unauthorized: Caller not authorized for this action
u103 - err-already-exists: Record already exists
u104 - err-invalid-status: Invalid status for this operation
u105 - err-invalid-amount: Amount validation failed
u106 - err-already-approved: Already approved by this party
u107 - err-not-approved: Required approval missing
u108 - err-already-paid: Invoice already marked as paid
u109 - err-insufficient-approvals: Not enough approvals to proceed
u110 - err-invalid-party: Invalid party for this operation
```

## Contributing

Contributions are welcome. Please ensure:
- All code follows Clarity best practices
- Functions include proper error handling
- Changes maintain backward compatibility
- Security implications are documented

## License

Please refer to the LICENSE file in the repository.

## Support

For issues, questions, or contributions, please open an issue in the repository.

---

**Version**: 1.0.0
**Last Updated**: 2024
**Contract Name**: TransBorder
**Blockchain**: Stacks
