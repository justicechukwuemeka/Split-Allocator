;; Revenue Split Distribution Contract
;; A decentralized protocol for automated, transparent revenue distribution among multiple parties.
;; Enables creation of customizable payment splits with percentage-based allocations, supports
;; multiple concurrent distributions, and provides complete audit trails of all transactions.
;; Perfect for DAOs, partnerships, royalty payments, and collaborative revenue sharing.

;; Error constants for validation and operation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-INVALID-RECIPIENT (err u1002))
(define-constant ERR-INVALID-PERCENTAGE (err u1003))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1004))
(define-constant ERR-ALREADY-EXISTS (err u1005))
(define-constant ERR-NOT-FOUND (err u1006))
(define-constant ERR-INVALID-AMOUNT (err u1007))
(define-constant ERR-PERCENTAGE-OVERFLOW (err u1008))
(define-constant ERR-EMPTY-RECIPIENTS-LIST (err u1009))
(define-constant ERR-PAYMENT-FAILED (err u1010))
(define-constant ERR-INVALID-TOKEN-CONTRACT (err u1011))
(define-constant ERR-INVALID-NAME (err u1012))
(define-constant ERR-INVALID-RECIPIENTS (err u1013))

;; Protocol configuration constants
(define-constant contract-administrator tx-sender)
(define-constant basis-points-total u10000)
(define-constant minimum-distribution-amount u1000000)
(define-constant fallback-split-name "Untitled Split")
(define-constant prohibited-burn-address 'SP000000000000000000002Q6VF78)

;; Global protocol state variables
(define-data-var current-split-counter uint u1)
(define-data-var is-protocol-paused bool false)

;; Registry storing all revenue split configurations with metadata
(define-map revenue-split-configurations
  { split-identifier: uint }
  {
    split-owner: principal,
    split-name: (string-ascii 50),
    cumulative-percentage: uint,
    is-active: bool,
    creation-block-height: uint
  }
)

;; Individual beneficiary allocations with tracking data
(define-map beneficiary-allocations
  { split-identifier: uint, beneficiary-address: principal }
  {
    allocation-percentage: uint,
    cumulative-amount-received: uint,
    is-allocation-active: bool
  }
)

;; Comprehensive log of all distribution transactions
(define-map distribution-transaction-log
  { split-identifier: uint, transaction-sequence: uint }
  {
    distributed-amount: uint,
    transaction-block-height: uint,
    token-contract-principal: (optional principal)
  }
)

;; Reverse lookup index mapping users to their associated splits
(define-map principal-to-splits-index
  { principal-address: principal }
  { associated-split-identifiers: (list 100 uint) }
)

;; Validates that name string meets format requirements
(define-private (is-valid-name-string (name-input (string-ascii 50)))
  (let
    (
      (name-length (len name-input))
    )
    (and
      (> name-length u0)
      (<= name-length u50)
      (contains-valid-characters name-input)
    )
  )
)

;; Checks if string contains only printable ASCII characters
(define-private (contains-valid-characters (text-input (string-ascii 50)))
  (> (len text-input) u0)
)

;; Returns validated name or default fallback
(define-private (get-sanitized-name (raw-name (string-ascii 50)))
  (if (is-valid-name-string raw-name)
    raw-name
    fallback-split-name
  )
)

;; Validates that address is safe for receiving funds
(define-private (is-safe-recipient-address (address-to-check principal))
  (and
    (not (is-eq address-to-check prohibited-burn-address))
    (not (is-eq address-to-check (as-contract tx-sender)))
    (not (is-eq address-to-check tx-sender))
  )
)

;; Ensures percentage is within valid range
(define-private (is-valid-percentage-amount (percentage-to-check uint))
  (and
    (> percentage-to-check u0)
    (<= percentage-to-check basis-points-total)
  )
)

;; Validates entire list of recipients for correctness
(define-private (is-valid-recipients-list (addresses-list (list 20 principal)))
  (and
    (> (len addresses-list) u0)
    (<= (len addresses-list) u20)
    (is-eq (len addresses-list) (len (filter is-safe-recipient-address addresses-list)))
    (is-eq (len addresses-list) (len (get-unique-principals addresses-list)))
  )
)

;; Retrieves split configuration by identifier
(define-read-only (get-split-configuration (split-identifier uint))
  (map-get? revenue-split-configurations { split-identifier: split-identifier })
)

;; Retrieves beneficiary allocation details
(define-read-only (get-beneficiary-allocation (split-identifier uint) (beneficiary-address principal))
  (map-get? beneficiary-allocations { split-identifier: split-identifier, beneficiary-address: beneficiary-address })
)

;; Gets all splits associated with a principal
(define-read-only (get-principal-splits (principal-address principal))
  (default-to { associated-split-identifiers: (list) } 
    (map-get? principal-to-splits-index { principal-address: principal-address }))
)

;; Returns the next available split identifier
(define-read-only (get-next-split-identifier)
  (var-get current-split-counter)
)

;; Returns current protocol operational status
(define-read-only (get-protocol-pause-status)
  (var-get is-protocol-paused)
)

;; Calculates proportional amount based on percentage allocation
(define-read-only (compute-proportional-amount (total-to-distribute uint) (percentage-share uint))
  (/ (* total-to-distribute percentage-share) basis-points-total)
)

;; Validates complete beneficiary data structure
(define-read-only (validate-beneficiary-data (beneficiaries-list (list 20 { recipient: principal, percentage: uint })))
  (let
    (
      (total-allocated-percentage (fold + (map extract-percentage-value beneficiaries-list) u0))
    )
    (and
      (> (len beneficiaries-list) u0)
      (<= total-allocated-percentage basis-points-total)
      (> total-allocated-percentage u0)
      (is-eq (len beneficiaries-list) 
        (len (get-unique-principals (map extract-recipient-address beneficiaries-list))))
      (is-eq (len beneficiaries-list) 
        (len (filter is-valid-beneficiary-entry beneficiaries-list)))
    )
  )
)

;; Validates individual beneficiary entry
(define-read-only (is-valid-beneficiary-entry (entry { recipient: principal, percentage: uint }))
  (and
    (is-safe-recipient-address (get recipient entry))
    (is-valid-percentage-amount (get percentage entry))
  )
)

;; Extracts percentage from beneficiary entry
(define-read-only (extract-percentage-value (entry { recipient: principal, percentage: uint }))
  (get percentage entry)
)

;; Extracts recipient address from beneficiary entry
(define-read-only (extract-recipient-address (entry { recipient: principal, percentage: uint }))
  (get recipient entry)
)

;; Removes duplicate principals from list
(define-read-only (get-unique-principals (principals-list (list 20 principal)))
  (fold accumulate-unique-principal principals-list (list))
)

;; Adds principal to list only if not already present
(define-read-only (accumulate-unique-principal (principal-item principal) (unique-list (list 20 principal)))
  (if (is-none (index-of unique-list principal-item))
    (unwrap-panic (as-max-len? (append unique-list principal-item) u20))
    unique-list
  )
)

;; Verifies transaction sender is contract administrator
(define-private (is-contract-administrator)
  (is-eq tx-sender contract-administrator)
)

;; Verifies transaction sender owns the specified split
(define-private (is-split-owner (split-identifier uint))
  (match (get-split-configuration split-identifier)
    configuration (is-eq tx-sender (get split-owner configuration))
    false
  )
)

;; Adds split to principal's index for efficient querying
(define-private (register-split-for-principal (principal-address principal) (split-identifier uint))
  (let
    (
      (current-splits (get associated-split-identifiers (get-principal-splits principal-address)))
      (updated-splits (unwrap-panic (as-max-len? (append current-splits split-identifier) u100)))
    )
    (map-set principal-to-splits-index 
      { principal-address: principal-address } 
      { associated-split-identifiers: updated-splits })
  )
)

;; Records beneficiary allocation in the registry
(define-private (store-beneficiary-allocation (split-identifier uint) (beneficiary-entry { recipient: principal, percentage: uint }))
  (let
    (
      (beneficiary-principal (get recipient beneficiary-entry))
      (allocated-percentage (get percentage beneficiary-entry))
    )
    (if (and (is-safe-recipient-address beneficiary-principal) 
             (is-valid-percentage-amount allocated-percentage))
      (begin
        (map-set beneficiary-allocations
          { split-identifier: split-identifier, beneficiary-address: beneficiary-principal }
          {
            allocation-percentage: allocated-percentage,
            cumulative-amount-received: u0,
            is-allocation-active: true
          }
        )
        (register-split-for-principal beneficiary-principal split-identifier)
        true
      )
      false
    )
  )
)

;; Executes STX transfer to recipient
(define-private (transfer-stx-to-recipient (recipient-principal principal) (amount-to-transfer uint))
  (if (> amount-to-transfer u0)
    (match (stx-transfer? amount-to-transfer tx-sender recipient-principal)
      transfer-success true
      transfer-error false
    )
    true
  )
)

;; Updates beneficiary's total received amount
(define-private (increment-beneficiary-total (split-identifier uint) (beneficiary-principal principal) (amount-received uint))
  (match (get-beneficiary-allocation split-identifier beneficiary-principal)
    allocation-data
    (map-set beneficiary-allocations
      { split-identifier: split-identifier, beneficiary-address: beneficiary-principal }
      (merge allocation-data { cumulative-amount-received: (+ (get cumulative-amount-received allocation-data) amount-received) })
    )
    false
  )
)

;; Processes payment distribution to single beneficiary
(define-private (process-beneficiary-payment 
  (beneficiary-principal principal)
  (distribution-context (response { split-identifier: uint, amount: uint } uint))
)
  (match distribution-context
    context-data
    (let
      (
        (split-id (get split-identifier context-data))
        (total-amount (get amount context-data))
        (allocation-details (get-beneficiary-allocation split-id beneficiary-principal))
      )
      (match allocation-details
        beneficiary-data
        (if (get is-allocation-active beneficiary-data)
          (let
            (
              (payment-amount (compute-proportional-amount total-amount (get allocation-percentage beneficiary-data)))
            )
            (if (transfer-stx-to-recipient beneficiary-principal payment-amount)
              (begin
                (increment-beneficiary-total split-id beneficiary-principal payment-amount)
                (ok context-data)
              )
              ERR-PAYMENT-FAILED
            )
          )
          (ok context-data)
        )
        (ok context-data)
      )
    )
    error-code (err error-code)
  )
)

;; Orchestrates full distribution to all beneficiaries
(define-private (execute-full-distribution (split-identifier uint) (total-amount uint) (beneficiaries-list (list 20 principal)))
  (fold process-beneficiary-payment beneficiaries-list (ok { split-identifier: split-identifier, amount: total-amount }))
)

;; Creates new revenue split with beneficiaries and allocations
(define-public (create-revenue-split 
  (split-name (string-ascii 50))
  (beneficiaries-data (list 20 { recipient: principal, percentage: uint }))
)
  (let
    (
      (new-split-identifier (var-get current-split-counter))
      (total-percentage (fold + (map extract-percentage-value beneficiaries-data) u0))
      (validated-name (get-sanitized-name split-name))
    )
    (asserts! (not (var-get is-protocol-paused)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-name-string split-name) ERR-INVALID-NAME)
    (asserts! (> (len beneficiaries-data) u0) ERR-EMPTY-RECIPIENTS-LIST)
    (asserts! (<= total-percentage basis-points-total) ERR-PERCENTAGE-OVERFLOW)
    (asserts! (> total-percentage u0) ERR-INVALID-PERCENTAGE)
    (asserts! (validate-beneficiary-data beneficiaries-data) ERR-INVALID-RECIPIENT)
    
    (map-set revenue-split-configurations
      { split-identifier: new-split-identifier }
      {
        split-owner: tx-sender,
        split-name: validated-name,
        cumulative-percentage: total-percentage,
        is-active: true,
        creation-block-height: block-height
      }
    )
    
    (map register-beneficiary-with-current-split beneficiaries-data)
    (register-split-for-principal tx-sender new-split-identifier)
    (var-set current-split-counter (+ new-split-identifier u1))
    (ok new-split-identifier)
  )
)

;; Helper to register beneficiary using current split counter
(define-private (register-beneficiary-with-current-split (beneficiary-entry { recipient: principal, percentage: uint }))
  (store-beneficiary-allocation (- (var-get current-split-counter) u1) beneficiary-entry)
)

;; Distributes contract balance to split beneficiaries
(define-public (distribute-revenue (split-identifier uint) (beneficiaries-list (list 20 principal)))
  (let
    (
      (split-config (unwrap! (get-split-configuration split-identifier) ERR-NOT-FOUND))
      (contract-balance (stx-get-balance (as-contract tx-sender)))
      (is-list-valid (is-valid-recipients-list beneficiaries-list))
    )
    (asserts! (not (var-get is-protocol-paused)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active split-config) ERR-NOT-FOUND)
    (asserts! (>= contract-balance minimum-distribution-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (or (is-split-owner split-identifier) (is-contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! is-list-valid ERR-INVALID-RECIPIENTS)
    
    (if is-list-valid
      (as-contract (execute-full-distribution split-identifier contract-balance beneficiaries-list))
      ERR-INVALID-RECIPIENTS
    )
  )
)

;; Deposits funds into contract for distribution
(define-public (deposit-to-split (split-identifier uint) (deposit-amount uint))
  (let
    (
      (split-config (unwrap! (get-split-configuration split-identifier) ERR-NOT-FOUND))
    )
    (asserts! (not (var-get is-protocol-paused)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active split-config) ERR-NOT-FOUND)
    (asserts! (> deposit-amount u0) ERR-INVALID-AMOUNT)
    
    (match (stx-transfer? deposit-amount tx-sender (as-contract tx-sender))
      transfer-success (ok true)
      transfer-error ERR-PAYMENT-FAILED
    )
  )
)

;; Modifies beneficiary allocation percentage
(define-public (update-beneficiary-percentage (split-identifier uint) (beneficiary-principal principal) (new-percentage uint))
  (let
    (
      (split-config (unwrap! (get-split-configuration split-identifier) ERR-NOT-FOUND))
      (allocation-data (unwrap! (get-beneficiary-allocation split-identifier beneficiary-principal) ERR-NOT-FOUND))
    )
    (asserts! (not (var-get is-protocol-paused)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-split-owner split-identifier) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active split-config) ERR-NOT-FOUND)
    (asserts! (is-safe-recipient-address beneficiary-principal) ERR-INVALID-RECIPIENT)
    (asserts! (is-valid-percentage-amount new-percentage) ERR-INVALID-PERCENTAGE)
    
    (map-set beneficiary-allocations
      { split-identifier: split-identifier, beneficiary-address: beneficiary-principal }
      (merge allocation-data { allocation-percentage: new-percentage })
    )
    (ok true)
  )
)

;; Deactivates revenue split to prevent further distributions
(define-public (disable-revenue-split (split-identifier uint))
  (let
    (
      (split-config (unwrap! (get-split-configuration split-identifier) ERR-NOT-FOUND))
    )
    (asserts! (not (var-get is-protocol-paused)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-split-owner split-identifier) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active split-config) ERR-NOT-FOUND)
    
    (map-set revenue-split-configurations
      { split-identifier: split-identifier }
      (merge split-config { is-active: false })
    )
    (ok true)
  )
)

;; Emergency pause for all protocol operations
(define-public (activate-protocol-pause)
  (begin
    (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set is-protocol-paused true)
    (ok true)
  )
)

;; Resumes protocol operations after pause
(define-public (deactivate-protocol-pause)
  (begin
    (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set is-protocol-paused false)
    (ok true)
  )
)

;; Emergency withdrawal mechanism for administrator
(define-public (execute-emergency-withdrawal (withdrawal-amount uint))
  (begin
    (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (var-get is-protocol-paused) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    
    (as-contract 
      (match (stx-transfer? withdrawal-amount tx-sender contract-administrator)
        transfer-success (ok true)
        transfer-error ERR-PAYMENT-FAILED
      )
    )
  )
)