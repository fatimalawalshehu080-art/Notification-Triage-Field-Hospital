;; Badge Count Bloodletting Contract
;; Applies leeches to reduce red dot pressure
;; Manages notification badge counts and clearing strategies

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-threshold (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-already-cleared (err u104))
(define-constant err-insufficient-badges (err u105))

;; Badge thresholds
(define-constant THRESHOLD-LOW u10)
(define-constant THRESHOLD-MEDIUM u50)
(define-constant THRESHOLD-HIGH u100)
(define-constant THRESHOLD-CRITICAL u500)

;; Clearing strategies
(define-constant STRATEGY-AGGRESSIVE u1)
(define-constant STRATEGY-MODERATE u2)
(define-constant STRATEGY-CONSERVATIVE u3)
(define-constant STRATEGY-CUSTOM u4)

;; Data Variables
(define-data-var global-badge-count uint u0)
(define-data-var total-badges-cleared uint u0)
(define-data-var system-active bool true)
(define-data-var default-strategy uint STRATEGY-MODERATE)
(define-data-var auto-clear-enabled bool false)

;; Data Maps
(define-map user-badges
  { user: principal }
  {
    badge-count: uint,
    last-cleared: uint,
    threshold: uint,
    strategy: uint,
    total-received: uint,
    total-cleared: uint
  }
)

(define-map badge-history
  { user: principal, timestamp: uint }
  {
    action: (string-ascii 20),
    count: uint,
    strategy-used: uint
  }
)

(define-map clearing-rules
  { strategy: uint }
  {
    clear-percentage: uint,
    min-threshold: uint,
    cooldown-blocks: uint
  }
)

(define-map user-engagement
  { user: principal }
  {
    last-interaction: uint,
    engagement-score: uint,
    auto-clear-enabled: bool
  }
)

;; Initialize clearing strategies
(map-set clearing-rules 
  { strategy: STRATEGY-AGGRESSIVE } 
  { clear-percentage: u90, min-threshold: u5, cooldown-blocks: u10 }
)

(map-set clearing-rules 
  { strategy: STRATEGY-MODERATE } 
  { clear-percentage: u60, min-threshold: u10, cooldown-blocks: u50 }
)

(map-set clearing-rules 
  { strategy: STRATEGY-CONSERVATIVE } 
  { clear-percentage: u30, min-threshold: u20, cooldown-blocks: u100 }
)

;; Private Functions

(define-private (calculate-clear-amount (badge-count uint) (clear-percentage uint))
  (/ (* badge-count clear-percentage) u100)
)

(define-private (is-valid-strategy (strategy uint))
  (and
    (>= strategy STRATEGY-AGGRESSIVE)
    (<= strategy STRATEGY-CUSTOM)
  )
)

(define-private (can-clear (user principal) (current-block uint))
  (match (map-get? user-badges { user: user })
    user-data
      (let
        (
          (last-clear (get last-cleared user-data))
          (strategy (get strategy user-data))
          (rules (unwrap! (map-get? clearing-rules { strategy: strategy }) false))
          (cooldown (get cooldown-blocks rules))
        )
        (>= (- current-block last-clear) cooldown)
      )
    true
  )
)

(define-private (update-engagement (user principal) (score-delta uint))
  (let
    (
      (current-engagement (default-to 
        { last-interaction: u0, engagement-score: u0, auto-clear-enabled: false }
        (map-get? user-engagement { user: user })
      ))
      (new-score (+ (get engagement-score current-engagement) score-delta))
    )
    (map-set user-engagement
      { user: user }
      (merge current-engagement 
        { 
          last-interaction: stacks-block-height,
          engagement-score: new-score
        }
      )
    )
  )
)

(define-private (record-action (user principal) (action (string-ascii 20)) (count uint) (strategy uint))
  (map-set badge-history
    { user: user, timestamp: stacks-block-height }
    {
      action: action,
      count: count,
      strategy-used: strategy
    }
  )
)

;; Public Functions

(define-public (add-badges (user principal) (count uint))
  (let
    (
      (current-data (default-to
        {
          badge-count: u0,
          last-cleared: u0,
          threshold: THRESHOLD-MEDIUM,
          strategy: (var-get default-strategy),
          total-received: u0,
          total-cleared: u0
        }
        (map-get? user-badges { user: user })
      ))
      (new-count (+ (get badge-count current-data) count))
      (new-total (+ (get total-received current-data) count))
    )
    (asserts! (var-get system-active) (err u500))
    
    (map-set user-badges
      { user: user }
      (merge current-data
        {
          badge-count: new-count,
          total-received: new-total
        }
      )
    )
    
    (var-set global-badge-count (+ (var-get global-badge-count) count))
    (record-action user "add" count u0)
    
    ;; Auto-clear if enabled and threshold exceeded
    (if (and
          (var-get auto-clear-enabled)
          (>= new-count (get threshold current-data))
        )
      (match (apply-bloodletting user)
        success (ok new-count)
        error (ok new-count)
      )
      (ok new-count)
    )
  )
)

(define-public (apply-bloodletting (user principal))
  (let
    (
      (user-data (unwrap! (map-get? user-badges { user: user }) err-not-found))
      (badge-count (get badge-count user-data))
      (strategy (get strategy user-data))
      (rules (unwrap! (map-get? clearing-rules { strategy: strategy }) err-not-found))
      (clear-percentage (get clear-percentage rules))
      (min-threshold (get min-threshold rules))
      (clear-amount (calculate-clear-amount badge-count clear-percentage))
      (new-count (- badge-count clear-amount))
    )
    (asserts! (var-get system-active) (err u501))
    (asserts! (>= badge-count min-threshold) err-insufficient-badges)
    (asserts! (can-clear user stacks-block-height) (err u300))
    
    (map-set user-badges
      { user: user }
      (merge user-data
        {
          badge-count: new-count,
          last-cleared: stacks-block-height,
          total-cleared: (+ (get total-cleared user-data) clear-amount)
        }
      )
    )
    
    (var-set total-badges-cleared (+ (var-get total-badges-cleared) clear-amount))
    (var-set global-badge-count (- (var-get global-badge-count) clear-amount))
    (record-action user "clear" clear-amount strategy)
    (update-engagement user u10)
    
    (ok clear-amount)
  )
)

(define-public (set-user-threshold (threshold uint))
  (let
    (
      (user-data (default-to
        {
          badge-count: u0,
          last-cleared: u0,
          threshold: THRESHOLD-MEDIUM,
          strategy: (var-get default-strategy),
          total-received: u0,
          total-cleared: u0
        }
        (map-get? user-badges { user: tx-sender })
      ))
    )
    (asserts! (> threshold u0) err-invalid-threshold)
    
    (map-set user-badges
      { user: tx-sender }
      (merge user-data { threshold: threshold })
    )
    
    (ok threshold)
  )
)

(define-public (set-user-strategy (strategy uint))
  (let
    (
      (user-data (default-to
        {
          badge-count: u0,
          last-cleared: u0,
          threshold: THRESHOLD-MEDIUM,
          strategy: (var-get default-strategy),
          total-received: u0,
          total-cleared: u0
        }
        (map-get? user-badges { user: tx-sender })
      ))
    )
    (asserts! (is-valid-strategy strategy) (err u400))
    
    (map-set user-badges
      { user: tx-sender }
      (merge user-data { strategy: strategy })
    )
    
    (ok strategy)
  )
)

(define-public (clear-all-badges (user principal))
  (let
    (
      (user-data (unwrap! (map-get? user-badges { user: user }) err-not-found))
      (badge-count (get badge-count user-data))
    )
    (asserts! (is-eq tx-sender user) err-unauthorized)
    (asserts! (> badge-count u0) err-already-cleared)
    
    (map-set user-badges
      { user: user }
      (merge user-data
        {
          badge-count: u0,
          last-cleared: stacks-block-height,
          total-cleared: (+ (get total-cleared user-data) badge-count)
        }
      )
    )
    
    (var-set total-badges-cleared (+ (var-get total-badges-cleared) badge-count))
    (var-set global-badge-count (- (var-get global-badge-count) badge-count))
    (record-action user "clear-all" badge-count u0)
    (update-engagement user u5)
    
    (ok badge-count)
  )
)

(define-public (toggle-system (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-active active)
    (ok active)
  )
)

(define-public (set-default-strategy (strategy uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-strategy strategy) (err u401))
    (var-set default-strategy strategy)
    (ok strategy)
  )
)

(define-public (toggle-auto-clear (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set auto-clear-enabled enabled)
    (ok enabled)
  )
)

;; Read-only Functions

(define-read-only (get-user-badges (user principal))
  (map-get? user-badges { user: user })
)

(define-read-only (get-badge-count (user principal))
  (match (map-get? user-badges { user: user })
    user-data (get badge-count user-data)
    u0
  )
)

(define-read-only (get-global-badge-count)
  (var-get global-badge-count)
)

(define-read-only (get-total-cleared)
  (var-get total-badges-cleared)
)

(define-read-only (get-clearing-rules (strategy uint))
  (map-get? clearing-rules { strategy: strategy })
)

(define-read-only (get-user-engagement (user principal))
  (map-get? user-engagement { user: user })
)

(define-read-only (is-system-active)
  (var-get system-active)
)

(define-read-only (get-badge-history (user principal) (timestamp uint))
  (map-get? badge-history { user: user, timestamp: timestamp })
)

(define-read-only (is-auto-clear-enabled)
  (var-get auto-clear-enabled)
)

(define-read-only (get-default-strategy)
  (var-get default-strategy)
)

(define-read-only (needs-clearing (user principal))
  (match (map-get? user-badges { user: user })
    user-data
      (>= (get badge-count user-data) (get threshold user-data))
    false
  )
)

(define-read-only (get-contract-owner)
  contract-owner
)

(define-read-only (calculate-potential-clear (user principal))
  (match (map-get? user-badges { user: user })
    user-data
      (let
        (
          (strategy (get strategy user-data))
          (badge-count (get badge-count user-data))
          (rules (unwrap! (map-get? clearing-rules { strategy: strategy }) (err u404)))
          (clear-percentage (get clear-percentage rules))
        )
        (ok (calculate-clear-amount badge-count clear-percentage))
      )
    err-not-found
  )
)

;; title: badge-count-bloodletting
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

