;; Graphic Design Marketplace Smart Contract
;; A decentralized marketplace for buying and selling graphic designs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-already-purchased (err u106))
(define-constant err-not-purchased (err u107))
(define-constant err-invalid-rating (err u108))
(define-constant err-self-rating (err u109))
(define-constant err-design-inactive (err u110))

;; Platform fee (2.5% = 250 basis points)
(define-constant platform-fee-bps u250)
(define-constant basis-points u10000)

;; Data Variables
(define-data-var design-nonce uint u0)
(define-data-var total-sales uint u0)
(define-data-var platform-revenue uint u0)

;; Data Maps
(define-map designers 
  principal 
  {
    total-designs: uint,
    total-sales: uint,
    total-revenue: uint,
    rating-sum: uint,
    rating-count: uint,
    active: bool
  }
)

(define-map designs
  uint
  {
    designer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    price: uint,
    category: (string-ascii 50),
    file-hash: (string-ascii 64),
    preview-hash: (string-ascii 64),
    created-at: uint,
    total-purchases: uint,
    active: bool,
    exclusive: bool
  }
)

(define-map purchases
  {design-id: uint, buyer: principal}
  {
    purchased-at: uint,
    price-paid: uint,
    rated: bool
  }
)

(define-map design-ratings
  {design-id: uint, rater: principal}
  {
    rating: uint,
    comment: (string-ascii 200),
    timestamp: uint
  }
)

(define-map escrow-balances
  {design-id: uint, buyer: principal}
  uint
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-bps) basis-points)
)

(define-private (calculate-designer-payment (amount uint))
  (- amount (calculate-platform-fee amount))
)

;; Read-only Functions
(define-read-only (get-designer (designer principal))
  (map-get? designers designer)
)

(define-read-only (get-design (design-id uint))
  (map-get? designs design-id)
)

(define-read-only (get-purchase (design-id uint) (buyer principal))
  (map-get? purchases {design-id: design-id, buyer: buyer})
)

(define-read-only (has-purchased (design-id uint) (buyer principal))
  (is-some (map-get? purchases {design-id: design-id, buyer: buyer}))
)

(define-read-only (get-design-rating (design-id uint) (rater principal))
  (map-get? design-ratings {design-id: design-id, rater: rater})
)

(define-read-only (get-designer-rating (designer principal))
  (match (map-get? designers designer)
    designer-data 
      (if (> (get rating-count designer-data) u0)
        (ok (/ (get rating-sum designer-data) (get rating-count designer-data)))
        (ok u0)
      )
    (err err-not-found)
  )
)

(define-read-only (get-platform-stats)
  {
    total-sales: (var-get total-sales),
    platform-revenue: (var-get platform-revenue),
    total-designs: (var-get design-nonce)
  }
)

(define-read-only (get-escrow-balance (design-id uint) (buyer principal))
  (default-to u0 (map-get? escrow-balances {design-id: design-id, buyer: buyer}))
)

;; Public Functions

;; Register as a designer
(define-public (register-designer)
  (let ((designer tx-sender))
    (asserts! (is-none (map-get? designers designer)) err-already-exists)
    (ok (map-set designers designer {
      total-designs: u0,
      total-sales: u0,
      total-revenue: u0,
      rating-sum: u0,
      rating-count: u0,
      active: true
    }))
  )
)

;; List a new design
(define-public (list-design 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (price uint)
  (category (string-ascii 50))
  (file-hash (string-ascii 64))
  (preview-hash (string-ascii 64))
  (exclusive bool)
)
  (let 
    (
      (designer tx-sender)
      (design-id (+ (var-get design-nonce) u1))
    )
    (asserts! (> price u0) err-invalid-price)
    (asserts! (is-some (map-get? designers designer)) err-unauthorized)
    
    (map-set designs design-id {
      designer: designer,
      title: title,
      description: description,
      price: price,
      category: category,
      file-hash: file-hash,
      preview-hash: preview-hash,
      created-at: block-height,
      total-purchases: u0,
      active: true,
      exclusive: exclusive
    })
    
    (map-set designers designer 
      (merge (unwrap-panic (map-get? designers designer))
        {total-designs: (+ (get total-designs (unwrap-panic (map-get? designers designer))) u1)}
      )
    )
    
    (var-set design-nonce design-id)
    (ok design-id)
  )
)

;; Purchase a design
(define-public (purchase-design (design-id uint))
  (let
    (
      (buyer tx-sender)
      (design (unwrap! (map-get? designs design-id) err-not-found))
      (designer (get designer design))
      (price (get price design))
      (platform-fee (calculate-platform-fee price))
      (designer-payment (calculate-designer-payment price))
    )
    (asserts! (get active design) err-design-inactive)
    (asserts! (not (has-purchased design-id buyer)) err-already-purchased)
    (asserts! (not (is-eq buyer designer)) err-unauthorized)
    
    ;; Transfer payment
    (try! (stx-transfer? price buyer (as-contract tx-sender)))
    
    ;; Record purchase
    (map-set purchases {design-id: design-id, buyer: buyer} {
      purchased-at: block-height,
      price-paid: price,
      rated: false
    })
    
    ;; Update design stats
    (map-set designs design-id 
      (merge design {
        total-purchases: (+ (get total-purchases design) u1),
        active: (if (get exclusive design) false (get active design))
      })
    )
    
    ;; Update designer stats
    (map-set designers designer
      (merge (unwrap-panic (map-get? designers designer))
        {
          total-sales: (+ (get total-sales (unwrap-panic (map-get? designers designer))) u1),
          total-revenue: (+ (get total-revenue (unwrap-panic (map-get? designers designer))) designer-payment)
        }
      )
    )
    
    ;; Update platform stats
    (var-set total-sales (+ (var-get total-sales) u1))
    (var-set platform-revenue (+ (var-get platform-revenue) platform-fee))
    
    ;; Pay designer
    (try! (as-contract (stx-transfer? designer-payment tx-sender designer)))
    
    (ok true)
  )
)

;; Rate a design (1-5 stars)
(define-public (rate-design (design-id uint) (rating uint) (comment (string-ascii 200)))
  (let
    (
      (rater tx-sender)
      (design (unwrap! (map-get? designs design-id) err-not-found))
      (designer (get designer design))
      (purchase (unwrap! (map-get? purchases {design-id: design-id, buyer: rater}) err-not-purchased))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    (asserts! (not (is-eq rater designer)) err-self-rating)
    (asserts! (not (get rated purchase)) err-already-exists)
    
    ;; Record rating
    (map-set design-ratings {design-id: design-id, rater: rater} {
      rating: rating,
      comment: comment,
      timestamp: block-height
    })
    
    ;; Update purchase record
    (map-set purchases {design-id: design-id, buyer: rater}
      (merge purchase {rated: true})
    )
    
    ;; Update designer rating
    (map-set designers designer
      (merge (unwrap-panic (map-get? designers designer))
        {
          rating-sum: (+ (get rating-sum (unwrap-panic (map-get? designers designer))) rating),
          rating-count: (+ (get rating-count (unwrap-panic (map-get? designers designer))) u1)
        }
      )
    )
    
    (ok true)
  )
)

;; Update design status
(define-public (toggle-design-status (design-id uint))
  (let
    (
      (design (unwrap! (map-get? designs design-id) err-not-found))
      (designer (get designer design))
    )
    (asserts! (is-eq tx-sender designer) err-unauthorized)
    (ok (map-set designs design-id 
      (merge design {active: (not (get active design))})
    ))
  )
)

;; Update design price
(define-public (update-design-price (design-id uint) (new-price uint))
  (let
    (
      (design (unwrap! (map-get? designs design-id) err-not-found))
      (designer (get designer design))
    )
    (asserts! (is-eq tx-sender designer) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-price)
    (ok (map-set designs design-id 
      (merge design {price: new-price})
    ))
  )
)

;; Withdraw platform revenue (owner only)
(define-public (withdraw-platform-revenue (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get platform-revenue)) err-insufficient-funds)
    (var-set platform-revenue (- (var-get platform-revenue) amount))
    (as-contract (stx-transfer? amount tx-sender contract-owner))
  )
)