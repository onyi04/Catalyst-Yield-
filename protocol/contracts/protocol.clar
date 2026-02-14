;; title: catalyst-yield
;; version: 1.0.0
;; summary: Catalyst Yield Protocol - Autonomous yield amplification mechanism
;; description: A decentralized protocol enabling dynamic yield generation through
;;              algorithmic reward distribution and time-weighted staking incentives

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-ALREADY-STAKED (err u102))
(define-constant ERR-NO-STAKE-FOUND (err u103))
(define-constant ERR-MINIMUM-STAKE-REQUIRED (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-POOL-EXHAUSTED (err u106))

(define-constant MINIMUM-STAKE-THRESHOLD u1000000)
(define-constant AMPLIFICATION-FACTOR u10000)
(define-constant EPOCH-DURATION u144)
(define-constant MATURATION-MULTIPLIER u150)

;; data vars
(define-data-var catalyst-reserve uint u0)
(define-data-var total-staked-principal uint u0)
(define-data-var current-epoch uint u0)
(define-data-var protocol-active bool true)
(define-data-var cumulative-rewards-distributed uint u0)

;; data maps
(define-map participant-ledger
  principal
  {
    staked-principal: uint,
    entry-epoch: uint,
    accumulated-yield: uint,
    last-harvest-epoch: uint,
    maturation-reached: bool
  }
)

(define-map epoch-snapshot
  uint
  {
    total-participants: uint,
    epoch-yield-rate: uint,
    pool-state: uint
  }
)

;; public functions

(define-public (initiate-stake (stake-quantity uint))
  (let
    (
      (participant tx-sender)
      (existing-stake (map-get? participant-ledger participant))
    )
    (asserts! (var-get protocol-active) ERR-NOT-AUTHORIZED)
    (asserts! (>= stake-quantity MINIMUM-STAKE-THRESHOLD) ERR-MINIMUM-STAKE-REQUIRED)
    (asserts! (is-none existing-stake) ERR-ALREADY-STAKED)
    
    (try! (stx-transfer? stake-quantity participant (as-contract tx-sender)))
    
    (map-set participant-ledger participant
      {
        staked-principal: stake-quantity,
        entry-epoch: (var-get current-epoch),
        accumulated-yield: u0,
        last-harvest-epoch: (var-get current-epoch),
        maturation-reached: false
      }
    )
    
    (var-set total-staked-principal (+ (var-get total-staked-principal) stake-quantity))
    
    (ok true)
  )
)

(define-public (amplify-stake (additional-quantity uint))
  (let
    (
      (participant tx-sender)
      (stake-data (unwrap! (map-get? participant-ledger participant) ERR-NO-STAKE-FOUND))
    )
    (asserts! (var-get protocol-active) ERR-NOT-AUTHORIZED)
    (asserts! (> additional-quantity u0) ERR-INVALID-PARAMETERS)
    
    (try! (stx-transfer? additional-quantity participant (as-contract tx-sender)))
    
    (map-set participant-ledger participant
      (merge stake-data {
        staked-principal: (+ (get staked-principal stake-data) additional-quantity)
      })
    )
    
    (var-set total-staked-principal (+ (var-get total-staked-principal) additional-quantity))
    
    (ok true)
  )
)

(define-public (harvest-yield)
  (let
    (
      (participant tx-sender)
      (stake-data (unwrap! (map-get? participant-ledger participant) ERR-NO-STAKE-FOUND))
      (pending-yield (calculate-pending-yield participant))
    )
    (asserts! (var-get protocol-active) ERR-NOT-AUTHORIZED)
    (asserts! (> pending-yield u0) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= (var-get catalyst-reserve) pending-yield) ERR-POOL-EXHAUSTED)
    
    (try! (as-contract (stx-transfer? pending-yield tx-sender participant)))
    
    (map-set participant-ledger participant
      (merge stake-data {
        accumulated-yield: (+ (get accumulated-yield stake-data) pending-yield),
        last-harvest-epoch: (var-get current-epoch)
      })
    )
    
    (var-set catalyst-reserve (- (var-get catalyst-reserve) pending-yield))
    (var-set cumulative-rewards-distributed (+ (var-get cumulative-rewards-distributed) pending-yield))
    
    (ok pending-yield)
  )
)

(define-public (terminate-stake)
  (let
    (
      (participant tx-sender)
      (stake-data (unwrap! (map-get? participant-ledger participant) ERR-NO-STAKE-FOUND))
      (principal-amount (get staked-principal stake-data))
      (pending-yield (calculate-pending-yield participant))
      (total-withdrawal (+ principal-amount pending-yield))
    )
    (asserts! (var-get protocol-active) ERR-NOT-AUTHORIZED)
    (asserts! (>= (var-get catalyst-reserve) pending-yield) ERR-POOL-EXHAUSTED)
    
    (try! (as-contract (stx-transfer? total-withdrawal tx-sender participant)))
    
    (map-delete participant-ledger participant)
    
    (var-set total-staked-principal (- (var-get total-staked-principal) principal-amount))
    (var-set catalyst-reserve (- (var-get catalyst-reserve) pending-yield))
    (var-set cumulative-rewards-distributed (+ (var-get cumulative-rewards-distributed) pending-yield))
    
    (ok total-withdrawal)
  )
)

(define-public (replenish-catalyst-reserve (replenishment-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (try! (stx-transfer? replenishment-amount tx-sender (as-contract tx-sender)))
    (var-set catalyst-reserve (+ (var-get catalyst-reserve) replenishment-amount))
    (ok true)
  )
)

(define-public (advance-epoch)
  (let
    (
      (current-epoch-number (var-get current-epoch))
      (new-epoch (+ current-epoch-number u1))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    (map-set epoch-snapshot new-epoch
      {
        total-participants: u0,
        epoch-yield-rate: AMPLIFICATION-FACTOR,
        pool-state: (var-get catalyst-reserve)
      }
    )
    
    (var-set current-epoch new-epoch)
    (ok new-epoch)
  )
)

(define-public (toggle-protocol-state)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set protocol-active (not (var-get protocol-active)))
    (ok (var-get protocol-active))
  )
)

;; read only functions

(define-read-only (get-participant-position (participant principal))
  (map-get? participant-ledger participant)
)

(define-read-only (calculate-pending-yield (participant principal))
  (match (map-get? participant-ledger participant)
    stake-data
      (let
        (
          (staked-amount (get staked-principal stake-data))
          (epochs-elapsed (- (var-get current-epoch) (get last-harvest-epoch stake-data)))
          (maturation-epochs (- (var-get current-epoch) (get entry-epoch stake-data)))
          (base-yield (/ (* staked-amount AMPLIFICATION-FACTOR epochs-elapsed) u1000000))
          (is-mature (>= maturation-epochs u30))
        )
        (if is-mature
          (/ (* base-yield MATURATION-MULTIPLIER) u100)
          base-yield
        )
      )
    u0
  )
)

(define-read-only (get-protocol-metrics)
  {
    catalyst-reserve: (var-get catalyst-reserve),
    total-staked: (var-get total-staked-principal),
    current-epoch: (var-get current-epoch),
    protocol-active: (var-get protocol-active),
    cumulative-distributed: (var-get cumulative-rewards-distributed)
  }
)

(define-read-only (get-epoch-data (epoch-number uint))
  (map-get? epoch-snapshot epoch-number)
)

(define-read-only (calculate-maturation-status (participant principal))
  (match (map-get? participant-ledger participant)
    stake-data
      (let
        (
          (epochs-staked (- (var-get current-epoch) (get entry-epoch stake-data)))
        )
        {
          is-mature: (>= epochs-staked u30),
          epochs-until-maturation: (if (>= epochs-staked u30) u0 (- u30 epochs-staked)),
          multiplier-active: (>= epochs-staked u30)
        }
      )
    {
      is-mature: false,
      epochs-until-maturation: u30,
      multiplier-active: false
    }
  )
)

(define-read-only (estimate-yield-projection (participant principal) (future-epochs uint))
  (match (map-get? participant-ledger participant)
    stake-data
      (let
        (
          (staked-amount (get staked-principal stake-data))
          (current-epochs (- (var-get current-epoch) (get entry-epoch stake-data)))
          (future-maturity (>= (+ current-epochs future-epochs) u30))
          (base-projection (/ (* staked-amount AMPLIFICATION-FACTOR future-epochs) u1000000))
        )
        (if future-maturity
          (/ (* base-projection MATURATION-MULTIPLIER) u100)
          base-projection
        )
      )
    u0
  )
)

;; private functions

(define-private (validate-stake-parameters (amount uint))
  (and
    (>= amount MINIMUM-STAKE-THRESHOLD)
    (var-get protocol-active)
  )
)