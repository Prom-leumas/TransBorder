;; title: TransBorder
;; version: 1.0.0
;; summary: Cross-border B2B invoicing protocol with customs documentation and trade finance support
;; description: A decentralized platform for managing international B2B invoices, customs documentation,
;;              and trade finance with multi-party verification and payment tracking

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-already-approved (err u106))
(define-constant err-not-approved (err u107))
(define-constant err-already-paid (err u108))
(define-constant err-insufficient-approvals (err u109))
(define-constant err-invalid-party (err u110))

;; Invoice status codes
(define-constant status-draft u0)
(define-constant status-submitted u1)
(define-constant status-customs-verified u2)
(define-constant status-approved u3)
(define-constant status-financed u4)
(define-constant status-paid u5)
(define-constant status-completed u6)
(define-constant status-disputed u7)
(define-constant status-cancelled u8)

;; data vars
;;
(define-data-var invoice-nonce uint u0)
(define-data-var customs-authority principal contract-owner)
(define-data-var finance-provider principal contract-owner)

;; data maps
;;

;; Main invoice data structure
(define-map invoices
  { invoice-id: uint }
  {
    seller: principal,
    buyer: principal,
    amount: uint,
    currency: (string-ascii 3),
    status: uint,
    created-at: uint,
    due-date: uint,
    description: (string-utf8 256),
    financing-amount: uint,
    customs-cleared: bool,
    payment-completed: bool
  }
)

;; Customs documentation
(define-map customs-documents
  { invoice-id: uint }
  {
    hs-code: (string-ascii 10),
    origin-country: (string-ascii 3),
    destination-country: (string-ascii 3),
    customs-value: uint,
    duty-amount: uint,
    document-hash: (buff 32),
    verified-by: (optional principal),
    verified-at: (optional uint)
  }
)

;; Trade finance records
(define-map finance-records
  { invoice-id: uint }
  {
    provider: principal,
    financed-amount: uint,
    interest-rate: uint,
    financed-at: uint,
    repayment-due: uint,
    repaid: bool
  }
)

;; Multi-party approvals (buyer, customs, finance provider)
(define-map approvals
  { invoice-id: uint, approver: principal }
  {
    approved: bool,
    approved-at: uint,
    notes: (string-utf8 256)
  }
)

;; Payment tracking
(define-map payments
  { invoice-id: uint, payment-id: uint }
  {
    payer: principal,
    amount: uint,
    paid-at: uint,
    transaction-reference: (string-ascii 64)
  }
)

(define-map payment-count
  { invoice-id: uint }
  { count: uint }
)

;; public functions
;;

;; Create a new invoice
(define-public (create-invoice
  (buyer principal)
  (amount uint)
  (currency (string-ascii 3))
  (due-date uint)
  (description (string-utf8 256)))
  (let
    (
      (invoice-id (+ (var-get invoice-nonce) u1))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (> due-date stacks-block-height) err-invalid-status)

    (map-set invoices
      { invoice-id: invoice-id }
      {
        seller: tx-sender,
        buyer: buyer,
        amount: amount,
        currency: currency,
        status: status-draft,
        created-at: stacks-block-height,
        due-date: due-date,
        description: description,
        financing-amount: u0,
        customs-cleared: false,
        payment-completed: false
      }
    )

    (map-set payment-count
      { invoice-id: invoice-id }
      { count: u0 }
    )

    (var-set invoice-nonce invoice-id)
    (ok invoice-id)
  )
)

;; Submit invoice (seller action)
(define-public (submit-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq (get seller invoice) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-draft) err-invalid-status)

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-submitted })
    )
    (ok true)
  )
)

;; Add customs documentation
(define-public (add-customs-document
  (invoice-id uint)
  (hs-code (string-ascii 10))
  (origin-country (string-ascii 3))
  (destination-country (string-ascii 3))
  (customs-value uint)
  (duty-amount uint)
  (document-hash (buff 32)))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq (get seller invoice) tx-sender) err-unauthorized)

    (map-set customs-documents
      { invoice-id: invoice-id }
      {
        hs-code: hs-code,
        origin-country: origin-country,
        destination-country: destination-country,
        customs-value: customs-value,
        duty-amount: duty-amount,
        document-hash: document-hash,
        verified-by: none,
        verified-at: none
      }
    )
    (ok true)
  )
)

;; Verify customs documentation (customs authority only)
(define-public (verify-customs (invoice-id uint) (notes (string-utf8 256)))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (customs-doc (unwrap! (map-get? customs-documents { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get customs-authority)) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-submitted) err-invalid-status)

    ;; Update customs document
    (map-set customs-documents
      { invoice-id: invoice-id }
      (merge customs-doc {
        verified-by: (some tx-sender),
        verified-at: (some stacks-block-height)
      })
    )

    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: status-customs-verified,
        customs-cleared: true
      })
    )

    ;; Record approval
    (map-set approvals
      { invoice-id: invoice-id, approver: tx-sender }
      {
        approved: true,
        approved-at: stacks-block-height,
        notes: notes
      }
    )

    (ok true)
  )
)

;; Buyer approval
(define-public (approve-invoice (invoice-id uint) (notes (string-utf8 256)))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq (get buyer invoice) tx-sender) err-unauthorized)
    (asserts! (>= (get status invoice) status-customs-verified) err-invalid-status)

    (map-set approvals
      { invoice-id: invoice-id, approver: tx-sender }
      {
        approved: true,
        approved-at: stacks-block-height,
        notes: notes
      }
    )

    ;; Update invoice status to approved
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-approved })
    )

    (ok true)
  )
)

;; Request trade finance
(define-public (request-finance
  (invoice-id uint)
  (financing-amount uint)
  (interest-rate uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq (get seller invoice) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-approved) err-invalid-status)
    (asserts! (<= financing-amount (get amount invoice)) err-invalid-amount)
    (asserts! (get customs-cleared invoice) err-not-approved)

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { financing-amount: financing-amount })
    )

    (ok true)
  )
)

;; Approve and disburse financing (finance provider only)
(define-public (approve-financing
  (invoice-id uint)
  (repayment-due uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get finance-provider)) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-approved) err-invalid-status)
    (asserts! (> (get financing-amount invoice) u0) err-invalid-amount)

    (map-set finance-records
      { invoice-id: invoice-id }
      {
        provider: tx-sender,
        financed-amount: (get financing-amount invoice),
        interest-rate: u0,
        financed-at: stacks-block-height,
        repayment-due: repayment-due,
        repaid: false
      }
    )

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-financed })
    )

    (ok true)
  )
)

;; Record payment
(define-public (record-payment
  (invoice-id uint)
  (amount uint)
  (transaction-reference (string-ascii 64)))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (pay-count (unwrap! (map-get? payment-count { invoice-id: invoice-id }) err-not-found))
      (payment-id (+ (get count pay-count) u1))
    )
    (asserts! (is-eq (get buyer invoice) tx-sender) err-unauthorized)
    (asserts! (>= (get status invoice) status-approved) err-invalid-status)
    (asserts! (> amount u0) err-invalid-amount)

    (map-set payments
      { invoice-id: invoice-id, payment-id: payment-id }
      {
        payer: tx-sender,
        amount: amount,
        paid-at: stacks-block-height,
        transaction-reference: transaction-reference
      }
    )

    (map-set payment-count
      { invoice-id: invoice-id }
      { count: payment-id }
    )

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-paid })
    )

    (ok payment-id)
  )
)

;; Complete invoice
(define-public (complete-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (or
      (is-eq (get seller invoice) tx-sender)
      (is-eq (get buyer invoice) tx-sender)
    ) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-paid) err-invalid-status)

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: status-completed,
        payment-completed: true
      })
    )
    (ok true)
  )
)

;; Dispute invoice
(define-public (dispute-invoice (invoice-id uint) (reason (string-utf8 256)))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (or
      (is-eq (get seller invoice) tx-sender)
      (is-eq (get buyer invoice) tx-sender)
    ) err-unauthorized)
    (asserts! (< (get status invoice) status-completed) err-invalid-status)

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-disputed })
    )
    (ok true)
  )
)

;; Cancel invoice
(define-public (cancel-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    (asserts! (is-eq (get seller invoice) tx-sender) err-unauthorized)
    (asserts! (< (get status invoice) status-approved) err-invalid-status)

    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-cancelled })
    )
    (ok true)
  )
)

;; Set customs authority (owner only)
(define-public (set-customs-authority (new-authority principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set customs-authority new-authority)
    (ok true)
  )
)

;; Set finance provider (owner only)
(define-public (set-finance-provider (new-provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set finance-provider new-provider)
    (ok true)
  )
)

;; read only functions
;;

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
  (ok (map-get? invoices { invoice-id: invoice-id }))
)

;; Get customs document
(define-read-only (get-customs-document (invoice-id uint))
  (ok (map-get? customs-documents { invoice-id: invoice-id }))
)

;; Get finance record
(define-read-only (get-finance-record (invoice-id uint))
  (ok (map-get? finance-records { invoice-id: invoice-id }))
)

;; Get approval status
(define-read-only (get-approval (invoice-id uint) (approver principal))
  (ok (map-get? approvals { invoice-id: invoice-id, approver: approver }))
)

;; Get payment details
(define-read-only (get-payment (invoice-id uint) (payment-id uint))
  (ok (map-get? payments { invoice-id: invoice-id, payment-id: payment-id }))
)

;; Get total payment count for an invoice
(define-read-only (get-payment-count (invoice-id uint))
  (ok (map-get? payment-count { invoice-id: invoice-id }))
)

;; Get current invoice nonce
(define-read-only (get-invoice-nonce)
  (ok (var-get invoice-nonce))
)

;; Get customs authority
(define-read-only (get-customs-authority)
  (ok (var-get customs-authority))
)

;; Get finance provider
(define-read-only (get-finance-provider)
  (ok (var-get finance-provider))
)

;; Check if invoice is customs cleared
(define-read-only (is-customs-cleared (invoice-id uint))
  (match (map-get? invoices { invoice-id: invoice-id })
    invoice (ok (get customs-cleared invoice))
    err-not-found
  )
)

;; Check if invoice is paid
(define-read-only (is-paid (invoice-id uint))
  (match (map-get? invoices { invoice-id: invoice-id })
    invoice (ok (get payment-completed invoice))
    err-not-found
  )
)

;; private functions
;;
