;; StreamVault - Decentralized Payment Streaming Protocol
;; A smart contract for continuous value transfer and streaming payments on Stacks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-stream-not-found (err u401))
(define-constant err-insufficient-funds (err u402))
(define-constant err-invalid-parameters (err u403))
(define-constant err-stream-inactive (err u404))
(define-constant err-unauthorized-access (err u405))

;; Data Variables
(define-data-var service-fee-rate uint u150) ;; 1.5% service fee
(define-data-var minimum-stream-value uint u500) ;; Minimum 500 micro-STX per stream

;; Data Maps
(define-map active-streams
    { stream-id: uint }
    {
        sender: principal,
        recipient: principal,
        rate-per-block: uint,
        total-deposit: uint,
        start-block: uint,
        end-block: uint,
        claimed-amount: uint,
        stream-active: bool
    }
)

(define-map user-deposits
    { user: principal }
    { deposit-balance: uint }
)

(define-map stream-registry
    { registry-key: bool }
    { total-streams: uint }
)

;; Initialize stream registry
(map-set stream-registry { registry-key: true } { total-streams: u0 })

;; Read-only functions

(define-read-only (get-stream-details (stream-id uint))
    (map-get? active-streams { stream-id: stream-id })
)

(define-read-only (get-user-balance (user principal))
    (default-to u0 (get deposit-balance (map-get? user-deposits { user: user })))
)

(define-read-only (get-service-fee-rate)
    (var-get service-fee-rate)
)

(define-read-only (get-minimum-stream-value)
    (var-get minimum-stream-value)
)

(define-read-only (calculate-available-claim (stream-id uint))
    (match (map-get? active-streams { stream-id: stream-id })
        stream-data
        (let
            (
                (current-block stacks-block-height)
                (start-block (get start-block stream-data))
                (end-block (get end-block stream-data))
                (rate-per-block (get rate-per-block stream-data))
                (claimed-amount (get claimed-amount stream-data))
                (stream-active (get stream-active stream-data))
            )
            (if (and stream-active (>= current-block start-block))
                (let
                    (
                        (elapsed-blocks (if (>= current-block end-block)
                                       (- end-block start-block)
                                       (- current-block start-block)))
                        (total-earned (* elapsed-blocks rate-per-block))
                    )
                    (if (>= total-earned claimed-amount)
                        (ok (- total-earned claimed-amount))
                        (ok u0)
                    )
                )
                (ok u0)
            )
        )
        (err err-stream-not-found)
    )
)

;; Public functions

(define-public (deposit-funds (amount uint))
    (let
        (
            (current-deposit (get-user-balance tx-sender))
        )
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set user-deposits 
            { user: tx-sender } 
            { deposit-balance: (+ current-deposit amount) }
        )
        (ok true)
    )
)

(define-public (withdraw-funds (amount uint))
    (let
        (
            (current-deposit (get-user-balance tx-sender))
        )
        (asserts! (>= current-deposit amount) err-insufficient-funds)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (map-set user-deposits 
            { user: tx-sender } 
            { deposit-balance: (- current-deposit amount) }
        )
        (ok true)
    )
)

(define-public (create-stream (recipient principal) (rate-per-block uint) (duration-blocks uint))
    (let
        (
            (stream-id (+ (default-to u0 (get total-streams (map-get? stream-registry { registry-key: true }))) u1))
            (total-deposit (* rate-per-block duration-blocks))
            (sender-balance (get-user-balance tx-sender))
        )
        ;; Validate parameters
        (asserts! (>= total-deposit (var-get minimum-stream-value)) err-invalid-parameters)
        (asserts! (> rate-per-block u0) err-invalid-parameters)
        (asserts! (> duration-blocks u0) err-invalid-parameters)
        (asserts! (>= sender-balance total-deposit) err-insufficient-funds)
        
        ;; Deduct from sender balance
        (map-set user-deposits 
            { user: tx-sender } 
            { deposit-balance: (- sender-balance total-deposit) }
        )
        
        ;; Create new stream
        (map-set active-streams
            { stream-id: stream-id }
            {
                sender: tx-sender,
                recipient: recipient,
                rate-per-block: rate-per-block,
                total-deposit: total-deposit,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                claimed-amount: u0,
                stream-active: true
            }
        )
        
        ;; Update stream counter
        (map-set stream-registry { registry-key: true } { total-streams: stream-id })
        
        (ok stream-id)
    )
)

(define-public (claim-stream-payment (stream-id uint))
    (match (map-get? active-streams { stream-id: stream-id })
        stream-data
        (let
            (
                (recipient (get recipient stream-data))
                (available-result (calculate-available-claim stream-id))
            )
            (asserts! (is-eq tx-sender recipient) err-unauthorized-access)
            (asserts! (get stream-active stream-data) err-stream-inactive)
            
            (match available-result
                available-amount
                (if (> available-amount u0)
                    (let
                        (
                            (service-fee (/ (* available-amount (var-get service-fee-rate)) u10000))
                            (final-payout (- available-amount service-fee))
                            (current-claimed (get claimed-amount stream-data))
                        )
                        ;; Transfer to recipient
                        (try! (as-contract (stx-transfer? final-payout tx-sender recipient)))
                        
                        ;; Transfer service fee to owner
                        (try! (as-contract (stx-transfer? service-fee tx-sender contract-owner)))
                        
                        ;; Update stream claimed amount
                        (map-set active-streams
                            { stream-id: stream-id }
                            (merge stream-data { claimed-amount: (+ current-claimed available-amount) })
                        )
                        
                        (ok final-payout)
                    )
                    (ok u0)
                )
                error-code
                error-code
            )
        )
        err-stream-not-found
    )
)

(define-public (terminate-stream (stream-id uint))
    (match (map-get? active-streams { stream-id: stream-id })
        stream-data
        (let
            (
                (sender (get sender stream-data))
                (recipient (get recipient stream-data))
                (total-deposit (get total-deposit stream-data))
                (claimed-amount (get claimed-amount stream-data))
            )
            (asserts! (or (is-eq tx-sender sender) (is-eq tx-sender recipient)) err-unauthorized-access)
            (asserts! (get stream-active stream-data) err-stream-inactive)
            
            ;; First, allow recipient to claim any pending payment
            (match (calculate-available-claim stream-id)
                available-amount
                (if (> available-amount u0)
                    (let
                        (
                            (service-fee (/ (* available-amount (var-get service-fee-rate)) u10000))
                            (final-payout (- available-amount service-fee))
                        )
                        (try! (as-contract (stx-transfer? final-payout tx-sender recipient)))
                        (try! (as-contract (stx-transfer? service-fee tx-sender contract-owner)))
                        (map-set active-streams
                            { stream-id: stream-id }
                            (merge stream-data { claimed-amount: (+ claimed-amount available-amount) })
                        )
                        true
                    )
                    true
                )
                error-code
                false
            )
            
            ;; Return unused deposit to sender
            (let
                (
                    (final-claimed (get claimed-amount (unwrap-panic (map-get? active-streams { stream-id: stream-id }))))
                    (unused-funds (- total-deposit final-claimed))
                    (sender-balance (get-user-balance sender))
                )
                (if (> unused-funds u0)
                    (map-set user-deposits 
                        { user: sender } 
                        { deposit-balance: (+ sender-balance unused-funds) }
                    )
                    true
                )
            )
            
            ;; Mark stream as inactive
            (map-set active-streams
                { stream-id: stream-id }
                (merge stream-data { stream-active: false })
            )
            
            (ok true)
        )
        err-stream-not-found
    )
)

;; Owner functions

(define-public (update-service-fee (new-fee-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee-rate u1000) err-invalid-parameters) ;; Max 10% fee
        (var-set service-fee-rate new-fee-rate)
        (ok true)
    )
)

(define-public (update-minimum-stream-value (new-minimum uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set minimum-stream-value new-minimum)
        (ok true)
    )
)