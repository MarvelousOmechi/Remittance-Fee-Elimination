(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_USER_NOT_FOUND (err u103))
(define-constant ERR_TRANSFER_FAILED (err u104))
(define-constant ERR_INVALID_FEE (err u105))
(define-constant ERR_RECIPIENT_NOT_FOUND (err u106))
(define-constant ERR_SAME_SENDER_RECIPIENT (err u107))

(define-data-var fee-rate uint u25)
(define-data-var min-transfer uint u1000000)
(define-data-var max-transfer uint u100000000000)
(define-data-var contract-paused bool false)
(define-data-var total-transfers uint u0)
(define-data-var total-volume uint u0)
(define-data-var total-fees-collected uint u0)
(define-data-var points-rate uint u1)

(define-map user-profiles
  principal
  {
    balance: uint,
    total-sent: uint,
    total-received: uint,
    transfer-count: uint,
    country-code: (string-ascii 3),
    verified: bool,
    joined-at: uint,
    points: uint,
    referrer: (optional principal)
  }
)

(define-map transfer-history
  uint
  {
    sender: principal,
    recipient: principal,
    amount: uint,
    fee: uint,
    timestamp: uint,
    country-from: (string-ascii 3),
    country-to: (string-ascii 3),
    status: (string-ascii 20)
  }
)

(define-map country-rates
  (string-ascii 3)
  {
    fee-multiplier: uint,
    enabled: bool,
    total-volume: uint
  }
)

(define-map daily-limits
  principal
  {
    date: uint,
    amount-sent: uint,
    transfers-count: uint
  }
)

(define-private (get-day-from-block)
  (/ stacks-block-height u144)
)

(define-private (calculate-fee (amount uint) (country-from (string-ascii 3)) (country-to (string-ascii 3)))
  (let (
    (base-fee (/ (* amount (var-get fee-rate)) u10000))
    (from-multiplier (default-to u100 (get fee-multiplier (map-get? country-rates country-from))))
    (to-multiplier (default-to u100 (get fee-multiplier (map-get? country-rates country-to))))
    (total-multiplier (/ (+ from-multiplier to-multiplier) u200))
  )
    (/ (* base-fee total-multiplier) u100)
  )
)

(define-private (is-valid-country-code (country (string-ascii 3)))
  (and 
    (>= (len country) u2)
    (<= (len country) u3)
  )
)

(define-private (update-daily-limit (user principal) (amount uint))
  (let (
    (today (get-day-from-block))
    (current-limit (default-to {date: u0, amount-sent: u0, transfers-count: u0} 
                               (map-get? daily-limits user)))
  )
    (if (is-eq (get date current-limit) today)
      (map-set daily-limits user 
        {
          date: today,
          amount-sent: (+ (get amount-sent current-limit) amount),
          transfers-count: (+ (get transfers-count current-limit) u1)
        }
      )
      (map-set daily-limits user 
        {
          date: today,
          amount-sent: amount,
          transfers-count: u1
        }
      )
    )
  )
)

(define-private (check-daily-limit (user principal) (amount uint))
  (let (
    (today (get-day-from-block))
    (current-limit (default-to {date: u0, amount-sent: u0, transfers-count: u0} 
                               (map-get? daily-limits user)))
    (daily-limit u50000000000)
    (max-transfers-per-day u50)
  )
    (if (is-eq (get date current-limit) today)
      (and 
        (<= (+ (get amount-sent current-limit) amount) daily-limit)
        (< (get transfers-count current-limit) max-transfers-per-day)
      )
      true
    )
  )
)

(define-public (register-user (country-code (string-ascii 3)) (referrer (optional principal)))
  (begin
    (asserts! (is-valid-country-code country-code) ERR_INVALID_AMOUNT)
    (asserts! (is-none (map-get? user-profiles tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (or (is-none referrer) (not (is-eq (some tx-sender) referrer))) ERR_INVALID_AMOUNT)
    (asserts! (or (is-none referrer) (is-some (map-get? user-profiles (unwrap-panic referrer)))) ERR_USER_NOT_FOUND)
    (map-set user-profiles tx-sender
      {
        balance: u0,
        total-sent: u0,
        total-received: u0,
        transfer-count: u0,
        country-code: country-code,
        verified: false,
        joined-at: stacks-block-height,
        points: u0,
        referrer: referrer
      }
    )
    (ok true)
  )
)

(define-public (deposit (amount uint))
  (let (
    (user-profile (unwrap! (map-get? user-profiles tx-sender) ERR_USER_NOT_FOUND))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set user-profiles tx-sender
      (merge user-profile {balance: (+ (get balance user-profile) amount)})
    )
    (ok amount)
  )
)

(define-public (withdraw (amount uint))
  (let (
    (user-profile (unwrap! (map-get? user-profiles tx-sender) ERR_USER_NOT_FOUND))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (get balance user-profile) amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (map-set user-profiles tx-sender
      (merge user-profile {balance: (- (get balance user-profile) amount)})
    )
    (ok amount)
  )
)

(define-public (send-remittance (recipient principal) (amount uint) (country-to (string-ascii 3)) (redeem-points uint))
  (let (
    (sender-profile (unwrap! (map-get? user-profiles tx-sender) ERR_USER_NOT_FOUND))
    (recipient-profile (unwrap! (map-get? user-profiles recipient) ERR_RECIPIENT_NOT_FOUND))
    (country-from (get country-code sender-profile))
    (base-fee (calculate-fee amount country-from country-to))
    (discount (/ redeem-points u100))
    (effective-fee (if (> discount base-fee) u0 (- base-fee discount)))
    (total-amount (+ amount effective-fee))
    (transfer-id (+ (var-get total-transfers) u1))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= amount (var-get min-transfer)) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (var-get max-transfer)) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq tx-sender recipient)) ERR_SAME_SENDER_RECIPIENT)
    (asserts! (>= (get balance sender-profile) total-amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (is-valid-country-code country-to) ERR_INVALID_AMOUNT)
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (check-daily-limit tx-sender amount) ERR_INVALID_AMOUNT)
    (asserts! (>= (get points sender-profile) redeem-points) ERR_INSUFFICIENT_BALANCE)

    (map-set user-profiles tx-sender
      (merge sender-profile
        {
          balance: (- (get balance sender-profile) total-amount),
          total-sent: (+ (get total-sent sender-profile) amount),
          transfer-count: (+ (get transfer-count sender-profile) u1),
          points: (+ (- (get points sender-profile) redeem-points) (/ amount u1000))
        }
      )
    )
    (match (get referrer sender-profile)
      referrer-principal
      (let (
        (referrer-profile (unwrap-panic (map-get? user-profiles referrer-principal)))
      )
        (map-set user-profiles referrer-principal
          (merge referrer-profile {points: (+ (get points referrer-profile) u10)})
        )
      )
      true
    )

    (map-set user-profiles recipient
      (merge recipient-profile 
        {
          balance: (+ (get balance recipient-profile) amount),
          total-received: (+ (get total-received recipient-profile) amount)
        }
      )
    )

    (map-set transfer-history transfer-id
      {
        sender: tx-sender,
        recipient: recipient,
        amount: amount,
        fee: effective-fee,
        timestamp: stacks-block-height,
        country-from: country-from,
        country-to: country-to,
        status: "completed"
      }
    )

    (update-daily-limit tx-sender amount)
    (var-set total-transfers transfer-id)
    (var-set total-volume (+ (var-get total-volume) amount))
    (var-set total-fees-collected (+ (var-get total-fees-collected) effective-fee))

    (ok {transfer-id: transfer-id, fee: effective-fee, net-amount: amount})
  )
)

(define-public (set-country-rate (country (string-ascii 3)) (fee-multiplier uint) (enabled bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-valid-country-code country) ERR_INVALID_AMOUNT)
    (asserts! (<= fee-multiplier u500) ERR_INVALID_FEE)
    (map-set country-rates country
      {
        fee-multiplier: fee-multiplier,
        enabled: enabled,
        total-volume: (default-to u0 (get total-volume (map-get? country-rates country)))
      }
    )
    (ok true)
  )
)

(define-public (update-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= new-rate u1000) ERR_INVALID_FEE)
    (var-set fee-rate new-rate)
    (ok new-rate)
  )
)

(define-public (update-transfer-limits (min-amount uint) (max-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (< min-amount max-amount) ERR_INVALID_AMOUNT)
    (var-set min-transfer min-amount)
    (var-set max-transfer max-amount)
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-public (verify-user (user principal))
  (let (
    (user-profile (unwrap! (map-get? user-profiles user) ERR_USER_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set user-profiles user
      (merge user-profile {verified: true})
    )
    (ok true)
  )
)

(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= amount (var-get total-fees-collected)) ERR_INSUFFICIENT_BALANCE)
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
    (var-set total-fees-collected (- (var-get total-fees-collected) amount))
    (ok amount)
  )
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

(define-read-only (get-transfer (transfer-id uint))
  (map-get? transfer-history transfer-id)
)

(define-read-only (get-country-rate (country (string-ascii 3)))
  (map-get? country-rates country)
)

(define-read-only (get-fee-estimate (amount uint) (country-from (string-ascii 3)) (country-to (string-ascii 3)))
  (calculate-fee amount country-from country-to)
)

(define-read-only (get-contract-stats)
  {
    total-transfers: (var-get total-transfers),
    total-volume: (var-get total-volume),
    total-fees-collected: (var-get total-fees-collected),
    current-fee-rate: (var-get fee-rate),
    min-transfer: (var-get min-transfer),
    max-transfer: (var-get max-transfer),
    contract-paused: (var-get contract-paused)
  }
)

(define-read-only (get-daily-limit (user principal))
  (map-get? daily-limits user)
)

(define-read-only (get-user-daily-remaining (user principal))
  (let (
    (today (get-day-from-block))
    (current-limit (default-to {date: u0, amount-sent: u0, transfers-count: u0} 
                               (map-get? daily-limits user)))
    (daily-limit u50000000000)
    (max-transfers-per-day u50)
  )
    (if (is-eq (get date current-limit) today)
      {
        amount-remaining: (- daily-limit (get amount-sent current-limit)),
        transfers-remaining: (- max-transfers-per-day (get transfers-count current-limit))
      }
      {
        amount-remaining: daily-limit,
        transfers-remaining: max-transfers-per-day
      }
    )
  )
)
