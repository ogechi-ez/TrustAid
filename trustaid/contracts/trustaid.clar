;; Charity Donations Contract
;; A transparent charity donation platform with milestone tracking

;; Error constants
(define-constant ERR-CHARITY-NOT-FOUND (err u1700))
(define-constant ERR-NOT-AUTHORIZED (err u1701))
(define-constant ERR-INSUFFICIENT-FUNDS (err u1702))
(define-constant ERR-CAMPAIGN-ENDED (err u1703))
(define-constant ERR-INVALID-AMOUNT (err u1704))
(define-constant ERR-MILESTONE-NOT-FOUND (err u1705))
(define-constant ERR-ALREADY-VERIFIED (err u1706))
(define-constant ERR-FUNDS_LOCKED (err u1707))

;; Constants
(define-constant CHARITY-ACTIVE u0)
(define-constant CHARITY-PAUSED u1)
(define-constant CHARITY-COMPLETED u2)
(define-constant CHARITY-SUSPENDED u3)

(define-constant MILESTONE-PENDING u0)
(define-constant MILESTONE-VERIFIED u1)
(define-constant MILESTONE-DISPUTED u2)

;; Data variables
(define-data-var charity-counter uint u0)
(define-data-var admin principal tx-sender)
(define-data-var platform-fee uint u250) ;; 2.5% platform fee

;; Data maps
(define-map charities
  { charity-id: uint }
  {
    name: (string-utf8 100),
    description: (string-utf8 500),
    category: (string-utf8 50),
    organizer: principal,
    target-amount: uint,
    raised-amount: uint,
    end-block: uint,
    status: uint,
    created-at: uint,
    verified: bool
  }
)

(define-map donations
  { charity-id: uint, donor: principal }
  {
    total-donated: uint,
    donation-count: uint,
    last-donation: uint,
    anonymous: bool
  }
)

(define-map donation-history
  { charity-id: uint, donation-id: uint }
  {
    donor: principal,
    amount: uint,
    timestamp: uint,
    message: (optional (string-utf8 200))
  }
)

(define-map charity-milestones
  { charity-id: uint, milestone-id: uint }
  {
    description: (string-utf8 200),
    target-amount: uint,
    required-amount: uint,
    status: uint,
    evidence: (optional (string-utf8 300)),
    verified-at: uint
  }
)

(define-map milestone-votes
  { charity-id: uint, milestone-id: uint, voter: principal }
  { approved: bool, voted-at: uint }
)

(define-map charity-withdrawals
  { charity-id: uint }
  { total-withdrawn: uint, last-withdrawal: uint }
)

(define-map donation-counters
  { charity-id: uint }
  { count: uint }
)

;; Register a new charity
(define-public (register-charity
  (name (string-utf8 100))
  (description (string-utf8 500))
  (category (string-utf8 50))
  (target-amount uint)
  (duration uint)
)
  (let
    (
      (charity-id (+ (var-get charity-counter) u1))
      (end-block (+ block-height duration))
    )
    (asserts! (> target-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> duration u144) ERR-INVALID-AMOUNT) ;; Minimum 1 day
    
    (map-set charities
      { charity-id: charity-id }
      {
        name: name,
        description: description,
        category: category,
        organizer: tx-sender,
        target-amount: target-amount,
        raised-amount: u0,
        end-block: end-block,
        status: CHARITY-ACTIVE,
        created-at: block-height,
        verified: false
      }
    )
    
    (map-set charity-withdrawals
      { charity-id: charity-id }
      { total-withdrawn: u0, last-withdrawal: u0 }
    )
    
    (map-set donation-counters
      { charity-id: charity-id }
      { count: u0 }
    )
    
    (var-set charity-counter charity-id)
    (ok charity-id)
  )
)

;; Make a donation
(define-public (donate 
  (charity-id uint) 
  (amount uint) 
  (anonymous bool)
  (message (optional (string-utf8 200)))
)
  (let
    (
      (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
      (existing-donation (default-to 
        { total-donated: u0, donation-count: u0, last-donation: u0, anonymous: false }
        (map-get? donations { charity-id: charity-id, donor: tx-sender })))
      (donation-count-data (unwrap! (map-get? donation-counters { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
      (new-donation-id (+ (get count donation-count-data) u1))
    )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get status charity-data) CHARITY-ACTIVE) ERR-CAMPAIGN-ENDED)
    (asserts! (<= block-height (get end-block charity-data)) ERR-CAMPAIGN-ENDED)
    (asserts! (>= (stx-get-balance tx-sender) amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer donation to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update charity raised amount
    (map-set charities
      { charity-id: charity-id }
      (merge charity-data { raised-amount: (+ (get raised-amount charity-data) amount) })
    )
    
    ;; Update donor's donation record
    (map-set donations
      { charity-id: charity-id, donor: tx-sender }
      {
        total-donated: (+ (get total-donated existing-donation) amount),
        donation-count: (+ (get donation-count existing-donation) u1),
        last-donation: block-height,
        anonymous: anonymous
      }
    )
    
    ;; Record donation history
    (map-set donation-history
      { charity-id: charity-id, donation-id: new-donation-id }
      {
        donor: tx-sender,
        amount: amount,
        timestamp: block-height,
        message: message
      }
    )
    
    ;; Update donation counter
    (map-set donation-counters
      { charity-id: charity-id }
      { count: new-donation-id }
    )
    
    (ok amount)
  )
)

;; Add milestone to charity
(define-public (add-milestone
  (charity-id uint)
  (milestone-id uint)
  (description (string-utf8 200))
  (required-amount uint)
)
  (let
    (
      (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get organizer charity-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> required-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= required-amount (get target-amount charity-data)) ERR-INVALID-AMOUNT)
    
    (map-set charity-milestones
      { charity-id: charity-id, milestone-id: milestone-id }
      {
        description: description,
        target-amount: (get target-amount charity-data),
        required-amount: required-amount,
        status: MILESTONE-PENDING,
        evidence: none,
        verified-at: u0
      }
    )
    
    (ok true)
  )
)

;; Submit milestone evidence
(define-public (submit-milestone-evidence
  (charity-id uint)
  (milestone-id uint)
  (evidence (string-utf8 300))
)
  (let
    (
      (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
      (milestone-data (unwrap! (map-get? charity-milestones { charity-id: charity-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get organizer charity-data)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status milestone-data) MILESTONE-PENDING) ERR-ALREADY-VERIFIED)
    (asserts! (>= (get raised-amount charity-data) (get required-amount milestone-data)) ERR-INSUFFICIENT-FUNDS)
    
    (map-set charity-milestones
      { charity-id: charity-id, milestone-id: milestone-id }
      (merge milestone-data { evidence: (some evidence) })
    )
    
    (ok true)
  )
)

;; Verify milestone (admin function)
(define-public (verify-milestone (charity-id uint) (milestone-id uint))
  (let
    (
      (milestone-data (unwrap! (map-get? charity-milestones { charity-id: charity-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status milestone-data) MILESTONE-PENDING) ERR-ALREADY-VERIFIED)
    (asserts! (is-some (get evidence milestone-data)) ERR-MILESTONE-NOT-FOUND)
    
    (map-set charity-milestones
      { charity-id: charity-id, milestone-id: milestone-id }
      (merge milestone-data { 
        status: MILESTONE-VERIFIED,
        verified-at: block-height
      })
    )
    
    (ok true)
  )
)

;; Withdraw funds (milestone-based)
(define-public (withdraw-funds (charity-id uint) (milestone-id uint) (amount uint))
  (let
    (
      (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
      (milestone-data (unwrap! (map-get? charity-milestones { charity-id: charity-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
      (withdrawal-data (unwrap! (map-get? charity-withdrawals { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
      (platform-fee-amount (/ (* amount (var-get platform-fee)) u10000))
      (charity-amount (- amount platform-fee-amount))
    )
    (asserts! (is-eq tx-sender (get organizer charity-data)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status milestone-data) MILESTONE-VERIFIED) ERR-FUNDS_LOCKED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= amount (- (get raised-amount charity-data) (get total-withdrawn withdrawal-data))) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer funds to charity organizer
    (try! (as-contract (stx-transfer? charity-amount tx-sender (get organizer charity-data))))
    
    ;; Transfer platform fee
    (if (> platform-fee-amount u0)
      (try! (as-contract (stx-transfer? platform-fee-amount tx-sender (var-get admin))))
      true
    )
    
    ;; Update withdrawal record
    (map-set charity-withdrawals
      { charity-id: charity-id }
      {
        total-withdrawn: (+ (get total-withdrawn withdrawal-data) amount),
        last-withdrawal: block-height
      }
    )
    
    (ok charity-amount)
  )
)

;; Verify charity (admin function)
(define-public (verify-charity (charity-id uint))
  (let
    (
      (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get admin)) ERR-NOT-AUTHORIZED)
    
    (map-set charities
      { charity-id: charity-id }
      (merge charity-data { verified: true })
    )
    
    (ok true)
  )
)

;; Pause/Resume charity
(define-public (update-charity-status (charity-id uint) (new-status uint))
  (let
    (
      (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
    )
    (asserts! 
      (or 
        (is-eq tx-sender (get organizer charity-data))
        (is-eq tx-sender (var-get admin))
      ) 
      ERR-NOT-AUTHORIZED
    )
    (asserts! (<= new-status u3) ERR-INVALID-AMOUNT)
    
    (map-set charities
      { charity-id: charity-id }
      (merge charity-data { status: new-status })
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-charity (charity-id uint))
  (map-get? charities { charity-id: charity-id })
)

(define-read-only (get-donation (charity-id uint) (donor principal))
  (map-get? donations { charity-id: charity-id, donor: donor })
)

(define-read-only (get-donation-history (charity-id uint) (donation-id uint))
  (map-get? donation-history { charity-id: charity-id, donation-id: donation-id })
)

(define-read-only (get-milestone (charity-id uint) (milestone-id uint))
  (map-get? charity-milestones { charity-id: charity-id, milestone-id: milestone-id })
)

(define-read-only (get-charity-withdrawals (charity-id uint))
  (map-get? charity-withdrawals { charity-id: charity-id })
)

(define-read-only (get-charity-count)
  (var-get charity-counter)
)

(define-read-only (get-platform-fee)
  (var-get platform-fee)
)

(define-read-only (get-charity-progress (charity-id uint))
  (match (map-get? charities { charity-id: charity-id })
    charity-data
      {
        raised-percentage: (/ (* (get raised-amount charity-data) u100) (get target-amount charity-data)),
        amount-remaining: (- (get target-amount charity-data) (get raised-amount charity-data)),
        time-remaining: (if (> (get end-block charity-data) block-height) 
          (- (get end-block charity-data) block-height) 
          u0),
        is-funded: (>= (get raised-amount charity-data) (get target-amount charity-data))
      }
    { raised-percentage: u0, amount-remaining: u0, time-remaining: u0, is-funded: false }
  )
)

(define-read-only (can-withdraw-funds (charity-id uint) (milestone-id uint))
  (match (map-get? charity-milestones { charity-id: charity-id, milestone-id: milestone-id })
    milestone-data
      (and
        (is-eq (get status milestone-data) MILESTONE-VERIFIED)
        (match (map-get? charities { charity-id: charity-id })
          charity-data
            (>= (get raised-amount charity-data) (get required-amount milestone-data))
          false
        )
      )
    false
  )
)