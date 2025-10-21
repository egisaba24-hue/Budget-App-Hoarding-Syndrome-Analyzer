;; latte-factor-guilt-amplifier
;; Calculates the emotional weight of $5 coffee purchases while ignoring $200 impulse Amazon orders

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant MICRO-GUILT-THRESHOLD u500) ;; $5.00 in cents
(define-constant MACRO-BLIND-THRESHOLD u20000) ;; $200.00 in cents

;; Data Variables
(define-data-var next-purchase-id uint u1)
(define-data-var total-guilt-score uint u0)
(define-data-var total-micro-purchases uint u0)
(define-data-var total-macro-purchases uint u0)
(define-data-var awareness-level uint u0)

;; Data Maps
(define-map purchases
    { purchase-id: uint }
    {
        user: principal,
        amount: uint,
        category: (string-ascii 50),
        description: (string-ascii 100),
        guilt-score: uint,
        timestamp: uint,
        is-micro: bool,
        awareness-impact: uint
    }
)

(define-map user-stats
    { user: principal }
    {
        total-micro-spending: uint,
        total-macro-spending: uint,
        micro-purchase-count: uint,
        macro-purchase-count: uint,
        cumulative-guilt: uint,
        awareness-score: uint,
        last-purchase-timestamp: uint
    }
)

(define-map guilt-categories
    { category: (string-ascii 50) }
    {
        base-guilt-multiplier: uint,
        total-spent: uint,
        purchase-count: uint,
        average-guilt-per-purchase: uint
    }
)

;; Private Functions
(define-private (calculate-guilt-score (amount uint) (category (string-ascii 50)))
    (let (
        (base-guilt (if (<= amount MICRO-GUILT-THRESHOLD) 
                       (* amount u10) ;; High guilt for small purchases
                       (/ amount u10))) ;; Low guilt for large purchases
        (category-multiplier (get-category-multiplier category))
    )
    (* base-guilt category-multiplier)
    )
)

(define-private (get-category-multiplier (category (string-ascii 50)))
    (match (map-get? guilt-categories { category: category })
        category-data (get base-guilt-multiplier category-data)
        u1 ;; Default multiplier if category doesn't exist
    )
)

(define-private (update-user-stats (user principal) (amount uint) (guilt-score uint) (is-micro bool))
    (let (
        (current-stats (default-to 
            {
                total-micro-spending: u0,
                total-macro-spending: u0,
                micro-purchase-count: u0,
                macro-purchase-count: u0,
                cumulative-guilt: u0,
                awareness-score: u0,
                last-purchase-timestamp: u0
            }
            (map-get? user-stats { user: user })
        ))
    )
    (map-set user-stats { user: user }
        (if is-micro
            (merge current-stats {
                total-micro-spending: (+ (get total-micro-spending current-stats) amount),
                micro-purchase-count: (+ (get micro-purchase-count current-stats) u1),
                cumulative-guilt: (+ (get cumulative-guilt current-stats) guilt-score),
                awareness-score: (calculate-awareness-score 
                    (+ (get total-micro-spending current-stats) amount)
                    (get total-macro-spending current-stats)
                ),
                last-purchase-timestamp: stacks-block-height
            })
            (merge current-stats {
                total-macro-spending: (+ (get total-macro-spending current-stats) amount),
                macro-purchase-count: (+ (get macro-purchase-count current-stats) u1),
                cumulative-guilt: (+ (get cumulative-guilt current-stats) guilt-score),
                awareness-score: (calculate-awareness-score 
                    (get total-micro-spending current-stats)
                    (+ (get total-macro-spending current-stats) amount)
                ),
                last-purchase-timestamp: stacks-block-height
            })
        )
    )
    )
)

(define-private (calculate-awareness-score (micro-total uint) (macro-total uint))
    (if (> macro-total u0)
        (/ (* micro-total u100) (+ micro-total macro-total))
        u100 ;; If no macro purchases, awareness is 100%
    )
)

(define-private (update-category-stats (category (string-ascii 50)) (amount uint) (guilt-score uint))
    (let (
        (current-category (default-to 
            {
                base-guilt-multiplier: u1,
                total-spent: u0,
                purchase-count: u0,
                average-guilt-per-purchase: u0
            }
            (map-get? guilt-categories { category: category })
        ))
        (new-count (+ (get purchase-count current-category) u1))
        (new-total (+ (get total-spent current-category) amount))
    )
    (map-set guilt-categories { category: category }
        (merge current-category {
            total-spent: new-total,
            purchase-count: new-count,
            average-guilt-per-purchase: (/ (+ (* (get average-guilt-per-purchase current-category) (get purchase-count current-category)) guilt-score) new-count)
        })
    )
    )
)

;; Public Functions
(define-public (record-purchase (amount uint) (category (string-ascii 50)) (description (string-ascii 100)))
    (let (
        (purchase-id (var-get next-purchase-id))
        (guilt-score (calculate-guilt-score amount category))
        (is-micro (<= amount MICRO-GUILT-THRESHOLD))
        (awareness-impact (if is-micro u5 u1))
    )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    ;; Record the purchase
    (map-set purchases { purchase-id: purchase-id }
        {
            user: tx-sender,
            amount: amount,
            category: category,
            description: description,
            guilt-score: guilt-score,
            timestamp: stacks-block-height,
            is-micro: is-micro,
            awareness-impact: awareness-impact
        }
    )
    
    ;; Update stats
    (update-user-stats tx-sender amount guilt-score is-micro)
    (update-category-stats category amount guilt-score)
    
    ;; Update global counters
    (var-set next-purchase-id (+ purchase-id u1))
    (var-set total-guilt-score (+ (var-get total-guilt-score) guilt-score))
    
    (if is-micro
        (var-set total-micro-purchases (+ (var-get total-micro-purchases) u1))
        (var-set total-macro-purchases (+ (var-get total-macro-purchases) u1))
    )
    
    (ok purchase-id)
    )
)

(define-public (set-category-guilt-multiplier (category (string-ascii 50)) (multiplier uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> multiplier u0) ERR-INVALID-AMOUNT)
        
        (match (map-get? guilt-categories { category: category })
            category-data (map-set guilt-categories { category: category }
                (merge category-data { base-guilt-multiplier: multiplier })
            )
            (map-set guilt-categories { category: category }
                {
                    base-guilt-multiplier: multiplier,
                    total-spent: u0,
                    purchase-count: u0,
                    average-guilt-per-purchase: u0
                }
            )
        )
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-purchase (purchase-id uint))
    (map-get? purchases { purchase-id: purchase-id })
)

(define-read-only (get-user-stats (user principal))
    (map-get? user-stats { user: user })
)

(define-read-only (get-category-stats (category (string-ascii 50)))
    (map-get? guilt-categories { category: category })
)

(define-read-only (get-guilt-ratio (user principal))
    (match (map-get? user-stats { user: user })
        stats (let (
            (micro-total (get total-micro-spending stats))
            (macro-total (get total-macro-spending stats))
        )
        (if (> (+ micro-total macro-total) u0)
            (some (/ (* micro-total u100) (+ micro-total macro-total)))
            (some u0)
        )
        )
        none
    )
)

(define-read-only (get-awareness-level (user principal))
    (match (map-get? user-stats { user: user })
        stats (some (get awareness-score stats))
        none
    )
)

(define-read-only (get-global-stats)
    {
        total-guilt-score: (var-get total-guilt-score),
        total-micro-purchases: (var-get total-micro-purchases),
        total-macro-purchases: (var-get total-macro-purchases),
        next-purchase-id: (var-get next-purchase-id)
    }
)

