;; Ping Severity Oracle Contract
;; Grades alerts from 'meh' to 'CEO breathing down neck'
;; Manages notification severity levels and priority scoring

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-severity (err u103))
(define-constant err-invalid-notification (err u104))

;; Severity levels
(define-constant SEVERITY-MEH u1)
(define-constant SEVERITY-NOTEWORTHY u2)
(define-constant SEVERITY-IMPORTANT u3)
(define-constant SEVERITY-URGENT u4)
(define-constant SEVERITY-CRITICAL u5)
(define-constant SEVERITY-CEO-BREATHING u6)

;; Data Variables
(define-data-var notification-counter uint u0)
(define-data-var total-critical-count uint u0)
(define-data-var system-enabled bool true)

;; Data Maps
(define-map notifications
  { notification-id: uint }
  {
    sender: principal,
    severity: uint,
    message: (string-utf8 256),
    timestamp: uint,
    acknowledged: bool,
    priority-score: uint
  }
)

(define-map user-notification-history
  { user: principal, index: uint }
  { notification-id: uint }
)

(define-map user-notification-count
  { user: principal }
  { count: uint }
)

(define-map severity-weights
  { severity: uint }
  { weight: uint }
)

;; Initialize severity weights
(map-set severity-weights { severity: SEVERITY-MEH } { weight: u1 })
(map-set severity-weights { severity: SEVERITY-NOTEWORTHY } { weight: u5 })
(map-set severity-weights { severity: SEVERITY-IMPORTANT } { weight: u10 })
(map-set severity-weights { severity: SEVERITY-URGENT } { weight: u25 })
(map-set severity-weights { severity: SEVERITY-CRITICAL } { weight: u50 })
(map-set severity-weights { severity: SEVERITY-CEO-BREATHING } { weight: u100 })

;; Private Functions

(define-private (calculate-priority-score (severity uint) (timestamp uint))
  (let
    (
      (weight (default-to u1 (get weight (map-get? severity-weights { severity: severity }))))
      (time-factor (/ timestamp u1000))
    )
    (+ (* weight u10) time-factor)
  )
)

(define-private (is-valid-severity (severity uint))
  (and
    (>= severity SEVERITY-MEH)
    (<= severity SEVERITY-CEO-BREATHING)
  )
)

(define-private (increment-notification-counter)
  (let
    ((current-count (var-get notification-counter)))
    (var-set notification-counter (+ current-count u1))
    current-count
  )
)

(define-private (update-user-history (user principal) (notification-id uint))
  (let
    (
      (current-count (default-to u0 (get count (map-get? user-notification-count { user: user }))))
    )
    (map-set user-notification-history
      { user: user, index: current-count }
      { notification-id: notification-id }
    )
    (map-set user-notification-count
      { user: user }
      { count: (+ current-count u1) }
    )
  )
)

;; Public Functions

(define-public (create-notification (severity uint) (message (string-utf8 256)))
  (let
    (
      (notification-id (increment-notification-counter))
      (timestamp stacks-block-height)
      (priority-score (calculate-priority-score severity timestamp))
    )
    (asserts! (var-get system-enabled) (err u500))
    (asserts! (is-valid-severity severity) err-invalid-severity)
    (asserts! (> (len message) u0) err-invalid-notification)
    
    (map-set notifications
      { notification-id: notification-id }
      {
        sender: tx-sender,
        severity: severity,
        message: message,
        timestamp: timestamp,
        acknowledged: false,
        priority-score: priority-score
      }
    )
    
    (update-user-history tx-sender notification-id)
    
    (if (>= severity SEVERITY-CRITICAL)
      (var-set total-critical-count (+ (var-get total-critical-count) u1))
      true
    )
    
    (ok notification-id)
  )
)

(define-public (acknowledge-notification (notification-id uint))
  (let
    (
      (notification (unwrap! (map-get? notifications { notification-id: notification-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get sender notification)) err-owner-only)
    (asserts! (not (get acknowledged notification)) (err u200))
    
    (map-set notifications
      { notification-id: notification-id }
      (merge notification { acknowledged: true })
    )
    
    (ok true)
  )
)

(define-public (update-severity (notification-id uint) (new-severity uint))
  (let
    (
      (notification (unwrap! (map-get? notifications { notification-id: notification-id }) err-not-found))
      (new-priority (calculate-priority-score new-severity (get timestamp notification)))
    )
    (asserts! (is-eq tx-sender (get sender notification)) err-owner-only)
    (asserts! (is-valid-severity new-severity) err-invalid-severity)
    (asserts! (not (get acknowledged notification)) (err u201))
    
    (map-set notifications
      { notification-id: notification-id }
      (merge notification { severity: new-severity, priority-score: new-priority })
    )
    
    (ok true)
  )
)

(define-public (toggle-system (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-enabled enabled)
    (ok enabled)
  )
)

(define-public (update-severity-weight (severity uint) (weight uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-severity severity) err-invalid-severity)
    
    (map-set severity-weights
      { severity: severity }
      { weight: weight }
    )
    
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-notification (notification-id uint))
  (map-get? notifications { notification-id: notification-id })
)

(define-read-only (get-notification-count)
  (var-get notification-counter)
)

(define-read-only (get-critical-count)
  (var-get total-critical-count)
)

(define-read-only (get-user-notification-count (user principal))
  (default-to u0 (get count (map-get? user-notification-count { user: user })))
)

(define-read-only (get-user-notification-at-index (user principal) (index uint))
  (map-get? user-notification-history { user: user, index: index })
)

(define-read-only (get-severity-weight (severity uint))
  (map-get? severity-weights { severity: severity })
)

(define-read-only (is-system-enabled)
  (var-get system-enabled)
)

(define-read-only (get-notification-severity (notification-id uint))
  (match (map-get? notifications { notification-id: notification-id })
    notification (some (get severity notification))
    none
  )
)

(define-read-only (is-notification-acknowledged (notification-id uint))
  (match (map-get? notifications { notification-id: notification-id })
    notification (get acknowledged notification)
    false
  )
)

(define-read-only (get-priority-score (notification-id uint))
  (match (map-get? notifications { notification-id: notification-id })
    notification (some (get priority-score notification))
    none
  )
)

(define-read-only (classify-severity-level (severity uint))
  (if (is-eq severity SEVERITY-MEH)
    (some "meh")
    (if (is-eq severity SEVERITY-NOTEWORTHY)
      (some "noteworthy")
      (if (is-eq severity SEVERITY-IMPORTANT)
        (some "important")
        (if (is-eq severity SEVERITY-URGENT)
          (some "urgent")
          (if (is-eq severity SEVERITY-CRITICAL)
            (some "critical")
            (if (is-eq severity SEVERITY-CEO-BREATHING)
              (some "ceo-breathing-down-neck")
              none
            )
          )
        )
      )
    )
  )
)

(define-read-only (get-contract-owner)
  contract-owner
)

;; title: ping-severity-oracle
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

