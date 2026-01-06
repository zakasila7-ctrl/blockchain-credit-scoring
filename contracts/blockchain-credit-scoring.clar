;; Blockchain Credit Scoring Contract
;; A transparent reputation-based credit scoring system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-frozen-account (err u106))
(define-constant err-max-endorsements (err u107))
(define-constant err-self-endorsement (err u108))
(define-constant err-cooldown-active (err u109))
(define-constant err-invalid-status (err u110))

;; Credit score boundaries
(define-constant min-credit-score u300)
(define-constant max-credit-score u850)
(define-constant initial-credit-score u500)

;; Score adjustment values
(define-constant on-time-payment-bonus u5)
(define-constant late-payment-penalty u10)
(define-constant default-penalty u50)
(define-constant endorsement-boost u3)
(define-constant loan-completion-bonus u15)

;; System limits
(define-constant max-endorsements-per-user u20)
(define-constant max-score-adjustment u100)
(define-constant endorsement-cooldown-blocks u144)

;; Account status types
(define-constant status-active "active")
(define-constant status-frozen "frozen")
(define-constant status-suspended "suspended")

;; Data Variables
(define-data-var payment-nonce uint u0)
(define-data-var loan-nonce uint u0)
(define-data-var total-users uint u0)
(define-data-var system-paused bool false)

;; Data Maps

;; User credit profiles
(define-map user-profiles
  principal
  {
    credit-score: uint,
    total-payments: uint,
    on-time-payments: uint,
    late-payments: uint,
    total-loans: uint,
    defaulted-loans: uint,
    endorsement-count: uint,
    created-at: uint,
    last-activity: uint,
    account-status: (string-ascii 20)
  }
)

;; Payment records
(define-map payment-records
  uint
  {
    payer: principal,
    amount: uint,
    due-date: uint,
    payment-date: uint,
    is-on-time: bool,
    score-impact: int
  }
)

;; Loan records
(define-map loan-records
  uint
  {
    borrower: principal,
    amount: uint,
    loan-type: (string-ascii 20),
    disbursement-date: uint,
    completion-date: (optional uint),
    is-defaulted: bool,
    score-impact: int
  }
)

;; Endorsements
(define-map endorsements
  { endorser: principal, endorsed: principal }
  {
    weight: uint,
    timestamp: uint,
    is-active: bool
  }
)

;; Last endorsement timestamp per user
(define-map last-endorsement-time
  principal
  uint
)

;; User endorsement counts
(define-map user-endorsement-given
  principal
  uint
)

;; Score history snapshots
(define-map score-snapshots
  { user: principal, snapshot-id: uint }
  {
    score: uint,
    timestamp: uint,
    reason: (string-ascii 50)
  }
)

(define-map user-snapshot-count
  principal
  uint
)

;; Private Functions

(define-private (calculate-score-adjustment (current-score uint) (adjustment int))
  (let
    (
      (new-score-int (+ (to-int current-score) adjustment))
    )
    (if (< new-score-int (to-int min-credit-score))
      min-credit-score
      (if (> new-score-int (to-int max-credit-score))
        max-credit-score
        (to-uint new-score-int)
      )
    )
  )
)

(define-private (is-account-active (user principal))
  (match (map-get? user-profiles user)
    profile (is-eq (get account-status profile) status-active)
    false
  )
)

(define-private (update-last-activity (user principal) (current-block uint))
  (match (map-get? user-profiles user)
    profile
      (map-set user-profiles user
        (merge profile { last-activity: current-block })
      )
    false
  )
)

(define-private (create-score-snapshot (user principal) (new-score uint) (reason (string-ascii 50)) (current-block uint))
  (let
    (
      (snapshot-count (default-to u0 (map-get? user-snapshot-count user)))
      (new-count (+ snapshot-count u1))
    )
    (map-set score-snapshots
      { user: user, snapshot-id: snapshot-count }
      {
        score: new-score,
        timestamp: current-block,
        reason: reason
      }
    )
    (map-set user-snapshot-count user new-count)
    true
  )
)

;; Read-only Functions

(define-read-only (get-credit-score (user principal))
  (ok (get credit-score (default-to 
    { 
      credit-score: u0,
      total-payments: u0,
      on-time-payments: u0,
      late-payments: u0,
      total-loans: u0,
      defaulted-loans: u0,
      endorsement-count: u0,
      created-at: u0,
      last-activity: u0,
      account-status: ""
    }
    (map-get? user-profiles user)
  )))
)

(define-read-only (get-user-profile (user principal))
  (ok (map-get? user-profiles user))
)

(define-read-only (get-payment-record (payment-id uint))
  (ok (map-get? payment-records payment-id))
)

(define-read-only (get-loan-record (loan-id uint))
  (ok (map-get? loan-records loan-id))
)

(define-read-only (get-endorsement (endorser principal) (endorsed principal))
  (ok (map-get? endorsements { endorser: endorser, endorsed: endorsed }))
)

(define-read-only (get-total-users)
  (ok (var-get total-users))
)

(define-read-only (is-system-paused)
  (ok (var-get system-paused))
)

(define-read-only (get-score-snapshot (user principal) (snapshot-id uint))
  (ok (map-get? score-snapshots { user: user, snapshot-id: snapshot-id }))
)

(define-read-only (get-payment-ratio (user principal))
  (match (map-get? user-profiles user)
    profile
      (if (> (get total-payments profile) u0)
        (ok (/ (* (get on-time-payments profile) u100) (get total-payments profile)))
        (ok u0)
      )
    err-not-found
  )
)

(define-read-only (get-default-ratio (user principal))
  (match (map-get? user-profiles user)
    profile
      (if (> (get total-loans profile) u0)
        (ok (/ (* (get defaulted-loans profile) u100) (get total-loans profile)))
        (ok u0)
      )
    err-not-found
  )
)

;; Public Functions

(define-public (register-user)
  (let
    (
      (caller tx-sender)
      (current-height stacks-block-height)
    )
    (asserts! (not (var-get system-paused)) err-frozen-account)
    (asserts! (is-none (map-get? user-profiles caller)) err-already-exists)
    
    (map-set user-profiles caller
      {
        credit-score: initial-credit-score,
        total-payments: u0,
        on-time-payments: u0,
        late-payments: u0,
        total-loans: u0,
        defaulted-loans: u0,
        endorsement-count: u0,
        created-at: current-height,
        last-activity: current-height,
        account-status: status-active
      }
    )
    (var-set total-users (+ (var-get total-users) u1))
    (create-score-snapshot caller initial-credit-score "account-registration" current-height)
    (ok true)
  )
)

(define-public (record-payment (amount uint) (due-date uint) (is-on-time bool))
  (let
    (
      (caller tx-sender)
      (current-height stacks-block-height)
      (payment-id (var-get payment-nonce))
      (profile (unwrap! (map-get? user-profiles caller) err-not-found))
      (score-change (if is-on-time (to-int on-time-payment-bonus) (* (to-int late-payment-penalty) -1)))
      (new-score (calculate-score-adjustment (get credit-score profile) score-change))
    )
    (asserts! (not (var-get system-paused)) err-frozen-account)
    (asserts! (is-account-active caller) err-frozen-account)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set payment-records payment-id
      {
        payer: caller,
        amount: amount,
        due-date: due-date,
        payment-date: current-height,
        is-on-time: is-on-time,
        score-impact: score-change
      }
    )
    
    (map-set user-profiles caller
      (merge profile
        {
          credit-score: new-score,
          total-payments: (+ (get total-payments profile) u1),
          on-time-payments: (if is-on-time (+ (get on-time-payments profile) u1) (get on-time-payments profile)),
          late-payments: (if is-on-time (get late-payments profile) (+ (get late-payments profile) u1)),
          last-activity: current-height
        }
      )
    )
    
    (var-set payment-nonce (+ payment-id u1))
    (create-score-snapshot caller new-score (if is-on-time "on-time-payment" "late-payment") current-height)
    (ok payment-id)
  )
)

(define-public (register-loan (amount uint) (loan-type (string-ascii 20)))
  (let
    (
      (caller tx-sender)
      (current-height stacks-block-height)
      (loan-id (var-get loan-nonce))
      (profile (unwrap! (map-get? user-profiles caller) err-not-found))
    )
    (asserts! (not (var-get system-paused)) err-frozen-account)
    (asserts! (is-account-active caller) err-frozen-account)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set loan-records loan-id
      {
        borrower: caller,
        amount: amount,
        loan-type: loan-type,
        disbursement-date: current-height,
        completion-date: none,
        is-defaulted: false,
        score-impact: 0
      }
    )
    
    (map-set user-profiles caller
      (merge profile
        {
          total-loans: (+ (get total-loans profile) u1),
          last-activity: current-height
        }
      )
    )
    
    (var-set loan-nonce (+ loan-id u1))
    (ok loan-id)
  )
)

(define-public (complete-loan (loan-id uint) (is-defaulted bool))
  (let
    (
      (caller tx-sender)
      (current-height stacks-block-height)
      (loan (unwrap! (map-get? loan-records loan-id) err-not-found))
      (profile (unwrap! (map-get? user-profiles caller) err-not-found))
      (score-change (if is-defaulted (* (to-int default-penalty) -1) (to-int loan-completion-bonus)))
      (new-score (calculate-score-adjustment (get credit-score profile) score-change))
    )
    (asserts! (not (var-get system-paused)) err-frozen-account)
    (asserts! (is-account-active caller) err-frozen-account)
    (asserts! (is-eq (get borrower loan) caller) err-unauthorized)
    (asserts! (is-none (get completion-date loan)) err-already-exists)
    
    (map-set loan-records loan-id
      (merge loan
        {
          completion-date: (some current-height),
          is-defaulted: is-defaulted,
          score-impact: score-change
        }
      )
    )
    
    (map-set user-profiles caller
      (merge profile
        {
          credit-score: new-score,
          defaulted-loans: (if is-defaulted (+ (get defaulted-loans profile) u1) (get defaulted-loans profile)),
          last-activity: current-height
        }
      )
    )
    
    (create-score-snapshot caller new-score (if is-defaulted "loan-default" "loan-completion") current-height)
    (ok true)
  )
)

(define-public (endorse-user (endorsed-user principal))
  (let
    (
      (caller tx-sender)
      (current-height stacks-block-height)
      (caller-profile (unwrap! (map-get? user-profiles caller) err-not-found))
      (endorsed-profile (unwrap! (map-get? user-profiles endorsed-user) err-not-found))
      (last-endorsement (default-to u0 (map-get? last-endorsement-time caller)))
      (endorsements-given (default-to u0 (map-get? user-endorsement-given caller)))
      (endorsement-weight (/ (get credit-score caller-profile) u100))
      (score-boost (if (< endorsement-boost endorsement-weight) endorsement-boost endorsement-weight))
      (new-score (calculate-score-adjustment (get credit-score endorsed-profile) (to-int score-boost)))
    )
    (asserts! (not (var-get system-paused)) err-frozen-account)
    (asserts! (is-account-active caller) err-frozen-account)
    (asserts! (is-account-active endorsed-user) err-frozen-account)
    (asserts! (not (is-eq caller endorsed-user)) err-self-endorsement)
    (asserts! (< endorsements-given max-endorsements-per-user) err-max-endorsements)
    (asserts! (>= current-height (+ last-endorsement endorsement-cooldown-blocks)) err-cooldown-active)
    
    (map-set endorsements
      { endorser: caller, endorsed: endorsed-user }
      {
        weight: endorsement-weight,
        timestamp: current-height,
        is-active: true
      }
    )
    
    (map-set user-profiles endorsed-user
      (merge endorsed-profile
        {
          credit-score: new-score,
          endorsement-count: (+ (get endorsement-count endorsed-profile) u1),
          last-activity: current-height
        }
      )
    )
    
    (map-set last-endorsement-time caller current-height)
    (map-set user-endorsement-given caller (+ endorsements-given u1))
    (update-last-activity caller current-height)
    (create-score-snapshot endorsed-user new-score "peer-endorsement" current-height)
    (ok true)
  )
)

(define-public (revoke-endorsement (endorsed-user principal))
  (let
    (
      (caller tx-sender)
      (current-height stacks-block-height)
      (endorsement (unwrap! (map-get? endorsements { endorser: caller, endorsed: endorsed-user }) err-not-found))
      (endorsed-profile (unwrap! (map-get? user-profiles endorsed-user) err-not-found))
      (endorsements-given (default-to u0 (map-get? user-endorsement-given caller)))
      (score-penalty (* (to-int (get weight endorsement)) -1))
      (new-score (calculate-score-adjustment (get credit-score endorsed-profile) score-penalty))
    )
    (asserts! (not (var-get system-paused)) err-frozen-account)
    (asserts! (get is-active endorsement) err-invalid-status)
    
    (map-set endorsements
      { endorser: caller, endorsed: endorsed-user }
      (merge endorsement { is-active: false })
    )
    
    (map-set user-profiles endorsed-user
      (merge endorsed-profile
        {
          credit-score: new-score,
          endorsement-count: (if (> (get endorsement-count endorsed-profile) u0) 
                               (- (get endorsement-count endorsed-profile) u1) 
                               u0),
          last-activity: current-height
        }
      )
    )
    
    (map-set user-endorsement-given caller (if (> endorsements-given u0) (- endorsements-given u1) u0))
    (update-last-activity caller current-height)
    (create-score-snapshot endorsed-user new-score "endorsement-revoked" current-height)
    (ok true)
  )
)

;; Admin Functions

(define-public (admin-adjust-score (user principal) (adjustment uint) (is-positive bool))
  (let
    (
      (current-height stacks-block-height)
      (profile (unwrap! (map-get? user-profiles user) err-not-found))
      (score-change (if is-positive (to-int adjustment) (* (to-int adjustment) -1)))
      (new-score (calculate-score-adjustment (get credit-score profile) score-change))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= adjustment max-score-adjustment) err-invalid-score)
    
    (map-set user-profiles user
      (merge profile
        {
          credit-score: new-score,
          last-activity: current-height
        }
      )
    )
    
    (create-score-snapshot user new-score "admin-adjustment" current-height)
    (ok true)
  )
)

(define-public (freeze-account (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles user) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set user-profiles user
      (merge profile { account-status: status-frozen })
    )
    (ok true)
  )
)

(define-public (unfreeze-account (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles user) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set user-profiles user
      (merge profile { account-status: status-active })
    )
    (ok true)
  )
)

(define-public (toggle-system-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-paused (not (var-get system-paused)))
    (ok (var-get system-paused))
  )
)

