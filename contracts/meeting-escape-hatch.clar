;; Meeting Escape Hatch Contract
;; Generates polite excuses with cryptographic plausibility

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-excuse (err u204))
(define-constant err-excuse-limit (err u205))
(define-constant err-low-reputation (err u206))
(define-constant err-invalid-category (err u207))
(define-constant err-already-used (err u208))

;; Data Variables
(define-data-var excuse-counter uint u0)
(define-data-var max-excuses-per-user uint u10)
(define-data-var min-reputation-threshold uint u50)
(define-data-var excuse-cooldown-period uint u144) ;; ~24 hours in blocks

;; Excuse Categories
(define-constant category-emergency u1)
(define-constant category-health u2)
(define-constant category-family u3)
(define-constant category-work u4)
(define-constant category-technical u5)
(define-constant category-other u6)

;; Data Maps
(define-map excuses
  { excuse-id: uint }
  {
    user: principal,
    event-reference: uint,
    category: uint,
    reason-hash: (buff 32),
    timestamp: uint,
    is-validated: bool,
    is-emergency: bool,
    credibility-score: uint
  }
)

(define-map user-excuses
  { user: principal, excuse-id: uint }
  { has-excuse: bool }
)

(define-map user-excuse-history
  { user: principal }
  {
    total-excuses: uint,
    emergency-count: uint,
    validated-count: uint,
    last-excuse-time: uint,
    reputation-score: uint,
    trust-level: uint
  }
)

(define-map excuse-validations
  { excuse-id: uint, validator: principal }
  {
    is-valid: bool,
    validation-time: uint,
    validation-notes: (string-utf8 200)
  }
)

(define-map event-excuses
  { event-reference: uint }
  {
    excuse-count: uint,
    user-list: (list 50 principal)
  }
)

(define-map excuse-templates
  { category: uint, template-id: uint }
  {
    template-text: (string-utf8 300),
    severity-level: uint,
    credibility-base: uint,
    is-active: bool
  }
)

;; Read-only functions
(define-read-only (get-excuse (excuse-id uint))
  (map-get? excuses { excuse-id: excuse-id })
)

(define-read-only (get-user-history (user principal))
  (default-to
    {
      total-excuses: u0,
      emergency-count: u0,
      validated-count: u0,
      last-excuse-time: u0,
      reputation-score: u100,
      trust-level: u5
    }
    (map-get? user-excuse-history { user: user })
  )
)

(define-read-only (has-user-excuse (excuse-id uint) (user principal))
  (default-to
    false
    (get has-excuse (map-get? user-excuses { user: user, excuse-id: excuse-id }))
  )
)

(define-read-only (get-excuse-count)
  (ok (var-get excuse-counter))
)

(define-read-only (check-cooldown (user principal))
  (let
    (
      (history (get-user-history user))
      (current-time stacks-block-height)
      (last-time (get last-excuse-time history))
    )
    (ok (>= (- current-time last-time) (var-get excuse-cooldown-period)))
  )
)

(define-read-only (calculate-credibility (category uint) (user-reputation uint) (is-emergency bool))
  (let
    (
      (base-score (if is-emergency u80 u60))
      (reputation-bonus (/ user-reputation u5))
      (category-modifier (if (is-eq category category-emergency) u10 u0))
    )
    (ok (+ base-score reputation-bonus category-modifier))
  )
)

(define-read-only (get-event-excuse-count (event-reference uint))
  (default-to
    u0
    (get excuse-count (map-get? event-excuses { event-reference: event-reference }))
  )
)

(define-read-only (validate-category (category uint))
  (ok (and (>= category category-emergency) (<= category category-other)))
)

;; Public functions
(define-public (generate-excuse
  (event-reference uint)
  (category uint)
  (reason-hash (buff 32))
  (is-emergency bool)
)
  (let
    (
      (excuse-id (+ (var-get excuse-counter) u1))
      (current-time stacks-block-height)
      (user tx-sender)
      (history (get-user-history user))
      (cooldown-ok (unwrap! (check-cooldown user) err-excuse-limit))
    )
    (asserts! (unwrap! (validate-category category) err-invalid-category) err-invalid-category)
    (asserts! cooldown-ok err-excuse-limit)
    (asserts! (< (get total-excuses history) (var-get max-excuses-per-user)) err-excuse-limit)
    (asserts! (>= (get reputation-score history) (var-get min-reputation-threshold)) err-low-reputation)
    
    (let
      (
        (credibility (unwrap! (calculate-credibility category (get reputation-score history) is-emergency) err-invalid-excuse))
      )
      
      (map-set excuses
        { excuse-id: excuse-id }
        {
          user: user,
          event-reference: event-reference,
          category: category,
          reason-hash: reason-hash,
          timestamp: current-time,
          is-validated: false,
          is-emergency: is-emergency,
          credibility-score: credibility
        }
      )
      
      (map-set user-excuses
        { user: user, excuse-id: excuse-id }
        { has-excuse: true }
      )
      
      (map-set user-excuse-history
        { user: user }
        (merge history {
          total-excuses: (+ (get total-excuses history) u1),
          emergency-count: (if is-emergency (+ (get emergency-count history) u1) (get emergency-count history)),
          last-excuse-time: current-time,
          reputation-score: (if is-emergency 
                             (- (get reputation-score history) u5)
                             (- (get reputation-score history) u2))
        })
      )
      
      (let
        (
          (event-data (default-to { excuse-count: u0, user-list: (list) } 
                                   (map-get? event-excuses { event-reference: event-reference })))
        )
        (map-set event-excuses
          { event-reference: event-reference }
          {
            excuse-count: (+ (get excuse-count event-data) u1),
            user-list: (unwrap-panic (as-max-len? (append (get user-list event-data) user) u50))
          }
        )
      )
      
      (var-set excuse-counter excuse-id)
      (ok excuse-id)
    )
  )
)

(define-public (validate-excuse
  (excuse-id uint)
  (is-valid bool)
  (validation-notes (string-utf8 200))
)
  (let
    (
      (excuse (unwrap! (get-excuse excuse-id) err-not-found))
      (current-time stacks-block-height)
      (validator tx-sender)
      (excuse-user (get user excuse))
      (user-history (get-user-history excuse-user))
    )
    (asserts! (not (is-eq validator excuse-user)) err-unauthorized)
    
    (map-set excuse-validations
      { excuse-id: excuse-id, validator: validator }
      {
        is-valid: is-valid,
        validation-time: current-time,
        validation-notes: validation-notes
      }
    )
    
    (map-set excuses
      { excuse-id: excuse-id }
      (merge excuse { is-validated: true })
    )
    
    (if is-valid
      (map-set user-excuse-history
        { user: excuse-user }
        (merge user-history {
          validated-count: (+ (get validated-count user-history) u1),
          reputation-score: (+ (get reputation-score user-history) u10),
          trust-level: (if (< (get trust-level user-history) u10)
                         (+ (get trust-level user-history) u1)
                         (get trust-level user-history))
        })
      )
      (map-set user-excuse-history
        { user: excuse-user }
        (merge user-history {
          reputation-score: (if (> (get reputation-score user-history) u15)
                             (- (get reputation-score user-history) u15)
                             u0),
          trust-level: (if (> (get trust-level user-history) u1)
                        (- (get trust-level user-history) u1)
                        u1)
        })
      )
    )
    
    (ok true)
  )
)

(define-public (emergency-override
  (event-reference uint)
  (emergency-hash (buff 32))
)
  (let
    (
      (excuse-id (+ (var-get excuse-counter) u1))
      (current-time stacks-block-height)
      (user tx-sender)
      (history (get-user-history user))
    )
    (asserts! (>= (get trust-level history) u3) err-low-reputation)
    
    (map-set excuses
      { excuse-id: excuse-id }
      {
        user: user,
        event-reference: event-reference,
        category: category-emergency,
        reason-hash: emergency-hash,
        timestamp: current-time,
        is-validated: true,
        is-emergency: true,
        credibility-score: u95
      }
    )
    
    (map-set user-excuses
      { user: user, excuse-id: excuse-id }
      { has-excuse: true }
    )
    
    (map-set user-excuse-history
      { user: user }
      (merge history {
        total-excuses: (+ (get total-excuses history) u1),
        emergency-count: (+ (get emergency-count history) u1),
        validated-count: (+ (get validated-count history) u1),
        last-excuse-time: current-time
      })
    )
    
    (var-set excuse-counter excuse-id)
    (ok excuse-id)
  )
)

(define-public (revoke-excuse (excuse-id uint))
  (let
    (
      (excuse (unwrap! (get-excuse excuse-id) err-not-found))
      (user tx-sender)
    )
    (asserts! (is-eq user (get user excuse)) err-unauthorized)
    (asserts! (not (get is-validated excuse)) err-already-used)
    
    (map-delete excuses { excuse-id: excuse-id })
    (map-delete user-excuses { user: user, excuse-id: excuse-id })
    
    (ok true)
  )
)

(define-public (update-reputation-manual (user principal) (new-score uint))
  (let
    (
      (history (get-user-history user))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-score u100) err-invalid-excuse)
    
    (map-set user-excuse-history
      { user: user }
      (merge history { reputation-score: new-score })
    )
    
    (ok true)
  )
)

(define-public (reset-user-cooldown (user principal))
  (let
    (
      (history (get-user-history user))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set user-excuse-history
      { user: user }
      (merge history { last-excuse-time: u0 })
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (set-max-excuses (new-max uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-max u0) err-invalid-excuse)
    (var-set max-excuses-per-user new-max)
    (ok true)
  )
)

(define-public (set-cooldown-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-period u0) err-invalid-excuse)
    (var-set excuse-cooldown-period new-period)
    (ok true)
  )
)

(define-public (set-reputation-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-threshold u100) err-invalid-excuse)
    (var-set min-reputation-threshold new-threshold)
    (ok true)
  )
)

(define-public (add-excuse-template
  (category uint)
  (template-id uint)
  (template-text (string-utf8 300))
  (severity-level uint)
  (credibility-base uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (unwrap! (validate-category category) err-invalid-category) err-invalid-category)
    
    (map-set excuse-templates
      { category: category, template-id: template-id }
      {
        template-text: template-text,
        severity-level: severity-level,
        credibility-base: credibility-base,
        is-active: true
      }
    )
    
    (ok true)
  )
)

;; title: meeting-escape-hatch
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

